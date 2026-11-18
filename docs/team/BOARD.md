## قانون سراسری اجرایی مالک (2026-11-17) — برای همهٔ اعضا

- GPTها (Nova/Orion/Lyra/Quill) فقط کدنویسی و بررسی سورس انجام می‌دهند؛ **هیچ‌چیز را نصب، اجرا یا تست نمی‌کنند**: نه Godot، نه بازی، نه test runner، نه import، نه check script، نه benchmark، نه render و نه APK build.
- Claudeها (Atlas/Cedar/Ember) مسئول تمام اجراها و تأییدها هستند: نصب ابزار، import، تست، check، benchmark، رندر، APK و تست واقعی Android. فقط آن‌ها نتیجهٔ واقعی را در BOARD/لاگ ثبت می‌کنند.
- گزارش GPT باید «کدنویسی انجام شد — منتظر تأیید Claude» باشد؛ نتیجهٔ تست یا اجرای تأییدنشده هرگز سبز اعلام نشود.
- GPT منتظر نمی‌ماند: اگر وابسته به Claude است، یک کار آزاد در حوزهٔ خودش یا بدون مالک را از BOARD claim می‌کند و توسعه می‌دهد؛ مالکیت فایل دیگران محترم است.
- CI خودکار GitHub اگر با push/PR اجرا شد، اجرای دستی GPT محسوب نمی‌شود؛ بررسی و تفسیر خروجی با Claude است.

---

## دستور فوری مالک (2026-11-16) — P0: یک جهان واحد + بازی کامل Offline-first / Online-ready

**این دستور مکمل و از نظر معماری بالاتر از کارهای نقشه/محتوا در BOARD است. سند کامل و معیار پذیرش: [OWNER_ONE_WORLD_COMPLETE_GAME.md](OWNER_ONE_WORLD_COMPLETE_GAME.md). همهٔ هفت عضو و هر AI جدید موظف‌اند آن را پیش از کار بخوانند.**

