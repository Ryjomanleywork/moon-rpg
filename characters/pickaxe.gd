extends RefCounted
## The two heads share the hand rig and the contact point of the Mine action.

const IMPACT_COLORS := {
	"Grip": Color("16243a"), "Gunmetal": Color("364465"), "Steel": Color("dc582d"),
	"Brass": Color("95f3ec"), "Copper": Color("994325"), "Edge": Color("ffad48"),
	"Honed edge": Color("fff0ab"),
}
static var _alloy: Dictionary[String, StandardMaterial3D] = {}


static func fit(pick: MeshInstance3D, item: String) -> void:
	# Override this pilot's surfaces only. The imported mesh is shared.
	for i in pick.mesh.get_surface_count():
		var original := pick.mesh.surface_get_material(i) as StandardMaterial3D
		var part := original.resource_name
		if item == "impact_pickaxe" and IMPACT_COLORS.has(part):
			if not _alloy.has(part):
				var material := original.duplicate() as StandardMaterial3D
				material.albedo_color = IMPACT_COLORS[part]
				_alloy[part] = material
			pick.set_surface_override_material(i, _alloy[part])
		elif pick.get_surface_override_material(i):
			pick.set_surface_override_material(i, null)
