extends RefCounted

# In the same order as Terrace.CAMPS. Reward tiers do not dictate encounter order.
const OUTPOSTS := [
	{"tier":0,"waves":[["melee"],["melee","melee"],["melee","melee"]]},
	{"tier":1,"waves":[["melee","ranged"],["melee","melee","ranged"],["ranged","melee","charger"]]},
	{"tier":2,"waves":[["charger"],["charger","ranged"]]},
	{"tier":1,"waves":[["ranged","ranged"],["melee","charger","melee"]]},
	{"tier":2,"waves":[["charger","charger"],["ranged","charger","ranged"]]},
	{"tier":0,"waves":[["melee","melee"],["melee","ranged"]]},
	{"tier":1,"waves":[["ranged","melee","ranged"],["charger"]]},
	{"tier":2,"waves":[["charger","charger"]]}
]
const QUESTIONS := [
	["无名残碑","明说，过路的人都会在这里留下一点东西。",[
		["扶正石担","每次招架额外获得 8 点护盾",{"parry_guard":8.}],
		["种入青芽","每秒多恢复 3 点灵力",{"spirit_regen":3.}],
		["拂去碑尘","共鸣反震伤害增加 18 点",{"counter_damage":18.}]
	]],
	["路旁石堆","三块歪斜的石头，曾为迷路的人指过方向。",[
		["把石头重新垒稳","受到的伤害降低 15%",{"damage_reduction":.15}],
		["在石缝间留一口气","每次共鸣回复 12 点生命",{"counter_heal":12.}],
		["把刻痕转向山门","所有攻击伤害增加 20%",{"damage_mult":.2}]
	]],
	["气韵 · 旧誓","明把掌心摊开，里面只有一粒沙。",[
		["守  ·  岩心","获得 35 点护盾，破盾前受击回复灵力",{"guard_spirit":6.}],
		["押  ·  逆流","交出 25 点生命，迎战神将时伤害额外增加 55%",{}],
		["赠  ·  同行","把沙交给明，他会在决战时替你挡下一劫",{}]
	]],
	["镇关军旗","破旧的旗帜上绣着守关人的誓言。",[
		["疾风佩","普通攻击速度增加 24%",{"attack_speed":.24}],
		["归元印","生命上限增加 30，回满生命",{"max_hp":30.}],
		["鸣泉石","全技能获得 3 点修习进度",{}]
	]]
]
const ECHO := [
	"你替后来的人垒稳了路，现在接住这座山。",
	"你给石缝留了气，给自己也留一口。",
	"沿着你指过的路，去看清它的破绽。"
]
const FAREWELL := [
	"原来，守住脚下的路，山也会让开。",
	"你押下的那一口气，终于换来了山外的风。",
	"这粒沙我留着。下座山，我们一起走。"
]