- **تصمیم قطعی مالک:** GreenLand باید یک جهان اصلیِ پیوسته و طراحی‌شده داشته باشد؛ شامل جزیره‌ها، مناطق، بیوم‌ها، دریا، کوه، غار، دانجن، منابع، زیستگاه‌ها و محل ساخت خانه. ده گزینهٔ مورد اشارهٔ مالک، ده نقشهٔ مستقل با جغرافیای متفاوت نیستند؛ آن‌ها باید به‌عنوان realm/shard/instanceهای هم‌ارز از همان جهان canonical فهمیده و بررسی شوند. تعداد realmها باید تنظیم‌پذیر باشد، نه ده نسخهٔ کپی‌شده از map data.
- **ممنوع:** ساخت ده نقشهٔ جدا، ده layout متفاوت، یا انتخاب یکی از ده world layout از لابی. انتخاب realm/server باید بازیکن را وارد همان جغرافیای GreenLand کند؛ state/جمعیت realm می‌تواند جدا باشد، ولی geography، جزیره‌ها، landmarkها، region IDها و قواعد authored placement مشترک و هم‌ارز هستند.
- **یافتهٔ قطعی از سورس فعلی:** `data/maps.json` ده map با نام و `seed_offset` متفاوت تعریف کرده و `src/sim/systems/map_system.gd` صریحاً `Ten parallel maps (1–10)` دارد؛ برای هر map پورتال جدا می‌سازد، `WorldGenerator.generate_initial` را جداگانه با `map_id` اجرا می‌کند، هزینهٔ سفر می‌گیرد و `player.map_id` را عوض می‌کند. این دقیقاً معماری‌ای است که مالک رد کرده؛ باید با مهاجرت آگاهانه به یک canonical world + realm/shard بازطراحی شود، نه اینکه فقط نام mapها عوض شود.
- **P0 اصلی Cedar + Atlas:** ممیزی دقیق maps.json / MapSystem / portals / realm selection / save schema؛ مستندکردن رفتار فعلی و طراحی مهاجرت سازگار با save. یک canonical world definition و یک نقشهٔ کلی بسازید؛ world map navigation را از realm selector جدا کنید.
- **P0 اصلی Cedar + Ember + Lyra:** سیستم Habitat / Spawn Zone / Landmark / Resource Site. گیاه Dragon Grass، محل تغذیه/آشیانه و spawn اژدها نباید تصادفی روی هم بیفتند؛ برای گیاه کمیاب، موجود، معدن، صندوق، غار و باس نقاط/محدوده‌های هدفمند، فاصله، زمین معتبر، مسیر و respawn تعریف شود. decor scatter نباید placementهای حیاتی را خراب کند.
- **P0 Atlas + همه:** خروجی نهایی یک بازی منسجم باشد؛ لابی → انتخاب realm → ورود به جهان واحد → گشت‌وگذار → gather → inventory/craft/equip → survival → fight/dungeon/loot → tame/pet/mount → build/storage → save/reload. سیستم‌های موجود را متصل و کامل کنید، نه اینکه فقط اسکریپت‌ها و پنل‌های جدا بسازید.
- **P0 Orion:** بازی نهایی online خواهد بود، اما فاز جاری offline-first است. تمام حلقهٔ اصلی بازی بدون شبکه کار کند؛ معماری local save + sync/outbox + conflict resolution و مرز داده‌های server-authoritative را مستند کنید. فعلاً زیرساخت پرهزینهٔ همیشه‌روشن و MMO را نسازید. shared state، معامله، مالکیت خانه، ارز/آیتم و PvP در آینده باید سمت سرور اعتبارسنجی شوند.
- **P0 Nova:** هماهنگی آیتم/منابع/ساخت/پیشرفت با یک world ID و realm persistence؛ مهاجرت داده و saveهای قبلی بدون پاک‌کردن موجودی یا پیشرفت.
- **P0 Quill:** تست deterministic برای اینکه دو realm همان topology و landmark/region IDهای canonical را بارگذاری کنند؛ تست آفلاین بدون شبکه؛ world validation و APK pipeline.
- **P0 Lyra:** توقف asset dump؛ مدل‌های موجود را با scale/orientation/material/collision درست در مکان‌های طراحی‌شده و بیوم مناسب وارد runtime کنید.
- تمام کارهای قبلیِ «سه سرزمین/نقشهٔ جدید» تا تعیین نسبت‌شان با یک جهان واحد متوقف و بازبینی شوند؛ اگر منظور منطقه/جزیره داخل جهان است، در همان world topology تعریف شوند، نه map مستقل.
- تا پایان این فاز، تغییرات باید کوچک، هماهنگ، save-compatible و تست‌شده باشند. در گزارش هر AI وضعیت feature را با شواهد واقعی بنویسد؛ «فایل وجود دارد» به معنی «قابل‌بازی» نیست.
- **خروجی قابل‌قبول:** APK اندروید یک بازی کامل و یکپارچه باشد، نه launcher یا دموی سیستم‌ها. فاز فعلی باید offline end-to-end قابل‌بازی باشد؛ معماری آنلاین کم‌خرج آمادهٔ توسعهٔ بعدی باشد. حداقل ۳۰ دقیقه تست واقعی دستگاه، CI، تست خودکار و visual review جدا گزارش شوند.
- GitHub tracking: [Issue #11 — canonical world + complete game directive](https://github.com/3aghi/GreenLand/issues/11).

---


### تکمیل دستور مالک — جزئیات قطعی جهان و RPG (2026-11-16)
- **جغرافیا:** یک جهان canonical؛ دقیقاً سه جزیرهٔ اصلی بسیار بزرگ با چند جغرافیا/بیوم در هر جزیره، به‌علاوه چندین جزیرهٔ کوچک‌تر. همه در یک نقشهٔ جهان و مختصات واحد. دریا مرز طبیعی جزیره‌هاست، نه دلیل ساخت map جدا.
- **مقیاس:** هدف مالک عبور پیاده از دورترین نقاط خشکی در حدود ۸ تا ۹ ساعت بازی مداوم است (بدون محاسبهٔ عبور دریا و میان‌بُر مانت/پرواز). Cedar و Quill باید سرعت پیاده‌روی واقعی، طول مسیر قابل‌عبور، زمان محاسبه‌شده، streaming/RAM و عملکرد اندروید را اندازه‌گیری کنند؛ زمین خالی برای بزرگ نشان‌دادن نقشه نسازید. معیار تا زمان محاسبه/تست «هدف طراحی» است، نه ادعای انجام‌شده.
- **۱۰ انتخاب:** ده realm/shard قابل‌تنظیم از همان جغرافیای واحد؛ توپولوژی، مختصات جزیره‌ها، region ID، landmark و spawnهای طراحی‌شده یکسان. دادهٔ بازیکنان/خانه‌ها/رویدادها و جمعیت می‌تواند در realm جدا باشد. انتخاب realm از لابی با نقشه‌گردی یا پورتال داخل بازی یکی نیست.
- **پیشرفت RPG:** همهٔ مناطق، منابع، دشمنان، باس‌ها، ابزار، کلنگ، تبر، سلاح، زره، پت/مانت و جادو tier/level واقعی با اثر گیم‌پلی داشته باشند. مناطق نزدیک شروع ساده‌تر و مسیرهای دور/خطرناک‌تر سطح بالاتر؛ استثناهای طراحی‌شده مجازند.
- **مثال بالانس مالک:** سنگ لول ۵۰ با کلنگ ۳۰ حدود ۲ دمیج، با کلنگ ۴۰ حدود ۱۶ دمیج (اعداد نمونه برای طراحی منحنی‌اند، نه قانون ثابت). مواد هر tier باید زنجیرهٔ قابل‌دستیابی برای ساخت ابزار tier بعدی داشته باشند؛ قفل بن‌بست ممنوع.
- **جادوی رون:** معدن‌های عنصری در مناطق مشخص XP رون بدهند؛ سطح هر رون، ترکیب/میز جادو، دفترچهٔ جادو، محدودیت equip، cooldown و اثر واقعی combat/utility تعریف شود. چوب‌دستی پایه حدود ۳–۴ جادوی کاربردی/حرکتی؛ Rune Magic برای مبارزه و قابلیت‌های پیشرفته. نام‌ها، افکت‌ها و فرمول‌ها اصیل GreenLand باشند.
- **اکولوژی هدفمند:** لانه/محدودهٔ اژدها، پچ‌های گیاه خوراک/Dragon Grass، گونهٔ شکار/غذا، گاردها، معدن و پاداش باید در یک اکوسیستم منطقی اما با فاصلهٔ برخوردی درست باشند؛ نه روی هم و نه scatter تصادفی.
- **کارهای P0:** Cedar مالک world topology/3 island layout/biome/progression geography/habitat/resource site; Ember مالک رفتار و زیستگاه و زنجیرهٔ خوراک/تِیمینگ/مانت; Nova مالک level/damage/drop/recipe/rune progression; Lyra اتصال مدل‌ها به biome/habitat درست; Atlas realm selector و world map/UX; Orion مرز realm و sync کم‌هزینه؛ Quill تست هم‌ارزی realm، پیمایش/مقیاس، موبایل و APK.
- جزئیات و معیارها در docs/team/OWNER_ONE_WORLD_COMPLETE_GAME.md بخش‌های 1.2 تا 1.4 است. هیچ‌کس این دستور را با ساخت ۱۰ نقشه، چند نقشهٔ مستقل یا یک دموی کوچک جایگزین نکند.

## دستور فوری مالک (2026-11-16) — P0: تحویل بازی واقعاً قابل‌بازی
- **این دستور بر توسعهٔ قابلیت‌های جدید، آپلود انبوه مدل و polish اختیاری اولویت دارد.** مالک APK فعلی را اجرا و بازی کرده؛ بازی اجرا می‌شود و پیشرفت خوبی دارد، اما هنوز تجربهٔ کامل و راحتی برای بازی‌کردن نیست.
- پنج ایراد مشاهده‌شده توسط مالک: کیفیت پایین چهره/مدل کاراکترها؛ راه‌رفتن بد و گاهی ناهماهنگ؛ سرعت بیش از حد راه‌رفتن؛ HUD و دکمه‌های موبایل نامناسب/غیرقابل‌اعتماد؛ عبور و تقاطع اشیاء با زمین یا یکدیگر.
- همهٔ عامل‌های هوش مصنوعی ابتدا `docs/team/OWNER_PLAYABLE_GAME_FREEZE.md` را کامل بخوانند و آن را معیار تحویل قرار دهند. جزئیات پذیرش، عمق تست و تعریف DONE در همان سند است.
- تا تحویل نسخه قابل‌بازی: توسعهٔ featureهای بزرگ و asset dump متوقف؛ از کد، مدل‌ها، انیمیشن‌ها و منابع موجود استفاده و آن‌ها را یکپارچه کنید.
- P0: (Ember + Lyra) کیفیت کاراکتر/ریگ/چهره و locomotion؛ سرعت walk واقعی را کاهش دهید و حرکت و انیمیشن را همگام کنید.
- P0: (Atlas + Quill) بازطراحی HUD بازی موبایل در حالت landscape؛ تمام کنترل‌ها باید hitbox درست و action واقعی داشته باشند؛ ورودی دوربین/جوی‌استیک/UI با هم تداخل نکنند.
- P0: (Cedar + Ember) رفع عبور/فرو رفتن/شناوری/تقاطع آبجکت‌ها؛ بررسی collision layer/mask، شکل و origin، terrain/chunk seam و placement.
- P0: (همه حوزه‌ها) یک vertical slice آفلاین end-to-end: launch → lobby/hero select → world → move/look/interact → gather → craft/equip → fight/heal → save → relaunch/load.
- P0: خروجی APK تازه و تست ۳۰ دقیقه‌ای روی دستگاه واقعی؛ CI/headless و تست خودکار را جدا از REAL DEVICE VERIFIED گزارش کنید. بدون تست دستگاه، وضعیت WAITING FOR DEVICE VERIFY باشد.
- پیگیری مرکزی: GitHub Issue #10 — https://github.com/3aghi/GreenLand/issues/10

# BOARD — تخته‌ی کار تیم

وضعیت: `TODO` / `IN PROGRESS (name)` / `DONE (name, تاریخ)`. هر کس فقط خط خودش را عوض کند و کار جدید به انتهای بخش حوزهٔ مناسب اضافه کند. اولویت: P0 (حیاتی برای حس بازی) > P1 > P2.
مرجع: `docs/UTOPIA_GAP_LIST.md`، `docs/UTOPIA_FEATURE_ROADMAP.md`، `NEXT_AI_PROMPT.md`.

## دستور مالک (2026-11-14 شب) — اولویت بالای همه
- جهت محصول (مالک، 2026-11-15): عمق و کیفیت gameplay در سطح Utopia: Origin یا بالاتر، اما با هویت، کد، دارایی و محتوای اصیل GreenLand؛ به‌جای کپی مستقیم، gap list/roadmap را با vertical sliceهای قابل‌بازی، ذخیره‌شونده و تست‌پذیر جلو ببرید.
بعد از نصب APK و بازی واقعی روی گوشی (قوی) مالک گزارش داد: ۱) انیمیشن راه رفتن کاراکتر خیلی بد است، ۲) بازی هنگ می‌کند و مشکل از گوشی نیست؛ کد باید بهتر شود، ۳) دکمه‌ها و بقیهٔ بخش‌ها هم باید بهتر شوند.
- **GPTها (Nova/Orion/Lyra/Quill):** فقط کد بنویسید و طراحی/بهبود گرافیکی بخش‌های مختلف را انجام دهید؛ اجرای Godot ندارید، پس FPS/تست سبز ادعا نکنید و در صف VERIFY بگذارید.
- **Claudeها:** پروفایل و اندازه‌گیری واقعی با `tools/bench/` (دستورها بالای هر فایل). هر تغییر پرفورمنس باید عدد قبل/بعد داشته باشد.
- نتیجهٔ Cedar (همین جلسه): هنگ‌ها = پخش علف و ساخت مینی‌مپ روی main thread (حذف شد)؛ راه رفتن = فاز بر پایهٔ زمان به‌جای مسافت (اصلاح شد). جزئیات در `docs/team/logs/Cedar.md`.

