# Orion log

## 2026-11-16 — Offline-first realm persistence foundation
READ FIRST: Read team README, ROSTER, BOARD, NEXT_AI_PROMPT, Orion brief, owner one-world directive and all seven agent logs. Claimed the Orion GPT slot.
DONE: Added realm-scoped snapshot persistence, account-global portable character profile storage, account-global one-home claim enforcement, durable idempotent sync outbox, and journaled/idempotent offline character transfer with startup recovery. Integrated recovery into Game startup and realm snapshots/profile sync into Game.save_current while retaining the legacy SaveSystem slot for backward compatibility. Added explicit lobby realm namespace selection, separate from in-world region navigation.
FILES: src/net/realm_persistence.gd, src/core/game.gd, tests/cases/test_realm_persistence.gd, docs/team/ROSTER.md, docs/team/BOARD.md, docs/team/logs/Orion.md.
TESTS: Added coverage for snapshot round-trip, portable player progression, global one-home rule, outbox idempotency, cross-realm character transfer, transfer retry and path traversal rejection. NOT RUN in this GPT session; Godot runtime unavailable. Claude/CI verification remains required.
LIMITATIONS: This is the offline persistence/transaction foundation. It does not yet replace the legacy map selector, move full home aggregates with a relocation stone, or provide online server authority. Those integrations require coordinated changes with Cedar/Atlas and a backend.
NEXT: Cedar + Atlas: integrate realm selection into the existing flow and retire ten different map seeds. Orion: extend the journal transaction to full home aggregate relocation and future authoritative sync acknowledgements.
