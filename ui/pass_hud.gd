extends Control

const ICONS = preload("res://assets/earth/icons.png")
const ITEMS = preload("res://assets/earth/items.png")
const VIGIL = preload("res://assets/earth/vigil.png")
const Journey = preload("res://scripts/journey.gd")
var selected := ""
var hint := ""
var hint_left := 0.
const Chapter = preload("res://world/earth_chapter.gd")
const Region = preload("res://world/terrace.gd")
const ATLAS = preload("res://assets/earth/atlas.png")
const GOLD = Color("ffda88")
const PALE = Color("fff4dd")
const INK = Color("101920df")
const CYAN = Color("7cfaff")
const NAMES = ["岩障","回潮","焚天"]
const KEYS = ["skill_1","skill_2","skill_3"]
var game
var hero
var focus := 0
var message := ""
var message_left := 0.
var hurt := 0.
var clock := 0.
var font := SystemFont.new()
var title := SystemFont.new()
var targets := {}
var numbers := []
var next_lane := 0
var touch := false
var pointer := -1
var view_pointer := -1
var mouse_look := false
var cursor_held := false
var focused := true
var stick := Vector2.ZERO
var touches := {}
var consumed_click := false
var map_pointer := -1
var drag_start := Vector2.ZERO
var drag_offset := Vector2.ZERO
var drag_area := Rect2()
var dragging := false
var from_atlas := false
var south := false
var drag_south := false
var health := 1.
var hover := ""
var wide := 1280.
var bottom := 720.

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	hero = game.player
	font.font_names = PackedStringArray(["Microsoft YaHei UI","PingFang SC","Noto Sans CJK SC"])
	title.font_names = PackedStringArray(["KaiTi","STKaiti","Noto Serif CJK SC"])
	title.font_weight = 700
	touch = DisplayServer.is_touchscreen_available() or "--touch" in OS.get_cmdline_user_args()

func notice(value: String, life := 1.1) -> void:
	message = value
	message_left = life

func can_strike() -> bool:
	return not consumed_click or not touches.is_empty()

func number(point: Vector3, damage: float, strong: bool) -> void:
	# The initial shock and the elemental follow-up often land on the same tick.
	var offset: float = [-79.,-18.,53.,107.][next_lane]
	next_lane = (next_lane+1)%4
	numbers.append([point,roundi(damage),.66,strong,offset])

func _process(delta: float) -> void:
	if not mouse_look and not touch and game.opening<=0. and get_tree().get_script()==null:
		mouse_look = true
	_sync_cursor()
	clock += delta
	wide = size.x
	bottom = size.y
	hint_left -= delta
	if not get_tree().paused:
		message_left -= delta
		hurt -= delta
		health = move_toward(health,hero.hp/hero.max_hp,delta*.65)
		for item in numbers:
			item[2] -= delta
		while not numbers.is_empty() and numbers[0][2]<=0:
			numbers.pop_front()
	hover = "" if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED else _at(get_local_mouse_position())
	queue_redraw()

func _text(p: Vector2, value: String, px := 18, col := PALE, centered := false, brush := false) -> void:
	var f := title if brush else font
	if centered:
		p.x -= f.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	p = p.round()
	draw_string_outline(f,p+Vector2.DOWN,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color(0,0,0,.58*col.a))
	draw_string(f,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func _strip(rect: Rect2, col := INK, feather := 18.) -> void:
	var a := rect.position
	var b := rect.end
	var l := Vector2(feather,0)
	var h := Vector2(0,rect.size.y)
	draw_polygon(PackedVector2Array([a,a+l,a+h+l,a+h]),PackedColorArray([Color(col,0),col,col,Color(col,0)]))
	draw_rect(Rect2(a+l,rect.size-l*2),col)
	draw_polygon(PackedVector2Array([b-h-l,b-h,b,b-l]),PackedColorArray([col,Color(col,0),Color(col,0),col]))

func _gem(p: Vector2, r: float, col := GOLD) -> void:
	var points := PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r])
	draw_colored_polygon(points,INK)
	points.append(points[0])
	draw_polyline(points,col,1.6,true)
	draw_circle(p,r*.36,col,true,-1,true)

func _frame(p: Vector2, w: float) -> void:
	for s in [-1,1]:
		draw_line(p,p+Vector2(s*w,0),Color(GOLD,.75),1.)
		_gem(p+Vector2(s*(w-4),0),4)
	_gem(p,6)

func _bar(p: Vector2, w: float, h: float, ratio: float, c: Color, trail := 0.) -> void:
	draw_rect(Rect2(p-Vector2(2,2),Vector2(w+4,h+4)),Color("120f14eb"))
	draw_rect(Rect2(p,Vector2(w,h)),Color("333038"))
	draw_rect(Rect2(p,Vector2(w*clampf(trail,0.,1.),h)),GOLD)
	var width := w*clampf(ratio,0.,1.)
	if width<.1:
		return
	var v := Vector2(width,0)
	var u := Vector2(0,h)
	draw_polygon(PackedVector2Array([p,p+v,p+v+u,p+u]),PackedColorArray([c.lightened(.19),c.lightened(.19),c.darkened(.27),c.darkened(.27)]))
	draw_line(p,p+v,Color("fff6cf9b"),1.)

func _icon(p: Vector2,r: float,i: int) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var center := Vector2(.247 if i%2==0 else .749,.246 if i<2 else .743)
	for k in range(64):
		var d := Vector2.RIGHT.rotated(TAU*k/64.)
		points.append(p+r*d)
		uv.append(center+d*.237)
	draw_circle(p,r+3,INK,true,-1,true)
	draw_polygon(points,PackedColorArray([Color.WHITE]),uv,ICONS)
	draw_arc(p,r,0,TAU,80,GOLD,1.5,true)

