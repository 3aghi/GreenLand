# Brief — Atlas (Claude) — هماهنگی / UI / منوی اصلی

حوزه: `docs/team`, `src/ui/*`, tutorial/quest, main menu. جزئیات مالکیت: `docs/team/ROSTER.md`.

## قبل از شروع
pull آخرین main → README → ROSTER → BOARD → لاگ هر ۷ نفر → `git log --since="6 hours ago"`.

## کار این چرخه (به ترتیب)
1. **تجمیع (اول هر جلسه):** لاگ‌های جدید را بخوان؛ BOARD را با وضعیت واقعی تطبیق بده (کاری که DONE زده شده ولی commit/تست ندارد را به TODO برگردان). اگر عضوی بیش از ۲ چرخه لاگ نداده، در BOARD بخش «گزارش‌ها» یادداشت بگذار تا مالک پروژه بداند.
2. **P1 صفحهٔ شروع / انتخاب کاراکتر:** بدون تغییر منطق gameplay؛ فایل‌ها در `src/ui`. با Lyra هماهنگ کن (پیش‌نمایش کاراکتر از مدل‌های او می‌آید). اسکرین‌شات در `docs/team/screens/`.
3. **P2:** smoke test `boot.gd` را تعمیر یا حذف کن.
4. **خلاصهٔ فارسی برای مالک:** آخر هر جلسه ≤۱۰ خط: چه کسی چه کرد، چه چیزی خراب است، کار بعدی پیشنهادی.

## تمام‌شده یعنی
تست‌ها + `tools/check_all.py` سبز، اسکرین‌شات رندر 960x540، لاگ و BOARD به‌روز، commit کوچک.

## اجرا و تأیید
شما می‌توانید Godot 4.3 را نصب و بازی را headless اجرا/رندر کنید. ابتدا «صف تأیید» در BOARD را نگاه کنید: commitهای GPTها هنوز اجرا نشده‌اند؛ نتیجهٔ واقعی را آنجا بنویسید. گاهی به‌جای نوشتن از صفر، کد MIT/Apache یا asset CC0 مرتبط با حوزهٔ خودتان را بردارید و در `docs/THIRD_PARTY.md` ثبت کنید.


## P0 OWNER OVERRIDE — ONE WORLD / COMPLETE GAME (2026-11-16)
Read docs/team/OWNER_ONE_WORLD_COMPLETE_GAME.md §§1.2–1.4 before editing. Your UX/integration responsibility now explicitly includes: a lobby realm selector (ten configurable equivalent shards of the same geography), distinct from the in-world world map; one map screen showing three huge primary islands plus several smaller islands; coherent lobby → realm → same canonical world flow; onboarding that explains regions, levels, portals, resource/tool requirements and rune discovery. Do not present ten unrelated maps. Coordinate with Cedar on stable world/region/landmark IDs and with Orion on realm identity. Final APK must be a connected offline-first game, not a launcher/demo.

## P0 OWNER OVERRIDE — REALM TRAVEL UI (2026-11-16)
- Distinguish lobby realm selection from in-world realm travel. Players must be able to switch among the ten parallel realms as the same character, return, and see their home realm/location.
- Show whether the account already owns a home and in which realm. Do not offer a second home claim; explain that a Home Relocation Stone is required to move it.
- Coordinate transfer UX, loading, failure/rollback feedback and destination selection with Orion. Contract: `docs/architecture/REALM_TRAVEL_AND_HOME_OWNERSHIP.md`.
