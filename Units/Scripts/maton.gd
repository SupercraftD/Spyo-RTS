class_name MatonUnit extends Unit

func _process(_delta):
	if carried_spyleons>0:
		$Spyleondeposit.visible = true
	else:
		$Spyleondeposit.visible = false
