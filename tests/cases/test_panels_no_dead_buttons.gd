# STATUS: DONE
# PHASE: 6
# DEPENDS: ui/*_ui.gd, net/game_client.gd
# SPEC: Release rule "no dead buttons": every panel builds without errors with a fresh player and every
#   enabled, visible Button / ItemTile in it has at least one connected handler.
extends RefCounted

func run(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	var pair := LoopbackTransport.create_pair()
	var host := GameHost.new(sim, pair[0])
	var client := GameClient.new(pair[1])
	pair[0].start_host(0)
	client.join("Tester", "", 0)
	for i in 10:
		host.update(Simulation.TICK_DT)
		client.transport.poll()
	var panels := {
		"inventory": func(h): var p := InventoryUI.new(); p._ready(); p.bind(client, data); return p,
		"crafting": func(h): var p := CraftingUI.new(); p._ready(); p.bind(client); return p,
		"equipment": func(h): var p := EquipmentUI.new(); p._ready(); p.bind(client, data); return p,
		"pets": func(h): var p := PetsUI.new(); p._ready(); p.bind(client); return p,
		"quests": func(h): var p := QuestUI.new(); p._ready(); p.bind(client, data); return p,
		"skills": func(h): var p := SkillsUI.new(); p._ready(); p.bind(client); return p,
		"codex": func(h): var p := CodexUI.new(); p._ready(); p.bind(client); return p,
		"market": func(h): var p := MarketUI.new(); p._ready(); p.bind(client, data); return p,
		"build": func(h): var p := BuildMenuUI.new(); p._ready(); p.bind(data); return p,
		"activities": func(h): var p := WorldActivitiesUI.new(); p._ready(); p.bind(client); return p,
	}
	var host_node := Control.new()
	for pid in panels:
		var panel: Control = panels[pid].call(host_node)
		var dead: Array = []
		_scan(panel, dead)
		t.check(dead.is_empty(), "panel %s has no dead buttons %s" % [pid, str(dead)])
		panel.queue_free()
	host_node.free()

func _scan(n: Node, dead: Array) -> void:
	if n is BaseButton and not (n is OptionButton):
		var b := n as BaseButton
		if not b.disabled and b.visible and b.get_signal_connection_list("pressed").is_empty() and b.get_signal_connection_list("toggled").is_empty():
			dead.append(b.name + ":" + (b.text if b is Button else ""))
	for c in n.get_children(): _scan(c, dead)
