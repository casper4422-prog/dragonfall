extends SceneTree
## Task 13: deterministic recipes, upgrades, protected inventory and death rewards.

const Rules := preload("res://scripts/items/rules.gd")
const Inventory := preload("res://scripts/items/inventory.gd")
const Gun := preload("res://scripts/gun.gd")

var failures := 0
var checks := 0


func _initialize() -> void:
	_recipes()
	_inventory()
	_rarity()
	_death()
	print("%d/%d ITEMS CHECKS PASSED" % [checks - failures, checks])
	quit(1 if failures else 0)


func check(what: String, ok: bool) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		failures += 1


func _recipes() -> void:
	var cases := [
		["fire", "air", "lightning"], ["water", "air", "ice"], ["earth", "water", "wood"],
		["fire", "water", "steam"], ["fire", "earth", "magma"], ["earth", "air", "sand"],
		["light", "fire", "solar"], ["light", "water", "purify"], ["light", "earth", "crystal"],
		["light", "air", "speed"], ["dark", "fire", "hellfire"], ["dark", "water", "poison"],
		["dark", "earth", "gravity"], ["dark", "air", "silence"], ["light", "dark", "void"],
	]
	check("six basic cores, fifteen unique subcores", Rules.CORES.size() == 6 and Rules.RECIPES.size() == 15)
	for c in cases:
		check("%s + %s = %s, both orders" % c, Rules.combine(c[0], c[1]) == c[2] and Rules.combine(c[1], c[0]) == c[2])
	check("same core, invalid core, and subcore input rejected", Rules.combine("fire", "fire") == "" and Rules.combine("fake", "air") == "" and Rules.combine("ice", "fire") == "")
	check("decided effect tags only", Rules.effect("wood") == "heal" and Rules.effect("steam") == "blind" and Rules.effect("magma") == "burn_ground" and Rules.effect("sand") == "slow" and Rules.effect("lightning") == "")
	check("void designated rarest", Rules.RAREST_SUBCORE == "void")


func _inventory() -> void:
	var inv := Inventory.new()
	check("invalid awards refused", not inv.add_core("void") and not inv.add_core("fire", -1) and not inv.add_souls(0) and not inv.add_material("", 1))
	check("craft rejects missing ingredients and leaves stash intact", inv.add_core("fire", 2) and inv.craft_subcore("fire", "air") == "" and inv.core_count("fire") == 2)
	inv.add_core("air")
	check("craft consumes exactly one of each and creates a subcore", inv.craft_subcore("air", "fire") == "lightning" and inv.core_count("fire") == 1 and inv.core_count("air") == 0 and inv.core_count("lightning") == 1)
	check("crafted subcore cannot be crafted again or used as an ingredient", inv.craft_subcore("air", "fire") == "" and inv.craft_subcore("lightning", "fire") == "" and inv.core_count("lightning") == 1)
	check("invalid gear and duplicate id refused", not inv.register_gear("", "weapon") and not inv.register_gear("bad", "unknown") and not inv.register_gear("bad", "weapon", -1.0) and inv.register_gear("pistol", "weapon", 30.0) and not inv.register_gear("pistol", "weapon", 1.0))
	check("new gun plain and common", inv.gear_info("pistol").core == "" and inv.gear_info("pistol").rarity == Rules.Rarity.COMMON)
	check("socket transfers subcore out of stash", inv.socket("pistol", "lightning") and inv.core_count("lightning") == 0 and inv.gear_info("pistol").core == "lightning")
	check("invalid replacement is atomic", not inv.socket("pistol", "ice") and not inv.socket("pistol", "lightning") and inv.gear_info("pistol").core == "lightning")
	check("replacement returns previous socket", inv.socket("pistol", "fire") and inv.core_count("lightning") == 1 and inv.core_count("fire") == 0)
	check("unsocket returns core once", inv.unsocket("pistol") and inv.core_count("fire") == 1 and not inv.unsocket("pistol") and inv.gear_info("pistol").core == "")
	inv.register_gear("dragon", "mecha", 50.0)
	for core in Rules.CORES:
		if inv.core_count(core) == 0:
			inv.add_core(core)
		check("mecha accepts basic " + core, inv.socket("dragon", core))
	check("mecha rejects subcore without consuming it", not inv.socket("dragon", "lightning") and inv.core_count("lightning") == 1 and inv.gear_info("dragon").core == "dark")
	inv.register_gear("armor", "armor")
	check("armor core socket deferred; stash intact", not inv.socket("armor", "fire") and inv.core_count("fire") == 1)
	var copy: Dictionary = inv.gear_info("dragon")
	copy.rarity = -100
	check("gear snapshot is detached", inv.gear_info("dragon").rarity == Rules.Rarity.COMMON)


