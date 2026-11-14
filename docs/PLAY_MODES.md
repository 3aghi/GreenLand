# GreenLand Play Modes

## 1) Solo Offline
- One player owns the entire world.
- Progress saves locally (autosave).
- No multiplayer trading, player shops, or cross-player item giveaways are required.
- Goal: survive, build, tame, progress 1–100 alone.

## 2) Local Wi-Fi / Hotspot
- **Host**: creates the map server (hotspot or same Wi-Fi). World lives on the host device.
- **Join**: other phones connect with IP / scan; pick a **username**.
- Same username on the same host restores inventory, character, progress (stable `lan_<user>` id).
- Disconnect → character goes offline (disappears from world) but data stays on host save.
- Rejoin from another phone with the same username → same account.
- If host deletes the map/save → that server world and its accounts are gone.
- Anyone can host their own map and/or join others.

## 3) Online (Utopia Origin style)
- Dedicated servers / server browser (`ServerBrowserUI`).
- Account tokens via AccountStore when available.
- Shared persistent worlds, rankings, etc.

Solo is the primary offline experience; LAN/Online layers reuse the same simulation host.
