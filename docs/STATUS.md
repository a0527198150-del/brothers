# מצב הפרויקט – משטרת טרומדוור

עודכן: 30.12.2026, 20:40 שעון ישראל. **העבודה עצורה לבקשת אלחנן. ממשיכים רק כשהוא אומר להמשיך.**
ענף הבנייה: `claude/trumdor-full-build-3w6iuc`. `main` לא השתנה (d99b15d).
הקובץ הזה נכתב כדי שסשן חדש, בלי שום זיכרון, יוכל להמשיך ממנו.

## 1. איפה כל דבר נמצא
| ענף ב-GitHub | commit | מה יש בו | בדיקות (הורצו 30.12) | מצב |
|---|---|---|---|---|
| `claude/trumdor-full-build-3w6iuc` | ראו git log | הבסיס + העיר + הים + המבנים + הרכבים + הקרב, ממוזגים | 771 עברו, 0 נכשלו | תקין |
| `wip/city` | 871415f | כל העיר, כבישים, גשרים, מפה, מזג אוויר | 523 / 0 | גמור, **כבר ממוזג** |
| `wip/marine` | a94bc2d | סירות, רכבת משא, הקו האדום, מסוק, רחפן, מטוסים | 81 משלו, עוברות אחרי המיזוג | גמור, **כבר ממוזג** |
| `wip/landmarks` | 0114088 | פנים מבנים, 12 מקומות ברובע הדרומי, כל התחנה, המטה הראשי | 526 / 0 | גמור, **כבר ממוזג** (de15126) |
| `wip/cars` | 17ad73e | 40 סוגי רכב, נזק, מרדפים, עצירת רכב, מרוצים | 494 / 0 | גמור, **כבר ממוזג** (5820c4d) |
| `wip/combat` | 74b4b07 | נשק, ציוד, פציעות, קרב, אויבים | 584 / 0 | גמור, **כבר ממוזג** (ba04af2) |
| `wip/station` | 8f0e352 | ניהול התחנה, חקירות, ראיות, מצלמות, טאבלט | 556 / 1 | גמור, תיקון קטן אחד (סעיף 4) |
| `wip/officers` | b2c11b6 | שוטרים ויחידות, 24 סוגי קריאות, פקודות | 509 / 0; במשחק מדומה 4 תרחישים נכשלים | נעצר לקראת הסוף, **אין לו מסמך מסירה** |
| `wip/stage` | bb115b9 | מסגרת המשימות + 0.1–0.4 ו-1.1–1.3 | 498 / 2; כל 7 המשימות עוברות בבוט | נעצר באמצע חיבור הקרב |
| `wip/trial-officers-city` | 26c1b8d | מיזוג ניסיון officers + city | – | עזר בלבד |
| `wip/trial-officers-cars`, `wip/trial-stage-combat` | a39b4df, 6675f1c | מיזוגי ניסיון לא גמורים, **עם סימני התנגשות** | – | לעיון בלבד, לא לבנות עליהם |

מסמכי מסירה: `docs/handoff/<area>.md` בכל ענף (city, landmarks, cars, combat, marine, station_mgmt). מדריך כתיבת משימות:
`docs/build/MISSIONS.md` ב-`wip/stage`. ההוראות לסוכנים: `docs/build/BRIEF.md`.
גיבוי של כל הענפים: `/mnt/project-files/brothers-game/backup-2026-12-30/`.

## 2. משימות
- **משחקיות מההתחלה ועד הסוף (7 מתוך 128):** 0.1, 0.2, 0.3, 0.4, 1.1, 1.2, 1.3. בוט שמשחק עם המקשים האמיתיים סיים
  את כולן בלי עזרה, ועוד שתי דרכים אחרות (1.2, 1.3) ושמירה-וטעינה באמצע (0.3, 1.1, 1.3): 12 מתוך 12. רק ב-`wip/stage`;
  בענף הבנייה יש עדיין הגרסה הישנה שלהן. אדם עוד לא שיחק בהן.
- **חלקיות:** אין.
- **לא התחילו:** 47 משימות סיפור (1.4 עד 5.10), 49 משימות צד, 15 משימות מרגלים, 10 משימות שותפים, 13 אתגרים.
- לרוב משימות הסירות, הרכבות והאוויר (2.5, 3.4–3.6, 3.8, 3.10, 4.7, 4.10, 5.4, 5.6, 5.9, 5.10) הכלים מוכנים ונבדקו
  (`tests/unit/test_marine_missions.gd`), אבל המשימות עצמן לא כתובות.

## 3. מיזוג – הצעד הראשון כשממשיכים
landmarks, cars ו-combat כבר ממוזגים. נשאר, לפי הסדר: station → officers → stage. אחרי כל אחד: `python3 tools/merge_strings.py --update` (או בלי),
`--import`, `tools/build_city.sh` אם הגנרטור או הפריסות השתנו, `tools/ci/test_parallel.sh 6`, `python3 tools/content_check.py`, push.
- **בכל המיזוגים** `data/world/game_world_extensions.tres` הוא איחוד של כל השורות. `localization/strings.csv` נוצר מחדש
  (`.gitattributes`, merge driver בשם `regen`: `git config merge.regen.driver true`).
