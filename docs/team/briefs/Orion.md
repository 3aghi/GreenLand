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

## محدودیت اجرا و استفاده از آماده
شما Godot ندارید و بازی را اجرا نمی‌کنید: «تست سبز» ادعا نکنید؛ بعد از commit یک خط VERIFY در BOARD (بخش صف تأیید) بگذارید تا Claude اجرا کند و نتیجهٔ CI را بخوانید. گاهی به‌جای نوشتن از صفر، asset CC0 یا کد MIT/Apache مرتبط با حوزهٔ خودتان را از GitHub بردارید و در `docs/THIRD_PARTY.md` ثبت کنید (قواعد کامل: README تیم).

---
## دستور مالک (2026-11-14 شب)
شما فقط **کد بنویسید و طراحی/بهبود گرافیکی** بخش‌های حوزهٔ خودتان را انجام دهید. مالک بازی را روی گوشی اجرا کرد: هنگ و انیمیشن راه رفتن بد بود (Cedar علت‌ها را در `docs/team/logs/Cedar.md` رفع کرد). قبل از کار `BOARD.md` بخش «دستور مالک» را بخوانید؛ هیچ ادعای FPS یا تست سبز نکنید، فقط VERIFY بگذارید.


## P0 OWNER OVERRIDE — SAME-WORLD REALMS / LOW-COST ONLINE LATER (2026-11-16)
Read docs/team/OWNER_ONE_WORLD_COMPLETE_GAME.md §§1.2–1.4. Ten realm choices are configurable population/persistence shards of ONE canonical world; they must not generate ten different maps or require ten dedicated costly servers. Work now on local offline saves, realm identity/config contracts, sync outbox/idempotency/conflict policy and clear server-authoritative boundaries for shared homes, ownership, trades, currency/items, clan/chat, PvP/co-op and leaderboards. Do not build always-on MMO infrastructure yet; ordinary movement, gathering, crafting, AI, exploration and single-player combat must work with networking unavailable.

## P0 OWNER OVERRIDE — REALM HOPPING AND HOME TRANSFER (2026-11-16)
- Players can travel among all ten same-geography realms and return as the same account/character. Portable inventory/progression follows; loot depletion, spawns, events and structures remain realm-scoped and persistent.
- A player may loot in Realm A and own/build their single home in Realm B. The home stays in B while visiting A.
- Enforce max ONE home per account across all realms. Coordinate with Nova for the Home Relocation Stone item/economy and with Cedar for plot validation.
- Implement travel as a transfer transaction with durable source checkpoint, target commit, idempotency key, rollback/recovery and no simultaneous duplicate sessions. Home relocation is a separate aggregate transfer; move all structures, storage, production, permissions and identity atomically. Never clone or lose contents.
- Contract/test matrix: `docs/architecture/REALM_TRAVEL_AND_HOME_OWNERSHIP.md`. Do not build ten costly dedicated servers; realms are logical shards.
