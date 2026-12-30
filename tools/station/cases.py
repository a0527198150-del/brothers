"""Evidence, case boards, interrogations, witnesses, spies, informant, hot spots (partE §5, partB §3-5, partA, partC §5)."""
from common import many, s, write_json
from interrogations import SUSPECTS, POOLS, GENERIC

BOSSES = {
    "snake": ("הנחש", "טוני ריבס", "כנופיות רחוב, שוד, גניבות ודמי חסות", [0, 1], 1),
    "baron": ("הברון", "ארתור קליין", "זיוף כסף ופירוק רכבים גנובים", [2], 2),
    "captain": ("הקפטן", "ג'ק מרלו", "הברחות בים, נשק לא חוקי וסחורה גנובה", [3], 3),
    "fox": ("השועל", "ריצ'רד וויין", "שוחד, פריצות וגניבת רכבי יוקרה", [4, 5], 4),
    "shadow": ("הצל", "זהות לא ידועה", "מעל כל המשפחות. מקבל אחוז מכל עסק", [6], 5),
}
# Story evidence: mission -> (points, kind, name, place, note). Every chapter adds up to 80 (partE §5.5).
STORY = {
    "m_1_1": (12, "document", "המחברת השחורה", "המוסך הנטוש, רחוב 11", "רשימה של חנויות שמשלמות דמי חסות. ליד כל שם סכום ויום בשבוע."),
    "m_1_2": (10, "object", "הכסף המסומן של שאול", "המכולת, רחוב 3", "השטרות שרפי סימן נמצאו אצל אדי וולש."),
    "m_1_3": (4, "testimony", "מה שנועם ראה", "מבניין א', רחוב 6", "נועם מכיר כל רכב שחונה בלילה ליד המחסן ברחוב 9."),
    "m_1_4": (6, "object", "שעון מהשוד", "גג בשוק הישן", "שעון גנוב שנפל מהבורח. על הגב שלו חותם של משכון."),
    "m_1_5": (10, "document", "פנקס הקניות של פרנקו", "משכון פרנקו", "כל סחורה גנובה, עם תאריך ועם האות ט'."),
    "m_1_6": (10, "photo", "תמונות מהבאולינג", "רחוב 7", "ריבס ומרקוס באותו שולחן. אי אפשר להכחיש היכרות."),
    "m_1_7": (14, "testimony", "ההודאה של מרקוס", "חדר החקירות", "מרקוס דלגדו: \"הנחש בחר את החנות. אני רק בחרתי את השעה.\""),
    "m_1_8": (6, "object", "מפתחות ממנהרת הניקוז", "סמטת הכובסים", "צרור מפתחות וסירת גומי. דרך המילוט של הנחש."),
    "m_1_9": (8, "clip", "הקלטה מהמלכודת", "השוק הישן", "הקול של ריבס ברור. הוא מבטיח \"חלוקה כמו תמיד\"."),
    "m_2_1": (10, "object", "לוחיות מגרש הגרוטאות", "מגרש הגרוטאות", "32 לוחיות של רכבים גנובים, בתוך תיבת כלים של קובלסקי."),
    "m_2_2": (8, "clip", "קטע מהמצלמה בדיינר", "הדיינר של מק", "הנהג משלם בשטרות חדשים. כולם עם אותו מספר."),
    "m_2_3": (8, "photo", "המשאית הלילית", "קרטוני המזרח", "ארגזים שיוצאים ב-02:00 ולא מופיעים באף תעודת משלוח."),
    "m_2_4": (10, "testimony", "העדות של טום הארפר", "דירה בטוחה", "טום ראה את מכבש הדפוס מאחורי הקיר המזויף."),
    "m_2_5": (6, "object", "ארגז מרכבת המשא", "המסילה", "נייר מיוחד לשטרות, מוסתר מתחת לברזל."),
    "m_2_6": (6, "photo", "תצפית מהארובה", "הארובה המזרחית", "סדר היום של המפעל, שעה אחרי שעה."),
    "m_2_7": (12, "object", "לוחות ההדפסה", "קרטוני המזרח", "ארבעה לוחות נחושת. חמים, אבל שלמים."),
    "m_2_8": (6, "document", "רשימת המחסנים", "דרך המחסנים", "8 מחסנים, ובכל אחד שם של חברה שלא קיימת."),
    "m_2_9": (14, "document", "הספר הכחול", "הרברט פינץ'", "כל תשלום של הברון ב-12 שנים. בעמוד האחרון: \"ה.ג.\", בלי שום פרט."),
    "m_3_1": (8, "photo", "החותם של מכולה 4471", "מסוף המכולות", "מספר החותם לא מתאים לתעודת המשלוח. מישהו פתח אחרי המכס."),
    "m_3_2": (8, "testimony", "השיחה בבר המלחים", "העוגן החלוד", "\"הפקיד עם העט הירוק\" חותם על מה שהקפטן מבקש."),
    "m_3_3": (12, "document", "הטפסים בעט ירוק", "בית המכס", "17 אישורים של הנרי וולס, כולם בלילות בלי בדיקה."),
    "m_3_4": (4, "photo", "סירות בלי אורות", "מול הרציפים", "שלוש סירות, אותו מסלול, אותה שעה."),
    "m_3_5": (8, "object", "ארגז מהנהר", "גשר הנמל", "נזרק מהסירה באמצע המרדף. בתוכו נשק לא חוקי עם מספרים שמחקו."),
    "m_3_6": (10, "testimony", "ההודאה של אוסקר דאן", "חדר החקירות", "דאן העביר לקפטן כל מילה שנאמרה בבר."),
    "m_3_7": (12, "object", "המטען של כוכב הצפון", "רציף 3", "מתחת לשקי הקמח: 4 רכבי יוקרה גנובים וארגזים בלי שם."),
    "m_3_8": (4, "testimony", "הדייגים מספרים", "המעגן", "אחרי הסערה כולם דיברו. הקפטן השאיר אותם לבד בים."),
    "m_3_9": (14, "document", "יומן המשלוחים של מאלון", "מחסן הדגים", "וינס מאלון כתב הכל, כי הקפטן אף פעם לא זוכר."),
    "m_4_1": (8, "object", "הכסף מהבנק הלאומי", "רחוב הבנקים", "סטן קרוגר בא לקחת רק כספת אחת. היא רשומה על וויין אחזקות."),
    "m_4_2": (10, "document", "רשימת הבתים הריקים", "מגן הגבעה", "חברת האבטחה ידעה מי בחופשה, וגם שלחה את הפורצים."),
    "m_4_3": (10, "object", "מפתחות של 11 רכבים", "דרך הנוף", "כולם נגנבו מחניות שמגן הגבעה שמר עליהן."),
    "m_4_4": (10, "clip", "ההקלטה מהסוויטה", "מלון הגרנד, קומה 12", "וויין וסטון מסכמים איך המועצה תצביע."),
    "m_4_5": (12, "testimony", "העדות של סטון", "ביתו של סטון", "חבר המועצה מוכן לספר הכל. בתנאי שישמרו על הבית שלו."),
    "m_4_6": (6, "clip", "מצלמות החניון", "החניון התת-קרקעי", "מזוודה עוברת מרכב לרכב, שלוש פעמים באותו לילה."),
    "m_4_7": (14, "document", "ספר הראיות", "הרכבת התחתית", "פנקס השוחד של השועל, בכתב היד של ויקטור הייל."),
    "m_4_8": (6, "document", "התיק של שמעון שגיא", "אחוזת השועל", "אבא סירב לשוחד. בתחתית כתוב: \"הכל לפי בקשת צ.\""),
    "m_4_9": (4, "testimony", "ישיבת המועצה", "בית העירייה", "ראש העיר הקריא את השמות בקול. אף אחד לא יצא מהאולם."),
    "m_5_1": (12, "document", "ארבעת הספרים", "לוח הראיות", "פעם בחודש, ביום ראשון, הכסף עובר ל\"צ.\" בקילומטר 14 של כביש 9."),
    "m_5_2": (10, "testimony", "ההודאה של טורבו", "כביש 9", "ריי קרטר קיבל כסף כדי שהרעש של המרוצים יסתיר מטוסים."),
    "m_5_3": (8, "object", "ארגז מהמחצבה", "המחצבה", "חומרי נפץ שנרשמו כ\"הושמדו\". החתימה מהמטה."),
    "m_5_4": (10, "clip", "השידור המפוענח", "מגדל הרדיו", "פיליקס גרין שידר הוראות. הקול בצד השני מוכר."),
    "m_5_5": (14, "document", "הטלפון של פרייס", "חניית המטה המחוזי", "העוזר של גרייבס העביר כל מבצע שלך, שעה לפני שיצאת."),
    "m_5_6": (10, "photo", "מטוס בלי תוכנית טיסה", "שדה התעופה", "על הזנב אין מספר. על הארגזים יש חותמת של צריח שחור."),
    "m_5_8": (4, "testimony", "כל העיר מעידה", "כל השכונות", "אנשים שפחדו 15 שנה נתנו שמות."),
    "m_5_9": (12, "object", "חדר הפיקוד בבונקר", "הבסיס הנטוש", "לוח שחמט, חסר בו הצריח השחור. ומפה של התחנה שלך."),
}
# Evidence other systems hand in by id: id -> (kind, points, needs lab, name, note)
GENERIC_EVIDENCE = {
    "fingerprint": ("fingerprint", 2, "fingerprint", "טביעת אצבע", "אבקה, מדבקה, מעטפה. עכשיו צריך השוואה במעבדה."),
    "shell": ("object", 2, "shell", "תרמיל", "תרמיל שנמצא בזירה. המעבדה יודעת מאיזה נשק הוא יצא."),
    "weapon": ("object", 2, "shell", "נשק לא חוקי", "נשק שנתפס. לא נכנס לארון שלנו, רק לחדר הראיות."),
    "fake_bill": ("object", 2, "bill", "שטר מזויף", "הנייר קצת עבה מדי. המעבדה תגיד מאיזה מכבש."),
    "wet_document": ("document", 2, "document", "מסמך רטוב ומקומט", "צריך לייבש, ליישר ולפענח."),
    "document": ("document", 2, "", "מסמך", "צולם בזירה ונקרא בתחנה."),
    "ledger": ("document", 4, "", "דף מפנקס", "שמות, סכומים ותאריכים."),
    "phone": ("phone", 2, "phone", "טלפון של עצור", "התובע צריך לאשר רשומות. זה לוקח יום."),
    "clip": ("clip", 2, "", "קטע ממצלמת אבטחה", "20 שניות. שם המצלמה והשעה רשומים בפינה."),
    "photo": ("photo", 2, "", "תמונת מעקב", "צולמה מרחוק."),
    "spy_photo": ("photo", 2, "", "תמונה של שמוליק", "צולמה מחלון הבית. חדה מאוד."),
    "testimony": ("testimony", 4, "", "עדות מהרחוב", "נרשמה ונחתמה."),
    "informant_tip": ("testimony", 2, "", "מידע מג'ימי", "לא בטוח שהוא יחזור על זה בבית המשפט."),
    "stolen_goods": ("object", 2, "", "סחורה גנובה", "מספרים סידוריים שמופיעים ברשימת הגניבות."),
    "burglary_tools": ("object", 2, "", "כלי פריצה", "מברג ארוך, מוט וכפפות."),
    "mask": ("object", 2, "fingerprint", "כובע גרב", "אולי נשארה עליו טביעה."),
    "plate": ("object", 2, "", "לוחית מזויפת", "הצבע עוד טרי."),
    "keys": ("object", 2, "", "צרור מפתחות", "לא ברור מה הם פותחים. עדיין."),
    "footprint": ("fingerprint", 2, "fingerprint", "עקבת נעל", "יציקה של סוליה. המעבדה תגיד איזו נעל ואיזו מידה."),
    "tire_track": ("fingerprint", 2, "fingerprint", "סימן צמיג", "רוחב, דוגמה ושחיקה. כל צמיג נשחק אחרת."),
    "sample": ("object", 2, "document", "דגימה מהזירה", "אבק, צבע או סיב בשקית קטנה."),
}
LAB = {
    # kind -> (city lab days, station lab game hours). A real minute is half a game hour, so 4 minutes = 2 hours.
    "fingerprint": (1.0, 2.0), "shell": (1.0, 3.0), "bill": (1.0, 2.5), "document": (2.0, 5.0), "phone": (1.0, 24.0),
}
RELATIONS = {
    "works_for": "עובד אצל", "met_with": "נפגש עם", "his_car": "זה הרכב של", "pays": "משלם ל", "owns": "שייך ל", "manages": "מנהל את",
    "stored_at": "הסחורה נשמרת ב", "wrote": "כתב את", "escape": "דרך המילוט של", "hired": "שכר את", "covers": "מסתיר את", "sold_at": "נמכר ב",
    "printed_at": "הודפס ב", "signed": "חתם על", "listed_in": "מופיע ב", "takes_from": "גובה כסף מ",
}
# Boards: cards (id, kind, title, subtitle, when it shows, x, y) and links (a, b, right relation, wrong relations, Rafi, lead, where)
BOARDS = {
    "snake": ([
        ("boss", "boss", "טוני ריבס – הנחש", "אף פעם לא באותו מקום פעמיים", {"always": True}, 500, 60),
        ("eddie", "person", "אדי \"צ'יפס\" וולש", "מנהל את המחסן ברחוב 9", {"mission": "m_0_2"}, 190, 150),
        ("warehouse", "place", "המחסן ברחוב 9", "כאן היה ציוד התחנה", {"mission": "m_0_2"}, 60, 330),
        ("notebook", "document", "המחברת השחורה", "חנויות, סכומים, ימים", {"mission": "m_1_1"}, 330, 330),
        ("grocery", "place", "המכולת של שאול", "רחוב 3. משלם כל יום חמישי", {"mission": "m_1_1"}, 330, 470),
        ("franco", "person", "לואי \"ביג לו\" פרנקו", "קונה בלי לשאול שאלות", {"mission": "m_1_4"}, 640, 200),
        ("pawnshop", "place", "משכון פרנקו", "השוק הישן", {"mission": "m_1_4"}, 640, 400),
        ("watch", "object", "שעון מהשוד", "חותם של משכון על הגב", {"mission": "m_1_4"}, 830, 470),
        ("marcus", "person", "מרקוס \"הניב\" דלגדו", "יד ימינו. מתכנן השודים", {"mission": "m_1_6"}, 830, 140),
        ("tunnel", "place", "מנהרת הניקוז", "סמטת הכובסים, עד הנהר", {"mission": "m_1_7"}, 880, 310),
        ("hat_man", "question", "האיש בכובע – מי הוא?", "נראה פעמיים ליד המכולת. צריך עד או קטע מצלמה", {"evidence_kinds": ["testimony", "clip"], "count": 2}, 130, 470),
    ], [
        ("eddie", "warehouse", "manages", ["owns", "covers"], "אז אדי הוא לא סתם שליח. הוא המפתח למחסן.", "אנשי הכנופיה מתאספים גם בפינת רחוב 8 ושדרת הארזים.", "hs_0_1"),
        ("notebook", "grocery", "listed_in", ["printed_at", "signed"], "שאול לא לבד. יש כאן עוד 11 חנויות.", "סוחרים בשוק מוכנים לדבר, אם מישהו ישאל אותם.", "hs_1_2"),
        ("watch", "pawnshop", "sold_at", ["printed_at", "stored_at"], "החותם על השעון הוא של פרנקו. טיק.", "סחורה גנובה מחליפה ידיים מתחת לגשר העילית.", "hs_0_2"),
        ("franco", "pawnshop", "manages", ["met_with", "covers"], "הוא הבעלים, והוא גם מי שקונה.", "", ""),
        ("marcus", "boss", "works_for", ["hired", "pays"], "יד ימין. אם הוא מדבר, הנחש נשאר לבד.", "תצפית של אנשי הכנופיה על גג בניין ג'.", "hs_0_4"),
        ("tunnel", "boss", "escape", ["owns", "stored_at"], "אז לשם הוא נעלם כל פעם. צריך לסגור את זה.", "סירה קטנה אוספת משהו בלילה בגדת הנהר.", "hs_1_4"),
    ]),
    "baron": ([
        ("boss", "boss", "ארתור קליין – הברון", "משרד מעל מפעל הפלדה", {"always": True}, 500, 60),
        ("kobalsky", "person", "גאס \"המגנט\" קובלסקי", "מגרש הגרוטאות", {"mission": "m_2_1"}, 170, 150),
        ("scrapyard", "place", "מגרש הגרוטאות", "רכבים נכנסים ולא יוצאים", {"mission": "m_2_1"}, 60, 330),
        ("bill", "object", "שטר מזויף", "אותו מספר, שוב ושוב", {"mission": "m_2_2"}, 330, 440),
        ("truck", "vehicle", "המשאית הכחולה", "קרטוני המזרח, 02:00", {"mission": "m_2_3"}, 330, 280),
        ("carton", "place", "קרטוני המזרח", "קיר מזויף באולם האחורי", {"mission": "m_2_4"}, 560, 440),
        ("brenner", "person", "אוטו \"המדפיס\" ברנר", "דיו על האצבעות", {"mission": "m_2_4"}, 660, 230),
        ("finch", "person", "הרברט פינץ'", "רואה חשבון עם תיק כבד", {"mission": "m_2_8"}, 850, 170),
        ("blue_book", "document", "הספר הכחול", "12 שנים של תשלומים", {"mission": "m_2_9"}, 860, 400),
        ("hg", "question", "\"ה.ג.\" – מי זה?", "תשלום חודשי גדול, בלי שום פרט", {"mission": "m_2_9"}, 740, 490),
    ], [
        ("kobalsky", "scrapyard", "manages", ["covers", "met_with"], "הוא מפרק, והכסף עולה למעלה.", "מוסך פירוק קטן בקצה דרך המחסנים.", "hs_2_1"),
        ("bill", "carton", "printed_at", ["sold_at", "stored_at"], "הנייר, הדיו, המכבש. הכל שם.", "מחסן של שטרות בקרון נטוש בחצר הרכבות.", "hs_2_4"),
        ("truck", "carton", "owns", ["covers", "listed_in"], "קרטונים ביום, שטרות בלילה.", "השוק השחור בחניון המשאיות.", "hs_2_3"),
        ("brenner", "boss", "works_for", ["pays", "hired"], "המדפיס לא עושה צעד בלי הברון.", "", ""),
        ("finch", "blue_book", "wrote", ["signed", "printed_at"], "כתב יד של רואה חשבון. נקי, ישר, מפליל.", "מחליפים לוחיות מתחת לכביש הטבעת.", "hs_2_2"),
    ]),
    "captain": ([
        ("boss", "boss", "ג'ק מרלו – הקפטן", "גר על היאכטה \"הגל השחור\"", {"always": True}, 500, 60),
        ("container", "object", "מכולה 4471", "החותם הוחלף", {"mission": "m_3_1"}, 90, 230),
        ("bar", "place", "העוגן החלוד", "קפה, מרק דגים ואוזניים", {"mission": "m_3_2"}, 240, 400),
        ("dan", "person", "אוסקר דאן", "שומע כל מה שנאמר", {"mission": "m_3_2"}, 330, 190),
        ("green_pen", "object", "העט הירוק", "חתימות בלי בדיקה", {"mission": "m_3_2"}, 70, 440),
        ("wells", "person", "הנרי וולס", "קונה קפה לכולם", {"mission": "m_3_3"}, 500, 330),
        ("star", "vehicle", "האונייה \"כוכב הצפון\"", "רציף 3", {"mission": "m_3_6"}, 640, 460),
        ("holm", "person", "לארס הולם", "הקברניט", {"mission": "m_3_7"}, 690, 210),
        ("malone", "person", "וינס \"העוגן\" מאלון", "מחסן הדגים. יד ימינו", {"mission": "m_3_7"}, 870, 180),
        ("fish", "place", "מחסן הדגים", "מסוע שעובד גם כשאין דגים", {"mission": "m_3_8"}, 880, 400),
    ], [
        ("green_pen", "wells", "owns", ["sold_at", "printed_at"], "שלושה פקידים עם עט כחול. אחד עם עט ירוק ושעון זהב.", "סירות מבריחים פורקות ברציף 6 הישן.", "hs_3_1"),
        ("wells", "container", "signed", ["wrote", "stored_at"], "הוא חתם עליה פעמיים. פעם לפני, פעם אחרי.", "מחסן נשק זמני בין המכולות הריקות.", "hs_3_3"),
        ("dan", "bar", "manages", ["hired", "met_with"], "הבר הוא האוזן של הקפטן.", "מפגשי סוחרים בחצר האחורית.", "hs_3_2"),
        ("holm", "star", "manages", ["owns", "covers"], "אונייה בלי קברניט לא יוצאת.", "", ""),
        ("malone", "boss", "works_for", ["hired", "pays"], "כשהקפטן צועק, מאלון כבר רץ.", "מחליפים ארגזים במזח הדייגים הצפוני.", "hs_3_4"),
    ]),
    "fox": ([
        ("boss", "boss", "ריצ'רד וויין – השועל", "וויין אחזקות, מגדל הזכוכית", {"always": True}, 500, 60),
        ("kruger", "person", "סטן קרוגר", "שדד רק כספת אחת", {"mission": "m_4_1"}, 100, 170),
        ("safe", "object", "כספת 118", "רשומה על וויין אחזקות", {"mission": "m_4_1"}, 70, 380),
        ("coleman", "person", "בראד קולמן", "מנכ\"ל מגן הגבעה", {"mission": "m_4_2"}, 290, 200),
        ("guard_co", "place", "מגן הגבעה", "חברת אבטחה שיודעת מי בחופשה", {"mission": "m_4_2"}, 270, 430),
        ("reed", "person", "לוקאס ריד", "רכבי יוקרה, דרך הים", {"mission": "m_4_3"}, 480, 300),
        ("suite", "place", "הסוויטה בקומה 12", "מלון הגרנד, פעם בשבוע", {"mission": "m_4_4"}, 560, 470),
        ("stone", "person", "חבר המועצה סטון", "מצביע כמו שמשלמים לו", {"mission": "m_4_4"}, 690, 210),
        ("hale", "person", "ויקטור הייל", "עורך הדין והגזבר", {"mission": "m_4_6"}, 860, 180),
        ("bribe_book", "document", "ספר הראיות", "כל שוחד, עם תאריך", {"mission": "m_4_7"}, 870, 420),
    ], [
        ("safe", "boss", "owns", ["escape", "stored_at"], "הוא שלח לגנוב את הכסף של עצמו, לפני הביקורת.", "פגישות שוחד בקומה התחתונה של החניון.", "hs_4_1"),
        ("coleman", "guard_co", "manages", ["met_with", "covers"], "מי ששומר על המפתחות הוא מי שפותח.", "רשימות של בתים ריקים במשרד ברחוב האורנים.", "hs_5_1"),
        ("reed", "coleman", "works_for", ["met_with", "pays"], "ריד לוקח רק רכבים שקולמן שומר עליהם.", "מסמנים רכבים בחניית מועדון הטניס.", "hs_5_2"),
        ("stone", "suite", "met_with", ["owns", "manages"], "כל יום שלישי. אותו שולחן, אותה תוצאה בהצבעה.", "שמאי רכבים שמזייף מסמכים ברחוב המסחר.", "hs_4_4"),
        ("hale", "bribe_book", "wrote", ["signed", "printed_at"], "עורך דין שכותב הכל. זו הטעות שלו.", "", ""),
    ]),
    "shadow": ([
        ("boss", "boss", "הצל", "מי הוא?", {"always": True}, 500, 60),
        ("black_book", "document", "המחברת השחורה", "הנחש. עמוד קרוע אחד", {"mission": "m_4_10"}, 90, 180),
        ("blue_book", "document", "הספר הכחול", "הברון. \"ה.ג.\"", {"mission": "m_4_10"}, 90, 330),
        ("log", "document", "יומן הקפטן", "\"אישור מעבר – מהמטה\"", {"mission": "m_4_10"}, 90, 470),
        ("bribe_book", "document", "ספר הראיות", "השועל. \"לפי בקשת צ.\"", {"mission": "m_4_10"}, 300, 470),
        ("km14", "place", "קילומטר 14, כביש 9", "פעם בחודש, ביום ראשון", {"mission": "m_5_1"}, 330, 270),
        ("turbo", "person", "ריי \"טורבו\" קרטר", "מרוצי לילה", {"mission": "m_5_2"}, 560, 260),
        ("green", "person", "פיליקס גרין \"הטכנאי\"", "שידורים מוצפנים", {"mission": "m_5_4"}, 560, 440),
        ("price", "person", "פקד אלן פרייס", "העוזר האישי של גרייבס", {"mission": "m_5_5"}, 760, 230),
        ("rook", "object", "הצריח השחור", "חותמת על כל הודעה", {"mission": "m_5_6"}, 760, 470),
        ("graves", "person", "ניצב הרולד גרייבס", "לוח שחמט שחסר בו כלי", {"mission": "m_5_7"}, 890, 340),
    ], [
        ("black_book", "km14", "pays", ["stored_at", "wrote"], "עמוד קרוע, אבל התאריכים מתאימים.", "", ""),
        ("blue_book", "km14", "pays", ["stored_at", "escape"], "אותו יום בחודש. אותו סכום.", "", ""),
        ("log", "km14", "pays", ["owns", "manages"], "גם הקפטן. ארבע משפחות, מקום אחד.", "מוסך מרוצים באסם בדרך השדות.", "hs_6_2"),
        ("bribe_book", "km14", "pays", ["signed", "covers"], "וגם השועל. כולם עובדים בשביל מישהו.", "תצפית ממגדל השמירה בבסיס הנטוש.", "hs_6_3"),
        ("price", "graves", "works_for", ["hired", "met_with"], "שעה לפני כל מבצע שלנו, הטלפון שלו צלצל.", "פריקה לילית בהאנגר 3.", "hs_6_4"),
        ("rook", "graves", "owns", ["sold_at", "hired"], "לוח שחמט בלי צריח. ראינו אותו ביום הראשון.", "", ""),
    ]),
}
CHARGES = {
    "theft": "גניבה", "robbery": "שוד", "weapon": "נשיאת נשק", "forgery": "זיוף", "smuggling": "הברחה", "assault": "תקיפת שוטר",
    "fleeing": "בריחה ממעצר", "protection": "דמי חסות", "car_theft": "גניבת רכב", "burglary": "פריצה", "bribery": "שוחד",
}
# item -> (name, is evidence, which charges it proves, evidence def)
ITEMS = {
    "wallet": ("ארנק עם כמה שטרות", False, [], ""), "house_keys": ("מפתחות של בית", False, [], ""), "comb": ("מסרק", False, [], ""),
    "bus_ticket": ("כרטיס אוטובוס, קו 1", False, [], ""), "sandwich": ("חצי כריך בנייר", False, [], ""), "watch_own": ("שעון יד ישן", False, [], ""),
    "glasses": ("משקפיים", False, [], ""), "newspaper": ("עיתון מקופל", False, [], ""),
    "stolen_watch": ("שעון חדש עם תווית מחיר", True, ["theft", "robbery"], "stolen_goods"),
    "stolen_wallets": ("שלושה ארנקים של אנשים אחרים", True, ["theft"], "stolen_goods"),
    "crowbar": ("מוט פריצה קצר", True, ["burglary", "car_theft"], "burglary_tools"),
    "screwdriver": ("מברג ארוך וכפפות", True, ["burglary", "car_theft"], "burglary_tools"),
    "knife": ("סכין גדולה", True, ["weapon", "robbery"], "weapon"), "pistol": ("אקדח בלי רישיון", True, ["weapon"], "weapon"),
    "fake_bills": ("ערימת שטרות עם אותו מספר", True, ["forgery"], "fake_bill"),
    "ledger_page": ("דף עם שמות חנויות וסכומים", True, ["protection"], "ledger"),
    "car_keys": ("מפתחות של שלושה רכבים שונים", True, ["car_theft"], "keys"),
    "plates": ("זוג לוחיות רישוי מזויפות", True, ["car_theft", "forgery"], "plate"),
    "seal": ("חותם של מכס, שבור", True, ["smuggling"], "document"), "phone": ("טלפון עם הודעות מוצפנות", True, ["smuggling", "protection"], "phone"),
    "envelope": ("מעטפה עם מזומן ושם של פקיד", True, ["bribery"], "document"),
}
CALL_CHARGES = {
    "shoplifting": ["theft"], "street_fight": ["assault"], "car_theft": ["car_theft"], "burglary": ["burglary"], "illegal_weapon": ["weapon"],
    "counterfeit_sale": ["forgery"], "smuggling_handoff": ["smuggling"], "suspicious_vehicle": ["car_theft"], "protection_money": ["protection"],
    "store_robbery": ["robbery"], "street_crime": ["car_theft"], "hot_spot": ["protection"],
}
FIRST = ["ג'ייק", "טים", "ברנדון", "שון", "קייל", "רוי", "דרק", "ואלי", "ניל", "גלן", "אריק", "דין", "רודי", "פרנק", "לני", "טרוי", "ביל", "גארי", "קורט", "סאל", "טוד", "נורם", "רקס", "אל"]
LAST = ["ברדלי", "קופלנד", "דאנקן", "אליס", "פוסטר", "גיבס", "הוגן", "ג'נסן", "קמפ", "לסטר", "מרש", "נולן", "אוסבורן", "פייטון", "קוין", "רוג'רס", "שולץ", "טילר", "ורנון", "ווקר", "יאנג", "בנטון", "קלארק", "דרו"]
ALIBIS = ["הייתי בבית כל הלילה.", "אני בכלל לא מכיר את האזור הזה.", "מצאתי את זה על הרצפה.", "חיכיתי לאוטובוס, קו 1.", "זה של חבר. הוא ביקש שאשמור.",
          "אתה מתבלבל. יש לי פנים רגילות."]

