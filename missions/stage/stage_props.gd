class_name StageProps
extends RefCounted
## Small things of the missions (items to pick up, scenery), one merged mesh with vertex colours each = one draw call.
## make(&"crate") gives a MeshInstance3D standing on its origin; collision box from get_size(). Add a model as a row of
## MODELS: parts [shape, size, position, rotation in degrees, colour]. shape: box, cyl (size x = diameter, y = height),
## ball. Later real models replace a row in one place (make()).

const WOOD: Color = Color(0.52, 0.38, 0.23)
const WOOD_DARK: Color = Color(0.34, 0.23, 0.14)
const STEEL: Color = Color(0.42, 0.45, 0.48)
const STEEL_DARK: Color = Color(0.2, 0.22, 0.24)
const BLACK: Color = Color(0.07, 0.07, 0.08)
const RUBBER: Color = Color(0.018, 0.018, 0.02)
const PAPER: Color = Color(0.92, 0.9, 0.84)
const CARD: Color = Color(0.66, 0.5, 0.33)
const NAVY: Color = Color(0.11, 0.17, 0.32)
const RED: Color = Color(0.66, 0.13, 0.1)
const GREEN: Color = Color(0.24, 0.36, 0.2)
const YELLOW: Color = Color(0.86, 0.66, 0.12)
const ORANGE: Color = Color(0.9, 0.42, 0.1)
const WHITE: Color = Color(0.92, 0.93, 0.94)
const GLASS: Color = Color(0.35, 0.5, 0.58)

