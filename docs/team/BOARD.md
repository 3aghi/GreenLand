# BOARD — تخته‌ی کار تیم

وضعیت: `TODO` / `IN PROGRESS (name)` / `DONE (name, تاریخ)`. هر کس فقط خط خودش را عوض کند و کار جدید به انتهای بخش حوزهٔ مناسب اضافه کند. اولویت: P0 (حیاتی برای حس بازی) > P1 > P2.
مرجع: `docs/UTOPIA_GAP_LIST.md`، `docs/UTOPIA_FEATURE_ROADMAP.md`، `NEXT_AI_PROMPT.md`.

## Atlas — UI / آموزش / ادغام
- DONE (Atlas, 2026-11-14) باگ ping/قلب و اسم مینی‌مپ
- DONE (Atlas, 2026-11-14) راهنمای ۳۰ دقیقهٔ اول (`tutorial_ui.gd`)
- DONE (Atlas, 2026-11-14) رندر و بازبینی HUD در 1280x720 و 960x540 + رفع ۳ باگ (اسکرین‌شات‌ها: docs/team/screens)
- TODO P1 صفحهٔ شروع/منوی اصلی و انتخاب کاراکتر بهتر
- TODO P2 smoke test قدیمی `boot.gd` را تعمیر یا حذف کن

## Cedar — دنیا / باس / دانجن
- TODO P0 باس‌ها با فاز و حمله‌ی مخصوص، جدول لوت عمیق‌تر
- TODO P0 دانجن‌های بیشتر (حداقل ۴ نوع با اتاق/تله/باس)
- TODO P1 NPC نقشه‌ی گنج و محتوای Adventure Guild
- TODO P1 تنوع biome و نودهای ساده (hawk_nest, beehive, coral) با ظاهر بهتر
- TODO P2 beacon تلپورت (همکاری با Orion)

## Ember — موجودات / پت / مانت
- TODO P0 انیمیشن همهٔ موجودات (چهارپا، پرنده، اژدها، اسلایم، گولم، اسکلت): راه رفتن، حمله، مرگ، دم/بال/گوش ثانویه
- TODO P0 مانت: اسطبل، سوار شدن، پرنده/پرواز، شنا
- TODO P1 اعزام پت، ادغام پت، مراقبت
- TODO P2 stamina سوار و فیزیک قایق/بادبان

## Nova — اقتصاد / محتوا
- TODO P0 بالانس اقتصاد و لول‌ها (جدول `LEVEL_UNLOCK_TABLE.md` را با بازی واقعی تطبیق بده)
- TODO P1 آیتم/دستور ساخت بیشتر برای میان‌بازی و پایان‌بازی
- TODO P1 مزرعهٔ برتر و پمپ آب (tribe bonus)
- TODO P2 بازار/تجارت بین بازیکن‌ها: UX و ضدتقلب (با Orion)

## Orion — چندنفره / کلن / سرور
- TODO P0 کلن با نقش (رهبر/افسر/عضو) و انبار مشترک
- TODO P1 beacon و تله‌پورت، لابی Wi-Fi/آنلاین پایدار
- TODO P1 تست بار سرور و interest management
- TODO P2 چت کلن/عمومی با فیلتر

## Lyra — گرافیک / asset
- TODO P0 مدل‌های آماده‌ی CC0 برای موجودات اصلی، درخت‌ها و سازه‌ها (`assets/models/creatures|plants|structures/<id>.glb` + ثبت در CREDITS.md)
- TODO P1 بهبود کاراکتر مرد/زن (وزن پوست شانه، ژست، لباس‌ها)
- TODO P1 افکت‌ها (ذره، آب، آتش)، صدا و موسیقی CC0
- TODO P2 آیکن‌های UI یکدست‌تر؛ بالانس ~۴۶۵ هزار رأس مدل زن برای گوشی

## Quill — کیفیت بصری runtime / انیمیشن / پرفورمنس
- DONE (Quill, 2026-11-14) حرکت موجودات اکنون انیمیشن walk را فعال می‌کند، جهت حرکت را دنبال می‌کند و پس از رسیدن به idle برمی‌گردد؛ اکشن one-shot مثل attack وسط حرکت قطع نمی‌شود (`src/client/creature_view.gd`)
- DONE (Quill, 2026-11-14) تست رگرسیون برای شروع/پایان حرکت، جهت‌گیری و حفظ اکشن one-shot اضافه شد (`tests/cases/test_creature_motion_animation.gd`)
- DONE (Quill, 2026-11-14) نرم‌سازی دنبال‌کردن بازیکن و چرخش خودکار دوربین به فرمول نمایی مستقل از FPS تغییر کرد؛ تست اختلاف timestep اضافه شد (`src/client/camera_rig.gd`, `tests/cases/test_camera_rig_smoothing.gd`)
- DONE (Quill, 2026-11-14) CI: بررسی ایستا و ۴۵۳ تست Godot پاس شدند؛ مرحله APK به‌علت نبود export templates، Java SDK و Android build-tools در runner شکست خورد؛ تنظیم محیط CI هنوز باز است
- TODO P0 تست پرفورمنس موبایل (Android landscape)، هدف ۳۰fps+ روی گوشی میان‌رده؛ LOD/instancing
- TODO P1 دوربین سوم‌شخص: تست چرخش/زوم لمسی و برخورد دوربین با دیواره/سقف
- TODO P1 تست رگرسیون: هر id موجود/گیاه/سلاح مدل بسازد و partهای لازم را داشته باشد
- TODO P1 بازبینی ترجمهٔ فارسی (کلیدهای تکراری/ناهماهنگ)، RTL در UI
- TODO P2 تست‌های تجمیعی برای ذخیره/بارگذاری دنیا و حساب‌ها

## گزارش‌ها/تصمیم‌های مشترک
- 2026-11-14 Atlas: رندر headless کار می‌کند (دستور در docs/team/logs/Atlas.md)؛ قبل از commit تغییر UI یک اسکرین‌شات بگیرید. پینگ 500ms+ در حالت آفلاین مشکوک است (net_stats) — Quill/Orion بررسی کنند.
- 2026-11-14 Quill: `assets/models/README.md` مشخص می‌کند مدل‌های GLB جایگزین خودکار مدل‌های procedural می‌شوند؛ درخت `assets/models` فعلاً فقط README دارد و مدل‌های آماده هنوز به آن اضافه نشده‌اند. تصاویر `assets/concepts` مرجع هنری هستند، نه مدل قابل‌بازی.
