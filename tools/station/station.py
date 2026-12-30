"""Station rooms, garage, wardrobe, trophies, messages, visitors, ceremonies (partD, partB §1, partE §8.3)."""
from common import many, s, write_json
from economy import UPGRADES

# id, build hours (game), what it gives, note, where it stands
ROOMS = [
    ("monitor_corner", 0, "station", "קיר של 9 מסכים ליד השולחן של שלום, ו-4 מצלמות ראשונות ברובע הדרומי", {}),
    ("armory", 0, "station", "דלת סורגים וארון נשק. בלי נשקייה אי אפשר לקנות נשק וציוד", {}),
    ("armory_2", 12, "station", "מקום לציוד כבד ולציוד של יחידה מיוחדת", {}),
    ("cells_1", 12, "station", "מקום ל-8 עצורים במקום 4. עצור בתא אפשר לחקור", {"cells": 8}),
    ("cells_2", 24, "station", "מקום ל-16 עצורים. פחות נסיעות לכלא המרכזי", {"cells": 16}),
    ("garage", 6, "station", "באדי מתקן רכבים, מתקין שדרוגים ומשחזר את הניידת הישנה", {}),
    ("youth_club", 12, "club", "חשמל, חימום וגג שלא דולף. עוד טיפ אחד בשבוע מהילדים, ואמון גבוה יותר ב-5 ברובע הדרומי", {"trust_south": 5, "weekly_tips": 1}),
    ("shooting_range", 12, "station", "אימון קליעה לשוטרים ואתגרי מטווח", {"training": "shooting"}),
    ("interrogation_room", 12, "station", "חלון מראה, שולחן ושעון. רפי נותן רמזים מהצד השני של החלון", {"training": "investigation"}),
    ("dispatch_room", 12, "station", "מוקד אמיתי לשלום: טווח הקשר גדל בקילומטר, קריאות עם פרטים מלאים ומפת יחידות חיה", {"radio_range_m": 1000}),
    ("gym", 12, "station", "חדר כושר, מלתחות ומטבחון. האנרגיה חוזרת מהר פי 1.5, ומצב הרוח עולה ב-3", {"training": "fitness", "mood": 3, "energy": 1.5}),
    ("briefing_room", 12, "station", "אימון משמעת, ותדריך לפני פשיטה שמעלה את מצב הרוח של המשתתפים ב-5", {"training": "discipline", "briefing_mood": 5}),
    ("parking_1", 24, "yard", "מקום ל-10 רכבים בחצר במקום 4", {"parking": 10}),
    ("parking_2", 24, "yard", "מקום ל-20 רכבים", {"parking": 20}),
    ("clinic", 12, "station", "פצוע קל חוזר באותו יום, וזמן ההחלמה של השאר מתקצר ב-30%", {"injury_time": 0.7}),
    ("driving_track", 24, "yard", "אימון נהיגה ואתגרי נהיגה בחצר האחורית", {"training": "driving"}),
    ("kennel", 12, "yard", "בית ליחידת הכלבנים. בלי כלבייה רק רעם זמין", {"k9": True}),
    ("drone_room", 12, "station", "רחפן שממריא מהתחנה לכל העיר, וטעינת סוללות", {"drone_city": True}),
    ("forensic_lab_room", 24, "station", "ניתוח ראיות בדקות במקום ביום שלם, וחובה ליחידת הבלשים", {"lab": True}),
    ("camera_room", 24, "station", "הקלטה אחורה עד יום משחק, זיהוי לוחיות אוטומטי ומעקב ממצלמה למצלמה", {"camera_room": True}),
    ("harbor_substation", 24, "harbor", "רציף לסירות ובסיס לצוות הימי. יחידות מגיעות לנמל מהר פי 2", {"response_harbor": 0.5, "boats": 4}),
    ("district_substation", 24, "district", "שתי ניידות חונות בשכונה שתבחר. זמן התגובה שם מתקצר בחצי, והפשע יורד עוד 1 ליום", {"response": 0.5, "crime_day": -1}),
    ("helipad", 36, "roof", "המסוק חונה על הגג. זמן ההגעה מתקצר משלוש דקות לדקה", {"helicopter_eta_min": 1}),
]