QUESTIONS = {"what": "מה ראית?", "who": "איך הוא נראה?", "where": "לאן הוא ברח?"}
WITNESS = {
    # tier -> question -> answers
    "0": {"what": ["לא ראיתי כלום.", "אני ממהר. סליחה.", "מה אתה רוצה ממני? תשאל מישהו אחר."], "who": ["לא הסתכלתי.", "היה חושך.", "אנשים כאן לא מסתכלים, שוטר."],
          "where": ["לא יודע.", "אני לא רוצה צרות.", "תעזוב אותי, בבקשה."]},
    "1": {"what": ["שמעתי צעקה ויצאתי. הוא כבר רץ.", "ראיתי משהו. לא הרבה.", "הוא עמד שם כמה דקות לפני."], "who": ["משהו {color}. זה כל מה שאני זוכר.", "גבוה. {color}, אולי.", "ראיתי רק את הגב. {color}."],
          "where": ["לכיוון {direction}, נראה לי.", "הוא פנה בפינה. {direction}?", "לא בטוח. אולי {direction}."]},
    "2": {"what": ["ראיתי הכל מהחלון. הוא חיכה שהרחוב יתרוקן.", "הם היו שניים. אחד שמר והשני עבד.", "זה לא פעם ראשונה שלו כאן."],
          "who": ["{color}, כובע, נעלי ספורט. הולך מהר.", "בערך בן 30, {color}. יש לו צלקת קטנה ביד.", "{color}. ראיתי אותו כאן גם ביום שלישי."],
          "where": ["רץ {direction}, ונכנס לרכב {vehicle}.", "{direction}. חיכה לו {vehicle}, לוחית מתחילה ב-{plate}.", "{direction}, דרך החצר. {vehicle} אסף אותו."]},
    "3": {"what": ["בדיוק התכוונתי להתקשר אליכם. הכל התחיל לפני עשר דקות, ואני כתבתי את השעה.", "ישבנו כאן שלושה אנשים וכולנו ראינו. אני אדבר גם בבית המשפט."],
          "who": ["{color}, כובע שחור, בערך מטר שמונים. השם שלו רוכסן, ככה קוראים לו ברחוב.", "אני מכיר אותו. {color}, תמיד עם אותו תיק."],
          "where": ["{direction}. רכב {vehicle}, לוחית {plate}. כתבתי על היד.", "הבן שלי עקב מהחלון: {direction}, ואז {vehicle}. הלוחית {plate}."]},
}
COLORS = ["חולצה כחולה", "חולצה ירוקה", "מעיל אפור", "קפוצ'ון שחור", "מעיל חום", "חולצה אדומה"]
DIRECTIONS = ["צפונה", "דרומה", "מזרחה", "מערבה"]
VEHICLES = ["סדאן לבן", "טנדר ישן", "מכונית שרירים ירוקה", "ואן כחול", "סדאן אפור"]
SCARED = "לא כאן. רואים אותי. תבוא אליי ב-{hour} ל{place}, ואז נדבר."
MEET_PLACES = [("loc_grocery", "מכולת של שאול"), ("loc_club", "מועדון הנערים"), ("loc_station_door", "כניסה של התחנה")]

