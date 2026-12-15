extends SceneTree

const Journey = preload("res://scripts/journey.gd")
var failed := false

func _initialize() -> void:
	change_scene_to_file("res://scenes/EarthPass.tscn")
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(label,": ",ok)
	if not ok:
		failed = true

func _run() -> void:
	await scene_changed
	var hero = current_scene.player
	var path := "user://journey_test_%d.json"%Time.get_ticks_usec()
	var j := Journey.new(hero,path)
	check(not j.use("salve") and j.bag.salve==3,"full health")
	hero.take_hit(50.)
	check(j.use("salve") and hero.hp==95. and j.bag.salve==2,"heal")
	for i in 5:
		j.reward("melee",i==4,0)
	check(j.level==2 and j.xp==10 and j.points()==1,"first level")
	check(j.grow(1) and not j.grow(0) and j.points()==0,"spend once")
	check(is_equal_approx(hero._run_build.stats.damage_mult,1.12),"damage stat")
	var hp: float = hero.hp
	check(j.use("charm_guard") and hero.max_hp==113. and is_equal_approx(hero.hp/113.,hp/103.),"wear")
	check(j.use("charm_guard") and is_equal_approx(hero.hp,hp) and hero.max_hp==103.,"remove")
	check(not j.enhance("edge_proto") and j.shards==5,"insufficient shards")
	j.cache(0)
	check(j.enhance("edge_proto") and j.shards==2,"enhance")
	j.use("core_pulse")
	j.use("charm_guard")
	check(not j.save_failed and FileAccess.file_exists(path),"save")
	var loaded := Journey.new(hero,path)
	check(loaded.equipped==j.equipped and loaded.traits==j.traits and loaded.bag==j.bag and loaded.shards==j.shards,"reload")
	check(hero.spirit_max==112. and hero.max_hp==113. and is_equal_approx(hero._run_build.stats.damage_mult,1.14),"stats after reload")
	loaded.save()
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string("invalid")
	file.close()
	var backup := Journey.new(hero,path)
	check(backup.recovered and backup.bag==loaded.bag,"corruption recovery")
	backup.cache(1)
	check(not backup.save_failed and not backup.recovered,"restore main file")
	check(backup.use("warden_seal") and hero.max_hp==115. and hero._run_build.stats.damage_reduction==0.,"same slot replacement")
	# Exercise the bare weapon path, then a matching and upgraded soul.
	check(backup.switch_weapon(1) and backup.equipped.weapon=="" and hero.current_weapon_index==1,"base spear")
	check(is_equal_approx(hero._run_build.stats.damage_mult,1.04),"no residual sword stats")
	var bare := Journey.new(hero,path)
	check(bare.active_weapon==1 and bare.equipped.weapon=="","bare weapon persisted")
	bare.collect("breaker_lance")
	bare.collect("vigil_blade")
	check(bare.use("breaker_lance") and hero.pose.hands[1].visible and is_equal_approx(hero._run_build.stats.attack_speed,.06),"equip spear")
	bare.shards = 6
	check(bare.enhance("breaker_lance") and hero.suit.get_shader_parameter("resonance")==2.,"weapon glow rank")
	check(bare.use("vigil_blade") and hero.current_weapon_index==2 and hero.pose.hands[2].visible,"equip hammer")
	check(bare.use("vigil_blade") and hero.current_weapon_index==2 and hero.suit.get_shader_parameter("resonance")==0.,"unequip keeps base")
	check(bare.switch_weapon(1) and bare.equipped.weapon=="breaker_lance","switch restores matching soul")
	var old_save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	old_save.erase("active_weapon")
	old_save.erase("mill_open")
	old_save.erase("mill_rewarded")
	file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(old_save))
	file.close()
	hero._apply_weapon(0)
	var legacy := Journey.new(hero,path)
	check(legacy.active_weapon==1 and hero.current_weapon_index==1 and hero.suit.get_shader_parameter("resonance")==2.,"legacy weapon restored")
	check(not legacy.switch_weapon(3) and not legacy.switch_weapon(-1),"ignore invalid weapon")
	var bank: int = legacy.shards
	legacy.kindle("ridge",false)
	legacy.kindle("temple",false)
	legacy.kindle("ferry",true)
	var rekindled := Journey.new(hero,path)
	check(rekindled.beacons.size()==3 and rekindled.bag.has("core_prism"),"lamp save")
	check(rekindled.kindle("ferry",true)=="" and rekindled.shards==bank+12,"no double reward")
	rekindled.solve_tower()
	var solved := Journey.new(hero,path)
	check(solved.tower_solved and solved.solve_tower()=="" and solved.bag.has("citadel_core"),"persist tower")
	check(not legacy.mill_open and not legacy.mill_rewarded,"legacy mill starts closed")
	var before: int = solved.shards
	check(solved.toggle_mill()!="" and solved.shards==before+5,"mill first open")
	var opened := Journey.new(hero,path)
	check(opened.mill_open and opened.toggle_mill()=="","persist and close mill")
	var closed := Journey.new(hero,path)
	check(not closed.mill_open and closed.toggle_mill()=="" and closed.shards==before+5,"no double mill reward")
	for ext in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+ext):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+ext))
	quit(1 if failed else 0)
