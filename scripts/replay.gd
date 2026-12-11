extends AnimatedSprite2D

func _ready():
	animation_finished.connect(replay)

func replay():
	await get_tree().create_timer(0.5).timeout
	frame = 0
	play()