SPIES = [
    # id, name, nick, district, age, mission that recruits, where he works, special, task speeds
    ("noam", "נועם", "המפה", 0, 11, "m_1_3", "המדרגות של בניין א'", "מכיר כל קיצור דרך. מרדף רגלי מהיר ב-20%", "map"),
    ("eli", "אלי", "האוזן", 0, 11, "spy_2", "מגרש הכדורסל", "פעם ביום מביא שמועה: איפה יהיה פשע הלילה. נכון ב-75%", "rumours"),
    ("shmulik", "שמוליק", "הצלם", 0, 13, "spy_3", "חלון הבית מול התחנה העילית", "מצלם רכבים ולוחיות. הלוחית מסומנת על המפה", "photo_cars"),
    ("barak", "ברק", "רץ הגגות", 1, 12, "spy_4", "המאפייה של ניסים", "שליח מהיר. דיווחים מהשוק מגיעים מהר פי 2", "observe"),
    ("yoni", "יוני", "לוח הזמנים", 2, 12, "spy_5", "הספסל ליד בודקת האיתות", "יודע מתי עוברת רכבת המשא", "observe"),
    ("dudi", "דודי", "עין הלילה", 3, 13, "spy_6", "המזח של אבא שלו", "מזהה סירות לפי הקול. ראות טובה יותר בערפל בנמל", "observe"),
    ("itamar", "איתמר", "המוח", 4, 13, "spy_7", "המחשב במועדון", "מפענח מסמכים מהר ב-40% ומחבר מצלמות במרכז", "find_place"),
    ("tzvika", "צביקה", "האופניים", 5, 11, "spy_8", "רחוב האורנים", "מכיר כל וילה. פעם ביום מזהה וילה חשודה", "observe"),
]
SPY_TASKS = [
    ("observe", "תצפית על מקום", "מחלון הבית, מהמועדון או מגינה ציבורית. תמיד מרחוק", 2, 4, 12),
    ("photo_cars", "צלם רכבים", "מחלון הבית או מהמועדון", 1, 2, 10),
    ("rumours", "הקשב לשמועות", "משחק, מדבר, מקשיב", 3, 3, 8),
    ("find_place", "מצא מקום לפי תיאור", "ברחובות שהוא מכיר, ביום. לא נכנס לחצרות", 4, 6, 15),
    ("map", "מפה של קיצורי דרך", "פעם אחת בכל שכונה", 5, 5, 10),
]
# Morning report lines: (id, spies that can bring it, weather, kind, text)
SPY_REPORTS = [
    ("van", ["noam", "shmulik", "eli"], "any", "car", "{spy}: ראיתי טנדר לבן עם צבע טרי. איפה: {place}. הלוחית {plate}."),
    ("corner", ["noam", "eli"], "any", "hotspot", "{spy}: הגדולים שוב מתאספים, בערך בשש בערב. המקום: {hotspot}."),
    ("rumour", ["eli"], "any", "rumour", "אלי: שמעתי במגרש שהלילה יקרה משהו. איפה: {district}. הם אומרים את זה בקול, אז אולי הם סתם משוויצים."),
    ("photo", ["shmulik"], "clear", "photo", "שמוליק: צילמתי שלוש פעמים. אחת יצאה מטושטשת, אבל הלוחית {plate} ברורה."),
    ("photo_rain", ["shmulik"], "rain", "none", "שמוליק: בגשם העדשה מתמלאת טיפות. אני מנסה שוב מחר."),
    ("shortcut", ["noam"], "any", "none", "נועם: תיקנו את הגדר מאחורי בניין ב'. הקיצור ההוא סגור. סימנתי לך אחר."),
    ("market", ["barak"], "any", "hotspot", "ברק: ניסים אומר שגובים שם כסף: {hotspot}. והוא ביקש שתיקח לחמניה."),
    ("roof_rain", ["barak"], "rain", "none", "ברק: גבריאל לא נתן לי לעלות לשביל הגגות. רטוב שם. ישבתי במאפייה והקשבתי."),
    ("train", ["yoni"], "any", "train", "יוני: רכבת המשא היום ב-{time}. לא שש דקות אחרי. בדיוק ב-{time}."),
    ("wagon", ["yoni"], "any", "evidence", "יוני: קרון אחד לא היה ברשימה. רשמתי את המספר שלו."),
    ("boats", ["dudi"], "clear", "boats", "דודי: בשקיעה יצאו שתי סירות בלי אורות. לאן: {hotspot}. שני מנועים. זה לא דייגים."),
    ("fog", ["dudi"], "fog", "boats", "דודי: לא רואים כלום בערפל, אבל שמעתי מנוע כבד. מאיפה: {hotspot}."),
    ("files", ["itamar"], "any", "evidence", "איתמר: פתחתי את הקובץ שנתתם לי. זה לא קוד קשה, זה קוד עצלן. יש שם שמות."),
    ("villa", ["tzvika"], "any", "hotspot", "צביקה: בווילה עם הגדר הירוקה יש משאית שלא הייתה אתמול. המקום: {hotspot}."),
    ("quiet", ["noam", "eli", "shmulik", "barak", "yoni", "dudi", "itamar", "tzvika"], "any", "none", "{spy}: היום היה שקט. גם זה דיווח, נכון?"),
]
HOTSPOTS = [
    # district, n, name, note, kind, place in city metres (x, z), men
    (0, 1, "פינת רחוב 8 ושדרת הארזים", "פינת כנופיה עם ספה ישנה על המדרכה", "corner", {"at": [1829, 2128]}, 3),
    (0, 2, "מתחת לגשר העילית", "החלפת סחורה גנובה בשדרת הברושים", "exchange", {"at": [1309, 2046]}, 2),
    (0, 3, "החניון האחורי של תחנת הדלק", "מוסך פירוק קטן בלילה, רחוב 10", "chop_shop", {"at": [1569, 2292]}, 2),
    (0, 4, "החצר של בניין ג'", "נקודת תצפית של אנשי הכנופיה, רחוב 6", "lookout", {"at": [1069, 1964]}, 2),
    (1, 1, "סמטת הסנדלרים", "שעונים ותיקים מזויפים מתוך מזוודות", "exchange", {"at": [560, 1900]}, 2),
    (1, 2, "מחסן הקירור מאחורי השוק", "גובי דמי החסות סופרים כאן כסף", "corner", {"at": [430, 1980]}, 3),
    (1, 3, "הגגות מעל רחוב התבלינים", "מסלול הבריחה של הכייסים", "lookout", {"at": [650, 2080]}, 2),
    (1, 4, "גדת הנהר ליד מנהרת הניקוז", "סירה קטנה אוספת כאן בלילה", "exchange", {"at": [330, 1560]}, 2),
    (2, 1, "חצר נטושה אחרי מחסן 8", "מוסך פירוק רכבים גנובים", "chop_shop", {"at": [2750, 2100]}, 3),
    (2, 2, "מתחת לכביש הטבעת", "החלפת לוחיות רישוי ליד רחוב הפחם", "chop_shop", {"at": [2880, 1800]}, 2),
    (2, 3, "החניון האחורי בתחנת המשאיות", "השוק השחור בלילה", "exchange", {"at": [2250, 2330]}, 3),
    (2, 4, "קרון נטוש בחצר הרכבות", "מחסן קטן של שטרות מזויפים", "stash", {"at": [2600, 2150]}, 2),
    (2, 5, "מגרש המתכת ברחוב הברזל", "גנבי נחושת וכבלים", "stash", {"at": [2380, 1900]}, 2),
    (3, 1, "רציף 6 הישן", "סירות מבריחים פורקות בלי אורות", "exchange", {"at": [200, 420]}, 3),
    (3, 2, "החצר של \"העוגן החלוד\"", "מפגשי סוחרים בלילה", "corner", {"at": [420, 900]}, 2),
    (3, 3, "המכולות הריקות בקצה המסוף", "מחסן נשק זמני", "stash", {"at": [640, 620]}, 3),
    (3, 4, "מזח הדייגים הצפוני", "ארגזים עוברים מסירה לטנדר", "exchange", {"at": [210, 260]}, 2),
    (4, 1, "הקומה התחתונה בחניון", "פגישות שוחד ברכבים חונים", "exchange", {"at": [1450, 700]}, 2),
    (4, 2, "מעבר הרכבת התחתית בכיכר", "כייסים בשעות העומס", "lookout", {"at": [1580, 660]}, 2),
    (4, 3, "שער השירות של מלון הגרנד", "משלוחים \"פרטיים\" בלילה", "stash", {"at": [1700, 520]}, 2),
    (4, 4, "משרד השמאי ברחוב המסחר", "מסמכים מזויפים לרכבי יוקרה", "stash", {"at": [1300, 860]}, 2),
    (5, 1, "משרד \"מגן הגבעה\"", "רשימות של בתים ריקים, רחוב האורנים", "stash", {"at": [2350, 640]}, 2),
    (5, 2, "חניית מועדון הטניס", "סימון רכבי יוקרה לגניבה", "chop_shop", {"at": [2500, 900]}, 2),
    (5, 3, "הווילה הריקה ברחוב הצוק", "מחסן זמני של רכוש גנוב", "stash", {"at": [2200, 300]}, 2),
    (5, 4, "הפנייה השביעית בדרך הנוף", "מפגש מרוצים לילי", "corner", {"at": [2600, 560]}, 3),
    (6, 1, "חניית מוטל הצומת", "נהגי המרוצים נפגשים כאן לפני הזינוק", "corner", {"at": [900, 2700]}, 3),
    (6, 2, "האסם בדרך השדות", "מוסך המרוצים", "chop_shop", {"at": [1300, 2760]}, 2),
    (6, 3, "מגדל השמירה הצפוני", "תצפית של אנשי הצל בבסיס הנטוש", "lookout", {"at": [1900, 3060]}, 3),
    (6, 4, "האנגר 3", "פריקה לילית בשדה התעופה", "exchange", {"at": [3200, 2100]}, 3),
    (6, 5, "מחסן חומרי הנפץ במחצבה", "נקודה רגישה. אסור לירות לידה", "stash", {"at": [1960, 2740]}, 2),
]


