# STATUS: DONE
# PHASE: 6
# DEPENDS: core/settings_store.gd
# SPEC: Player appearance choices (hair style/colour, skin tone, eye colour, ear shape) stored as small
#   integers, persisted in SettingsStore section "character", and packed into the existing network
#   "outfit" string as "<outfit_id>#h<style>c<color>s<skin>e<eyes>r<ears>" (D031: no protocol change).
# API:
#   static func from_settings(gender) -> Dictionary        # {"hair_style","hair_color","skin","eyes","ears"} (ints)
#   static func save(look: Dictionary) -> void
#   static func encode(outfit_id: String, look: Dictionary) -> String      # "royalty#h1c4s0e6r1"
#   static func decode(packed: String) -> Dictionary                       # {"outfit": String, "look": Dictionary or {} when absent}
#   static func current_packed(gender: String = "") -> String               # outfit + look from SettingsStore
class_name CharacterLook
extends RefCounted

const KEYS := ["hair_style", "hair_color", "skin", "eyes", "ears", "tone", "wear"]
const CODES := {"hair_style": "h", "hair_color": "c", "skin": "s", "eyes": "e", "ears": "r", "tone": "t", "wear": "w"}
## Owner hero (Lyra) cosmetics: "tone" = skin-tone slider 0..100, "wear" = bitmask of garments (see GARMENTS). Default: bra + briefs.
const GARMENTS := ["bra_pushup", "top_crop", "skirt_mini", "shorts", "stockings", "briefs", "boots"]
const DEFAULT_WEAR := 33

static func defaults(gender: String) -> Dictionary:
	var table := CharacterBuilder.look_options()
	var all: Dictionary = table.get("defaults", {})
	var d: Dictionary = (all.get("female" if gender == "female" else "male", {}) as Dictionary).duplicate()
	for k in KEYS:
		d[k] = int(d.get(k, 0))
	d["tone"] = 30; d["wear"] = DEFAULT_WEAR
	return d

static func from_settings(gender: String) -> Dictionary:
	var d := defaults(gender)
	for k in KEYS:
		d[k] = int(SettingsStore.get_value("character", "look_%s_%s" % [gender, k], int(d[k])))
	d["tone"] = clampi(roundi(float(SettingsStore.get_value("character", "skin_tone", 0.3)) * 100.0), 0, 100)
	return d

static func save(gender: String, look: Dictionary) -> void:
	for k in KEYS:
		if look.has(k): SettingsStore.set_value("character", "look_%s_%s" % [gender, k], int(look[k]))

static func encode(outfit_id: String, look: Dictionary) -> String:
	var s := outfit_id + "#"
	for k in KEYS:
		s += "%s%d" % [CODES[k], clampi(int(look.get(k, 0)), 0, 127)]
	return s

static func decode(packed: String) -> Dictionary:
	var parts := packed.split("#", false, 1)
	var outfit := parts[0] if parts.size() > 0 else "starter"
	var look := {}
	if parts.size() > 1:
		var code := parts[1]
		var i := 0
		while i < code.length():
			var letter := code.substr(i, 1)
			var j := i + 1
			var digits := ""
			while j < code.length() and code.substr(j, 1).is_valid_int():
				digits += code.substr(j, 1)
				j += 1
			for k in KEYS:
				if CODES[k] == letter and not digits.is_empty(): look[k] = int(digits)
			i = j
	return {"outfit": outfit, "look": look}

static func current_packed(gender: String = "") -> String:
	var g := gender if not gender.is_empty() else str(SettingsStore.get_value("character", "gender", "male"))
	var outfit := str(SettingsStore.get_value("character", "outfit", "starter"))
	var hero := OwnerHeroes.selected_id()
	if hero != "":
		g = OwnerHeroes.gender_of(hero, g)
		outfit = OwnerHeroes.outfit_for(hero)
	return encode(outfit, from_settings(g))
