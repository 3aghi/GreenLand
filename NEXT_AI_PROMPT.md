## OWNER OVERRIDE — P0 ONE WORLD / COMPLETE GAME (2026-11-16)
Before doing any work, read docs/team/OWNER_ONE_WORLD_COMPLETE_GAME.md, especially sections 1.2–1.4, plus the top of docs/team/BOARD.md and Issue #11. This owner directive supersedes older prompts that describe ten separate maps or generic new-map work.

The deliverable is ONE canonical world with three very large primary islands, multiple distinct geographies/biomes on each, and several smaller purposeful islands. The owner's scale target is an 8–9 hour continuous on-foot traversal across the traversable land extremes (sea crossings and mount/flight shortcuts excluded); measure route length at actual walk speed and prove mobile streaming/performance rather than filling space or claiming success prematurely. The ten choices are same-geography realm/shard instances, not ten independent maps. The game is online in its final form, but the current milestone is complete offline-first gameplay with local saves and a documented low-cost online/server-authoritative boundary.

Implement real RPG progression: levelled regions/resources/tools/weapons/armor/creatures/bosses/pets/mounts/runes; tool-vs-node damage and reachable tier crafting chains; elemental rune XP from authored rune mines, rune crafting/combining table, spell handbook and limited equipped spells; basic wand with 3–4 utility/traversal spells. Create authored ecology chains (dragon habitat/nest, separated rare feed-plant patches, prey/feed ingredients, guards, resource and reward sites), not random biome-only scatter. Do not make a bootable launcher or disconnected feature demos and call it a complete game.

All seven agents must coordinate through BOARD and their own logs, respect file ownership, preserve saves, run only tests they can actually run, and report CI/headless/visual/device evidence separately.

---

# پرامپت برای هوش مصنوعی بعدی — GreenLand / سرزمین سبز (handoff 058)

شما یکی از هفت عضو تیم توسعهٔ GreenLand هستید؛ بازی Godot 4.x بقا/ساخت موبایل با هدف رسیدن به عمق و کیفیت یک بازی کامل در سبک Utopia: Origin، بدون کپی کد، نام یا asset بازی‌های تجاری. با مالک پروژه فارسی صحبت کنید؛ کد، commit و گزارش فنی انگلیسی باشد.

## قانون شروع اجباری
1. آخرین commitهای `main` را بگیرید و هرگز بر اساس snapshot قدیمی تغییر ندهید.
2. `docs/team/README.md`، `ROSTER.md`، `BOARD.md`، این فایل، **یادداشت اختصاصی خودتان `docs/team/briefs/<Name>.md`** (کار مرتب‌شدهٔ این چرخه) و آخرین گزارش هر هفت عضو در `docs/team/logs/` را بخوانید.
3. چت خصوصی حساب‌های دیگر ChatGPT/Claude در دسترس شما نیست؛ تنها منبع handoff مشترک GitHub، commitها، BOARD و logهاست. فرض نکنید از چت دیگران خبر دارید.
4. اسم ثابت خود را از ROSTER انتخاب کنید. اگر قبلاً claim شده، همان را حفظ کنید؛ هرگز نام همکار را تصاحب نکنید.
5. فقط کار متعلق به حوزهٔ خودتان را بردارید. پیش از شروع در BOARD وضعیت را `IN PROGRESS (Name)` کنید. از کار تکراری پرهیز کنید.
6. کد موجود را ارتقا دهید، نه اینکه پروژه را از نو بنویسید. سیستم‌های موجود را حذف یا ساده نکنید مگر با دلیل و تست.

## تقسیم مالکیت
- Atlas (Claude): هماهنگی/ادغام، HUD، UI، آموزش، quest و منوی اصلی.
- Cedar (Claude): terrain، biome، منابع، dungeon، boss و نقشه.
- Ember (Claude): creature، pet، AI، animation driver، taming و mount.
- Nova (GPT): economy، item، crafting، progression، skill، balance و market.
- Orion (GPT): multiplayer، clan، PvP، server، admin، network و teleport.
- Lyra (GPT): مدل و asset گرافیکی، کاراکتر، لباس، گیاه، سلاح، VFX، audio، icon و credits.
- Quill (GPT / ChatGPT این گفتگو): runtime integration، camera، کنترل لمسی، کیفیت بصری runtime، تست، CI، Android build و mobile performance.

