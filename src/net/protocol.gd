# STATUS: DONE
# PHASE: 0
# DEPENDS:
# SPEC: Wire-level constants shared by every transport. A message is always a Dictionary with a
#   "t" key naming its type. Bump VERSION on any incompatible change; GameHost kicks clients
#   with a different version. Full message table: docs/03_NETWORKING.md.
class_name Protocol
extends RefCounted

const VERSION := 1
const SERVER_PEER_ID := 1

const HELLO := "hello"      # client -> host  {t, v, name, token}
const WELCOME := "welcome"  # host -> client  {t, player_id, snapshot, tick}
const CMD := "cmd"          # client -> host  {t, seq, cmd}
const EVENTS := "events"    # host -> client  {t, events: Array}
const REJECT := "reject"    # host -> client  {t, seq, error}
const KICK := "kick"        # host -> client  {t, reason}
const PING := "ping"        # either way      {t, ts}
const PONG := "pong"        # either way      {t, ts}
