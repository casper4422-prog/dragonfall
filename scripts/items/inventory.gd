class_name DragonfallInventory
extends RefCounted
## In-memory raid inventory and protected progression. Server/game integration comes later.

const Rules := preload("res://scripts/items/rules.gd")
const PVP_SOUL_REWARD := 1
const KINDS: Array[String] = ["weapon", "armor", "mecha"]

var _souls := 0
var _cores: Dictionary[String, int] = {}
var _materials: Dictionary[String, int] = {}
var _gear: Dictionary[String, Dictionary] = {}
var _dead := false


func souls() -> int:
	return _souls


func core_count(id: String) -> int:
	return _cores.get(id, 0)


func material_count(id: String) -> int:
	return _materials.get(id, 0)


func gear_info(id: String) -> Dictionary:
	return _gear[id].duplicate(true) if _gear.has(id) else {}


func is_dead() -> bool:
	return _dead


## Authority should call this only for legitimately earned souls.
func add_souls(amount: int) -> bool:
	if amount <= 0:
		return false
	_souls += amount
	return true


## PvE awards basic cores; subcores are made by crafting.
func add_core(id: String, amount: int = 1) -> bool:
	if not Rules.is_core(id) or amount <= 0:
		return false
	_credit(_cores, id, amount)
	return true


func add_material(id: String, amount: int = 1) -> bool:
	if id.is_empty() or amount <= 0:
		return false
	_credit(_materials, id, amount)
	return true


func craft_subcore(a: String, b: String) -> String:
	var result := Rules.combine(a, b)
	if _dead or result.is_empty() or core_count(a) < 1 or core_count(b) < 1:
		return ""
	_credit(_cores, a, -1)
	_credit(_cores, b, -1)
	_credit(_cores, result, 1)
	return result


## Registers a new plain item; the future forge handles its material costs.
func register_gear(id: String, kind: String, base_damage: float = 0.0) -> bool:
	if _dead or id.is_empty() or _gear.has(id) or not KINDS.has(kind):
		return false
	if not is_finite(base_damage) or base_damage < 0.0 or (kind == "armor" and base_damage != 0.0):
		return false
	_gear[id] = {"kind": kind, "base_damage": base_damage, "rarity": Rules.Rarity.COMMON, "invested_souls": 0, "core": ""}
	return true


## Socketing transfers a core from the stash to gear; replacing returns the old core.
func socket(id: String, core: String) -> bool:
	if _dead or not _gear.has(id):
		return false
	var item: Dictionary = _gear[id]
	var old: String = item.core
	if core.is_empty() or not Rules.can_socket(item.kind, core) or core == old or core_count(core) < 1:
		return false
	_credit(_cores, core, -1)
	if not old.is_empty():
		_credit(_cores, old, 1)
	item.core = core
	return true


func unsocket(id: String) -> bool:
	if _dead or not _gear.has(id) or _gear[id].core == "":
		return false
	_credit(_cores, _gear[id].core, 1)
	_gear[id].core = ""
	return true


## Advance exactly one tier. Keep a record of spent souls so death cannot erase them.
func raise_rarity(id: String) -> bool:
	if _dead or not _gear.has(id):
		return false
	var item: Dictionary = _gear[id]
	var cost := Rules.next_cost(item.rarity)
	if cost < 0 or _souls < cost:
		return false
	_souls -= cost
	item.invested_souls += cost
	item.rarity += 1
	return true


func damage(id: String) -> float:
	if not _gear.has(id):
		return 0.0
	var item: Dictionary = _gear[id]
	return Rules.damage(item.base_damage, item.rarity)


## Consume a death once. Destroy gear, return its protected investments, and keep pets.
## PvP hands the killer only carried materials plus one new soul. PvE loses materials.
func resolve_death(killer: DragonfallInventory = null) -> bool:
	if _dead:
		return false
	_dead = true
	for id in _gear.keys():
		var item: Dictionary = _gear[id]
		if item.kind == "mecha":
			continue
		_souls += int(item.invested_souls)
		if item.core != "":
			_credit(_cores, item.core, 1)
		_gear.erase(id)
	if killer != null and killer != self:
		for id in _materials:
			killer.add_material(id, _materials[id])
		killer.add_souls(PVP_SOUL_REWARD)
	_materials.clear()
	return true


## Call when a new life starts at home, not on repeated damage to a corpse.
func begin_life() -> bool:
	if not _dead:
		return false
	_dead = false
	return true


func _credit(stock: Dictionary[String, int], id: String, change: int) -> void:
	var count: int = stock.get(id, 0) + change
	if count == 0:
		stock.erase(id)
	else:
		stock[id] = count
