# Android build and runtime validation

## Local debug export

1. Install Godot 4.3–4.7 (or the matching 4.x patch used by the project) with Android export templates.
2. Install Android SDK command-line tools and configure the SDK/JDK paths in Godot Editor → Editor Settings → Export → Android.
3. Open this project, let the editor import resources, then run `scenes/main.tscn`.
4. Run the automated script with `godot --headless --path . -s res://tests/run_tests.gd`.
5. Export using the `Android` preset. The debug artifact path is `build/GreenLand.apk`.

The preset targets arm64-v8a and requests Internet/network-state access for LAN/online sessions. It does not embed a release keystore. Configure a private release keystore outside source control before producing a Play Store/release APK.

## Dedicated server

Run the separate headless scene with Godot 4.3–4.7:

`godot --headless --path . res://scenes/server.tscn -- --server --port 7777 --world world1`

Optional environment variables: `GREENLAND_PORT`, `GREENLAND_WORLD`, `GREENLAND_ADMIN_TOKEN`. A `user://server.cfg` file can also define server settings. World snapshots are stored atomically below `user://worlds/`.

The dedicated server validates bearer tokens using its local `AccountStore`. For private testing, create an account and issue a token with one-shot CLI commands (the server exits after printing the JSON result): `godot --headless --path . res://scenes/server.tscn -- --create-account player1 StrongPassword123` and `godot --headless --path . res://scenes/server.tscn -- --issue-token player1 StrongPassword123`. Treat the five-minute one-time token as a secret. The ENet game transport itself is not encrypted; for public deployments, use a VPN/encrypted tunnel or add a reviewed transport-encryption layer before exposing the server to the internet. The client `AuthClient` supports an external HTTPS authentication endpoint; no public auth web service is bundled. The endpoint contract is `POST /register` and `POST /login` with JSON `{ "username": "…", "password": "…" }`; successful login returns `{ "ok": true, "token": "…", "account_id": "…", "username": "…" }`, and successful registration returns `{ "ok": true, "account_id": "…", "username": "…" }`. For a private test server, an administrator can create an account and issue a token through `DedicatedServer.admin.execute(admin_token, "register username password")` and `login username password`, then paste that token into the online browser UI. Do not expose the admin token or use HTTP for production credentials.

## LAN / hotspot

Host and join on the same Wi-Fi or phone hotspot from the Local Wi-Fi / Hotspot menu. UDP discovery uses port 47777; game traffic uses the selected ENet port (default 47778). Some Android devices or hotspot configurations block broadcast discovery. In that case enter the host phone's local IP manually.

## Validation status

Static validation is available through `python tools/check_all.py`. The authoring environment used for this handoff did not contain a Godot executable, so no editor import, scene launch, automated GDScript run, Android export or device test has been claimed. The GitHub Actions workflow performs those checks when run in a configured runner.
