# מצב הפרויקט – משטרת טרומדוור

עודכן: 12.12.2026, על ידי סוכן הבסיס (foundation).
שלב נוכחי: **שלב 0 – בדיקת חומרה**. הבסיס מוכן, ושלושת הסוכנים הבאים יכולים להתחיל:
הרחוב והעולם; הניידת והשמע; התפריט, הבדיקה האוטומטית, מסך המצלמה ומסך הקול.
פירוט טכני מלא (שמות, מקשים, ערוצים, קבועים, ממשקים): `docs/handoff/foundation.md`.

## 1. מה נבנה
- `project.godot`: שם המשחק, Compatibility בכל הפלטפורמות, Jolt, חלון 1280×720 (canvas_items / expand),
  עברית (`he`) כשפה ראשית, כיוון ימין-לשמאל לכל הממשק, נתוני text server בייצוא, ארבעה פרמטרים
  גלובליים לשיידרים (`wetness`, `night_factor`, `rain_intensity`, `wind_strength`), שמות לשכבות
  הפיזיקה והרינדור, ו-11 autoloads.
- מבנה התיקיות של סעיף 5 ב-CLAUDE.md.
- 11 autoloads ב-`autoload/`:
  GameState (מפת מקשים מלאה, זיהוי מקלדת / שלט, רמת איכות וקנה מידה),
  TimeWeather (שעה של משחק = 2 דקות אמיתיות, לילה / יום, גשם, ערפל, כביש שנרטב ומתייבש),
  AudioDirector (11 ערוצים, פילטר קשר, הנמכת מוזיקה בזמן דיבור, ניגון WAV מהדיסק, חיבור ל-VoiceBank),
  UIManager (ערכת עיצוב, Heebo לממשק ו-Rubik לכותרות עם גופני גיבוי),
  ושבעה שלדים עם הסיגנלים של התוכנית: MissionManager, CrimeSystem, EconomySystem, RankSystem,
  RadioSystem, SaveSystem, CameraSystem.
- `core/constants.gd` (המספרים של שלב 0) ו-`core/input_bindings.gd` (73 פעולות, מקלדת ושלט Xbox).
- `localization/strings.csv` – 141 מחרוזות בעברית לשלב 0. כל סוכן כותב ל-`localization/parts/`,
  ו-`tools/merge_strings.py` מאחד.
- `tools/content_check.py` – בדיקת כללי התוכן של סעיף 2.
- תפריט זמני: `ui/menus/stage0_menu.tscn` (כותרת ושלושה כפתורים: נסיעה חופשית, בדיקה אוטומטית, יציאה).
- מסך בדיקת טקסט: `tests/smoke/hebrew_text_test.tscn`, וצילום שלו: `docs/screenshots/foundation_hebrew.png`.
- `export_presets.cfg` (Windows Desktop ו-Web), `icon.svg` (תג כסוף, כובע שוטר, אקדח ורובה באיקס),
  `.gitignore`, `CREDITS.md`, `CLAUDE.md`.

## 2. מה נבדק ואיך
- `godot --headless --path . --import` – בלי שגיאות ובלי אזהרות.
- `godot --headless --path . -s res://tests/run_tests.gd` – 36 בדיקות עברו: מקשים, עברית דרך tr(),
  קבועים, שעון ומזג אוויר, ערוצי שמע ו-WAV מהדיסק, גופנים וכיוון ימין-לשמאל, טעינת הסצנות.
- כל הסקריפטים נבדקו גם כשכל אזהרות GDScript (כולל unsafe_*) מוגדרות כשגיאות – נקי.
- התפריט רץ headless 120 פריימים בלי שגיאות.
- צילום מסך אמיתי (xvfb ו-llvmpipe): העברית מימין לשמאל, ספרות בתוך עברית ("רחוב 4 – בדיקה 123"),
  מקף, גרשיים וסוגריים – הכל נכון. גם התפריט צולם ונבדק.
- ייצוא: Windows – קובץ exe אחד של 109 MB (114,265,976 בתים) עם החבילה בפנים ופרטי גרסה;
  Web – 42.8 MB (wasm 39.5 MB, pck 4.8 MB). חבילת הייצוא הורצה headless: עברית, מקשים ו-11 ערוצים
  עובדים, ותיקיית הבדיקות לא נכנסה לחבילה.
- `python3 tools/content_check.py --self-test` (74 מקרים) ו-`python3 tools/content_check.py` – עוברים.

## 3. מה לא עובד או לא נבדק
- ה-exe לא הורץ על ווינדוס (אין ווינדוס במכונה), וגרסת ה-Web לא נפתחה בדפדפן.
- FXAA לא קיים ב-Compatibility ב-Godot 4.7.2 (המנוע מזהיר). ברמה גבוהה יש MSAA 2x; בנמוכה ובבינונית
  אין החלקת קצוות.
- הערכים של רמות בינוני וגבוה (צללים, טווח ראייה) הם הצעה. מכוונים אחרי הדוח מהמשפחה.
- עוד אין מסך רישיונות (Godot והגופנים). יתווסף בשלב מאוחר יותר.
- עוד אין צלילים. "קליק" ו"קשש" של הקשר יגיעו מסוכן השמע
  (`audio/radio/radio_open.wav`, `audio/radio/radio_close.wav`); הקוד כבר מחכה להם.

## 4. שאלות
- אין שאלות פתוחות כרגע.

## 5. הצעד הבא
- שלושה סוכנים במקביל:
  1. הרחוב של שלב 0: `world/test/stage0_street.tscn`.
  2. הניידת והשמע המסונתז.
  3. התפריט האמיתי, הבדיקה האוטומטית, מסך המצלמה ומסך הקול (VoiceBank ב-`tools/voice/voice_bank.gd`).
- אחר כך: איחוד המחרוזות מ-`localization/parts/`, בניית ה-exe של שלב 0 בתוך zip, ושליחה למשפחה.

## 6. build
- לא נוצר build למשפחה. היו רק ייצואי בדיקה ל-`/tmp/foundation/` (מחוץ למאגר).
