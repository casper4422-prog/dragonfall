extends RefCounted
## Pure item recipes and tuning. No combat, scene or persistence dependencies.

enum Rarity { COMMON, UNCOMMON, RARE, MYTHIC }

const CORES: Array[String] = ["fire", "water", "earth", "air", "light", "dark"]
const RECIPES := {
	"air+fire": "lightning",
	"air+water": "ice",
	"earth+water": "wood",
	"fire+water": "steam",
	"earth+fire": "magma",
	"air+earth": "sand",
	"fire+light": "solar",
	"light+water": "purify",
	"earth+light": "crystal",
	"air+light": "speed",
	"dark+fire": "hellfire",
	"dark+water": "poison",
	"dark+earth": "gravity",
	"air+dark": "silence",
	"dark+light": "void",
}
const EFFECTS := {"wood": "heal", "steam": "blind", "magma": "burn_ground", "sand": "slow"}
const RAREST_SUBCORE := "void"
const RARITY_NAMES: Array[String] = ["common", "uncommon", "rare", "mythic"]

# Provisional balance only: DESIGN.md specifies the order, not these values.
const SOUL_COSTS: Array[int] = [1, 2, 3] # each successive step
const DAMAGE_MULTIPLIERS: Array[float] = [1.0, 1.15, 1.30, 1.50]


static func combine(a: String, b: String) -> String:
	if a == b or not CORES.has(a) or not CORES.has(b):
		return ""
	var pair: Array[String] = [a, b]
	pair.sort()
	return RECIPES.get("+".join(pair), "")


static func is_core(id: String) -> bool:
	return CORES.has(id)


static func is_subcore(id: String) -> bool:
	return RECIPES.values().has(id)


## A recipe result carries a known effect tag, not a fabricated combat effect.
static func effect(id: String) -> String:
	return EFFECTS.get(id, "")


static func can_socket(kind: String, id: String) -> bool:
	return (kind == "weapon" and (is_core(id) or is_subcore(id))) or (kind == "mecha" and is_core(id))


static func next_cost(rank: int) -> int:
	return SOUL_COSTS[rank] if rank >= Rarity.COMMON and rank < Rarity.MYTHIC else -1


static func damage(base: float, rank: int) -> float:
	if not is_finite(base) or base < 0.0 or rank < Rarity.COMMON or rank > Rarity.MYTHIC:
		return 0.0
	return base * DAMAGE_MULTIPLIERS[rank]
