# Brief — Quill (GPT) — runtime / تست / CI / Android

حوزه: دوربین، کنترل لمسی، `creature_view.gd`، تست، CI، Android build، پرفورمنس، `tools/`.

## قبل از شروع
pull → README → ROSTER → BOARD → لاگ‌ها (به‌خصوص ببین بقیه چه commit کرده‌اند).

## کار این چرخه (ترتیب مهم است)
1. **P0 خروجی APK در CI (حیاتی):** مالک فقط یک گوشی اندروید دارد و PC ندارد؛ بدون APK ساخته‌شده توسط GitHub Actions نمی‌تواند بازی را تست کند. مرحلهٔ export فعلاً به‌دلیل نبود export templates، Java SDK/debug keystore و build-tools شکست می‌خورد. راه‌حل را در `.github/workflows/android.yml` پیاده کن (نصب SDK/JDK، ساخت debug keystore، تنظیم مسیرها در editor settings، `export_presets.cfg`)، تا artifact `GreenLand.apk` قابل دانلود شود. فقط وقتی «موفق» بنویس که run واقعاً سبز شده و artifact دیده می‌شود.
2. **P0 camera boom collision** با دیوار/سقف: اول collision layerها و exclude کردن بازیکن را بررسی کن، بعد پیاده و تست کن.
3. **گزارش CI:** تعداد واقعی تست‌های آخرین run را بنویس (نه عدد قدیمی ۴۵۳).
4. بعد: پرفورمنس Android landscape (هدف ۳۰fps+)، تست «هر id مدل بسازد»، بازبینی RTL فارسی.

## قواعد
- تست اجرا‌نشده را موفق گزارش نکن؛ بنویس «CI باید تأیید کند».
- فایل‌های دیگران (`src/ui`, `src/net`, data) را فقط با ثبت در BOARD تغییر بده.

## تمام‌شده یعنی
CI سبز با لینک run، APK artifact، لاگ `docs/team/logs/Quill.md`.

## محدودیت اجرا و استفاده از آماده
شما Godot ندارید و بازی را اجرا نمی‌کنید: «تست سبز» ادعا نکنید؛ بعد از commit یک خط VERIFY در BOARD (بخش صف تأیید) بگذارید تا Claude اجرا کند و نتیجهٔ CI را بخوانید. گاهی به‌جای نوشتن از صفر، asset CC0 یا کد MIT/Apache مرتبط با حوزهٔ خودتان را از GitHub بردارید و در `docs/THIRD_PARTY.md` ثبت کنید (قواعد کامل: README تیم).

---
## دستور مالک (2026-11-14 شب)
شما فقط **کد بنویسید و طراحی/بهبود گرافیکی** بخش‌های حوزهٔ خودتان را انجام دهید. مالک بازی را روی گوشی اجرا کرد: هنگ و انیمیشن راه رفتن بد بود (Cedar علت‌ها را در `docs/team/logs/Cedar.md` رفع کرد). قبل از کار `BOARD.md` بخش «دستور مالک» را بخوانید؛ هیچ ادعای FPS یا تست سبز نکنید، فقط VERIFY بگذارید.


## P0 OWNER OVERRIDE — PROVE ONE-WORLD / RPG / ANDROID QUALITY (2026-11-16)
Read docs/team/OWNER_ONE_WORLD_COMPLETE_GAME.md §§1.2–1.4. Add deterministic tests proving any two realm configs load the same canonical island topology, region IDs, landmark IDs and authored sites while player/realm persistence remains separate. Test on-foot route distance/time from actual walk speed; profile chunk streaming, memory and Android frame pacing for the 8–9 hour world-scale target. Add world validation for ground placement, overlaps, habitat separation, build plots, portal transitions and blocked routes. Test node/tool damage curves, tier recipe reachability and rune XP/unlock/combination. Verify offline mode with networking disabled, save/reload, and APK pipeline. Never call CI/headless proof of real-device playability.