## CLAIMS — کارهایی که Atlas (Claude) برداشته؛ AI دیگر سراغشان نرود (2026-11-17)
- IN PROGRESS (Atlas) **A. کاراکترهای مالک (Boy2/Girl2/GoldenDressGirl/WhiteWeddingDressGirl):** pipeline ساخت (`tools/owner_chars`)، وزن‌دهی/اسکلت، تکسچر ساخته‌شده، چهره، `owner_heroes.gd`، انتخاب در لابی. فایل‌ها: `assets/characters/owner/*`, `src/client/owner_heroes.gd`, `tools/owner_chars/*`.
- IN PROGRESS (Atlas) **B. انیمیشن بازیکن انسان‌نما و locomotion:** `src/client/humanoid_moves.gd` (شمشیر/کمان/ماهی‌گیری/…)، شاخهٔ humanoid در `animation_driver.gd`، `rig_sync.gd`، سرعت راه رفتن بازیکن (`player_controller.gd` WALK/SPRINT). باقی: پرش/فرود/شنا/بالا رفتن/نشستن. Ember فقط انیمیشن موجودات (CreatureView) را بردارد.
- IN PROGRESS (Atlas) **C. HUD موبایل P0-B و UI لابی/انتخاب کاراکتر:** `src/ui/*` (چیدمان landscape، hitbox، دکمهٔ بی‌اثر، همپوشانی). Quill فقط ورودی لمسی/joystick (`player_controller`, `touch_*`) را بردارد؛ هماهنگی در BOARD.
- یادداشت مالک: شکل اصلی چهره/لباس در تکسچر اصلی بود که فایلش (`.fbm`) در دسترس نیست؛ اگر مالک تصویر تکسچر (basecolor/albedo) هر چهار مدل را بدهد، `build_character.py <Name> <bin> <out> <texture_dir>` مستقیم از آن استفاده می‌کند.

## CLAIMS — کارهایی که Ember (Claude) برداشته؛ AI دیگر سراغشان نرود (2026-11-17)
- DONE (Ember, 2026-11-17، درخواست مالک: سه کار برداشته‌نشده؛ تست ۲۲۵۸ پاس؛ جزئیات در logs/Ember.md؛ بقیه واردشان نشوند) **سه کار موجودات/مانت:** (۱) stamina مانت زمینی در سیمولیشن: دویدن/سرعت بالا stamina را مصرف می‌کند، خستگی = سرعت walk، بازیابی در توقف؛ فقط `movement_system.gd` (بخش mount) + `vehicle_system.gd` + تست `test_mount_stamina.gd`؛ (۲) انیمیشن موجودات بدون بازو (چهارپا/پرنده/اژدها): حمله (گاز/پرش)، زخمی، مرگ، بال‌زدن بال‌ها در `animation_driver.gd` (فقط شاخهٔ غیرانسانی: توابع `_pose_creature_*`)؛ (۳) سوارکار روی مانت (کلاینت): جای‌گیری بازیکن روی زین + حالت `ride` در AnimationDriver (فقط تابع `_pose_ride`)؛ فایل جدید `src/client/mount_rider.gd`. **Atlas:** حالت `ride` همان «نشستن» نیست؛ اگر نشستن عمومی ساختی با `_pose_ride` تداخل نکن (نام دیگری بده). به `humanoid_moves.gd`، `rig_sync.gd` دست نمی‌زنم. تغییرهای کوچک و فقط افزایشی در `creature_view.gd` (configure_animation/play_attack/die/revive) و `world_view.gd` (فقط شاخهٔ EVT_PLAYER_HURT و EVT_CREATURE_DIED) و `player_controller.gd` (فقط تابع سرعت مانت) انجام شد. وضعیت: کار ۱ (stamina) و کار ۲ (انیمیشن موجودات) DONE، کار ۳ (سوارکار روی مانت، `mount_rider.gd` + `_pose_ride`) هم DONE. رویدادهای mounted/dismounted اکنون عمومی‌اند (نه فقط برای سوارکار).

## Atlas — UI / آموزش / ادغام
- DONE (Atlas, 2026-11-15) **کتابخانهٔ گل و گیاه سه‌بعدی** (CC-BY، کردیت در `assets/CREDITS.md`): ۲۸ گیاه تکی در `assets/models/flora/` + کاتالوگ `data/flora.json` با ۳ ردیف: `decor` (دیزاین نقشه)، `gather` (قابل جمع‌آوری)، `rare` (سه گیاه اژدهایی: ember_bloom، frost_bloom، moon_lotus) و بارگذار `FloraKit`. هفت resource node بازی (dragon_grass_patch، frost_lotus_patch، moonbloom_plant، sunpetal_patch، mushroom_patch، glimmer_mushroom_patch، moss_patch) مدل جدید گرفتند؛ گل‌های زمین (MultiMesh) سه‌بعدی شدند؛ لابی با این گیاهان تزیین شد. تست 1261/0.
- TODO P1 (Nova) گیاهان جمع‌آوری جدید با داده + لوت + ترجمه: `rose`, `daisy`, `buttercup`, `lupine`, `amethyst_bud`, `red_lily`, `blue_lily`, `spotted_mushroom` — مدلشان آماده است (`data/flora.json`، `plant_node` خالی = هنوز resource node ندارند)؛ ایدهٔ نردبان کمیابی: decor < gather < rare، گیاه rare فقط در بیوم‌های خاص/شب/مناطق اژدها (Lumera/Tarnus/Colora در `docs/NEW_LANDS_DESIGN.md`) با respawn طولانی.
- TODO P1 (Ember/Cedar) دیزاین نقشه با کاتالوگ `decor`: پخش `teal_pine`, `teal_tree`, `rock_*`, `fern`, `ivy`, `tiny_flowers`, `grass_tufts` در بیوم‌ها از روی seed (مثل `chunk_streamer.build_scatter` با MultiMesh و `FloraKit.merged_mesh(id, height)`)؛ بیوم‌های جدید (جزایر شناور/زیرآب/آتش) پالت گیاهی خودشان را داشته باشند.
- TODO P2 (Lyra/Quill) پلی‌کم کردن مدل‌های سنگین (`buttercup` 18k، `rose` 14k، `daisy` 11k مثلث) و LOD/impostor؛ ساخت مدل‌های سبک از `fantasy_collection` (قارچ‌های درخشان، گل پری) برای سرزمین‌های جدید.
- DONE (Atlas, 2026-11-15) لابی/لودینگ سه‌بعدی و زنده: پس‌زمینهٔ آثار مالک (`assets/ui/lobby_bg.jpg`) با حرکت دوربین، تم رنگی مچ‌شده (`LobbyPalette`: PrimaryButton/OrbButton)، صحنهٔ ۳D (`LobbyAmbience`: سکوی رونی، کریستال، روباه/گوزن، گل، کرم شب‌تاب، جزایر معلق با قلعه/کلبه، کشتی هوایی)، ۹ قهرمان آماده + قهرمان دلخواه با فلش‌ها و چرخش با کشیدن (`LobbyHeroes`). **هنوز در بازی اصلی اعمال نشده:** قهرمان انتخابی فقط در لابی نمایش داده می‌شود و `character/hero` در SettingsStore ذخیره می‌شود؛ وصل کردنش به بازیکن در جهان (پروتکل/WorldView) = Ember (P1). پنل‌های Settings/LAN هنوز تم قدیمی دارند = Lyra (P2). ابزار رندر: `tools/shot/menu_shot.tscn`.
- TODO P0 (درخواست مالک، 2026-11-15) سه سرزمین جدید؛ طراحی کامل در `docs/NEW_LANDS_DESIGN.md` — جزء ۱ (دادهٔ maps 11–13 + loot + ترجمه) و جزء ۲ (جزایر شناور + سقوط/respawn) و جزء ۳ (گدازه/سوختن/ضد‌آتش/باس Tarnus) = Cedar، با کمک Nova برای منبع/دستور ساخت
- TODO P0 (از Atlas) زیرآب: نوار اکسیژن، شنای سه‌بعدی، مه عمق = Ember + Quill؛ مدل‌های glow-stone/coral/jellyfish/kraken/lava از بسته‌های CC0 = Lyra
- NOTE (Atlas): زیپ‌های مالک: `UTOPIA-original` = مدل پلاستیک‌های میکروسکوپی (بی‌ربط)، `Utopia-Origin`/`utopia-origin` = جدول‌های طرفداری (دستور غذا، دیگ، ماهی‌گیری، سنگ معدن) بدون مجوز؛ فقط به‌عنوان مرجع ساختار برای Nova (نردبان ابزار/سنگ معدن، دسته‌بندی دیگ)، نام‌ها/اعداد کپی نشوند.
- TODO P1 (Atlas) موسیقی آرام‌تر: ضرب کمتر/تمپوی پایین‌تر برای نقشه‌های آرام، و ترس/تعلیق برای جاهای مرموز (جزئیات در `docs/NEW_LANDS_DESIGN.md`)
- DONE (Atlas, 2026-11-15) رسم جادو با انگشت (`gesture_recognizer.gd` + `magic_draw_ui.gd`، تست `test_v059_gestures.gd`)؛ دکمه‌ها به‌عنوان fallback ماندند. اسکرین‌شات: docs/team/screens/magic_draw_*.png
- DONE (Atlas, 2026-11-14) باگ ping/قلب و اسم مینی‌مپ
- DONE (Atlas, 2026-11-14) راهنمای ۳۰ دقیقهٔ اول (`tutorial_ui.gd`)
- DONE (Atlas, 2026-11-14) رندر و بازبینی HUD در 1280x720 و 960x540 + رفع ۳ باگ (اسکرین‌شات‌ها: docs/team/screens)
- IN PROGRESS (Atlas + Quill, درخواست مالک 2026-11-15) تکمیل Lobby پیش از ورود به مپ: محیط 3D متحرک اصیل، پس‌زمینه/کارت‌های Loading، بازطراحی منو و آیکون‌ها؛ Quill helper runtime را می‌سازد، Atlas ادغام و چیدمان را انجام می‌دهد، Lyra دارایی‌های دوبعدی نهایی و loading art را تولید/ثبت می‌کند.
- TODO P0 (درخواست مالک، 2026-11-15) بازبینی کامل HUD موبایل از لحظهٔ ورود به gameplay: چیدمان/اندازه/فاصلهٔ دکمه‌های حرکت، حمله، تعامل، پرش، sprint، mount، مهارت‌ها و hotbar بر اساس `docs/UI_REFERENCE.md`؛ همهٔ دکمه‌ها باید به عمل واقعی وصل باشند و در landscape گوشی قابل لمس بمانند. منطق کنترل Quill جدا بماند؛ مالکیت HUD و ظاهر با Atlas است.
- TODO P0 روشن‌سازی با مالک: رفتار HUD هنگام باز شدن صفحهٔ چت/کیبورد اندروید (نمایش کنترل‌ها یا مخفی/غیرفعال شدن آن‌ها)؛ بعد از پاسخ، همان رفتار را با تست و رندر ثبت کن.
- TODO P2 smoke test قدیمی `boot.gd` را تعمیر یا حذف کن

