"""What every district looks like at each crime tier (partA: tier table and "what changes" lists)."""
from common import s, write_json

# lowest crime of the tier -> share of graffiti left, lamps lit, shops open, pedestrian factor
TIERS = [
    {"id": "crime", "from": 75, "graffiti": 1.0, "lamps": 0.4, "shops": 0.3, "people": 0.5},
    {"id": "dangerous", "from": 50, "graffiti": 0.7, "lamps": 0.6, "shops": 0.5, "people": 0.7},
    {"id": "recovering", "from": 25, "graffiti": 0.4, "lamps": 0.8, "shops": 0.7, "people": 0.9},
    {"id": "almost", "from": 1, "graffiti": 0.15, "lamps": 0.95, "shops": 0.9, "people": 1.0},
    {"id": "clean", "from": 0, "graffiti": 0.0, "lamps": 1.0, "shops": 1.0, "people": 1.2},
]
# prop, "below" = it stands while crime <= that, "above" = it stands while crime >= that;
# place: "shop" (by a share of the shop fronts), "lamp" (next to a share of the lamps), "wall" (on side walls),
# "loc" (at a location of the city) or "at" (city metres x, z and a yaw in degrees)
PROPS = {
    0: [
        {"prop": "sofa", "above": 60, "place": "lamp", "share": 0.06}, {"prop": "barrel", "above": 50, "place": "lamp", "share": 0.06}, {"prop": "trash_bags", "above": 40, "place": "lamp", "share": 0.16},
        {"prop": "food_stall", "below": 49, "place": "at", "at": [1546.0, 1984.6], "yaw": 0.0}, {"prop": "flower_box", "below": 24, "place": "shop", "share": 0.6}, {"prop": "bench", "below": 24, "place": "lamp", "share": 0.22},
        {"prop": "planter", "below": 24, "place": "lamp", "share": 0.3}, {"prop": "court_net", "below": 24, "place": "loc", "loc": "loc_court"},
        {"prop": "mural", "below": 0, "place": "wall", "count": 2}, {"prop": "bunting", "below": 0, "place": "loc", "loc": "loc_court"},
    ],
    1: [
        {"prop": "trash_bags", "above": 40, "place": "lamp", "share": 0.2}, {"prop": "barrel", "above": 60, "place": "lamp", "share": 0.05},
        {"prop": "market_stall", "below": 74, "place": "shop", "share": 0.2}, {"prop": "market_stall", "below": 49, "place": "shop", "share": 0.2}, {"prop": "wall_lantern", "below": 24, "place": "wall", "count": 14},
        {"prop": "flower_box", "below": 24, "place": "shop", "share": 0.5}, {"prop": "string_lights", "below": 0, "place": "lamp", "share": 0.5}, {"prop": "bench", "below": 24, "place": "lamp", "share": 0.15},
    ],
    2: [
        {"prop": "wreck", "above": 75, "place": "lamp", "share": 0.1}, {"prop": "wreck", "above": 50, "place": "lamp", "share": 0.06}, {"prop": "trash_bags", "above": 40, "place": "lamp", "share": 0.15},
        {"prop": "carton_stack", "below": 49, "place": "shop", "share": 0.3}, {"prop": "planter", "below": 24, "place": "lamp", "share": 0.2}, {"prop": "bench", "below": 24, "place": "lamp", "share": 0.12},
        {"prop": "mural", "below": 0, "place": "wall", "count": 2},
    ],
    3: [
        {"prop": "barrel", "above": 60, "place": "lamp", "share": 0.05}, {"prop": "trash_bags", "above": 40, "place": "lamp", "share": 0.12}, {"prop": "barrier", "below": 74, "place": "loc", "loc": "loc_customs"},
        {"prop": "fish_crates", "below": 49, "place": "lamp", "share": 0.14}, {"prop": "market_stall", "below": 24, "place": "shop", "share": 0.3}, {"prop": "bench", "below": 24, "place": "lamp", "share": 0.15},
        {"prop": "string_lights", "below": 0, "place": "lamp", "share": 0.35},
    ],
    4: [
        {"prop": "barrier", "above": 50, "place": "lamp", "share": 0.05}, {"prop": "news_screen", "below": 49, "place": "lamp", "share": 0.05}, {"prop": "planter", "below": 24, "place": "lamp", "share": 0.4},
        {"prop": "flower_box", "below": 24, "place": "shop", "share": 0.4}, {"prop": "city_flag", "below": 0, "place": "lamp", "share": 0.35}, {"prop": "bench", "below": 24, "place": "lamp", "share": 0.2},
    ],
    5: [
        {"prop": "closed_sign", "below": 49, "place": "loc", "loc": "loc_guard_company"}, {"prop": "bike", "below": 24, "place": "lamp", "share": 0.18}, {"prop": "planter", "below": 24, "place": "lamp", "share": 0.35},
        {"prop": "telescope", "below": 0, "place": "loc", "loc": "loc_hill_viewpoint"}, {"prop": "bench", "below": 24, "place": "lamp", "share": 0.15},
    ],
    6: [
        {"prop": "wreck", "above": 60, "place": "lamp", "share": 0.05}, {"prop": "barrel", "above": 50, "place": "lamp", "share": 0.05}, {"prop": "barrier", "below": 49, "place": "loc", "loc": "loc_quarry_gate"},
        {"prop": "planter", "below": 24, "place": "lamp", "share": 0.12}, {"prop": "city_flag", "below": 0, "place": "lamp", "share": 0.25},
    ],
}
# What the list of changes says in the tablet: district -> tier -> text
CHANGES = {
    0: ["הגרפיטי בכל מקום, ורוב הפנסים כבויים", "חלק מהגרפיטי על העילית נמחק, ושאול החליף את הנורה בשלט", "דוכן האוכל חזר לפינת רחוב 4, והילדים חזרו למועדון", "עציצים ליד החנויות, ספסלים חדשים ורשת חדשה במגרש", "ציור קיר חדש של העיר, וטורניר כדורסל בכל שבוע"],
    1: ["רוב הדוכנים סגורים", "יותר דוכנים פתוחים, ופחות כייסים בהמון", "עוד דוכנים נפתחו, והשוק מואר יותר", "פנסים חדשים בסמטאות, והדוכנים פתוחים עד הערב", "שוק לילה עם אורות תלויים בין הבניינים"],
    2: ["שלדי רכבים ברחוב", "פחות שלדי רכבים, והמגרש מסודר יותר", "מפעל הקרטונים עובד באמת", "עציצים ליד שערי המפעלים", "ציור קיר בצבעי העיר"],
    3: ["רציפים חשוכים", "יותר פנסים על הרציפים, ובדיקת מכס בשער", "הדייגים יוצאים שוב בשחר", "שוק דגים קטן ליד המעגן", "המעגן מואר כל הלילה"],
    4: ["מאבטחים בכל פינה", "פחות מאבטחים סביב מגדל הזכוכית", "על המסכים מופיעות חדשות על המשטרה", "עציצים ופרחים לאורך השדרות", "דגלי העיר חזרו לרחובות"],
    5: ["אזעקות כל לילה", "האזעקות שקטות יותר", "\"מגן הגבעה\" נסגרה", "שערים פתוחים, ובנים על אופניים", "משקפת חינם במצפה"],
    6: ["מרוצים כל לילה", "פחות מכוניות מרוץ, וניידת קבועה במוטל", "שער המחצבה ננעל, והחוואים חזרו לשדות", "תאורה חדשה בשדה התעופה", "מסלול המרוצים החוקי נפתח"],
}


def build() -> None:
    changes = {}
    for d, rows in CHANGES.items():
        assert len(rows) == len(TIERS)
        changes[str(d)] = [s(f"DISTRICT_CHANGE_{d}_{i}", text) for i, text in enumerate(rows)]
    write_json("data/districts/neighbourhood.json", {
        "tiers": TIERS, "props": {str(k): v for k, v in PROPS.items()}, "changes": changes,
        "graffiti_per_wall": 0.75, "graffiti_max_per_chunk": 90, "dawn_hour": 6, "hidden_distance_m": 85.0, "refresh_seconds": 1.0, "items_per_refresh": 24})