- **מה השתנה בשלושת המיזוגים ונוגע לבאים:**
  - `TrafficManager`: `Car.half_len` נקרא עכשיו `half_length`; `Car.type` = סוג רכב מ-`VehicleCatalog`, `Car.model` = הצורה הפשוטה מרחוק;
    `spawn_car(lane, offset, criminal, type)`, `set_criminal(car, value, kind)`, `take_over / let_go / keep`. אין יותר `TrafficCar.body_type`.
  - `DistrictLife.graph` (`CityLaneGraph`) במקום `traffic_graph.graph`; `DistrictTrafficGraph` לא קיים.
  - `RoadNetwork.from_city()`: כל הכבישים, החלפת נתיב, שערים (`gated`, `shut_gates`), `next_toward()`, `straight_on()`. `Lane.closed` = סגור תמיד.
  - יש `SpikeStrip` אחד (`vehicles/chase/spike_strip.gd`); מלאי תא המטען ב-`TrunkStock`.
  - 0.4: לוח החשמל נמצא במרתף האמיתי (`loc_station_room_power_panel`), ראו "For the merge" ב-`docs/handoff/landmarks.md`.
  - כדור שפוגע ברכב אמיתי מזיק לו; אי אפשר לירות על רכב שיושבים בו אזרחים (`DrivableVehicle.carries_civilians()`).
- **station:** איחודים קטנים (`city_map_view.gd`, `district_life.gd`, `human_model.gd`, `new_game.gd`).
- **officers:** `traffic_manager.gd`, `traffic_light.gd`, `suspect.gd`, `data/radio/commands.json`. המוקד קורא עדיין רק את הפריסה
  של הרובע הדרומי; צריך לעבור ל-`CityLayout`.
- **stage אחרון:** `mini_map.gd`, `game_world.gd`. לסיים את `missions/stage/stage_combat.gd` (ה-commit האחרון, לא נבדק).

## 4. תקלות ידועות
1. `wip/station`: `test_player_actions::test_shout_reaches_only_within_radius` נכשל תמיד – הצעקה השנייה לא מורידה לברכיים.
2. `wip/stage`: `test_audio_voice_bank::test_shipped_voice_lines_are_complete` (חסרה שורת קול DLG_M01_MEIR_3 ואולי עוד) ו-
   `test_tablet_ui::test_map_markers_follow_the_game_state` (סימון היעד על המפה אחרי המעבר למסגרת החדשה).
3. `wip/officers` (`tests/play/play_officers.gd`): `call_bag_snatch` נתקע כשהשחקן אמור להחזיר את התיק; `unit_car_theft` ו-
   `unit_unit_needs_help` – היחידה לא חוזרת לסיור אחרי ההסעה; `play_squads_take_the_warehouses` – התגבורת לא כובשת את המחסן.
4. ביצועים, נמדד אחרי שלושת המיזוגים (חמישה מבטי רחוב ברובע הדרומי, רמה נמוכה, בלי ממשק): 228–378 draw calls, 199–279 אלף משולשים
   (`world/landmarks/test/world_shot.gd -- --quality=0`). עם הממשק עוד 16 עד 55. שני מבטים מעל 250 אלף משולשים.
5. שום דבר לא נבדק על Windows, על כרטיס גרפי אמיתי, עם שלט או באוזן. fps במחשב המשפחה לא ידוע.

## 5. מה נשאר, לפי שלב
- **שלב 1:** שלושת המיזוגים שנשארו, תיקון סעיף 4, בנייה של המשחק השלם ובדיקת רשימת הקבלה, מדריך למתחילים.
- **שלב 2:** 1.4–1.10, השוק הישן בפירוט (ציוני דרך ופנים), משימות צד של שתי השכונות, גיוס המרגלים.
- **שלב 3:** פרק 2 (10), אזור התעשייה בפירוט, משימות צד.
- **שלב 4:** פרק 3 (10), הנמל בפירוט, משימות צד.
- **שלב 5:** פרק 4 (10), מרכז העיר והגבעה בפירוט, משימות צד.
- **שלב 6:** פרק 5 (10), השוליים בפירוט, המטה הראשי במקומו, משימות צד.
- **שלב 7:** משימות רשת ושותפים, אתגרים, הישגים, אחרי הסוף, איזון, ביצועים, צליל, משחק שלם בבוט מההתחלה ועד הסוף.
- **בסוף:** `docs/CLAUDE_CODE_TODO.md` מחדש (מודלים אמיתיים, בדיקה וייצוא ב-Windows).

## 6. איך ממשיכים
1. `git fetch`, ענף הבנייה, ואז המיזוגים לפי סעיף 3, אחד אחד, כל אחד נבדק ונדחף.
2. גל שני במקביל: שש השכונות בפירוט (כל סוכן שכונה אחת) + מיני-משחקים.
3. גל שלישי: משימות, סוכן לכל פרק, לפי `docs/build/MISSIONS.md`; משימה גמורה כשהבוט מסיים אותה עם `helped 0 times`.
4. ליטוש, ואז משחק שלם.

בדיקות: `tools/ci/test_parallel.sh 6` (771 בדיקות; בדיקות הרכבות רצות בזמן אמיתי, לכן כמה דקות),
משימות: `godot --headless --fixed-fps 30 --path . -s res://tests/play/run_play.gd -- all`.

## 7. שאלות פתוחות לאח ולאלחנן
1. משכורת שבועית (כרגע) או יומית? 2. ירידת פשע לכל משימה: הצעה 5–12. 3. נעילת הטאבלט בנסיעה: כולו או רק המצלמות?
4. האטה ל-25% כשהטאבלט פתוח ברגל? 5. המאגר ציבורי: קובצי Mixamo נשארים בחוץ, או שהמאגר נהיה פרטי?
