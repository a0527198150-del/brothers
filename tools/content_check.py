#!/usr/bin/env python3
"""Content check for "משטרת טרומדוור" (CLAUDE.md section 2).

Scans the game's text files (csv, json, tres, tscn, gd, gdshader, md, txt, cfg, svg, ps1, py, and
project.godot) for words that must not be in the game:
  - women / girls: nouns, family words, titles, female forms, girls' first names (Hebrew + English)
  - gambling (not even the word), religion and houses of worship, alcohol, drugs, hostages,
    blood / bodies, real brands
Matching is whole-word. Hebrew words are also matched behind the one-letter prefixes
(ו ה ב כ ל מ ש and their combinations), so "לאמא" and "הבנות" are found, but "בתים", "בתוך",
"בתחנה" and "לבנות" are not. Girls' names only take the prefixes ו and ל (so "מרות", "כרות",
"משרה" stay clean). Niqqud is ignored.

A finding that is not about a person or banned content (like "אותיות לבנות") goes into the
EXCEPTION lists below, with a short reason. Do not add inline "ignore" markers: every exception
lives in this file so it can be reviewed.

Not scanned: docs/plan/ (the design documents), docs/AGENT_BRIEF.md and CLAUDE.md (they state the
rules and must name the banned words), this file, CREDITS.md and license files (legal text),
addons/ (third-party code), .git/, .godot/, build/, dist/.

Also reported, as warnings only (no failure unless --strict): Hebrew letters inside .gd, .tscn,
.tres or .gdshader files. Player-facing text belongs in localization/strings.csv via tr("KEY").

Usage:
  python3 tools/content_check.py               scan the project, exit 1 on any finding
  python3 tools/content_check.py PATH [PATH]   scan only these files or folders
  python3 tools/content_check.py --self-test   run the built-in matcher tests
  python3 tools/content_check.py --strict      hard-coded Hebrew in code/scenes also fails

Standard library only. Exit codes: 0 clean, 1 findings (or failed self-test), 2 bad arguments.
"""

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

SCAN_EXTENSIONS = {
    ".csv", ".json", ".tres", ".tscn", ".gd", ".gdshader", ".md", ".txt", ".cfg", ".svg", ".ps1", ".py",
    ".godot",
}
HEBREW_IN_CODE_EXTENSIONS = {".gd", ".tscn", ".tres", ".gdshader"}
SKIP_DIRS = {".git", ".godot", ".import", "build", "dist", "android", "addons", "__pycache__", "node_modules"}
# Paths relative to the project root, with "/" separators.
SKIP_PATHS = {
    "docs/plan",            # design documents (they discuss the rules)
    "docs/AGENT_BRIEF.md",  # rules for agents, names the banned words on purpose
    "CLAUDE.md",            # rules, names the banned words on purpose
    "CREDITS.md",           # legal attribution text
    "tools/content_check.py",  # this file holds the word lists
}
SKIP_FILE_PATTERNS = [re.compile(r"^(OFL|LICENSE|LICENCE|COPYING)", re.IGNORECASE)]

# ---------------------------------------------------------------------------------------------
# Hebrew word lists. Plain words, no niqqud, no prefixes (prefixes are handled by the matcher).
# ---------------------------------------------------------------------------------------------

HE_WOMEN = {
    "אישה", "אשה", "אשת", "אשתו", "אשתי", "אשתך", "נשים", "נשות", "נשי", "נשיות", "נקבה", "נקבות",
    "בת", "בנות", "בתו", "בתך", "בנותיו", "בנותיה", "ילדה", "ילדות", "ילדונת", "נערה", "נערות",
    "תינוקת", "בחורה", "בחורות", "גברת", "גברות", "גבירה", "גבירותיי",
    "אמא", "אימא", "אמו", "אמך", "אמהות", "סבתא", "סבתות", "סבתו", "דודה", "דודות", "דודתו", "דודנית",
    "אחות", "אחיות", "אחותו", "אחותי", "אחותך", "נכדה", "נכדות", "כלה", "אלמנה", "פילגש", "בעלה",
    "מלכה", "נסיכה", "נסיכות", "רעיה", "רעייתו", "רבנית", "נזירה", "כוהנת", "מכשפה",
    "שוטרת", "שוטרות", "קצינה", "קצינות", "בלשית", "שופטת", "פקידה", "מזכירה", "מלצרית", "רופאה",
    "רופאות", "מורות", "תלמידה", "תלמידות", "שכנה",
}

