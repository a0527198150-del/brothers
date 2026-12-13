# Hand-off: audio (stage 1)

Author: audio agent, 2026-12-13. Godot 4.7.2, Compatibility renderer. Worked in `/tmp/audio/proj` (a copy).
Owned: `autoload/audio_director.gd`, `audio/` (except the vehicle agent's `audio/sfx/*` and
`audio/ambience/rain_loop.wav`, `city_night_loop.wav`, which are reused unchanged), `tools/voice/`,
`data/voice/` (except other agents' `data/voice/parts/*.csv`), `tests/unit/test_audio_*.gd`,
`localization/parts/audio.csv`, `docs/screenshots/audio_*.png`. Small hooks in two files of the menus agent
(listed under "For the lead to merge").

## What was built

| Piece | Files |
|---|---|
| VoiceBank, production (CLAUDE.md §7.10) | `tools/voice/voice_bank.gd` (`VoiceBank`, child "VoiceBank" of AudioDirector), `tools/voice/voice_commands.gd` (`VoiceCommands`: the PowerShell command text, lines.txt, done.txt parsing, rate formula) |
| Voice lines + speakers | `data/voice/voice_lines.csv` (321 lines, incl. the AI and dispatch rows and the per-speaker partner lines), `data/voice/voice_profiles.json` (pitch / speed per speaker, spy ear-test flag), builder `tools/voice/build_voice_lines.py` |
| Playback, queues, ducking, music + ambience hub | `autoload/audio_director.gd` (`AudioDirector`) |
| Music (original, instrumental, synthesized) | 7 pieces in `audio/music/`, `audio/music/music_director.gd` (`MusicDirector`, child "MusicDirector") |
| Ambience | 4 new loops in `audio/ambience/` + the vehicle agent's rain and city-night loops, `audio/ambience/ambience_director.gd` (`AmbienceDirector`, child "AmbienceDirector") |
| Radio sounds | `audio/radio/radio_open.wav` (click), `radio_close.wav` (squelch tail), `radio_beep.wav` (wordless beep for spy lines) |
| Every audio number | `audio/audio_tuning.gd` (`AudioTuning`) |
| Game world link | `audio/world/audio_world_link.tscn` + `.gd` (`AudioWorldLink`, a GameWorld extension; fallback auto-attach, see below) |
| Synth (Python stdlib, deterministic) | `audio/synth/synth_audio.py` (+ `.gdignore`) → every WAV above |
| Demo screen | `audio/test/audio_demo.tscn` + `.gd` |
| Settings | voice on/off, progress, "make the voices again", two more help lines, music mode (hooks in the menus agent's files) |
| Tests | `tests/unit/test_audio_voice_bank.gd` (18), `tests/unit/test_audio_music.gd` (13) |
| Strings | `localization/parts/audio.csv` (33 keys, prefix `AUDIO_`) |
| Screenshots | `docs/screenshots/audio_demo.png`, `audio_settings_voice.png`, `audio_settings_music.png` |

## How it works

### Voice lines (VoiceBank, §7.10)
- **Catalog**: `data/voice/voice_lines.csv` = `line_id,text_key,speak_text,speaker,speak_override`. The game
  speaks `speak_override` when it is not empty, else `speak_text` (written in full spelling for the Windows
  voice). Subtitles always come from `text_key` (strings.csv). DialogueDB/RadioSystem read the same file
  (the 5th column is ignored by them).
- **Builder**: `python3 tools/voice/build_voice_lines.py` rebuilds the CSV from `data/dialogues.csv`,
  `localization/strings.csv` (+ `localization/parts/*.csv`), the radio protocol keys (`RADIO_ACK_*`,
  `RADIO_NO_UNITS`), the player's shouts (`PLAYER_SHOUT_*`) and every `data/voice/parts/*.csv`. It writes
  `{player}` as the call sign, numbers after a street / unit / camera / gate word as words, drops quote marks,
  brackets and ellipses, and adds a small niqqud dictionary for words the voice says wrongly. Hand-tuned
  pronunciation goes in `speak_override` and is kept on rebuild. `--check` only reports. Lines with other
  placeholders are skipped unless they have an override. Today (built at about 06:10 UTC from a fresh copy of the
  repo with `data/voice/parts/ai.csv` (19 rows) and `dispatch.csv` (116 rows, all accepted)): 321 lines
  (rafi 77, dispatch 116, meir 68, officer 35, buddy 7, the call sign nesher_1 5, gavriel 3, noam 3, thief 3,
  shaul 2, noam's father 2).
- **Per-speaker lines** (partner reports): a subtitle that any partner may say – the AI's `AI_PARTNER_*`,
  `AI_REQ_*`, `AI_KID_TAKEN_*` and the acks of radio commands that more than one unit can answer
  (`data/radio/commands.json` recipients all / partners / unit, plus the request acks) – gets one line per
  partner of `data/radio/units.json` (`<key>__rafi`, `<key>__meir`, each made at his own speed and pitch)
  and one line for every other unit (`<key>`, speaker `officer`). The shared line is the last row of the key,
  so DialogueDB / RadioSystem (lookup by key, last row wins) find it; `AudioDirector.play_voice_line` then
  swaps it for the speaking unit's own line, read from `RadioSystem.current_message` (`speaker_id`). Rows of
  `data/voice/parts/*.csv` for these keys with a partner as speaker are covered by his own line (the 18
  rafi rows of `ai.csv`); a row with another speaker replaces the shared line (`AI_PARTNER_CHASING_ALONE`,
  officer). A subtitle that names the speaker's call sign (`{unit}`) has no shared line: no voice rather
  than another unit's call sign.
- **Profiles**: `data/voice/voice_profiles.json` per speaker: `pitch` (the playback `pitch_scale`) and
  `speed` (the speed heard). Values of §7.10 (dispatch 1.0/1.0, rafi 1.0/0.9, meir 0.89/1.1, suspects
  0.8–0.95/1.1, spies 1.33/1.15); a test checks they equal the pitches in `data/radio/units.json`.
  `"spy_voice_approved": false` – until someone listens on the family PC and flips it, spy lines are
  neither made nor played: their subtitle shows with a short wordless beep (§7.10 last line, §2).
- **Rate**: pitch_scale also changes speed, so the WAV is made at speed = heard speed × settings factor ÷
  pitch. System.Speech `Rate` = round(10·ln(speed)/ln 3), clamped −10..10 (speed = 3^(Rate/10)); WinRT
  `SpeakingRate` = 3^(Rate/10) clamped 0.5..6. The ln-3 mapping is the usual SAPI curve and still needs the
  ear calibration that §7.10 asks for (see the family list).
- **Files** in `user://voice/`: `lines.txt` (UTF-8, one line per sentence: `id TAB rate TAB text`),
  `<id>.wav`, `done.txt`, `log.txt` (per-line errors `id TAB message`), `manifest.json` (per line: md5 of
  generator version + spoken text, and the rate used; the method that worked).
- **The command** (`VoiceCommands.build_generate_command()`): one line of ASCII, run as
  `powershell.exe -NoProfile -NonInteractive -WindowStyle Hidden -Command <text>` through
  `OS.create_process` – never `-EncodedCommand`, never a .ps1 file, never the registry. The folder comes in an
  environment variable. It tries System.Speech with the first enabled he-IL voice (16 kHz, mono, 16 bit,
  `SetOutputToWaveFile` per line, written as `<id>.part` then renamed to `<id>.wav`, so a half-written file is
  never played); if that list has no Hebrew voice, or no line succeeded, the same command tries
  Windows.Media.SpeechSynthesis (WinRT, the newer voice list). `done.txt` = `OK TAB method TAB failed`,
  `NO_HEBREW_VOICE`, or `FAILED` (+ log.txt).
- **When it runs**: after `notify_auto_setup_finished()` (call it when the automatic setup ends; nothing calls
  it yet), when the game world is ready (`notify_game_world_ready()`, called by the world link), or – first
  run, while there is no automatic setup yet – 20 s (`VOICE_FIRST_RUN_GRACE_S`) after boot outside the hold
  scenes. At boot if voices were made before (only changed lines). Never with the voices off. One retry per
  session after a failure; never again after NO_HEBREW_VOICE.
- **Hold scenes**: while the benchmark (`Constants.BENCHMARK_SCENE_PATH`) or the stage-0 voice test
  (`Constants.VOICE_TEST_SCENE_PATH`) is open, a running job is stopped (process killed, lines made so far
  kept in the manifest) and goes on when the scene closes. The stop happens on `node_added`, before the
  voice test's own `_ready` asks the shared VoiceBank for its jobs.
- **Progress**: WAV files written since the job started are counted every 0.25 s → `voice_progress(done,
  total)`; a made line plays at once. The manifest is saved every 10 s and at the end. Timeout: 120 s + 8 s
  per line, or 120 s without a new file.
- **Changes**: a line whose spoken text changed loses its old WAV (old words are never played) and is made
  again; a line whose rate changed (speech-speed setting) keeps playing the old WAV until the new one is
  ready. "Make the voices again" in settings (`regenerate_voices()`) remakes every line the same way.
- **Status** (`AudioDirector.voice_status`): unknown, no_bank, preparing, ready, no_hebrew_voice, failed,
  not_windows, disabled (voices off). The settings tab shows it plus "N of M".

### Playback
- `play_voice_line(line_id, bus = Radio, pitch = 1.0)`: false when the voices are off or there is no WAV yet
  (then the caller shows the subtitle with radio sounds only). Pitch 1.0 means "the speaker's own pitch";
  any other value (RadioSystem passes the unit's pitch) wins. Radio lines go through the radio queue
  (click … line … squelch); Phone and Voice lines have their own queues (`queue_speech_wav`,
  `is_speech_busy(bus)`, `stop_speech()`). `play_voice_for_key(text_key, bus)` finds the line by subtitle key;
  `play_voice_for_speaker(text_key, speaker, bus)` finds the speaker's own line (per-speaker subtitles).
- Music ducking is the foundation's (Music bus −10 dB while Radio, Phone or Voice plays).
- Spy line without approval → `play_spy_beep()` (true).

### Music (MusicDirector)
- States: `off`, `menu`, `station`, `calm_day`, `calm_night`, `tension`, `chase`. `resolve_state(facts)`:
  music off → off; not in the world → menu theme in `res://ui/menus/*`, else off (benchmark, stage-0 tools);
  chase / tension intensity → chase / tension; in the station → station; else calm day or night
  (`TimeWeather.night_factor > 0.5`). Music mode "action only" keeps only tension, chase and the menu.
- Intensity (`intensity_from`): RadioSystem.context `chase` → chase, `stealth`/`combat` → tension; the
  current mission step type `chase_foot`/`chase_vehicle` → chase, `stealth`/`observe`/`arrest` → tension;
  siren on → tension, and chase at 55 km/h or more; hints from other systems
  (`set_music_hint(source, level)`, cleared with `&""`, 90 s timeout). Chase wins.
- The four patrol pieces are layers of one `AudioStreamSynchronized` (same 120 BPM, 32 s loop): calm day =
  day layer, tension = tension layer + day layer −7 dB, chase = chase + tension −4 + day −12 (night uses the
  night layer). Going up waits for the next beat and fades in at 45 dB/s; going down waits for the next bar
  and fades at 14 dB/s; switching to the station or menu piece waits for the bar and crossfades in 1.8 s.
  Silent players are stopped after 2 s (no decoding cost).
- Success sting: `MissionManager.mission_completed`, and an arrest in free patrol (world link). Ducks the
  rest by 12 dB; at most one per 8 s.
- Measured in the engine (AudioEffectRecord on Master, headless dummy driver, scripted calm → tension →
  chase → calm → sting): every change happened on time, layers stayed in sync, no gaps; the sting is the
  loudest moment (2 s window −16 dB RMS vs −20…−22 dB for the patrol mix with ambience).

### Ambience (AmbienceDirector)
Layers street day, street night, traffic, rain, wind, station room on the Ambience bus, from TimeWeather
(night factor, rain, fog, wind) and the world facts. Inside the station: the station room tone, the street at
25 % through the walls and a low-pass (900 Hz) on the Ambience bus; in a car 60 %. Rain masks the street,
night lowers traffic, rain and fog raise the wind. Levels fade (0.5 per second); silent layers stop.

### Game world link
`audio/world/audio_world_link.tscn` (GameWorld extension, duck-typed on the world contract): pushes
`in_world`, `in_station` (player inside a `StationBuilding` footprint), `in_vehicle`, `siren_on`,
`speed_kmh` every 0.25 s; plays the player's shout line (`shouted` → `play_voice_for_key`, Voice bus);
arrest in free patrol (`suspect_cuffed`) → sting; calls `notify_game_world_ready()`.
**Fallback**: if a node of group `game_world` runs for two checks (≈2 s) without a link, AudioDirector adds
one under that world (never under the autoload). A second link removes itself, so listing it in
`game_world_extensions.tres` as well is harmless (and better: no 2 s of silence).

## API for other agents
- Voices: `AudioDirector.play_voice_line(id, bus, pitch)`, `play_voice_for_key(key, bus)`,
  `play_voice_for_speaker(key, speaker, bus)`,
  `is_speech_busy(bus)`, `stop_speech()`, signals `voice_progress(done, total)`, `voice_status_changed(status)`.
- Setup: `notify_auto_setup_finished()` (benchmark/auto-setup, when it exists), `regenerate_voices()`,
  `get_voice_progress() -> Vector2i`.
- Music: `set_music_hint(source: StringName, level)` with `MusicDirector.INTENSITY_TENSION` /
  `INTENSITY_CHASE` (e.g. dispatch call accepted → tension), `play_music_sting()`, signal
  `music_state_changed(state)`. World facts: `set_world_fact(key, value)` (the link does it).
- New dialogue or radio keys with a voice: add rows to `data/voice/parts/<area>.csv`
  (`line_id,text_key,speak_text,speaker[,speak_override]`) or just to dialogues.csv, then run the builder.

## How to run and see / hear it
```bash
cd <project>            # a copy, not the repo
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd -- test_audio            # 31 audio tests (+ 5 foundation)
godot --path . res://audio/test/audio_demo.tscn                                 # buttons for every music state,
                                                                                # sting, night/rain/inside/in car, radio, spy beep
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
    res://audio/test/audio_demo.tscn -- --capture --out=/tmp/<you>/audio_demo.png
python3 audio/synth/synth_audio.py --root . [--only music_menu,radio_beep] [--jobs 4]   # re-make WAVs (deterministic)
python3 audio/synth/synth_audio.py --list
python3 tools/voice/build_voice_lines.py [--check]
```
Listening samples (made here from the shipped files, not part of the game), `/tmp/audio/samples/`:
`music_calm_day.wav`, `music_calm_night.wav`, `music_tension_day.wav`, `music_chase_day.wav`,
`music_chase_night.wav`, `music_station.wav`, `music_menu_theme.wav`, `music_success_sting.wav` (12 s each),
`music_patrol_cycle_day_tension_chase.wav` (32 s, the layer fades as in the game),
`engine_patrol_cycle_with_sting.wav` (36 s recorded from the engine's Master bus, music + street ambience),
`radio_open_close_and_spy_beep.wav`, `ambience_street_day.wav`, `ambience_street_night.wav`,
`ambience_rain_night.wav`, `ambience_station_room.wav`.

## What was verified

First in `/tmp/audio/proj`; then again at about 06:10 UTC in `/tmp/audio/proj2`, a fresh copy of the repo
as it was then (every other agent's work copied back by that time, incl. AI and dispatch) with my files on
top and `merge_strings.py` run:

| Check | Result |
|---|---|
| `godot --headless --path . --import` | exit 0; every music/ambience loop imported as QOA with forward loop (patrol and station loop end 705600 = 32.0 s at 22050 Hz, menu 38.4 s); sting and radio sounds one-shot |
| Full suite `godot --headless --path . -s res://tests/run_tests.gd` (proj2) | 394 passed, 0 failed; warnings only the expected ones of other tests (one "RID allocations of DummyMesh leaked at exit" comes from a non-audio test: the audio tests alone end clean) |
| `-- test_audio` (proj2) | 36 passed, 0 failed (18 voice bank, 13 music / ambience / world link / demo, 4 foundation AudioDirector, 1 constants) |
| `python3 tools/content_check.py` (proj2) | 389 files, 0 findings, 0 warnings |
| `build_voice_lines.py` (proj2) | 321 lines written, nothing skipped except the 18 `ai.csv` rafi rows that the per-speaker lines cover; `--check` then up to date |
| Demo scene `--quit-after 200` headless | runs; at exit Godot prints "ObjectDB instances leaked / resources still in use" for the streams that are still playing – an engine exit artifact with the Dummy audio driver: a bare `AudioStreamPlayer` playing one WAV at quit prints the same, also when stopped on `tree_exiting` |
| Voice bank tests (PowerShell mocked, no process ever started; kills go to a test hook) | rate formula; override column; spies held back until approved; lines.txt; command rules (ASCII, `-Command`, no `-EncodedCommand`, no `.ps1`, no registry words, he-IL, 16 kHz, WinRT fallback); progress from WAV files; manifest; text change remakes one line and drops its WAV; speed change keeps old WAVs; NO_HEBREW_VOICE / FAILED with log text; not Windows; stop/resume keeps made lines; first-run grace, benchmark hold, voice-test hold, voices off; profiles equal units.json; shipped CSV covers every voiced dialogue key; per-speaker lines (lookup per speaker, shared line last, each partner at his own speed, a RadioSystem message plays the speaking unit's own recording, none for a missing one) |
| Music tests | state resolution and modes, intensity inputs, layer tables, beat/bar waits, crossfade and stop of silent players, sting duck and gap, ambience levels and indoor low-pass, station footprint check, profile pitch / spy beep / Phone and Voice queues / voices off, facts and hints, shipped files loop and share one length, demo scene drives both directors and restores them, world-link fallback attaches once |
| Engine recording (above) | layers switch on beat/bar, no dropouts; sting audible over the ducked music |
| Loudness (offline) | patrol layers −17.5…−18.5 dBFS RMS, station −19, menu −17, sting peak −4 dBFS; no clipping; wind loop fixed (it was a broken file before) |
| Screenshots | demo screen and the two settings tabs, right-to-left, readable |

**Measure and choose (music as WAV, not generated in the engine)**: a bare 6-voice oscillator loop in GDScript
costs about 20 ms of CPU per second of audio on this 2.1 GHz Xeon; the real pieces (drums, filters, reverb,
four layers at once) are tens of times heavier, and the family's old Intel is slower – far over budget at
30 fps. Pre-rendered WAVs cost almost nothing to play (QOA). Source WAVs (mono 22.05 kHz, 16 bit), measured
in proj2: music 9,036,806 bytes (7 files), my 4 ambience loops 2,029,048, radio 47,760 – ≈ 11.1 MB in git;
imported into the pck: music 1,831,321 bytes, my ambience ≈ 412,000, radio 10,853 – ≈ 2.25 MB added to the
zip (the vehicle agent's rain and city-night loops are counted in their area).

## Only the family PC can verify (no Windows here)
1. The PowerShell command really runs: System.Speech finds the Hebrew voice (Asaf) – or, if it is only in the
   newer list, the WinRT path makes the files; `done.txt` says OK and which method; how long the 321 lines
   take (guess 5–12 minutes; lines play as soon as each is made, in priority order: shouts, chapter 0, radio
   protocol, partner reports, chapter 1, dispatch calls); the game stays at 30 fps meanwhile (PowerShell runs
   hidden, in the background).
2. The voices are understandable (pronunciation of `speak_text`; fix words in `speak_override`).
3. Rate calibration by ear (§7.10): does "speed 1.1" sound 10 % faster? If the ln-3 curve is off, change
   `VoiceCommands.RATE_SPEED_BASE`.
4. Per-speaker pitch by ear (Meir 0.89 lower, suspects lower) – nobody should sound odd.
5. Spy lines: only after someone listened and agrees that the raised voice is acceptable under §2 / §7.10,
   set `"spy_voice_approved": true` in `data/voice/voice_profiles.json`; until then subtitles + beep.
6. Listening: music taste, loudness against the radio and the sirens, the station low-pass, loop seams on
   real speakers (judged here only by analysis and by the engine recording).
7. If there is no Hebrew voice at all: the settings help (MENUS_VOICE_HOW_1..5 + AUDIO_VOICE_HOW_6..7) is
   enough to install one, then "make the voices again".

## Known problems / not done
- No automatic setup exists yet, so the first-run start uses the 20 s grace (or the game world). When the
  setup is built, let it call `AudioDirector.notify_auto_setup_finished()` – the grace is then harmless
  (time in the benchmark does not count and the benchmark stops a running job).
- Spy voices off by default (see above). Suspect voice lines exist only for the thief and Eddie profiles;
  later suspects use the generic `suspect` profile.
- Music: one piece per state family (no variations yet), no stingers for failure or rank-up, no per-district
  themes. Ambience: no positional sources (birds, shops, the station's radio room), no siren in the
  distance, no harbor (later districts).
- `MENUS_SPEECH_SPEED_NOTE` (menus agent's text) says the radio is in subtitles meanwhile; in fact the old
  voices keep playing until the new ones are ready – the text could say so.
- Music for the stage-0 street/benchmark scenes stays off on purpose (measurements).
- The shared "every other unit" line (speaker `officer`) is made at pitch 1.0; a recruited officer whose
  unit pitch in `units.json` is 0.9–1.1 plays it at that pitch, so he sounds up to 10 % slower or faster.
  Acceptable for now; per-officer lines would multiply the line count.
- The per-speaker lines triple the partner reports and shared acks (70 extra lines: 321 in all instead of 251).
  If the first run on the family PC is too long, `PER_PARTNER_KEYS` in the builder can be narrowed.

## For the lead to merge
1. Strings: `localization/parts/audio.csv` (33 `AUDIO_*` keys), then `python3 tools/merge_strings.py` and
   `godot --headless --path . --import`.
2. `data/world/game_world_extensions.tres`: add `res://audio/world/audio_world_link.tscn` (optional thanks to
   the fallback, but it avoids 2 s without facts).
3. Two small hooks in the menus agent's files were copied back because the repo files were unchanged since I
   copied them (checked against my saved baseline):
   - `core/settings/game_settings.gd`: `enum MusicMode { ALL, ACTION_ONLY, OFF }`, defaults
     `audio/voices = true`, `audio/music_mode = MusicMode.ALL`, clamp for `audio/music_mode`.
   - `ui/menus/settings_menu.gd`: status key for `disabled`; audio tab option "when is there music"
     (`AUDIO_MUSIC_MODE*`); voice tab: voices on/off check, "lines ready N of M" row (signal
     `voice_progress`), button "make the voices again" (`regenerate_voices()`), help lines
     `AUDIO_VOICE_HOW_6`, `AUDIO_VOICE_HOW_7`.
4. `tools/voice/voice_test.gd` is unchanged; the stage-0 voice test still uses the shared VoiceBank (the
   production job pauses while it is open).
5. CREDITS.md – add: "Music (patrol day / night / tension / chase layers, station, menu theme, success
   sting), radio click / squelch / beep, and the ambience loops city day, distant traffic, wind and station
   room: original, instrumental, synthesized for this game by `audio/synth/synth_audio.py` (Python standard
   library, no samples, no recordings, no voices). Radio voice lines are made on the player's own computer
   from the Windows Hebrew voice at first run (nothing shipped)." The vehicle agent's rain and city-night
   loops stay credited to their generator.
6. Do not copy the vehicle agent's `audio/sfx/radio_click_*.wav` over `audio/radio/radio_open.wav` /
   `radio_close.wav` (their hand-off suggested it only if no audio agent made these files).
7. `data/voice/voice_lines.csv` as copied back already holds the rows of `data/voice/parts/ai.csv` and
   `dispatch.csv` as they were at about 06:10 UTC (so the builder step in the AI and dispatch hand-offs is done).
   After any agent adds or changes `data/voice/parts/*.csv`, dialogue text or radio keys later (the dispatch
   agent is still working): run `python3 tools/voice/build_voice_lines.py` once more (it needs the merged
   `localization/strings.csv`), then commit the CSV (changed lines are remade on the family PC).
8. Optional: RadioSystem could wait on `AudioDirector.is_speech_busy(Constants.BUS_VOICE)` for Voice-channel
   lines as it does for the radio; dispatch could call `set_music_hint(&"dispatch", MusicDirector.INTENSITY_TENSION)`
   while a call is active and clear it after.
9. STATUS.md: audio row – VoiceBank production (untested on Windows), 321 voice lines (partners each in his
   own voice), 7 music pieces with state machine, ambience, demo screen; zip grows by ≈2.25 MB.

## Questions (few)
- For the owner's brother: is the music style right (calm patrol = warm keys and soft drums; chase = fast
  drums and brass)? He can listen in the demo screen or to the samples.
- For Elchanan: after the first run on the family PC, please send `user://voice/done.txt` and `log.txt`
  (and the benchmark report) so the voice timing and method are known.
