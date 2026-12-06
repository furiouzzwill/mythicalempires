extends RefCounted
## Kits are inventory grants, never a race, class, spawn, or quest lock.
const DEFAULT := "guard"
const KITS := {
	"guard": {"label": "Guard", "primary": "Worn Sword", "backup": "Worn Hatchet",
		"supply": "brightmeadow_loaf", "summary": "Worn sword · hatchet · travel bread"},
	"scout": {"label": "Scout", "primary": "Worn Bow", "backup": "Worn Sword",
		"supply": "minor_healing_potion", "summary": "Worn bow · spare sword · healing potion"},
}

static func normalize(id: Variant) -> String:
	return str(id) if id is String and KITS.has(id) else DEFAULT

## The current save format calls this a class internally; for shared-start
## heroes it is only the ruleset for the weapon equipped right now.
static func combat_style(weapon: Variant) -> String:
	var spec: Dictionary = weapon if weapon is Dictionary else {}
	return "ranger" if Weapons.look_of(spec).type == "bow" else "warrior"

static func make_weapon(item_name: String) -> Dictionary:
	var style := combat_style({"name": item_name})
	var item := Items.make_gear(style, "weapon", 1, 0, "", item_name)
	# Hatchet is lightweight melee; use the existing axe display and moves.
	if item_name == "Worn Hatchet":
		item["base"] = "axe"
	return item
