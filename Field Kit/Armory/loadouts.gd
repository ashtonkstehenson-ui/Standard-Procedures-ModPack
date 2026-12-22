extends RefCounted
# First four cards sit on the native kit step. The other six are in Armory.
# Bundles include one loaded weapon, a spare, and the listed equipment.
const SETS = [
	["patrol","Patrol","Rook 9",0,"rook",["wrap"],["bandage","smoke_grenade"],
		"Rook 9 with grip tape. Lighter recoil and a steadier hold. Smoke covers short crossings.","Grip tape  /  Smoke  /  Bandage"],
	["medic","Field Medic","Hush 20",0,"hush",["light"],["bandage","medkit"],
		"Hush 20 with a flashlight. Aim to light the way or press L to switch modes. Includes a medkit and a bandage.","Flashlight  /  Medkit  /  Bandage"],
	["trooper","Trooper","Kestrel 54",200,"kestrel",["dot","vertical"],["bandage"],
		"Kestrel 54 with a reflex dot and vertical grip. Tighter spread and reduced recoil for medium ranges.","Reflex dot  /  Vertical grip  /  Bandage"],
	["ranger","Ranger","Argus 76",225,"argus",["prism","cheek"],["bandage"],
		"Argus 76 with a prism sight and raised cheek rest. A precise semi-auto kit for long lanes.","Prism sight  /  Marksman riser  /  Bandage"],
	["flanker","Flanker","Lynx 9",160,"lynx",["well","laser"],["stimulants","bandage"],
		"Lynx 9 with a laser and quick magwell. Tighter spread and 30% faster magazine insertion.","Laser  /  Magwell  /  Stimulants  /  Bandage"],
	["controller","Controller","Swift SD",175,"swift",["angled"],["smoke_grenade","flash_grenade","bandage"],
		"Swift SD with an angled grip. Reduced recoil and spread, with smoke and flash grenades to control an entry.","Angled grip  /  Smoke  /  Flash  /  Bandage"],
	["defender","Defender","Warden L",240,"warden",["pad"],["bandage"],
		"Warden L with a recoil pad. Hold a lane with a 100-round belt and 12% less recoil.","Recoil pad  /  Spare drum  /  Bandage"],
	["breacher","Breacher","Bison 6",150,"bison",["light","wrap"],["bandage","cobalt"],
		"Bison 6 with grip tape and a flashlight. Aim to light the way or press L to switch modes. Cobalt baton for backup.","Flashlight  /  Grip tape  /  Cobalt  /  Bandage"],
	["scout","Scout","Sable 2",110,"sable",["wrap"],["talon","bandage"],
		"Sable 2 with grip tape. Two quick shots and a Talon knife for close quarters. Open the breech to reload.","Grip tape  /  Talon  /  Bandage"],
	["sniper","Sniper","Pike LR",250,"pike",["pad"],["bandage"],
		"Pike LR with a fixed scope and 12% less recoil. Cycle the bolt between precision shots.","Recoil pad  /  Spare ammunition  /  Bandage"]
]
static func bundles() -> Array:
	var result=[]
	for i in SETS.size():
		var e=SETS[i]
		result.append({"id":"kit_"+e[0],"title":e[1],"slot":e[2],"price":e[3],"weapon":e[4],"parts":e[5],"supplies":e[6],"desc":e[7],"fit":e[8],"page":"Kits" if i>=4 else "Starter","index":i})
	return result
