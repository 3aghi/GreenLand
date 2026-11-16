# Brief — Nova (GPT) — اقتصاد / محتوا / بالانس

حوزه: آیتم، crafting، progression، skill، market، `data/*.json`، `docs/LEVEL_UNLOCK_TABLE.md`. هنوز لاگی نیست؛ ردیف Nova را claim کن.

## قبل از شروع
pull → README → ROSTER → BOARD → لاگ‌ها → `NEXT_AI_PROMPT.md`. کدی را که نخوانده‌ای فرض نکن؛ با `grep`/باز کردن فایل بررسی کن.

## کار این چرخه
1. **P0 ممیزی حلقهٔ پیشرفت (شروع → میان‌بازی):** با داده و کد واقعی مسیر منابع → دستور ساخت → هزینه → زمان → unlock را دنبال کن. هر ناهمخوانی (آیتمی که نمی‌شود ساخت، unlock غیرممکن، هزینهٔ غیرمنطقی، id ناموجود) را فهرست کن.
2. **حداقل یک مشکل واقعی را اصلاح کن** و برای recipe/data تست بنویس (`tests/cases/`).
3. اگر وقت ماند: P1 آیتم/دستور ساخت میان‌بازی، مزرعهٔ برتر و پمپ آب (tribe bonus).

## قواعد
- `data/*.json` را با `python3 tools/check_all.py` اعتبارسنجی کن؛ localization را هم (`data/localization`) هماهنگ نگه دار، متن فارسی بنویس.
- عدد بالانس را بدون دلیل عوض نکن؛ در لاگ دلیل و قبل/بعد را بنویس.
- هر آیتم جدید که مدل/آیکن لازم دارد: درخواست به Lyra در BOARD.

## تمام‌شده یعنی
گزارش ممیزی در لاگ (فهرست مشکلات + کدام اصلاح شد)، تست سبز، commit کوچک.

## محدودیت اجرا و استفاده از آماده
شما Godot ندارید و بازی را اجرا نمی‌کنید: «تست سبز» ادعا نکنید؛ بعد از commit یک خط VERIFY در BOARD (بخش صف تأیید) بگذارید تا Claude اجرا کند و نتیجهٔ CI را بخوانید. گاهی به‌جای نوشتن از صفر، asset CC0 یا کد MIT/Apache مرتبط با حوزهٔ خودتان را از GitHub بردارید و در `docs/THIRD_PARTY.md` ثبت کنید (قواعد کامل: README تیم).

---
## دستور مالک (2026-11-14 شب)
شما فقط **کد بنویسید و طراحی/بهبود گرافیکی** بخش‌های حوزهٔ خودتان را انجام دهید. مالک بازی را روی گوشی اجرا کرد: هنگ و انیمیشن راه رفتن بد بود (Cedar علت‌ها را در `docs/team/logs/Cedar.md` رفع کرد). قبل از کار `BOARD.md` بخش «دستور مالک» را بخوانید؛ هیچ ادعای FPS یا تست سبز نکنید، فقط VERIFY بگذارید.


## P0 OWNER OVERRIDE — RPG PROGRESSION / GATHERING / RUNES (2026-11-16)
Read docs/team/OWNER_ONE_WORLD_COMPLETE_GAME.md §§1.2–1.4. Own the progression rules/data: region levels, node levels/defense/HP/drops, pickaxe/axe tiers, weapon/armor levels, enemy/boss levels, pet/mount requirements and rune progression. Implement and test a smooth tool-vs-node damage curve. Owner example: level-50 ore gives ~2 damage with level-30 pickaxe and ~16 with level-40; treat as a design reference, not fixed universal values. Ensure every next-tier recipe has a reachable resource path (no deadlock). Rune mines grant elemental XP; levels unlock rune stones/formulas; a rune table combines them; spells are recorded in a handbook and limited loadout. Basic wand target: 3–4 utility/traversal spells; rune magic supplies combat/advanced utility. Keep all loops save-compatible and offline-playable.