# uniform id -> how it changes the player's look
WARDROBE = {
    "uniforms": {
        "day_uniform": {}, "casual_clothes": {"outfit": "civilian", "shirt": "#5f7896", "pants": "#2b3347", "hat": "none"},
        "raincoat": {"jacket": "#d9b62c", "has_jacket": True, "coat": True},
        "winter_uniform": {"jacket": "#26304a", "has_jacket": True, "coat": True, "collar": "#8a7a66"},
        "night_patrol_uniform": {"shirt": "#1a2338", "pants": "#141a2a", "reflective": True},
        "dress_uniform": {"shirt": "#1c2a55", "pants": "#1c2a55", "gold_trim": True, "hat": "police"},
        "moto_uniform": {"jacket": "#17181b", "has_jacket": True, "outfit": "leather", "hat": "none"},
        "marine_uniform": {"shirt": "#e8ecf0", "pants": "#1b2742", "hat": "police"},
        "special_uniform": {"shirt": "#20242a", "pants": "#1b1e23", "jacket": "#2c3138", "has_jacket": True, "hat": "knit"},
        "coat_command": {"jacket": "#1a2a5e", "has_jacket": True, "coat": True, "gold_trim": True, "hat": "police"},
        "dress_white": {"shirt": "#f1f1ec", "pants": "#f1f1ec", "gold_trim": True, "hat": "police"},
    },
    "hats": {"hat_visor": "police", "hat_winter": "knit", "hat_dress": "police_gold"},
    "glasses": {"sunglasses": "#101114", "glasses_clear": "#8a8f98"},
    "watches": {"watch_steel": "#c4c9d0", "watch_field": "#3b4636", "watch_gold": "#d4a72c"},
    "housing": {
        "field_bed": {"energy": 0.7, "mood": 0, "cars": 0}, "studio_apartment": {"energy": 1.0, "mood": 0, "cars": 0},
        "city_apartment": {"energy": 1.0, "mood": 5, "cars": 1}, "hill_house": {"energy": 1.0, "mood": 8, "cars": 4},
    },
}
WARDROBE_NOTES = {
    "DAY_UNIFORM": "המדים שאיתם מתחילים", "CASUAL_CLOTHES": "לסיור שקט. תושבים וחשודים לא מזהים שוטר",
    "RAINCOAT": "בגשם אתה לא נרטב, והריצה לא נחלשת", "WINTER_UNIFORM": "לסערה ולערפל בנמל",
    "NIGHT_PATROL_UNIFORM": "פסים מחזירי אור. נהגים רואים אותך מוקדם במחסום", "DRESS_UNIFORM": "לטקסים. בטקס גדול לובשים אותם לבד",
    "MOTO_UNIFORM": "מגפיים ומעיל עור", "MARINE_UNIFORM": "לסירות ולנמל", "SPECIAL_UNIFORM": "ליחידה המיוחדת",
    "COAT_COMMAND": "מעיל ארוך לקצין בכיר", "DRESS_WHITE": "מדי המפקד, לטקסים",
    "SUNGLASSES": "פחות סנוור בזריחה ובשקיעה", "GLASSES_CLEAR": "רק בשביל המראה", "HAT_VISOR": "הכובע הרשמי",
    "HAT_WINTER": "חם ופשוט", "HAT_DRESS": "עם שוליים מוזהבים", "WATCH_STEEL": "שעון פשוט ואמין", "WATCH_FIELD": "חזק, עם תאורה",
    "WATCH_GOLD": "מציג גם את מד הפשע של השכונה שאתה בה",
    "FIELD_BED": "בחדר האחורי בתחנה. האנרגיה מתמלאת עד 70%", "STUDIO_APARTMENT": "מעל הדיינר ברובע הדרומי. אנרגיה מלאה וארון מדים",
    "CITY_APARTMENT": "ליד הכיכר המרכזית. אנרגיה מלאה, מצב רוח אישי וחניה לרכב אחד",
    "HILL_HOUSE": "נוף לים, חניה ל-4 רכבים ו\"חדר התיקים\". נקודת יציאה מהירה לגבעה ולמרכז",
    "OLD_SEDAN": "אמין ואיטי", "WORK_PICKUP": "נוח לשטח", "SPORTS_COUPE": "מהיר מאוד. מאיר מתלהב ממנו",
    "BIG_SUV": "גדול, גבוה וחזק", "CLASSIC_RESTORED": "מאיר ובאדי משחזרים אותה יחד",
    "TEAM_PIZZA": "מצב הרוח של כל המשמרת עולה ב-5. פעם ביום", "TEAM_PASTRIES": "מניסים האופה. מצב הרוח עולה ב-4, והאמון בשוק ב-1. פעם ביום",
}

