"""Prices that partD / partB list and the first economy tables did not have: Buddy's garage, hats and watches, the youth
club's upgrades and the headquarters wings (partD 'מוסך באדי', 'מדים', partB 'שדרוגי המועדון', partD 'המעבר למטה')."""
from common import s, write_price_table

# id, name, kind, level, price, rank, hours, effects
UPGRADES = [
    ("upg_engine_1", "מנוע רמה 1", "engine", 1, 1500, 2, 1, {"accel": 1.08}),
    ("upg_engine_2", "מנוע רמה 2", "engine", 2, 3500, 5, 12, {"accel": 1.15, "top_speed": 1.08}),
    ("upg_engine_3", "מנוע רמה 3", "engine", 3, 7000, 9, 12, {"accel": 1.25, "top_speed": 1.15}),
    ("upg_brakes_1", "בלמים רמה 1", "brakes", 1, 1000, 2, 1, {"brake_distance": 0.9}),
    ("upg_brakes_2", "בלמים רמה 2", "brakes", 2, 2500, 5, 12, {"brake_distance": 0.8, "wet_grip": 1.08}),
    ("upg_brakes_3", "בלמים רמה 3", "brakes", 3, 5000, 9, 12, {"brake_distance": 0.7, "wet_grip": 1.08, "no_brake_fade": True}),
    ("upg_tires_street", "צמיגי רחוב", "tires", 1, 800, 2, 1, {"grip": 1.05}),
    ("upg_tires_pursuit", "צמיגי מרדף", "tires", 2, 2000, 6, 1, {"grip": 1.12, "wet_grip": 1.15}),
    ("upg_tires_runflat", "צמיגים נגד תקר", "tires", 3, 4000, 10, 12, {"grip": 1.12, "wet_grip": 1.15, "runflat_m": 1000}),
    ("upg_armor_1", "שריון רמה 1", "armor", 1, 4000, 6, 12, {"damage": 0.8, "mass": 1.05}),
    ("upg_armor_2", "שריון רמה 2", "armor", 2, 9000, 12, 12, {"damage": 0.6, "mass": 1.10, "bulletproof_glass": True}),
    ("upg_push_bumper", "פגוש דחיפה", "bumper", 1, 1200, 5, 1, {"pit_stability": 1.25, "front_protected": True}),
    ("upg_spotlight", "זרקור צד", "spotlight", 1, 600, 3, 1, {"side_spotlight": True}),
    ("upg_computer", "מחשב ניידת", "computer", 1, 1500, 4, 1, {"mdt": True}),
    ("siren_yelp", "סירנה יאפ – צפצוף מהיר", "siren", 1, 300, 4, 1, {"tone": 2, "yield_faster": 1.10}),
    ("siren_hilo", "סירנה היי-לו", "siren", 1, 500, 8, 1, {"tone": 3, "heard_farther": 1.20}),
    ("siren_rumbler", "סירנה רועם – בס נמוך", "siren", 1, 800, 12, 1, {"tone": 4, "rumble": True}),
    ("paint_classic", "צביעה שחור-לבן קלאסית", "paint", 1, 0, 2, 1, {}),
    ("paint_city_blue", "צביעה כחול-לבן עירונית", "paint", 1, 400, 5, 12, {"patrol_trust": 1}),
    ("paint_unmarked", "צביעה סמויה בלי סימון", "paint", 1, 1000, 11, 12, {"unmarked": True}),
    ("paint_seven", "צביעת שבע השכונות – זהב וכחול", "paint", 1, 1500, 20, 12, {"parade": True}),
]
UPGRADE_NOTES = {
    "upg_engine_1": "תאוצה טובה יותר ב-8%", "upg_engine_2": "תאוצה טובה יותר ב-15%, מהירות מרבית גבוהה ב-8%",
    "upg_engine_3": "תאוצה טובה יותר ב-25%, מהירות מרבית גבוהה ב-15%", "upg_brakes_1": "מרחק הבלימה מתקצר ב-10%",
    "upg_brakes_2": "מרחק הבלימה מתקצר ב-20%, פחות החלקה בגשם",
    "upg_brakes_3": "מרחק הבלימה מתקצר ב-30%, והבלמים לא מתחממים במרדף ארוך",
    "upg_tires_street": "אחיזה טובה יותר ב-5%", "upg_tires_pursuit": "אחיזה טובה יותר ב-12%, הרבה פחות החלקה בגשם",
    "upg_tires_runflat": "אחרי דוקרנים אפשר לנסוע עוד קילומטר אחד, לאט",
    "upg_armor_1": "נזק לגוף הרכב קטן ב-20%, משקל גדול ב-5%",
    "upg_armor_2": "נזק קטן ב-40%, חלונות חסיני ירי, משקל גדול ב-10%",
    "upg_push_bumper": "תמרון ההסטה יציב יותר, והחזית לא נשברת", "upg_spotlight": "מאיר סמטאות וחלונות בלילה",
    "upg_computer": "קריאות עם כל הפרטים ותמונה, ובדיקת לוחית שמראה איפה הרכב נראה לאחרונה",
    "siren_yelp": "לצמתים. רכבים מפנים דרך מהר יותר ב-10%", "siren_hilo": "נשמעת רחוק יותר ב-20%",
    "siren_rumbler": "מרעידה רכבים מסביב, וגם נהג עם חלון סגור שם לב", "paint_classic": "ברירת המחדל של המשטרה",
    "paint_city_blue": "מראה חדש. אמון התושבים עולה ב-1 בשכונה שהרכב מסייר בה",
    "paint_unmarked": "בלי סימון. חשודים מזהים את הרכב מאוחר יותר",
    "paint_seven": "זהב וכחול עם סמל המשטרה, לטקסים",
}


