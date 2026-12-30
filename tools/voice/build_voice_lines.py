#!/usr/bin/env python3
"""Rebuilds data/voice/voice_lines.csv (CLAUDE.md 7.10) from the game texts.

Columns: line_id,text_key,speak_text,speaker,speak_override
  line_id        lower-case text key (one WAV per line: user://voice/<line_id>.wav)
  text_key       the subtitle key in localization/strings.csv (the subtitle is always shown)
  speak_text     what the Windows Hebrew voice says, made here from the subtitle: {player} and call signs
                 and street numbers spelled out, quote marks and brackets removed, a few words with vowel
                 marks so the voice reads them right (SPELLING below)
  speaker        voice profile (data/voice/voice_profiles.json): pitch and speed
  speak_override hand-written text that wins over speak_text (kept between runs; edit this column)

Which lines get a voice:
  - every text key of data/dialogues.csv and data/dialogues/*.csv (speaker from there; so a mission author
    writes no voice rows, only an override in data/voice/parts/<area>.csv when a word is read wrong),
  - radio protocol: RADIO_ACK_*, RADIO_NO_UNITS (RadioSystem acks, dispatcher answers),
  - the player's shouts PLAYER_SHOUT_*,
  - every row of data/voice/parts/*.csv (other areas add their lines there: line_id,text_key,speak_text,
    speaker[,speak_override]; an empty speak_text is made from the subtitle here),
  - rows already in voice_lines.csv whose key still exists,
  - per-speaker lines: keys any partner or officer may say (PER_PARTNER_KEYS: the AI's reports, its chase
    request, the kid line; the acks of radio commands that more than one unit answers, data/radio/
    commands.json; the request acks) get one line per partner of data/radio/units.json (kind "partner"),
    line_id <key>__<partner>, made with his own speed and pitch (and {unit} spelled as his call sign, if the
    subtitle has one), then one line for every other unit, line_id <key>, speaker "officer" (only without
    {unit}). A partner's line without its own speak_override takes the override of the line for other units.
    A row of data/voice/parts for such a key with a partner as speaker is covered by his own line; a row with
    another speaker replaces the line for every other unit. AudioDirector plays the line of the unit that
    speaks (RadioSystem picks lines by key only).
A subtitle with another placeholder than {player} (and {unit} in per-partner lines) cannot be one recorded
sentence: it is skipped unless it has a speak_override. Order = generation priority (shouts, chapter-0
dialogue, radio protocol, per-speaker lines, chapter 1, parts).
Characters of data/characters/people.json without a profile get one in data/voice/voice_profiles.json (pitch from
there; boys are "spy": subtitles only until the ear test).
Run from the repo root:  python3 tools/voice/build_voice_lines.py [--check]
  --check  only reports whether the file would change (exit 1 if it would).
"""
import csv
import glob
import io
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
STRINGS = os.path.join(ROOT, "localization", "strings.csv")
STRING_PARTS = os.path.join(ROOT, "localization", "parts", "*.csv")
DIALOGUES = os.path.join(ROOT, "data", "dialogues.csv")
DIALOGUE_PARTS = os.path.join(ROOT, "data", "dialogues", "*.csv")
PEOPLE = os.path.join(ROOT, "data", "characters", "people.json")
PROFILES = os.path.join(ROOT, "data", "voice", "voice_profiles.json")
VOICE_LINES = os.path.join(ROOT, "data", "voice", "voice_lines.csv")
VOICE_PARTS = os.path.join(ROOT, "data", "voice", "parts", "*.csv")
UNITS = os.path.join(ROOT, "data", "radio", "units.json")
COMMANDS = os.path.join(ROOT, "data", "radio", "commands.json")
HEADER = ["line_id", "text_key", "speak_text", "speaker", "speak_override"]

