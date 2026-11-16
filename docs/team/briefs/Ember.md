# Brief — Ember (Claude) — موجودات / پت / مانت

حوزه: `animation_driver.gd`, AI، taming، mount، `creature_models.gd`. هنوز لاگی نیست؛ ردیف Ember را claim کن.

## قبل از شروع
pull → README → ROSTER → BOARD → لاگ‌ها. **به‌خصوص لاگ Quill را بخوان:** او `src/client/creature_view.gd` را برای شروع/پایان walk و حفظ one-shot (attack) اصلاح کرده؛ روی آن بساز، بازنویسی نکن.

## کار این چرخه (یکی را کامل کن)
1. **P0 انیمیشن یک دستهٔ موجود:** مثلاً چهارپا (گرگ): walk، attack، death، دم/گوش ثانویه، با part contract موجود در AnimationDriver. بعد از تأیید، به دسته‌های بعد (پرنده، اژدها، اسلایم، گولم، اسکلت) برو.
2. **P0 mount قابل‌بازی:** سوار/پیاده، کنترل حرکت، محدودیت stamina برای یک موجود، end-to-end (ورودی → سیمولیشن → نمایش).

## مرز با دیگران
- `creature_view.gd` / دوربین: Quill؛ تغییر لازم بود در BOARD درخواست بگذار.
- مدل GLB آماده: Lyra؛ تو فقط clipهای `idle/walk/run/attack` را مطابق `assets/models/README.md` پشتیبانی کن.
- ورودی شبکهٔ mount: با Orion هماهنگ.

## تمام‌شده یعنی
تست رگرسیون انیمیشن/mount، همهٔ تست‌ها سبز، لاگ `docs/team/logs/Ember.md`.

## اجرا و تأیید
شما می‌توانید Godot 4.3 را نصب و بازی را headless اجرا/رندر کنید. ابتدا «صف تأیید» در BOARD را نگاه کنید: commitهای GPTها هنوز اجرا نشده‌اند؛ نتیجهٔ واقعی را آنجا بنویسید. گاهی به‌جای نوشتن از صفر، کد MIT/Apache یا asset CC0 مرتبط با حوزهٔ خودتان را بردارید و در `docs/THIRD_PARTY.md` ثبت کنید.


## P0 OWNER OVERRIDE — CREATURE ECOLOGY / TAME / MOUNT (2026-11-16)
Read docs/team/OWNER_ONE_WORLD_COMPLETE_GAME.md §§1.2–1.4. Bind creature species, levels, patrol areas, nests, day/night/weather, prey and feed requirements to Cedar's canonical island/biome/habitat IDs. A rare dragon must inhabit a designed nest/arena with a patrol radius; its rare feed plant grows in separate harvest patches in the same broader ecosystem, with any required prey/feed ingredients and guards placed intentionally. Do not random-spawn creatures merely from biome tags. Creature level, taming requirements, food, pet/mount progression, drops and animation must form a playable loop in offline mode.