def build() -> None:
    items = []
    for uid, name, kind, level, price, rank, _hours, _effects in UPGRADES:
        s("SHOP_" + uid.upper(), name)
        s("GARAGE_NOTE_" + uid.upper(), UPGRADE_NOTES[uid])
        items.append({"id": uid, "category": "vehicle_upgrade", "price": price, "rank": rank, "item": "garage", "repeat": True})
    write_price_table("data/economy/garage_prices.tres", "garage", items)
    extra = [
        # Hats, watches and glasses (partD: hats 40-120, watches 150-1,200).
        ("hat_visor", "כובע מצחייה", "accessory", 40, 1, {}), ("hat_winter", "כובע צמר לחורף", "accessory", 60, 3, {}),
        ("hat_dress", "כובע טקס", "accessory", 120, 5, {}), ("glasses_clear", "משקפי ראייה דקים", "accessory", 70, 1, {}),
        ("watch_steel", "שעון פלדה", "accessory", 150, 1, {}), ("watch_field", "שעון שטח", "accessory", 450, 6, {}),
        ("watch_gold", "שעון זהב עם מד השכונה", "accessory", 1200, 12, {}),
        ("coat_command", "מעיל שרד כחול ארוך", "uniform", 700, 14, {}),
        ("dress_white", "מדי שרד לבנים", "uniform", 0, 20, {"given": True}),
        ("casual_clothes", "בגדים אזרחיים", "uniform", 0, 1, {"given": True}),
    ]
    personal = []
    for iid, name, category, price, rank, more in extra:
        s("SHOP_" + iid.upper(), name)
        personal.append({"id": iid, "category": category, "wallet": "personal", "price": price, "rank": rank, **more})
    write_price_table("data/economy/personal_extra.tres", "personal_extra", personal)
    station = [
        ("club_hoops", "מועדון: סלים חדשים ורצפה", "club", 1500, 1, {"item": "youth_club"}),
        ("club_computers", "מועדון: פינת מחשבים", "club", 2000, 1, {}),
        ("club_darkroom", "מועדון: חדר צילום", "club", 2000, 1, {"item": "youth_club"}),
        ("club_kitchen", "מועדון: מטבח וארוחות", "club", 2500, 1, {"item": "youth_club"}),
        ("club_indoor_court", "מועדון: מגרש מקורה", "club", 8000, 1, {"item": "youth_club"}),
        ("hq_academy", "המטה הראשי: אקדמיה פנימית", "hq", 40000, 20, {}),
        ("hq_hall", "המטה הראשי: היכל ההישגים", "hq", 10000, 20, {}),
    ]
    table = []
    for iid, name, category, price, rank, more in station:
        s("SHOP_" + iid.upper(), name)
        table.append({"id": iid, "category": category, "price": price, "rank": rank, **more})
    write_price_table("data/economy/station_extra.tres", "station_extra", table)
