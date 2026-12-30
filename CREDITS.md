# Credits – משטרת טרומדוור

Every external asset in the repository is listed here: name, author, source, license, use.
Everything not listed (icon, procedural meshes, materials, shaders, synthesized sounds) is made for this
project inside this repository.

## Fonts (SIL Open Font License 1.1)

Source: the Fontsource npm packages of Google Fonts (`@fontsource/heebo`, `@fontsource/rubik`,
`@fontsource/assistant`), WOFF2 files, Hebrew and Latin subsets, static weights. The full license text of
each family is next to the fonts in `assets/fonts/`.

| Font | Files in `assets/fonts/` | Copyright | License file | Use in the game |
|---|---|---|---|---|
| Heebo | `heebo-hebrew-{400,700,900}-normal.woff2`, `heebo-latin-{400,700,900}-normal.woff2` | Copyright 2014 The Heebo Project Authors (https://github.com/OdedEzer/heebo) | `OFL_heebo.txt` | UI text, subtitles, signs |
| Rubik | `rubik-hebrew-{400,700,900}-normal.woff2`, `rubik-latin-{400,700,900}-normal.woff2` | Copyright 2015 The Rubik Project Authors (https://github.com/googlefonts/rubik) | `OFL_rubik.txt` | Titles and logo text |
| Assistant | `assistant-hebrew-{400,700}-normal.woff2`, `assistant-latin-{400,700}-normal.woff2` | Copyright 2020 The Assistant Project Authors (https://github.com/hafontia/Assistant); Copyright 2010 The Source Sans Pro Authors (https://github.com/adobe-fonts/source-sans-pro), with Reserved Font Name 'Source' | `OFL_assistant.txt` | Backup font (fallback) |

The fonts are used unmodified. In the game each font is a `FontVariation` whose base is the Hebrew subset,
with the Latin subset of the same family and then Assistant as fallbacks (`autoload/ui_manager.gd`).

## Engine

Godot Engine 4.7.2 – MIT license. Copyright (c) 2014-present Godot Engine contributors; Copyright (c)
2007-2014 Juan Linietsky, Ariel Manzur. https://godotengine.org/license

The MIT license asks that the notice ships with the game: a later stage adds a credits / licenses screen
that shows `Engine.get_license_text()` and the third-party notices from `Engine.get_copyright_info()`,
plus the font licenses above.

## Sounds (original)
All sounds in `audio/sfx/`, `audio/ambience/` and `actors/kids/whistle.wav` (sirens יבבה/יאפ/היי-לו/רועם, horn, air horn, engine loops,
tire skid, radio clicks and static, doors, rain, city night, whistle) are synthesized for this project by
<<<<<<< HEAD
`tools/audio_synth/synth_vehicle_audio.py`, `tools/audio_synth/synth_landmark_audio.py` and the LIFE agent's generator. No external audio.
=======
`tools/audio_synth/synth_vehicle_audio.py` and the LIFE agent's generator. No external audio.

The 52 sounds in `audio/combat/` (shots, reloads, taser, spray, baton, grenades, impacts, cases, doors, bandage, camera
shutter) are synthesized by `tools/audio_synth/synth_combat_audio.py`. No external audio. The gear models, their icons,
muzzle flashes, smoke and evidence textures are built in code (`actors/player/gear/gear_model_builder.gd`,
`ui/combat/gear_icons.gd`, `world/combat/`).
>>>>>>> origin/w/combat
