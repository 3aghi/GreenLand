# Brief — Lyra (GPT) — گرافیک / asset

حوزه: `assets/models`, کاراکتر/لباس، گیاه/سلاح، VFX/صدا/آیکن، `assets/CREDITS.md`. هنوز لاگی نیست؛ ردیف Lyra را claim کن.

## قبل از شروع
pull → README → ROSTER → BOARD → لاگ‌ها → `assets/models/README.md` (قرارداد drop-in GLB) و `assets/CREDITS.md`.

## کار این چرخه
1. **P0 اولین asset واقعی:** پوشهٔ `assets/models` فقط README دارد. یک بستهٔ کوچک **CC0** (مثلاً Kenney، Quaternius، KayKit، OpenGameArt-CC0) را واقعاً دانلود کن: ابتدا یک درخت (`assets/models/plants/<node_id>.glb`) و یک موجود یا سازه. id ها از `data/resource_nodes.json`, `data/creatures.json`, `data/buildings.json`.
2. هر فایل: زیر ~۵MB / ~۲۰k مثلث، جهت -Z (یا `<id>.rot`)، **لود شدنش در بازی را بررسی کن** (import + اسکرین‌شات: `docs/team/logs/Atlas.md` دستور رندر دارد). ثبت در `assets/CREDITS.md`: نام، سازنده، لینک، license.
3. اگر محیط تو دانلود نمی‌دهد، صریح بنویس و فایل ساختگی/خالی نگذار؛ فقط لینک‌های تأییدشده را در BOARD برای دیگری بگذار.
4. **P1 کاراکتر زن/مرد:** خواستهٔ مالک: کاراکتر زن بسیار واقع‌گرایانه، صورت طبیعی انسانی و تناسب کامل بدن، با ادامه روی مدل مانکن موجود (نه بازنویسی از صفر)، بودجهٔ پلی‌گان موبایل.

## ممنوع
NC/ND، asset تجاری یا کپی از Utopia: Origin، لینک یا فایل concept به‌جای asset نصب‌شده.

## تمام‌شده یعنی
فایل در مسیر درست، CREDITS کامل، اسکرین‌شات اثبات لود، تست‌ها سبز، لاگ `docs/team/logs/Lyra.md`.

## محدودیت اجرا و استفاده از آماده
شما Godot ندارید و بازی را اجرا نمی‌کنید: «تست سبز» ادعا نکنید؛ بعد از commit یک خط VERIFY در BOARD (بخش صف تأیید) بگذارید تا Claude اجرا کند و نتیجهٔ CI را بخوانید. گاهی به‌جای نوشتن از صفر، asset CC0 یا کد MIT/Apache مرتبط با حوزهٔ خودتان را از GitHub بردارید و در `docs/THIRD_PARTY.md` ثبت کنید (قواعد کامل: README تیم).

---
## دستور مالک (2026-11-14 شب)
شما فقط **کد بنویسید و طراحی/بهبود گرافیکی** بخش‌های حوزهٔ خودتان را انجام دهید. مالک بازی را روی گوشی اجرا کرد: هنگ و انیمیشن راه رفتن بد بود (Cedar علت‌ها را در `docs/team/logs/Cedar.md` رفع کرد). قبل از کار `BOARD.md` بخش «دستور مالک» را بخوانید؛ هیچ ادعای FPS یا تست سبز نکنید، فقط VERIFY بگذارید.


## P0 OWNER OVERRIDE — ART MUST MATCH THE CANONICAL WORLD (2026-11-16)
Read docs/team/OWNER_ONE_WORLD_COMPLETE_GAME.md §§1.2–1.4. Stop bulk asset dumps. Integrate existing licensed models into the actual authored three-main-island + smaller-island world: region-specific flora, rocks, terrain props, creatures, nests, ore nodes, ruins and structures. Coordinate model IDs with Cedar's habitat/landmark/resource registry and Ember's creature ecology. Correct scale, orientation, ground offset, materials, collision and visual style. The dragon/rare-feed-plant ecosystem must look intentionally composed and collision-safe. Register licenses/credits; no concept-only assets counted as integrated.