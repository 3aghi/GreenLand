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