PLAYER_CALL_SIGN = "נשר 1"
# The officer himself is written "player" in the dialogues (RadioSystem.UNIT_ALIASES).
SPEAKER_ALIASES = {"player": "nesher_1"}
# The counting form of a number, as a radio operator reads "נשר 3" or "רחוב 9".
NUMBER_WORDS = {
    "0": "אפס", "1": "אחת", "2": "שתיים", "3": "שלוש", "4": "ארבע", "5": "חמש", "6": "שש", "7": "שבע",
    "8": "שמונה", "9": "תשע", "10": "עשר", "11": "אחת־עשרה", "12": "שתים־עשרה", "13": "שלוש־עשרה",
    "14": "ארבע־עשרה", "15": "חמש־עשרה", "16": "שש־עשרה", "17": "שבע־עשרה", "18": "שמונה־עשרה",
    "19": "תשע־עשרה", "20": "עשרים",
}
# Words after which a number is read in the counting form.
NUMBER_AFTER = ["נשר", "רחוב", "ניידת", "מצלמה", "שער", "מחסן"]
# Whole words (with optional prefix letters) the voice reads wrong without vowel marks.
SPELLING = {
    "מוקד": "מוֹקֵד",
    "עבור": "עֲבוֹר",
}
PREFIX_LETTERS = "ובהלמשכ"
QUOTE_MARKS = ["״", "׳", '"', "'", "“", "”", "‘", "’"]
# Speakers by key (when dialogues.csv does not say).
SPEAKER_BY_KEY = {
    "RADIO_NO_UNITS": "dispatch",
    "RADIO_ACK_PLATE_CHECK": "dispatch",
    "RADIO_ACK_AMBULANCE": "dispatch",
    "RADIO_ACK_OFFICER_DOWN": "dispatch",
    "RADIO_ACK_K9": "meir",
    "RADIO_ACK_EXECUTING": "rafi",
    "RADIO_ACK_CONTINUE_PATROL": "rafi",
}
SPEAKER_BY_PREFIX = [("PLAYER_SHOUT_", "nesher_1"), ("DISPATCH_", "dispatch"), ("RADIO_ACK_", "officer")]
RADIO_KEY_PATTERN = re.compile(r"^(RADIO_ACK_[A-Z0-9_]+|RADIO_NO_UNITS)$")
SHOUT_KEY_PATTERN = re.compile(r"^PLAYER_SHOUT_[A-Z0-9_]+$")
PLACEHOLDER = re.compile(r"\{[a-z_]+\}")
# Subtitles that every partner may say (the speaking unit fills {unit}): one line per partner.
PER_PARTNER_KEYS = re.compile(r"^(AI_PARTNER_[A-Z0-9_]+|AI_REQ_[A-Z0-9_]+|AI_KID_TAKEN_[A-Z0-9_]+)$")
VARIANT_SEPARATOR = "__"
# Speaker of the line every other unit says (recruited officers): data/voice/voice_profiles.json.
OTHER_UNITS_SPEAKER = "officer"
# Acks of a radio request (RadioSystem.answer_request): said by whichever unit asked.
REQUEST_ACK_KEYS = ["RADIO_ACK_EXECUTING", "RADIO_ACK_CONTINUE_PATROL"]
# Command recipients that may be more than one unit (commands.json).
SHARED_RECIPIENTS = {"all", "partners", "unit"}


def read_csv_rows(path):
    with open(path, encoding="utf-8", newline="") as handle:
        return [row for row in csv.reader(handle) if row and any(cell.strip() for cell in row)]


def load_strings():
    texts = {}
    for path in [STRINGS] + sorted(glob.glob(STRING_PARTS)):
        if not os.path.exists(path):
            continue
        for row in read_csv_rows(path)[1:]:
            if len(row) >= 2 and row[0].strip() and row[0].strip() not in texts:
                texts[row[0].strip()] = row[1]
    return texts


def spell_numbers(text):
    for word in NUMBER_AFTER:
        pattern = re.compile(r"(?<![֐-׿])([" + PREFIX_LETTERS + r"]?" + word + r") (\d{1,2})(?!\d)")
        text = pattern.sub(lambda m: m.group(1) + " " + NUMBER_WORDS.get(m.group(2), m.group(2)), text)
    return text


def apply_spelling(text):
    for plain, marked in SPELLING.items():
        pattern = re.compile(r"(?<![֐-׿])([" + PREFIX_LETTERS + r"]?)" + plain + r"(?![֐-׿])")
        text = pattern.sub(lambda m: m.group(1) + marked, text)
    return text


def load_partners(texts):
    """[(unit id, call sign text)] of the partners in data/radio/units.json, in file order."""
    if not os.path.exists(UNITS):
        return []
    with open(UNITS, encoding="utf-8") as handle:
        units = json.load(handle).get("units", [])
    partners = []
    for unit in units:
        if unit.get("kind") == "partner" and unit.get("id"):
            partners.append((unit["id"], texts.get(unit.get("call_sign_key", ""), "")))
    return partners


def load_shared_ack_keys(partners):
    """Ack keys that more than one unit may say: the request acks and the acks of radio commands sent to all,
    the partners, a patrol unit or more than one partner (commands.json)."""
    keys = set(REQUEST_ACK_KEYS)
    if not os.path.exists(COMMANDS):
        return keys
    with open(COMMANDS, encoding="utf-8") as handle:
        commands = json.load(handle).get("commands", [])
    partner_ids = {unit_id for unit_id, _call_sign in partners}
    for command in commands:
        ack = command.get("ack_key", "")
        recipients = set(command.get("recipients", []))
        if ack and not command.get("reply_from") and (recipients & SHARED_RECIPIENTS or len(recipients & partner_ids) > 1):
            keys.add(ack)
    return keys


