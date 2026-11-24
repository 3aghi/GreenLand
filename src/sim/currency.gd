# STATUS: DONE
# SPEC: Three coin tiers. "coin" is the bronze base unit every price in the data files is written in.
#   100 bronze = 1 silver (silver_coin), 100 silver = 1 gold (gold_coin) -> 1 gold = 10,000 bronze. Gold is the most valuable.
#   Wallet maths (total / pay with change / give) lives here so shops, the player market, travel fees and AI all agree.
class_name Currency
extends RefCounted

const BRONZE := "coin"
const SILVER := "silver_coin"
const GOLD := "gold_coin"
const PER_SILVER := 100
const PER_GOLD := 10000

static func is_currency(item_id: String) -> bool:
	return item_id == BRONZE or item_id == SILVER or item_id == GOLD

## Everything the inventory holds, in bronze.
static func total(inv: Dictionary) -> int:
	return int(inv.get(BRONZE, 0)) + int(inv.get(SILVER, 0)) * PER_SILVER + int(inv.get(GOLD, 0)) * PER_GOLD

static func can_afford(inv: Dictionary, amount: int) -> bool:
	return total(inv) >= amount

## {"gold": g, "silver": s, "bronze": b} for an amount in bronze.
static func split(amount: int) -> Dictionary:
	var a := maxi(0, amount)
	return {"gold": a / PER_GOLD, "silver": (a % PER_GOLD) / PER_SILVER, "bronze": a % PER_SILVER}

static func _put(inv: Dictionary, id: String, n: int) -> void:
	if n <= 0: inv.erase(id)
	else: inv[id] = n

## Rewrites the wallet as the canonical gold/silver/bronze split of `amount`.
static func set_total(inv: Dictionary, amount: int) -> void:
	var s := split(amount)
	_put(inv, GOLD, int(s["gold"]))
	_put(inv, SILVER, int(s["silver"]))
	_put(inv, BRONZE, int(s["bronze"]))

## Takes `amount` bronze out of the wallet (change is returned in smaller coins). False and nothing changed when too poor.
static func pay(inv: Dictionary, amount: int) -> bool:
	if amount <= 0: return true
	var have := total(inv)
	if have < amount: return false
	set_total(inv, have - amount)
	return true

static func give(inv: Dictionary, amount: int) -> void:
	if amount <= 0: return
	set_total(inv, total(inv) + amount)

## "2g 5s 30b" (zero tiers skipped; "0b" for nothing). Used by UI and chat.
static func text(amount: int) -> String:
	var s := split(amount)
	var out: Array = []
	if int(s["gold"]) > 0: out.append("%dg" % int(s["gold"]))
	if int(s["silver"]) > 0: out.append("%ds" % int(s["silver"]))
	if int(s["bronze"]) > 0 or out.is_empty(): out.append("%db" % int(s["bronze"]))
	return " ".join(out)