func _rarity() -> void:
	var inv := Inventory.new()
	var base: float = Gun.SPECS.rifle.damage
	inv.register_gear("rifle", "weapon", base)
	inv.register_gear("armor", "armor")
	inv.register_gear("mecha", "mecha", 20.0)
	check("common has the actual base-gun damage", is_equal_approx(inv.damage("rifle"), base))
	check("insufficient souls do not upgrade", not inv.raise_rarity("rifle") and inv.gear_info("rifle").rarity == Rules.Rarity.COMMON)
	var total := 0
	for cost in Rules.SOUL_COSTS:
		total += cost
	inv.add_souls(total * 3)
	for id in ["rifle", "armor", "mecha"]:
		for rank in range(Rules.Rarity.UNCOMMON, Rules.Rarity.MYTHIC + 1):
			var before := inv.souls()
			check("%s reaches %s at documented cost" % [id, Rules.RARITY_NAMES[rank]], inv.raise_rarity(id) and inv.gear_info(id).rarity == rank and before - inv.souls() == Rules.SOUL_COSTS[rank - 1])
			if id == "rifle":
				check("damage from unchanged base at " + Rules.RARITY_NAMES[rank], is_equal_approx(inv.damage(id), base * Rules.DAMAGE_MULTIPLIERS[rank]))
	check("all upgrade types spend exact souls", inv.souls() == 0)
	inv.add_souls(20)
	check("mythic cap does not charge, no skipping or unknown id", not inv.raise_rarity("rifle") and not inv.raise_rarity("missing") and inv.souls() == 20)
	check("invalid damage inputs return zero", Rules.damage(-1.0, 1) == 0.0 and Rules.damage(10.0, -1) == 0.0 and Rules.damage(10.0, 4) == 0.0 and inv.damage("missing") == 0.0)


func _death() -> void:
	var victim := Inventory.new()
	var killer := Inventory.new()
	victim.add_souls(10)
	victim.add_core("fire", 2)
	victim.add_core("air")
	victim.add_core("earth")
	victim.craft_subcore("fire", "air")
	victim.add_material("ore", 7)
	victim.add_material("wood", 3)
	killer.add_souls(2)
	killer.add_material("ore", 4)
	victim.register_gear("rifle", "weapon", 85.0)
	victim.register_gear("armor", "armor")
	victim.register_gear("beetle", "mecha", 20.0)
	victim.socket("rifle", "lightning")
	victim.socket("beetle", "earth")
	victim.raise_rarity("rifle")
	victim.raise_rarity("rifle")
	victim.raise_rarity("armor")
	victim.raise_rarity("beetle")
	var protected_souls := victim.souls() + int(victim.gear_info("rifle").invested_souls) + int(victim.gear_info("armor").invested_souls)
	var pet_before := victim.gear_info("beetle")
	check("death occurs once", victim.resolve_death(killer) and victim.is_dead())
	check("gun and armor destroyed, mecha pet and upgrades survive", victim.gear_info("rifle").is_empty() and victim.gear_info("armor").is_empty() and victim.gear_info("beetle") == pet_before)
	check("victim keeps stash and socketed subcore", victim.core_count("fire") == 1 and victim.core_count("lightning") == 1 and victim.gear_info("beetle").core == "earth")
	check("victim's spent gear souls returned, pet's invested souls retained", victim.souls() == protected_souls and victim.souls() + int(victim.gear_info("beetle").invested_souls) == 10)
	check("killer gets transferred materials and exactly one new soul", killer.souls() == 3 and killer.material_count("ore") == 11 and killer.material_count("wood") == 3 and victim.material_count("ore") == 0 and victim.material_count("wood") == 0)
	check("killer gets no upgrades", killer.core_count("fire") == 0 and killer.core_count("lightning") == 0 and killer.gear_info("rifle").is_empty() and killer.gear_info("beetle").is_empty())
	check("duplicate death cannot pay twice", not victim.resolve_death(killer) and killer.souls() == 3 and killer.material_count("ore") == 11)
	check("dead player cannot forge, craft, upgrade or socket", not victim.register_gear("new", "weapon", 10.0) and victim.craft_subcore("fire", "air") == "" and not victim.raise_rarity("beetle") and not victim.unsocket("beetle"))
	check("new life can reforge and recover element", victim.begin_life() and not victim.begin_life() and victim.register_gear("rifle", "weapon", 85.0) and victim.socket("rifle", "lightning") and victim.raise_rarity("rifle"))
	victim.add_material("ore", 3)
	check("self/environmental death does not mint a PvP soul", victim.resolve_death(victim) and victim.material_count("ore") == 0 and victim.souls() == protected_souls and killer.souls() == 3)
	check("second life death did not duplicate subcore", victim.core_count("lightning") == 1)
	var environmental := Inventory.new()
	environmental.add_material("ore")
	environmental.add_souls(2)
	check("no-killer death loses materials but keeps souls", environmental.resolve_death() and environmental.material_count("ore") == 0 and environmental.souls() == 2)