func _draw() -> void:
	targets.clear()
	if game==null or hero==null:
		return
	if game.opening>0. and not game.freeze and not game.bag_open:
		return
	if game.portrait:
		_button("portrait",Rect2(wide-91,27,52,46),"×")
		_button("framing",Rect2(wide-153,bottom-85,117,46),"全身" if game.portrait_zoom<.5 else "近景")
		for i in 3:
			var p := Vector2(65+i*77,bottom-65)
			var key := "weapon_%d"%(i+1)
			targets[key] = Rect2(p-Vector2.ONE*33,Vector2.ONE*66)
			var active: bool = hero.current_weapon_index==i
			draw_rect(targets[key],INK)
			_item(p,i,58)
			draw_rect(targets[key],GOLD if active else (PALE if hover==key else Color(GOLD,.42)),false,2.)
			if hover==key or active:
				_text(p+Vector2(0,-41),Journey.WEAPON_NAMES[i],16,GOLD if active else PALE,true)
		return
	var center := wide*.5
	if game.map_open:
		_atlas(true)
		return
	if game.crossing and not game.freeze:
		_strip(Rect2(center-135,19,270,46))
		_text(Vector2(center,50),"镜湖   ·   归舟" if game.on_island else "镜湖   ·   渡水",22,GOLD,true,true)
		_button("pause",Rect2(wide-78,25,58,43),"Ⅱ")
		return
	if game.survey:
		if dragging and from_atlas and map_pointer!=-1:
			_atlas(true)
			return
		_atlas(false)
		_strip(Rect2(center-160,22,320,52))
		_text(Vector2(center,56),"观山   ·   "+_district(),24,GOLD,true,true)
		_button("return",Rect2(wide-183,326,161,44),"返回行者")
		_button("mark",Rect2(wide-183,382,161,44),"标记此地",_passable(game.survey_point))
		var pt: Vector2 = game.cam.unproject_position(game.survey_point)
		draw_arc(pt,15,0,TAU,40,INK,4.,true)
		draw_arc(pt,15,0,TAU,40,GOLD,2.,true)
		_gem(pt,6)
		return
	if game.bag_open:
		_inventory()
		return
	if (game.in_intro() or game.state==game.State.FAREWELL) and not game.freeze:
		draw_rect(Rect2(0,0,wide,45),Color.BLACK)
		draw_rect(Rect2(0,bottom-61,wide,61),Color.BLACK)
		_text(Vector2(center,bottom-24),message,21,PALE,true)
		return
	if hurt>0.:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.8,.06,.01,hurt*.44))
	_world()
	_vitals()
	if not game.fighting():
		_strip(Rect2(center-131,19,262,46),Color("122029c7"),32)
		_text(Vector2(center,50),"土之国 · "+_district(),23,GOLD,true,true)
		_frame(Vector2(center,65),88.)
	else:
		_battle()
	var pause := Vector2(wide-49,48)
	draw_circle(pause,23.,INK,true,-1,true)
	draw_arc(pause,22.,0,TAU,64,GOLD if hover=="pause" else Color("e4c28cbd"),1.5,true)
	for x in [-4,4]:
		draw_line(pause+Vector2(x,-8),pause+Vector2(x,8),PALE,4.)
	targets.pause = Rect2(pause-Vector2.ONE*25,Vector2(50,50))
	if game.state==game.State.EXPLORE or game.fighting():
		_shortcuts()
		_skills()
		_goal()
		if hero.combo_left>0.:
			var p := Vector2(wide-246,213) if game.fighting() else Vector2(wide-141,329)
			_text(p,"%d 式   %s"%[hero.step_number,hero.NAMES[hero.pose.strike_kind]],21,GOLD,true,true)
			for i in 5:
				_gem(p+Vector2((i-2)*19,17),5,GOLD if i<hero.step_number else Color("677979"))
		_atlas(false)
		if touch:
			_stick()
		if message_left>0.:
			var width := maxf(270,font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+95)
			var y := bottom-201. if game.fighting() and not touch else 111.
			_strip(Rect2(center-width*.5,y,width,42),Color("111a20d3"),38.)
			_text(Vector2(center,y+29),message,20,PALE,true)
	if game.transition>0.:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.94,.79,.48,game.transition*2.7))
	if game.freeze or game.state in [game.State.CHOICE,game.State.RESULT]:
		_menu()

func _vitals() -> void:
	_strip(Rect2(30,27,318,72),Color("141c24d0"),27.)
	_text(Vector2(114,48),"行者",21,PALE,false,true)
	_text(Vector2(166,47),"Lv.%d"%game.journey.level,15,GOLD)
	_bar(Vector2(96,93),215,3,float(game.journey.xp)/game.journey.required(),GOLD)
	var weapon: String = Journey.WEAPON_NAMES[hero.current_weapon_index]
	var soul: String = Journey.NAMES.get(game.journey.equipped.weapon,"土")
	_text(Vector2(225,47),soul+" · "+weapon,14,GOLD)
	targets.cycle_weapon = Rect2(218,21,104,35)
	if hover=="cycle_weapon":
		draw_line(Vector2(225,51),Vector2(297,51),GOLD)
	_bar(Vector2(92,57),220,13,hero.hp/hero.max_hp,Color("e14532"),health)
	_bar(Vector2(92,79),191,8,hero.spirit/hero.spirit_max,Color("1da4c8"))
	_text(Vector2(206,69),"%d / %d"%[ceili(hero.hp),hero.max_hp],13,PALE,true)
	_text(Vector2(297,89),str(floori(hero.spirit)),13,CYAN,true)
	if hero._guard>0.:
		_bar(Vector2(107,100),160,4,hero._guard/hero._get_guard_cap(),GOLD)
		_text(Vector2(107,123),"护盾  +%d"%ceili(hero._guard),15,GOLD)
	_icon(Vector2(64,63),41.,0)
	if game.state==game.State.EXPLORE:
		targets.portrait = Rect2(22,21,84,84)
		if hover=="portrait":
			draw_arc(Vector2(64,63),42,0,TAU,64,PALE,2.,true)
	_gem(Vector2(64,104),7.)

func _world() -> void:
	var cam: Camera3D = game.cam
	if game.state==game.State.EXPLORE and game.opening<=0.:
		var point: Vector3 = game.target()+Vector3.UP*(1.35 if game.nearby_chest()>=0 else 3.28)
		var p := cam.unproject_position(point)
		if cam.is_position_behind(point):
			var side := cam.to_local(point).x
			p = Vector2(50 if side<0. else wide-50,bottom*.55)
		p.x = clampf(p.x,50,wide-50)
		p.y = clampf(p.y,133,bottom-128)
		_gem(p+Vector2.UP*sin(clock*3.)*4,11.)
		if not game.interact_label().is_empty():
			var label: String = game.interact_label()
			var rect := Rect2(wide*.5-98,bottom-160,196,49)
			targets.interact = rect
			_strip(rect)
			_text(rect.get_center()+Vector2(0,7),label if touch else "E    "+label,21,GOLD,true)
	for enemy in game.foes:
		var pos: Vector3 = enemy.position+Vector3.UP*(enemy.radius*4.19+.22)
		if not cam.is_position_in_frustum(pos):
			var local: Vector3 = cam.global_basis.inverse()*(enemy.position-hero.position)
			var bearing := Vector2(local.x,local.z).normalized()
			if bearing.length_squared()<.5:
				continue
			var center := size*.5
			var marker := center+bearing*Vector2(wide*.29,bottom*.29)
			var cross := bearing.orthogonal()*7.
			var urgent: bool = enemy.state==enemy.State.WINDUP
			var color := Color("ff522e") if urgent else Color("edb379")
			var triangle := PackedVector2Array([marker+bearing*11.,marker+cross,marker-cross])
			draw_colored_polygon(triangle,color)
			draw_polyline(PackedVector2Array([triangle[0],triangle[1],triangle[2],triangle[0]]),INK,1.6,true)
			continue
		var q := cam.unproject_position(pos)
		if enemy==game.locked_target:
			_gem(q+Vector2(52,2),9,CYAN)
		if enemy.kind!="boss":
			_bar(q-Vector2(39,0),78,5,enemy.hp/enemy.maximum,Color("eb4930"))
			if enemy.strain>0.:
				_bar(q+Vector2(-39,8),78,3,enemy.strain/enemy.strain_cap,GOLD)
		if enemy.state==enemy.State.WINDUP:
			_text(q-Vector2(0,12),"！",29,Color("ffab65"),true)
		elif enemy.exposed>0.:
			_text(q-Vector2(0,12),"破势",17,CYAN,true)
	for item in numbers:
		if not cam.is_position_in_frustum(item[0]):
			continue
		var p := cam.unproject_position(item[0])
		p += Vector2(item[4],-93.*(.66-item[2]))
		p.y = maxf(108.,p.y)
		_text(p,str(item[1]),30 if item[3] else 21,Color(GOLD if item[3] else PALE,minf(1.,item[2]*3.)),true)

