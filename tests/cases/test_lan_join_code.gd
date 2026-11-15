extends RefCounted
## Human-friendly LAN map codes are just a validated address/port envelope.
## The host remains authoritative and the joining client still receives its world snapshot.

func run(t: TestCtx) -> void:
	var code := LanSessionCodeUI.format_join_code("192.168.43.1", 47778)
	t.eq(code, "GL1|192.168.43.1|47778", "host map code format is stable")
	var parsed := LanSessionCodeUI.parse_join_code(code)
	t.check(bool(parsed.get("ok", false)), "formatted map code parses")
	t.eq(str(parsed.get("ip", "")), "192.168.43.1", "map code keeps host IPv4")
	t.eq(int(parsed.get("port", 0)), 47778, "map code keeps host port")

	var address_port := LanSessionCodeUI.parse_join_code("192.168.1.20:48000")
	t.check(bool(address_port.get("ok", false)), "manual IP:port remains accepted")
	t.eq(int(address_port.get("port", 0)), 48000, "manual IP:port parses its port")

	var address_only := LanSessionCodeUI.parse_join_code("10.0.0.8")
	t.check(bool(address_only.get("ok", false)), "plain IP keeps default LAN port")
	t.eq(int(address_only.get("port", 0)), 47778, "plain IP uses the existing default port")

	t.check(not bool(LanSessionCodeUI.parse_join_code("GL1|not-an-ip|47778").get("ok", false)), "invalid host address is rejected")
	t.check(not bool(LanSessionCodeUI.parse_join_code("GL1|192.168.1.5|abc").get("ok", false)), "non-numeric port is rejected")
	t.check(not bool(LanSessionCodeUI.parse_join_code("GL1|192.168.1.5|80").get("ok", false)), "ports below the supported LAN range are rejected")
	t.check(not bool(LanSessionCodeUI.parse_join_code("GL1|192.168.1.5|70000").get("ok", false)), "ports above the valid range are rejected")