HE_GIRLS_NAMES = {
    "שרה", "רבקה", "רחל", "לאה", "אסתר", "דבורה", "יעל", "מיכל", "נועה", "תמר", "שירה", "מאיה",
    "אביגיל", "הדס", "רות", "רותי", "דינה", "חוה", "בתיה", "צביה", "אפרת", "אודליה", "טליה", "ליאת",
    "שלומית", "יהודית", "אלישבע", "ציפי", "ציפורה", "סיגל", "אורלי", "גלית", "רונית", "זהבה", "רינת",
    "שרית", "לימור", "אביטל", "אסנת", "פזית", "אילנה", "אורית", "אורנה", "ענבל", "הילה", "רינה",
    "נעמה", "הודיה", "תהילה", "אנה", "שושנה", "חגית", "יוכבד", "מרגלית", "אהובה", "יפית",
    "יערה", "אדל", "ליה", "מרי", "מריה", "ג'ני", "ג'סיקה", "סופיה", "אמילי", "אוליביה", "ג'וליה",
    "אנג'לה", "ננסי", "לינדה", "ג'ניפר", "ברברה", "סוזן", "ליזה", "קתרין", "אליזבת",
}

HE_GAMBLING = {
    "הימור", "הימורים", "הימר", "להמר", "מהמר", "מהמרים", "קזינו", "רולטה", "פוקר", "ג'קפוט", "לוטו",
    "טוטו", "הגרלה", "הגרלות", "בינגו",
}

HE_RELIGION = {
    "כנסייה", "כנסיה", "כנסיות", "כנסיית", "מסגד", "מסגדים", "מקדש", "מקדשים", "קתדרלה", "מנזר",
    "מנזרים", "כומר", "כמרים", "אימאם", "תפילה", "תפילות", "להתפלל", "מתפלל", "מתפללים", "התפלל",
    "התפללו", "אלוהים", "אלוקים", "אלהים", "צלב", "צלבים", "קדוש", "קדושים", "תורה", "דת", "דתי",
    "דתיים", "דתית", "שבת", "שבתות", "חנוכה", "פורים", "פסח", "סוכות", "כיפור", "מצווה", "ישו",
    "נוצרי", "נוצרים", "מוסלמי", "מוסלמים", "חזן",
}

HE_ALCOHOL = {
    "אלכוהול", "אלכוהולי", "אלכוהוליים", "בירה", "בירות", "יין", "יינות", "וודקה", "ויסקי", "וויסקי",
    "שיכור", "שיכורים", "שתוי", "שתויים", "פאב", "פאבים", "מבושם", "קוקטייל", "שמפניה", "ערק",
}

HE_DRUGS = {
    "סמים", "קוקאין", "הרואין", "מריחואנה", "קנאביס", "חשיש", "מסומם", "מסוממים", "גראס", "אקסטזי",
}

HE_HOSTAGES = {"ערובה"}

HE_GORE = {"דם", "דימום", "מדמם", "מדממים", "גופה", "גופות", "גוויה", "גוויות"}

HE_BRANDS = {
    "פורד", "שברולט", "טויוטה", "מרצדס", "הונדה", "סובארו", "טסלה", "פולקסווגן", "יונדאי", "מאזדה",
    "ניסאן", "פיאט", "פיג'ו", "רנו", "קרייזלר", "קדילק", "דודג'", "קיה", "פפסי", "מקדונלדס",
    "מקדונלד'ס", "נייקי", "אדידס",
}

# Phrases (matched with spaces, hyphens or maqaf between the words; the first word may take a prefix).
HE_PHRASES = {
    "religion": [
        "בית כנסת", "בית הכנסת", "בתי כנסת", "בתי הכנסת", "בית תפילה", "בתי תפילה", "בית מקדש",
        "חזר בתשובה", "חזרו בתשובה", "חוזר בתשובה", "חוזרים בתשובה", "בעל תשובה", "בעלי תשובה",
        "ראש השנה", "יום כיפור", "בר מצווה",
    ],
    "gambling": ["מכונת מזל", "מכונות מזל"],
    "alcohol": ["משקה חריף", "משקאות חריפים", "משקאות אלכוהוליים"],
    "drugs": ["מנת יתר"],
    "hostages": ["בני ערובה", "בן ערובה"],
    "brands": ["קוקה קולה"],
}