def make_speak_text(subtitle, unit_call_sign=None):
    """What the voice says for a subtitle (None if it has a placeholder that cannot be recorded)."""
    text = subtitle.replace("{player}", PLAYER_CALL_SIGN)
    if unit_call_sign:
        text = text.replace("{unit}", unit_call_sign)
    if PLACEHOLDER.search(text):
        return None
    for mark in QUOTE_MARKS:
        text = text.replace(mark, "")
    text = text.replace("(", "").replace(")", "").replace("[", "").replace("]", "")
    text = text.replace("...", ",").replace("…", ",")
    text = spell_numbers(text)
    text = apply_spelling(text)
    return re.sub(r"\s+", " ", text).strip()


def speaker_for(key, dialogue_speakers, existing):
    if key in dialogue_speakers:
        return SPEAKER_ALIASES.get(dialogue_speakers[key], dialogue_speakers[key])
    if key in existing and existing[key].get("speaker"):
        return existing[key]["speaker"]
    if key in SPEAKER_BY_KEY:
        return SPEAKER_BY_KEY[key]
    for prefix, speaker in SPEAKER_BY_PREFIX:
        if key.startswith(prefix):
            return speaker
    return "officer"


def load_existing():
    """(text_key -> row, line_id -> row) of the current voice_lines.csv; row = {line_id, speak_text, speaker,
    speak_override}. Per-partner rows are only in the second map. A file without the speak_override column
    (the first run) keeps its hand-written speak_text as the override."""
    by_key = {}
    by_id = {}
    if not os.path.exists(VOICE_LINES):
        return by_key, by_id
    rows = read_csv_rows(VOICE_LINES)
    if not rows:
        return by_key, by_id
    has_override = len(rows[0]) >= 5 and rows[0][4].strip() == "speak_override"
    for row in rows[1:]:
        if len(row) < 4:
            continue
        override = row[4].strip() if has_override and len(row) >= 5 else row[2].strip()
        entry = {
            "line_id": row[0].strip(), "speak_text": row[2].strip(), "speaker": row[3].strip(),
            "speak_override": override,
        }
        by_id[entry["line_id"]] = entry
        if VARIANT_SEPARATOR not in entry["line_id"]:
            by_key[row[1].strip()] = entry
    return by_key, by_id


def speaker_rows(texts, per_speaker, existing_by_id, partners, skipped):
    """Per per-speaker subtitle (sorted by key): one line per partner, then the line for every other unit
    (none if the subtitle names the speaker's call sign). A lookup by key alone (the last row wins) gets the
    line for every other unit, or else the first partner of units.json."""
    out = []
    for key in sorted(per_speaker):
        lines = [(key.lower() + VARIANT_SEPARATOR + unit_id, unit_id, call_sign or None)
                 for unit_id, call_sign in reversed(partners)]
        lines.append((key.lower(), OTHER_UNITS_SPEAKER, None))
        shared_override = "" if "{unit}" in texts[key] else existing_by_id.get(key.lower(), {}).get("speak_override", "")
        for line_id, speaker, call_sign in lines:
            override = existing_by_id.get(line_id, {}).get("speak_override", "") or shared_override
            auto = make_speak_text(texts[key], call_sign)
            if auto is None and not override:
                if speaker != OTHER_UNITS_SPEAKER:
                    skipped.append((line_id, "placeholder"))
                continue
            if override and auto is not None and override == auto:
                override = ""
            out.append({"line_id": line_id, "text_key": key, "speak_text": auto or override, "speaker": speaker,
                        "speak_override": override})
    return out


