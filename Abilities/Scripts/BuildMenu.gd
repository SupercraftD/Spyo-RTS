class_name BuildMenuAbility extends MenuAbility

func display(ability : Ability) -> bool:
	return ability is BuildAbility or ability is ReturnMenuAbility