# Whole tokens (with or without prefixes) that look like a banned word but are fine. Reason first.
HE_EXCEPTION_TOKENS = {
    "לבנות",    # "to build" / "white (plural)", as in "אותיות לבנות"
    "בתוך",     # "inside"
    "בתחנה",    # "in the station"
    "בתים",     # "houses"
    "בתי",      # "houses of" (בתי ספר, בתי קפה)
    "לשבת",     # "to sit"
    "שבתו",     # "his sitting"
    "בילדות",   # "in childhood"
    "מילדות",   # "since childhood"
    "בנערות",   # "in youth"
    "משרה",     # "job, position"
    "מיין",     # "sort" (imperative), as in "מיין לפי"
}

# Phrases removed from a line before matching. Reason first.
HE_EXCEPTION_PHRASES = [
    "אותיות לבנות",  # white letters
    "בבת אחת",       # "all at once"
    "מיכל דלק",      # fuel tank
    "מיכל מים",      # water tank
    "מיכל גז",       # gas tank
    "עץ תמר",        # date palm
    "עצי תמר",       # date palms
]

# ---------------------------------------------------------------------------------------------
# English word lists (lower case). Tokens are split on non-letters and on camelCase humps,
# so "npc_woman_01" and "PoliceWoman" are both found.
# ---------------------------------------------------------------------------------------------

EN_WOMEN = {
    "woman", "women", "girl", "girls", "girlfriend", "girlfriends", "lady", "ladies", "female", "females",
    "mother", "mothers", "mom", "moms", "mum", "mommy", "mama", "grandma", "grandmother", "granny",
    "aunt", "aunts", "auntie", "sister", "sisters", "wife", "wives", "daughter", "daughters", "niece",
    "nieces", "bride", "brides", "queen", "queens", "princess", "duchess", "madam", "madame", "mistress",
    "waitress", "actress", "hostess", "stewardess", "policewoman", "policewomen", "businesswoman",
    "businesswomen", "she", "her", "hers", "herself", "mrs", "nun", "nuns", "widow", "heroine",
    "housewife", "maid", "maiden", "feminine", "schoolgirl", "schoolgirls",
}

EN_GIRLS_NAMES = {
    "mary", "sarah", "jessica", "emily", "emma", "olivia", "sophia", "sophie", "isabella", "charlotte",
    "amelia", "abigail", "elizabeth", "jennifer", "linda", "patricia", "barbara", "susan", "nancy",
    "karen", "lisa", "betty", "helen", "sandra", "donna", "carol", "ruth", "michelle", "laura",
    "kimberly", "deborah", "rachel", "rebecca", "anna", "maria", "julia", "alice", "lucy", "chloe",
    "zoe", "hannah", "ellie", "katie", "kate", "jane", "janet", "judy", "julie", "angela", "monica",
    "nicole", "natalie", "tina", "wendy", "diana", "eva", "ella", "bella", "esther", "miriam", "leah",
    "noa", "tamar", "yael", "michal", "shira", "maya", "naomi",
}

EN_GAMBLING = {
    "gamble", "gambling", "gambler", "gamblers", "bet", "bets", "betting", "wager", "wagers", "casino",
    "casinos", "lottery", "lotto", "poker", "roulette", "jackpot", "blackjack", "bookie", "bookmaker",
}

EN_RELIGION = {
    "church", "churches", "mosque", "mosques", "synagogue", "synagogues", "temple", "temples",
    "cathedral", "chapel", "monastery", "convent", "priest", "priests", "rabbi", "rabbis", "imam",
    "pray", "prayer", "prayers", "praying", "god", "gods", "bible", "torah", "koran", "quran",
    "christmas", "easter", "ramadan", "hanukkah", "chanukah", "passover", "religion", "religious",
    "holy", "saint", "jesus", "christian", "muslim", "crucifix", "shabbat", "sabbath",
}

EN_ALCOHOL = {
    "alcohol", "alcoholic", "beer", "beers", "wine", "wines", "vodka", "whiskey", "whisky", "liquor",
    "booze", "drunk", "drunken", "tipsy", "pub", "pubs", "tavern", "brewery", "cocktail", "cocktails",
    "champagne", "tequila", "rum", "gin", "brandy", "bourbon",
}