const MODELS: Dictionary = {
	&"crate": [["box", Vector3(0.8, 0.7, 0.8), Vector3(0, 0.35, 0), Vector3.ZERO, WOOD],
		["box", Vector3(0.84, 0.08, 0.84), Vector3(0, 0.04, 0), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.84, 0.08, 0.84), Vector3(0, 0.68, 0), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.08, 0.6, 0.84), Vector3(-0.38, 0.36, 0), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.08, 0.6, 0.84), Vector3(0.38, 0.36, 0), Vector3.ZERO, WOOD_DARK]],
	&"crate_police": [["box", Vector3(0.9, 0.55, 0.6), Vector3(0, 0.275, 0), Vector3.ZERO, NAVY],
		["box", Vector3(0.92, 0.06, 0.62), Vector3(0, 0.55, 0), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(0.3, 0.16, 0.01), Vector3(0, 0.3, 0.305), Vector3.ZERO, WHITE],
		["box", Vector3(0.12, 0.05, 0.03), Vector3(-0.3, 0.44, 0.31), Vector3.ZERO, STEEL],
		["box", Vector3(0.12, 0.05, 0.03), Vector3(0.3, 0.44, 0.31), Vector3.ZERO, STEEL]],
	&"box": [["box", Vector3(0.5, 0.36, 0.4), Vector3(0, 0.18, 0), Vector3.ZERO, CARD],
		["box", Vector3(0.08, 0.005, 0.41), Vector3(0, 0.363, 0), Vector3.ZERO, Color(0.8, 0.72, 0.55)],
		["box", Vector3(0.22, 0.12, 0.005), Vector3(0.08, 0.2, 0.203), Vector3.ZERO, PAPER]],
	&"bag": [["box", Vector3(0.56, 0.26, 0.28), Vector3(0, 0.14, 0), Vector3.ZERO, Color(0.2, 0.22, 0.18)],
		["cyl", Vector3(0.27, 0.57, 0.27), Vector3(0, 0.17, 0), Vector3(0, 0, 90), Color(0.22, 0.24, 0.2)],
		["box", Vector3(0.03, 0.14, 0.3), Vector3(-0.12, 0.27, 0), Vector3.ZERO, BLACK],
		["box", Vector3(0.03, 0.14, 0.3), Vector3(0.12, 0.27, 0), Vector3.ZERO, BLACK]],
	&"gun_case": [["box", Vector3(1.05, 0.14, 0.34), Vector3(0, 0.07, 0), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(0.18, 0.04, 0.05), Vector3(0, 0.08, 0.19), Vector3.ZERO, BLACK],
		["box", Vector3(0.06, 0.06, 0.02), Vector3(-0.35, 0.08, 0.175), Vector3.ZERO, STEEL],
		["box", Vector3(0.06, 0.06, 0.02), Vector3(0.35, 0.08, 0.175), Vector3.ZERO, STEEL]],
	&"batons": [["cyl", Vector3(0.05, 0.62, 0.05), Vector3(-0.08, 0.03, 0), Vector3(90, 0, 0), BLACK],
		["cyl", Vector3(0.05, 0.62, 0.05), Vector3(0.0, 0.03, 0.02), Vector3(90, 6, 0), BLACK],
		["cyl", Vector3(0.05, 0.62, 0.05), Vector3(0.09, 0.03, -0.02), Vector3(90, -8, 0), BLACK]],
	&"cuffs_box": [["box", Vector3(0.36, 0.16, 0.26), Vector3(0, 0.08, 0), Vector3.ZERO, NAVY],
		["cyl", Vector3(0.09, 0.015, 0.09), Vector3(-0.08, 0.17, 0), Vector3.ZERO, STEEL],
		["cyl", Vector3(0.09, 0.015, 0.09), Vector3(0.03, 0.17, 0.02), Vector3.ZERO, STEEL]],
	&"vests": [["box", Vector3(0.46, 0.12, 0.52), Vector3(0, 0.06, 0), Vector3.ZERO, NAVY],
		["box", Vector3(0.44, 0.1, 0.5), Vector3(0.02, 0.17, 0), Vector3(0, 5, 0), Color(0.14, 0.2, 0.36)],
		["box", Vector3(0.2, 0.01, 0.07), Vector3(0.02, 0.226, 0.1), Vector3(0, 5, 0), WHITE]],
	&"radios": [["box", Vector3(0.42, 0.12, 0.3), Vector3(0, 0.06, 0), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(0.07, 0.2, 0.05), Vector3(-0.12, 0.2, 0), Vector3.ZERO, BLACK],
		["box", Vector3(0.07, 0.2, 0.05), Vector3(0, 0.2, 0), Vector3.ZERO, BLACK],
		["box", Vector3(0.07, 0.2, 0.05), Vector3(0.12, 0.2, 0), Vector3.ZERO, BLACK],
		["cyl", Vector3(0.015, 0.14, 0.015), Vector3(-0.14, 0.36, 0), Vector3.ZERO, BLACK],
		["cyl", Vector3(0.015, 0.14, 0.015), Vector3(-0.02, 0.36, 0), Vector3.ZERO, BLACK]],
	&"papers": [["box", Vector3(0.22, 0.02, 0.3), Vector3(0, 0.01, 0), Vector3.ZERO, PAPER],
		["box", Vector3(0.21, 0.004, 0.297), Vector3(0.02, 0.022, 0.01), Vector3(0, 9, 0), WHITE],
		["box", Vector3(0.14, 0.002, 0.012), Vector3(0.02, 0.026, -0.08), Vector3(0, 9, 0), BLACK],
		["box", Vector3(0.14, 0.002, 0.012), Vector3(0.02, 0.026, -0.04), Vector3(0, 9, 0), BLACK]],
	&"notebook": [["box", Vector3(0.17, 0.03, 0.24), Vector3(0, 0.015, 0), Vector3.ZERO, BLACK],
		["box", Vector3(0.16, 0.022, 0.232), Vector3(0.008, 0.015, 0), Vector3.ZERO, PAPER],
		["box", Vector3(0.012, 0.034, 0.242), Vector3(-0.05, 0.016, 0), Vector3.ZERO, RED]],
	&"folder": [["box", Vector3(0.25, 0.025, 0.33), Vector3(0, 0.012, 0), Vector3.ZERO, Color(0.76, 0.6, 0.33)],
		["box", Vector3(0.22, 0.01, 0.3), Vector3(0.01, 0.028, 0), Vector3(0, 3, 0), PAPER]],
	# The investigation board on the wall of the staff room: cork, a frame, a dark figure with a question mark.
	&"cork_board": [["box", Vector3(1.9, 1.25, 0.05), Vector3(0, 1.55, 0), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(1.8, 1.15, 0.055), Vector3(0, 1.55, 0), Vector3.ZERO, Color(0.66, 0.49, 0.31)],
		["box", Vector3(0.36, 0.46, 0.008), Vector3(0, 1.62, 0.03), Vector3.ZERO, WHITE],
		["ball", Vector3(0.13, 0.17, 0.012), Vector3(0, 1.7, 0.036), Vector3.ZERO, Color(0.1, 0.11, 0.12)],
		["ball", Vector3(0.28, 0.2, 0.012), Vector3(0, 1.51, 0.036), Vector3.ZERO, Color(0.1, 0.11, 0.12)],
		["box", Vector3(0.36, 0.07, 0.008), Vector3(0, 1.34, 0.03), Vector3.ZERO, PAPER],
		["ball", Vector3(0.022, 0.022, 0.022), Vector3(0, 1.84, 0.04), Vector3.ZERO, RED],
		["box", Vector3(0.2, 0.14, 0.006), Vector3(-0.62, 1.86, 0.03), Vector3(0, 0, 6), Color(0.94, 0.88, 0.5)],
		["box", Vector3(0.24, 0.17, 0.006), Vector3(0.66, 1.3, 0.03), Vector3(0, 0, -5), PAPER],
		["box", Vector3(0.05, 1.0, 0.05), Vector3(-0.8, 0.5, -0.02), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.05, 1.0, 0.05), Vector3(0.8, 0.5, -0.02), Vector3.ZERO, WOOD_DARK]],
	# A small walled set for video calls and talks "somewhere else" (put it under the ground, camera at its open side).
	&"office_set": [["box", Vector3(5.0, 3.0, 0.1), Vector3(0, 1.5, -1.6), Vector3.ZERO, Color(0.2, 0.15, 0.11)],
		["box", Vector3(0.1, 3.0, 3.4), Vector3(-2.45, 1.5, 0), Vector3.ZERO, Color(0.18, 0.135, 0.1)],
		["box", Vector3(0.1, 3.0, 3.4), Vector3(2.45, 1.5, 0), Vector3.ZERO, Color(0.18, 0.135, 0.1)],
		["box", Vector3(5.0, 0.1, 3.4), Vector3(0, -0.05, 0), Vector3.ZERO, Color(0.13, 0.1, 0.08)],
		["box", Vector3(5.0, 0.1, 3.4), Vector3(0, 3.0, 0), Vector3.ZERO, Color(0.3, 0.28, 0.25)],
		["box", Vector3(1.9, 0.07, 0.8), Vector3(0, 0.74, 0.35), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(1.7, 0.7, 0.06), Vector3(0, 0.36, 0.6), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(1.3, 0.05, 0.3), Vector3(-1.5, 1.55, -1.4), Vector3.ZERO, WOOD],
		["box", Vector3(0.7, 0.28, 0.2), Vector3(-1.65, 1.71, -1.4), Vector3.ZERO, Color(0.35, 0.12, 0.1)],
		["box", Vector3(0.25, 0.24, 0.2), Vector3(-1.13, 1.69, -1.4), Vector3.ZERO, Color(0.12, 0.2, 0.32)],
		["box", Vector3(1.1, 1.2, 0.04), Vector3(1.45, 1.75, -1.53), Vector3.ZERO, Color(0.36, 0.42, 0.5)],
		["box", Vector3(1.14, 0.05, 0.06), Vector3(1.45, 1.75, -1.52), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.05, 1.24, 0.06), Vector3(1.45, 1.75, -1.52), Vector3.ZERO, WOOD_DARK],
		["cyl", Vector3(0.04, 0.4, 0.04), Vector3(-0.78, 0.97, 0.3), Vector3.ZERO, STEEL_DARK],
		["cyl", Vector3(0.26, 0.14, 0.26), Vector3(-0.78, 1.2, 0.3), Vector3.ZERO, GREEN]],
	# Wooden chess board with a game on it. The black rook is missing.
	&"chessboard": [["box", Vector3(0.42, 0.03, 0.42), Vector3(0, 0.015, 0), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.36, 0.032, 0.36), Vector3(0, 0.016, 0), Vector3.ZERO, Color(0.74, 0.6, 0.42)],
		["cyl", Vector3(0.028, 0.06, 0.028), Vector3(-0.15, 0.06, -0.15), Vector3.ZERO, WHITE],
		["cyl", Vector3(0.028, 0.09, 0.028), Vector3(-0.02, 0.075, -0.15), Vector3.ZERO, WHITE],
		["cyl", Vector3(0.028, 0.1, 0.028), Vector3(0.03, 0.08, -0.15), Vector3.ZERO, WHITE],
		["cyl", Vector3(0.028, 0.06, 0.028), Vector3(0.15, 0.06, -0.15), Vector3.ZERO, WHITE],
		["cyl", Vector3(0.022, 0.045, 0.022), Vector3(-0.06, 0.05, -0.06), Vector3.ZERO, WHITE],
		["cyl", Vector3(0.022, 0.045, 0.022), Vector3(0.06, 0.05, -0.02), Vector3.ZERO, WHITE],
		["cyl", Vector3(0.028, 0.09, 0.028), Vector3(-0.02, 0.075, 0.15), Vector3.ZERO, BLACK],
		["cyl", Vector3(0.028, 0.1, 0.028), Vector3(0.03, 0.08, 0.15), Vector3.ZERO, BLACK],
		["cyl", Vector3(0.028, 0.06, 0.028), Vector3(0.15, 0.06, 0.15), Vector3.ZERO, BLACK],
		["cyl", Vector3(0.022, 0.045, 0.022), Vector3(0.0, 0.05, 0.06), Vector3.ZERO, BLACK],
		["cyl", Vector3(0.022, 0.045, 0.022), Vector3(0.11, 0.05, 0.08), Vector3.ZERO, BLACK]],
	&"watch": [["cyl", Vector3(0.09, 0.02, 0.09), Vector3(0, 0.02, 0), Vector3.ZERO, Color(0.8, 0.64, 0.24)],
		["cyl", Vector3(0.074, 0.006, 0.074), Vector3(0, 0.032, 0), Vector3.ZERO, WHITE],
		["box", Vector3(0.045, 0.01, 0.2), Vector3(0, 0.012, 0), Vector3.ZERO, Color(0.28, 0.17, 0.1)],
		["box", Vector3(0.006, 0.004, 0.03), Vector3(0, 0.037, -0.012), Vector3.ZERO, BLACK]],
	&"photo": [["box", Vector3(0.24, 0.3, 0.02), Vector3(0, 0.15, 0), Vector3(-6, 0, 0), WOOD_DARK],
		["box", Vector3(0.2, 0.26, 0.022), Vector3(0, 0.15, 0.002), Vector3(-6, 0, 0), Color(0.62, 0.64, 0.6)],
		["ball", Vector3(0.062, 0.084, 0.012), Vector3(0, 0.175, 0.013), Vector3(-6, 0, 0), Color(0.72, 0.56, 0.44)],
		["box", Vector3(0.03, 0.03, 0.008), Vector3(0, 0.13, 0.013), Vector3(-6, 0, 0), Color(0.66, 0.5, 0.39)],
		["ball", Vector3(0.15, 0.1, 0.01), Vector3(0, 0.085, 0.014), Vector3(-6, 0, 0), NAVY],
		["box", Vector3(0.15, 0.06, 0.006), Vector3(0, 0.055, 0.014), Vector3(-6, 0, 0), NAVY],
		["ball", Vector3(0.092, 0.036, 0.012), Vector3(0, 0.217, 0.014), Vector3(-6, 0, 0), NAVY],
		["box", Vector3(0.07, 0.008, 0.016), Vector3(0, 0.203, 0.014), Vector3(-6, 0, 0), BLACK],
		["box", Vector3(0.012, 0.014, 0.004), Vector3(0.03, 0.09, 0.022), Vector3(-6, 0, 0), WHITE]],
	&"money": [["box", Vector3(0.16, 0.05, 0.07), Vector3(0, 0.025, 0), Vector3.ZERO, Color(0.42, 0.55, 0.4)],
		["box", Vector3(0.03, 0.054, 0.072), Vector3(0, 0.025, 0), Vector3.ZERO, WHITE]],
	&"envelope": [["box", Vector3(0.24, 0.012, 0.13), Vector3(0, 0.006, 0), Vector3.ZERO, PAPER],
		["box", Vector3(0.03, 0.014, 0.03), Vector3(0, 0.007, 0), Vector3.ZERO, RED]],
	&"key": [["cyl", Vector3(0.04, 0.008, 0.04), Vector3(-0.03, 0.006, 0), Vector3.ZERO, YELLOW],
		["box", Vector3(0.07, 0.007, 0.01), Vector3(0.02, 0.006, 0), Vector3.ZERO, YELLOW]],
	&"phone": [["box", Vector3(0.18, 0.06, 0.2), Vector3(0, 0.03, 0), Vector3.ZERO, BLACK],
		["cyl", Vector3(0.05, 0.22, 0.05), Vector3(0, 0.08, -0.03), Vector3(0, 0, 90), BLACK]],
	&"mobile": [["box", Vector3(0.075, 0.01, 0.15), Vector3(0, 0.005, 0), Vector3.ZERO, BLACK],
		["box", Vector3(0.066, 0.011, 0.13), Vector3(0, 0.0055, 0), Vector3.ZERO, GLASS]],
	&"laptop": [["box", Vector3(0.36, 0.02, 0.25), Vector3(0, 0.01, 0), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(0.36, 0.24, 0.015), Vector3(0, 0.14, -0.14), Vector3(-14, 0, 0), STEEL_DARK],
		["box", Vector3(0.33, 0.21, 0.016), Vector3(0, 0.14, -0.137), Vector3(-14, 0, 0), GLASS]],
	&"camera": [["box", Vector3(0.14, 0.09, 0.06), Vector3(0, 0.045, 0), Vector3.ZERO, BLACK],
		["cyl", Vector3(0.06, 0.05, 0.06), Vector3(0, 0.045, 0.05), Vector3(90, 0, 0), STEEL_DARK]],
	&"microphone_dish": [["cyl", Vector3(0.03, 0.62, 0.03), Vector3(0, 0.62, 0), Vector3.ZERO, STEEL_DARK],
		["cyl", Vector3(0.022, 0.72, 0.022), Vector3(0.13, 0.33, 0.07), Vector3(-14, 0, 21), STEEL_DARK],
		["cyl", Vector3(0.022, 0.72, 0.022), Vector3(-0.13, 0.33, 0.07), Vector3(-14, 0, -21), STEEL_DARK],
		["cyl", Vector3(0.022, 0.72, 0.022), Vector3(0, 0.33, -0.15), Vector3(24, 0, 0), STEEL_DARK],
		["cyl", Vector3(0.42, 0.03, 0.42), Vector3(0, 1.0, -0.06), Vector3(78, 0, 0), STEEL],
		["cyl", Vector3(0.3, 0.05, 0.3), Vector3(0, 1.0, -0.03), Vector3(78, 0, 0), STEEL_DARK],
		["cyl", Vector3(0.035, 0.3, 0.035), Vector3(0, 1.03, -0.2), Vector3(78, 0, 0), BLACK],
		["box", Vector3(0.16, 0.1, 0.07), Vector3(0, 0.84, 0.05), Vector3.ZERO, BLACK]],
	&"radio_set": [["box", Vector3(0.5, 0.26, 0.3), Vector3(0, 0.13, 0), Vector3.ZERO, GREEN],
		["box", Vector3(0.2, 0.12, 0.01), Vector3(-0.1, 0.16, 0.152), Vector3.ZERO, BLACK],
		["cyl", Vector3(0.05, 0.02, 0.05), Vector3(0.12, 0.17, 0.155), Vector3(90, 0, 0), STEEL],
		["cyl", Vector3(0.012, 0.7, 0.012), Vector3(0.2, 0.6, -0.1), Vector3.ZERO, STEEL_DARK]],
	&"toolbox": [["box", Vector3(0.48, 0.2, 0.22), Vector3(0, 0.1, 0), Vector3.ZERO, RED],
		["box", Vector3(0.46, 0.05, 0.2), Vector3(0, 0.22, 0), Vector3.ZERO, Color(0.5, 0.1, 0.08)],
		["box", Vector3(0.2, 0.03, 0.03), Vector3(0, 0.28, 0), Vector3.ZERO, BLACK]],
	&"tire": [["cyl", Vector3(0.64, 0.2, 0.64), Vector3(0, 0.1, 0), Vector3.ZERO, BLACK],
		["cyl", Vector3(0.36, 0.21, 0.36), Vector3(0, 0.1, 0), Vector3.ZERO, STEEL]],
	&"tires": [["cyl", Vector3(0.64, 0.2, 0.64), Vector3(0, 0.1, 0), Vector3.ZERO, BLACK],
		["cyl", Vector3(0.64, 0.2, 0.64), Vector3(0.03, 0.31, 0.02), Vector3.ZERO, Color(0.09, 0.09, 0.1)],
		["cyl", Vector3(0.64, 0.2, 0.64), Vector3(-0.02, 0.52, 0), Vector3.ZERO, BLACK]],
	&"barrel": [["cyl", Vector3(0.58, 0.88, 0.58), Vector3(0, 0.44, 0), Vector3.ZERO, Color(0.2, 0.33, 0.42)],
		["cyl", Vector3(0.61, 0.04, 0.61), Vector3(0, 0.3, 0), Vector3.ZERO, STEEL_DARK],
		["cyl", Vector3(0.61, 0.04, 0.61), Vector3(0, 0.6, 0), Vector3.ZERO, STEEL_DARK],
		["cyl", Vector3(0.61, 0.03, 0.61), Vector3(0, 0.88, 0), Vector3.ZERO, STEEL_DARK]],
	&"pallet": [["box", Vector3(1.2, 0.03, 0.1), Vector3(0, 0.13, -0.45), Vector3.ZERO, WOOD],
		["box", Vector3(1.2, 0.03, 0.1), Vector3(0, 0.13, -0.15), Vector3.ZERO, WOOD],
		["box", Vector3(1.2, 0.03, 0.1), Vector3(0, 0.13, 0.15), Vector3.ZERO, WOOD],
		["box", Vector3(1.2, 0.03, 0.1), Vector3(0, 0.13, 0.45), Vector3.ZERO, WOOD],
		["box", Vector3(0.1, 0.11, 1.0), Vector3(-0.5, 0.06, 0), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.1, 0.11, 1.0), Vector3(0, 0.06, 0), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.1, 0.11, 1.0), Vector3(0.5, 0.06, 0), Vector3.ZERO, WOOD_DARK]],
	&"crates_stack": [["box", Vector3(1.0, 0.9, 1.0), Vector3(-0.55, 0.45, 0), Vector3.ZERO, WOOD],
		["box", Vector3(1.0, 0.9, 1.0), Vector3(0.55, 0.45, 0.05), Vector3(0, 4, 0), Color(0.48, 0.35, 0.21)],
		["box", Vector3(1.0, 0.8, 0.95), Vector3(0.05, 1.3, 0), Vector3(0, -7, 0), WOOD],
		["box", Vector3(1.04, 0.07, 1.04), Vector3(-0.55, 0.87, 0), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(1.04, 0.07, 1.04), Vector3(0.55, 0.87, 0.05), Vector3(0, 4, 0), WOOD_DARK],
		["box", Vector3(1.04, 0.07, 1.0), Vector3(0.05, 1.68, 0), Vector3(0, -7, 0), WOOD_DARK]],
	&"container": [["box", Vector3(2.4, 2.5, 6.0), Vector3(0, 1.3, 0), Vector3.ZERO, Color(0.24, 0.36, 0.47)],
		["box", Vector3(2.46, 0.14, 6.06), Vector3(0, 0.07, 0), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(2.46, 0.12, 6.06), Vector3(0, 2.54, 0), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(0.05, 2.3, 0.05), Vector3(-0.2, 1.3, 3.02), Vector3.ZERO, STEEL],
		["box", Vector3(0.05, 2.3, 0.05), Vector3(0.2, 1.3, 3.02), Vector3.ZERO, STEEL]],
	&"table": [["box", Vector3(1.4, 0.05, 0.75), Vector3(0, 0.74, 0), Vector3.ZERO, WOOD],
		["box", Vector3(0.06, 0.72, 0.06), Vector3(-0.62, 0.36, -0.3), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.06, 0.72, 0.06), Vector3(0.62, 0.36, -0.3), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.06, 0.72, 0.06), Vector3(-0.62, 0.36, 0.3), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.06, 0.72, 0.06), Vector3(0.62, 0.36, 0.3), Vector3.ZERO, WOOD_DARK]],
	&"chair": [["box", Vector3(0.44, 0.04, 0.44), Vector3(0, 0.45, 0), Vector3.ZERO, WOOD],
		["box", Vector3(0.44, 0.45, 0.04), Vector3(0, 0.7, 0.2), Vector3.ZERO, WOOD],
		["box", Vector3(0.04, 0.44, 0.04), Vector3(-0.19, 0.22, -0.19), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.04, 0.44, 0.04), Vector3(0.19, 0.22, -0.19), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.04, 0.44, 0.04), Vector3(-0.19, 0.22, 0.19), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.04, 0.44, 0.04), Vector3(0.19, 0.22, 0.19), Vector3.ZERO, WOOD_DARK]],
	&"bench": [["box", Vector3(1.6, 0.06, 0.4), Vector3(0, 0.45, 0), Vector3.ZERO, WOOD],
		["box", Vector3(1.6, 0.3, 0.05), Vector3(0, 0.74, 0.2), Vector3(8, 0, 0), WOOD],
		["box", Vector3(0.06, 0.45, 0.4), Vector3(-0.65, 0.22, 0), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(0.06, 0.45, 0.4), Vector3(0.65, 0.22, 0), Vector3.ZERO, STEEL_DARK]],
	&"shelf": [["box", Vector3(1.8, 0.04, 0.5), Vector3(0, 0.1, 0), Vector3.ZERO, STEEL],
		["box", Vector3(1.8, 0.04, 0.5), Vector3(0, 0.75, 0), Vector3.ZERO, STEEL],
		["box", Vector3(1.8, 0.04, 0.5), Vector3(0, 1.4, 0), Vector3.ZERO, STEEL],
		["box", Vector3(1.8, 0.04, 0.5), Vector3(0, 1.98, 0), Vector3.ZERO, STEEL],
		["box", Vector3(0.05, 2.0, 0.5), Vector3(-0.88, 1.0, 0), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(0.05, 2.0, 0.5), Vector3(0.88, 1.0, 0), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(0.5, 0.36, 0.4), Vector3(-0.5, 0.3, 0), Vector3.ZERO, CARD],
		["box", Vector3(0.4, 0.4, 0.4), Vector3(0.35, 0.97, 0), Vector3.ZERO, CARD],
		["box", Vector3(0.6, 0.3, 0.4), Vector3(-0.3, 1.57, 0), Vector3.ZERO, Color(0.5, 0.42, 0.3)]],
	&"cabinet": [["box", Vector3(0.9, 1.9, 0.5), Vector3(0, 0.95, 0), Vector3.ZERO, Color(0.36, 0.4, 0.42)],
		["box", Vector3(0.01, 1.8, 0.02), Vector3(0, 0.95, 0.255), Vector3.ZERO, BLACK],
		["box", Vector3(0.03, 0.14, 0.03), Vector3(0.06, 1.0, 0.265), Vector3.ZERO, STEEL]],
	&"power_panel": [["box", Vector3(0.9, 1.2, 0.18), Vector3(0, 1.45, 0), Vector3.ZERO, Color(0.45, 0.48, 0.47)],
		["box", Vector3(0.78, 1.06, 0.02), Vector3(0, 1.45, 0.095), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(0.12, 0.2, 0.05), Vector3(-0.24, 1.7, 0.12), Vector3.ZERO, RED],
		["box", Vector3(0.12, 0.2, 0.05), Vector3(0.0, 1.7, 0.12), Vector3.ZERO, YELLOW],
		["box", Vector3(0.12, 0.2, 0.05), Vector3(0.24, 1.7, 0.12), Vector3.ZERO, Color(0.16, 0.36, 0.66)],
		["cyl", Vector3(0.05, 0.9, 0.05), Vector3(-0.3, 0.45, 0.02), Vector3.ZERO, BLACK],
		["cyl", Vector3(0.05, 0.9, 0.05), Vector3(0.3, 0.45, 0.02), Vector3.ZERO, BLACK]],
	&"generator": [["box", Vector3(1.4, 0.8, 0.7), Vector3(0, 0.5, 0), Vector3.ZERO, YELLOW],
		["box", Vector3(1.5, 0.1, 0.8), Vector3(0, 0.05, 0), Vector3.ZERO, STEEL_DARK],
		["cyl", Vector3(0.1, 0.5, 0.1), Vector3(0.5, 1.1, 0), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(0.4, 0.3, 0.02), Vector3(-0.35, 0.6, 0.36), Vector3.ZERO, BLACK]],
	&"cone": [["cyl", Vector3(0.12, 0.5, 0.12), Vector3(0, 0.3, 0), Vector3.ZERO, ORANGE],
		["cyl", Vector3(0.24, 0.2, 0.24), Vector3(0, 0.12, 0), Vector3.ZERO, ORANGE],
		["box", Vector3(0.36, 0.04, 0.36), Vector3(0, 0.02, 0), Vector3.ZERO, ORANGE],
		["cyl", Vector3(0.17, 0.09, 0.17), Vector3(0, 0.3, 0), Vector3.ZERO, WHITE]],
	&"barrier": [["box", Vector3(2.4, 0.22, 0.05), Vector3(0, 0.9, 0), Vector3.ZERO, WHITE],
		["box", Vector3(0.4, 0.225, 0.055), Vector3(-0.9, 0.9, 0), Vector3.ZERO, RED],
		["box", Vector3(0.4, 0.225, 0.055), Vector3(0.0, 0.9, 0), Vector3.ZERO, RED],
		["box", Vector3(0.4, 0.225, 0.055), Vector3(0.9, 0.9, 0), Vector3.ZERO, RED],
		["box", Vector3(0.06, 1.0, 0.5), Vector3(-1.0, 0.5, 0), Vector3.ZERO, STEEL],
		["box", Vector3(0.06, 1.0, 0.5), Vector3(1.0, 0.5, 0), Vector3.ZERO, STEEL]],
	&"fence": [["box", Vector3(3.0, 0.04, 0.04), Vector3(0, 1.1, 0), Vector3.ZERO, STEEL],
		["box", Vector3(3.0, 0.04, 0.04), Vector3(0, 0.15, 0), Vector3.ZERO, STEEL],
		["box", Vector3(3.0, 0.9, 0.012), Vector3(0, 0.62, 0), Vector3.ZERO, Color(0.5, 0.53, 0.55)],
		["box", Vector3(0.06, 1.2, 0.06), Vector3(-1.47, 0.6, 0), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(0.06, 1.2, 0.06), Vector3(1.47, 0.6, 0), Vector3.ZERO, STEEL_DARK]],
	&"door": [["box", Vector3(1.0, 2.1, 0.06), Vector3(0, 1.05, 0), Vector3.ZERO, Color(0.27, 0.32, 0.36)],
		["box", Vector3(0.05, 0.14, 0.12), Vector3(0.38, 1.0, 0), Vector3.ZERO, STEEL],
		["box", Vector3(0.8, 0.5, 0.07), Vector3(0, 0.55, 0), Vector3.ZERO, Color(0.23, 0.27, 0.31)]],
	&"door_frame": [["box", Vector3(0.12, 2.25, 0.2), Vector3(-0.56, 1.12, 0), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(0.12, 2.25, 0.2), Vector3(0.56, 1.12, 0), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(1.24, 0.12, 0.2), Vector3(0, 2.2, 0), Vector3.ZERO, STEEL_DARK]],
	&"ladder": [["box", Vector3(0.05, 3.0, 0.05), Vector3(-0.22, 1.5, 0), Vector3.ZERO, STEEL],
		["box", Vector3(0.05, 3.0, 0.05), Vector3(0.22, 1.5, 0), Vector3.ZERO, STEEL],
		["box", Vector3(0.44, 0.035, 0.035), Vector3(0, 0.4, 0), Vector3.ZERO, STEEL],
		["box", Vector3(0.44, 0.035, 0.035), Vector3(0, 0.9, 0), Vector3.ZERO, STEEL],
		["box", Vector3(0.44, 0.035, 0.035), Vector3(0, 1.4, 0), Vector3.ZERO, STEEL],
		["box", Vector3(0.44, 0.035, 0.035), Vector3(0, 1.9, 0), Vector3.ZERO, STEEL],
		["box", Vector3(0.44, 0.035, 0.035), Vector3(0, 2.4, 0), Vector3.ZERO, STEEL]],
	&"rack": [["box", Vector3(1.2, 0.9, 0.5), Vector3(0, 0.45, 0), Vector3.ZERO, WHITE],
		["box", Vector3(1.24, 0.05, 0.54), Vector3(0, 0.92, 0), Vector3.ZERO, WOOD]],
	&"dumpster": [["box", Vector3(1.9, 1.1, 1.1), Vector3(0, 0.65, 0), Vector3.ZERO, GREEN],
		["box", Vector3(1.96, 0.08, 1.16), Vector3(0, 1.22, 0), Vector3(4, 0, 0), BLACK],
		["box", Vector3(1.94, 0.1, 1.14), Vector3(0, 0.12, 0), Vector3.ZERO, STEEL_DARK]],
	&"can": [["cyl", Vector3(0.07, 0.12, 0.07), Vector3(0, 0.06, 0), Vector3.ZERO, STEEL]],
	&"basketball": [["ball", Vector3(0.24, 0.24, 0.24), Vector3(0, 0.12, 0), Vector3.ZERO, ORANGE],
		["cyl", Vector3(0.243, 0.006, 0.243), Vector3(0, 0.12, 0), Vector3.ZERO, BLACK],
		["cyl", Vector3(0.243, 0.006, 0.243), Vector3(0, 0.12, 0), Vector3(90, 0, 0), BLACK]],
	&"car_wreck": [["box", Vector3(1.7, 0.45, 4.2), Vector3(0, 0.55, 0), Vector3.ZERO, Color(0.45, 0.2, 0.14)],
		["box", Vector3(1.5, 0.45, 1.9), Vector3(0, 1.0, -0.2), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(1.3, 0.1, 1.0), Vector3(0, 0.8, 1.5), Vector3(-24, 0, 0), Color(0.45, 0.2, 0.14)],
		["box", Vector3(0.7, 0.4, 0.7), Vector3(0, 0.62, 1.45), Vector3.ZERO, STEEL],
		["box", Vector3(0.3, 0.3, 0.3), Vector3(-0.7, 0.15, 1.3), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.3, 0.3, 0.3), Vector3(0.7, 0.15, 1.3), Vector3.ZERO, WOOD_DARK],
		["box", Vector3(0.3, 0.3, 0.3), Vector3(-0.7, 0.15, -1.3), Vector3.ZERO, WOOD_DARK],
		["cyl", Vector3(0.62, 0.2, 0.62), Vector3(0.75, 0.33, -1.35), Vector3(0, 0, 90), BLACK]],
	# On its stand. Models are built with their front to +Z.
	&"motorbike": [["cyl", Vector3(0.62, 0.13, 0.62), Vector3(0, 0.31, 0.68), Vector3(0, 0, 86), BLACK],
		["cyl", Vector3(0.36, 0.14, 0.36), Vector3(0, 0.31, 0.68), Vector3(0, 0, 86), STEEL],
		["cyl", Vector3(0.62, 0.16, 0.62), Vector3(0, 0.31, -0.66), Vector3(0, 0, 86), BLACK],
		["cyl", Vector3(0.34, 0.17, 0.34), Vector3(0, 0.31, -0.66), Vector3(0, 0, 86), STEEL],
		["box", Vector3(0.24, 0.34, 0.46), Vector3(0, 0.45, 0), Vector3.ZERO, STEEL_DARK],
		["ball", Vector3(0.17, 0.15, 0.29), Vector3(0, 0.8, 0.16), Vector3.ZERO, Color(0.28, 0.35, 0.16)],
		["box", Vector3(0.24, 0.09, 0.62), Vector3(0, 0.79, -0.4), Vector3(5, 0, 0), BLACK],
		["box", Vector3(0.05, 0.72, 0.05), Vector3(0.09, 0.62, 0.56), Vector3(-22, 0, 0), STEEL],
		["box", Vector3(0.05, 0.72, 0.05), Vector3(-0.09, 0.62, 0.56), Vector3(-22, 0, 0), STEEL],
		["box", Vector3(0.68, 0.035, 0.035), Vector3(0, 1.0, 0.4), Vector3.ZERO, BLACK],
		["ball", Vector3(0.1, 0.1, 0.09), Vector3(0, 0.86, 0.6), Vector3.ZERO, Color(0.86, 0.86, 0.78)],
		["cyl", Vector3(0.08, 0.7, 0.08), Vector3(0.15, 0.3, -0.42), Vector3(-90, 0, 0), STEEL],
		["box", Vector3(0.18, 0.02, 0.36), Vector3(0, 0.67, -0.78), Vector3(-8, 0, 0), Color(0.28, 0.35, 0.16)],
		["box", Vector3(0.03, 0.3, 0.03), Vector3(-0.17, 0.15, -0.1), Vector3(0, 0, -24), STEEL_DARK]],
	&"tire_tracks": [["box", Vector3(0.2, 0.006, 2.4), Vector3(-0.72, 0.006, 1.5), Vector3.ZERO, RUBBER],
		["box", Vector3(0.18, 0.006, 1.6), Vector3(-0.7, 0.006, -0.9), Vector3(0, 3, 0), RUBBER],
		["box", Vector3(0.16, 0.006, 0.9), Vector3(-0.62, 0.006, -2.3), Vector3(0, 7, 0), RUBBER],
		["box", Vector3(0.2, 0.006, 2.0), Vector3(0.72, 0.006, 1.3), Vector3(0, 1, 0), RUBBER],
		["box", Vector3(0.18, 0.006, 2.1), Vector3(0.75, 0.006, -0.95), Vector3(0, 3, 0), RUBBER],
		["box", Vector3(0.15, 0.006, 0.8), Vector3(0.86, 0.006, -2.5), Vector3(0, 7, 0), RUBBER],
		["cyl", Vector3(0.7, 0.004, 0.55), Vector3(-0.1, 0.004, 0.4), Vector3.ZERO, Color(0.035, 0.035, 0.04)]],
	# Lies over the nose of a sedan (origin on the ground, middle of the car): the hood up on its rod, the engine bare.
	&"open_hood": [["box", Vector3(1.24, 0.12, 0.95), Vector3(0, 0.84, 1.5), Vector3.ZERO, Color(0.035, 0.035, 0.04)],
		["box", Vector3(0.5, 0.2, 0.5), Vector3(-0.08, 0.95, 1.5), Vector3.ZERO, STEEL_DARK],
		["box", Vector3(0.42, 0.06, 0.18), Vector3(-0.08, 1.08, 1.5), Vector3.ZERO, STEEL],
		["cyl", Vector3(0.26, 0.12, 0.26), Vector3(0.36, 0.97, 1.62), Vector3.ZERO, BLACK],
		["box", Vector3(0.22, 0.17, 0.18), Vector3(-0.46, 0.96, 1.72), Vector3.ZERO, Color(0.12, 0.14, 0.2)],
		["box", Vector3(1.3, 0.035, 1.02), Vector3(0, 1.36, 1.22), Vector3(-58, 0, 0), Color(0.4, 0.23, 0.14)],
		["cyl", Vector3(0.018, 0.75, 0.018), Vector3(0.55, 1.2, 1.55), Vector3(14, 0, 0), STEEL]],
	&"sticker": [["box", Vector3(0.22, 0.14, 0.006), Vector3(0, 0.07, 0), Vector3.ZERO, WHITE],
		["box", Vector3(0.18, 0.02, 0.008), Vector3(0, 0.11, 0), Vector3.ZERO, RED],
		["box", Vector3(0.14, 0.012, 0.008), Vector3(0, 0.07, 0), Vector3.ZERO, BLACK],
		["box", Vector3(0.1, 0.012, 0.008), Vector3(0, 0.04, 0), Vector3.ZERO, BLACK]],
	&"billboard_note": [["box", Vector3(0.9, 0.7, 0.04), Vector3(0, 1.5, 0), Vector3.ZERO, WOOD],
		["box", Vector3(0.2, 0.26, 0.045), Vector3(-0.22, 1.55, 0.004), Vector3(0, 0, 4), PAPER],
		["box", Vector3(0.18, 0.2, 0.045), Vector3(0.1, 1.5, 0.004), Vector3(0, 0, -5), YELLOW],
		["box", Vector3(0.16, 0.22, 0.045), Vector3(0.31, 1.58, 0.004), Vector3(0, 0, 2), WHITE]],
	&"none": [],
}