def build() -> None:
    kinds = {"fingerprint": "טביעת אצבע", "clip": "קטע מצלמה", "document": "מסמך", "phone": "רשומות טלפון", "testimony": "עדות", "photo": "תמונה", "object": "חפץ"}
    for key, text in kinds.items():
        s("EVIDENCE_KIND_" + key.upper(), text)
    evidence = {}
    story = {}
    for mission, (points, kind, name, place, note) in STORY.items():
        chapter = int(mission.split("_")[1])
        boss = ["snake", "baron", "captain", "fox", "shadow"][chapter - 1]
        eid = "story_" + mission[2:]
        up = eid.upper()
        evidence[eid] = {"kind": kind, "points": points, "case": boss, "lab": "", "mission": mission, "quality": 90,
                         "name_key": s("EV_" + up, name), "place_key": s("EV_" + up + "_AT", place), "note_key": s("EV_" + up + "_NOTE", note)}
        story[mission] = eid
    for chapter in range(1, 6):
        total = sum(v[0] for k, v in STORY.items() if k.startswith(f"m_{chapter}_"))
        assert total == 80, (chapter, total)
    for eid, (kind, points, lab, name, note) in GENERIC_EVIDENCE.items():
        up = eid.upper()
        evidence[eid] = {"kind": kind, "points": points, "case": "", "lab": lab, "mission": "", "quality": 60,
                         "name_key": s("EV_" + up, name), "place_key": "", "note_key": s("EV_" + up + "_NOTE", note)}
    write_json("data/cases/evidence.json", {"kinds": list(kinds), "defs": evidence, "story": story, "lab": {k: {"city_days": v[0], "station_hours": v[1]} for k, v in LAB.items()},
               "lab_match_points": 6, "min_match_quality": 40, "kit_uses": 10, "kit_uses_advanced": 20, "slots": 1, "slots_detectives": 2, "city_slots": 3})
    bosses = {}
    for bid, (nick, name, business, districts, chapter) in BOSSES.items():
        up = bid.upper()
        s("BOSS_NICK_" + up, nick)
        s("BOSS_NAME_" + up, name)
        s("BOSS_BUSINESS_" + up, business)
        bosses[bid] = {"districts": districts, "chapter": chapter, "last_mission": f"m_{chapter}_10"}
    s("BOSS_NAME_SHADOW_KNOWN", "ניצב הרולד גרייבס")
    for rid, text in RELATIONS.items():
        s("RELATION_" + rid.upper(), text)
    boards = {}
    for bid, (cards, links) in BOARDS.items():
        up = bid.upper()
        out_cards = []
        ids = set()
        for cid, kind, title, sub, when, x, y in cards:
            ids.add(cid)
            out_cards.append({"id": cid, "kind": kind, "title_key": s(f"CARD_{up}_{cid.upper()}", title), "sub_key": s(f"CARD_{up}_{cid.upper()}_SUB", sub), "when": when, "x": x, "y": y})
        out_links = []
        for i, (a, b, right, wrong, rafi, lead, spot) in enumerate(links, 1):
            assert a in ids and b in ids, (bid, a, b)
            options = sorted([right] + wrong, key=lambda r: (r * 7 + a)[::-1])
            row = {"a": a, "b": b, "answer": right, "options": options, "rafi_key": s(f"LINK_{up}_{i}", rafi), "lead_key": "", "lead_spot": spot}
            if lead:
                row["lead_key"] = s(f"LEAD_{up}_{i}", lead)
            out_links.append(row)
        boards[bid] = {"cards": out_cards, "links": out_links}
    write_json("data/cases/boards.json", {"bosses": bosses, "relations": list(RELATIONS), "boards": boards, "link_points": 2, "hint_after_wrong": 3,
               "thresholds": {"phone": 30, "search": 50, "arrest": 80, "sealed": 100}, "sealed_money": 5000, "sealed_xp": 500, "escape_step": 5})
    # Bookings
    for cid, text in CHARGES.items():
        s("CHARGE_" + cid.upper(), text)
    items = {}
    for iid, (name, is_ev, charges, ev) in ITEMS.items():
        items[iid] = {"name_key": s("ITEM_" + iid.upper(), name), "evidence": is_ev, "charges": charges, "evidence_def": ev}
    for i, name in enumerate(FIRST, 1):
        s(f"SUSPECT_FIRST_{i}", name)
    for i, name in enumerate(LAST, 1):
        s(f"SUSPECT_LAST_{i}", name)
    for i, text in enumerate(ALIBIS, 1):
        s(f"SUSPECT_ALIBI_{i}", text)
    write_json("data/cases/bookings.json", {"charges": list(CHARGES), "items": items, "call_charges": CALL_CHARGES, "first_names": len(FIRST), "last_names": len(LAST),
               "alibis": len(ALIBIS), "unit_seconds": [30, 90], "van_seconds": [120, 180], "van_capacity": 6, "jail_run_hours": 3, "jail_run_capacity": 4,
               "court_hour": 9, "hold_min_score": 50, "bail_return_days": [2, 4], "bail_return_chance": 0.5, "auto_booking_quality": 0.5})
    build_interrogations()
    # Witnesses
    for qid, text in QUESTIONS.items():
        s("WITNESS_ASK_" + qid.upper(), text)
    answers = {}
    for tier, by_question in WITNESS.items():
        answers[tier] = {}
        for qid, lines in by_question.items():
            answers[tier][qid] = [s(f"WITNESS_{tier}_{qid.upper()}_{i}", line) for i, line in enumerate(lines, 1)]
    lists = {}
    for name, values in (("COLOR", COLORS), ("DIRECTION", DIRECTIONS), ("VEHICLE", VEHICLES)):
        lists[name.lower()] = [s(f"WITNESS_{name}_{i}", v) for i, v in enumerate(values, 1)]
    s("WITNESS_SCARED", SCARED)
    meet = [{"location": loc, "name_key": s(f"WITNESS_PLACE_{i}", name)} for i, (loc, name) in enumerate(MEET_PLACES, 1)]
    write_json("data/cases/witnesses.json", {"questions": list(QUESTIONS), "answers": answers, "lists": lists, "meet_places": meet, "scared_chance": 0.35,
               "conflict_chance": 0.3, "talk_chance": [0.12, 0.65, 0.95, 1.0]})
    # Spies
    spies = []
    for sid, name, nick, district, age, mission, where, special, best in SPIES:
        up = sid.upper()
        spies.append({"id": sid, "name_key": s("SPY_NAME_" + up, name), "nick_key": s("SPY_NICK_" + up, nick), "district": district, "age": age, "mission": mission,
                      "where_key": s("SPY_WHERE_" + up, where), "special_key": s("SPY_SPECIAL_" + up, special), "best_task": best})
    tasks = []
    for tid, name, note, lo, hi, cover in SPY_TASKS:
        tasks.append({"id": tid, "name_key": s("SPY_TASK_" + tid.upper(), name), "note_key": s("SPY_TASK_" + tid.upper() + "_NOTE", note), "hours": [lo, hi], "cover": cover, "once": tid == "map"})
    reports = [{"id": r[0], "spies": r[1], "weather": r[2], "kind": r[3], "text_key": s("SPY_REPORT_" + r[0].upper(), r[4])} for r in SPY_REPORTS]
    write_json("data/cases/spies.json", {"spies": spies, "tasks": tasks, "reports": reports, "report_hour": 8, "work_from": 8, "work_to": 19, "cover_warning": 70,
               "cover_max": 100, "cover_rest_per_day": 25, "rumour_true_chance": 0.75, "rumour_true_chance_gold": 1.0, "success_chance": [0.6, 0.7, 0.8, 0.9, 1.0],
               "tasks_per_day": [0, 1, 2, 2, 3], "points_per_task": 10, "club_points": {"club_hoops": 50, "club_computers": 0, "club_darkroom": 80, "club_kitchen": 100, "club_indoor_court": 250},
               "train_base_minutes": [860, 1230], "network_mission": "spy_9", "rumour_map_mission": "spy_14", "plate_mark_minutes": 10, "youth_after_kids": 3})
    spots = []
    for d, n, name, note, kind, where, men in HOTSPOTS:
        hid = f"hs_{d}_{n}"
        spots.append({"id": hid, "district": d, "name_key": s(f"HOTSPOT_{d}_{n}", name), "note_key": s(f"HOTSPOT_{d}_{n}_NOTE", note), "kind": kind, "men": men, **where})
    write_json("data/cases/hotspots.json", {"active_radius_m": 55.0, "spawn_radius_m": 120.0, "spots": spots})
    informant_strings()