EN_DRUGS = {
    "drug", "drugs", "cocaine", "heroin", "marijuana", "cannabis", "meth", "methamphetamine", "narcotic",
    "narcotics", "overdose", "opium", "lsd",
}

EN_HOSTAGES = {"hostage", "hostages"}

EN_GORE = {"blood", "bloody", "gore", "gory", "corpse", "corpses"}

EN_BRANDS = {
    "ford", "chevrolet", "chevy", "toyota", "mercedes", "bmw", "honda", "subaru", "tesla", "volkswagen",
    "hyundai", "mazda", "nissan", "peugeot", "renault", "chrysler", "cadillac", "lexus", "porsche",
    "ferrari", "lamborghini", "cocacola", "pepsi", "mcdonald", "mcdonalds", "nike", "adidas",
    "starbucks", "walmart",
}

EN_PHRASES = {
    "gambling": ["slot machine", "slot machines", "black jack"],
    "gore": ["dead body", "dead bodies"],
    "brands": ["coca cola", "crown victoria"],
}

EN_EXCEPTION_TOKENS: set[str] = set()

# ---------------------------------------------------------------------------------------------
# Matcher
# ---------------------------------------------------------------------------------------------

HEBREW_LETTER = "א-ת"
NIQQUD_RE = re.compile("[֑-ׇֽֿׁׂׅׄ]")
HEBREW_TOKEN_RE = re.compile(f"[{HEBREW_LETTER}]+(?:['׳״\"][{HEBREW_LETTER}]+)*")
HEBREW_ANY_RE = re.compile(f"[{HEBREW_LETTER}]")
ENGLISH_TOKEN_RE = re.compile(r"[A-Z]?[a-z]+|[A-Z]+(?![a-z])")
SEPARATORS_RE = re.compile("[־_\\-]+")
SPACES_RE = re.compile(r"\s+")
GERESH_RE = re.compile("[׳’`]")
GERSHAYIM_RE = re.compile("[״“”]")

# Godot ids, uids and binary blobs can spell short words by chance: remove them first.
NOISE_RES = [
    re.compile(r"uid://[a-z0-9]+"),
    re.compile(r'\bid="[^"]*"'),
    re.compile(r'(?:ExtResource|SubResource)\("[^"]*"\)'),
    re.compile(r"Packed(?:Byte|Int32|Int64|Float32|Float64|Vector2|Vector3|Color)Array\([^)]*\)"),
    re.compile(r"[A-Za-z0-9+/=]{40,}"),
]


def _prefixes(full: bool) -> list[str]:
    """Prefix strings a Hebrew word may carry: ו? (ש|כש)? (ה|ב|כ|ל|מ|מה)? - or only ו/ל for names."""
    if not full:
        return ["", "ו", "ל", "ול"]
    result: set[str] = set()
    for vav in ("", "ו"):
        for she in ("", "ש", "כש"):
            for last in ("", "ה", "ב", "כ", "ל", "מ", "מה"):
                result.add(vav + she + last)
    return sorted(result, key=len)


FULL_PREFIXES = _prefixes(True)
NAME_PREFIXES = _prefixes(False)

HE_WORD_LISTS: list[tuple[str, set[str], list[str]]] = [
    ("women", HE_WOMEN, FULL_PREFIXES),
    ("girls_name", HE_GIRLS_NAMES, NAME_PREFIXES),
    ("gambling", HE_GAMBLING, FULL_PREFIXES),
    ("religion", HE_RELIGION, FULL_PREFIXES),
    ("alcohol", HE_ALCOHOL, FULL_PREFIXES),
    ("drugs", HE_DRUGS, FULL_PREFIXES),
    ("hostages", HE_HOSTAGES, FULL_PREFIXES),
    ("gore", HE_GORE, FULL_PREFIXES),
    ("brands", HE_BRANDS, NAME_PREFIXES),
]

EN_WORD_LISTS: list[tuple[str, set[str]]] = [
    ("women", EN_WOMEN),
    ("girls_name", EN_GIRLS_NAMES),
    ("gambling", EN_GAMBLING),
    ("religion", EN_RELIGION),
    ("alcohol", EN_ALCOHOL),
    ("drugs", EN_DRUGS),
    ("hostages", EN_HOSTAGES),
    ("gore", EN_GORE),
    ("brands", EN_BRANDS),
]