func _battle() -> void:
	var c := wide*.5
	if game.stage==3 and not game.foes.is_empty():
		var boss = game.foes[0]
		_text(Vector2(c,45),"负岳神将    "+["壹","贰","叁"][boss.phase-1],25,GOLD,true,true)
		_bar(Vector2(c-208,56),416,12,boss.hp/boss.maximum,Color("d34128"))
		_gem(Vector2(c-214,62),8)
		_gem(Vector2(c+214,62),8)
		if boss.exposed>0:
			_bar(Vector2(c-180,75),360,5,boss.exposed/1.9,CYAN)
		else:
			_bar(Vector2(c-180,75),360,4,boss.strain/boss.strain_cap,GOLD)
			if boss.phase>1:
				_text(Vector2(c,101),"山甲",16,GOLD,true)
	if hero.chain>=2:
		_text(Vector2(wide-236,166),"%d 连击"%hero.chain,26,GOLD,true,true)
	var window: float = game.get_node("CombatManager").time_remaining(hero)
	if window>0.:
		_strip(Rect2(c-136,bottom-163,272,53))
		_text(Vector2(c,bottom-130),"共  鸣",28,GOLD,true,true)
		_bar(Vector2(c-90,bottom-119),180,4,window/hero.clash_window_duration,GOLD)
	elif hero.riposte_left>0.:
		_strip(Rect2(c-130,bottom-164,260,53))
		_text(Vector2(c,bottom-132),"掠影   ·   追击",22,CYAN,true,true)
		_bar(Vector2(c-90,bottom-119),180,4,hero.riposte_left/1.14,CYAN)

func _goal() -> void:
	var y := 160. if touch else bottom-77.
	var value: String
	var detail: String
	if game.fighting():
		value = Region.DISTRICTS[game.active] if game.active>=0 else "负岳神将"
		detail = "第 %d / %d 阵   ·   已破 %d"%[maxi(1,game.batch),game.wave_count(),game.kills]
	else:
		var id: int = game.next_camp()
		value = "任破三阵  %d / 3"%game.cleared.size() if id>=0 else "负岳殿已开"
		var label: String = Region.DISTRICTS[id] if id>=0 else "负岳神将"
		if game.waypoint!=Vector3.INF:
			label = "标记处"
		if game.nearby_mark()>=0:
			label = "祈愿 · "+game.interact_label()
		detail = label+"    %d 尺"%ceili(game.distance()*3.)
		if game.nearby_chest()>=0:
			value = "路旁宝箱"
			detail = "遗落的行囊"
		var light: int = game.next_light()
		if light>=0:
			value = "镜湖风灯  %d / 3"%game.light_count()
			var destination: String = Region.Lake.NAMES[light] if game.waypoint==Vector3.INF or game.nearby_light()>=0 else "标记处"
			detail = destination+"    %d 尺"%ceili(game.distance()*3.)
		elif game.on_island and not game.journey.tower_solved:
			value = "澄心钟  %d / 3"%game.notes
			detail = "渡水，越岭，入古寺"
		elif game.on_island or (hero.position.z>=Region.Lake.START and not game.journey.tower_solved):
			value = "三灯重明"
			var trip := "乘船返渡" if game.on_island else ("标记处" if game.waypoint!=Vector3.INF else "白芦渡乘船")
			detail = trip+"    %d 尺"%ceili(game.distance()*3.)
		if game.near_mill() or game.waypoint==Region.Creek.WINCH:
			value = "听竹涧 · 水磨"
			detail = ("水车运转中" if game.journey.mill_open else "闸门已落") if game.near_mill() else "溪闸    %d 尺"%ceili(game.distance()*3.)
	_strip(Rect2(12,y-25,242,66),Color("111c23bb"),21.)
	_gem(Vector2(43,y+6),10)
	_text(Vector2(65,y+1),value,22,GOLD,false,true)
	_text(Vector2(66,y+26),detail,15)

func _skills() -> void:
	for i in range(3):
		var p := Vector2(wide-239+i*87,bottom-78)
		if touch:
			p = Vector2(wide-269+i*93,bottom-204)
		targets[KEYS[i]] = Rect2(p-Vector2(38,38),Vector2(76,86))
		_icon(p,34.,i+1)
		var data: Dictionary = hero.skills[i+1]
		var res: bool = hero.combat_manager.can_resonate(hero)
		if res or hover==KEYS[i]:
			draw_arc(p,38.,0.,TAU,64,GOLD,3,true)
		if not res and (hero.cooldowns[i]>0 or hero.spirit<hero.COSTS[i]):
			draw_circle(p,33.,Color("101824aa"))
			if hero.cooldowns[i]>0:
				_text(p+Vector2(0,7),str(ceili(hero.cooldowns[i])),23,PALE,true)
				draw_arc(p,34.,-PI/2,TAU*hero.cooldowns[i]/hero.COOLDOWNS[i]-PI/2,56,CYAN,3,true)
		var caption: String = NAMES[i]+(" · %d"%data.level if data.level>1 else "")
		_text(p+Vector2(0,55),caption,16,PALE,true)
		if not touch:
			var key := p+Vector2(-26,24)
			draw_circle(key,11,INK)
			_text(key+Vector2(0,6),str(i+1),15,GOLD,true)
		if hover==KEYS[i] and not touch:
			var line := "%s    灵力 %d    修习 %d / %d"%[["护盾反震","潮涌迟滞","烈焰灼烧"][i],hero.COSTS[i],data.progress,data.progress_needed]
			_strip(Rect2(wide-337,bottom-170,324,39))
			_text(Vector2(wide-175,bottom-144),line,15,PALE,true)
	for i in range(2):
		var p := Vector2(wide-427+i*79,bottom-78)
		var key: String = ["parry","dodge"][i]
		if touch:
			p = Vector2(wide-310+i*94,bottom-85)
		targets[key] = Rect2(p-Vector2(33,33),Vector2(66,78))
		var remaining: float = hero.parry_cd if i==0 else hero._dodge_cooldown_left
		draw_circle(p,30.,INK,true,-1,true)
		draw_arc(p,29.,-PI*.5,TAU*(1.-clampf(remaining/.67,0.,1.))-PI*.5,64,GOLD,1.75,true)
		_text(p+Vector2(0,7),(["御","闪"] if touch else ["F","空格"])[i],20,PALE,true)
		_text(p+Vector2(0,55),["招架","闪避"][i],16,PALE,true)
	if touch:
		for k in ["attack_light","attack_heavy"]:
			var big: bool = k=="attack_light"
			var p := Vector2(wide-(77 if big else 160),bottom-(79 if big else 54))
			var r := 50. if big else 31.
			targets[k] = Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2)
			draw_circle(p,r,INK)
			draw_arc(p,r,0.,TAU,64,GOLD,2.,true)
			_text(p+Vector2(0,10),"斩" if big else "破",29,GOLD,true,true)

func _stick() -> void:
	var p := Vector2(133,bottom-132)
	draw_circle(p,79.,Color("14192566"))
	draw_arc(p,79.,0.,TAU,64,Color(GOLD,.7),2.,true)
	draw_circle(p+stick*54.,28.,Color(GOLD,.66))