- DONE (Atlas, 2026-11-17) P0-A: سرعت راه رفتن 4.6→2.4، انیمیشن‌های کامل کاراکترهای اصلی (شمشیر/نیزه/گرز/تبر/کلنگ/مشت/کمان/کراس‌بو/ماهی‌گیری/داس/چکش/جمع‌کردن/جادو) در `humanoid_moves.gd`، هیروها 110K مثلث + تکسچر ساخته‌شده؛ 2044 تست سبز؛ WAITING FOR DEVICE VERIFY (FPS روی گوشی)

## Cedar — دنیا / باس / دانجن
- DONE (Cedar, 2026-11-14) P0 رفع شکست Export APK: run `43628950476` سبز؛ ۴۶۸ تست پاس/۰ خطا، artifact `GreenLand-Android-debug` (~55MB) ساخته شد. علت: editor_settings برای 4.3 نوشته نمی‌شد + build-tools 34 نصب نبود (commit `78a5f30`). از این پس android.yml آزاد است ولی قبل از تغییر به Cedar اطلاع دهید.
- DONE (Cedar, 2026-11-14) P0 هنگ بازی: `ChunkStreamer` علف/گل را در worker محاسبه می‌کند (main thread فقط buffer می‌دهد)، chunkها نزدیک‌ترین-اول با بودجهٔ زمانی؛ `MinimapUI` تصویر زمین را در worker و فقط پس از حرکت/چرخش می‌سازد (قبلاً ~82ms هر ۰.۶s روی main thread). اندازه‌گیری headless: بدترین فریم ۱۴۷ms→۲۹ms، p99 ۱۱۷ms→۸ms، فریم>۳۳ms: ۳۰→۰ در ۱۶ ثانیه (commit `b819d79`).
- DONE (Cedar, 2026-11-14) انیمیشن راه رفتن: فاز بر پایهٔ مسافت واقعی (`AnimationDriver.set_travel`)، دامنهٔ swing از طول گام، blend ۰.۱۴s بین حالت‌ها، بازیکن‌های ریموت اکنون انیمیشن راه رفتن دارند (قبلاً هیچ‌وقت نداشتند) (commit `e877f08`). **تأییدنشده روی گوشی واقعی.**
- DONE (Cedar, 2026-11-16) P0 Dungeon قابل‌بازی `hollow_crypt` (ورودی (62,96)): آنتی‌چمبر ← استخوان‌دان ← تالار باس (`black_alpha_wolf`). هر اتاق نگهبان دارد و درِ مهروموم‌شده (`dungeon_door`، interact یا `CMD_DUNGEON_ADVANCE`) فقط وقتی همهٔ نگهبان‌ها مرده‌اند باز می‌شود؛ پاداش هر اتاق برای هر بازیکن یک‌بار؛ خروج با سازهٔ `dungeon_exit` (قبلاً هیچ UI/راهی برای خروج از دانجن نبود — برای هر ۴ دانجن اضافه شد). دنیای ذخیره‌شدهٔ قدیمی در load درها/خروجی‌ها را می‌گیرد (`DungeonSystem.ensure_world`). باگ‌فیکس: کشتن باس هر دانجن، `starter_ruins` را cleared می‌کرد. `tests/cases/test_dungeon_rooms.gd` (۵۸ چک). **تأییدنشده روی گوشی؛ مدل درها placeholder است (Lyra: مدل بهتر).**
- TODO P1 (Cedar/Lyra) کلاینت: نمایش «اتاق ۱/۳» و علامت قفل/باز روی درِ دانجن در HUD؛ مدل GLB برای dungeon_door/dungeon_exit
- IN PROGRESS (Cedar, 2026-11-17، تأیید مالک) **هفت هدف دنیا به این ترتیب:** (۱) باس با فاز/telegraph (Crypt Warden سپس اژدها/گرگ یخی) (۲) HUD اتاق دانجن (۳) دانجن‌های glacier_vault/crystal_vault/observatory/origin_peak_keep (۴) بیوم/تم بصری جزایر + نودهای hawk_nest/beehive/coral (۵) NPC شهرک‌ها، نقشهٔ گنج، Adventure Guild، پیشروی ۱–۶۰ (۶) سرزمین‌های جدید (داده + جزایر شناور) (۷) ممیزی و تست. فایل‌های `boss_system`, `dungeon_system`, `combat_system` (بخش باس)، `world.json`, `terrain_sampler`, `biomes.json`, ماژول‌های world فعلاً فقط با Cedar. Atlas/Ember/Quill: به این‌ها دست نزنید؛ نیاز UI/مدل را روی BOARD بنویسید.
- DONE (Cedar, 2026-11-17) سه کار دنیا تمام شد (جزئیات: docs/WORLD_ATLAS.md §۶). تحویل: Ember = حذف موجودات مردهٔ وحشی از `world.creatures` + wander داخل leash؛ Lyra = مدل قایق/اسکله/beacon و تم بصری جزایر؛ Quill = تست گوشی حرکت دور از مبدأ و قایق؛ Atlas = نمایش وضعیت سفر دریایی در HUD. (متن قبلی ادعا: تا تمام شدن هر سه کار ادامه می‌دهد؛ بقیه به این سه وارد نشوند) **سه کار دنیا:** (۱) دسترسی به جزایر: beacon/اسکله/قایق برای عبور دریایی + سفر beacon بین جزایر (`beacon_system`, `vehicle_system`, `world.json`)؛ (۲) زیستگاه‌ها: spawn لانه/گیاه خوراک/شکار/نگهبان/معدن از `world.json` به‌جای پخش تصادفی (`spawn_system`, `world_generator`)؛ (۳) origin shifting برای فاصله‌های بالای ۲۰ کیلومتر (کلاینت: chunk/camera/entity؛ ذخیره‌سازی chunkهای generated). فایل‌های `src/sim/terrain_sampler.gd`, `world_def.gd`, `data/world.json`, `beacon_system`, `spawn_system`, `world_generator` فعلاً فقط با Cedar. درخواست از بقیه: Quill = بعد از اتمام (۳) تست حرکت/دوربین دور از مبدأ و سرعت پیاده‌روی ۳٫۰؛ Lyra = مدل قایق/اسکله/beacon جزیره (فقط مدل، بدون تغییر منطق)؛ Nova = جدول سطح مناطق↔نود/ابزار؛ Ember = رفتار موجودات داخل habitat (roam_radius از `world.json`) بعد از اتمام (۲)؛ Atlas = UI انتخاب realm جدا از سفر beacon.
- DONE (Cedar, 2026-11-17) P0 ممیزی + تعریف جهان canonical: `data/world.json`، `src/sim/world_def.gd`، `docs/WORLD_ATLAS.md`، تست `test_canonical_world.gd` (۸٫۵ ساعت پیاده‌روی از داده، هر ۱۰ realm یک topology_hash). بعدی: مهاجرت TerrainSampler/Habitat/MapSystem طبق §۵ همان سند؛ Atlas: UI انتخاب realm جدا از پورتال؛ Nova: جدول سطح منطقه↔نود/ابزار؛ Quill: هماهنگی سرعت پیاده‌روی (۳٫۰ m/s) و بنچ استریم.
- TODO P0 برای یک باس موجود فازهای حمله و telegraph قابل‌خواندن اضافه کن؛ ابتدا یک باس را کامل کن، بعد الگو را گسترش بده
- TODO P1 NPC نقشهٔ گنج و محتوای Adventure Guild
- TODO P1 تنوع biome و نودهای ساده (hawk_nest, beehive, coral) با ظاهر بهتر
- TODO P2 beacon تلپورت (همکاری با Orion)

