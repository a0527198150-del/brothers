#!/usr/bin/env python3
"""Writes data/dispatch/<id>.tres for the 24 call types of docs/plan/partC-missions.md ("24 call types") from the table
below, adds the extra kinds' new fields, and lists all of them in dispatch_settings.tres. Run it again after a change:
    python3 tools/dispatch/build_call_types.py
Districts: 0 South Quarter, 1 Old Market, 2 Industrial, 3 Harbor, 4 Downtown, 5 Hill, 6 Outskirts."""
import os
import re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
DATA = os.path.join(ROOT, "data", "dispatch")

DAY = [1.0, 0.5, 0.05, 0.3]
EVENING = [0.35, 1.3, 0.8, 0.1]
NIGHT = [0.05, 0.6, 1.2, 0.6]
DAY_AND_NIGHT = [1.0, 1.0, 1.0, 1.0]
EVENING_NIGHT = [0.2, 1.2, 1.2, 0.4]
DAYLIGHT = [1.0, 0.4, 0.0, 0.2]
CRIME = [1.0, 1.0, 1.0, 0.8, 0.0]
CIVIL = [0.6, 0.8, 1.0, 1.2, 1.5]
CIVIL_NOT_CLEAN = [0.6, 0.8, 1.0, 1.0, 0.0]
ALL = [1.0] * 7


def near(*districts, other=0.25):
    return [1.0 if d in districts else other for d in range(7)]