def informant_strings() -> None:
    many("""
JIMMY_NAME = ג'ימי "החולדה"
JIMMY_HELLO = אני לא ראיתי כלום, לא שמעתי כלום, ושום דבר מזה לא עולה פחות ממאה דולר.
JIMMY_NOT_NOW = ג'ימי לא מופיע בגשם, ולא לפני החושך.
JIMMY_NO_MONEY = בלי כסף אני שותק טוב מאוד.
JIMMY_NOTHING = היום אין לי כלום. תחזור מחר בלילה.
JIMMY_OFFER_SMALL = שמועה קטנה
JIMMY_OFFER_SMALL_NOTE = איפה מתאספים. נקודה חמה אחת על המפה
JIMMY_OFFER_MEDIUM = מידע על רכב
JIMMY_OFFER_MEDIUM_NOTE = לוחית של רכב מבוקש, ומקום שבו הוא חונה
JIMMY_OFFER_BIG = מידע לתיק
JIMMY_OFFER_BIG_NOTE = ראיה לתיק של ראש המשפחה בשכונה
JIMMY_TIP_SPOT = תסתכל על {spot}. אבל לא שמעת את זה ממני.
JIMMY_TIP_CAR = {vehicle}, לוחית {plate}. עומד שם כל ערב: {spot}.
JIMMY_TIP_CASE = כתבתי לך שמות על המפית. תשרוף אותה אחרי שתקרא. טוב, אל תשרוף. תביא לדייוויס.
JIMMY_LIE_CAUGHT = ג'ימי שיקר. מישהו איים עליו. הכסף חזר, והוא חייב לך טובה.
""")