HE_PREFIX_PATTERN = "(?:ו?(?:ש|כש)?(?:ה|ב|כ|ל|מ|מה)?)"


def _normalize_hebrew(text: str) -> str:
    text = NIQQUD_RE.sub("", text)
    text = GERESH_RE.sub("'", text)
    return GERSHAYIM_RE.sub('"', text)


def _phrase_regex(phrase: str, hebrew: bool) -> re.Pattern[str]:
    words = [re.escape(word) for word in phrase.split()]
    body = r"[\s]+".join(words)
    if hebrew:
        return re.compile(f"(?<![{HEBREW_LETTER}]){HE_PREFIX_PATTERN}{body}(?![{HEBREW_LETTER}])")
    return re.compile(rf"(?<![A-Za-z]){body}(?![A-Za-z])", re.IGNORECASE)


HE_PHRASE_RES = [(cat, p, _phrase_regex(p, True)) for cat, items in HE_PHRASES.items() for p in items]
EN_PHRASE_RES = [(cat, p, _phrase_regex(p, False)) for cat, items in EN_PHRASES.items() for p in items]
HE_EXCEPTION_PHRASE_RES = [_phrase_regex(p, True) for p in HE_EXCEPTION_PHRASES]


def _match_hebrew_token(token: str) -> tuple[str, str] | None:
    """Returns (category, word) when the token is a banned word, maybe behind prefixes."""
    if token in HE_EXCEPTION_TOKENS:
        return None
    # An exact match wins over a prefix reading ("שבת" is religion, not ש + בת).
    for category, words, _prefix_list in HE_WORD_LISTS:
        if token in words:
            return category, token
    for category, words, prefix_list in HE_WORD_LISTS:
        for prefix in prefix_list:
            if not prefix or not token.startswith(prefix) or len(token) <= len(prefix):
                continue
            stem = token[len(prefix):]
            if stem in HE_EXCEPTION_TOKENS:
                return None
            if stem in words:
                return category, stem
    return None


def _match_english_token(token: str) -> tuple[str, str] | None:
    lower = token.lower()
    if lower in EN_EXCEPTION_TOKENS:
        return None
    for category, words in EN_WORD_LISTS:
        if lower in words:
            return category, lower
    return None


def check_line(line: str, strip_noise: bool = False) -> list[tuple[str, str]]:
    """Returns the findings of one line as (category, matched word)."""
    if strip_noise:
        for noise in NOISE_RES:
            line = noise.sub(" ", line)
    text = _normalize_hebrew(line)
    spaced = SPACES_RE.sub(" ", SEPARATORS_RE.sub(" ", text))
    for exception in HE_EXCEPTION_PHRASE_RES:
        spaced = exception.sub(" ", spaced)
    findings: list[tuple[str, str]] = []
    for category, phrase, regex in HE_PHRASE_RES + EN_PHRASE_RES:
        if regex.search(spaced):
            findings.append((category, phrase))
            spaced = regex.sub(" ", spaced)
    for token in HEBREW_TOKEN_RE.findall(spaced):
        found = _match_hebrew_token(token)
        if found:
            findings.append(found)
    for token in ENGLISH_TOKEN_RE.findall(spaced):
        found = _match_english_token(token)
        if found:
            findings.append(found)
    return findings


def _relative(path: Path) -> str:
    try:
        return path.resolve().relative_to(ROOT).as_posix()
    except ValueError:
        return path.as_posix()


def _is_skipped(path: Path) -> bool:
    relative = _relative(path)
    for skip in SKIP_PATHS:
        if relative == skip or relative.startswith(skip + "/"):
            return True
    if any(part in SKIP_DIRS for part in Path(relative).parts[:-1]):
        return True
    return any(pattern.match(path.name) for pattern in SKIP_FILE_PATTERNS)


def iter_files(paths: list[Path]):
    for base in paths:
        if base.is_file():
            if not _is_skipped(base):
                yield base
            continue
        for path in sorted(base.rglob("*")):
            if not path.is_file() or _is_skipped(path):
                continue
            if path.suffix.lower() in SCAN_EXTENSIONS or path.name == "project.godot":
                yield path