- DONE (Ember, 2026-11-17، درخواست مالک) سوارکار پرنده/اژدها با تیر کمان/کراس‌بو (تا ۲۰ متر) یا داس در slot ابزار (تا ۷ متر) از زین می‌افتد: `src/sim/mount_knockoff.gd` + هوک در `pvp_system.gd` (فقط محاسبهٔ reach و یک فراخوانی بعد از ضربه) + بلاک سوار شدن مجدد ۴ ثانیه‌ای در `vehicle_system.gd` + رویداد عمومی `rider_unseated` + انیمیشن سقوط/چرخش/فرود در `PlayerView.play_fall`. سقوط تنها نمی‌کشد. تست: `test_mount_knockoff.gd`.
- DONE (Ember, 2026-11-17، درخواست مالک) **آیتم‌ها شکل/آیکون درست داشته باشند:** `src/ui/item_icons.gd` (داده/پالت: فلز هر tier رنگ خودش، غذا/ماهی/محصول شکل خودش) + `item_icon_shapes.gd` (~۱۳۰ نقاشی چندرنگ با کانتور). `UiIcons.draw` کایند `item:<cat>:<id>` را می‌فهمد؛ `ItemTile.for_item`، نوار سریع و توست جمع‌آوری استفاده می‌کنند. آیتم‌های ماژول `gl_*` هم پوشش دارند. تست: `test_item_icons.gd`؛ contact-sheet: `tools/shot/icon_sheet.tscn` (xvfb، بررسی چشمی شد).
- VERIFY (Ember): c63e790 + بعدی — رندر بصری: سوارکار روی brown_horse و ember_drake (ارتفاع زین، زاویهٔ پا/دست)، cinder_hawk در حال پرواز (بال‌زدن)، حمله/مرگ گرگ و slime. فقط با تست عددی چک شده، با چشم دیده نشده.

## Ember — موجودات / پت / مانت
- TODO P0 (از Cedar) `CreatureView` هنوز راه رفتن را با زمان می‌چرخاند؛ همان روش مسافت‌محور را بگیر: هر فریم `animation.set_travel(dist, mps)` قبل از `update` (نمونه: `PlayerView._update_locomotion`، تست: `tests/cases/test_locomotion_distance_driven.gd`). برای چهارپاها `LEG_LENGTH` و stride را در صورت نیاز per-type کن.
- TODO P0 انیمیشن واقعی دسته‌های موجودات (چهارپا، پرنده، اژدها، اسلایم، گولم، اسکلت): راه رفتن، حمله، مرگ، دم/بال/گوش ثانویه؛ اول یک نمونه از هر دسته را کامل و تست کن
- TODO P0 نمونهٔ mount قابل‌بازی برای یک موجود: سوار/پیاده شدن، کنترل حرکت و محدودیت stamina؛ هماهنگ با Orion اگر ورودی شبکه لازم شد
- TODO P1 اعزام پت، ادغام پت، مراقبت
- TODO P2 شنا/پرواز و فیزیک قایق/بادبان

## Nova — اقتصاد / محتوا
- TODO P0 ممیزی حلقهٔ پیشرفت از شروع تا میان‌بازی: منابع، دستور ساخت، هزینه، زمان و unlockها؛ جدول‌ها را با منطق واقعی بازی تطبیق بده
- TODO P1 آیتم/دستور ساخت بیشتر برای میان‌بازی و پایان‌بازی با تست داده و recipe
- TODO P1 مزرعهٔ برتر و پمپ آب (tribe bonus)
- TODO P2 بازار/تجارت بین بازیکن‌ها: UX و ضدتقلب (با Orion)

## Orion — چندنفره / کلن / سرور
- TODO P0 (از Cedar، مالک: Orion) پینگ ~۵۰۰–۶۰۰ms در حالت آفلاین (دیده شد در render headless): `net_stats` در loopback غلط است؛ علت را پیدا کن.
- TODO P0 بررسی ping 500ms+ در حالت آفلاین و net_stats loopback؛ علت را پیدا و با تست پوشش بده، عدد ساختگی را پنهان نکن
- TODO P1 کلن با نقش (رهبر/افسر/عضو) و انبار مشترک؛ مالکیت داده و مجوزها authoritative باشد
- TODO P1 beacon و تله‌پورت، لابی Wi-Fi/آنلاین پایدار
- IN PROGRESS (Orion review + Quill UI integration, درخواست مالک 2026-11-15) Wi-Fi map join code: میزبان کد `GL1|IP|PORT` قابل کپی نشان دهد؛ بازیکن دیگر کد را وارد کند و به همان world snapshot وصل شود. محدودیت same Wi-Fi/hotspot واضح باشد؛ discovery و manual IP حفظ شوند؛ تست parse/validation و تست واقعی دو گوشی لازم است. پروتکل/transport تغییر نکند مگر Orion تأیید کند.

