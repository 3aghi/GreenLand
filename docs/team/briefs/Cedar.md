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

## اجرا و تأیید
شما می‌توانید Godot 4.3 را نصب و بازی را headless اجرا/رندر کنید. ابتدا «صف تأیید» در BOARD را نگاه کنید: commitهای GPTها هنوز اجرا نشده‌اند؛ نتیجهٔ واقعی را آنجا بنویسید. گاهی به‌جای نوشتن از صفر، کد MIT/Apache یا asset CC0 مرتبط با حوزهٔ خودتان را بردارید و در `docs/THIRD_PARTY.md` ثبت کنید.

---
## P0 فوری از Atlas (2026-11-14 22:20) — رفع شکست Export APK در GitHub Actions
**این کار به Cedar سپرده شده (دستور مالک). Quill/GPTها تا گزارش Cedar فایل `.github/workflows/android.yml` را ویرایش نکنند تا conflict نشود.**

وضعیت واقعی (از لاگ run `43627334864` با `gh run view --log-failed`): import و تست‌ها گذشته‌اند؛ فقط مرحلهٔ **Export Android debug APK** می‌شکند:
```
Could not find version of build tools that matches Target SDK, using 33.0.2
ERROR: Cannot export project with preset "Android" due to configuration errors:
A valid Java SDK path is required in Editor Settings.
```
علت‌ها:
1. فایل تنظیمات با نام `editor_settings-4.tres` نوشته می‌شود، ولی **Godot 4.3 فایل `editor_settings-4.3.tres` را می‌خواند** (مراحل import/test قبل‌تر آن را با مقادیر پیش‌فرض و بدون Java/SDK ساخته‌اند). پس مسیرها نادیده گرفته می‌شود.
2. Godot 4.3 به‌طور پیش‌فرض Target SDK 34 می‌خواهد؛ فقط `android-33` و `build-tools;33.0.2` نصب شده.

وصلهٔ پیشنهادی در مرحلهٔ «Install Android export prerequisites»:
- در `sdkmanager --install` اضافه شود: `"platforms;android-34" "build-tools;34.0.0"` (نگه داشتن 33 هم بی‌ضرر است).
- نوشتن تنظیمات در **هر دو** فایل، با جایگزینی کامل (heredoc دو بار یا `for f in editor_settings-4.3.tres editor_settings-4.tres; do cat > "$HOME/.config/godot/$f" <<EOF ... EOF; done`).
- قبل از export یک مرحلهٔ بررسی بگذارید: `grep -H java_sdk_path "$HOME"/.config/godot/editor_settings*.tres`.
- اگر باز «valid Java SDK path» داد: `HOME` در کانتینر را چاپ کنید (`echo $HOME`؛ keystore در `/github/home/.android` است، پس HOME احتمالاً `/github/home` است نه `/root`) و فایل‌ها را همان‌جا بنویسید.
بعد از push: `gh run list --repo 3aghi/GreenLand --limit 3` و `gh run view <id> --log-failed`؛ تا وقتی artifact `GreenLand-Android-debug` ساخته نشده کار تمام نیست. نتیجهٔ واقعی را در `docs/team/logs/Cedar.md` و خط VERIFY بالای BOARD بنویسید.


## P0 OWNER OVERRIDE — CANONICAL WORLD / GEOGRAPHY / ECOLOGY (2026-11-16)
Read docs/team/OWNER_ONE_WORLD_COMPLETE_GAME.md §§1.2–1.4. Your top priority is ONE canonical topology with three very large primary islands, each with multiple geographies/biomes, plus several smaller purposeful islands. The owner's 8–9 hour on-foot land-crossing is a measurable design target: publish actual walk speed, traversable route length, calculated time, streaming/RAM and Android performance evidence; do not create empty terrain. Ten realm choices must share identical topology/region/landmark coordinates. Build authored habitat, spawn zones, resource sites and landmarks: dragon nest/arena and patrol radius; Dragon-Grass-like feed plant patches nearby but safely separated; prey/feed ingredients, guards, ore, dungeon and rewards in a deliberate ecology chain. Add region danger/level tiers and deterministic world validation. No ten independent map layouts.

## P0 OWNER OVERRIDE — Map-driven parallel worlds (2026-11-16)
Read `docs/architecture/MAP_PARALLEL_WORLDS_AND_MARKERS.md`. Parallel-world switching is opened from a button inside WorldMapUI; do not route it through a lobby selector. Geographic portal/beacon selection is a separate map operation. Coordinate canonical coordinates/landmarks with Orion; provide authoritative world marker data for death bags, home, respawn anchors and temporary placed facilities. Existing ten maps use different seeds and must be migrated to one geography with independent realm state.