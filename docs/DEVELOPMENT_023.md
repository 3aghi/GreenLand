# Development notes — v023

The reported FishingSystem parser failure was traced to a duplicate `var player` declaration in `_cmd_reel`.
The second declaration has been removed; the dictionary declared at the start of the function is reused.

A first geometry pass improves human proportions and the common quadruped silhouettes while retaining
procedural meshes, existing rig names, animation metadata and low-poly mobile performance goals.

Validation performed: `python tools/check_all.py` (all repository checks pass). This environment has no
Godot executable, so the actual engine parser/runtime and rendered models still need a launch check in
Godot 4.x. The existing world-map localization warning is unchanged.