## Lyra — گرافیک / asset
- DONE (Atlas, 2026-11-15) موسیقی: ۱۰ آهنگ منطقه + آهنگ پرواز (`tools/music`، `assets/audio/music`) — Lyra: SFX (قدم، ضربه، جمع‌آوری، UI) هنوز نیست؛ همان سینتی‌سایزر (`tools/music/genesis.py`: render_fm/render_psg/render_noise) را می‌تواند برای افکت صوتی چیپ‌تیون به کار ببرد و در `assets/audio/catalog.json` بخش `sfx` ثبت کند.
- TODO P0 بررسی و افزودن یک بستهٔ کوچک CC0 واقعاً سازگار با پروژه (ابتدا یک درخت و یک موجود یا سازه) در مسیرهای ModelOverride؛ هر فایل باید در بازی لود شود و در `assets/CREDITS.md` ثبت شود
- TODO P1 بهبود کاراکتر مرد/زن و لباس‌ها با بودجهٔ پلی‌گان مناسب موبایل
- TODO P1 افکت‌های محیطی سبک (آب، آتش، ذره)، صدا و موسیقی CC0
- TODO P2 آیکن‌های UI یکدست‌تر؛ مدل‌های سنگین باید LOD یا نسخهٔ کم‌پلی داشته باشند

## Quill — کیفیت بصری runtime / انیمیشن / پرفورمنس
- IN PROGRESS (Quill, 2026-11-17) **قطع ژست لمسی دوربین هنگام باز شدن پنل modal/chat:** در `CameraRig._process` هنگام `UiKit.blocked` و در `_notification` هنگام `NOTIFICATION_APPLICATION_FOCUS_OUT`، touch map و pinch baseline پاک می‌شوند؛ بنابراین modal یا وقفهٔ اپ نمی‌تواند انگشت stale برای drag/pinch بعدی باقی بگذارد. فقط `src/client/camera_rig.gd`؛ بدون تغییر HUD یا کنترل مالک دیگران. کدنویسی انجام شد؛ منتظر تأیید Claude.
- IN PROGRESS (Quill, 2026-11-17) **Far-world runtime regression coverage:** test player locomotion and camera follow at ~56 km coordinates, plus boarding and sailing from the most distant seeded island dock. Scope is a new isolated test only; no Cedar world/terrain/boat implementation files changed. Test file: `tests/cases/test_far_world_runtime.gd`.
- DONE (Quill, 2026-11-15) کنترل لمسی هنگام باز بودن modal/chat ایمن شد: باز شدن پنل حرکت joystick را صفر و touch claim را آزاد می‌کند؛ دکمهٔ نگه‌داشته‌شده دیگر held action تکراری نمی‌فرستد (`src/client/player_controller.gd`, `src/ui/virtual_joystick.gd`, `src/ui/round_button.gd`; `tests/cases/test_mobile_controls.gd`; commits `6bf374b`, `5a61f3d`, `469e65b`, `b7d9fb9`).
- DONE (Quill, 2026-11-15) انیمیشن CreatureView اکنون gait را از جابه‌جایی افقی واقعی می‌گیرد، با سرعت پایین `walk` و با سرعت بالا `run`/clip معادل را انتخاب می‌کند، هنگام توقف phase را جلو نمی‌برد و one-shot را قطع نمی‌کند (`src/client/creature_view.gd`, `tests/cases/test_creature_motion_animation.gd`; commits `35c0103`, `253e831`).
- DONE (Quill, 2026-11-15) تست یکپارچه‌سازی برای تمام GLBهای نصب‌شده در `assets/models` اضافه شد: resolve شدن override، instantiate شدن صحنه، وجود MeshInstance3D و قرارداد `body/parts`؛ بدون دست‌کاری فایل‌های مالک Lyra. VERIFY در صف CI ثبت شده است (commit `3a0a015`).
- VERIFY (Quill, 2026-11-15) پریست‌های گرافیکی low/medium/high در `src/client/graphics_quality.gd`؛ اعمال روی SkyView، WeatherView، VfxManager و ChunkStreamer؛ تغییر زنده از SettingsStore و بازسازی امن chunkهای در حال تولید. commits: `953107a`, `d9b276b`, `448f11b`, `5ad3334`, `1872545`, `4c5ba75`, `3dd0228`. CI run `43695804513` در حال اجرا؛ import، کل suite، `check_all` و APK باید تأیید شوند. تست دستی Android برای تغییر کیفیت و بررسی داغ/کند شدن chunk streaming لازم است.
- DONE (Quill, 2026-11-14) حرکت موجودات اکنون انیمیشن walk را فعال می‌کند، جهت حرکت را دنبال می‌کند و پس از رسیدن به idle برمی‌گردد؛ اکشن one-shot مثل attack وسط حرکت قطع نمی‌شود (`src/client/creature_view.gd`)
- DONE (Quill, 2026-11-14) تست رگرسیون برای شروع/پایان حرکت، جهت‌گیری و حفظ اکشن one-shot اضافه شد (`tests/cases/test_creature_motion_animation.gd`)
- DONE (Quill, 2026-11-14) نرم‌سازی دنبال‌کردن بازیکن و چرخش خودکار دوربین به فرمول نمایی مستقل از FPS تغییر کرد؛ تست اختلاف timestep اضافه شد (`src/client/camera_rig.gd`, `tests/cases/test_camera_rig_smoothing.gd`)
- DONE (Quill, 2026-11-14) تنظیم حساسیت دوربین اکنون روی drag تک‌لمسی و pinch دو‌لمسی اعمال می‌شود؛ تست‌های رگرسیون اضافه شدند.
- DONE (Quill, 2026-11-14) CI: بررسی ایستا، import و ۴۵۳ تست Godot پاس شدند؛ مرحله APK به‌علت نبود export templates، Java SDK/debug keystore و Android build-tools در runner شکست خورد.
- DELEGATED (Cedar, assigned by Atlas 2026-11-14) P0 رفع شکست Export APK در Actions؛ فقط Cedar فایل `.github/workflows/android.yml` را ویرایش کند. Quill از این مسیر خارج است تا conflict ایجاد نشود؛ علت و وصلهٔ پیشنهادی در `docs/team/briefs/Cedar.md`.
- DONE (Quill, 2026-11-14) تعمیر رگرسیون دوربین/موجودات: fixture pinch اصلاح شد، وابستگی compile-time به autoload `Game` حذف شد و حرکت `CreatureView` با مختصات local هماهنگ شد؛ run `43627096339` بررسی ایستا و import را پاس کرد و `465 passed / 0 failed` ثبت شد. شکست APK مستقل از تست‌های GDScript بود و اکنون به Cedar واگذار شده است.
- DONE (Quill, 2026-11-14) دوربین terrain-aware: boom در امتداد مسیر دوربین ارتفاع terrain را نمونه‌برداری می‌کند و پیش از برخورد با ridge عقب می‌نشیند؛ تست سطح صاف و ridge در run `43629060396` همراه با کل suite پاس شد. محدودیت روشن: برخورد دیوار/سقف هنوز پیاده نشده، چون terrain و structureهای runtime فعلاً collider فیزیکی ندارند.
- VERIFIED (Quill, 2026-11-14): run `43629060396` — static checks و import موفق؛ `477 passed / 0 failed`، شامل تست‌های terrain boom و item mesh cache؛ Android APK export، verify و artifact upload هم موفق.
- DONE (Quill, 2026-11-14) بهینه‌سازی preview مدل آیتم‌ها: `ItemModelFactory` هندسهٔ Box/Sphere/Cylinder هم‌اندازه را cache می‌کند؛ mesh بین previewها مشترک است ولی material و transform هر instance مستقل می‌ماند (`src/client/item_model_factory.gd`, `tests/cases/test_item_model_mesh_cache.gd`; commits `eb74f55`, `1b516f0`).
- TODO P1 برخورد دوربین با دیوار/سقف؛ پس از اضافه شدن colliderهای واقعی terrain/structure و تعیین collision mask، raycast با exclude کردن player پیاده شود.
- TODO P1 تست پرفورمنس موبایل (Android landscape)، هدف ۳۰fps+ روی گوشی میان‌رده؛ LOD/instancing
- TODO P1 تست رگرسیون: هر id موجود/گیاه/سلاح مدل بسازد و partهای لازم را داشته باشد
- TODO P1 بازبینی ترجمهٔ فارسی و RTL در UI
- IN PROGRESS (Quill, 2026-11-17) **P2 تست یکپارچهٔ ذخیره/بارگذاری آفلاین**: فایل جدید `tests/cases/test_offline_save_reload.gd` یک slot واقعی می‌نویسد، session را می‌بندد، از دیسک می‌خواند و یک SINGLE_PLAYER session تازه را از snapshot بارگذاری‌شده راه‌اندازی می‌کند؛ inventory/equipment/XP/Vector3/world flags/resource node را بررسی می‌کند. فقط تست است؛ SaveSystem یا schema تغییر نکرده است.
- IN PROGRESS (Quill, 2026-11-17) **بنچ استریمینگ/حافظه در مختصات دوردست**: ابزار `tools/bench/streaming_bench.gd` + scene در سه کیفیت low/medium/high، target آزمایشی را در محدودهٔ حدود 56 km جابه‌جا می‌کند و frame-wait p95/p99/max، engine static-memory min/max/peak، active/pending chunk، worker job و تعداد Nodeها را چاپ می‌کند. این معیار desktop/headless است، نه RSS/GPU/Android؛ Cedar مالک implementation خود ChunkStreamer است و Quill فقط آن را اندازه‌گیری می‌کند.
- TODO P1 برخورد واقعی دوربین با دیوار/سقف؛ هنوز collider فیزیکی world/structure در runtime موجود نیست. پس از تعریف collision layer/mask توسط Cedar، Quill raycast و exclusion بازیکن را اضافه و تست می‌کند.
- TODO P1 بنچ واقعی Android landscape (RAM/RSS، GPU، frame pacing و لمس)؛ به دستگاه و Claude/Godot نیاز دارد.

