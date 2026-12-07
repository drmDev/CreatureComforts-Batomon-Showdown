extends RefCounted
## Pure helpers for the held one-shot trinket reminders.
##
## Extracted from mod_main.gd. The panel shows a count and description for each
## tracked trinket the player is holding; one-shot trinkets are removed from
## run.trinket_ids when consumed, so a plain count is enough.

# IDs follow the game's snake_case convention (e.g. "treasure_map").
const TRACKED_DESCRIPTIONS := {
	"mini_duplicator": "Next non-unique trinket gift: +1 copy",
	"mega_duplicator": "Next non-unique trinket gift: +2 copies",
	"treasure_map": "Next trinket gift: +1 rarity tier",	
	"greedy_gloves": "Next Trinket gift: take all choices",
	"upgrade_disc": "Next monster purchase: +1 level",
	"mega_upgrade_disc": "Monster reaches level 3: level it again",
	"speed_whistle": "Next monster purchase: +12% CD",	
	"power_band": "First monster purchase each day: +20 dmg",
	"ancient_plume": "Only have 1 mon: gain +1 Multicast",
	"candy_jar": "On battle start: common and uncommons level to 3"
}


## Always-on trinkets: they stay listed on the Alerts tab but never expand the
## panel or play the chime on their own, since holding them is not news.
const PASSIVE_IDS := ["power_band", "candy_jar"]


static func is_passive(id: String) -> bool:
	return PASSIVE_IDS.has(id)


## True when any entry is not passive.
static func has_attention_entry(entries: Array) -> bool:
	for entry in entries:
		if not is_passive(str(entry.get("id", ""))):
			return true
	return false


## Held count per entry id, the baseline for has_new_attention().
static func count_map(entries: Array) -> Dictionary:
	var counts := {}
	for entry in entries:
		var key := str(entry.get("id", ""))
		counts[key] = int(counts.get(key, 0)) + int(entry.get("count", 1))
	return counts


## True when a non-passive entry has a higher count than `baseline` (an id map
## from count_map()); a missing baseline id counts as zero.
static func has_new_attention(entries: Array, baseline: Dictionary) -> bool:
	var current := count_map(entries)
	for key in current:
		if is_passive(str(key)):
			continue
		if int(current[key]) > int(baseline.get(key, 0)):
			return true
	return false


## Build panel entries for the tracked ids present in `held_ids`.
## `name_resolver` is called with each trinket id (e.g. formatter.format_trinket_name).
## Entries follow TRACKED_DESCRIPTIONS order and omit zero counts.
static func build_entries(held_ids, name_resolver: Callable) -> Array:
	var counts := {}
	for tid in held_ids:
		var key := str(tid)
		if TRACKED_DESCRIPTIONS.has(key):
			counts[key] = counts.get(key, 0) + 1

	var entries: Array = []
	for tid in TRACKED_DESCRIPTIONS.keys():
		var count: int = int(counts.get(tid, 0))
		if count <= 0:
			continue
		entries.append({
			"id": tid,
			"name": name_resolver.call(tid),
			"count": count,
			"desc": TRACKED_DESCRIPTIONS[tid],
		})
	return entries
