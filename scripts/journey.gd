extends RefCounted

const PATH := "user://earth_journey_v1.json"
const MAX_LEVEL := 30
const SLOTS := ["weapon","core","charm"]
const SLOT_NAMES := ["兵魂","灵核","护符"]
const WEAPON_IDS := ["edge_proto","breaker_lance","vigil_blade"]
const WEAPON_NAMES := ["长剑","长枪","重锤"]
const TRAITS := ["体魄","锋芒","凝神"]
const ICONS := {
	"edge_proto":0,"breaker_lance":1,"vigil_blade":2,"core_pulse":3,"core_prism":4,
	"citadel_core":5,"charm_guard":6,"warden_seal":7,"charm_hunter":8,"salve":9,"dew":10
}
const NAMES := {
	"edge_proto":"青锋","breaker_lance":"破阵","vigil_blade":"守夜","core_pulse":"潮生石",
	"core_prism":"流光晶","citadel_core":"山心珀","charm_guard":"平安扣","warden_seal":"守关印",
	"charm_hunter":"逐日佩","salve":"回春丹","dew":"清灵露"
}
const STATS := {
	"max_hp":"生命上限","spirit_max":"灵力上限","spirit_regen":"每秒回灵","parry_guard":"招架护盾",
	"damage_mult":"攻击伤害","attack_speed":"攻击速度","guard_spirit":"承伤回灵","counter_damage":"反震伤害",
	"damage_reduction":"伤害减免","elite_bonus":"精英增伤","resonance_bonus":"共鸣增伤"
}
const PERCENT := ["damage_mult","attack_speed","damage_reduction","elite_bonus","resonance_bonus"]
const LOOT := [
	["charm_guard","core_pulse","warden_seal"],
	["core_prism","breaker_lance","charm_hunter"],
	["vigil_blade","citadel_core"]
]
var catalog := {}
var level := 1
var xp := 0
var shards := 0
var traits := [0,0,0]
var bag := {"edge_proto":1,"salve":3,"dew":2}
var equipped := {"weapon":"edge_proto","core":"","charm":""}
var active_weapon := 0
var hero
var path := ""
var save_failed := false
var recovered := false
var cleared := 0
var beacons := {}
var tower_solved := false
var mill_open := false
var mill_rewarded := false

func _init(actor, store_path: String) -> void:
	hero = actor
	path = store_path
	var items: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/equipment_pool.json"))
	for item in items:
		catalog[item.item_id] = item
	if not path.is_empty():
		if not _load_file(path):
			recovered = _load_file(path+".bak")
	rebuild()
	_apply_loadout()
	hero.hp = hero.max_hp
	hero.spirit = hero.spirit_max

func _load_file(file: String) -> bool:
	if not FileAccess.file_exists(file):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file))!=OK:
		return false
	var data = json.data
	if not data is Dictionary or data.get("version")!=1 or not data.get("bag") is Dictionary:
		return false
	if not data.get("equipped") is Dictionary or not data.get("traits") is Array or data.traits.size()!=3:
		return false
	for field in ["level","xp","shards","cleared"]:
		if typeof(data.get(field)) not in [TYPE_INT,TYPE_FLOAT]:
			return false
	for value in data.traits+data.bag.values():
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT]:
			return false
	level = clampi(int(data.level),1,MAX_LEVEL)
	xp = clampi(int(data.xp),0,required()-1)
	shards = maxi(0,int(data.shards))
	cleared = maxi(0,int(data.cleared))
	tower_solved = data.get("tower_solved",false)==true
	mill_open = data.get("mill_open",false)==true
	mill_rewarded = data.get("mill_rewarded",false)==true
	if data.get("beacons") is Array:
		for id in data.beacons:
			if id is String:
				beacons[id] = true
	for i in 3:
		traits[i] = clampi(int(data.traits[i]),0,points())
	bag.clear()
	for id in data.bag:
		if ICONS.has(id) and data.bag[id]>0:
			bag[id] = clampi(int(data.bag[id]),1,4 if catalog.has(id) else 99)
	if not bag.has("edge_proto"):
		bag.edge_proto = 1
	for slot in SLOTS:
		var id = data.equipped.get(slot,"")
		equipped[slot] = id if bag.has(id) and catalog.has(id) and catalog[id].slot==slot else ""
	# Older saves had a soul but no separate field for an unenchanted weapon.
	active_weapon = WEAPON_IDS.find(equipped.weapon)
	if active_weapon<0:
		var saved = data.get("active_weapon",0)
		active_weapon = clampi(int(saved),0,WEAPON_IDS.size()-1) if typeof(saved) in [TYPE_INT,TYPE_FLOAT] else 0
	return true

func save() -> void:
	if path.is_empty():
		return
	save_failed = true
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not file:
		return
	file.store_string(JSON.stringify({"version":1,"level":level,"xp":xp,"shards":shards,
		"traits":traits,"bag":bag,"equipped":equipped,"active_weapon":active_weapon,"cleared":cleared,
		"beacons":beacons.keys(),"tower_solved":tower_solved,
		"mill_open":mill_open,"mill_rewarded":mill_rewarded}))
	file.flush()
	var error := file.get_error()
	file.close()
	if error!=OK:
		return
	var dest := ProjectSettings.globalize_path(path)
	if not recovered and FileAccess.file_exists(dest) and DirAccess.rename_absolute(dest,dest+".bak")!=OK:
		return
	save_failed = DirAccess.rename_absolute(dest+".tmp",dest)!=OK
	if not save_failed:
		recovered = false