def build_interrogations() -> None:
    suspects = {}
    for sid, data in SUSPECTS.items():
        up = sid.upper()
        statements = []
        for i, (text, against) in enumerate(data["says"], 1):
            statements.append({"id": f"s{i}", "text_key": s(f"INT_{up}_SAYS_{i}", text), "against": against})
        suspects[sid] = {"case": data["case"], "mission": data["mission"], "temper": data["temper"], "pressure": data["pressure"], "trust": data["trust"], "deal": data.get("deal", False),
                         "right_hand": data.get("right_hand", False), "name_key": s(f"INT_{up}_NAME", data["name"]), "role_key": s(f"INT_{up}_ROLE", data["role"]),
                         "hello_key": s(f"INT_{up}_HELLO", data["hello"]), "statements": statements, "confess_key": s(f"INT_{up}_CONFESS", data["confess"]),
                         "coop_key": s(f"INT_{up}_COOP", data["coop"]), "lead_key": s(f"INT_{up}_LEAD", data["lead"]), "lead_spot": data.get("spot", "")}
    pools = {}
    for temper, by_kind in POOLS.items():
        pools[temper] = {}
        for kind, lines in by_kind.items():
            pools[temper][kind] = [s(f"INT_{temper.upper()}_{kind.upper()}_{i}", line) for i, line in enumerate(lines, 1)]
    generic = {}
    for gid, data in GENERIC.items():
        up = gid.upper()
        generic[gid] = {"temper": data["temper"], "pressure": data["pressure"], "trust": data["trust"], "hello_key": s(f"INT_{up}_HELLO", data["hello"]),
                        "confess_key": s(f"INT_{up}_CONFESS", data["confess"]), "coop_key": s(f"INT_{up}_COOP", data["coop"]), "lead_key": s(f"INT_{up}_LEAD", data["lead"]),
                        "statements": [{"id": f"s{i}", "text_key": s(f"INT_{up}_SAYS_{i}", t), "against": a} for i, (t, a) in enumerate(data["says"], 1)]}
    write_json("data/cases/interrogations.json", {
        "rules": {"patience": 10, "patience_rank": 12, "patience_bonus": 1, "evidence_pressure": [15, 30], "unrelated_pressure": -5, "unrelated_trust": -5,
                  "friendly_trust": 15, "friendly_pressure": -5, "push_pressure": 20, "push_trust": -10, "push_low_factor": 0.6, "push_good_from": 50, "silence_pressure": 5,
                  "contradiction_pressure": 35, "wrong_contradiction_trust": -10, "confess_pressure": 80, "coop_trust": 70, "deal_trust": 50, "deal_min_strength": 50,
                  "confession_points": 20, "coop_points": 4, "friendly_nervous_bonus": 5, "strong_evidence_points": 4, "silence_max_in_row": 2},
        "suspects": suspects, "generic": generic, "pools": pools})
