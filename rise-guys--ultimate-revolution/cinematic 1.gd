extends Control

@onready var background: Sprite2D = $Background
@onready var cinematic_art: Sprite2D = $CinematicArt
@onready var dialogue_text: RichTextLabel = $DialogueBox/MarginContainer/DialogueText
@onready var music = $Cinematic1
@onready var fade_in = $ColorRect/AnimationPlayer

var slides = [
	{
		"image": preload("res://cinematic/intro art 1.png"),
		"text": "Once upon a time, there was a television show called Fallen Stumbles."
	},
	{
		"image": preload("res://cinematic/intro art 2.png"),
		"text": "It was a game show full of contests and challenges, where numerous contestants competed for an extraordinary prize: making the winner's dream come true!"
	},
	{
		"image": preload("res://cinematic/intro art 3.png"),
		"text": "Although the show seemed colorful and fun, behind the scenes, it was a nightmare."
	},
	{
		"image": preload("res://cinematic/intro art 4.png"),
		"text": "The contestants suffered in silence. They couldn't escape or quit. Everything was presented as just part of the show."
	},
	{
		"image": preload("res://cinematic/intro art 5.png"),
		"text": "However, all hope was not lost... There was one contestant who had grown tired of the abuse in these games."
	},
	{
		"image": preload("res://cinematic/intro art 6.png"),
		"text": "And so, he planned a new chapter called: REVOLUTION!"
	}
]


var current_slide := 0
var is_typing := false
var text_speed := 35.0


func _ready():
	music.play()
	fade_in.play("fade_in_cinematic")
	show_slide()


func show_slide():
	var slide = slides[current_slide]

	cinematic_art.texture = slide["image"]
	dialogue_text.text = slide["text"]

	type_text()


func type_text():
	is_typing = true
	dialogue_text.visible_characters = 0

	var total_characters = dialogue_text.get_total_character_count()

	for i in range(total_characters):
		if not is_typing:
			break

		dialogue_text.visible_characters += 1
		await get_tree().create_timer(1.0 / text_speed).timeout

	is_typing = false
	dialogue_text.visible_characters = -1


func _input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_typing:
			is_typing = false
		elif current_slide < slides.size() - 1:
			current_slide += 1
			show_slide()
