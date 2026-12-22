extends RefCounted

# World-space feet before the native spawn lift. The source maps assign
# guards to SpawnA and intruders to SpawnB. Spread duplicate source markers
# onto clear floor in the same rooms. Unlisted teams use mission.json.
# Cliffside already has both sides in place. Tutorial shares one spawn in the
# source, and Headquarters only has a live hub, so retain their split layouts.
const PADS := {
	"Mountainside": {
		# Road above the lodge. Take Bridge, then Roof, then the east ladder.
		"attack": [
			Vector3(200.9, 49.411, -21.9), Vector3(201, 49.364, -23.5),
			Vector3(203, 49.355, -22), Vector3(202.4, 49.399, -23.8),
			Vector3(201.9, 49.367, -21.3), Vector3(203.4, 49.377, -23.1),
			Vector3(200, 49.358, -22.7), Vector3(201.5, 49.345, -24.6)
		],
		"attack_center": Vector3(201.911, 49.409, -22.636),
		# The hostage and heavy bag can leave via the lower lodge approach.
		"extraction": Vector3(2, 6.187, -1),
		"approach": Vector3(181.52, 49.405, -2.117),
		"guard_view": Vector3(1.8, 6.187, 38.3)
	},
	"Riverside": {
		# The child spawns sit farther into the office and laboratory than
		# either parent marker. Face the connecting hall on each side.
		"attack": [
			Vector3(9, 4.122, -10.7), Vector3(7.8, 4.122, -10.7),
			Vector3(7.8, 4.122, -8.5), Vector3(9.7, 4.122, -9.6),
			Vector3(7.1, 4.122, -9.6), Vector3(10.2, 4.122, -10.7),
			Vector3(6.6, 4.122, -10.7), Vector3(6.6, 4.122, -8.5)
		],
		"defend": [
			Vector3(-53.4, 3.5, -25.1), Vector3(-52.7, 3.5, -26.2),
			Vector3(-55.3, 3.5, -26.3), Vector3(-54.6, 3.5, -25.1),
			Vector3(-52.2, 3.5, -25.1), Vector3(-52.8, 3.5, -24.1),
			Vector3(-51.5, 3.5, -26.2), Vector3(-56.5, 3.5, -26.3)
		],
		"attack_center": Vector3(8.4, 4.122, -9.6),
		"defend_center": Vector3(-54, 3.5, -26.2),
		"approach": Vector3(0.2, 4.122, -12),
		"guard_view": Vector3(-53, 3.5, -21.4)
	},
	"CleanLevel3": {
		# North yard across from the south insertion.
		"defend": [
			Vector3(3.1, 0, -9.1), Vector3(4.5, 0, -10.5),
			Vector3(4.3, 0, -8), Vector3(5.6, 0, -9.3),
			Vector3(3.3, 0, -10.3), Vector3(5.5, 0, -8.1),
			Vector3(3.1, 0, -7.9), Vector3(5.7, 0, -10.5)
		],
		"defend_center": Vector3(4.34, 0, -9.26),
		"guard_view": Vector3(3, 0, -2.5)
	}
}