func _menu() -> void:
	targets.clear()
	var c := size*.5
	var heading: String
	var paragraph: String
	var options: Array
	if game.freeze:
		heading = "暂  歇"
		paragraph = _district()+"    ·    "+_time()
		options = [["继续旅程",""],["声音    "+("关" if game.sound.muted else "开"),""],["重新启程",""],["光影    "+("精细" if game.road.rich else "轻量"),""]]
	elif game.state==game.State.RESULT:
		heading = "山门已开" if game.won else "折戟旧道"
		paragraph = "%s    击破 %d    招架 %d    共鸣 %d"%[_time(),game.kills,hero.clashes,hero.counters]
		options = [["再走一程",""]]
	else:
		var data: Array = Chapter.QUESTIONS[game.question]
		heading = data[0]
		paragraph = data[1]
		options = data[2]
	draw_rect(Rect2(Vector2.ZERO,size),Color("070e18b9"))
	_strip(Rect2(c-Vector2(415,225),Vector2(830,450)),Color("101c24de"),118.)
	_frame(c-Vector2(0,191),245)
	_text(c-Vector2(0,131),heading,37,GOLD,true,true)
	_text(c-Vector2(0,87),paragraph,20,PALE,true)
	if game.state==game.State.RESULT and not game.freeze:
		var j = game.journey
		var progress := "行者 Lv.%d    灵砂 %d    待分配修行点 %d"%[j.level,j.shards,j.points()]
		_text(c-Vector2(0,32),progress,18,CYAN,true)
		_text(c+Vector2(0,139),"存档写入失败" if j.save_failed else "已保留修行与行囊",16,GOLD,true)
	for i in range(options.size()):
		var option: Array = options[i]
		var p := c+Vector2(0,55 if options.size()==1 else -22+i*78)
		if game.freeze:
			p.y = c.y-36+i*64
		var rect := Rect2(p-Vector2(302,32),Vector2(604,64))
		var key := "choose%d"%i
		targets[key] = rect
		var active := focus==i
		_strip(rect,Color("815d2fdb" if active else "334040ae"),25.)
		if active:
			_gem(p-Vector2(277,0),8)
		_text(p-Vector2(252,-7),str(i+1),18,GOLD)
		_text(p-Vector2(212,-8),option[0],22,PALE,false,true)
		_text(p-Vector2(26,-6),option[1],16,PALE)
	_frame(c+Vector2(0,193),245)

func _time() -> String:
	return "%02d:%02d"%[int(game.elapsed/60),int(game.elapsed)%60]

func _at(p: Vector2) -> String:
	for key in targets:
		if targets[key].has_point(p):
			return key
	return ""

func _select(i: int) -> void:
	if game.freeze:
		match i:
			0: game.pause_game()
			1: game.sound.toggle()
			2: game.restart()
			3: game.road.set_quality(not game.road.rich)
	elif game.state==game.State.RESULT:
		game.restart()
	else:
		game.choose(i)

func _tap(key: String) -> void:
	if key=="portrait":
		game.toggle_portrait()
	elif key=="cycle_weapon":
		_tap("weapon_%d"%((hero.current_weapon_index+1)%3+1))
	elif key=="map":
		game.toggle_map()
	elif key=="bag":
		game.toggle_bag()
	elif game.bag_open:
		_bag_action(key)
	elif key in ["salve","dew"]:
		if not game.drink(key):
			notice(_drink_hint(key))
	elif key=="lock":
		game.cycle_target()
	elif key=="pause":
		game.pause_game()
	elif key.begins_with("choose"):
		_select(int(key.right(1)))
	elif key=="interact":
		game.interact()
	elif not key.is_empty():
		Input.action_press(key)
		await get_tree().physics_frame
		await get_tree().physics_frame
		Input.action_release(key)

func _move(p: Vector2) -> void:
	stick = ((p-Vector2(133,bottom-132))/69.).limit_length()
	var weights := [-stick.x,stick.x,-stick.y,stick.y]
	var names := ["move_left","move_right","move_up","move_down"]
	for i in range(4):
		if weights[i]>.16:
			Input.action_press(names[i],weights[i])
		else:
			Input.action_release(names[i])

func _can_look() -> bool:
	return not (game.freeze or game.survey or game.map_open or game.portrait or game.bag_open or game.in_intro()) and (game.state==game.State.EXPLORE or game.fighting())

func _sync_cursor() -> void:
	var capture := focused and mouse_look and not cursor_held and not touch and _can_look()
	var mode := Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode!=mode:
		Input.mouse_mode = mode
	if not _can_look():
		view_pointer = -1

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		focused = false
		cursor_held = false
		view_pointer = -1
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN:
		focused = true

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode==KEY_ALT:
		cursor_held = event.pressed
		_sync_cursor()
		return
	if event is InputEventScreenTouch and not event.pressed and event.index==view_pointer:
		view_pointer = -1
		return
	if game.crossing and not game.freeze:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
			game.pause_game()
		elif event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			game.chase.turn(event.screen_relative*.003)
		elif event is InputEventScreenDrag:
			game.chase.turn(event.relative*3.2/bottom)
		elif (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed and _at(event.position)=="pause":
			game.pause_game()
		return
	if _can_look() and map_pointer==-1:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_W,KEY_A,KEY_S,KEY_D] and not touch and not cursor_held:
				mouse_look = true
				_sync_cursor()
			elif event.keycode==KEY_C:
				game.skip_opening()
				game.chase.recenter(hero._last_move_dir)
				return
		if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			if not is_instance_valid(game.locked_target):
				game.chase.turn(event.screen_relative*.003)
			return
		if event is InputEventScreenDrag and event.index==view_pointer:
			if not is_instance_valid(game.locked_target):
				game.chase.turn(event.relative*3.2/bottom)
			return
	if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and _can_look():
		consumed_click = false
		return
	if _survey_input(event):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_P or (game.portrait and event.keycode==KEY_ESCAPE):
			game.toggle_portrait()
			return
	if game.portrait:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_4,KEY_5,KEY_6]:
			game.select_weapon(event.keycode-KEY_4)
		elif event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			game.orbit(event.relative.x*.008)
		elif event is InputEventScreenDrag:
			game.orbit(event.relative.x*.008)
		elif event is InputEventMouseButton or event is InputEventScreenTouch:
			if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
				consumed_click = event.pressed
			if event.pressed and event.device!=InputEvent.DEVICE_ID_EMULATION:
				if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
					game.portrait_zoom = clampf(game.portrait_zoom+(.1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -.1),0.,1.)
					game.orbit(0.)
				elif _at(event.position)=="portrait":
					game.toggle_portrait()
				elif _at(event.position)=="framing":
					game.portrait_zoom = 1. if game.portrait_zoom<.5 else 0.
					game.orbit(0.)
				elif _at(event.position).begins_with("weapon_"):
					game.select_weapon(int(_at(event.position).right(1))-1)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_M or (game.map_open and event.keycode==KEY_ESCAPE):
			game.toggle_map()
			return
	if game.map_open:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			consumed_click = event.pressed
			if event.pressed and event.device!=InputEvent.DEVICE_ID_EMULATION:
				_pin(event.position)
		if event is InputEventScreenTouch and event.pressed:
			_pin(event.position)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_B,KEY_I] or (game.bag_open and event.keycode==KEY_ESCAPE):
			game.toggle_bag()
			return
	if game.bag_open:
		if event is InputEventKey and event.pressed and not event.echo:
			_bag_key(event.keycode)
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			consumed_click = event.pressed
			if event.pressed and event.device!=InputEvent.DEVICE_ID_EMULATION:
				_tap(_at(event.position))
		if event is InputEventScreenTouch and event.pressed:
			_tap(_at(event.position))
		return
	var modal: bool = game.freeze or game.state in [game.State.RESULT,game.State.CHOICE]
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			game.pause_game()
		elif modal:
			var count := 4 if game.freeze else (1 if game.state==game.State.RESULT else 3)
			if event.keycode in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
				focus = posmod(focus+(-1 if event.keycode in [KEY_UP,KEY_W] else 1),count)
			elif event.keycode in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]:
				_select(focus)
			elif event.keycode>=KEY_1 and event.keycode<KEY_1+count:
				_select(event.keycode-KEY_1)
		elif event.is_action_pressed("interact"):
			game.interact()
		elif event.keycode==KEY_TAB:
			game.cycle_target()
		elif event.keycode in [KEY_Q,KEY_R]:
			_tap("salve" if event.keycode==KEY_Q else "dew")
	if event is InputEventMouseMotion and modal:
		var name_at := _at(event.position)
		if name_at.begins_with("choose"):
			focus = int(name_at.right(1))
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		consumed_click = event.pressed and (modal or _at(event.position)!="" or event.device==InputEvent.DEVICE_ID_EMULATION)
	if event is InputEventMouseButton and event.pressed and event.device!=InputEvent.DEVICE_ID_EMULATION:
		if event.button_index==MOUSE_BUTTON_LEFT:
			var key := _at(event.position)
			if key!="":
				_tap(key)
			elif not touch and not cursor_held and _can_look():
				mouse_look = true
				_sync_cursor()
		elif event.button_index==MOUSE_BUTTON_MIDDLE and _can_look():
			game.chase.recenter(hero._last_move_dir)
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and not modal:
			game.chase.zoom = clampf(game.chase.zoom+(.075 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -.075),-.19,.49)
	if event is InputEventScreenTouch:
		touch = true
		if event.pressed:
			var key := _at(event.position)
			if key=="attack_light":
				touches[event.index] = key
				Input.action_press(key)
			elif key!="":
				_tap(key)
			elif event.position.x<wide*.34 and not modal:
				pointer = event.index
				_move(event.position)
			elif view_pointer==-1 and _can_look():
				game.skip_opening()
				view_pointer = event.index
		elif event.index==pointer:
			pointer = -1
			_move(Vector2(133,bottom-132))
		elif touches.has(event.index):
			Input.action_release(touches[event.index])
			touches.erase(event.index)
	if event is InputEventScreenDrag and event.index==pointer:
		_move(event.position)

