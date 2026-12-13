# מה נשאר לקלוד קוד (במחשב Windows של אלחנן)

עודכן 13.12.2026. קראו קודם את `CLAUDE.md`, `docs/AGENT_BRIEF.md` ו-`docs/STATUS.md`.
המאגר: `a0527198150-del/brothers` (לשעבר brothers-game), ענף **`main`**. הענף `claude/project-thread-zviiuf` שמור ושווה ל-main.
כללי התוכן של CLAUDE.md §2 חלים על כל דבר כאן, במיוחד: דמויות של גברים ובנים בלבד.

## 0. אתר או הורדה חסומים
אם אתר, הורדה או GitHub חסומים ברשת שאלחנן מחובר אליה: לעצור, לכתוב לו איזה אתר (הכתובת המלאה)
ומה צריך ממנו, ולבקש ממנו לעבור לרשת אינטרנט אחרת ולהגיד כשהוא עבר. לא לחפש דרך עקיפה: לא אתר מראה,
לא העתק, לא שינוי סיומת, לא פרוקסי.

## 1. לבנות את קובץ המשחק ולהעלות אותו לגוגל דרייב של אלחנן [הוחלט, אלחנן: "להשאיר לקלוד קוד"]
הקובץ שנבנה בענן נמצא בתיקייה שלא נגישה מהמחשב שלו, ולכן בונים אותו מחדש מהמאגר. הבנייה מ-main
כוללת יותר מגרסת v0.1: את בדיקת החומרה של שלב 0 (בתפריט, "בדיקת חומרה") ואת חלקי שלב 1 שכבר נבנו
(עולם המשחק ברובע הדרומי, משימה 0.1, מוקד, טאבלט ומפה, קולות ומוזיקה). שם מוצע:
`TrumdorPolice_stage1_v0.2.zip`.

### 1.1 התקנת Godot 4.7.2 ותבניות הייצוא (רק מהמקור הרשמי)
- מקור: `https://github.com/godotengine/godot/releases/tag/4.7.2-stable` (או דף הארכיון ב-godotengine.org).
  להוריד שלושה קבצים: `Godot_v4.7.2-stable_win64.exe.zip`, `Godot_v4.7.2-stable_export_templates.tpz`,
  `SHA512-SUMS.txt`. גרסה אחרת לא מתאימה (CLAUDE.md §4).
- לבדוק כל קובץ מול `SHA512-SUMS.txt` ב-PowerShell:
  ```powershell
  Get-FileHash .\Godot_v4.7.2-stable_win64.exe.zip -Algorithm SHA512
  Get-FileHash .\Godot_v4.7.2-stable_export_templates.tpz -Algorithm SHA512
  ```
  אם ה-hash לא זהה לשורה בקובץ: לעצור ולהגיד לאלחנן.
