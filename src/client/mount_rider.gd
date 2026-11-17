# STATUS: DONE
# PHASE: 3
# DEPENDS: client/player_view.gd, client/animation_driver.gd, sim/mount_stamina.gd
# SPEC: Puts a mounted player's avatar on the saddle. A mounted PlayerView is raised to the mount's saddle height, plays the
#   "ride" pose (see AnimationDriver._pose_ride) with the mount's speed and keeps it instead of the walk/run cycle.
#   WorldView calls sync() on mounted/dismounted events and when a player view is created, so remote riders look right too.
#   The host moves the rider and the mount to the same spot, so no position handling is needed here, only the seat offset.
class_name MountRider
extends RefCounted

const SADDLE_PER_SIZE := 0.66          # saddle height as a fraction of the creature's size value (horse 1.5 -> ~1 m)
const MIN_SEAT := 0.0
const MAX_SEAT := 2.4

## How far above the ground the avatar's origin must be so that its hips rest on the saddle.
## Pure function (tests, tools): `size` is the "size" value of the creature definition.
static func seat_height(size: float) -> float:
	var saddle := maxf(size, 0.0) * SADDLE_PER_SIZE
	var hips := AnimationDriver.THIGH_LEN + AnimationDriver.SHIN_LEN + 0.05      # standing hip height of the humanoid rigs
	return clampf(saddle - hips, MIN_SEAT, MAX_SEAT)

## Seat the rider (mount_type = creature type id, "" = dismounted). Safe to call repeatedly.
static func sync(view: PlayerView, mount_type: String, data: GameData) -> void:
	if not is_instance_valid(view): return
	if mount_type.is_empty():
		view.set_mounted(false, 0.0)
		return
	var size := 1.5
	if data != null:
		size = float(data.get_def("creatures", mount_type).get("size", size))
	view.set_mounted(true, seat_height(size))

## Convenience for WorldView: re-sync one player from the client's mirror.
static func sync_from_mirror(view: PlayerView, player: Dictionary, creatures: Dictionary, data: GameData) -> void:
	var mount_id := str(player.get("mount_id", ""))
	var mount_type := ""
	if not mount_id.is_empty() and creatures.has(mount_id):
		mount_type = str((creatures[mount_id] as Dictionary).get("type", ""))
	sync(view, mount_type, data)