func _district() -> String:
	var p: Vector3 = game.survey_point if game.survey else hero.position
	if Region.Creek.GROVE.has_point(Vector2(p.x,p.z)):
		return "听竹涧"
	if p.z>=Region.Lake.START:
		if Vector2(p.x,p.z).distance_to(Region.Lake.ISLAND)<=9.:
			return "澄心塔"
		if p.z<81.:
			return "南山古道"
		if p.z>184.:
			return "栖云寺"
		if absf(p.x)<35.:
			return "镜湖"
		return "听风岭" if p.x<0. else "白芦渡"
	if p.z< -86. and absf(p.x)<18.:
		return "负岳殿"
	if p.z< -29. and p.z> -51.:
		return "照影江"
	var best := INF
	var name_at := ""
	for i in Region.CAMPS.size():
		var d := p.distance_squared_to(Region.CAMPS[i])
		if d<best:
			best = d
			name_at = Region.DISTRICTS[i]
	return name_at

func _bounds(is_south: bool) -> Rect2:
	return Rect2(-82,48,164,192) if is_south else Rect2(-82,-108,164,156)

func _map_pos(rect: Rect2, p: Vector3) -> Vector2:
	var region := _bounds(south)
	return rect.position+rect.size*(Vector2(p.x,p.z)-region.position)/region.size

func _land_pos(rect: Rect2, p: Vector2) -> Vector3:
	var region := _bounds(drag_south if dragging else south)
	var pos := region.position+((p-rect.position)/rect.size).clamp(Vector2.ZERO,Vector2.ONE)*region.size
	return game.road.lake.ground(pos.x,pos.y)

func _passable(p: Vector3) -> bool:
	if p.z>=Region.Lake.START:
		return Region.Lake.passable(Vector2(p.x,p.z))
	return absf(p.z+40.)>=10. or absf(p.x)<=7. or absf(absf(p.x)-51.)<=2.

func _survey_input(event: InputEvent) -> bool:
	if game.freeze or game.bag_open or game.portrait or (game.state!=game.State.EXPLORE and not game.fighting()):
		map_pointer = -1
		return false
	if (game.survey or map_pointer!=-1) and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE,KEY_M,KEY_HOME,KEY_W,KEY_A,KEY_S,KEY_D]:
			map_pointer = -1
			game.return_to_hero()
			if event.keycode==KEY_M and not game.map_open:
				game.toggle_map()
		return true
	if event.device==InputEvent.DEVICE_ID_EMULATION:
		return game.survey or map_pointer!=-1
	var mouse := event is InputEventMouseButton or event is InputEventMouseMotion
	if not mouse and not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return game.survey
	var id: int = -2 if mouse else event.index
	var p: Vector2 = event.position
	if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:
		if game.survey and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			game.survey_height = clampf(game.survey_height+(2. if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -2.),9.,32.)
			game.inspect_land(game.survey_point)
		return game.survey or map_pointer!=-1
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		if map_pointer!=id:
			return game.survey
		if dragging or drag_start.distance_to(p)>4.:
			dragging = true
			game.inspect_land(_land_pos(drag_area,p+drag_offset))
		return true
	if not event.pressed:
		if mouse:
			consumed_click = false
		if map_pointer!=id:
			return game.survey
		map_pointer = -1
		if dragging:
			game.inspect_land(_land_pos(drag_area,p+drag_offset))
		elif game.survey:
			game.inspect_land(_land_pos(drag_area,p))
		elif from_atlas:
			_pin(drag_start)
		else:
			game.toggle_map()
		return true
	var key := _at(p)
	if game.survey:
		if mouse:
			consumed_click = true
		if key=="return":
			game.return_to_hero()
		elif key=="mark" and _passable(game.survey_point):
			game.waypoint = game.survey_point
			game.return_to_hero()
		elif key!="map":
			return true
	if map_pointer==-1 and (key=="atlas" or (key=="map" and not game.map_open and not game.in_intro())):
		if mouse:
			consumed_click = true
		map_pointer = id
		drag_start = p
		dragging = false
		from_atlas = key=="atlas"
		drag_south = south
		drag_area = targets.atlas if from_atlas else targets.map.grow(-5.)
		var center := _map_pos(drag_area,game.survey_point if game.survey else game.look)
		drag_offset = center-p if center.distance_to(p)<10. else Vector2.ZERO
		return true
	return game.survey

