extends SceneTree
## Copies the Valley's three tree models (1v1's, in level/valley/valley.glb) out to level/valley_trees/tree_<n>.res, so
## the Mansion can plant the very same trees (Pete, 4 Dec: "the ones in the valley image are perfect"). Each is saved
## unit-high as in the export, with its own material (the Valley's texture) and distance LODs, for MultiMesh forests.
## Run it from inside the project (copy it to collection/, run, then delete the copy):
##   godot --headless --path collection --script res://extract_trees.gd

const OUT := "res://level/valley_trees"

func _init() -> void:
	var root: Node = (load("res://level/valley/valley.glb") as PackedScene).instantiate()
	var seen := {}
	var meshes: Array = []
	for n in root.find_children("*", "Node3D", true, false):
		if n is MeshInstance3D or n.get_child_count() != 1 or not (n.get_child(0) is MeshInstance3D):
			continue
		var mi := n.get_child(0) as MeshInstance3D
		if seen.has(mi.mesh.get_instance_id()):
			continue
		seen[mi.mesh.get_instance_id()] = true
		meshes.append(mi)
	meshes.sort_custom(func(a, b): return String(a.name) < String(b.name))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for i in meshes.size():
		var mi: MeshInstance3D = meshes[i]
		var im := ImporterMesh.new()
		for si in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(si)
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(si), [], {}, mat)
		im.generate_lods(25.0, 60.0, [])
		var am := im.get_mesh()
		var path := "%s/tree_%d.res" % [OUT, i]
		var err := ResourceSaver.save(am, path, ResourceSaver.FLAG_COMPRESS)
		print("TREE %s from %s aabb=%s surfaces=%d err=%d" % [path, mi.name, am.get_aabb(), am.get_surface_count(), err])
	quit()
