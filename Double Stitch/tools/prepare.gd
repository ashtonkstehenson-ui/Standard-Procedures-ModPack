extends Node

# Build 27543873 only. Launch.ps1 verifies both the original pack and the result.
# Generate a small temporary patch. The running process keeps the PCK open,
# so the launcher applies these bytes to its private copy only after we exit.
const ENTRY := 318443300
const SCRIPT_NAME := "human/cosmetic_layer_manager.gdc"
const DECLARATIONS := [68, 158, 352]
const SOURCE_LINES := [17, 46, 106]
const TOKEN_CONST := 0x80 | 57
const TOKEN_STATIC := 0x80 | 67
const TOKEN_VAR := 0x80 | 70

func _ready() -> void:
	if _build():
		get_tree().quit(0)
	else:
		push_error("Double Stitch could not prepare the clothing tables.")
		get_tree().quit(1)

func _build() -> bool:
	var folder := OS.get_executable_path().get_base_dir()
	if not folder.get_file().begins_with("Stage-") or folder.get_base_dir().get_file() != "SPDoubleStitch":
		return false
	var pack := FileAccess.open(folder.path_join("Standard_Procedures.pck"), FileAccess.READ)
	if not pack or pack.get_length() != 318771168:
		return false
	pack.seek(24)
	var base := pack.get_64()
	pack.seek(ENTRY - SCRIPT_NAME.length())
	if pack.get_buffer(SCRIPT_NAME.length()).get_string_from_ascii() != SCRIPT_NAME:
		return false
	var offset := base + pack.get_64()
	var length := pack.get_64()
	if offset != 115275024 or length != 13387:
		return false
	pack.seek(offset)
	var source := pack.get_buffer(length)
	if source.slice(0, 4).get_string_from_ascii() != "GDSC" or source.decode_u32(8) != 49448:
		return false
	var data := source.slice(12).decompress(49448, FileAccess.COMPRESSION_ZSTD)
	if data.size() != 49448 or data.decode_u32(12) != 3035 or data.decode_u32(8) != 490:
		return false

	# Each token occupies eight bytes including source location. Only replace the
	# pants, top and accessory table declarations, changing const to static var.
	var count := data.decode_u32(12)
	var lines := data.decode_u32(8)
	var start := data.size() - 8 * count
	for pos in range(start - 16 * lines, start, 8):
		var index := data.decode_u32(pos)
		var updated := index
		for declaration in DECLARATIONS:
			if index > declaration:
				updated += 1
		data.encode_u32(pos, updated)
	for i in range(DECLARATIONS.size() - 1, -1, -1):
		var pos := start + 8 * int(DECLARATIONS[i])
		if data.decode_u32(pos) != TOKEN_CONST or data.decode_u32(pos + 4) != SOURCE_LINES[i]:
			return false
		data.encode_u32(pos, TOKEN_VAR)
		var added := data.slice(pos, pos + 8)
		added.encode_u32(0, TOKEN_STATIC)
		data = data.slice(0, pos) + added + data.slice(pos)
	data.encode_u32(12, count + DECLARATIONS.size())

	# Store the appended GDScript uncompressed. PCK directory records carry an
	# offset relative to the data section, a length, then a 16-byte checksum.
	var replacement := source.slice(0, 12)
	replacement.encode_u32(8, 0)
	replacement.append_array(data)
	var checksum := HashingContext.new()
	if checksum.start(HashingContext.HASH_MD5) != OK or checksum.update(replacement) != OK:
		return false
	var target := folder.path_join("lookup.patch")
	if FileAccess.file_exists(target):
		return false
	var output := FileAccess.open(target, FileAccess.WRITE)
	if not output:
		return false
	output.store_64(pack.get_length() - base)
	output.store_64(replacement.size())
	output.store_buffer(checksum.finish())
	output.store_buffer(replacement)
	output.flush()
	var success := output.get_error() == OK
	output.close()
	return success