# Things that stand in the station: id, text, note, condition, kind
TROPHIES = [
    ("father_photo", "התמונה של אבא", "שמעון שגיא בפתח התחנה, לפני 15 שנה. מצאת אותה מאחורי ארון בחדר המפקד.", {"mission": "m_0_1"}, "photo"),
    ("first_cuffs", "האזיקון הראשון", "אזיקון הפלסטיק של רפי, מהמרדף ברחוב 3.", {"mission": "m_0_1"}, "shelf"),
    ("warehouse_sign", "השלט מרחוב 9", "השלט של המחסן שבו היה כל ציוד התחנה.", {"mission": "m_0_3"}, "shelf"),
    ("snake_chain", "השרשרת של הנחש", "שרשרת הכסף של טוני ריבס. מדליה ירוקה על המדים.", {"boss": "snake"}, "medal"),
    ("baron_cane", "המקל של הברון", "מקל עם ראש פליז. מדליה אפורה על המדים.", {"boss": "baron"}, "medal"),
    ("captain_cap", "כובע הקברניט", "הקפטן הניח אותו על ההגה של \"הגל השחור\". מדליה כחולה.", {"boss": "captain"}, "medal"),
    ("fox_pin", "סיכת השועל", "סיכה מכסף מהדש של ריצ'רד וויין. מדליה כסופה.", {"boss": "fox"}, "medal"),
    ("black_rook", "הצריח השחור", "הכלי שהיה חסר בלוח השחמט. מדליה שחורה עם כוכב זהב.", {"boss": "shadow"}, "medal"),
    ("clean_south", "מפתח הרובע הדרומי", "התושבים נתנו אותו בבוקר שבו נדלקו כל הפנסים.", {"clean": 0}, "shelf"),
    ("clean_market", "משקולת מהשוק", "מאזני פליז מהשוק המקורה, מתנה מהסוחרים.", {"clean": 1}, "shelf"),
    ("clean_industrial", "בורג הזהב", "מפועלי מפעל הפלדה.", {"clean": 2}, "shelf"),
    ("clean_harbor", "פנס המגדלור הקטן", "מאלברט פיין, שומר המגדלור.", {"clean": 3}, "shelf"),
    ("clean_downtown", "דגם מגדל השעון", "מראש העיר פרנקלין.", {"clean": 4}, "shelf"),
    ("clean_hill", "מפת הגבעה", "ציור שמן של דרך הנוף בשקיעה.", {"clean": 5}, "shelf"),
    ("clean_outskirts", "דגל המסלול", "הדגל של מסלול המרוצים החוקי.", {"clean": 6}, "shelf"),
    ("hundred_arrests", "לוחית 100 מעצרים", "חרוט עליה: \"100 מעצרים, תחנת הרובע הדרומי\".", {"stat": ["arrests", 100]}, "shelf"),
    ("clean_hands", "כפפות לבנות", "50 מעצרים נקיים, בלי אף פגיעה.", {"stat": ["clean_arrests", 50]}, "shelf"),
    ("life_keeper", "שומר החיים", "10 חיים שניצלו. האות שד\"ר לוי ביקש להעניק.", {"stat": ["lives_saved", 10]}, "medal"),
    ("kids_home", "ציור מהמועדון", "20 בנים חזרו הביתה או למועדון. הם ציירו את התחנה.", {"stat": ["kids_returned", 20]}, "photo"),
    ("sealed_case", "תיק סגור הרמטית", "התיק הראשון שהגיע ל-100. דייוויס חתם עליו בעט שלו.", {"stat": ["sealed_cases", 1]}, "shelf"),
]
# The photo's story grows with the chapters: (condition, text)
FATHER_PHOTO = [
    ({"mission": "m_0_1"}, "אבא עומד מתחת לשלט של התחנה, עם אותו שעון שיש לך על היד. מישהו הוריד את התמונה מהקיר ודחף אותה מאחורי הארון."),
    ({"mission": "m_0_4"}, "החזרת אותה לקיר. אבא בטלפון: \"שמעתי שהאורות בתחנה דלקו אתמול בלילה. חשבתי שאני חולם.\""),
    ({"boss": "snake"}, "שאול מהמכולת עצר מול התמונה: \"הוא היה קונה אצלי לחמניות. אף פעם לא לקח בחינם.\" בגב התמונה כתוב תאריך: יום לפני שהודח."),
    ({"boss": "baron"}, "בספר הכחול מופיע תשלום מהחודש שבו אבא הודח. הוא לא קיבל אותו. מישהו שילם כדי שיאשימו אותו."),
    ({"boss": "captain"}, "קרל יוהנסון זיהה את האיש שעומד בקצה התמונה, חצי בצל. \"הוא היה אז סגן המפקד. חתכו אותו מהעותק שלי.\""),
    ({"mission": "m_4_8"}, "התיק מהחדר הסודי מוכיח: אבא סירב לשוחד, והאשימו אותו במקום. ליד התמונה תלוי עכשיו המכתב שמנקה את שמו."),
    ({"boss": "shadow"}, "האיש שבקצה התמונה כבר לא בצל. התמונה חוזרת לקיר \"המפקדים של טרומדוור\", במקום הראשון."),
]
SENDERS = {
    "davies": "התובע דייוויס", "mayor": "ראש העיר פרנקלין", "graves": "ניצב גרייבס", "father": "אבא – שמעון שגיא", "shalom": "המוקדן שלום",
    "buddy": "באדי המכונאי", "lab": "המעבדה", "gavriel": "המאמן גבריאל", "levy": "ד\"ר לוי", "city": "עיריית טרומדוור", "rafi": "רפי",
    "meir": "מאיר", "jimmy": "ג'ימי", "academy": "האקדמיה לשוטרים", "agent": "סוכן הדירות", "watch": "חדר המצלמות",
}
# id, sender, trigger, delay in days, subject, body
MESSAGES = [
    ("graves_welcome", "graves", {"mission": "m_0_1"}, 0, "ברוך הבא לתחנה", "בן, קיבלתי את הדיווח על הגנב מהמכולת. התחלה יפה. התחנה הזאת ישנה, אל תצפה ממנה ליותר מדי. ניצב הרולד גרייבס."),
    ("mayor_opening", "mayor", {"mission": "m_0_4"}, 0, "תקציב שבועי לתחנה", "שמעתי שהאורות חזרו לתחנה ברחוב 4. מהשבוע העירייה מעבירה לכם תקציב שבועי: 500 דולר כפול הדרגה שלך. זה לא הרבה, אבל זה שלכם."),
    ("father_lights", "father", {"mission": "m_0_4"}, 1, "האורות בתחנה", "שמעתי שהאורות בתחנה דלקו אתמול בלילה. חשבתי שאני חולם. תשמור על הדלת האחורית, היא תמיד נתקעת כשקר. אבא."),
    ("graves_slow", "graves", {"mission": "m_1_1"}, 1, "עצה קטנה", "אל תתקדם מהר מדי, בן. עיר כזאת לא אוהבת שינויים. אם משהו נראה לך גדול מדי, תעביר אליי. ניצב גרייבס."),
    ("davies_intro", "davies", {"mission": "m_1_1"}, 0, "ככה עובד תיק", "קיבלתי את המחברת השחורה. לכל ראש משפחה יש תיק, ובתיק יש מד עד 100. ב-80 אני חותם על צו מעצר. לא לפני. אני לא חותם על \"אני בטוח שזה הוא\". תביא לי נייר."),
    ("gavriel_noam", "gavriel", {"mission": "m_1_3"}, 0, "הילדים שלי", "אבא של נועם הסכים. רק ביום, רק מרחוק, ותמיד הביתה לפני החושך. כל דיווח עובר דרכי. אם אתה מעמיס עליהם, אני אגיד לך לעצור."),
    ("father_snake", "father", {"boss": "snake"}, 1, "הנחש", "קראתי בעיתון על הבית ברחוב 11. שאול מהמכולת עוד שם? תגיד לו שאני זוכר את החוב על הלחמניות. אני גאה בך. אבא."),
    ("graves_snake", "graves", {"boss": "snake"}, 0, "ברכות, ומילה אחת", "עצרת את ריבס. יפה. עכשיו תיתן לעיר לנוח קצת. אזור התעשייה הוא סיפור אחר לגמרי, ויש שם אנשים שתורמים לעיר."),
    ("father_baron", "father", {"boss": "baron"}, 1, "הברון", "הברון... פעם עצרתי את הנהג שלו. הוא יצא אחרי יום. עכשיו אני מבין למה. תבדוק מי חתם על השחרור. אבא."),
    ("graves_baron", "graves", {"boss": "baron"}, 0, "דו\"ח ביניים", "אני צריך ממך רשימה של כל מי שעובד על תיק הנמל. בשביל הסדר הטוב. ניצב גרייבס."),
    ("father_captain", "father", {"boss": "captain"}, 1, "הים", "הים לא סולח למי שממהר. טוב שלא מיהרת. כשתהיה לך שעה פנויה, בוא אליי לעיירה. השעון בחלון עוד מפגר בחמש דקות. אבא."),
    ("mayor_pressure", "mayor", {"mission": "m_4_5"}, 1, "לוחצים עליי", "במועצה רוצים שאקצץ לכם בתקציב. אני לא חותם. תביא לי סיבה שאי אפשר להתווכח איתה. פרנקלין."),
    ("father_truth", "father", {"mission": "m_4_8"}, 0, "המכתב", "קראתי אותו שלוש פעמים. חיכיתי חמש עשרה שנה שמישהו יגיד את זה. לא חשבתי שזה יהיה הבן שלי. אבא."),
    ("agent_house", "agent", {"boss": "fox"}, 1, "הבית על הגבעה", "עד אתמול לא היו בתים פנויים. מהיום יש. נוף לים, חניה לארבעה רכבים. תגיד מילה והמפתח שלך."),
    ("mayor_keys", "mayor", {"boss": "fox"}, 0, "המפתחות למטה הראשי", "הבניין עומד ריק כבר שנים. המפתחות אצלך. תיכנס, תסתכל. עוד לא מעבירים לשם רהיטים, אבל אני רוצה שתתחיל לדמיין. פרנקלין."),
    ("graves_suspension", "graves", {"mission": "m_5_7"}, 0, "הודעת השעיה", "בעקבות תלונה, אתה מושעה עד הודעה חדשה. קופת התחנה מוקפאת. תחזיר את המפתחות של המטה. ניצב הרולד גרייבס."),
    ("father_suspension", "father", {"mission": "m_5_7"}, 0, "אל תיתן להם", "הם השעו גם אותי פעם. אל תיתן להם להחליט מי אתה. אבא."),
    ("mayor_commander", "mayor", {"boss": "shadow"}, 1, "המפקד", "חתמתי הבוקר על המסמך. אין יותר תחנה ריקה בעיר הזאת, ואין יותר מטה סגור. ברוך הבא למשרד שלך, המפקד. פרנקלין."),
    ("shalom_jail", "shalom", {"event": "cells_full"}, 0, "התאים מלאים", "אין לי איפה לשים את העצור הבא. שלחתי אותו לכלא המרכזי עם ניידת. היא תחזור בעוד כמה שעות. הרחבה של התאים תפתור את זה."),
    ("buddy_old_car", "buddy", {"rank": 2}, 0, "הזקנה במוסך", "יש כאן ניידת ישנה מאחורי הברזנט. אני קורא לה \"הזקנה\". עם מוסך מסודר ו-1,500 דולר היא תיסע כמו לפני עשר שנים. טוב, כמעט."),
    ("academy_open", "academy", {"rank": 4}, 0, "רשימת מועמדים", "מהיום מגיעה אליך רשימה חדשה בתחילת כל שבוע. השוטר הראשון שלך כבר מחכה. הרשימה בטאבלט, בלשונית \"צוות\"."),
    ("levy_clinic", "levy", {"rank": 7}, 0, "מרפאה בתחנה", "אני רואה את השוטרים שלך יותר מדי. עם מרפאה קטנה בתחנה, פצוע קל חוזר אליך באותו יום. תחשוב על זה. ד\"ר לוי."),
    ("watch_room", "shalom", {"rank": 12}, 0, "חדר המצלמות", "אישרו לנו חדר מצלמות. 30,000 דולר, ואני יכול להריץ אחורה יום שלם. תגיד מילה."),
]
# Visitors who leave a note on the board: (id, lowest trust, highest trust, text)
VISITORS = [
    ("lost_dog", 0, 100, "הכלב שלי ברח ליד המגרש. חום, אוזן אחת עומדת. קוראים לו ברוש."),
    ("no_sleep", 0, 40, "כל לילה עוצר כאן רכב עם מנוע מרעיש. אתם עושים משהו?"),
    ("afraid", 0, 30, "אני לא כותב את השם שלי. רק תדעו שאנחנו רואים הכל."),
    ("lamp", 0, 60, "הפנס מול הבית שלי כבוי כבר חצי שנה. אבא שלי נפל שם אתמול. הוא בסדר."),
    ("thanks_quiet", 35, 100, "אתמול בלילה היה שקט. פעם ראשונה מזה שנים. תודה."),
    ("bike", 20, 100, "גנבו לי את האופניים מהחצר. אדומים, עם פעמון. אם תמצאו, אני בבניין ב'."),
    ("grocery", 40, 100, "שמעתי שהגובים כבר לא באים למכולת. שאול שר היום כשסידר את המדפים."),
    ("wave", 60, 100, "הבן שלי רוצה להיות שוטר. הוא בן שבע. שמרתם לו מקום?"),
    ("cake", 75, 100, "השארתי לכם מגש מאפים אצל שלום. תאכלו כשהוא חם."),
    ("call_us", 75, 100, "אם אתם צריכים מישהו שיעמוד בפינה ויגיד לכם מה הוא רואה, אני פנוי אחרי ארבע."),
    ("old_days", 50, 100, "הכרתי את שמעון שגיא. אתה הולך כמוהו."),
    ("parking", 0, 100, "הניידת שלכם חוסמת לי את הכניסה. אני לא מתלונן, רק אומר."),
]
CLEAN_EVENTS = {
    0: "הבוקר נדלקו ברובע הדרומי כל הפנסים בבת אחת. שאול פתח את התריס לפני כולם, ובמגרש כבר כדררו.",
    1: "בשוק הישן תלו אורות בין הבניינים. ניסים מחלק לחמניות חמות, והדוכנים נשארים פתוחים עד הערב.",
    2: "הצפירה של הבוקר נשמעה אחרת. מפעל הקרטונים עובד באמת, והעשן מהארובות בהיר.",
    3: "הדייגים יצאו בשחר, כולם יחד. המגדלור נשאר דלוק כל הלילה, רק בשביל היופי.",
    4: "במסכי הכיכר כתוב \"תודה, משטרת טרומדוור\". השלט של וויין אחזקות ירד מהמגדל.",
    5: "שערי הווילות פתוחים. בנים רוכבים על אופניים ברחוב האורנים, והאחוזה תהפוך למוזיאון של העיר.",
    6: "כביש 9 שקט. הבסיס הנטוש נסגר בבטון, ומגדל הרדיו משדר מוזיקה והודעות לתושבים.",
}
CEREMONY = {
    # rank -> what is said (Graves until 5.7, then the mayor), the item and the perk
    2: ("שוטר סיור. מהיום יש לך אזיקים אמיתיים.", "משרוקית שירות", "סיבולת הריצה עולה ב-10%"),
    3: ("אקדח זה לא כוח. זה אחריות. תזכור את זה.", "כובע מצחייה רשמי", "טעינה מהירה יותר ב-10%"),
    4: ("עכשיו יש לך על מי לפקד. תלמד את השם של כל אחד.", "שעון יד עם תאורה", "טווח הקשר גדל ל-2 קילומטר"),
    5: ("סמל. פס זהב ראשון. התחנה הזאת מתחילה להיראות כמו תחנה.", "אולר שירות", "עוד 2 מקומות בתאי המעצר"),
    6: ("אל תתקדם מהר מדי, בן. עיר כזאת לא אוהבת שינויים.", "משקפי נהיגה", "נזק לניידת שלך בהתנגשות קטן ב-10%"),
    7: ("על אופנוע אין דלתות להתחבא מאחוריהן.", "כפפות רכיבה", "יציבות באופנוע טובה יותר ב-15%"),
    8: ("כלב טוב שווה שלושה שוטרים. אל תגיד להם שאמרתי.", "משרוקית כלבנים", "הכלבים מוצאים ראיות מהר יותר ב-20%"),
    9: ("קצין. אבא שלך עמד בדיוק כאן כשקיבל את העלה שלו.", "מפת העיר המקופלת של אבא", "עוד 4 מקומות בתאי המעצר"),
    10: ("מפקח. עכשיו רואים אותך מלמעלה. וגם אתה רואה.", "טאבלט שטח", "הקשר מכסה את כל העיר בתוך כביש הטבעת"),
    11: ("בלשים שואלים שאלות. לא כולם אוהבים תשובות.", "זכוכית מגדלת של בלש", "איסוף ראיות מהיר יותר ב-25%"),
    12: ("מצלמות בכל פינה. תיזהר ממה שאתה רואה.", "עט כסף מראש העיר", "תור סבלנות נוסף בחדר החקירות"),
    13: ("הים שייך למי שמכיר אותו. תכיר אותו.", "משקפת ימית עם מצפן", "תמרון סירות טוב יותר ב-10%"),
    14: ("רב-פקד. יש לך יותר אנשים ממה שהיה לי בגיל שלך.", "מעיל שרד לחורף", "מצב הרוח של כל השוטרים עולה ב-5"),
    15: ("שריון מגן מכדורים. לא מהחלטות.", "כובע קצינים עם שוליים מוזהבים", "העמידות שלך עולה ב-15%"),
    16: ("היחידה המיוחדת עומדת לרשותך. תבחר היטב מתי.", "קסדה טקטית עם מצלמה", "היחידה המיוחדת מגיעה מהר יותר ב-25%"),
    17: ("ניצב. עכשיו אנחנו באותה דרגה, כמעט.", "אוזניות טייס", "מטרה שסימנת מהמסוק מופיעה אצל כל היחידות"),
    18: ("אני מעניק אותה בשם העיר. הפעם באמת בשם העיר.", "מחברת עור של המודיעין", "אירוע פשע מופיע במפה חצי דקה לפני הדיווח"),
    19: ("סגן המפקד. עוד מדרגה אחת, והיא שלך.", "מקל פיקוד", "עוד 10 מקומות בתאים, ותחנות המשנה מגיבות לבד"),
    20: ("מפתח העיר הזאת היה אצלי במגירה. הוא תמיד חיכה למישהו כמוך.", "מפתח העיר", "מצב הרוח של כל השוטרים עולה ב-10"),
}
INSIGNIA = {
    1: "כותפת כחולה חלקה", 2: "פס כסוף אחד", 3: "שני פסים כסופים", 4: "שלושה פסים כסופים", 5: "פס זהב אחד", 6: "שני פסי זהב",
    7: "שלושה פסי זהב", 8: "שלושה פסי זהב וכוכב קטן", 9: "עלה זהב אחד", 10: "עלה זהב ופס", 11: "שני עלי זהב", 12: "כוכב זהב אחד",
    13: "כוכב זהב ופס", 14: "שני כוכבי זהב", 15: "שני כוכבים ופס", 16: "שלושה כוכבי זהב", 17: "כתר כסף", 18: "כתר כסף וכוכב",
    19: "כתר זהב", 20: "סמל המשטרה הכסוף עם כתר זהב",
}


