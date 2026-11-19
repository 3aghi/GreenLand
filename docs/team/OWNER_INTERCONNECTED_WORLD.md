# دستور مالک: همه‌چیز به هم وصل باشد (حلقهٔ بازگشت به همهٔ نقشه)

ثبت‌شده: 2026-11-19 — دستور مستقیم مالک. این سند برای همهٔ هوش‌مصنوعی‌ها الزام‌آور است و هر قابلیت/آیتم/رسپی جدید باید با آن چک شود.

## قاعده
بازیکن برای **ساختن** و **قوی‌شدن** باید همهٔ نقشه را بگردد، نه فقط جزیرهٔ شروع. هر آیتم مهم باید از «جای مشخصی» بیاید و این جاها پراکنده باشند:
- ماده‌ای که فقط در یک جزیره/ناحیه پیدا می‌شود (مثلاً مس در Aurelia، کریستال در Pyrrhos، یخ‌سنگ در Borealis، مرجان در Pearl Atoll).
- ماده‌ای که فقط از یک درخت/گیاه/معدن خاص یا فقط از یک هیولا/باس می‌افتد.
- ماده‌ای که فقط از یک دانجن، یک رویداد دنیا یا یک NPC/تاجر به‌دست می‌آید.
- یک رسپی بالادستی **چند منبع از چند جزیره** را با هم می‌خواهد (مثلاً شمشیر: آهن Aurelia + یخ‌سنگ Borealis + کریستال Pyrrhos + دندان باس).
- ماده‌های **تجدیدشونده با زمان** (تخم/فرآورده‌ای که هر روز یا هر چند هفته باید دوباره سراغش رفت): لانهٔ عقاب، کندوی عسل، مرجان، درخت کهنسال، رویداد هفتگی.

## الزام‌ها برای طراحی
1. پیشروی سطح ۱–۶۰ به جزیره/ناحیه گره بخورد: tier بالاتر = ناحیهٔ دورتر + مادهٔ یکتا.
2. هیچ رسپی tier بالا فقط با مواد یک جزیره ساخته نشود (تست خودکار: `test_world_supply_chain` — Cedar می‌نویسد).
3. هر مادهٔ یکتا باید حداقل دو راه به‌دست‌آوردن داشته باشد (نباید یک منبع کم‌شانس بازی را قفل کند) و حداقل یکی «قابل برنامه‌ریزی» (معدن/گیاه ثابت) باشد.
4. تجارت (تاجر/بازار/کشتی) می‌تواند کمبود را جبران کند ولی گران‌تر از رفتن خود بازیکن.
5. گیم‌پلی اصلی (جمع‌آوری، ساخت، بقا) خراب نشود؛ مرحلهٔ شروع بدون سفر قابل‌بازی بماند.
6. کار این دستور: Cedar (نقشهٔ مواد/تست)، Ember (drop هیولاها و باس‌ها)، Atlas (UI راهنمای «این ماده از کجاست؟» در رسپی)، Quill/Nova (ماده/رسپی‌های محتوایی)، Lyra (مدل مواد جدید).

## Directive 2026-11-20: stop adding new systems, connect and complete what exists
Owner: the game should gradually become a runnable product. Next steps are finishing what is already built: executable tests for everything, an own animation set per character, finishing creature AI, and connecting the existing systems to each other. Run `python3 tools/integration_audit.py` to list content that exists but is not connected (unobtainable items, creatures without model files, unused materials). New ideas from `IDEAS_ROADMAP.md` wait until the audit lists are empty.

## Directive 2026-11-20 (b): finish the game, everything on main, no new features
1. No new features from anyone. Owner will play to the end, note bugs/bad feel, then request missing features himself.
2. All code in every branch that is not on main must be brought to main. GPT chats (Quill, Nova, Orion, Lyra) may ask a Claude model in their log/report (`docs/team/logs/<name>.md`, section "For Claude: merge") to bring their branch to main; Claude models read these every session and do it.
3. Claude merge rule used so far: files touched by both sides keep main's version, files only the branch touched come in, then compile + all tests. A branch that rewrites shared files must be ported by hand (list in `docs/team/BRANCH_STATUS.md`).
4. After merging: bug-fixing and an automatic playthrough bot (new player to the end) to find places where a player gets stuck.
