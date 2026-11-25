# بازیکن هوش‌مصنوعی (AI Player)

یک «بازیکن» واقعی که مغزش `src/sim/ai/ai_brain.gd` است نه گوشی. بقیهٔ بازیکن‌ها او را می‌بینند، می‌توانند با او بجنگند یا همراهش شوند.
همان کد، ربات تست soak را هم می‌چرخاند؛ یعنی «تستر» و «NPC بازیکن» یک مسیر کدند.

## استفاده (فعلاً برای آزمایش)
در چت بازی تایپ کن:
- `/ai friend` — همراه: دنبالت می‌آید، در جنگ کمک می‌کند، دور تو منبع جمع می‌کند، حرف می‌زند.
- `/ai enemy` — دشمن: نزدیک‌ترین بازیکن را شکار می‌کند. **قانون Peace/Chaos را دور نمی‌زند**: اگر تو Peace باشی فقط تعقیب و تحقیر می‌کند؛ اگر Chaos (PvP روشن، سطح ≥ ۱۰) باشی می‌جنگد.
- `/ai neutral` — مستقل: زندگی خودش را می‌کند (جمع‌آوری، ساخت، خرید، جنگ با موجودات).
- `/ai list`، `/ai dismiss`. حداکثر ۳ AI برای هر بازیکن.
دستورها: `ai_spawn {stance,name?,gender?}`، `ai_dismiss {ai_id?}`، `ai_stance {ai_id,stance}`.

## چه می‌کند
خوردن/نوشیدن/آب‌مشک، پیدا کردن آب، درمان؛ برنامه‌ریز هدف (`plan`) برای زنجیرهٔ ساخت: جمع‌آوری مواد → ساخت ایستگاه یا رفتن به آن → ساخت؛
اولین ابزار را مثل بازیکن تازه با فروش چوب به فروشنده می‌خرد؛ بهترین سلاح/زره/ابزار را می‌پوشد؛ بعد از مرگ به کیسهٔ مرگ برمی‌گردد؛
دوست‌ها با AI دشمنِ نزدیک صاحبشان می‌جنگند.

## استثناهای صریح از قوانین انسان
۱) قفل سطح PvP برایش برداشته شده (همیشه Chaos). ۲) «رسیدن به همراه»: اگر فرد بیش از ۹۰ متر دور یا در نقشهٔ دیگر باشد کنار صاحب ظاهر می‌شود.

## ربات soak
`godot --headless --path . -s tools/soak/year_soak.gd -- days=10 seed=1 budget=10 ai=friend,enemy out=/tmp/r.md`
گزارش آمار ربات و هر AI را می‌دهد (`goal ladder`, gathers, crafts, deaths, hits_on_players, fails).

## یافته‌های اولیه
- اولین کلنگ فقط از خرید می‌آید (چرخهٔ سنگ↔کلنگ) — ربات هم همین را انجام می‌دهد؛ این طراحی را تأیید می‌کند ولی برای بازیکن تازه باید در آموزش گفته شود.
- بدون هشدار تشنگی ربات ~هر ۸ ساعت بازی می‌مرد (اصلاح: هشدار + مسیریابی به آب).
- تست‌ها: `tests/cases/test_ai_players.gd`.

## قدم‌های بعدی
(انجام شد: بخش «بازیکن هوش مصنوعی» در پنل فعالیت‌ها؛ AI حالا کمپ‌فایر هم می‌سازد.) شخصیت/گفتگوی بیشتر، ساخت پایگاه توسط AI، AI در دانجن/باس، ذخیرهٔ تنظیمات AI در منوی بازی.

## Economy: three coins + online market (Cedar, 2026-11-24)
- `Currency`: `coin` = bronze (base unit of all data prices), `silver_coin` = 100 bronze, `gold_coin` = 100 silver = 10,000 bronze. All shop/travel/beacon/death-loss maths go through `Currency.total/pay/give` (change is made automatically). Old `gold_coin` loot rewards became `silver_coin` with the same counts so they do not inflate.
- `MarketSystem` (modules): `CMD_MARKET_LIST/BUY/CANCEL`; anyone lists from the bag at an own unit price (escrow), anyone buys from anywhere, seller is paid at once; state in `flags["market"]`, mirrored to clients. UI: `OnlineMarketUI` (button in the NPC shop panel -> panel id `player_market`).
- `AiMarket`: every AI starts with 100 gold; about one market action per 40 s: reprice stale listings, buy wanted gear/desired items or anything not above market (human listings included), list spare goods at a greed-dependent ask.
- Not done yet: AI taming, AI-to-AI haggling/chat about prices, price history, market fee/tax. 100 gold = 1,000,000 bronze is far more than shop prices (2–60 bronze); tune `START_GOLD` if the AI is too rich.

## Taming (AiTamer)
AI players tame animals the way a person does: pick the nearest easy tameable animal, get the capture tool (petui_collar/petui_snare/saddle) and its food by planner/market, stun with an equippable stun weapon (stone_club) when the species needs it, feed (CMD_TAME_FEED) until ready, then `petui_capture`. Max 3 pets, 10-minute budget per animal. "tame" is a resident activity (chat: رام / tame) and a population activity. Not done: AI riding mounts, feeding/levelling pets, using pets in fights beyond the shared PetSystem.

## Performance (Cedar)
Measured headless on PC, ms per sim tick (budget 50 ms at 20 tps): 0 AI 0.2, 12 AI 3.6, 50 AI 14. Fixes: SolidObstacles uses a spatial grid (was a full scan of all nodes/structures per query, ~3 ms per move), survival caches campfire positions, population join check twice a second, far AIs run at 1/2-1/4 rate. A phone is likely 3-4x slower than this PC, so keep the default population at 12; 50 is for strong devices only.

## Soak findings and fixes (Cedar, colony_soak.gd, seed 7, 2 game days, 12 colonists + AI 3AGHI)
`godot --headless --path . -s tools/soak/colony_soak.gd -- days=2 seed=7 size=12` prints a report every half day (deaths, vitals, houses, market, pets, stuck, ms/tick) and the first deaths with their causes.
- Before: 39 deaths in the first day (wolves/golems while working, thirst, hunger). After: 4 deaths in 2 days, 15 structures, 148 market sales, 0 stuck.
- `AiBrain.safety_reflex` (all AIs): fight when healthy and the odds are fine, otherwise heal and sprint away; the spot is avoided for 6 minutes (`a["danger"]`), unless thirst/hunger forces the risk.
- Thirst: `last_water` memory, search radius up to 360 m, walk back to the last spring or home. Hunger: `_secure_food` buys food on the player market or lets the planner craft/buy it.
- Colony sites: 288 candidate sites scanned; need water within 65 m, calm biome, no hostile creatures, 90 m apart. (Inland water is rare on seed 7: only 10 of 288 sites.)
- Open: pets stay at 0 after 2 days (AiTamer starts but never finishes without supplies: collar/snare need iron or rope, food is not at hand); AI 3AGHI and colonists have no long-term plan beyond hut/bed/field; golems near water still cost a death now and then.