# id: number, priority, crime, districts, times, tiers, xp, money, suspects, suspect type, surrender, flee, place, scene,
#     ignored {crime, trust, spawn}, unit skill, unit difficulty, unit seconds, reach seconds, rain, fog/storm, min rank, armed chance
T = {
    "shoplifting": (1, 3, 1, near(0, 1), DAY, CRIME, 50, 100, (1, 1), "petty", 0.4, 1, "lot", "", dict(crime=1), "fitness", 3, 25, 210, 1, 1, 1, 0),
    "pickpocket": (2, 3, 1, near(1, 4), DAY, CRIME, 60, 100, (0, 0), "petty", 0.5, 0, "lot", "pickpocket", dict(trust=-1), "investigation", 4, 30, 210, 1, 1, 1, 0),
    "burglary": (3, 1, 1, near(0), NIGHT, CRIME, 150, 300, (1, 2), "petty", 0.35, 0, "lot", "burglary", dict(crime=2, trust=-3), "fitness", 5, 35, 240, 1, 1, 1, 0),
    "villa_burglary": (4, 1, 1, near(5, other=0.0), NIGHT, CRIME, 170, 300, (1, 2), "petty", 0.3, 0, "lot", "villa_burglary", dict(crime=2, trust=-3), "investigation", 5, 40, 270, 1, 1, 1, 0),
    "car_theft": (5, 2, 1, ALL, DAY_AND_NIGHT, CRIME, 120, 250, (0, 0), "petty", 0.35, 0, "street", "car_theft", dict(crime=2), "driving", 5, 40, 240, 1, 1, 2, 0),
    "bag_snatch": (6, 2, 1, near(1, 4), EVENING, CRIME, 100, 200, (0, 0), "petty", 0.35, 0, "street", "bag_snatch", dict(trust=-2), "fitness", 4, 30, 210, 1, 1, 1, 0),
    "street_fight": (7, 2, 1, near(0, 3), EVENING, CRIME, 100, 200, (0, 0), "gang_member", 0.5, 0, "street", "street_fight", dict(crime=1), "discipline", 4, 30, 210, 1, 1, 1, 0),
    "shots_heard": (8, 1, 1, near(0, 2), NIGHT, [1.2, 1.0, 0.6, 0.2, 0.0], 250, 400, (1, 1), "gang_member", 0.3, 0, "lot", "shots_heard", dict(crime=3, trust=-5), "shooting", 6, 45, 240, 1, 1, 3, 1.0),
    "alarm": (9, 1, 1, near(4, 1), NIGHT, CRIME, 100, 200, (0, 0), "petty", 0.4, 0, "lot", "alarm", dict(crime=1), "investigation", 4, 35, 240, 1, 1, 1, 0),
    "accident": (10, 1, 0, ALL, [1.2, 1.0, 0.6, 0.8], CIVIL, 150, 300, (0, 0), "", 0, 0, "street", "accident", dict(trust=-3), "discipline", 3, 50, 240, 3, 1.5, 1, 0),
    "reckless_driver": (11, 2, 1, near(0, 6, 3, other=0.5), EVENING_NIGHT, [1, 1, 1, 1, 0], 100, 200, (0, 0), "", 0, 0, "street", "reckless_driver", dict(spawn="accident"), "driving", 5, 40, 240, 0.7, 0.7, 2, 0),
    "illegal_race": (12, 2, 1, near(6, other=0.12), NIGHT, CRIME, 200, 400, (0, 0), "petty", 0.5, 0, "street", "illegal_race", dict(crime=2), "driving", 6, 50, 270, 0.2, 0.5, 4, 0),
    "unit_needs_help": (13, 1, 1, ALL, DAY_AND_NIGHT, CRIME, 200, 300, (0, 0), "petty", 0.35, 0, "street", "unit_needs_help", dict(wound=1), "driving", 5, 40, 210, 1, 1, 4, 0),
    "fire": (14, 1, 0, near(0, 2, other=0.4), DAY_AND_NIGHT, CIVIL, 180, 300, (0, 0), "", 0, 0, "lot", "fire", dict(trust=-5), "fitness", 4, 60, 240, 0.4, 1, 1, 0),
    "lost_child": (15, 2, 0, near(1, 4, other=0.5), DAYLIGHT, CIVIL, 120, 200, (0, 0), "", 0, 0, "lot", "lost_child", dict(trust=-5), "investigation", 3, 60, 270, 0.6, 0.6, 1, 0),
    "elderly_help": (16, 2, 0, ALL, DAY, CIVIL, 80, 100, (0, 0), "", 0, 0, "lot", "elderly_help", dict(trust=-3), "discipline", 2, 40, 240, 1, 1, 1, 0),
    "elder_scam": (17, 2, 1, near(5, 0), DAYLIGHT, CRIME, 150, 300, (0, 0), "petty", 0.5, 0, "lot", "elder_scam", dict(trust=-3), "investigation", 4, 35, 150, 1, 1, 1, 0),
    "graffiti": (18, 3, 1, near(0, 2), [0.4, 1.2, 0.6, 0.0], CRIME, 50, 100, (0, 0), "petty", 0.6, 0, "lot", "graffiti", dict(crime=1), "fitness", 2, 25, 240, 0.3, 1, 1, 0),
    "graffiti_kid": (18, 3, 1, near(0, 2), [0.8, 0.8, 0.0, 0.0], CRIME, 50, 100, (1, 1), "petty", 1.0, 0, "lot", "", dict(crime=1), "discipline", 2, 25, 240, 0.3, 1, 1, 0),
    "night_noise": (19, 3, 0, near(0, 4), [0.0, 0.2, 1.2, 0.2], CIVIL_NOT_CLEAN, 50, 100, (0, 0), "", 0, 0, "lot", "night_noise", dict(trust=-1), "discipline", 2, 25, 270, 0.3, 1, 1, 0),
    "suspicious_object": (20, 1, 0, near(4, 1, other=0.35), DAYLIGHT, CIVIL_NOT_CLEAN, 120, 200, (0, 0), "", 0, 0, "lot", "suspicious_object", dict(trust=-2), "discipline", 3, 60, 240, 1, 1, 1, 0),
    "broken_light": (21, 3, 0, near(4, 0, other=0.5), [1.0, 1.0, 0.4, 0.6], CIVIL, 70, 100, (0, 0), "", 0, 0, "junction", "broken_light", dict(spawn="accident"), "discipline", 2, 60, 270, 1.3, 1.3, 1, 0),
    "suspicious_truck": (22, 2, 1, near(2, other=0.3), NIGHT, CRIME, 150, 300, (0, 0), "gang_member", 0.4, 0, "street", "suspicious_truck", dict(crime=2), "investigation", 5, 40, 240, 1, 1, 2, 0),
    "suspicious_boat": (23, 2, 1, near(3, other=0.0), NIGHT, CRIME, 180, 300, (0, 0), "gang_member", 0.4, 0, "water", "suspicious_boat", dict(crime=2), "driving", 5, 60, 270, 1, 3, 1, 0),
    "animal_on_road": (24, 3, 0, near(6, 5), DAY_AND_NIGHT, [0.6, 0.8, 1.0, 1.0, 0.6], 50, 100, (0, 0), "", 0, 0, "street", "animal_on_road", dict(spawn="accident"), "discipline", 2, 40, 240, 1, 1.2, 1, 0),
}
# Kinds that were there before the plan's table: they stay as flavour, rarer.
EXTRA = {
    "illegal_weapon": (0, 1, "shooting", 5, 35, dict(crime=2)), "counterfeit_sale": (0, 3, "investigation", 3, 30, dict(crime=1)),
    "smuggling_handoff": (0, 2, "investigation", 4, 35, dict(crime=1)), "suspicious_vehicle": (0, 3, "investigation", 3, 25, dict(crime=1)),
    "protection_money": (0, 2, "fitness", 4, 35, dict(crime=2, trust=-1)), "store_robbery": (0, 1, "shooting", 6, 40, dict(crime=2, trust=-2)),
    "blocked_driveway": (0, 3, "discipline", 1, 20, dict()),
}
EXTRA_WEIGHT = 0.4


def arr(values):
    return "Array[float]([%s])" % ", ".join("%.2f" % v for v in values)


def names(kind):
    up = kind.upper()
    return "DISPATCH_TYPE_" + up, "DISPATCH_ANNOUNCE_" + up, "DISPATCH_DETAIL_" + up


def dic(d):
    return "{%s}" % ", ".join("&\"%s\": %s" % (k, ("&\"%s\"" % v if isinstance(v, str) else v)) for k, v in d.items())


