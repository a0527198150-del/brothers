class_name PartnerProfile
extends RefCounted
## Who a partner is: radio identity, look, skills (partD officer card: 1–10) and movement numbers.
## Rafi (Nesher 2) and Meir (Nesher 3) are fixed (partB); recruited officers get a generated profile.
## Numbers are proposals for balancing.

const RAFI: StringName = &"rafi"
const MEIR: StringName = &"meir"

var id: StringName = &""
var call_sign_key: String = ""
var name_key: String = ""
## 1–10 (partD): discipline decides asking before acting and obeying exactly.
var discipline: int = 6
var courage: int = 6
var fitness: int = 6
var marksmanship: int = 6
var run_speed: float = 5.4
var walk_speed: float = 1.6
## Follow slot beside the player: -1 = left, +1 = right.
var follow_side: float = -1.0
var look: HumanLook = null
## Radio voice pitch (RadioSystem units).
var pitch: float = 1.0


## The profile for [param partner_id]: rafi, meir, or a recruited officer (id officer_<n>, seeded look).
static func for_id(partner_id: StringName) -> PartnerProfile:
	var profile: PartnerProfile = PartnerProfile.new()
	profile.id = partner_id
	match partner_id:
		RAFI:
			profile.call_sign_key = "RADIO_CALLSIGN_NESHER_2"
			profile.name_key = "RADIO_NAME_RAFI"
			profile.discipline = 8
			profile.courage = 7
			profile.fitness = 6
			profile.marksmanship = 9
			profile.run_speed = 5.4
			profile.follow_side = -1.0
			profile.look = HumanLook.partner_rafi()
		MEIR:
			profile.call_sign_key = "RADIO_CALLSIGN_NESHER_3"
			profile.name_key = "RADIO_NAME_MEIR"
			profile.discipline = 5
			profile.courage = 9
			profile.fitness = 8
			profile.marksmanship = 6
			profile.run_speed = 5.8
			profile.follow_side = 1.0
			profile.look = HumanLook.partner_meir()
			profile.pitch = 0.89
		_:
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = hash(String(partner_id))
			profile.call_sign_key = "AI_CALLSIGN_OFFICER"
			profile.name_key = "AI_NAME_OFFICER"
			profile.discipline = rng.randi_range(3, 9)
			profile.courage = rng.randi_range(3, 9)
			profile.fitness = rng.randi_range(4, 8)
			profile.marksmanship = rng.randi_range(3, 8)
			profile.run_speed = 4.9 + 0.12 * float(profile.fitness)
			profile.follow_side = 1.0 if rng.randf() < 0.5 else -1.0
			profile.look = HumanLook.police_officer(rng)
			profile.pitch = rng.randf_range(0.9, 1.1)
	return profile