func _pin(p: Vector2) -> void:
	var key := _at(p)
	if key=="map":
		game.toggle_map()
	elif key=="other_shore":
		south = not south
	elif key=="clear":
		game.waypoint = Vector3.INF
	elif key=="atlas":
		var rect: Rect2 = targets.atlas
		var pos := _land_pos(rect,p)
		if not _passable(pos):
			return
		game.waypoint = pos
		for site in Region.CAMPS+Region.CHESTS+Region.MARKS+[Region.VAULT,Region.Lake.PIER,Region.Creek.WINCH]+game.road.lake.sites:
			if game.waypoint.distance_to(site)<4.:
				game.waypoint = site
				break
		game.toggle_map()

func _atlas(full: bool) -> void:
	if map_pointer!=-1 and dragging:
		south = drag_south
	elif not full:
		south = (game.survey_point.z if game.survey else hero.position.z)>=Region.Lake.START
	var rect := Rect2(wide-170,123,144,137)
	var c := size*.5
	if full:
		draw_rect(Rect2(Vector2.ZERO,size),Color("091719ed"))
		rect = Rect2(c-Vector2(414,257),Vector2(555,528))
		targets.atlas = rect
		var col := c+Vector2(193,-207)
		_text(col,"山 河 图",36,GOLD,false,true)
		_text(col+Vector2(0,48),"土之国   /   "+("镜湖南境" if south else "照影江"),18)
		_text(col+Vector2(0,101),"风灯   %d / 3"%game.light_count() if south else "据点   %d / %d"%[game.cleared.size(),Region.CAMPS.size()],19,GOLD)
		if south:
			for i in 3:
				var pt := col+Vector2(7,147+i*38)
				_gem(pt,7,[GOLD,CYAN,Color.WHITE][i])
				_text(pt+Vector2(21,6),["未燃风灯","已燃风灯","行者"][i],17)
		for i in (0 if south else 5):
			var pt := col+Vector2(7,137+i*31)
			_gem(pt,7,[Color("fa7650"),Color("83c5a4"),GOLD,CYAN,Color.WHITE][i])
			_text(pt+Vector2(21,6),["敌营","已肃清","祈愿","宝箱","行者"][i],17)
		if not south:
			_mill_icon(col+Vector2(7,292),8.)
			_text(col+Vector2(28,298),"水磨 · "+("已开闸" if game.journey.mill_open else "已落闸"),17)
		_button("map",Rect2(c+Vector2(363,-248),Vector2(48,46)),"×")
		_button("other_shore",Rect2(col+Vector2(0,314),Vector2(162,40)),"北望照影江" if south else "南下镜湖")
		if game.waypoint!=Vector3.INF:
			_button("clear",Rect2(col+Vector2(0,357),Vector2(162,42)),"取消标记")
		var note := "负岳殿已开" if game.cleared.size()>=game.SEALS else "任破三阵，开启负岳殿"
		if south:
			note = "三灯重明" if game.light_count()==3 else "三灯重明，得流光晶"
		_text(col+Vector2(0,453),note,18,GOLD)
	else:
		targets.map = rect.grow(5.)
	draw_rect(rect.grow(4.),INK)
	if south:
		_lake_atlas(rect,full)
	else:
		_river_atlas(rect,full)
	_markers(rect,full)

func _lake_atlas(rect: Rect2, full: bool) -> void:
	draw_texture_rect(game.road.lake.atlas,rect,false)
	draw_rect(rect,Color(GOLD,.7),false)
	if full:
		_text(_map_pos(rect,Vector3(0,0,128)),"镜  湖",27,PALE,true,true)
		_text(_map_pos(rect,Vector3(0,0,64)),"南山古道",18,PALE,true,true)
		var tower := _map_pos(rect,Vector3(-7.,0,151.))
		draw_circle(tower,24.,Color("76694f"))
		draw_circle(tower,20.,Color("809668"))
		_text(tower+Vector2(0,6),"塔",18,PALE,true,true)
		draw_line(_map_pos(rect,Vector3(29.,0,140.)),_map_pos(rect,Vector3(41.,0,140.)),Color("754b2e"),10.)
	for i in Region.Lake.SITES.size():
		var pt := _map_pos(rect,game.road.lake.sites[i])
		_gem(pt,10 if full else 5,CYAN if game.lit(i) else GOLD)
		if full:
			_text(pt+Vector2(0,33),Region.Lake.NAMES[i],20,PALE,true,true)

func _mill_icon(at: Vector2,r: float) -> void:
	var tint := CYAN if game.journey.mill_open else GOLD
	draw_circle(at,r+2.,INK)
	draw_arc(at,r,0.,TAU,24,tint,1.6,true)
	for i in 4:
		var spoke := Vector2.from_angle(i*PI/4.)*r
		draw_line(at-spoke,at+spoke,tint,1.,true)

func _creek_atlas(rect: Rect2,full: bool) -> void:
	var shore := PackedVector2Array()
	for x in range(-80,-29):
		var z := Region.Creek.center_z(x)
		var dx := x-clampf(x,-75.,-35.)
		var radius := sqrt(26.-dx*dx)
		shore.append(_map_pos(rect,Vector3(x,0,z-radius+.39*sin(x*1.81))))
		shore.insert(0,_map_pos(rect,Vector3(x,0,z+radius+.58*cos(x*1.23))))
	draw_colored_polygon(shore,Color("3976769b"))
	draw_polyline(shore,Color("3d5447bb"),1.,true)
	var span := Region.Creek.BRIDGE
	var top := _map_pos(rect,span-Vector3.BACK*9.)
	var end := _map_pos(rect,span+Vector3.BACK*9.)
	var width := rect.size.x*3.7/164.
	draw_line(top,end,Color("583122"),width+2.)
	draw_line(top,end,Color("c8965e"),width)
	if full:
		for i in 9:
			var p := top.lerp(end,(i+.5)/9.)
			draw_line(p-Vector2(width*.5,0),p+Vector2(width*.5,0),Color("75462d"))
	var mill := _map_pos(rect,Region.Creek.WINCH)
	_mill_icon(mill,8. if full else 3.)
	if full:
		_text(mill+Vector2(-10,23),"水磨",16,PALE,true,true)

