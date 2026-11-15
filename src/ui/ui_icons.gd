# STATUS: DONE
# PHASE: 6
# DEPENDS:
# SPEC: Original vector pictograms drawn with CanvasItem primitives (no texture files needed).
#   Call UiIcons.draw(self, kind, centre, half_size, colour) from inside a _draw() override.
# KINDS: sword wing hammer paw balloon chat chat_group house list flower heart drumstick drop backpack
#   swap horseshoe eye mail shield shield_x burst beasts speaker scales pickaxe axe bow armor gem apple
#   coin arrow hand chevrons crosshair bag map scroll
# NOTES: Original art only. Never copy another game's icon artwork; keep shapes generic.
class_name UiIcons
extends RefCounted

static func draw(ci: CanvasItem, kind: String, c: Vector2, r: float, col: Color) -> void:
	match kind:
		"sword": _sword(ci, c, r, col)
		"wing": _wing(ci, c, r, col)
		"hammer": _hammer(ci, c, r, col)
		"paw": _paw(ci, c, r, col)
		"balloon": _balloon(ci, c, r, col)
		"chat": _chat(ci, c, r, col, false)
		"chat_group": _chat(ci, c, r, col, true)
		"house", "home": _house(ci, c, r, col)
		"chest": _chest_icon(ci, c, r, col)
		"list": _list(ci, c, r, col)
		"flower": _flower(ci, c, r, col)
		"heart": _heart(ci, c, r, col)
		"drumstick": _drumstick(ci, c, r, col)
		"drop": _drop(ci, c, r, col)
		"backpack", "bag": _backpack(ci, c, r, col)
		"swap": _swap(ci, c, r, col)
		"horseshoe": _horseshoe(ci, c, r, col)
		"eye": _eye(ci, c, r, col)
		"mail": _mail(ci, c, r, col)
		"shield": _shield(ci, c, r, col, false)
		"shield_x": _shield(ci, c, r, col, true)
		"burst": _burst(ci, c, r, col)
		"beasts": _beasts(ci, c, r, col)
		"speaker": _speaker(ci, c, r, col)
		"scales": _scales(ci, c, r, col)
		"pickaxe": _pickaxe(ci, c, r, col)
		"axe": _axe(ci, c, r, col)
		"bow": _bow(ci, c, r, col)
		"armor": _armor(ci, c, r, col)
		"gem": _gem(ci, c, r, col)
		"apple": _apple(ci, c, r, col)
		"coin": _coin(ci, c, r, col)
		"arrow": _arrow(ci, c, r, col)
		"hand": _hand(ci, c, r, col)
		"chevrons": _chevrons(ci, c, r, col)
		"crosshair": _crosshair(ci, c, r, col)
		"map": _map(ci, c, r, col)
		"scroll": _scroll(ci, c, r, col)
		"leaf": _leaf(ci, c, r, col)
		"mushroom": _mushroom(ci, c, r, col)
		"fish": _fish(ci, c, r, col)
		"ore": _ore(ci, c, r, col)
		"stone": _stone(ci, c, r, col)
		"wood": _wood(ci, c, r, col)
		"crystal": _crystal(ci, c, r, col)
		"shell": _shell(ci, c, r, col)
		"feather": _feather(ci, c, r, col)
		"egg": _egg(ci, c, r, col)
		"bottle": _bottle(ci, c, r, col)
		"grain": _grain(ci, c, r, col)
		"dragon": _dragon(ci, c, r, col)
		"helmet": _helmet(ci, c, r, col)
		"boots": _boots(ci, c, r, col)
		"chestplate": _chestplate(ci, c, r, col)
		"gloves": _gloves(ci, c, r, col)
		"potion": _potion(ci, c, r, col)
		"bread": _bread(ci, c, r, col)
		"berries": _berries(ci, c, r, col)
		"campfire", "furnace": _campfire(ci, c, r, col)
		"tent": _tent(ci, c, r, col)
		"boat": _boat(ci, c, r, col)
		"horse": _horse(ci, c, r, col)
		"mountain": _mountain(ci, c, r, col)
		"compass": _compass(ci, c, r, col)
		"trophy": _trophy(ci, c, r, col)
		"crown": _crown(ci, c, r, col)
		"key": _key(ci, c, r, col)
		"lock": _lock(ci, c, r, col)
		"clock": _clock_icon(ci, c, r, col)
		"lightning": _lightning(ci, c, r, col)
		"fire": _fire(ci, c, r, col)
		"snowflake": _snowflake(ci, c, r, col)
		"water": _water(ci, c, r, col)
		"fishing_rod": _fishing_rod(ci, c, r, col)
		"anvil", "workbench": _anvil(ci, c, r, col)
		"gear", "windmill": _gear(ci, c, r, col)
		"star": _star(ci, c, r, col)
		"quest": _quest(ci, c, r, col)
		"portal", "dungeon": _portal(ci, c, r, col)
		"skull": _skull(ci, c, r, col)
		"shield_round": _shield_round(ci, c, r, col)
		"bed": _bed(ci, c, r, col)
		"door": _door(ci, c, r, col)
		"tree": _tree(ci, c, r, col)
		"cooking_pot": _cooking_pot(ci, c, r, col)
		"basket": _basket(ci, c, r, col)
		"market": _market(ci, c, r, col)
		"guild": _guild(ci, c, r, col)
		"paw": _paw(ci, c, r, col)
		"sun": _sun(ci, c, r, col)
		"moon": _moon(ci, c, r, col)
		"rain": _rain(ci, c, r, col)
		"wind": _wind(ci, c, r, col)
		"book": _book(ci, c, r, col)
		"bag": _bag(ci, c, r, col)
		"anchor": _anchor(ci, c, r, col)
		"magic": _magic(ci, c, r, col)
		"heart_pulse": _heart_pulse(ci, c, r, col)
		"shovel": _shovel(ci, c, r, col)
		"sickle": _sickle(ci, c, r, col)
		"spear": _spear(ci, c, r, col)
		"bell": _bell(ci, c, r, col)
		"ring": _ring_icon(ci, c, r, col)
		_: ci.draw_circle(c, r * 0.4, col)

## Picks the most specific glyph for an item (falls back to its category icon).
static func item_icon(item_id: String, category: String = "material") -> String:
	var id := item_id.to_lower()
	# Specific silhouettes keep inventory items distinguishable even while the 3D art is placeholder quality.
	if id.contains("dragon") or id.contains("drake") or id.contains("wyrm"): return "dragon"
	if id.contains("helmet") or id.contains("helm") or id.contains("cap"): return "helmet"
	if id.contains("boot") or id.contains("sabatons"): return "boots"
	if id.contains("armor") or id.contains("vest") or id.contains("tunic") or id.contains("cuirass") or id.contains("plate") or id.contains("greaves"): return "chestplate"
	if id.contains("glove") or id.contains("gauntlet"): return "gloves"
	if id.contains("shield"): return "shield_round"
	if id.contains("potion") or id.contains("tonic") or id.contains("elixir") or id.contains("milk") or id.contains("water") or id.contains("juice"): return "potion"
	if id.contains("bread") or id.contains("pie") or id.contains("toast") or id.contains("bun"): return "bread"
	if id.contains("berry") or id.contains("jam"): return "berries"
	if id.contains("campfire") or id.contains("torch"): return "campfire"
	if id.contains("tent") or id.contains("shelter"): return "tent"
	if id.contains("raft") or id.contains("boat") or id.contains("ship"): return "boat"
	if id.contains("horse") or id.contains("saddle") or id.contains("stag"): return "horse"
	if id.contains("compass"): return "compass"
	if id.contains("trophy"): return "trophy"
	if id.contains("crown") or id.contains("royal"): return "crown"
	if id.contains("key"): return "key"
	if id.contains("lock"): return "lock"
	if id.contains("lightning") or id.contains("storm"): return "lightning"
	if id.contains("snow") or id.contains("frost") or id.contains("ice"): return "snowflake"
	if id.contains("fishing_rod") or id.contains("lure") or id.contains("bait"): return "fishing_rod"
	if id.contains("anvil") or id.contains("forge"): return "anvil"
	if id.contains("gear") or id.contains("mechanism"): return "gear"
	if id.contains("portal") or id.contains("beacon"): return "portal"
	if id.contains("bed") or id.contains("sleeping_bag"): return "bed"
	if id.contains("door") or id.contains("wall") or id.contains("roof") or id.contains("stairs"): return "door"
	if id.contains("tree") or id.contains("sapling") or id.contains("seed") or id.contains("wood"): return "tree"
	if id.contains("pot") or id.contains("stew") or id.contains("soup"): return "cooking_pot"
	if id.contains("basket") or id.contains("harvest"): return "basket"
	if id.contains("market") or id.contains("trade"): return "market"
	if id.contains("guild") or id.contains("union"): return "guild"
	if id.contains("pet") or id.contains("paw"): return "paw"
	if id.contains("book") or id.contains("recipe"): return "book"
	if id.contains("bag") or id.contains("pouch") or id.contains("satchel"): return "bag"
	if id.contains("anchor") or id.contains("dock"): return "anchor"
	if id.contains("magic") or id.contains("rune") or id.contains("spell"): return "magic"
	if id.contains("shovel"): return "shovel"
	if id.contains("sickle"): return "sickle"
	if id.contains("spear"): return "spear"
	if id.contains("bell"): return "bell"
	if id.contains("ring"): return "ring"
	if id.contains("quest") or id.contains("mission"): return "quest"
	if id.contains("skull") or id.contains("bone") or id.contains("fang"): return "skull"
	if id.contains("fish") or id.contains("fin") or id.contains("seafood") or id.contains("koi") or id.contains("betta"): return "fish"
	if id.contains("mushroom") or id.contains("fungus") or id.contains("truffle"): return "mushroom"
	if id.contains("ore") or id.contains("ingot") or id.contains("coal") or id.contains("charcoal"): return "ore"
	if id.contains("crystal") or id.contains("gem") or id.contains("golem_core"): return "crystal"
	if id.contains("shell") or id.contains("scallop"): return "shell"
	if id.contains("feather") or id.contains("hawk_feather"): return "feather"
	if id.contains("egg"): return "egg"
	if id.contains("potion") or id.contains("tonic") or id.contains("water") or id.contains("juice"): return "bottle"
	if id.contains("wheat") or id.contains("corn") or id.contains("grain") or id.contains("seed"): return "grain"
	if id.contains("wood") or id.contains("plank") or id.contains("stick") or id.contains("log"): return "wood"
	if id.contains("stone") or id.contains("rock") or id.contains("clay") or id.contains("sand") or id.contains("soil"): return "stone"
	if id.contains("leaf") or id.contains("herb") or id.contains("grass") or id.contains("moss") or id.contains("seaweed") or id.contains("fiber") or id.contains("cotton"): return "leaf"
	if id.contains("flower") or id.contains("petal") or id.contains("lotus") or id.contains("bloom"): return "flower"
	if id.contains("berry") or id.contains("apple") or id.contains("fruit") or id.contains("carrot") or id.contains("potato") or id.contains("pumpkin") or id.contains("tomato") or id.contains("soybean") or id.contains("honey"): return "apple"
	if id.contains("meat") or id.contains("steak") or id.contains("pork") or id.contains("hide"): return "drumstick"
	if id.contains("rope") or id.contains("cloth") or id.contains("leather"): return "swap"
	if id.contains("fur") or id.contains("pelt"): return "feather"
	if id.contains("coin") or id.contains("gold_coin"): return "coin"
	if id.contains("pickaxe"): return "pickaxe"
	if id.contains("axe"): return "axe"
	if id.contains("bow"): return "bow"
	if id.contains("arrow"): return "arrow"
	if id.contains("sword") or id.contains("spear") or id.contains("club"): return "sword"
	if id.contains("saddle") or id.contains("collar"): return "horseshoe"
	if id.contains("map") or id.contains("compass"): return "map"
	if id.contains("scroll") or id.contains("token"): return "scroll"
	if id.contains("scroll"): return "scroll"
	return category_icon(category)

