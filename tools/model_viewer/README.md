# مدل‌بین سرزمین سبز (Model Viewer)
نمایشگر مدل‌های سه‌بعدی (.glb/.vrm) با جستجو، فیلتر، انیمیشن، سیم‌کشی و ستاره‌زدن برای کپی فهرست مسیرها.
جایگزین `tools/3d-gallery` (PR #28 کوئیل) که با مخزن خصوصی کار نمی‌کرد (raw.githubusercontent بدون توکن = 404).

اجرای محلی (همهٔ ۸۷۵ مدل):  `python3 tools/model_viewer/serve.py` و باز کردن `http://<ip>:8000/tools/model_viewer/`
ساخت manifest دستی: `python3 tools/model_viewer/build_manifest.py --help`
نسخهٔ آنلاین: Artifact با مدل‌های `assets/` (base64، بدون فایل‌های >۱۲MB).
