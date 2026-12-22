extends Node3D
## The original anchors are on lamp posts, a roof pole, a tank and a palm.
## These are adjacent standing and dismount areas, in the same order as
## the export's active lines. Brackets connect to the original hardware.
const RUNS := [
	["Street", Vector3(-103.15, 11.199, -14.05), Vector3(-74.45, -6.075, 10.45), 0.0],
	["Roof", Vector3(-75.25, 10.589, -62.38), Vector3(-25.65, 3.30, -6.15), 0.36],
	["Palm", Vector3(-83.96, 8.131, -31.54), Vector3(-45.30, -6.115, -15.72), 0.52]
]

func setup() -> void:
	var map = get_parent()
	var lines: Array = map.data.zips
	if lines.size() != RUNS.size():
		push_error("Zipline count does not match this map revision.")
		return
	var folder: String = get_script().resource_path.get_base_dir()
	var controller = load(folder.path_join("zipline.gd"))
	for i in RUNS.size():
		var spec = RUNS[i]
		var line = controller.new()
		line.name = spec[0]
		line.cruise_speed = 15.0 * float(lines[i][2])
		line.extra_clearance = spec[3]
		line.existing_mounts = PackedVector3Array([map.vec(lines[i][0]), map.vec(lines[i][1])])
		add_child(line)
		if not line.setup(spec[1], spec[2], spec[0]):
			push_error("Could not create zipline " + spec[0])
