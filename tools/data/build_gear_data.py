#!/usr/bin/env python3
"""Writes data/weapons/<item_id>.tres from the table below (docs/plan/partE-systems.md §1.2, §1.3, §7.2).

    python3 tools/data/build_gear_data.py [--root .]

Rank and price are NOT here: they are in data/economy/equipment_prices.tres (EconomySystem), same item ids.
"""
import argparse
import os

HEAD = '''[gd_resource type="Resource" script_class="GearItemData" format=3]

[ext_resource type="Script" path="res://data/weapons/gear_item_data.gd" id="1_gear"]

[resource]
script = ExtResource("1_gear")
'''


class S(str):
    """StringName."""


ITEMS = {
    # --- hands and restraints ------------------------------------------------------------------------------
    "hands": dict(name_key="GEAR_HANDS", kind=S("hands"), wheel_order=0, quick_slot=1,
                  range_m=14.0, max_range_m=22.0, fire_interval_s=1.2, aim_fov_deg=62.0, noise_m=12.0,
                  sound_fire=S("throw")),
    "plastic_cuffs": dict(model_id=S("ties"), name_key="SHOP_PLASTIC_CUFFS", kind=S("restraint"), uses_max=1, hold_s=1.5,
                          sound_fire=S("zip_tie")),
    "handcuffs": dict(model_id=S("cuffs"), name_key="SHOP_HANDCUFFS", kind=S("restraint"), slot=S("belt"), hold_s=1.5,
                      sound_fire=S("cuffs")),
    # --- non-lethal -----------------------------------------------------------------------------------------
    "baton": dict(name_key="SHOP_BATON", kind=S("melee"), wheel_order=1, quick_slot=2, model_id=S("baton"),
                  visible_weapon=True, range_m=1.7, max_range_m=1.7, fire_interval_s=0.55, stun_s=6.0,
                  aim_fov_deg=66.0, noise_m=6.0, suppression=0.0, sound_fire=S("baton_swing")),
    "pepper_spray": dict(name_key="SHOP_PEPPER_SPRAY", kind=S("spray"), slot=S("belt"), wheel_order=2,
                         model_id=S("spray"), uses_max=5, range_m=3.0, max_range_m=3.0, fire_interval_s=0.9,
                         stun_s=6.0, aim_fov_deg=64.0, noise_m=4.0, suppression=0.0, sound_fire=S("spray")),
    "taser": dict(name_key="SHOP_TASER", kind=S("taser"), slot=S("belt"), wheel_order=3, quick_slot=3,
                  model_id=S("taser"), visible_weapon=True, magazine_size=1, magazines_max=4, range_m=7.0,
                  max_range_m=7.0, fire_interval_s=0.5, stun_s=5.0, aim_fov_deg=56.0, recoil_deg=0.4,
                  spread_deg=0.1, reload_tactical_s=3.0, reload_fast_s=3.0, reload_empty_s=3.0, noise_m=8.0,
                  suppression=0.0, sound_fire=S("taser"), sound_reload=S("taser_reload")),
    "rubber_rifle": dict(name_key="SHOP_RUBBER_RIFLE", kind=S("firearm"), slot=S("hand"), wheel_order=4,
                         model_id=S("rubber_rifle"), visible_weapon=True, magazine_size=5, rounds_max=15,
                         ammo_item=S("rubber_rounds"), ammo_pack=5, range_m=20.0, max_range_m=30.0,
                         far_mult=0.5, fire_interval_s=0.9, stun_s=6.0, suppression=45.0, aim_fov_deg=50.0,
                         recoil_deg=3.5, recoil_recover_s=0.4, sway_mult=1.1, spread_deg=0.4,
                         reload_round_s=0.6, noise_m=45.0, sound_fire=S("rubber"), sound_reload=S("shell_in")),
    "smoke_grenade": dict(name_key="SHOP_SMOKE_GRENADE", kind=S("grenade"), wheel_order=5, model_id=S("smoke"),
                          uses_max=2, range_m=25.0, max_range_m=25.0, fire_interval_s=1.2, radius_m=5.0,
                          duration_s=20.0, morale=-15, suppression=30.0, aim_fov_deg=66.0, noise_m=15.0,
                          sound_fire=S("throw")),
    "stun_grenade": dict(name_key="SHOP_STUN_GRENADE", kind=S("grenade"), wheel_order=6, model_id=S("stun"),
                         uses_max=2, range_m=22.0, max_range_m=22.0, fire_interval_s=1.2, radius_m=6.0,
                         stun_s=4.0, morale=-15, suppression=60.0, aim_fov_deg=66.0, noise_m=90.0,
                         sound_fire=S("throw")),
    "riot_shield": dict(name_key="SHOP_RIOT_SHIELD", kind=S("shield"), slot=S("hand"), wheel_order=7,
                        model_id=S("shield"), speed_mult=0.7),
    # --- firearms --------------------------------------------------------------------------------------------
    "service_pistol": dict(name_key="SHOP_SERVICE_PISTOL", kind=S("firearm"), slot=S("belt"), wheel_order=8,
                           quick_slot=4, non_lethal=False, model_id=S("pistol"), visible_weapon=True,
                           magazine_size=15, magazines_max=3, ammo_item=S("pistol_magazine"), range_m=25.0,
                           max_range_m=70.0, far_mult=0.45, fire_interval_s=0.18, suppression=18.0,
                           aim_fov_deg=50.0, recoil_deg=1.5, recoil_recover_s=0.3, spread_deg=0.25,
                           reload_tactical_s=2.2, reload_fast_s=1.4, reload_empty_s=2.6, noise_m=120.0,
                           sound_fire=S("pistol"), sound_reload=S("reload_pistol")),
    "shotgun": dict(name_key="SHOP_SHOTGUN", kind=S("firearm"), slot=S("hand"), wheel_order=9, non_lethal=False,
                    model_id=S("shotgun"), visible_weapon=True, modes=[S("shell"), S("rubber")],
                    magazine_size=6, rounds_max=18, ammo_item=S("shotgun_shells"), ammo_pack=6, range_m=12.0,
                    max_range_m=35.0, near_mult=1.5, far_mult=0.3, pellets=8, fire_interval_s=0.95, stun_s=6.0,
                    suppression=35.0, aim_fov_deg=48.0, recoil_deg=6.0, recoil_recover_s=0.45, sway_mult=1.15,
                    spread_deg=2.4, reload_round_s=0.6, noise_m=140.0, sound_fire=S("shotgun"),
                    sound_reload=S("shell_in")),
    "special_rifle": dict(name_key="SHOP_SPECIAL_RIFLE", kind=S("firearm"), slot=S("hand"), wheel_order=10,
                          non_lethal=False, model_id=S("rifle"), visible_weapon=True,
                          modes=[S("single"), S("burst")], magazine_size=30, magazines_max=4,
                          ammo_item=S("rifle_magazine"), range_m=60.0, max_range_m=160.0, far_mult=0.6,
                          burst_rounds=3, fire_interval_s=0.09, suppression=22.0, aim_fov_deg=40.0,
                          recoil_deg=0.8, recoil_recover_s=0.3, sway_mult=0.9, spread_deg=0.12,
                          reload_tactical_s=2.2, reload_fast_s=1.4, reload_empty_s=2.6, noise_m=150.0,
                          sound_fire=S("rifle"), sound_reload=S("reload_rifle"), zoom_max=2.0),
    # --- tools ----------------------------------------------------------------------------------------------
    "battering_ram": dict(name_key="SHOP_BATTERING_RAM", kind=S("tool"), slot=S("hand"), wheel_order=11,
                          model_id=S("ram"), range_m=1.8, fire_interval_s=1.1, morale=-10, stun_s=1.0,
                          speed_mult=0.9, aim_fov_deg=66.0, noise_m=60.0, sound_fire=S("ram")),
    "lockpick_kit": dict(name_key="SHOP_LOCKPICK_KIT", kind=S("tool"), wheel_order=-1, model_id=S("lockpick")),
    "spike_strip": dict(name_key="SHOP_SPIKE_STRIP", kind=S("tool"), wheel_order=12, model_id=S("spikes"),
                        uses_max=2, range_m=2.5, hold_s=2.0, fire_interval_s=0.5, aim_fov_deg=66.0,
                        noise_m=10.0, sound_fire=S("spikes")),
    "first_aid_kit": dict(name_key="GEAR_FIRST_AID_KIT", kind=S("medical"), wheel_order=13, model_id=S("medkit"),
                          uses_max=3, hold_s=2.0, sound_fire=S("bandage")),
    "drone": dict(name_key="SHOP_DRONE", kind=S("tool"), wheel_order=-1, model_id=S("drone"), range_m=400.0,
                  duration_s=180.0),
    "flashlight": dict(name_key="SHOP_FLASHLIGHT", kind=S("tool"), model_id=S("flashlight"), range_m=25.0,
                       stun_s=1.0, sound_fire=S("click")),
    "binoculars": dict(name_key="SHOP_BINOCULARS", kind=S("observe"), model_id=S("binoculars"), zoom_min=3.0,
                       zoom_max=12.0, range_m=150.0),
    "old_binoculars": dict(name_key="GEAR_OLD_BINOCULARS", kind=S("observe"), model_id=S("binoculars"),
                           zoom_min=4.0, zoom_max=4.0),
    "evidence_camera": dict(name_key="SHOP_EVIDENCE_CAMERA", kind=S("evidence"), model_id=S("camera"),
                            zoom_min=1.0, zoom_max=3.0, fire_interval_s=0.8, noise_m=3.0, sound_fire=S("shutter")),
    "forensic_kit_basic": dict(model_id=S("kit"), name_key="SHOP_FORENSIC_KIT_BASIC", kind=S("evidence"), uses_max=10, hold_s=3.0,
                               radius_m=14.0, sound_fire=S("brush")),
    "forensic_kit_advanced": dict(model_id=S("kit_uv"), name_key="SHOP_FORENSIC_KIT_ADVANCED", kind=S("evidence"), uses_max=20,
                                  hold_s=3.0, radius_m=18.0, sound_fire=S("brush")),
    # --- protection and extras ------------------------------------------------------------------------------
    "vest_1": dict(model_id=S("vest"), name_key="SHOP_VEST_1", kind=S("vest"), slot=S("vest"), damage_reduction=0.30,
                   vest_capacity=60.0),
    "vest_2": dict(model_id=S("vest_heavy"), name_key="SHOP_VEST_2", kind=S("vest"), slot=S("vest"), damage_reduction=0.45,
                   vest_capacity=90.0, extra_belt_slots=1, extra_magazines=1),
    "vest_3_helmet": dict(model_id=S("vest_helmet"), name_key="SHOP_VEST_3_HELMET", kind=S("vest"), slot=S("vest"), damage_reduction=0.60,
                          vest_capacity=140.0, extra_belt_slots=1, extra_magazines=1, speed_mult=0.95),
    "radio_upgrade": dict(model_id=S("radio"), name_key="SHOP_RADIO_UPGRADE", kind=S("radio"), range_m=2000.0, duration_s=2.0),
    "weapon_light": dict(model_id=S("weapon_light"), name_key="SHOP_WEAPON_LIGHT", kind=S("upgrade"), fits_item=S("service_pistol"), range_m=25.0),
    "red_dot_sight": dict(model_id=S("dot"), name_key="SHOP_RED_DOT_SIGHT", kind=S("upgrade"), fits_item=S("service_pistol"),
                          spread_deg=0.15, sway_mult=0.75),
    "extended_magazine": dict(model_id=S("big_magazine"), name_key="SHOP_EXTENDED_MAGAZINE", kind=S("upgrade"), fits_item=S("service_pistol"),
                              magazine_size=18),
}


def fmt(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, S):
        return '&"%s"' % value
    if isinstance(value, str):
        return '"%s"' % value
    if isinstance(value, float):
        return repr(value)
    if isinstance(value, list):
        return "Array[StringName]([%s])" % ", ".join(fmt(v) for v in value)
    return str(value)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=".")
    args = ap.parse_args()
    out = os.path.join(args.root, "data", "weapons")
    for item_id, row in ITEMS.items():
        lines = [HEAD, 'item_id = &"%s"\n' % item_id]
        for key, value in row.items():
            lines.append("%s = %s\n" % (key, fmt(value)))
        with open(os.path.join(out, item_id + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write("".join(lines))
    print("wrote %d gear files" % len(ITEMS))


if __name__ == "__main__":
    main()