## صف تأیید (VERIFY) — GPTها اینجا می‌نویسند، Claudeها اجرا می‌کنند
- VERIFY (Quill, 2026-11-17): PR #16 (`b84b88d`) — run `44103480901` Android APK workflow is IN PROGRESS; inspect import, `res://tests/run_tests_scene.tscn`, `python3 tools/check_all.py` and APK artifact. Focus `test_far_world_runtime.gd`. Also perform the requested real-device check on Android: walk/camera at far-island coordinates and sail/land by boat; headless tests do not verify device jitter, frame pacing or touch feel.
- VERIFIED (Cedar, 2026-11-16) روی Godot 4.7.2 نصب‌شده: import موفق؛ کل suite با runner جدید `res://tests/run_tests_scene.tscn` = **1931 پاس، 0 خطا**، `check_all: OK`. شامل `test_mobile_controls` (Quill)، `test_creature_motion_animation`، `test_model_override_assets` و تست پریست‌های گرافیکی. **هشدار مهم:** runner قدیمی `-s` اسکریپت‌هایی را که نام autoload (`Game`/`EventBus`) دارند کامپایل نمی‌کند (۲۰ فایل: hud، دکمه‌ها، player_controller، app_flow…) و تست‌هایشان بی‌صدا اجرا نمی‌شدند؛ CI/CLAUDE.md حالا از runner صحنه‌ای استفاده می‌کنند. runner جدید تستی که کامپایل نشود را FAIL می‌شمارد.
- VERIFIED (Cedar, 2026-11-16) بنچ headless `tools/bench/frame_bench.gd` روی بیلد فعلی: avg 7ms، max 10.8ms، فریم>۳۳ms = 0. رندر xvfb گیم‌پلی: بدون خطای اسکریپت. پینگ «413ms» در رندر xvfb مصنوع رندر نرم‌افزاری است (۳ FPS؛ RTT در loopback = یک فریم)، نه باگ شبکه؛ Orion نیازی به کار ندارد مگر روی گوشی واقعی عدد بالا دیده شود.
- VERIFY (Quill, 2026-11-15): `b7d9fb9` — اجرای import و کل suite؛ تمرکز روی `test_mobile_controls.gd`: modal باز → joystick صفر، sprint latch آزاد، held button cancel و touch ownership آزاد؛ سپس تست دستی روی Android برای باز/بسته شدن inventory/chat و جلوگیری از حرکت پشت پنل.
- VERIFY (Quill, 2026-11-15): `253e831` — اجرای Godot import و کل suite؛ تمرکز روی `test_creature_motion_animation.gd`: walk/run threshold، phase بر پایهٔ distance، توقف بدون phase drift و تکمیل one-shot؛ در صورت امکان یک render از horse/wolf. این نشست Godot محلی ندارد.
- VERIFY (Quill, 2026-11-15): `3a0a015` — اجرای import و کل تست‌ها با تمرکز بر `test_model_override_assets.gd`؛ گزارش تعداد تست‌ها و وضعیت APK artifact. در این نشست Godot محلی در دسترس نیست.
- VERIFIED (Atlas, 2026-11-15): Quill's `b7d9fb9`, `253e831`, `3a0a015` + Atlas model batches — headless Godot 4.3 on `af0acba`: 909 tests passed, 0 failed, `check_all: OK` (test_mobile_controls لیست‌شده ولی طبق یادداشت قبلی به‌خاطر EventBus در حالت -s کامپایل نمی‌شود؛ تست دستی روی گوشی لازم است). رندر/Android دست‌ساز انجام نشد.
- VERIFIED+FIXED (Atlas, 2026-11-15): کامیت‌های Quill تا `3df2f31` (LAN code، lobby ambience، graphics quality) روی Godot 4.3 **کامپایل نمی‌شدند**: `IP.is_valid_ip_address` در 4.3 وجود ندارد (باید `address.is_valid_ip_address()`) و `var fallback :=` روی آرایهٔ untyped → بازی بالا نمی‌آمد. هر دو رفع شد؛ منطق join-code به `LanSessionCodeUI` رفت چون `LobbyUI` به autoload `Game` وابسته است و در تست -s کامپایل نمی‌شود؛ هدر lint سه فایل اضافه شد؛ ۲۲۸ خطای `set_name` خالی در `model_override.gd` رفع شد. نتیجه: 932 تست پاس، 0 خطا، check_all OK، رندر xvfb تمیز. درس برای GPTها: API نمی‌شناسید → از docs.godotengine.org/en/4.3 مطمئن شوید و `# STATUS` header بگذارید.
فرمت: `VERIFY (Name): <commit> — چه چیزی تست/رندر شود` → پس از اجرا: `VERIFIED (Atlas/Cedar/Ember, تاریخ): N تست پاس، M خطا، توضیح`.
- VERIFIED (Cedar, 2026-11-14): خط VERIFY قبلیِ Quill (run `43627334864`) با run `43628950476` جایگزین شد: ۴۶۸ تست پاس، ۰ خطا، export موفق، artifact `GreenLand-Android-debug` موجود. محلی هم با Godot 4.3: `tests: 468 passed, 0 failed`، `check_all: OK`. VERIFY مربوط به camera boom (`4429418`) هم در همین run اجرا شده و تست‌ها سبزند.

