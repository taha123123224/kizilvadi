class_name Interact
extends Node3D
## Oyuncunun E ile etkileşebildiği nokta. prompt_fn verilirse metin dinamik üretilir.

var prompt := "Etkileşim"
var prompt_fn: Callable
var action: Callable
var radius := 2.4
var enabled := true
var marker_id := ""     # görev işaretleri için

static func make(parent: Node, pos: Vector3, p: String, act: Callable, r := 2.4) -> Interact:
	var i := Interact.new()
	i.prompt = p
	i.action = act
	i.radius = r
	parent.add_child(i)
	i.global_position = pos
	return i

func _ready() -> void:
	add_to_group("interactable")

func get_prompt() -> String:
	if prompt_fn.is_valid():
		return prompt_fn.call()
	return prompt

func activate() -> void:
	if enabled and action.is_valid():
		action.call()