const CYLINDER_SIDES: int = 12
const BALL_RINGS: int = 6
const PROP_VISIBLE_M: float = 90.0

static var _meshes: Dictionary = {}
static var _material: StandardMaterial3D = null


## True when the model exists.
static func has(model: StringName) -> bool:
	return MODELS.has(model)


## A new prop standing on its origin.
static func make(model: StringName) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "Prop_%s" % model
	instance.mesh = get_mesh(model)
	instance.material_override = get_material()
	instance.visibility_range_end = PROP_VISIBLE_M
	return instance


## Size of the model's box (for its collision and prompt height).
static func get_size(model: StringName) -> Vector3:
	var mesh: Mesh = get_mesh(model)
	return mesh.get_aabb().size if mesh != null else Vector3.ONE * 0.4


## The shared vertex-colour material.
static func get_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.88
		_material.metallic_specular = 0.12
	return _material


## The merged mesh of a model (cached).
static func get_mesh(model: StringName) -> Mesh:
	if _meshes.has(model):
		return _meshes[model] as Mesh
	if not MODELS.has(model):
		push_error("StageProps: unknown model %s" % model)
		return get_mesh(&"box")
	var parts: Array = MODELS[model]
	if parts.is_empty():
		_meshes[model] = null
		return null
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()
	for part: Array in parts:
		var scale: Vector3 = part[1] as Vector3 if str(part[0]) == "ball" else Vector3.ONE
		_append(_shape(str(part[0]), part[1] as Vector3), scale, part[2] as Vector3, part[3] as Vector3, part[4] as Color,
			verts, normals, colors, indices)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_meshes[model] = mesh
	return mesh