- לפרוס את ה-zip לתיקייה קבועה, למשל `C:\Tools\Godot\`. בתוכו יש `Godot_v4.7.2-stable_win64.exe` ו-
  `Godot_v4.7.2-stable_win64_console.exe`. לבנייה משתמשים בגרסת ה-console (מדפיסה פלט לטרמינל).
- תבניות הייצוא: קובץ ה-tpz הוא zip. לפרוס את התיקייה `templates` שבתוכו אל
  `%APPDATA%\Godot\export_templates\4.7.2.stable\` (כך שהקבצים, למשל `windows_release_x86_64.exe`,
  יושבים ישירות שם). ב-PowerShell:
  ```powershell
  $dst = "$env:APPDATA\Godot\export_templates\4.7.2.stable"
  New-Item -ItemType Directory -Force $dst | Out-Null
  Copy-Item .\Godot_v4.7.2-stable_export_templates.tpz .\templates.zip
  Expand-Archive .\templates.zip -DestinationPath .\tpz -Force
  Copy-Item .\tpz\templates\* $dst -Force
  ```
- Python 3 צריך להיות מותקן (לבדוק `py --version` או `python --version`). לא מתקינים שום דבר אחר בלי לשאול.

### 1.2 בדיקות וייצוא (המקבילה ל-`tools/release/make_zip.sh`, ב-PowerShell)
מתיקיית המאגר. `$G` = הנתיב ל-Godot console:
```powershell
$G = "C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe"
& $G --headless --path . --import
& $G --headless --path . -s res://tests/run_tests.gd      # השורה האחרונה: "== N passed, 0 failed =="
py tools\content_check.py                                 # חייב: 0 finding(s)
py tools\merge_strings.py                                 # רק אם שונו קבצים ב-localization\parts
New-Item -ItemType Directory -Force build, dist | Out-Null
& $G --headless --path . --export-release "Windows Desktop" build\TrumdorPolice.exe
```
אם בדיקה נכשלת או ש-content_check מוצא משהו: לא לייצא, ולתקן או לדווח.
אריזה (exe + קרא_אותי + קובץ ה-bat), ו-sha256:
```powershell
$pkg = "build\pkg"
Remove-Item $pkg -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $pkg | Out-Null
Copy-Item build\TrumdorPolice.exe, tools\release\*.txt, tools\release\*.bat $pkg
Compress-Archive -Path "$pkg\*" -DestinationPath dist\TrumdorPolice_stage1_v0.2.zip -CompressionLevel Optimal -Force
Get-FileHash dist\TrumdorPolice_stage1_v0.2.zip -Algorithm SHA256
(Get-Item dist\TrumdorPolice_stage1_v0.2.zip).Length
```
- לרשום ב-`docs/STATUS.md` (סעיף Build): שם הקובץ, גודל בבייטים, sha256, ומאיזה commit נבנה.
- `build\` ו-`dist\` לא נכנסים ל-git (כבר ב-.gitignore).
- לפני ההעלאה: להפעיל את ה-exe פעם אחת במחשב הזה ולוודא שהתפריט הראשי עולה בעברית תקינה.

### 1.3 העלאה לדרייב
- כקובץ אחד שלם (לא לחלק, לא לשנות סיומת – CLAUDE.md §10), לתיקייה "משטרת טרומדוור" בדרייב שלו.
- לבדוק שהגודל בדרייב זהה לגודל המקומי, ולתת לו את הקישור.
- לא לשתף עם אף אחד אחר ולא לפתוח "כל מי שיש לו הקישור" בלי שהוא אומר.
- דרך ההעלאה: דף ההעלאה של drive.google.com בדפדפן שלו, כשהוא מחובר בעצמו (כלים שמגבילים גודל קובץ
  לא מתאימים, הקובץ גדול).

## 2. מודלים, טקסטורות ושמיים חופשיים (CC0) – הקפיצה הגדולה במראה
בענן אתרי הנכסים היו חסומים, ולכן הכל עכשיו מקוד. אם גם ברשת שלו אתר חסום – סעיף 0.
- להוריד רק CC0, לשמור את קובץ הרישיון ליד הנכס, ולהוסיף שורה ל-`CREDITS.md` לכל ערכה.
- כל הורדה לתיקייה חדשה וריקה, ולבדוק את התוכן לפני שמעתיקים למאגר.
- מוצע:
  - Kenney (kenney.nl): City Kit (Commercial) ו-City Kit (Roads), Car Kit (ניידת, מונית צהובה, סדאנים),
    Furniture Kit (פנים התחנה). דמויות של Kenney: **רק גברים ובנים** – למחוק מהמאגר כל דמות אחרת לפני
    commit, ולהריץ `py tools\content_check.py`.
  - Poly Haven (polyhaven.com): טקסטורות לבנים אדומות, אספלט (יבש ורטוב), בטון מדרכה, אבן; שמיים HDRI של
    לילה וערב (לבדוק שאין בהם שום דבר מלבד שמיים ועיר).
  - ambientCG (ambientcg.com): מתכת צבועה (מדרגות חירום), זכוכית מלוכלכת, טיח מתקלף.
- לחבר דרך הקוד הקיים: `world/generator/world_materials.gd` (חומרים), `building_kit.gd`,
  `vehicles/car_shape_builder.gd`, `vehicles/police_car_builder.gd` (הצבעים והסמל נשארים),
  `actors/common/human_mesh_builder.gd` (הדמויות מקוד כבר שופרו; להחליף רק אם הערכה באמת טובה יותר,
  ותמיד גברים ובנים בלבד).
- תקציב: טקסטורות 512 (1024 לציוני דרך), VRAM Compressed, draw calls עד 500 ברמה נמוכה, משולשים עד 250K.
  להריץ את הבדיקה האוטומטית אחרי כל ערכה ולרשום ב-STATUS.md.
- לייצר מחדש את הרובע: `& $G --headless --path . -s res://world/generator/district_build.gd`
  (לבדוק אחרי זה שהבדיקות עוברות ושמות קבצי ה-chunks לא השתנו).

## 3. לראות את רמת "גבוהה" (Forward+)
בענן אין כרטיס גרפי, אז אף אחד לא ראה אותה. במחשב עם כרטיס גרפי שתומך ב-Vulkan או D3D12: לבחור "גבוהה"
בהגדרות, להפעיל מחדש, לצלם את אותן זוויות כמו `docs/screenshots/look_regular_*.png` עם
`world/test/world_capture.gd` (`--quality`, `--label`), ולכוונן את הערכים ב-
`world/generator/world_environment_rig.gd` (SSR, SSAO, SDFGI, ערפל נפחי – כרגע ערכי התחלה בלבד).
אם המחשב הזה הוא בעצמו בעל גרפיקה משולבת ישנה, ייתכן ש"גבוהה" חוזרת לבד ל"רגילה" – לרשום את זה.

## 4. בדיקות על Windows (המשפחה, לא קלוד קוד)
דוח הבדיקה האוטומטית, דוח הקול (האם יש קול עברי ואיזו דרך עבדה; אחרי ההפעלה הראשונה לשלוח את
`%APPDATA%\TrumdorPolice\voice\done.txt` ו-`log.txt`), שלט Xbox, וזמן עלייה.
לפי התוצאות: לכייל את ברירות המחדל ב-`core/constants.gd` ואת `LampLightPool.FAKE_LAMPS`.

## 5. אופציונלי
- מוזיקה: כבר יש מוזיקה אינסטרומנטלית מקורית מסונתזת (`audio/music/`). אם מחליפים: רק כלי נגינה,
  בלי קולות, CC0 בלבד.
- GUT ו-Beehave (סעיף 4 ב-CLAUDE.md) לא נדרשים: יש מריץ בדיקות משלנו ועצי התנהגות משלנו (`core/bt/`).
