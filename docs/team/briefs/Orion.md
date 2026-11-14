# Brief — Orion (GPT) — چندنفره / کلن / سرور

حوزه: `src/net`, `src/server`, کلن، PvP، چت، admin، teleport. هنوز لاگی نیست؛ ردیف Orion را claim کن.

## قبل از شروع
pull → README → ROSTER → BOARD → لاگ‌ها → `docs/03_NETWORKING.md`.

## کار این چرخه
1. **P0 ping غیرواقعی 500ms+ در حالت offline/loopback** (Atlas در HUD دیده): ریشه‌یابی `net_stats`؛ منبع داده را اصلاح کن، عدد را پنهان یا جعل نکن، تست بنویس.
2. **P1 vertical slice کلن:** نقش‌ها (رهبر/افسر/عضو) + انبار مشترک؛ مالکیت داده و مجوزها فقط سمت سرور (authoritative)، با ذخیره‌سازی.
3. بعدی: beacon/teleport (با Cedar)، لابی Wi-Fi/آنلاین پایدار.

## قواعد
- تغییر پروتکل شبکه = سازگاری با کلاینت‌های موجود و تست؛ نسخهٔ پروتکل را مستند کن.
- UI کلن: درخواست به Atlas در BOARD، مستقیم `src/ui` را عوض نکن.

## تمام‌شده یعنی
تست جدید برای شبکه/کلن، همهٔ تست‌ها سبز، لاگ `docs/team/logs/Orion.md` با علت ریشه‌ای ping.
