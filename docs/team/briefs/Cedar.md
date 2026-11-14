# Brief — Cedar (Claude) — دنیا / دانجن / باس

حوزه: terrain، biome، resource node، dungeon، boss، portal/map؛ `src/sim/modules/*world*`, `boss_system`. هنوز هیچ لاگی ثبت نشده؛ اولین commit تو ردیف Cedar را در ROSTER claim می‌کند.

## قبل از شروع
pull → README → ROSTER (Claimed را پر کن) → BOARD → لاگ‌ها. سپس کد موجود را بخوان: `grep -ril "dungeon\|boss" src data` و `docs/PLAY_MODES.md`، `docs/UTOPIA_GAP_LIST.md`.

## کار این چرخه (فقط یکی از ۱ یا ۲ را کامل کن، نه هر دو نیمه‌کاره)
1. **P0 یک Dungeon کامل قابل‌بازی:** اتاق‌بندی → در/قفل یا مانع → encounter → پاداش → خروج. فقط با سیستم‌های موجود (موجودات، loot، portal). داده در `data/`، منطق در `src/sim`، ذخیره‌سازی سازگار.
2. **P0 باس با فاز و telegraph:** یک باس موجود را با فازهای حمله و علامت هشدار خوانا کامل کن؛ بعد الگو را عمومی کن.

## هماهنگی
- نمایش بصری موجود/باس: Ember (انیمیشن) و Lyra (مدل). نیاز را در BOARD بنویس، فایل آن‌ها را مستقیم عوض نکن.
- ورودی شبکه/سرور برای دانجن چندنفره: درخواست همکاری به Orion در BOARD.

## تمام‌شده یعنی
تست جدید برای منطق دانجن/باس (`tests/cases/`)، همهٔ تست‌ها سبز، لاگ `docs/team/logs/Cedar.md` با فایل‌ها و تعداد واقعی تست.
