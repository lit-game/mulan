@tool
class_name UiLayout
extends Resource

@export var nodes: Array[UiNodeLayout] = []


func apply(root: Node) -> void:
	for entry in nodes:
		var node := root.get_node_or_null(entry.path)
		if node is Control:
			(node as Control).position = entry.position
			(node as Control).size = entry.size


func capture(root: Node, paths: Array[NodePath]) -> bool:
	var changed := false
	for path in paths:
		var node := root.get_node_or_null(path)
		if not (node is Control):
			continue
		var entry := _entry(path)
		var control := node as Control
		if entry.position != control.position or entry.size != control.size:
			entry.position = control.position
			entry.size = control.size
			changed = true
	return changed


func _entry(path: NodePath) -> UiNodeLayout:
	for entry in nodes:
		if entry.path == path:
			return entry
	var entry := UiNodeLayout.new()
	entry.path = path
	nodes.append(entry)
	return entry