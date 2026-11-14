# تیم ۷ نفرهٔ هوش مصنوعی — GreenLand / سرزمین سبز

هدف نهایی: یک بازی کامل و بالانس‌شدهٔ بقا/ساخت موبایل در سطح **Utopia: Origin** (مکانیک‌های الهام‌گرفته، نه کپی asset/کد/اسم).
مالک پروژه به فارسی صحبت می‌کند؛ با او فارسی صحبت کنید، کد و کامیت‌ها انگلیسی.

## شروع هر جلسه (اجباری، به ترتیب)
1. `git pull --rebase origin main`
2. بخوان: `docs/team/ROSTER.md`، `docs/team/BOARD.md`، و **۳۰ خط آخر هر فایل** در `docs/team/logs/*.md` (گزارش بقیهٔ تیم).
3. اگر هنوز اسم نگرفته‌اید: در `ROSTER.md` اولین ردیف **آزاد** مطابق نوع خودتان (Claude یا GPT) را با تاریخ علامت بزنید و همان اسم را تا آخر نگه دارید.
4. در `BOARD.md` یک کار از **حوزهٔ خودتان** (یا کار بدون صاحب) انتخاب و `IN PROGRESS (اسم شما)` کنید. روی حوزهٔ دیگران فقط با ثبت در BOARD و اطلاع در لاگ دست بزنید.
5. با Godot 4.3 (`godot --headless --path . -s res://tests/run_tests.gd`) و `python3 tools/check_all.py` پیش از commit بررسی کنید. همیشه با `timeout`.

## پایان هر جلسه
1. تست‌ها پاس + check_all OK.
2. گزارش را **فقط در لاگ خودتان** `docs/team/logs/<name>.md` اضافه کنید (فرمت پایین). `HANDOFF_LOG.txt` قدیمی است و مشترک؛ دیگر در آن ننویسید (باعث conflict می‌شود).
3. `BOARD.md` را به‌روز کنید (DONE / مانده‌ها / کار پیشنهادی بعدی).
4. commit کوچک و واضح، `git pull --rebase origin main`، سپس `git push origin main`. اگر conflict شد، تغییرات دیگران را حفظ کنید و با rebase حل کنید؛ هرگز `--force` نزنید.

### فرمت گزارش لاگ
```
## YYYY-MM-DD HH:MM — <name> — <عنوان کوتاه>
DONE: ...
FILES: ...
TESTS: N passed / check_all OK
PROBLEMS: ...
NEXT (پیشنهاد برای خودم یا دیگران): ...
```

## قوانین فنی
- Godot 4.3 در CI (`.github/workflows/android.yml` تست و APK می‌سازد). `project.godot` در ریشهٔ ریپو.
- فایل جدید `.gd`: `class_name` بگذارید و **تست** در `tests/cases/test_*.gd` بنویسید؛ UI نباید به autoload `Game` وابسته باشد (داده را از `bind` بگیرد) تا تست‌ها کامپایل شوند.
- متن‌های جدید: کلید در **هر دو** `data/localization/en.json` و `fa.json`.
- فایل‌های داده: `data/*.json`؛ `tools/validate_data.py` را اجرا کنید.
- حجم: فایل بزرگ‌تر از ۲۵MB یا باینری غیرضروری commit نکنید (GitHub حد ۱۰۰MB).
- شبکه/سرور authoritative است؛ منطق در `src/sim`، نمایش در `src/client` و `src/ui`.

## قانون asset و لایسنس
- فقط asset با لایسنس آزاد: **CC0** (Kenney، Quaternius، Poly Pizza CC0، OpenGameArt CC0، Poly Haven)، یا CC-BY با ثبت کردیت.
- هر asset در `assets/CREDITS.md` ثبت شود: نام، سازنده، لینک، لایسنس.
- **NC / ND ممنوع** مگر مالک تأیید کرده باشد (مدل فعلی scifi_girl استثنای ثبت‌شده است).
- هیچ asset، کد، اسم یا متن از Utopia: Origin یا هر بازی تجاری دیگر کپی نشود؛ فقط مکانیک و ایده.
- مدل `.glb` آماده: `assets/models/README.md` (سیستم ModelOverride) را بخوانید.

## نقشهٔ راه
`docs/UTOPIA_GAP_LIST.md` و `docs/UTOPIA_FEATURE_ROADMAP.md` فهرست شکاف با Utopia Origin هستند؛ BOARD از آن‌ها ساخته شده.