func _river_atlas(rect: Rect2,full: bool) -> void:
	# Match the hand-painted banks to the playable water mask.
	var banks := [0.,.371795,.5,1.]
	var source := [0.,.412,.5,1.]
	for j in 3:
		var area := Rect2(rect.position+Vector2(0,banks[j]*rect.size.y),Vector2(rect.size.x,(banks[j+1]-banks[j])*rect.size.y))
		var crop := Rect2(Vector2(0,source[j])*ATLAS.get_size(),Vector2(1,source[j+1]-source[j])*ATLAS.get_size())
		draw_texture_rect_region(ATLAS,area,crop,Color("eee0c9") if full else Color("9caa99"))
	for x in Region.BRIDGES:
		for pair in [[-50.,-68.],[-30.,-9.]]:
			draw_dashed_line(_map_pos(rect,Vector3(x,0,pair[0])),_map_pos(rect,Vector3(x,0,pair[1])),Color("48241f7a"),1.5,5.)
	for z in [-68.,-9.,32.]:
		draw_dashed_line(_map_pos(rect,Vector3(-51,0,z)),_map_pos(rect,Vector3(51,0,z)),Color("48241f7a"),1.5,5.)
	var river := _map_pos(rect,Vector3(0,0,-50))
	_creek_atlas(rect,full)
	for x in Region.BRIDGES:
		var top := _map_pos(rect,Vector3(x,0,-50))
		var end := _map_pos(rect,Vector3(x,0,-30))
		var w := rect.size.x*(14. if x==0. else 4.)/164.
		draw_line(top,end,Color("67362a"),w+2.)
		draw_line(top,end,Color("c8965e"),w)
		if full:
			for j in 11:
				var step := top.lerp(end,(j+.5)/11.)
				draw_line(step-Vector2(w*.5,0),step+Vector2(w*.5,0),Color("75462d"),1.)
	draw_rect(rect,Color(GOLD,.7),false)
	for i in Region.CAMPS.size():
		var pt := _map_pos(rect,Region.CAMPS[i])
		var tint := Color("83c5a4" if i in game.cleared else "fa7650")
		_gem(pt,9. if full else 4.3,tint)
		if full:
			_text(pt+Vector2(0,-15 if i==0 else 29),Region.DISTRICTS[i],18,PALE,true,true)
	var door := _map_pos(rect,Region.VAULT)
	_gem(door,11. if full else 6.,GOLD if game.cleared.size()>=game.SEALS else Color("959c97"))
	if full:
		_text(_map_pos(rect,Vector3(0,0,44)),"南至镜湖",16,GOLD,true,true)
		_text(door+Vector2(0,31),"负岳殿",20,GOLD,true,true)
		_text(river+Vector2(81,41),"照 影 江",19,PALE,true,true)
		for i in game.road.chests:
			_gem(_map_pos(rect,Region.CHESTS[i]),7,CYAN)
		for i in Region.MARKS.size():
			if game.picks[[0,1,3][i]]<0:
				_gem(_map_pos(rect,Region.MARKS[i]),7)

func _markers(rect: Rect2,full: bool) -> void:
	if not full:
		_text(rect.end+Vector2(-72,22),"山河图" if touch else "M   山河图",14,GOLD,true)
	# Horizon rays never hit the ground; truncate them to a local view cone.
	var outline := PackedVector2Array()
	for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,Vector2.ZERO]:
		var ray: Vector3 = game.cam.project_ray_normal(size*corner)
		var origin: Vector3 = game.cam.position
		var base: float = game.survey_point.y if game.survey else hero.position.y-.9
		var hit := origin+ray*clampf((base-origin.y)/minf(ray.y,-.01),0.,32.)
		outline.append(_map_pos(rect,hit).clamp(rect.position,rect.end))
	if south==((game.survey_point.z if game.survey else hero.position.z)>=Region.Lake.START):
		draw_polyline(outline,INK,4.,true)
		draw_polyline(outline,Color.WHITE if game.survey else GOLD,1.8,true)
	var here := _map_pos(rect,hero.position).clamp(rect.position,rect.end)
	if game.waypoint!=Vector3.INF:
		var mark := _map_pos(rect,game.waypoint).clamp(rect.position,rect.end)
		draw_dashed_line(here,mark,Color("104351"),3.,6.)
		draw_dashed_line(here,mark,CYAN,1.5,6.)
		draw_arc(mark,13. if full else 6.,0,TAU,36,INK,5.,true)
		draw_arc(mark,13. if full else 6.,0,TAU,36,CYAN,2.,true)
	if south==(hero.position.z>=Region.Lake.START):
		draw_circle(here,7 if full else 5,INK)
		draw_circle(here,5 if full else 3,Color.WHITE)

func _item(p: Vector2, index: int, width: float) -> void:
	if index==Journey.ICONS.vigil_blade:
		draw_texture_rect(VIGIL,Rect2(p-Vector2.ONE*width*.5,Vector2.ONE*width),false)
		return
	var cell := ITEMS.get_size()*.25
	var source := Rect2(Vector2(index%4,index/4)*cell,cell)
	draw_texture_rect_region(ITEMS,Rect2(p-Vector2.ONE*width*.5,Vector2.ONE*width),source)

func _shortcuts() -> void:
	var profile = game.journey
	for i in 3:
		var key: String = ["bag","salve","dew"][i]
		var p := Vector2(wide-119-i*67,48)
		targets[key] = Rect2(p-Vector2.ONE*29,Vector2(58,64))
		draw_circle(p,27.,INK)
		_item(p,[12,9,10][i],38.)
		draw_arc(p,27.,0,TAU,64,PALE if hover==key else GOLD,1.4,true)
		if i>0:
			_text(p+Vector2(17,25),str(profile.bag.get(key,0)),15,PALE,true)
			if game.potion_cd>0.:
				draw_circle(p,25.,Color("091424ba"))
				_text(p+Vector2(0,7),str(ceili(game.potion_cd)),18,PALE,true)
		elif profile.points()>0:
			_gem(p+Vector2(18,-19),8,CYAN)
		if not touch:
			_text(p+Vector2(-17,24),["B","Q","R"][i],14,GOLD,true)
			if hover==key:
				_strip(Rect2(wide-310,81,250,36))
				_text(Vector2(wide-185,106),["行囊与修行","回春丹   生命 +45","清灵露   灵力 +55"][i],16,PALE,true)
	if game.fighting() and touch:
		targets.lock = Rect2(wide-84,296,65,64)
		draw_circle(targets.lock.get_center(),28,INK)
		_text(targets.lock.get_center()+Vector2(0,6),"锁",22,GOLD,true,true)
	if game.loot_left>0. or profile.save_failed:
		var line: String = "存档写入失败" if profile.save_failed else game.loot_text
		var y := 244. if touch else 161.
		var length := font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+54.
		_strip(Rect2(12,y-24,length,36),Color("101a20c5"))
		_text(Vector2(35,y),line,16,GOLD)

func open_inventory() -> void:
	if not game.journey.bag.has(selected):
		selected = game.journey.sorted_items()[0]
	hint_left = 0.
	release_controls()

func release_controls() -> void:
	view_pointer = -1
	if pointer!=-1:
		pointer = -1
		_move(Vector2(133,bottom-132))
	if not touches.is_empty():
		Input.action_release("attack_light")
		touches.clear()
	targets.clear()

func _drink_hint(id: String) -> String:
	if not game.journey.bag.has(id):
		return "药品已用完"
	if game.potion_cd>0.:
		return "药效调息中"
	return "生命已满" if id=="salve" else "灵力已满"

func _bag_key(code: int) -> void:
	var ids: Array = game.journey.sorted_items()
	var delta: int = {KEY_LEFT:-1,KEY_RIGHT:1,KEY_UP:-4,KEY_DOWN:4,KEY_A:-1,KEY_D:1,KEY_W:-4,KEY_S:4}.get(code,0)
	if delta!=0:
		var index := ids.find(selected)+delta
		selected = ids[clampi(index,0,ids.size()-1)]
		hint_left = 0.
	elif code in [KEY_ENTER,KEY_E,KEY_KP_ENTER]:
		_bag_action("use")
	elif code==KEY_H:
		_bag_action("enhance")
	elif code>=KEY_1 and code<=KEY_3:
		_bag_action("grow%d"%(code-KEY_1))