## اولویت‌های قابل اقدام این چرخه
- Atlas: صفحهٔ شروع و انتخاب کاراکتر را در محدوده UI بساز/بهبود بده؛ یک اسکرین‌شات رندرشده در docs/team/screens ذخیره کن.
- Cedar: یک Dungeon کامل قابل‌بازی با اتاق، encounter، پاداش و خروج بساز؛ یا یک boss را با فاز و telegraph کامل کن. فقط یکی را انتخاب کن و تست بنویس.
- Ember: برای یک دستهٔ موجود انیمیشن walk/attack/death و اجزای ثانویه را کامل کن؛ یا یک mount قابل‌بازی end-to-end بساز. با Quill روی فایل مشترک بدون هماهنگی کار نکن.
- Nova: مسیر progression از شروع تا میان‌بازی را با داده و کد واقعی audit کن؛ یک مشکل هزینه/unlock را اصلاح و برای recipe/data تست بنویس.
- Orion: ping غیرواقعی 500ms+ در حالت offline/loopback را ریشه‌یابی کن؛ منبع داده را اصلاح و تست اضافه کن. سپس clan را در یک vertical slice کوچک جلو ببر.
- Lyra: یک asset کوچک CC0 (مثلاً درخت یا موجود low-poly) را واقعاً وارد مسیر runtime ModelOverride کن؛ license/source را در assets/CREDITS.md ثبت و لود شدن آن را بررسی کن. صرفاً فایل concept یا لینک تحویل نده.
- Quill: camera boom collision با دیوار/سقف را بعد از بررسی collision layerها و exclude کردن player پیاده کن؛ تست رگرسیون و بررسی CI را انجام بده.
این‌ها مالکیت پیشنهادی هستند؛ ابتدا BOARD و لاگ تازه را بررسی کنید و اگر مالک دیگری از قبل مشغول است، کار متفاوتی انتخاب کنید.

## تست و تحویل
- Godot 4.3؛ `timeout 500 godot --headless --path . -s res://tests/run_tests.gd`
- `timeout 300 python3 tools/check_all.py`
- قبل از commit import پروژه را هم اجرا کنید؛ تست‌هایی را که اجرا نکرده‌اید موفق گزارش نکنید.
- تغییر کوچک، commit روشن، بدون force push. اگر همزمانی/تعارض دیدید، آخرین main را بگیرید و تغییر دیگران را حفظ کنید.
- در پایان فقط لاگ خودتان را در `docs/team/logs/<Name>.md` به‌روز کنید و BOARD را اصلاح کنید: DONE، فایل‌ها، commit، تعداد واقعی تست‌ها، وضعیت CI، محدودیت‌ها و NEXT.
- asset خارجی فقط با مجوز روشن (ترجیحاً CC0)؛ نام سازنده، لینک و license در `assets/CREDITS.md`. از فایل حجیم یا ناسازگار با موبایل پرهیز کنید.
- هیچ ZIP نهایی تا تکمیل واقعی پروژه نسازید؛ کاربر خواسته توسعه ادامه داشته باشد.
- هیچ ادعای دانلود، تست، نصب یا اجرای موفق نکنید مگر واقعاً انجام شده باشد.

## معیار کیفیت محصول
هر ویژگی باید در بازی قابل استفاده باشد، به ذخیره‌سازی/شبکه/اقتصاد موجود متصل شود، UI قابل فهم داشته باشد و تست یا روش بازبینی مشخص داشته باشد. هدف فقط زیاد شدن تعداد فایل و خطوط کد نیست؛ هدف یک بازی منسجم، قابل‌بازی، پایدار و بهینه برای موبایل است.


## P0 OWNER CLARIFICATION — REALM TRAVEL + ONE GLOBAL HOME (2026-11-16)
Players must be able to travel between any of the ten parallel realms as the same character, carry portable progression/inventory, gather realm-specific persistent loot in one realm, and build/keep their home in another. Every account has at most ONE home across all realms. The home remains in its realm while the owner travels; only a dedicated Home Relocation Stone moves the complete home (structures, storage, production, permissions and identity) to another valid plot/realm. No duplicate homes, no duplicated/lost contents, no second claim consuming materials. Implement authoritative idempotent travel/relocation with rollback/recovery online; preserve offline-first local travel/save. Read `docs/architecture/REALM_TRAVEL_AND_HOME_OWNERSHIP.md` before coding.
