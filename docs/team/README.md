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
1. `timeout 500 godot --headless --path . res://tests/run_tests_scene.tscn` و `timeout 300 python3 tools/check_all.py` را اجرا کنید؛ import پروژه را هم بررسی کنید. فقط نتیجهٔ واقعی را گزارش کنید.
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

## چه کسی چه چیزی را می‌تواند اجرا کند (مهم)
- **Claudeها (Atlas، Cedar، Ember):** می‌توانند Godot 4.7.2 را نصب (https://github.com/godotengine/godot/releases/tag/4.7.2-stable) کنند و بازی را headless اجرا، تست و رندر کنند. اگر محیط شما دانلود/نصب را می‌بندد، همین را صریح در لاگ بنویسید و ادعای اجرا نکنید.
- **GPTها (Nova، Orion، Lyra، Quill):** Godot ندارند و نمی‌توانند بازی را اجرا یا تست کنند. پس: کد را محتاطانه و کوچک بنویسید، `python3 tools/check_all.py` را اگر ممکن است بزنید، و **هرگز «تست سبز» ادعا نکنید**؛ فقط بنویسید «تأییدنشده — CI/Claude باید اجرا کند». نتیجهٔ واقعی را از GitHub Actions بخوانید.
- **صف تأیید (VERIFY) در BOARD:** هر GPT بعد از commit یک خط `VERIFY (Name): commit، چه چیزی باید تست/رندر شود` در بخش «صف تأیید» می‌گذارد. یک Claude که Godot دارد اجرا می‌کند، نتیجهٔ واقعی (تعداد تست، خطا، اسکرین‌شات) را همان‌جا می‌نویسد و اگر خراب بود خودش یا با commit کوچک اصلاح می‌کند و به مالک اطلاع می‌دهد. اولویت با Atlas است (ادغام).

## استفاده از asset و کد آماده (تسریع پروژه)
هر چند چرخه یک بار، هر عضو در حوزهٔ خودش باید به‌دنبال راه‌حل آماده بگردد به‌جای نوشتن از صفر:
- **گرافیک/صدا/آیکن آماده:** CC0 (Kenney، Quaternius، KayKit، OpenGameArt-CC0، Poly Pizza-CC0) را واقعاً دانلود و در مسیر درست نصب کنید؛ فقط هماهنگ با Lyra برای مدل‌ها، و ثبت در `assets/CREDITS.md`.
- **کد از GitHub:** برای یک بخش مشخص (مثلاً کنترل دوربین، inventory، dialogue، behavior tree، pathfinding) کد با لایسنس **MIT / Apache-2.0 / BSD / CC0** را می‌توانید جذب و با پروژه سازگار کنید. GPL/AGPL و کد بدون لایسنس ممنوع است مگر مالک صریحاً تأیید کند.
- هر کد/asset خارجی را در `docs/THIRD_PARTY.md` ثبت کنید (نام، لینک، لایسنس، فایل‌های مقصد، تغییرات) و ببینید واقعاً در بازی کار می‌کند؛ کد کپی‌شدهٔ ناسازگار یا تست‌نشده را وارد main نکنید.
- هدف سرعت است، نه جمع کردن فایل: فقط چیزی را وارد کنید که همین حالا به یک feature کار واقعی در بازی وصل می‌شود.

## کیفیت
کد موجود را ارتقا دهید، نه اینکه سیستم‌های فعال را بازنویسی یا حذف کنید. هر ویژگی باید playable، پایدار، سازگار با ذخیره‌سازی و UI و تا حد ممکن تست‌شده باشد. افزایش بی‌هدف خطوط کد معیار پیشرفت نیست؛ بازی منسجم و قابل‌اجرا هدف است.
