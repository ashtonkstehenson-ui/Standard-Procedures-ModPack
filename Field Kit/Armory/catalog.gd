extends RefCounted
const Handling = preload("handling.gd")
# In-game values for Steam build 27607833. Times are seconds per action.
const MELEE = {
	"talon":{"base":"knife_A","damage":1.05,"rest":0.32,"knockback":1.8},
	"cobalt":{"base":"baton","damage":0.70,"rest":0.24,"knockback":5.8}
}
const WEAPONS = {
	"claw": {"base":"mp","mag":"magazine_fk_claw","shell":"magazine_mp","rounds":6,"caliber":"bolts","interval":0.48,"recoil":1.4,"spread":0.15,"velocity":66,"damage":5.5,"reload":0.34,"auto":false},
	"rook": {"base":"pm","mag":"magazine_fk_rook","shell":"magazine_pm","rounds":15,"caliber":"9 mm","interval":0.155,"recoil":2.6,"spread":0.85,"velocity":127,"damage":0.93,"reload":0.095,"auto":false},
	"hush": {"base":"aps","mag":"magazine_fk_hush","shell":"magazine_aps","rounds":20,"caliber":"9 mm","interval":0.145,"recoil":3.4,"spread":0.54,"velocity":156,"damage":1.2,"reload":0.15,"auto":false},
	"swift": {"base":"mp","mag":"magazine_fk_swift","shell":"magazine_mp","rounds":30,"caliber":"9 mm subsonic","interval":0.08,"recoil":2.5,"spread":0.48,"velocity":150,"damage":0.98,"reload":0.175,"auto":true},
	"jackal": {"base":"akms","mag":"magazine_fk_jackal","shell":"magazine_akms","rounds":30,"caliber":"7.62×39","interval":0.1,"recoil":5,"spread":0.47,"velocity":209,"damage":1.3,"reload":0.2,"auto":true},
	"warden": {"base":"bubenka","mag":"magazine_fk_warden","shell":"magazine_bubenka","rounds":100,"caliber":"5.56 belt","interval":0.09,"recoil":7.8,"spread":1.05,"velocity":208,"damage":1.05,"reload":0.4,"auto":true},
	"atlas": {"base":"bubenka","mag":"magazine_fk_atlas","shell":"magazine_bubenka","rounds":100,"caliber":"7.62 belt","interval":0.12,"recoil":6.9,"spread":0.75,"velocity":228,"damage":1.16,"reload":0.45,"auto":true},
	"pike": {"base":"hunter","mag":"magazine_fk_pike","shell":"magazine_hunter","rounds":5,"caliber":".338","interval":0.35,"recoil":10.6,"spread":0.04,"velocity":394,"damage":5.9,"reload":0.31,"auto":false},
	"bison": {"base":"izh","mag":"magazine_fk_bison","shell":"magazine_izh","rounds":6,"caliber":"12 ga","interval":0.48,"recoil":13.5,"spread":3.15,"velocity":98,"damage":1.52,"reload":0.28,"auto":false},
	"sable": {"base":"toz","mag":"magazine_fk_sable","shell":"magazine_izh","rounds":6,"caliber":"12 ga","interval":0.16,"recoil":14.8,"spread":4.05,"velocity":91,"damage":2.3,"reload":0.28,"auto":false},
	"kestrel": {"base":"aks","mag":"magazine_fk_kestrel","shell":"magazine_aks","rounds":30,"caliber":"5.45×39","interval":0.087,"recoil":3.24,"spread":0.24,"velocity":213.0,"damage":0.86,"reload":0.18,"auto":true},
	"lynx": {"base":"kedr","mag":"magazine_fk_lynx","shell":"magazine_kedr","rounds":30,"caliber":"9 mm","interval":0.065,"recoil":1.8,"spread":0.78,"velocity":138.0,"damage":1.04,"reload":0.115,"auto":true},
	"regent": {"base":"pm","mag":"magazine_fk_regent","shell":"magazine_pm","rounds":7,"caliber":".50 AE","interval":0.245,"recoil":23.0,"spread":0.28,"velocity":244,"damage":3.9,"reload":0.24,"auto":false},
	"vector": {"base":"mp","mag":"magazine_fk_vector","shell":"magazine_mp","rounds":32,"caliber":"9 mm","interval":0.0495,"recoil":2.18,"spread":0.37,"velocity":162,"damage":1.02,"reload":0.16,"auto":true},
	"falcon": {"base":"svds","mag":"magazine_fk_falcon","shell":"magazine_svds","rounds":20,"caliber":"7.62×51","interval":0.195,"recoil":6.6,"spread":0.075,"velocity":379,"damage":4.95,"reload":0.255,"auto":false},
	"argus": {"base":"svds","mag":"magazine_fk_argus","shell":"magazine_svds","rounds":10,"caliber":"7.62×54R","interval":0.21,"recoil":8.5,"spread":0.10,"velocity":360.0,"damage":4.8,"reload":0.22,"auto":false}
}
const PISTOLS = ["pm","pb","tt","aps","snubnose","revolver","sw"]
const SUPPORTED = ["aks","aks_gl","akms","bubenka","devyatka","asa","izh","kedr","pm","pps","samo","suchka","svds","kiparis","ppn","pb","tt","aps","snubnose","revolver","groza","toz","hunter","sw","mp"]
const KIT = [
	["kestrel","Kestrel 54","Weapons","Carbine",165,"Kestrel 54  /  5.45×39  /  30 round mag","Automatic carbine. Loaded with a spare."],
	["lynx","Lynx 9","Weapons","SMG",135,"Lynx 9  /  9 mm  /  30 round mag","Fast compact SMG. Loaded with a spare."],
	["argus","Argus 76","Weapons","Marksman",195,"Argus 76  /  7.62×54R  /  10 round mag","Semi-auto rifle. Loaded with a spare."],
	["rook","Rook 9","Weapons","Pistol",55,"Rook 9  /  9 mm  /  15 round mag","Compact semi-auto. Loaded with a spare."],
	["hush","Hush 20","Weapons","Pistol",85,"Hush 20  /  9 mm  /  20 round mag","20-round duty pistol. Loaded with a spare."],
	["swift","Swift SD","Weapons","SMG",155,"Swift SD  /  9 mm subsonic  /  30 round mag","Compact automatic. Loaded with a spare."],
	["jackal","Jackal 762","Weapons","Assault rifle",185,"Jackal 762  /  7.62×39  /  30 round mag","Heavy automatic. Loaded with a spare."],
	["warden","Warden L","Weapons","LMG",220,"Warden L  /  5.56 belt  /  100 round drum","100 rounds and a spare drum. Open the cover to reload."],
	["atlas","Atlas 100","Weapons","LMG",245,"Atlas 100  /  7.62 belt  /  100 round drum","100 rounds and a spare drum. Open the cover to reload."],
	["pike","Pike LR","Weapons","Sniper",235,"Pike LR  /  .338  /  5 cartridges","Fixed scope. Cycle the bolt after each shot. Five rounds plus a refill."],
	["bison","Bison 6","Weapons","Shotgun",125,"Bison 6  /  12 ga  /  6 shells","Six shells and a refill. Pump between shots. 12 pellets."],
	["sable","Sable 2","Weapons","Shotgun",95,"Sable 2  /  12 ga  /  6 shells","Two barrels and six spare shells. Open to reload. 12 pellets."],
	["talon","Talon","Weapons","Melee",25,"Combat knife • One hand","A quick blade with a 0.32 s recovery. Slightly more damage and less knockback than the standard knife."],
	["cobalt","Cobalt","Weapons","Melee",30,"Impact baton • One hand","A heavier strike with 16% more knockback than a stock baton. Recovers in 0.24 s."],
	["regent","Regent .50","Weapons","Heavy pistol",175,"Regent .50  /  .50 AE  /  7 round mag","Four rapid shots knock it from your grip. Pace your shots."],
	["vector","Vortex 9","Weapons","SMG",215,"Vortex 9  /  9 mm  /  32 round mag","High-speed automatic. Loaded with a spare."],
	["falcon","Falcon DMR","Weapons","Marksman",250,"Falcon DMR  /  7.62×51  /  20 round mag","Accurate semi-auto. Loaded with a spare."],
	["claw","Shadowclaw","Weapons","Repeating crossbow",250,"Shop exclusive  /  6 bolts per cassette","Quiet, slow bolts with drop. Includes a spare cassette."],
	["dot","Reflex dot","Sights","Optic",35,"Most pistols and long guns","Red center dot at the native aim point. Reduces shot spread by 20% and recoil by 5%."],
	["prism","Prism sight","Sights","Optic",55,"Long guns without a fixed scope","Precision chevron on the aim crosshair. Reduces shot spread by 32% and recoil by 8%."],
	["laser","Aim laser","Sights","Rail",30,"Most pistols and long guns  /  Shares the flashlight rail","Projects a red spot along the barrel while held. Reduces shot spread by 12%."],
	["vertical","Vertical grip","Handling","Foregrip",35,"Long guns with a free forend","Moves the support hand onto the forward grip. Reduces recoil by 22%."],
	["angled","Angled grip","Handling","Foregrip",35,"Long guns with a free forend","Moves the support hand under the forend. Reduces recoil by 10% and shot spread by 15%."],
	["wrap","Grip tape","Handling","Grip",15,"All supported firearms","Textured grip reduces recoil by 6% and raises the hand's grip strength by 12%."],
	["pad","Recoil pad","Handling","Stock",25,"Long guns with a shoulder stock","Rubber shoulder pad reduces recoil by 12%. Combines with foregrips and muzzle brakes."],
	["cheek","Marksman riser","Handling","Cheek",30,"Argus 76 and SVD only","Raised comb steadies the rifle. Reduces recoil by 15% and shot spread by 10%."],
	["well","Lynx magwell","Handling","Magwell",25,"Lynx 9 only","Flared magazine guide cuts magazine insertion time by 30%. Chambering speed is unchanged."],
	["brake","Ported brake","Barrel","Muzzle",35,"Magazine-fed pistols and rifles","Reduces recoil by 18%. Adds a short extension to the muzzle."],
	["can","Compact suppressor","Barrel","Muzzle",50,"Kestrel, Lynx, Swift, AKS-74 and MP5","Quieter shot and reduced muzzle flash. Reduces recoil by 10% at the cost of 8% bullet velocity."],
	["nvg","Night vision goggles","Night","Headgear",125,"Both teams  /  No weapon required","Press N to switch night vision on or off. The green view brightens dark areas for the wearer only."],
	["light","Weapon flashlight","Barrel","Rail",20,"All supported firearms  /  Shares the rail with the aim laser","Starts in Auto and lights up when you aim. Press L while holding the gun to cycle through On, Off and Auto. Others can see the light."]
]

