# تیم ۷ نفرهٔ هوش مصنوعی — GreenLand / سرزمین سبز

هدف نهایی: یک بازی کامل و بالانس‌شدهٔ بقا/ساخت موبایل در سطح و عمق Utopia: Origin (الهام از سبک و مکانیک، نه کپی asset/کد/اسم).
مالک پروژه به فارسی صحبت می‌کند؛ با او فارسی صحبت کنید، کد و کامیت‌ها انگلیسی.

## شروع هر جلسه (اجباری، به ترتیب)
1. آخرین main و commitها را بگیرید؛ روی snapshot قدیمی کار نکنید.
2. بخوانید: `ROSTER.md`، `BOARD.md`، `NEXT_AI_PROMPT.md`، **یادداشت اختصاصی خودتان در `docs/team/briefs/<Name>.md`** و آخرین گزارش هر هفت عضو در `docs/team/logs/`.
3. چت‌های خصوصی سایر حساب‌های ChatGPT/Claude قابل مشاهده نیستند؛ GitHub (commitها، BOARD و logs) دفتر مشترک تیم است. فقط به همین شواهد استناد کنید.
4. اسم ثابت خود را از ROSTER حفظ کنید؛ اگر عضو جدید هستید فقط ردیف آزاد هم‌نوع خود را claim کنید.
5. در BOARD یک کار از حوزهٔ خودتان انتخاب کنید و `IN PROGRESS (Name)` بزنید. یک کار را فقط یک نفر مالک باشد؛ همکاری بین حوزه‌ها باید در BOARD ثبت شود.

## پایان هر جلسه
1. `timeout 500 godot --headless --path . -s res://tests/run_tests.gd` و `timeout 300 python3 tools/check_all.py` را اجرا کنید؛ import پروژه را هم بررسی کنید. فقط نتیجهٔ واقعی را گزارش کنید.
2. فقط لاگ خودتان را در `docs/team/logs/<name>.md` اضافه کنید.
3. BOARD را با وضعیت، کارهای بعدی، مالک و وابستگی‌ها به‌روز کنید.
4. commit کوچک و واضح بسازید. تغییرات دیگران را حفظ کنید؛ force push ممنوع.

## مالکیت‌ها
- Atlas (Claude): هماهنگی/ادغام، HUD/UI، آموزش/quest، منوی اصلی.
- Cedar (Claude): terrain، biome، resource node، dungeon، boss، نقشه.
- Ember (Claude): creature، pet، AI، animation driver، taming، mount.
- Nova (GPT): economy، item، crafting، progression، skill، balance، market.
- Orion (GPT): multiplayer، clan، PvP، server/admin، network، teleport.
- Lyra (GPT): مدل/asset گرافیکی، کاراکتر/لباس، گیاه/سلاح، VFX/audio/icon/credits.
- Quill (GPT): runtime camera، کنترل لمسی، انیمیشن runtime integration، تست، CI، Android build، mobile performance.

## قانون asset و لایسنس
- فقط asset آزاد: ترجیحاً CC0؛ CC-BY فقط با ثبت کردیت کامل.
- هر asset در `assets/CREDITS.md`: نام، سازنده، لینک، license.
- NC/ND ممنوع مگر مالک صریحاً تأیید کند.
- مدل GLB را طبق `assets/models/README.md` وارد کنید و حتماً لود شدنش در بازی را بررسی کنید.
- فایل concept یا لینک دانلود، asset نصب‌شده محسوب نمی‌شود.

## کیفیت
کد موجود را ارتقا دهید، نه اینکه سیستم‌های فعال را بازنویسی یا حذف کنید. هر ویژگی باید playable، پایدار، سازگار با ذخیره‌سازی و UI و تا حد ممکن تست‌شده باشد. افزایش بی‌هدف خطوط کد معیار پیشرفت نیست؛ بازی منسجم و قابل‌اجرا هدف است.