func _bag_action(key: String) -> void:
	var profile = game.journey
	var success := true
	if key.begins_with("item:") or key.begins_with("slot:"):
		selected = key.get_slice(":",1)
		hint_left = 0.
		return
	if key.begins_with("grow"):
		success = profile.grow(int(key.right(1)))
		hint = "修行精进" if success else "没有可用修行点"
	elif key=="use":
		if profile.catalog.has(selected):
			success = profile.use(selected)
			hint = "已装备" if selected in profile.equipped.values() else "已卸下"
		else:
			success = game.drink(selected)
			hint = "已服用" if success else _drink_hint(selected)
			if not profile.bag.has(selected):
				selected = profile.sorted_items()[0]
	elif key=="enhance" and profile.catalog.has(selected):
		success = profile.enhance(selected)
		hint = "强化成功" if success else ("已达上限" if profile.bag[selected]>=4 else "灵砂不足")
	else:
		return
	hint_left = 1.7
	game.sound.play("select" if success else "deny")

func _button(key: String, rect: Rect2, label: String, enabled := true) -> void:
	targets[key] = rect
	var accent := GOLD if enabled else Color("9a9c98")
	draw_rect(rect,Color("80623b") if hover==key and enabled else Color("20313a"))
	draw_rect(rect,Color(accent,.81 if enabled else .2),false,1.)
	_text(rect.get_center()+Vector2(0,6),label,17,accent,true)

func _inventory() -> void:
	var j = game.journey
	var o := (size-Vector2(1100,550))*.5
	draw_rect(Rect2(Vector2.ZERO,size),Color("06121be8"))
	draw_rect(Rect2(o-Vector2(14,5),Vector2(1128,568)),Color("0a151ee8"))
	_frame(o+Vector2(550,63),545.)
	_frame(o+Vector2(550,533),545.)
	_text(o+Vector2(12,39),"行囊",33,GOLD,false,true)
	_text(o+Vector2(114,37),"土之国   /   "+_district(),17,PALE)
	_item(o+Vector2(863,29),14,36)
	_text(o+Vector2(889,35),"灵砂   %d"%j.shards,17,GOLD)
	_button("bag",Rect2(o+Vector2(1044,4),Vector2(46,44)),"×")
	for x in [321,748]:
		draw_line(o+Vector2(x,90),o+Vector2(x,506),Color(GOLD,.25))
	_icon(o+Vector2(61,134),43.,0)
	_text(o+Vector2(126,126),"行者   Lv.%d"%j.level,23,PALE,false,true)
	_text(o+Vector2(126,155),"修为    %d / %d"%[j.xp,j.required()] if j.level<j.MAX_LEVEL else "修为圆满",16,GOLD)
	_bar(o+Vector2(126,169),163,5,1. if j.level==j.MAX_LEVEL else float(j.xp)/j.required(),GOLD)
	var stats: Dictionary = hero._run_build.stats
	for i in 3:
		var p := o+Vector2(22,222+i*29)
		_text(p,["生命","灵力","伤害加成"][i],16,PALE)
		_text(p+Vector2(152,0),["%d / %d"%[hero.hp,hero.max_hp],"%d / %d"%[hero.spirit,hero.spirit_max],"+%.1f%%"%((stats.damage_mult-1.)*100.)][i],16,CYAN)
	_text(o+Vector2(22,332),"修行点  ·  %d"%j.points(),21,GOLD,false,true)
	for i in 3:
		var p := o+Vector2(22,373+i*54)
		_text(p,"%s  %d"%[j.TRAITS[i],j.traits[i]],17,PALE)
		_text(p+Vector2(86,0),["生命 +10","伤害 +4%","灵力 +6  回灵 +0.8"][i],14,CYAN)
		_button("grow%d"%i,Rect2(p+Vector2(227,-27),Vector2(41,41)),"+",j.points()>0)
	_text(o+Vector2(352,110),"随身物品",22,GOLD,false,true)
	var ids: Array = j.sorted_items()
	for i in 12:
		var p := o+Vector2(393+i%4*93,178+(i/4)*96)
		var rect := Rect2(p-Vector2.ONE*41,Vector2.ONE*82)
		draw_rect(rect,Color("10232e"))
		draw_rect(rect,Color("345163"),false)
		if i>=ids.size():
			continue
		var id: String = ids[i]
		targets["item:"+id] = rect
		_item(p,j.ICONS[id],74)
		if id==selected or hover=="item:"+id:
			draw_rect(rect,GOLD if id==selected else PALE,false,2.)
		if j.catalog.has(id) and j.catalog[id].rarity=="rare":
			draw_line(p+Vector2(-38,39),p+Vector2(38,39),Color("9bcdfb"),3.)
		if id in j.equipped.values():
			_gem(p-Vector2(31,31),7,CYAN)
		if not j.catalog.has(id) or j.bag[id]>1:
			_text(p+Vector2(23,33),"+%d"%(j.bag[id]-1) if j.catalog.has(id) else str(j.bag[id]),16,GOLD,true)
	for i in 3:
		var p := o+Vector2(401+i*127,454)
		var id: String = j.equipped[j.SLOTS[i]]
		_text(p,j.SLOT_NAMES[i],15,CYAN,true)
		_text(p+Vector2(0,32),j.NAMES.get(id,"空"),20,PALE,true,true)
		if id!="":
			targets["slot:"+id] = Rect2(p-Vector2(52,20),Vector2(104,63))
	_item(o+Vector2(933,163),j.ICONS[selected],144)
	var gear: bool = j.catalog.has(selected)
	var worn: bool = selected in j.equipped.values()
	var suffix := "  +%d"%(j.bag[selected]-1) if gear and j.bag[selected]>1 else ""
	_text(o+Vector2(933,267),j.NAMES[selected]+suffix,26,GOLD,true,true)
	if gear:
		var slot: String = j.catalog[selected].slot
		var desc: String = j.SLOT_NAMES[j.SLOTS.find(slot)]+"   ·   "+("珍品" if j.catalog[selected].rarity=="rare" else "良品")
		if slot=="weapon":
			desc = j.WEAPON_NAMES[j.WEAPON_IDS.find(selected)]+"   ·   "+desc
		_text(o+Vector2(933,297),desc+("   ·   已装备" if worn else ""),15,CYAN,true)
		var props: Dictionary = j.properties(selected)
		var row := 0
		for key in props:
			_text(o+Vector2(933,335+row*28),j.describe(key,props[key]),18,PALE,true)
			row += 1
		var cap: bool = j.bag[selected]>=4
		if not worn and j.equipped[slot]!="":
			_text(o+Vector2(933,394),"替换  "+j.NAMES[j.equipped[slot]],15,GOLD,true)
		_button("enhance",Rect2(o+Vector2(911,452),Vector2(174,48)),"已满阶" if cap else "强化   %d 灵砂"%j.cost(selected),not cap and j.shards>=j.cost(selected))
	else:
		_text(o+Vector2(933,306),"药品   ·   持有 %d"%j.bag[selected],16,CYAN,true)
		_text(o+Vector2(933,352),"恢复 45 点生命" if selected=="salve" else "恢复 55 点灵力",19,PALE,true)
	_button("use",Rect2(o+Vector2(783,452),Vector2(113 if gear else 302,48)),("卸下" if worn else "装备") if gear else "服用")
	if hint_left>0. or j.save_failed:
		_text(o+Vector2(933,418),"存档写入失败" if j.save_failed else hint,17,GOLD,true)

func _exit_tree() -> void:
	if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for action in ["attack_light","attack_heavy","move_up","move_down","move_left","move_right","parry","dodge","skill_1","skill_2","skill_3"]:
		Input.action_release(action)