static func _shape(kind: String, size: Vector3) -> PrimitiveMesh:
	match kind:
		"cyl":
			var cylinder: CylinderMesh = CylinderMesh.new()
			cylinder.top_radius = size.x * 0.5
			cylinder.bottom_radius = size.x * 0.5
			cylinder.height = size.y
			cylinder.radial_segments = CYLINDER_SIDES
			cylinder.rings = 0
			return cylinder
		"ball":
			var ball: SphereMesh = SphereMesh.new()
			ball.radius = 0.5
			ball.height = 1.0
			ball.radial_segments = CYLINDER_SIDES
			ball.rings = BALL_RINGS
			return ball
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	return box


static func _append(shape: PrimitiveMesh, scale: Vector3, at: Vector3, turn: Vector3, color: Color, verts: PackedVector3Array,
		normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	var arrays: Array = shape.get_mesh_arrays()
	var basis: Basis = Basis.from_euler(Vector3(deg_to_rad(turn.x), deg_to_rad(turn.y), deg_to_rad(turn.z)))
	var start: int = verts.size()
	var shape_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var shape_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i: int in shape_verts.size():
		verts.append(basis * (shape_verts[i] * scale) + at)
		normals.append((basis * shape_normals[i]).normalized())
		colors.append(color)
	for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
		indices.append(start + index)
