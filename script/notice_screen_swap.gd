extends Node3D

## 第三块公告屏的“二次确认”彩蛋：
## 第一次靠近时显示红色的 ME.，玩家离开后再靠近，文字会偷偷变成绿色的 THE COMPUTER.
## 只换 Label3D 的文本和颜色，不动场景里保存的材质。

## 触发距离（米，玩家到屏幕节点）
@export var trigger_radius: float = 3.5
## 第一次看到的文字 / 颜色
@export var first_text: String = "ME."
@export var first_color: Color = Color(0.92, 0.28, 0.25, 1.0)
## 再次靠近后换成的文字 / 颜色
@export var second_text: String = "THE COMPUTER."
@export var second_color: Color = Color(0.514, 0.851, 0.584, 1.0)
## 要改文字的 Label3D 子节点
@export var text_label_path: NodePath = ^"Text"

var _label: Label3D
var _player: Node3D
## 已经看过一次（靠近过一次）
var _read_once: bool = false
## 已经换成 second_text
var _swapped: bool = false
var _was_near: bool = false


func _ready() -> void:
	_label = get_node_or_null(text_label_path) as Label3D
	if _label != null:
		_label.text = first_text
		_label.modulate = first_color
	_find_player()


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_find_player()
		if _player == null:
			return
	var near := _player.global_position.distance_to(global_position) < trigger_radius
	if near and not _was_near:
		# 第一次靠近只是“读了”，离开后再回来才会变
		if _read_once and not _swapped:
			_swap()
		_read_once = true
	_was_near = near


func _find_player() -> void:
	_player = get_tree().root.find_child("Character", true, false) as Node3D


func _swap() -> void:
	_swapped = true
	if _label != null:
		_label.text = second_text
		_label.modulate = second_color