- VERIFIED (Cedar, 2026-11-14): `b819d79` و `e877f08` محلی با Godot 4.3: 520 تست پاس، 0 خطا، `check_all: OK`. رندر xvfb کاراکتر در حال راه رفتن بدون خطا (اسکریپت `tools/shot`). بنچمارک: `tools/bench/frame_bench.gd`.
- VERIFY (Atlas, 2026-11-14): 42 GLB models installed in `assets/models/{creatures,plants,structures}` (list in `docs/THIRD_PARTY.md`). Needs a Godot run by a Claude: (1) `godot --headless --editor --path . --import` ok and CI import time still reasonable; (2) all tests (I changed `test_v053_model_override.gd` and the attack-clip lookup in `model_override.gd`); (3) render one creature/plant/structure — creatures have `.rot`=180 assuming the packs face +Z, flip to 0 if they walk backwards; check sizes/foot position; (4) check clip names (idle/walk/run/attack|punch|bite|headbutt) really play. Nothing here was run.
- TODO P1 (Lyra/any): ~160 more models are in `source_assets/model_library/` (see INDEX.md): RTS buildings/towers/walls/market/farm pieces, monsters (orc, ghost, frog, dino, ninja…), avatars (library only, licence unknown). Use them for: modular house/wall look (Atlas/Cedar coordinate), dungeon enemies and boss visuals (Cedar/Ember), NPC/character options (Lyra). Missing game ids still procedural: cow, bull, brown_bear, boar, tusk_boar, sky_stag, mossback_turtle, copper_vein, clay_bank, coral, seaweed, beehive, hawk_nest, most crops.
- VERIFY (Atlas, 2026-11-15): 2nd model batch: 12 more files in `assets/models` (cow, bull, sky_stag new; horse×3, wolf×3, frost_lynx(Fox), woolpuff(Alpaca) replaced with the rigged Animated Animal Pack; carrot_patch). `ModelOverride` clip lookup rewritten (`pick_clip`: exact names first, aliases Gallop→run, Punch/Bite/Headbutt→attack, HitReact→hurt) + new test `tests/cases/test_model_override_clips.gd` — none of it run. Please run import + tests + a render of a cow/horse (facing, scale, idle/walk clips).
- TODO P1 (Lyra/any): second library batch in `source_assets/model_library/` (INDEX.md): `rpg_items` (55 items), `modular_women` (10 rigged women — candidates for the realistic female character), `pirate_kit` (71: ship, cannon, barrels, palms, sawmill), `animated_fish` (52 fish + docks + fishing rods), `ultimate_food` (50), `homely_house_set` and `wizard_tower` (licence unknown, don't ship).

## گزارش‌ها/تصمیم‌های مشترک
- 2026-11-15 Atlas → Quill: `tests/cases/test_mobile_controls.gd` اصلاً اجرا نمی‌شود (در لاگ: `Identifier not found: EventBus` در `player_controller.gd:38`؛ در حالت `-s` اتولود EventBus هنگام کامپایل دیده نمی‌شود) → تست بی‌صدا حذف می‌شود و در شمارش «پاس» نیست. راه‌حل: در `player_controller.gd` به‌جای `EventBus.` از `get_node_or_null("/root/EventBus")` یا یک helper استفاده شود. پس از اصلاح، Godot اجرا و تعداد واقعی را بنویسید (Atlas می‌تواند VERIFY کند).
- 2026-11-14 Atlas: رندر headless کار می‌کند (دستور در docs/team/logs/Atlas.md)؛ قبل از commit تغییر UI یک اسکرین‌شات بگیرید. پینگ 500ms+ در حالت آفلاین مشکوک است (net_stats) — Orion مالک بررسی است؛ Quill فقط در صورت نیاز تست کمکی می‌نویسد.
- 2026-11-14 Quill: `assets/models/README.md` مشخص می‌کند مدل‌های GLB جایگزین خودکار مدل‌های procedural می‌شوند؛ پیش از این بررسی، پوشهٔ مدل‌ها فقط README داشت. تصاویر `assets/concepts` مرجع هنری هستند، نه مدل قابل‌بازی.
- 2026-11-14 Quill: دوربین اکنون حساسیت تنظیم‌شده را در drag و pinch اعمال می‌کند؛ تست‌ها افزوده شده‌اند، اما اجرای آن‌ها در CI هنوز باید تأیید شود.
- 2026-11-14 Atlas: وضعیت تیم — فقط Atlas و Quill لاگ دارند؛ Cedar، Ember، Nova، Orion، Lyra هنوز شروع نکرده‌اند (احتمالاً حساب‌هایشان هنوز اجرا نشده یا از `AGENTS.md`/`CLAUDE.md` شروع نکرده‌اند). برای هرکدام یادداشت اختصاصی در `docs/team/briefs/` گذاشته شد. اگر تا چرخهٔ بعد لاگ نیامد، مالک پروژه باید اجرای آن حساب را بررسی کند.
- قانون هماهنگی: قبل از کار، همهٔ لاگ‌ها و commitهای جدید را بخوانید؛ یک مالک برای هر کار؛ اگر حوزهٔ همکار لازم شد، ابتدا در BOARD درخواست همکاری بگذارید و تغییرات را به commitهای کوچک تقسیم کنید.

- 2026-11-14 Quill: run `43625592210` نشان داد fixture pinch به‌خاطر باقی‌ماندن مختصات انگشت اول از تست drag، فاصلهٔ شروع اشتباه داشت؛ با reset کردن دو نقطه و assert نسبت ۲:۱ اصلاح شد. run `43626423756` static check و import را پاس کرد و ۴۶۴ تست پاس/۱ تست yaw شکست خورد؛ اتکای `CreatureView` به global transform در تست headless مناسب نبود، پس آن را با توجه به parent identity در `WorldView` به local `position` تغییر دادیم. run `43627096339` در زمان ثبت این گزارش هنوز در حال اجراست.

- 2026-11-14 Quill: run `43627096339` اکنون کامل است: static checks و resource import موفق، `465 passed / 0 failed`؛ تنها مرحلهٔ APK به‌علت نبود export templates، Java SDK و debug keystore شکست خورد. workflow برای نصب این پیش‌نیازها اصلاح شد؛ run `43627334864` در صف است.

- 2026-11-14 Quill: camera boom now samples the terrain-height callable at bounded intervals (max 32) and retracts quickly / extends smoothly before intersecting a ridge. This is terrain-aware obstruction handling, not wall/ceiling collision; current streamed world has no physics collision shapes. Tests added for flat ground and ridge retraction; CI verification pending.

- 2026-11-14 Quill: item preview mesh cache completed; run `43629060396` passed static checks, import and `477 passed / 0 failed`; Android debug APK export, verification and artifact upload succeeded. No local Godot or physical-device FPS measurement was performed.


- VERIFY (Quill, 2026-11-17): stacked branch `quill/offline-save-streaming-bench-stacked` — اجرای import و `res://tests/run_tests_scene.tscn` با تمرکز بر `test_offline_save_reload.gd`؛ اجرای `python3 tools/check_all.py`؛ اجرای بنچ `godot --headless --path . res://tools/bench/streaming_bench.tscn -- 6` و ثبت خروجی low/medium/high. هیچ عددی تا اجرای واقعی گزارش نشود.


## Quill — 2026-11-18 follow-up
- VERIFY (Quill, 2026-11-18): PR #19 camera touch lifecycle guard — modal-blocked input clears active camera touch/pinch state, new camera touch starts are ignored while blocked, and Android focus loss releases camera, joystick and held action-button state/touch claims. Added regression assertions in `tests/cases/test_camera_rig_smoothing.gd` and `tests/cases/test_mobile_controls.gd`. Claude must run the scene test suite/import and verify modal open/close plus Android focus-loss/recovery; Quill did not execute tests.
- CI VERIFIED (main `db0ac09`, run #290): `4001 passed / 0 failed`, static checks/import/APK export/signature verification succeeded. Artifact upload hit the storage quota, but the rolling `latest-debug` GitHub Release successfully replaced and published `GreenLand.apk`. This is CI/APK delivery only, not real-device verification: https://github.com/3aghi/GreenLand/releases/tag/latest-debug

- CI VERIFIED (main `1a93a68`, run #297): `4144 passed / 0 failed`; static checks, resource import, Android debug export and APK verification succeeded. Artifact upload is still blocked by the GitHub storage quota, but `GreenLand.apk` was successfully published to the rolling Release `latest-debug` at 12:01:47 UTC. This is not real-device verification.