# The player's body (partE 3.5, partD housing and gym): stamina of 100, 8 a second in a sprint, back 6 walking and 12
# standing, no sprint under 20. Energy: down in a day of work, up in the station (faster with the gym), full after sleep.
PLAYER_FORM = {
    "stamina": 100.0, "sprint_per_s": 8.0, "walk_per_s": 6.0, "stand_per_s": 12.0, "tired_below": 20.0, "rested_above": 40.0, "tired_speed_mps": 3.7,
    "energy_per_hour": -2.5, "energy_station_per_hour": 5.0, "least_share": 0.6, "training_factor": 1.1, "training_hours": 1.0,
}


def build() -> None:
    rooms = []
    for rid, hours, where, note, effects in ROOMS:
        s("ROOM_NOTE_" + rid.upper(), note)
        rooms.append({"id": rid, "build_hours": hours, "where": where, "effects": effects})
    write_json("data/station/rooms.json", {"base_cells": 4, "base_parking": 4, "base_radio_range_m": 1200,
               "upgraded_radio_range_m": 2000, "city_radio_rank": 10, "all_radio_rank": 18, "hq_cells": 40,
               "rank_cell_bonus": {"5": 2, "9": 4, "19": 10}, "helicopter_eta_min": 3, "rooms": rooms})
    write_json("data/station/garage.json", {"delivery_hours": 1, "repair_hours_per_stage": 1, "damage_stages": 4,
               "first_side_number": 11, "old_cruiser_modifiers": {"accel": 0.82, "top_speed": 0.86, "brake_distance": 1.2},
               "types": {"station_car": {"cell": 1, "kind": "car"}, "old_cruiser": {"cell": 1, "kind": "car"}, "new_cruiser": {"cell": 1, "kind": "car"},
                         "prisoner_van": {"cell": 6, "kind": "car"}, "motorcycle": {"cell": 0, "kind": "motorcycle"},
                         "k9_vehicle": {"cell": 0, "kind": "car"}, "jeep": {"cell": 1, "kind": "car"},
                         "pursuit_cruiser": {"cell": 1, "kind": "car"}, "unmarked_car": {"cell": 1, "kind": "car"},
                         "police_boat": {"cell": 0, "kind": "boat"}, "armored_cruiser": {"cell": 2, "kind": "car"},
                         "command_vehicle": {"cell": 0, "kind": "car"}, "helicopter": {"cell": 0, "kind": "air"},
                         "old_sedan": {"cell": 0, "kind": "private"}, "work_pickup": {"cell": 0, "kind": "private"},
                         "sports_coupe": {"cell": 0, "kind": "private"}, "big_suv": {"cell": 0, "kind": "private"},
                         "classic_restored": {"cell": 0, "kind": "private"}},
               "upgrades": [{"id": u[0], "kind": u[2], "level": u[3], "hours": u[6], "effects": u[7]} for u in UPGRADES]})
    for key, text in WARDROBE_NOTES.items():
        s("PERSONAL_NOTE_" + key, text)
    write_json("data/station/wardrobe.json", WARDROBE)
    write_json("data/station/player_form.json", PLAYER_FORM)
    for tid, name, note, _cond, _kind in TROPHIES:
        s("TROPHY_" + tid.upper(), name)
        s("TROPHY_NOTE_" + tid.upper(), note)
    photo = []
    for i, (cond, text) in enumerate(FATHER_PHOTO, 1):
        photo.append({"when": cond, "text_key": s(f"FATHER_PHOTO_{i}", text)})
    write_json("data/station/trophies.json", {"trophies": [{"id": t[0], "when": t[3], "kind": t[4]} for t in TROPHIES], "father_photo": photo})
    for key, text in SENDERS.items():
        s("SENDER_" + key.upper(), text)
    rows = []
    for mid, sender, when, delay, subject, body in MESSAGES:
        rows.append({"id": mid, "from": sender, "when": when, "delay_days": delay,
                     "subject": s("MSG_" + mid.upper(), subject), "body": s("MSG_" + mid.upper() + "_BODY", body)})
    write_json("data/station/messages.json", {"messages": rows})
    visitors = [{"id": v[0], "min_trust": v[1], "max_trust": v[2], "text_key": s("VISITOR_NOTE_" + v[0].upper(), v[3])} for v in VISITORS]
    write_json("data/station/visitors.json", {"per_day": [2, 4], "keep_notes": 8, "visitors": visitors})
    for d, text in CLEAN_EVENTS.items():
        s(f"CLEAN_EVENT_{d}", text)
    for rank, (line, item, perk) in CEREMONY.items():
        s(f"CEREMONY_LINE_{rank}", line)
        s(f"CEREMONY_ITEM_{rank}", item)
        s(f"CEREMONY_PERK_{rank}", perk)
    for rank, text in INSIGNIA.items():
        s(f"CEREMONY_BADGE_{rank}", text)
    many("""
CEREMONY_ITEM_1 = פנקס דוחות ועט
CEREMONY_PERK_1 = מתחילים מאפס
""")