static func category_icon(category: String) -> String:
	match category:
		"tool": return "pickaxe"
		"weapon": return "sword"
		"armor": return "chestplate"
		"food": return "apple"
		"ammo": return "arrow"
		"currency": return "coin"
		"consumable": return "potion"
		"feed": return "berries"
		"placeable": return "house"
		"vehicle": return "boat"
		"quest": return "quest"
		"junk": return "skull"
		_: return "gem"

## Semantic icon helpers keep HUD and world panels consistent.
static func creature_icon(creature_id: String) -> String:
	var id := creature_id.to_lower()
	if "dragon" in id or "drake" in id or "wyrm" in id: return "dragon"
	if "horse" in id or "stag" in id or "deer" in id: return "horse"
	if "hawk" in id or "bird" in id or "ray" in id: return "wing"
	if "fish" in id or "ray" in id or "turtle" in id: return "fish"
	if "golem" in id or "skeleton" in id: return "skull"
	if "slime" in id: return "drop"
	return "paw"

static func building_icon(building_id: String) -> String:
	var id := building_id.to_lower()
	if "campfire" in id or "hearth" in id or "furnace" in id: return "campfire"
	if "tent" in id: return "tent"
	if "boat" in id or "dock" in id or "raft" in id: return "boat"
	if "forge" in id or "anvil" in id or "workbench" in id: return "anvil"
	if "beacon" in id or "portal" in id or "dungeon" in id: return "portal"
	if "mill" in id or "machine" in id: return "gear"
	if "chest" in id or "storage" in id: return "chest"
	if "garden" in id or "crop" in id: return "tree"
	if "well" in id or "fountain" in id: return "water"
	if "aquarium" in id: return "fish"
	if "alchemy" in id: return "potion"
	if "altar" in id: return "magic"
	if "basket" in id: return "basket"
	if "door" in id: return "door"
	if "sign" in id: return "home"
	return "house"

static func action_icon(action_id: String) -> String:
	match action_id.to_lower():
		"attack", "swing", "strike": return "sword"
		"block", "guard", "defend": return "shield_round"
		"parry", "dodge", "roll": return "chevrons"
		"jump", "glide", "fly", "hover": return "wing"
		"swim", "dive": return "water"
		"fish", "fishing": return "fishing_rod"
		"craft", "forge", "workbench": return "anvil"
		"quest", "mission": return "quest"
		"heal", "drink": return "potion"
		"eat", "food": return "bread"
		"mount", "ride": return "horse"
		"map", "travel": return "compass"
		"wave", "cheer", "dance", "salute", "clap", "laugh": return "balloon"
		"sit", "sleep", "kneel", "pray": return "moon"
		"push", "pull", "carry": return "hand"
		"dig", "shovel": return "shovel"
		"point", "interact": return "hand"
		"crawl": return "paw"
		"throw": return "bow"
		"pet": return "paw"
		_: return "star"

# --- additional original vector glyphs ----------------------------------------
static func _helmet(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci, [c + Vector2(-0.72*r, 0.12*r), c + Vector2(-0.62*r, -0.35*r), c + Vector2(-0.25*r, -0.78*r), c + Vector2(0.3*r, -0.78*r), c + Vector2(0.68*r, -0.3*r), c + Vector2(0.7*r, 0.18*r), c + Vector2(0.35*r, 0.18*r), c + Vector2(0.22*r, -0.34*r), c + Vector2(-0.3*r, -0.34*r), c + Vector2(-0.35*r, 0.18*r)], col)
	_line(ci, c + Vector2(-0.75*r, 0.25*r), c + Vector2(0.75*r, 0.25*r), col.darkened(0.25), r*0.12)
	_poly(ci, [c+Vector2(-0.15*r,-0.75*r), c+Vector2(0,-0.98*r), c+Vector2(0.15*r,-0.75*r)], col.lightened(0.22))