static func make_stock() -> Array:
	var result=[]
	for entry in KIT:
		var description: String = entry[6]
		if entry[0] in WEAPONS:
			var profile: Dictionary = Handling.PATTERNS[entry[0]]
			var gun: Dictionary = WEAPONS[entry[0]]
			var speed := "  %d rpm." % roundi(60.0/gun.interval) if gun.auto else ""
			description = "%s  Settles in %.2f s.\n%s° spread, %s recoil.%s  %s" % [profile.feel,profile.reset,gun.spread,gun.recoil,speed,description]
		result.append({"id":entry[0],"title":entry[1],"page":entry[2],"slot":entry[3],"price":entry[4],"fit":entry[5],"desc":description,"summary":entry[6]})
	return result

static func compatible(id:String, gun:String) -> bool:
	if gun=="claw":return id in ["dot","wrap","light","laser"]
	var base:String = WEAPONS[gun].base if gun in WEAPONS else gun
	if base not in SUPPORTED: return false
	var long_gun:bool = base not in PISTOLS and base!="toz"
	match id:
		"dot": return base!="hunter"
		"prism": return long_gun and base!="hunter"
		"vertical","angled": return long_gun and base not in ["aks_gl","groza","suchka"]
		"laser": return base!="suchka"
		"pad": return long_gun and gun not in ["akms","pps","kedr","samo","izh","bison","jackal"]
		"cheek": return gun in ["argus","svds"]
		"well": return gun=="lynx"
		"brake": return base not in ["devyatka","pb","sw","snubnose","revolver","toz","izh"]
		"can": return gun in ["kestrel","lynx","aks","mp","swift"]
		"wrap","light": return true
	return false