def build(texts, existing_maps, partners):
    existing, existing_by_id = existing_maps
    per_speaker = {k for k in texts if PER_PARTNER_KEYS.match(k)} | (load_shared_ack_keys(partners) & set(texts))
    dialogue_rows = []
    for path in [DIALOGUES] + sorted(glob.glob(DIALOGUE_PARTS)):
        if os.path.exists(path):
            dialogue_rows.extend(read_csv_rows(path)[1:])
    dialogue_speakers = {}
    dialogue_order = []
    for row in dialogue_rows:
        if len(row) >= 4:
            key = row[3].strip()
            if key not in dialogue_speakers:
                dialogue_speakers[key] = row[2].strip()
                dialogue_order.append((row[0].strip(), key))
    shouts = sorted(k for k in texts if SHOUT_KEY_PATTERN.match(k))
    radio = sorted(k for k in texts if RADIO_KEY_PATTERN.match(k))
    chapter0 = [k for d, k in dialogue_order if re.match(r"^m0\d_", d)]
    later = [k for d, k in dialogue_order if not re.match(r"^m0\d_", d)]
    first = []
    for key in shouts + chapter0 + radio:
        if key not in first and key not in per_speaker:
            first.append(key)
    ordered = list(first)
    for key in later + list(existing.keys()):
        if key not in ordered and key not in per_speaker:
            ordered.append(key)
    out = []
    skipped = []
    partner_lines = speaker_rows(texts, per_speaker, existing_by_id, partners, skipped)
    partner_ids = {unit_id for unit_id, _call_sign in partners}
    covered = 0
    for index, key in enumerate(ordered):
        if index == len(first):
            out.extend(partner_lines)
            partner_lines = []
        if key not in texts:
            if key in existing:
                skipped.append((key, "key no longer in strings"))
            continue
        old = existing.get(key, {})
        override = old.get("speak_override", "")
        auto = make_speak_text(texts[key])
        if auto is None and not override:
            skipped.append((key, "placeholder"))
            continue
        if override and auto is not None and override == auto:
            override = ""
        out.append({
            "line_id": old.get("line_id") or key.lower(), "text_key": key, "speak_text": auto or override,
            "speaker": speaker_for(key, dialogue_speakers, existing), "speak_override": override,
        })
    out.extend(partner_lines)
    seen = {row["line_id"] for row in out}
    for path in sorted(glob.glob(VOICE_PARTS)):
        for row in read_csv_rows(path)[1:]:
            if len(row) < 4 or not row[0].strip():
                continue
            key = row[1].strip()
            if key in per_speaker and row[3].strip() in partner_ids:
                covered += 1
                continue
            if key in per_speaker and row[0].strip() != key.lower():
                skipped.append((row[0].strip(), "part row: the line for other units has the id %s" % key.lower()))
                continue
            part_override = row[4].strip() if len(row) >= 5 else ""
            speak = row[2].strip() or make_speak_text(texts.get(key, "")) or ""
            if not speak and not part_override:
                skipped.append((key, "part row without text"))
                continue
            entry = {"line_id": row[0].strip(), "text_key": key, "speak_text": speak or part_override,
                     "speaker": row[3].strip() or speaker_for(key, dialogue_speakers, existing),
                     "speak_override": part_override}
            if entry["line_id"] in seen:
                out = [entry if r["line_id"] == entry["line_id"] else r for r in out]
            else:
                out.append(entry)
                seen.add(entry["line_id"])
    if covered:
        skipped.append(("data/voice/parts", "%d partner rows are covered by the per-speaker lines" % covered))
    return out, skipped


def sync_profiles(check_only):
    """Adds a voice profile for every character of people.json that has none. True when the file changes."""
    if not os.path.exists(PEOPLE) or not os.path.exists(PROFILES):
        return False
    with open(PEOPLE, encoding="utf-8") as handle:
        people = json.load(handle)["characters"]
    with open(PROFILES, encoding="utf-8") as handle:
        text = handle.read()
    known = json.loads(text)["speakers"]
    lines = []
    for name, person in people.items():
        if name in known:
            continue
        spy = person.get("kind") == "spy"
        pitch = max(float(person.get("pitch", 1.0)), 1.28) if spy else float(person.get("pitch", 1.0))
        speed = 1.1 if person.get("kind") in ("spy", "suspect") else 1.0
        lines.append('\t\t"%s": {"pitch": %s, "speed": %s%s}' % (name, pitch, speed, ', "spy": true' if spy else ""))
    if not lines:
        return False
    if not check_only:
        end = text.rindex("}", 0, text.rindex("}", 0, text.rindex("}")))
        text = text[:end + 1] + ",\n" + ",\n".join(lines) + text[end + 1:]
        json.loads(text)
        with open(PROFILES, "w", encoding="utf-8", newline="") as handle:
            handle.write(text)
        print("%d voice profiles added" % len(lines))
    return True


def to_csv(rows):
    buffer = io.StringIO()
    writer = csv.writer(buffer, lineterminator="\n")
    writer.writerow(HEADER)
    for row in rows:
        writer.writerow([row[name] for name in HEADER])
    return buffer.getvalue()


def main(argv):
    check_only = "--check" in argv
    texts = load_strings()
    rows, skipped = build(texts, load_existing(), load_partners(texts))
    text = to_csv(rows)
    current = open(VOICE_LINES, encoding="utf-8").read() if os.path.exists(VOICE_LINES) else ""
    changed = text != current
    changed = sync_profiles(check_only) or changed
    for key, reason in skipped:
        print("skipped %s: %s" % (key, reason))
    speakers = {}
    for row in rows:
        speakers[row["speaker"]] = speakers.get(row["speaker"], 0) + 1
    print("%d voice lines (%s)" % (len(rows), ", ".join("%s %d" % item for item in sorted(speakers.items()))))
    if check_only:
        print("voice_lines.csv is %s" % ("OUT OF DATE" if changed else "up to date"))
        return 1 if changed else 0
    if changed:
        with open(VOICE_LINES, "w", encoding="utf-8", newline="") as handle:
            handle.write(text)
        print("wrote %s" % os.path.relpath(VOICE_LINES, ROOT))
    else:
        print("no change")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