static func _boots(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	for side in [-1.0, 1.0]:
		var x := side * 0.38*r
		_poly(ci, [c+Vector2(x-0.2*r,-0.62*r),c+Vector2(x+0.12*r,-0.62*r),c+Vector2(x+0.12*r,0.28*r),c+Vector2(x+0.48*r,0.48*r),c+Vector2(x+0.46*r,0.68*r),c+Vector2(x-0.22*r,0.68*r),c+Vector2(x-0.28*r,0.48*r)], col.darkened(0.05))
		_line(ci,c+Vector2(x-0.2*r,0.48*r),c+Vector2(x+0.42*r,0.48*r),col.lightened(0.25),r*0.09)

static func _chestplate(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci,[c+Vector2(-0.72*r,-0.55*r),c+Vector2(-0.25*r,-0.78*r),c+Vector2(0,-0.48*r),c+Vector2(0.25*r,-0.78*r),c+Vector2(0.72*r,-0.55*r),c+Vector2(0.58*r,0.55*r),c+Vector2(0,0.88*r),c+Vector2(-0.58*r,0.55*r)],col)
	_line(ci,c+Vector2(-0.55*r,-0.35*r),c+Vector2(0.55*r,-0.35*r),col.lightened(0.25),r*0.1)
	_line(ci,c+Vector2(0,-0.38*r),c+Vector2(0,0.62*r),col.darkened(0.2),r*0.08)

static func _gloves(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci,[c+Vector2(-0.55*r,0.62*r),c+Vector2(-0.72*r,0.18*r),c+Vector2(-0.48*r,-0.1*r),c+Vector2(-0.5*r,-0.72*r),c+Vector2(-0.25*r,-0.82*r),c+Vector2(-0.1*r,-0.3*r),c+Vector2(0.05*r,-0.88*r),c+Vector2(0.28*r,-0.78*r),c+Vector2(0.28*r,-0.22*r),c+Vector2(0.52*r,-0.62*r),c+Vector2(0.72*r,-0.42*r),c+Vector2(0.55*r,0.25*r),c+Vector2(0.28*r,0.68*r)],col)
	_line(ci,c+Vector2(-0.4*r,0.32*r),c+Vector2(0.4*r,0.32*r),col.darkened(0.25),r*0.1)

static func _potion(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci,c+Vector2(-0.2*r,-0.8*r),c+Vector2(0.2*r,-0.8*r),col,r*0.13)
	_poly(ci,[c+Vector2(-0.18*r,-0.72*r),c+Vector2(0.18*r,-0.72*r),c+Vector2(0.18*r,-0.35*r),c+Vector2(0.5*r,0.05*r),c+Vector2(0.5*r,0.62*r),c+Vector2(-0.5*r,0.62*r),c+Vector2(-0.5*r,0.05*r),c+Vector2(-0.18*r,-0.35*r)],col)
	_line(ci,c+Vector2(-0.38*r,0.2*r),c+Vector2(0.38*r,0.2*r),col.lightened(0.35),r*0.09)
	ci.draw_circle(c+Vector2(0.22*r,-0.12*r),r*0.08,col.lightened(0.4))

static func _bread(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c+Vector2(0,-0.05*r),r*0.64,col)
	_poly(ci,[c+Vector2(-0.55*r,-0.15*r),c+Vector2(-0.42*r,-0.62*r),c+Vector2(0,-0.78*r),c+Vector2(0.4*r,-0.6*r),c+Vector2(0.55*r,-0.1*r)],col.lightened(0.15))
	for i in 3:
		_line(ci,c+Vector2((-0.28+float(i)*0.28)*r,-0.35*r),c+Vector2((-0.18+float(i)*0.28)*r,0.05*r),col.darkened(0.22),r*0.07)

static func _berries(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c+Vector2(-0.28*r,0.12*r),r*0.34,col)
	ci.draw_circle(c+Vector2(0.25*r,0.12*r),r*0.34,col.lightened(0.08))
	ci.draw_circle(c+Vector2(0,0.52*r),r*0.32,col.darkened(0.06))
	_poly(ci,[c+Vector2(-0.08*r,-0.2*r),c+Vector2(-0.55*r,-0.62*r),c+Vector2(-0.08*r,-0.48*r),c+Vector2(0.02*r,-0.9*r),c+Vector2(0.22*r,-0.48*r),c+Vector2(0.62*r,-0.62*r),c+Vector2(0.3*r,-0.16*r)],col.darkened(0.12))

static func _campfire(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci,c+Vector2(-0.65*r,0.7*r),c+Vector2(0.65*r,-0.5*r),col.darkened(0.3),r*0.16)
	_line(ci,c+Vector2(-0.65*r,-0.5*r),c+Vector2(0.65*r,0.7*r),col.darkened(0.3),r*0.16)
	_poly(ci,[c+Vector2(0,0.65*r),c+Vector2(-0.4*r,0.15*r),c+Vector2(-0.22*r,-0.12*r),c+Vector2(-0.08*r,-0.82*r),c+Vector2(0.22*r,-0.32*r),c+Vector2(0.32*r,-0.62*r),c+Vector2(0.48*r,0.12*r)],col)
	_poly(ci,[c+Vector2(0,0.48*r),c+Vector2(-0.16*r,0.12*r),c+Vector2(0.08*r,-0.38*r),c+Vector2(0.27*r,0.14*r)],col.lightened(0.35))

static func _tent(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci,[c+Vector2(-0.82*r,0.65*r),c+Vector2(0,-0.82*r),c+Vector2(0.82*r,0.65*r)],col.darkened(0.08))
	_poly(ci,[c+Vector2(-0.1*r,0.65*r),c+Vector2(0,-0.35*r),c+Vector2(0.42*r,0.65*r)],col.lightened(0.22))
	_line(ci,c+Vector2(-0.82*r,0.65*r),c+Vector2(0.82*r,0.65*r),col,r*0.1)

static func _boat(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci,[c+Vector2(-0.82*r,0.05*r),c+Vector2(0.82*r,0.05*r),c+Vector2(0.52*r,0.58*r),c+Vector2(-0.52*r,0.58*r)],col)
	_line(ci,c+Vector2(0,-0.78*r),c+Vector2(0,0.05*r),col,r*0.09)
	_poly(ci,[c+Vector2(-0.08*r,-0.68*r),c+Vector2(-0.08*r,-0.08*r),c+Vector2(-0.62*r,-0.08*r)],col.lightened(0.22))
	_line(ci,c+Vector2(-0.88*r,0.78*r),c+Vector2(0.88*r,0.78*r),col.lightened(0.2),r*0.08)

static func _horse(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci,[c+Vector2(-0.58*r,-0.2*r),c+Vector2(-0.25*r,-0.48*r),c+Vector2(0.12*r,-0.42*r),c+Vector2(0.38*r,-0.78*r),c+Vector2(0.6*r,-0.7*r),c+Vector2(0.5*r,-0.25*r),c+Vector2(0.72*r,0.0*r),c+Vector2(0.42*r,0.2*r),c+Vector2(0.35*r,0.72*r),c+Vector2(0.12*r,0.72*r),c+Vector2(0.08*r,0.18*r),c+Vector2(-0.25*r,0.2*r),c+Vector2(-0.35*r,0.72*r),c+Vector2(-0.58*r,0.72*r),c+Vector2(-0.52*r,0.05*r)],col)
	_line(ci,c+Vector2(-0.35*r,-0.42*r),c+Vector2(-0.55*r,-0.78*r),col.darkened(0.2),r*0.12)
	ci.draw_circle(c+Vector2(0.48*r,-0.54*r),r*0.045,col.darkened(0.6))

static func _mountain(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci,[c+Vector2(-0.9*r,0.65*r),c+Vector2(-0.22*r,-0.65*r),c+Vector2(0.1*r,-0.08*r),c+Vector2(0.42*r,-0.88*r),c+Vector2(0.92*r,0.65*r)],col)
	_poly(ci,[c+Vector2(-0.4*r,-0.3*r),c+Vector2(-0.22*r,-0.65*r),c+Vector2(-0.02*r,-0.27*r),c+Vector2(-0.18*r,-0.12*r)],col.lightened(0.35))
	_poly(ci,[c+Vector2(0.23*r,-0.38*r),c+Vector2(0.42*r,-0.88*r),c+Vector2(0.68*r,-0.43*r),c+Vector2(0.48*r,-0.28*r)],col.lightened(0.28))

static func _compass(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c,r*0.78,0,TAU,36,col,r*0.1,true)
	_poly(ci,[c+Vector2(0,-0.72*r),c+Vector2(0.2*r,0),c+Vector2(0,0.72*r),c+Vector2(-0.2*r,0)],col)
	_poly(ci,[c+Vector2(0,-0.72*r),c+Vector2(0.2*r,0),c+Vector2(0,0),c+Vector2(-0.2*r,0)],col.lightened(0.35))
	ci.draw_circle(c,r*0.08,col.darkened(0.3))

static func _trophy(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci,[c+Vector2(-0.48*r,-0.68*r),c+Vector2(0.48*r,-0.68*r),c+Vector2(0.38*r,0.08*r),c+Vector2(0,0.38*r),c+Vector2(-0.38*r,0.08*r)],col)
	_line(ci,c+Vector2(-0.48*r,-0.45*r),c+Vector2(-0.82*r,-0.45*r),col,r*0.14)
	_line(ci,c+Vector2(-0.82*r,-0.45*r),c+Vector2(-0.72*r,0.05*r),col,r*0.14)
	_line(ci,c+Vector2(0.48*r,-0.45*r),c+Vector2(0.82*r,-0.45*r),col,r*0.14)
	_line(ci,c+Vector2(0.82*r,-0.45*r),c+Vector2(0.72*r,0.05*r),col,r*0.14)
	_line(ci,c+Vector2(0,-0.1*r),c+Vector2(0,0.68*r),col,r*0.12)
	_line(ci,c+Vector2(-0.32*r,0.72*r),c+Vector2(0.32*r,0.72*r),col,r*0.14)

static func _crown(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci,[c+Vector2(-0.78*r,-0.2*r),c+Vector2(-0.72*r,0.62*r),c+Vector2(0.72*r,0.62*r),c+Vector2(0.78*r,-0.2*r),c+Vector2(0.28*r,0.12*r),c+Vector2(0,-0.55*r),c+Vector2(-0.28*r,0.12*r)],col)
	for x in [-0.72,0.0,0.72]:
		ci.draw_circle(c+Vector2(x*r,-0.22*r),r*0.09,col.lightened(0.25))

static func _key(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c+Vector2(-0.34*r,-0.12*r),r*0.3,0,TAU,24,col,r*0.16,true)
	_line(ci,c+Vector2(-0.05*r,0.08*r),c+Vector2(0.72*r,0.72*r),col,r*0.16)
	_line(ci,c+Vector2(0.38*r,0.42*r),c+Vector2(0.58*r,0.22*r),col,r*0.12)
	_line(ci,c+Vector2(0.52*r,0.55*r),c+Vector2(0.72*r,0.35*r),col,r*0.12)

static func _lock(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c+Vector2(0,-0.22*r),r*0.34,PI,TAU,20,col,r*0.14,true)
	var box := Rect2(c+Vector2(-0.62*r,-0.12*r),Vector2(1.24*r,0.95*r))
	ci.draw_rect(box,col,true)
	ci.draw_circle(c+Vector2(0,0.2*r),r*0.1,col.darkened(0.45))
	_line(ci,c+Vector2(0,0.24*r),c+Vector2(0,0.55*r),col.darkened(0.45),r*0.09)

static func _clock_icon(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c,r*0.78,0,TAU,32,col,r*0.11,true)
	_line(ci,c,c+Vector2(0,-0.48*r),col,r*0.12)
	_line(ci,c,c+Vector2(0.42*r,0.22*r),col,r*0.12)
	ci.draw_circle(c,r*0.09,col)

static func _lightning(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci,[c+Vector2(0.08*r,-0.95*r),c+Vector2(-0.58*r,0.08*r),c+Vector2(-0.08*r,0.08*r),c+Vector2(-0.22*r,0.95*r),c+Vector2(0.62*r,-0.18*r),c+Vector2(0.12*r,-0.18*r)],col)

static func _fire(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci,[c+Vector2(0,0.86*r),c+Vector2(-0.62*r,0.45*r),c+Vector2(-0.58*r,-0.1*r),c+Vector2(-0.2*r,-0.82*r),c+Vector2(-0.08*r,-0.24*r),c+Vector2(0.28*r,-0.95*r),c+Vector2(0.42*r,-0.25*r),c+Vector2(0.68*r,0.3*r)],col)
	_poly(ci,[c+Vector2(0,0.62*r),c+Vector2(-0.28*r,0.28*r),c+Vector2(0.02*r,-0.25*r),c+Vector2(0.34*r,0.3*r)],col.lightened(0.32))

static func _snowflake(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	for a in [0.0,PI/3.0,2.0*PI/3.0]:
		var d := Vector2(cos(a),sin(a))*r*0.82
		_line(ci,c-d,c+d,col,r*0.1)
		for side in [-1.0,1.0]:
			var tip := c+d*side
			var base := tip-Vector2(cos(a),sin(a))*side*r*0.25
			_line(ci,base,base+Vector2(cos(a+0.75),sin(a+0.75))*r*0.2,col,r*0.08)
			_line(ci,base,base+Vector2(cos(a-0.75),sin(a-0.75))*r*0.2,col,r*0.08)

static func _water(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci,[c+Vector2(0,-0.95*r),c+Vector2(-0.28*r,-0.3*r),c+Vector2(-0.62*r,0.2*r),c+Vector2(-0.52*r,0.62*r),c+Vector2(0,0.82*r),c+Vector2(0.52*r,0.62*r),c+Vector2(0.62*r,0.2*r),c+Vector2(0.28*r,-0.3*r)],col)
	ci.draw_arc(c+Vector2(0,0.34*r),r*0.36,0.15,PI-0.15,18,col.lightened(0.28),r*0.07,true)

static func _fishing_rod(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci,c+Vector2(-0.58*r,0.75*r),c+Vector2(0.12*r,-0.85*r),col,r*0.12)
	_line(ci,c+Vector2(0.12*r,-0.85*r),c+Vector2(0.68*r,0.3*r),col,r*0.045)
	ci.draw_circle(c+Vector2(0.68*r,0.3*r),r*0.1,col)
	_line(ci,c+Vector2(-0.7*r,0.72*r),c+Vector2(-0.38*r,0.82*r),col.darkened(0.2),r*0.17)

static func _anvil(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci,[c+Vector2(-0.8*r,-0.28*r),c+Vector2(-0.2*r,-0.28*r),c+Vector2(0.1*r,-0.56*r),c+Vector2(0.72*r,-0.42*r),c+Vector2(0.82*r,-0.18*r),c+Vector2(0.35*r,0.02*r),c+Vector2(0.2*r,0.55*r),c+Vector2(-0.28*r,0.55*r),c+Vector2(-0.38*r,0.0*r)],col)
	_line(ci,c+Vector2(-0.4*r,0.62*r),c+Vector2(0.42*r,0.62*r),col.darkened(0.25),r*0.14)

static func _gear(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c,r*0.48,0,TAU,28,col,r*0.22,true)
	for i in 8:
		var a := float(i)*TAU/8.0
		var p := Vector2(cos(a),sin(a))
		_line(ci,c+p*r*0.55,c+p*r*0.88,col,r*0.18)
	ci.draw_circle(c,r*0.18,col)

static func _star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI*0.5+float(i)*PI/5.0
		var rr := r*(0.88 if i%2==0 else 0.38)
		pts.append(c+Vector2(cos(a),sin(a))*rr)
	ci.draw_colored_polygon(pts,col)

static func _quest(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c,r*0.76,0,TAU,28,col,r*0.1,true)
	ci.draw_string(ThemeDB.fallback_font,c+Vector2(-r*0.22,r*0.38),"?",HORIZONTAL_ALIGNMENT_CENTER,r*0.45,int(r*1.1),col)

static func _portal(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c,r*0.7,-PI*0.5,PI*0.5,24,col,r*0.16,true)
	ci.draw_arc(c,r*0.7,PI*0.5,PI*1.5,24,col.lightened(0.3),r*0.16,true)
	ci.draw_arc(c,r*0.42,-PI*0.5,PI*1.5,24,col,r*0.08,true)
	ci.draw_line(c+Vector2(-0.1*r,0),c+Vector2(0.18*r,0),col.lightened(0.4),r*0.07,true)

static func _skull(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c+Vector2(0,-0.15*r),r*0.58,col)
	_poly(ci,[c+Vector2(-0.38*r,0.15*r),c+Vector2(0.38*r,0.15*r),c+Vector2(0.28*r,0.75*r),c+Vector2(-0.28*r,0.75*r)],col)
	for x in [-0.24,0.24]:
		ci.draw_circle(c+Vector2(x*r,-0.12*r),r*0.14,col.darkened(0.7))
	_line(ci,c+Vector2(-0.18*r,0.42*r),c+Vector2(0.18*r,0.42*r),col.darkened(0.65),r*0.1)
	for x in [-0.12,0.0,0.12]:
		_line(ci,c+Vector2(x*r,0.42*r),c+Vector2(x*r,0.62*r),col.darkened(0.65),r*0.06)

static func _shield_round(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c,r*0.76,col)
	_poly(ci,[c+Vector2(0,-0.58*r),c+Vector2(0.48*r,-0.28*r),c+Vector2(0.4*r,0.28*r),c+Vector2(0,0.68*r),c+Vector2(-0.4*r,0.28*r),c+Vector2(-0.48*r,-0.28*r)],col.lightened(0.1))
	_line(ci,c+Vector2(0,-0.38*r),c+Vector2(0,0.42*r),col.darkened(0.25),r*0.08)
# --- world, survival and social glyphs ---------------------------------------
static func _chest_icon(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_rect(Rect2(c + Vector2(-0.66*r, -0.12*r), Vector2(1.32*r, 0.72*r)), col, false, r*0.1)
	_poly(ci, [c+Vector2(-0.66*r,-0.12*r),c+Vector2(-0.48*r,-0.58*r),c+Vector2(0.48*r,-0.58*r),c+Vector2(0.66*r,-0.12*r)], col)
	_line(ci,c+Vector2(-0.66*r,0.12*r),c+Vector2(0.66*r,0.12*r),col,r*0.09)
	ci.draw_rect(Rect2(c+Vector2(-0.13*r,0.04*r),Vector2(0.26*r,0.3*r)),col,true)
	ci.draw_circle(c+Vector2(0,0.19*r),r*0.045,Color(0.12,0.14,0.18,1.0))

static func _bed(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_rect(Rect2(c+Vector2(-0.72*r,-0.12*r),Vector2(1.44*r,0.58*r)),col,true)
	ci.draw_rect(Rect2(c+Vector2(-0.62*r,-0.38*r),Vector2(0.46*r,0.32*r)),col.lightened(0.3),true)
	_line(ci,c+Vector2(-0.78*r,0.48*r),c+Vector2(0.78*r,0.48*r),col,r*0.12)
	_line(ci,c+Vector2(-0.72*r,0.46*r),c+Vector2(-0.72*r,0.82*r),col,r*0.1)
	_line(ci,c+Vector2(0.72*r,0.46*r),c+Vector2(0.72*r,0.82*r),col,r*0.1)

static func _door(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_rect(Rect2(c+Vector2(-0.52*r,-0.85*r),Vector2(1.04*r,1.7*r)),col,false,r*0.12)
	_line(ci,c+Vector2(-0.38*r,-0.72*r),c+Vector2(0.38*r,-0.72*r),col.lightened(0.2),r*0.08)
	ci.draw_circle(c+Vector2(0.32*r,0.08*r),r*0.07,col.lightened(0.3))
	_line(ci,c+Vector2(-0.68*r,0.85*r),c+Vector2(0.68*r,0.85*r),col,r*0.1)

static func _tree(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci,c+Vector2(0,0.82*r),c+Vector2(0,-0.18*r),col.darkened(0.25),r*0.2)
	_poly(ci,[c+Vector2(0,-0.95*r),c+Vector2(-0.68*r,-0.1*r),c+Vector2(-0.28*r,-0.12*r),c+Vector2(-0.78*r,0.38*r),c+Vector2(0.78*r,0.38*r),c+Vector2(0.28*r,-0.12*r),c+Vector2(0.68*r,-0.1*r)],col)
	ci.draw_circle(c+Vector2(-0.22*r,-0.08*r),r*0.08,col.lightened(0.25))
	ci.draw_circle(c+Vector2(0.24*r,0.12*r),r*0.07,col.lightened(0.25))

static func _cooking_pot(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_rect(Rect2(c+Vector2(-0.52*r,-0.28*r),Vector2(1.04*r,0.82*r)),col,true)
	_line(ci,c+Vector2(-0.68*r,-0.3*r),c+Vector2(0.68*r,-0.3*r),col,r*0.12)
	_line(ci,c+Vector2(-0.4*r,-0.55*r),c+Vector2(0.4*r,-0.55*r),col,r*0.1)
	_line(ci,c+Vector2(-0.28*r,0.58*r),c+Vector2(0.28*r,0.58*r),col.darkened(0.3),r*0.12)
	for x in [-0.25,0.0,0.25]:
		_line(ci,c+Vector2(x*r,-0.68*r),c+Vector2((x+0.1)*r,-0.86*r),col.lightened(0.25),r*0.07)

static func _basket(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c+Vector2(0,-0.12*r),r*0.45,PI,TAU,20,col,r*0.1,true)
	_poly(ci,[c+Vector2(-0.68*r,-0.12*r),c+Vector2(0.68*r,-0.12*r),c+Vector2(0.48*r,0.68*r),c+Vector2(-0.48*r,0.68*r)],col)
	for i in 4:
		var x := (-0.42+float(i)*0.28)*r
		_line(ci,c+Vector2(x,-0.02*r),c+Vector2(x*0.82,0.58*r),col.lightened(0.22),r*0.06)

static func _market(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci,c+Vector2(-0.7*r,-0.35*r),c+Vector2(0.7*r,-0.35*r),col,r*0.12)
	_poly(ci,[c+Vector2(-0.8*r,-0.35*r),c+Vector2(-0.62*r,-0.72*r),c+Vector2(0.62*r,-0.72*r),c+Vector2(0.8*r,-0.35*r)],col)
	ci.draw_rect(Rect2(c+Vector2(-0.62*r,-0.32*r),Vector2(1.24*r,0.98*r)),col,false,r*0.1)
	_line(ci,c+Vector2(-0.38*r,-0.28*r),c+Vector2(-0.38*r,0.62*r),col,r*0.07)
	_line(ci,c+Vector2(0.38*r,-0.28*r),c+Vector2(0.38*r,0.62*r),col,r*0.07)

static func _guild(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci,c+Vector2(0,-0.88*r),c+Vector2(0,0.82*r),col,r*0.1)
	_poly(ci,[c+Vector2(0,-0.78*r),c+Vector2(0.72*r,-0.58*r),c+Vector2(0.58*r,0.05*r),c+Vector2(0,-0.12*r)],col)
	ci.draw_circle(c+Vector2(-0.35*r,0.05*r),r*0.18,col.lightened(0.25))
	ci.draw_circle(c+Vector2(0.35*r,0.05*r),r*0.18,col.lightened(0.25))
	_line(ci,c+Vector2(-0.62*r,0.68*r),c+Vector2(0.62*r,0.68*r),col,r*0.1)

static func _paw(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c+Vector2(0,0.28*r),r*0.36,col)
	for pos in [Vector2(-0.48,-0.24),Vector2(-0.17,-0.58),Vector2(0.2,-0.58),Vector2(0.5,-0.22)]:
		ci.draw_circle(c+pos*r,r*0.18,col)

static func _sun(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c,r*0.36,col)
	for i in 8:
		var a := float(i)*TAU/8.0
		var p := Vector2(cos(a),sin(a))
		_line(ci,c+p*r*0.55,c+p*r*0.88,col,r*0.1)

static func _moon(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c,r*0.72,col)
	ci.draw_circle(c+Vector2(0.34*r,-0.22*r),r*0.62,Color(0,0,0,0))
	ci.draw_circle(c+Vector2(0.36*r,-0.22*r),r*0.6,Color(0.06,0.08,0.12,1.0))

static func _rain(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c+Vector2(-0.1*r,-0.12*r),r*0.38,PI,TAU,20,col,r*0.11,true)
	_line(ci,c+Vector2(-0.52*r,0.02*r),c+Vector2(0.55*r,0.02*r),col,r*0.12)
	for x in [-0.4,0.0,0.4]:
		_line(ci,c+Vector2(x*r,0.25*r),c+Vector2((x-0.12)*r,0.62*r),col.lightened(0.15),r*0.1)

static func _wind(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	for row in 3:
		var y := (-0.5+float(row)*0.5)*r
		_line(ci,c+Vector2(-0.82*r,y),c+Vector2(0.35*r,y),col,r*0.1)
		ci.draw_arc(c+Vector2(0.35*r,y-0.18*r),r*0.18,-PI*0.5,PI*0.5,14,col,r*0.1,true)

static func _book(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci,[c+Vector2(-0.78*r,-0.62*r),c+Vector2(-0.12*r,-0.5*r),c+Vector2(0,-0.38*r),c+Vector2(0.12*r,-0.5*r),c+Vector2(0.78*r,-0.62*r),c+Vector2(0.78*r,0.62*r),c+Vector2(0.12*r,0.5*r),c+Vector2(0,0.62*r),c+Vector2(-0.12*r,0.5*r),c+Vector2(-0.78*r,0.62*r)],col)
	_line(ci,c,c+Vector2(0,0.58*r),col.darkened(0.3),r*0.08)
	_line(ci,c+Vector2(-0.58*r,-0.28*r),c+Vector2(-0.15*r,-0.2*r),col.lightened(0.25),r*0.06)
	_line(ci,c+Vector2(0.15*r,-0.2*r),c+Vector2(0.58*r,-0.28*r),col.lightened(0.25),r*0.06)

static func _bag(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci,[c+Vector2(-0.42*r,-0.62*r),c+Vector2(0.42*r,-0.62*r),c+Vector2(0.62*r,-0.28*r),c+Vector2(0.48*r,0.72*r),c+Vector2(-0.48*r,0.72*r),c+Vector2(-0.62*r,-0.28*r)],col)
	_line(ci,c+Vector2(-0.42*r,-0.42*r),c+Vector2(0.42*r,-0.42*r),col.lightened(0.25),r*0.12)
	ci.draw_circle(c+Vector2(0,0.08*r),r*0.11,col.darkened(0.25))

static func _anchor(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c+Vector2(0,-0.55*r),r*0.2,0,TAU,20,col,r*0.1,true)
	_line(ci,c+Vector2(0,-0.35*r),c+Vector2(0,0.62*r),col,r*0.12)
	_line(ci,c+Vector2(-0.62*r,0.12*r),c+Vector2(0.62*r,0.12*r),col,r*0.12)
	_line(ci,c+Vector2(-0.62*r,0.12*r),c+Vector2(-0.82*r,-0.12*r),col,r*0.12)
	_line(ci,c+Vector2(0.62*r,0.12*r),c+Vector2(0.82*r,-0.12*r),col,r*0.12)
	_line(ci,c+Vector2(-0.72*r,0.12*r),c+Vector2(-0.48*r,0.5*r),col,r*0.12)
	_line(ci,c+Vector2(0.72*r,0.12*r),c+Vector2(0.48*r,0.5*r),col,r*0.12)

static func _magic(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci,c+Vector2(-0.58*r,0.68*r),c+Vector2(0.48*r,-0.55*r),col,r*0.13)
	ci.draw_circle(c+Vector2(0.5*r,-0.62*r),r*0.12,col.lightened(0.3))
	for p in [Vector2(-0.58,-0.55),Vector2(0.68,0.18),Vector2(-0.12,-0.05)]:
		var pos := c+p*r
		_line(ci,pos+Vector2(-0.12*r,0),pos+Vector2(0.12*r,0),col,r*0.08)
		_line(ci,pos+Vector2(0,-0.12*r),pos+Vector2(0,0.12*r),col,r*0.08)

static func _heart_pulse(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_heart(ci,c,r*0.75,col)
	_line(ci,c+Vector2(-0.7*r,0.18*r),c+Vector2(-0.3*r,0.18*r),Color.WHITE,r*0.07)
	_line(ci,c+Vector2(-0.3*r,0.18*r),c+Vector2(-0.1*r,-0.08*r),Color.WHITE,r*0.07)
	_line(ci,c+Vector2(-0.1*r,-0.08*r),c+Vector2(0.1*r,0.42*r),Color.WHITE,r*0.07)
	_line(ci,c+Vector2(0.1*r,0.42*r),c+Vector2(0.32*r,0.18*r),Color.WHITE,r*0.07)
	_line(ci,c+Vector2(0.32*r,0.18*r),c+Vector2(0.7*r,0.18*r),Color.WHITE,r*0.07)

static func _shovel(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci,c+Vector2(-0.3*r,-0.78*r),c+Vector2(0.25*r,0.32*r),col,r*0.12)
	_poly(ci,[c+Vector2(0.02*r,0.2*r),c+Vector2(0.58*r,0.38*r),c+Vector2(0.45*r,0.86*r),c+Vector2(-0.05*r,0.62*r)],col)
	_line(ci,c+Vector2(-0.48*r,-0.82*r),c+Vector2(-0.1*r,-0.92*r),col,r*0.12)

static func _sickle(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci,c+Vector2(-0.48*r,0.68*r),c+Vector2(0.18*r,-0.2*r),col.darkened(0.2),r*0.13)
	ci.draw_arc(c+Vector2(0.05*r,-0.08*r),r*0.72,-PI*0.85,PI*0.35,28,col,r*0.12,true)

static func _spear(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci,c+Vector2(0.58*r,0.8*r),c+Vector2(-0.22*r,-0.45*r),col.darkened(0.2),r*0.1)
	_poly(ci,[c+Vector2(-0.22*r,-0.45*r),c+Vector2(-0.48*r,-0.92*r),c+Vector2(0.12*r,-0.58*r)],col)
	_line(ci,c+Vector2(-0.1*r,-0.28*r),c+Vector2(0.08*r,-0.12*r),col.lightened(0.3),r*0.06)

static func _bell(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c+Vector2(0,-0.08*r),r*0.52,PI,TAU,24,col,r*0.12,true)
	_poly(ci,[c+Vector2(-0.52*r,-0.05*r),c+Vector2(0.52*r,-0.05*r),c+Vector2(0.68*r,0.5*r),c+Vector2(-0.68*r,0.5*r)],col)
	ci.draw_circle(c+Vector2(0,0.65*r),r*0.1,col.lightened(0.25))

static func _ring_icon(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c+Vector2(0,0.18*r),r*0.52,0,TAU,28,col,r*0.16,true)
	_poly(ci,[c+Vector2(-0.18*r,-0.38*r),c+Vector2(0,-0.78*r),c+Vector2(0.18*r,-0.38*r),c+Vector2(0,-0.18*r)],col.lightened(0.3))
	ci.draw_circle(c+Vector2(0,-0.4*r),r*0.12,col.lightened(0.45))

# --- helpers -----------------------------------------------------------------

static func _poly(ci: CanvasItem, pts: Array, col: Color) -> void:
	var arr := PackedVector2Array()
	for p in pts: arr.append(p as Vector2)
	ci.draw_colored_polygon(arr, col)

static func _line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	ci.draw_line(a, b, col, w, true)

static func _rot(p: Vector2, ang: float) -> Vector2:
	return p.rotated(ang)

# --- icons ---------------------------------------------------------------------

static func _sword(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var a := -PI * 0.25
	var blade := [Vector2(0, -r * 0.95), Vector2(r * 0.14, -r * 0.7), Vector2(r * 0.14, r * 0.12), Vector2(-r * 0.14, r * 0.12), Vector2(-r * 0.14, -r * 0.7)]
	var pts: Array = []
	for p in blade: pts.append(c + _rot(p as Vector2, a))
	_poly(ci, pts, col)
	var g0 := c + _rot(Vector2(-r * 0.42, r * 0.16), a)
	var g1 := c + _rot(Vector2(r * 0.42, r * 0.16), a)
	_line(ci, g0, g1, col, r * 0.16)
	_line(ci, c + _rot(Vector2(0, r * 0.2), a), c + _rot(Vector2(0, r * 0.62), a), col.darkened(0.15), r * 0.14)
	ci.draw_circle(c + _rot(Vector2(0, r * 0.7), a), r * 0.09, col)

static func _wing(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	for i in 3:
		var t := float(i)
		var base := c + Vector2(-r * 0.55, r * (0.45 - t * 0.28))
		var tip := c + Vector2(r * (0.85 - t * 0.1), -r * (0.55 - t * 0.38))
		var mid := (base + tip) * 0.5 + Vector2(0, -r * 0.35)
		_poly(ci, [base, mid, tip, (base + tip) * 0.5 + Vector2(0, r * 0.12)], col.darkened(t * 0.08))

static func _hammer(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci, c + Vector2(-r * 0.7, r * 0.7), c + Vector2(r * 0.35, -r * 0.35), col.darkened(0.2), r * 0.18)
	_poly(ci, [c + Vector2(r * 0.05, -r * 0.8), c + Vector2(r * 0.85, -r * 0.05), c + Vector2(r * 0.5, r * 0.25), c + Vector2(-r * 0.3, -r * 0.5)], col)
	_line(ci, c + Vector2(r * 0.7, r * 0.7), c + Vector2(-r * 0.3, -r * 0.3), col.darkened(0.1), r * 0.14)
	ci.draw_arc(c + Vector2(r * 0.75, r * 0.75), r * 0.22, 0.0, TAU, 12, col, r * 0.12, true)

static func _paw(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c + Vector2(0, r * 0.3), r * 0.38, col)
	ci.draw_circle(c + Vector2(-r * 0.55, -r * 0.1), r * 0.2, col)
	ci.draw_circle(c + Vector2(-r * 0.2, -r * 0.5), r * 0.2, col)
	ci.draw_circle(c + Vector2(r * 0.2, -r * 0.5), r * 0.2, col)
	ci.draw_circle(c + Vector2(r * 0.55, -r * 0.1), r * 0.2, col)

static func _balloon(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c + Vector2(-r * 0.25, -r * 0.2), r * 0.42, col)
	ci.draw_circle(c + Vector2(r * 0.3, -r * 0.35), r * 0.36, col.darkened(0.1))
	_line(ci, c + Vector2(-r * 0.25, r * 0.22), c + Vector2(0, r * 0.8), col, r * 0.07)
	_line(ci, c + Vector2(r * 0.3, r * 0.0), c + Vector2(0, r * 0.8), col, r * 0.07)

static func _chat(ci: CanvasItem, c: Vector2, r: float, col: Color, group: bool) -> void:
	var off := Vector2(-r * 0.22, -r * 0.12) if group else Vector2.ZERO
	var rect := Rect2(c + off + Vector2(-r * 0.6, -r * 0.45), Vector2(r * 1.2, r * 0.85))
	ci.draw_rect(rect, col, true)
	_poly(ci, [rect.position + Vector2(r * 0.2, rect.size.y), rect.position + Vector2(r * 0.2, rect.size.y + r * 0.3), rect.position + Vector2(r * 0.5, rect.size.y)], col)
	if group:
		var rect2 := Rect2(c + Vector2(r * 0.05, r * 0.05), Vector2(r * 0.8, r * 0.6))
		ci.draw_rect(rect2, col.darkened(0.25), true)
	else:
		for i in 3:
			ci.draw_circle(rect.get_center() + Vector2((float(i) - 1.0) * r * 0.3, 0), r * 0.08, Color(0, 0, 0, 0.55))

static func _house(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci, [c + Vector2(0, -r * 0.85), c + Vector2(r * 0.9, -r * 0.05), c + Vector2(-r * 0.9, -r * 0.05)], col)
	ci.draw_rect(Rect2(c + Vector2(-r * 0.6, -r * 0.05), Vector2(r * 1.2, r * 0.85)), col, true)
	ci.draw_rect(Rect2(c + Vector2(-r * 0.15, r * 0.3), Vector2(r * 0.3, r * 0.5)), Color(0, 0, 0, 0.45), true)

static func _list(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	for i in 3:
		var y := c.y + (float(i) - 1.0) * r * 0.55
		ci.draw_circle(Vector2(c.x - r * 0.62, y), r * 0.12, col)
		_line(ci, Vector2(c.x - r * 0.35, y), Vector2(c.x + r * 0.75, y), col, r * 0.16)

static func _flower(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	for i in 5:
		var a := float(i) / 5.0 * TAU - PI * 0.5
		ci.draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.48, r * 0.3, col)
	ci.draw_circle(c, r * 0.24, Color(1.0, 0.8, 0.25, 1.0))

static func _heart(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c + Vector2(-r * 0.32, -r * 0.22), r * 0.38, col)
	ci.draw_circle(c + Vector2(r * 0.32, -r * 0.22), r * 0.38, col)
	_poly(ci, [c + Vector2(-r * 0.68, -r * 0.1), c + Vector2(r * 0.68, -r * 0.1), c + Vector2(0, r * 0.72)], col)

static func _drumstick(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c + Vector2(-r * 0.2, -r * 0.2), r * 0.5, col)
	_line(ci, c + Vector2(r * 0.1, r * 0.1), c + Vector2(r * 0.6, r * 0.6), col, r * 0.2)
	ci.draw_circle(c + Vector2(r * 0.55, r * 0.72), r * 0.13, col)
	ci.draw_circle(c + Vector2(r * 0.72, r * 0.55), r * 0.13, col)

static func _drop(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c + Vector2(0, r * 0.28), r * 0.5, col)
	_poly(ci, [c + Vector2(0, -r * 0.8), c + Vector2(r * 0.46, r * 0.12), c + Vector2(-r * 0.46, r * 0.12)], col)

static func _backpack(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.35), Vector2(r * 1.1, r * 1.0)), col, true)
	ci.draw_arc(c + Vector2(0, -r * 0.35), r * 0.4, PI, TAU, 14, col, r * 0.18, true)
	ci.draw_rect(Rect2(c + Vector2(-r * 0.4, r * 0.05), Vector2(r * 0.8, r * 0.28)), col.darkened(0.25), true)
	ci.draw_circle(c + Vector2(0, r * 0.19), r * 0.07, col.lightened(0.3))

static func _swap(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci, c + Vector2(-r * 0.7, -r * 0.28), c + Vector2(r * 0.4, -r * 0.28), col, r * 0.16)
	_poly(ci, [c + Vector2(r * 0.35, -r * 0.6), c + Vector2(r * 0.8, -r * 0.28), c + Vector2(r * 0.35, 0.0)], col)
	_line(ci, c + Vector2(r * 0.7, r * 0.28), c + Vector2(-r * 0.4, r * 0.28), col, r * 0.16)
	_poly(ci, [c + Vector2(-r * 0.35, r * 0.6), c + Vector2(-r * 0.8, r * 0.28), c + Vector2(-r * 0.35, 0.0)], col)

static func _horseshoe(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c + Vector2(0, -r * 0.05), r * 0.6, PI * 0.18 - PI, TAU - PI * 0.18 - PI + TAU, 24, col, r * 0.3, true)
	ci.draw_circle(c + Vector2(-r * 0.52, r * 0.58), r * 0.1, col)
	ci.draw_circle(c + Vector2(r * 0.52, r * 0.58), r * 0.1, col)
	for i in 3:
		var a := PI + 0.5 + float(i) * 0.57
		ci.draw_circle(c + Vector2(0, -r * 0.05) + Vector2(cos(a), sin(a)) * r * 0.6, r * 0.045, Color(0, 0, 0, 0.5))

static func _eye(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c + Vector2(0, r * 0.45), r * 0.9, -PI * 0.78, -PI * 0.22, 14, col, r * 0.14, true)
	ci.draw_arc(c + Vector2(0, -r * 0.45), r * 0.9, PI * 0.22, PI * 0.78, 14, col, r * 0.14, true)
	ci.draw_circle(c, r * 0.32, col)
	ci.draw_circle(c, r * 0.14, Color(0, 0, 0, 0.5))

static func _mail(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_rect(Rect2(c + Vector2(-r * 0.8, -r * 0.5), Vector2(r * 1.6, r * 1.0)), col, true)
	_line(ci, c + Vector2(-r * 0.8, -r * 0.5), c, Color(0, 0, 0, 0.5), r * 0.1)
	_line(ci, c + Vector2(r * 0.8, -r * 0.5), c, Color(0, 0, 0, 0.5), r * 0.1)

static func _shield(ci: CanvasItem, c: Vector2, r: float, col: Color, crossed: bool) -> void:
	_poly(ci, [c + Vector2(-r * 0.7, -r * 0.65), c + Vector2(r * 0.7, -r * 0.65), c + Vector2(r * 0.7, r * 0.05), c + Vector2(0, r * 0.85), c + Vector2(-r * 0.7, r * 0.05)], col)
	if crossed:
		var red := Color(0.95, 0.15, 0.15, 1.0)
		_line(ci, c + Vector2(-r * 0.85, -r * 0.8), c + Vector2(r * 0.85, r * 0.8), red, r * 0.24)
		_line(ci, c + Vector2(r * 0.85, -r * 0.8), c + Vector2(-r * 0.85, r * 0.8), red, r * 0.24)

static func _burst(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts: Array = []
	for i in 16:
		var a := float(i) / 16.0 * TAU
		var rad := r * (0.95 if i % 2 == 0 else 0.45)
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	_poly(ci, pts, col)
	ci.draw_circle(c, r * 0.22, Color(0, 0, 0, 0.35))

static func _beasts(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_beast_head(ci, c + Vector2(0, -r * 0.42), r * 0.5, col, 0)
	_beast_head(ci, c + Vector2(-r * 0.5, r * 0.34), r * 0.45, col, 1)
	_beast_head(ci, c + Vector2(r * 0.5, r * 0.34), r * 0.45, col, 2)

static func _beast_head(ci: CanvasItem, c: Vector2, r: float, col: Color, style: int) -> void:
	ci.draw_circle(c, r * 0.6, col)
	match style:
		0:
			ci.draw_arc(c + Vector2(-r * 0.4, -r * 0.2), r * 0.5, PI * 0.6, PI * 1.6, 10, col, r * 0.18, true)
			ci.draw_arc(c + Vector2(r * 0.4, -r * 0.2), r * 0.5, -PI * 0.6, PI * 0.4, 10, col, r * 0.18, true)
		1:
			_poly(ci, [c + Vector2(-r * 0.6, -r * 0.2), c + Vector2(-r * 0.35, -r * 0.95), c + Vector2(-r * 0.05, -r * 0.5)], col)
			_poly(ci, [c + Vector2(r * 0.6, -r * 0.2), c + Vector2(r * 0.35, -r * 0.95), c + Vector2(r * 0.05, -r * 0.5)], col)
		_:
			_poly(ci, [c + Vector2(0, -r * 1.0), c + Vector2(r * 0.18, -r * 0.5), c + Vector2(-r * 0.18, -r * 0.5)], col)
			_poly(ci, [c + Vector2(-r * 0.5, r * 0.5), c + Vector2(-r * 0.3, r * 0.95), c + Vector2(-r * 0.1, r * 0.5)], col)
			_poly(ci, [c + Vector2(r * 0.5, r * 0.5), c + Vector2(r * 0.3, r * 0.95), c + Vector2(r * 0.1, r * 0.5)], col)
	ci.draw_circle(c + Vector2(-r * 0.22, -r * 0.05), r * 0.08, Color(0, 0, 0, 0.6))
	ci.draw_circle(c + Vector2(r * 0.22, -r * 0.05), r * 0.08, Color(0, 0, 0, 0.6))

static func _speaker(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci, [c + Vector2(-r * 0.7, -r * 0.25), c + Vector2(-r * 0.25, -r * 0.25), c + Vector2(r * 0.15, -r * 0.65), c + Vector2(r * 0.15, r * 0.65), c + Vector2(-r * 0.25, r * 0.25), c + Vector2(-r * 0.7, r * 0.25)], col)
	ci.draw_arc(c + Vector2(r * 0.1, 0), r * 0.5, -PI * 0.3, PI * 0.3, 8, col, r * 0.12, true)
	ci.draw_arc(c + Vector2(r * 0.1, 0), r * 0.85, -PI * 0.3, PI * 0.3, 10, col, r * 0.12, true)

static func _scales(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci, c + Vector2(0, -r * 0.8), c + Vector2(0, r * 0.75), col, r * 0.14)
	_line(ci, c + Vector2(-r * 0.8, -r * 0.5), c + Vector2(r * 0.8, -r * 0.5), col, r * 0.14)
	_line(ci, c + Vector2(-r * 0.4, r * 0.75), c + Vector2(r * 0.4, r * 0.75), col, r * 0.14)
	for sx in [-1.0, 1.0]:
		var top := c + Vector2(float(sx) * r * 0.75, -r * 0.5)
		_line(ci, top, top + Vector2(-r * 0.3, r * 0.6), col, r * 0.06)
		_line(ci, top, top + Vector2(r * 0.3, r * 0.6), col, r * 0.06)
		ci.draw_arc(top + Vector2(0, r * 0.6), r * 0.3, 0.0, PI, 10, col, r * 0.14, true)

static func _pickaxe(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci, c + Vector2(-r * 0.6, r * 0.7), c + Vector2(r * 0.45, -r * 0.45), col.darkened(0.25), r * 0.17)
	ci.draw_arc(c + Vector2(r * 0.05, -r * 0.05), r * 0.8, -PI * 0.95, -PI * 0.05, 16, col, r * 0.2, true)

static func _axe(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci, c + Vector2(-r * 0.5, r * 0.8), c + Vector2(r * 0.3, -r * 0.7), col.darkened(0.25), r * 0.17)
	_poly(ci, [c + Vector2(r * 0.1, -r * 0.8), c + Vector2(r * 0.85, -r * 0.5), c + Vector2(r * 0.7, r * 0.1), c + Vector2(r * 0.1, -r * 0.25)], col)

static func _bow(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c + Vector2(-r * 0.3, 0), r * 0.9, -PI * 0.42, PI * 0.42, 16, col, r * 0.16, true)
	_line(ci, c + Vector2(-r * 0.3 + cos(-PI * 0.42) * r * 0.9, sin(-PI * 0.42) * r * 0.9), c + Vector2(-r * 0.3 + cos(PI * 0.42) * r * 0.9, sin(PI * 0.42) * r * 0.9), col, r * 0.05)
	_line(ci, c + Vector2(-r * 0.5, 0), c + Vector2(r * 0.8, 0), col.darkened(0.2), r * 0.08)

static func _armor(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci, [c + Vector2(-r * 0.35, -r * 0.7), c + Vector2(r * 0.35, -r * 0.7), c + Vector2(r * 0.9, -r * 0.35), c + Vector2(r * 0.65, r * 0.05), c + Vector2(r * 0.5, -r * 0.05), c + Vector2(r * 0.5, r * 0.7), c + Vector2(-r * 0.5, r * 0.7), c + Vector2(-r * 0.5, -r * 0.05), c + Vector2(-r * 0.65, r * 0.05), c + Vector2(-r * 0.9, -r * 0.35)], col)

static func _gem(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci, [c + Vector2(-r * 0.5, -r * 0.6), c + Vector2(r * 0.5, -r * 0.6), c + Vector2(r * 0.85, -r * 0.1), c + Vector2(0, r * 0.8), c + Vector2(-r * 0.85, -r * 0.1)], col)
	_line(ci, c + Vector2(-r * 0.85, -r * 0.1), c + Vector2(r * 0.85, -r * 0.1), Color(1, 1, 1, 0.4), r * 0.07)
	_line(ci, c + Vector2(-r * 0.2, -r * 0.6), c + Vector2(0, r * 0.8), Color(1, 1, 1, 0.25), r * 0.06)

static func _apple(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c + Vector2(-r * 0.28, r * 0.08), r * 0.5, col)
	ci.draw_circle(c + Vector2(r * 0.28, r * 0.08), r * 0.5, col)
	_line(ci, c + Vector2(0, -r * 0.35), c + Vector2(r * 0.15, -r * 0.8), col.darkened(0.4), r * 0.1)
	_poly(ci, [c + Vector2(r * 0.1, -r * 0.6), c + Vector2(r * 0.6, -r * 0.8), c + Vector2(r * 0.35, -r * 0.4)], Color("#58c24a"))

static func _coin(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c, r * 0.7, col)
	ci.draw_arc(c, r * 0.5, 0.0, TAU, 20, col.darkened(0.35), r * 0.1, true)
	_line(ci, c + Vector2(0, -r * 0.28), c + Vector2(0, r * 0.28), col.darkened(0.35), r * 0.12)

static func _arrow(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci, c + Vector2(-r * 0.7, r * 0.7), c + Vector2(r * 0.5, -r * 0.5), col, r * 0.1)
	_poly(ci, [c + Vector2(r * 0.9, -r * 0.9), c + Vector2(r * 0.2, -r * 0.55), c + Vector2(r * 0.55, -r * 0.2)], col)
	_poly(ci, [c + Vector2(-r * 0.7, r * 0.7), c + Vector2(-r * 0.9, r * 0.35), c + Vector2(-r * 0.55, r * 0.5)], col.darkened(0.2))

static func _hand(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_rect(Rect2(c + Vector2(-r * 0.45, -r * 0.05), Vector2(r * 0.9, r * 0.75)), col, true)
	for i in 4:
		ci.draw_rect(Rect2(c + Vector2(-r * 0.45 + float(i) * r * 0.24, -r * (0.7 - float(i % 2) * 0.12)), Vector2(r * 0.19, r * 0.8)), col, true)
	_poly(ci, [c + Vector2(-r * 0.45, r * 0.1), c + Vector2(-r * 0.85, -r * 0.1), c + Vector2(-r * 0.7, r * 0.3)], col)

static func _chevrons(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	for i in 2:
		var y := c.y + r * (0.15 - float(i) * 0.5)
		_line(ci, Vector2(c.x - r * 0.6, y + r * 0.35), Vector2(c.x, y - r * 0.15), col, r * 0.2)
		_line(ci, Vector2(c.x + r * 0.6, y + r * 0.35), Vector2(c.x, y - r * 0.15), col, r * 0.2)

static func _crosshair(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c, r * 0.55, 0.0, TAU, 24, col, r * 0.12, true)
	_line(ci, c + Vector2(-r * 0.9, 0), c + Vector2(-r * 0.3, 0), col, r * 0.1)
	_line(ci, c + Vector2(r * 0.9, 0), c + Vector2(r * 0.3, 0), col, r * 0.1)
	_line(ci, c + Vector2(0, -r * 0.9), c + Vector2(0, -r * 0.3), col, r * 0.1)
	_line(ci, c + Vector2(0, r * 0.9), c + Vector2(0, r * 0.3), col, r * 0.1)

static func _map(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci, [c + Vector2(-r * 0.85, -r * 0.55), c + Vector2(-r * 0.3, -r * 0.7), c + Vector2(r * 0.3, -r * 0.5), c + Vector2(r * 0.85, -r * 0.7), c + Vector2(r * 0.85, r * 0.55), c + Vector2(r * 0.3, r * 0.7), c + Vector2(-r * 0.3, r * 0.5), c + Vector2(-r * 0.85, r * 0.7)], col)
	_line(ci, c + Vector2(-r * 0.3, -r * 0.7), c + Vector2(-r * 0.3, r * 0.5), Color(0, 0, 0, 0.35), r * 0.07)
	_line(ci, c + Vector2(r * 0.3, -r * 0.5), c + Vector2(r * 0.3, r * 0.7), Color(0, 0, 0, 0.35), r * 0.07)

static func _scroll(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.7), Vector2(r * 1.1, r * 1.4)), col, true)
	for i in 3:
		_line(ci, c + Vector2(-r * 0.3, -r * 0.35 + float(i) * r * 0.35), c + Vector2(r * 0.3, -r * 0.35 + float(i) * r * 0.35), Color(0, 0, 0, 0.45), r * 0.1)


# Compact original 2D inventory silhouettes, intentionally readable at phone scale.
static func _leaf(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci, [c + Vector2(0, -r), c + Vector2(r * 0.78, -r * 0.18), c + Vector2(r * 0.48, r * 0.62), c + Vector2(0, r * 0.9), c + Vector2(-r * 0.58, r * 0.42), c + Vector2(-r * 0.72, -r * 0.22)], col)
	_line(ci, c + Vector2(-r * 0.48, r * 0.52), c + Vector2(r * 0.48, -r * 0.48), col.darkened(0.3), r * 0.11)

static func _mushroom(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_rect(Rect2(c + Vector2(-r * 0.22, -r * 0.05), Vector2(r * 0.44, r * 0.85)), Color(0.9, 0.82, 0.67), true)
	_poly(ci, [c + Vector2(-r * 0.9, 0), c + Vector2(-r * 0.65, -r * 0.58), c + Vector2(0, -r * 0.92), c + Vector2(r * 0.65, -r * 0.58), c + Vector2(r * 0.9, 0)], col)
	ci.draw_circle(c + Vector2(-r * 0.35, -r * 0.38), r * 0.1, Color(1, 1, 1, 0.8))
	ci.draw_circle(c + Vector2(r * 0.3, -r * 0.48), r * 0.1, Color(1, 1, 1, 0.8))

static func _fish(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci, [c + Vector2(-r, 0), c + Vector2(-r * 0.45, -r * 0.55), c + Vector2(r * 0.45, -r * 0.42), c + Vector2(r * 0.72, 0), c + Vector2(r * 0.45, r * 0.42), c + Vector2(-r * 0.45, r * 0.55)], col)
	_poly(ci, [c + Vector2(r * 0.58, 0), c + Vector2(r, -r * 0.55), c + Vector2(r, r * 0.55)], col.darkened(0.2))
	ci.draw_circle(c + Vector2(-r * 0.52, -r * 0.08), r * 0.08, Color(0.05, 0.08, 0.1))

static func _ore(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci, [c + Vector2(-r * 0.82, r * 0.35), c + Vector2(-r * 0.55, -r * 0.48), c + Vector2(0, -r * 0.9), c + Vector2(r * 0.72, -r * 0.38), c + Vector2(r * 0.82, r * 0.42), c + Vector2(r * 0.1, r * 0.82)], col)
	_line(ci, c + Vector2(-r * 0.48, -r * 0.25), c + Vector2(r * 0.45, r * 0.32), col.lightened(0.35), r * 0.1)

static func _stone(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci, [c + Vector2(-r * 0.9, r * 0.55), c + Vector2(-r * 0.72, -r * 0.2), c + Vector2(-r * 0.2, -r * 0.78), c + Vector2(r * 0.5, -r * 0.65), c + Vector2(r * 0.88, r * 0.08), c + Vector2(r * 0.52, r * 0.72), c + Vector2(-r * 0.35, r * 0.82)], col)

static func _wood(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_rect(Rect2(c + Vector2(-r * 0.62, -r * 0.55), Vector2(r * 1.24, r * 1.1)), col, true)
	ci.draw_circle(c + Vector2(0, 0), r * 0.36, col.lightened(0.28))
	ci.draw_circle(c + Vector2(0, 0), r * 0.2, col.darkened(0.2))

static func _crystal(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci, [c + Vector2(0, -r), c + Vector2(r * 0.58, -r * 0.25), c + Vector2(r * 0.45, r * 0.7), c + Vector2(0, r), c + Vector2(-r * 0.5, r * 0.5), c + Vector2(-r * 0.58, -r * 0.25)], col)
	_line(ci, c, c + Vector2(0, r * 0.9), col.lightened(0.4), r * 0.1)

static func _shell(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c + Vector2(0, r * 0.18), r * 0.78, PI, TAU, 18, col, r * 0.32, true)
	for i in 4:
		var x := (float(i) - 1.5) * r * 0.34
		_line(ci, c + Vector2(0, r * 0.12), c + Vector2(x, -r * 0.48), col.lightened(0.25), r * 0.07)

static func _feather(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci, [c + Vector2(-r * 0.12, r), c + Vector2(-r * 0.62, r * 0.1), c + Vector2(-r * 0.48, -r * 0.62), c + Vector2(0, -r), c + Vector2(r * 0.48, -r * 0.55), c + Vector2(r * 0.2, r * 0.42)], col)
	_line(ci, c + Vector2(-r * 0.12, r), c + Vector2(0, -r * 0.82), col.darkened(0.25), r * 0.09)

static func _egg(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c, r * 0.66, col)
	ci.draw_circle(c + Vector2(0, -r * 0.22), r * 0.52, col.lightened(0.18))

static func _bottle(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_rect(Rect2(c + Vector2(-r * 0.2, -r * 0.88), Vector2(r * 0.4, r * 0.25)), col.darkened(0.2), true)
	ci.draw_rect(Rect2(c + Vector2(-r * 0.48, -r * 0.58), Vector2(r * 0.96, r * 1.35)), col, true)
	ci.draw_rect(Rect2(c + Vector2(-r * 0.35, r * 0.1), Vector2(r * 0.7, r * 0.5)), col.lightened(0.22), true)

static func _grain(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_line(ci, c + Vector2(0, r * 0.9), c + Vector2(0, -r * 0.85), col.darkened(0.15), r * 0.1)
	for i in 5:
		var y := r * (0.55 - float(i) * 0.3)
		ci.draw_circle(c + Vector2(-r * 0.24, y), r * 0.18, col)
		ci.draw_circle(c + Vector2(r * 0.24, y - r * 0.12), r * 0.18, col.lightened(0.12))

static func _dragon(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_poly(ci, [c + Vector2(-r * 0.78, r * 0.3), c + Vector2(-r * 0.4, -r * 0.42), c + Vector2(0, -r * 0.65), c + Vector2(r * 0.6, -r * 0.28), c + Vector2(r * 0.9, r * 0.18), c + Vector2(r * 0.35, r * 0.62), c + Vector2(-r * 0.25, r * 0.72)], col)
	_poly(ci, [c + Vector2(-r * 0.3, -r * 0.32), c + Vector2(-r * 0.9, -r * 0.9), c + Vector2(-r * 0.55, -r * 0.1)], col.lightened(0.2))
	ci.draw_circle(c + Vector2(r * 0.5, -r * 0.08), r * 0.07, Color(1.0, 0.8, 0.2))
