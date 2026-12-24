class_name BodyMesh
extends RefCounted
## Reads the surfer and the board out of the tables in assets/data, which tools/bake.mjs writes.
## Body: MakeHuman base mesh and shapes, released CC0, each point carried by up to eight bones.

const BODY_POINTS := 15604
const BOARD_POINTS := 1832


static func build_body() -> ArrayMesh:
	return _build("body", BODY_POINTS, true)


static func build_board() -> ArrayMesh:
	return _build("board", BOARD_POINTS, false)


static func _build(file: String, n: int, skinned: bool) -> ArrayMesh:
	var f := FileAccess.open("res://assets/data/%s.bin" % file, FileAccess.READ)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
	arrays[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
	arrays[Mesh.ARRAY_TEX_UV2] = f.get_buffer(n * 8).to_vector2_array()
	if skinned:  # four bones, how much each counts, and four more
		arrays[Mesh.ARRAY_CUSTOM0] = f.get_buffer(n * 4)
		arrays[Mesh.ARRAY_CUSTOM1] = f.get_buffer(n * 4)
		arrays[Mesh.ARRAY_CUSTOM2] = f.get_buffer(n * 4)
		arrays[Mesh.ARRAY_CUSTOM3] = f.get_buffer(n * 4)
	arrays[Mesh.ARRAY_INDEX] = f.get_buffer(f.get_length() - f.get_position()).to_int32_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	return mesh