func sorted_items() -> Array:
	var ids := bag.keys()
	ids.sort_custom(func(a,b): return ICONS[a]<ICONS[b])
	return ids

func kindle(id: String, final_light: bool) -> String:
	if beacons.has(id):
		return ""
	beacons[id] = true
	shards += 4
	var reward := "灵砂 +4"
	if final_light:
		reward += "   "+collect("core_prism")
	save()
	return reward

func solve_tower() -> String:
	if tower_solved:
		return ""
	tower_solved = true
	var reward := collect("citadel_core")
	save()
	return reward

func toggle_mill() -> String:
	mill_open = not mill_open
	var reward := ""
	if mill_open and not mill_rewarded:
		mill_rewarded = true
		shards += 5
		reward = collect("dew")+"    灵砂 +5"
	save()
	return reward

func required() -> int:
	return 55+25*level

func points() -> int:
	return level-1-traits[0]-traits[1]-traits[2]

func grow(index: int) -> bool:
	if points()<=0 or index<0 or index>2:
		return false
	traits[index] += 1
	rebuild()
	save()
	return true

func reward(kind: String, final_unit: bool, stage: int) -> String:
	var reward_xp: int = {"melee":18,"ranged":24,"charger":45,"boss":130}[kind]
	var text := "修为 +%d"%reward_xp
	if level<MAX_LEVEL:
		xp += reward_xp
		while level<MAX_LEVEL and xp>=required():
			xp -= required()
			level += 1
			rebuild()
			text = "升至 %d 级   ·   修行点 +1"%level
		if level==MAX_LEVEL:
			xp = 0
	else:
		shards += 1
		text = "灵砂 +1"
	shards += 2 if kind=="charger" else 1
	if final_unit:
		var pool: Array = LOOT[mini(stage,2)]
		var id: String = pool[cleared%pool.size()]
		if stage==3:
			id = LOOT[2][(cleared+1)%2]
			cleared += 1
		text += "    "+collect(id)
	save()
	return text

func collect(id: String) -> String:
	if catalog.has(id) and bag.has(id):
		shards += 6
		return "重复装备  ·  灵砂 +6"
	if bag.get(id,0)>=99:
		shards += 1
		return "灵砂 +1"
	bag[id] = bag.get(id,0)+1
	return NAMES[id]+" +1"

func cache(index: int) -> String:
	var id: String = ["core_pulse","warden_seal","charm_hunter"][index]
	var label := collect(id)+"    "+collect("salve" if index!=1 else "dew")
	shards += 3
	save()
	return label+"    灵砂 +3"

func cost(id: String) -> int:
	return int(bag[id])*6

func enhance(id: String) -> bool:
	if not catalog.has(id) or not bag.has(id) or bag[id]>=4 or shards<cost(id):
		return false
	shards -= cost(id)
	bag[id] += 1
	rebuild()
	if id==equipped.weapon:
		_apply_loadout()
	save()
	return true

func properties(id: String) -> Dictionary:
	var stats := {}
	for key in catalog[id].base_stat:
		stats[key] = catalog[id].base_stat[key]*(1.+(bag[id]-1)*.25)
	return stats

func describe(key: String, value: float) -> String:
	return STATS[key]+"  +"+(str(snappedf(value*100.,.1))+"%" if key in PERCENT else str(snappedf(value,.01)))

func _apply_loadout() -> void:
	hero.set_loadout(active_weapon,bag.get(equipped.weapon,0))

func switch_weapon(index: int) -> bool:
	if index<0 or index>=WEAPON_IDS.size():
		return false
	var soul: String = WEAPON_IDS[index] if bag.has(WEAPON_IDS[index]) else ""
	if active_weapon==index and equipped.weapon==soul:
		return false
	active_weapon = index
	equipped.weapon = soul
	rebuild()
	_apply_loadout()
	save()
	return true

func use(id: String) -> bool:
	if bag.get(id,0)<1:
		return false
	if catalog.has(id):
		var slot: String = catalog[id].slot
		if slot=="weapon" and equipped.weapon!=id:
			return switch_weapon(WEAPON_IDS.find(id))
		equipped[slot] = "" if equipped[slot]==id else id
		rebuild()
		if slot=="weapon":
			_apply_loadout()
	else:
		if id=="salve" and hero.hp<hero.max_hp:
			hero.hp = minf(hero.max_hp,hero.hp+45.)
			hero._emit_hp()
		elif id=="dew" and hero.spirit<hero.spirit_max:
			hero.spirit = minf(hero.spirit_max,hero.spirit+55.)
			hero._emit_spirit()
		else:
			return false
		bag[id] -= 1
		if bag[id]==0:
			bag.erase(id)
	save()
	return true

func rebuild() -> void:
	var slots := {}
	for slot in SLOTS:
		var id: String = equipped[slot]
		if id!="":
			slots[slot] = {"base_stat":properties(id)}
	var old_hp: float = hero.max_hp
	var old_spirit: float = hero.spirit_max
	var hp_before: float = hero.hp
	var spirit_before: float = hero.spirit
	hero.apply_run_build({"slots":slots,"affixes":[]})
	hero.apply_story_blessing("cultivation",{
		"max_hp":(level-1)*3+traits[0]*10,"damage_mult":traits[1]*.04,
		"spirit_regen":traits[2]*.8,"spirit_max":traits[2]*6})
	# Keep the same fraction when caps change. Repeated gear swaps must never heal.
	hero.hp = hp_before*hero.max_hp/old_hp
	hero.spirit = spirit_before*hero.spirit_max/old_spirit
	hero._emit_hp()
	hero._emit_spirit()