def scan_file(path: Path) -> tuple[list[str], list[str]]:
    """Returns (findings, warnings) as printable lines."""
    findings: list[str] = []
    warnings: list[str] = []
    try:
        content = path.read_text(encoding="utf-8-sig", errors="replace")
    except OSError as error:
        return [f"{_relative(path)}: cannot read ({error})"], []
    suffix = path.suffix.lower()
    strip_noise = suffix in {".tscn", ".tres", ".gd", ".svg", ".godot", ".cfg"}
    for number, line in enumerate(content.splitlines(), start=1):
        for category, word in check_line(line, strip_noise):
            findings.append(f"{_relative(path)}:{number}: [{category}] {word}  |  {line.strip()[:120]}")
        if suffix in HEBREW_IN_CODE_EXTENSIONS and HEBREW_ANY_RE.search(line):
            warnings.append(
                f"{_relative(path)}:{number}: Hebrew text in code/scene - use a key in "
                f"localization/strings.csv and tr()  |  {line.strip()[:80]}"
            )
    return findings, warnings


# ---------------------------------------------------------------------------------------------
# Self-test
# ---------------------------------------------------------------------------------------------

SELF_TEST_FLAGGED = [
    "אישה", "הבנות שיחקו", "ובת", "לאמא", "סבתא", "גברת כהן", "שוטרת", "השוטרות", "שרה", "ולנועה",
    "הימור", "ההימורים", "בית הכנסת", "לבית-הכנסת", "חזרו בתשובה", "קזינו", "בירה", "סמים",
    "בני ערובה", "בשבת", "שבת", "דם על הרצפה", "מכונות מזל", "בַּת", "ג'ני", "ג׳ני", "קוקה קולה",
    "girl", "PoliceWoman", "npc_woman_01", "beer_bottle", "her car", "Slot Machine", "casino_sign",
    "Ford", "SHE",
]
SELF_TEST_CLEAN = [
    "לבנות בית", "אותיות לבנות", "בתוך הרכב", "בתחנה", "בתים", "בתי ספר", "לשבת", "בבת אחת", "משרה",
    "מרות", "כרות", "אדם", "חנה ליד הבית", "רב", "שמת", "מיכל דלק", "בילדות", "רחוב 4 – בדיקה 123",
    "כאן שלום מהמוקד. ניידת אחת, קיבלת?", "המכולת של שאול", "שלוש ריצות: נמוך, בינוני, גבוה",
    "מיין לפי שעה", "למיין", "together", "other", "alphabet", "engine", "login", "Godot", "shelter", "uid://abcher",
    '[ext_resource type="Script" id="1_her2x"]', "SubResource(\"Mesh_she5k\")", "BENCH_LOW_1",
    "theme_ready", "brothers", "gender", "messages",
]


def self_test() -> int:
    failures = 0
    for sample in SELF_TEST_FLAGGED:
        if not check_line(sample, strip_noise=True):
            print(f"self-test FAIL: not flagged: {sample}")
            failures += 1
    for sample in SELF_TEST_CLEAN:
        found = check_line(sample, strip_noise=True)
        if found:
            print(f"self-test FAIL: flagged {found}: {sample}")
            failures += 1
    total = len(SELF_TEST_FLAGGED) + len(SELF_TEST_CLEAN)
    if failures:
        print(f"content_check self-test: {failures} of {total} cases failed")
        return 1
    print(f"content_check self-test: all {total} cases passed")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("paths", nargs="*", type=Path, help="files or folders (default: the project)")
    parser.add_argument("--self-test", action="store_true", help="run the built-in matcher tests")
    parser.add_argument("--strict", action="store_true", help="Hebrew text in code/scenes also fails")
    parser.add_argument("--quiet", action="store_true", help="do not print warnings")
    args = parser.parse_args()

    if args.self_test:
        return self_test()

    paths = args.paths or [ROOT]
    for path in paths:
        if not path.exists():
            print(f"content_check: no such path: {path}", file=sys.stderr)
            return 2

    findings: list[str] = []
    warnings: list[str] = []
    file_count = 0
    for path in iter_files(paths):
        file_count += 1
        file_findings, file_warnings = scan_file(path)
        findings.extend(file_findings)
        warnings.extend(file_warnings)

    for line in findings:
        print(line)
    if warnings and not args.quiet:
        for line in warnings:
            print(f"warning: {line}")
    failed = bool(findings) or (args.strict and bool(warnings))
    print(
        f"content_check: {file_count} files, {len(findings)} finding(s), {len(warnings)} warning(s)"
        + (" - FAILED" if failed else " - OK")
    )
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