def common(number, prio, skill, hard, work, ignored):
    return ["number = %d" % number, "priority = %d" % prio, "unit_skill = &\"%s\"" % skill, "unit_difficulty = %.1f" % hard,
            "unit_work_s = %.1f" % work, "ignored = %s" % dic(ignored)]


def camera_key(kind):
    old = {"shoplifting": "CAM_WHAT_SHOP_THEFT", "car_theft": "CAM_WHAT_CAR_BREAK_IN", "street_fight": "CAM_WHAT_FIGHT",
           "burglary": "DISPATCH_WHAT_BURGLARY", "graffiti_kid": "DISPATCH_WHAT_GRAFFITI_KID"}
    return old.get(kind, "DISPATCH_WHAT_" + kind.upper())


def write(kind, row):
    (number, prio, crime, districts, times, tiers, xp, money, suspects, stype, surrender, flee, place, scene, ignored, skill, hard, work,
     reach, rain, fog, min_rank, armed) = row
    name, announce, detail = names(kind)
    lines = ["[gd_resource type=\"Resource\" script_class=\"DispatchCallType\" format=3]", "",
             "[ext_resource type=\"Script\" path=\"res://data/dispatch/dispatch_call_type.gd\" id=\"1_dctyp\"]", "", "[resource]",
             "script = ExtResource(\"1_dctyp\")", "id = &\"%s\"" % kind, "name_key = \"%s\"" % name, "announce_key = \"%s\"" % announce,
             "camera_what_key = \"%s\"" % camera_key(kind), "detail_key = \"%s\"" % detail,
             "xp_min = %d" % xp, "xp_max = %d" % xp, "money_min = %d" % money, "money_max = %d" % money,
             "suspects_min = %d" % suspects[0], "suspects_max = %d" % suspects[1], "suspect_type = &\"%s\"" % (stype or "petty"),
             "surrender_chance = %.2f" % surrender, "armed_chance = %.1f" % armed, "armed_min_rank = 3", "min_rank = %d" % min_rank,
             "kid_call = %s" % ("true" if kind == "graffiti_kid" else "false"), "flee_on_arrival = %s" % ("true" if flee else "false"),
             "base_weight = 1.0", "time_weights = " + arr(times), "tier_weights = " + arr(tiers), "district_weights = " + arr(districts),
             "rain_factor = %.1f" % rain, "fog_factor = %.1f" % fog, "is_crime = %s" % ("true" if crime else "false"),
             "time_limit_s = %.1f" % reach,
             "place_kinds = Array[StringName]([%s])" % ("&\"grocery\", &\"building\"" if kind in ("shoplifting", "pickpocket", "alarm") else "&\"building\""),
             "place_mode = &\"%s\"" % place, "scene = &\"%s\"" % scene,
             "partner_line_keys = Array[String]([\"DISPATCH_PARTNER_%s_1\", \"DISPATCH_PARTNER_%s_2\"])" % (kind.upper(), kind.upper()),
             "partner_speakers = Array[StringName]([&\"rafi\", &\"meir\"])"]
    lines += common(number, prio, skill, hard, work, ignored)
    with open(os.path.join(DATA, kind + ".tres"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


def patch_extra(kind, row):
    path = os.path.join(DATA, kind + ".tres")
    text = open(path, encoding="utf-8").read().rstrip("\n")
    keep = [line for line in text.split("\n") if not re.match(r"(number|priority|unit_skill|unit_difficulty|unit_work_s|ignored|is_crime|place_mode|scene) =", line)]
    keep = [("base_weight = %.2f" % EXTRA_WEIGHT if line.startswith("base_weight =") and kind != "blocked_driveway" else line) for line in keep]
    number, prio, skill, hard, work, ignored = row
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(keep + common(number, prio, skill, hard, work, ignored)) + "\n")


def main():
    for kind, row in T.items():
        write(kind, row)
    for kind, row in EXTRA.items():
        patch_extra(kind, row)
    path = os.path.join(DATA, "dispatch_settings.tres")
    text = open(path, encoding="utf-8").read()
    order = ["blocked_driveway"] + list(T) + [k for k in EXTRA if k != "blocked_driveway"]
    text = re.sub(r"call_type_paths = .*", "call_type_paths = Array[String]([%s])" % ", ".join("\"res://data/dispatch/%s.tres\"" % k for k in order), text)
    pairs = {camera_key(k): k for k in T}
    old = dict(re.findall(r"\"([A-Z_]+)\": &\"([a-z_]+)\"", text))
    for k in EXTRA:
        pairs.update({c: t for c, t in old.items() if t == k})
    body = ",\n".join("\"%s\": &\"%s\"" % (c, t) for c, t in sorted(pairs.items()))
    text = re.sub(r"camera_what_to_type = \{.*?\}", "camera_what_to_type = {\n" + body + "\n}", text, flags=re.S)
    open(path, "w", encoding="utf-8").write(text)
    print("%d call types" % len(order))


if __name__ == "__main__":
    main()
