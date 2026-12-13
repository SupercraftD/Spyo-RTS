class_name ReturnMenuAbility extends MenuAbility

func display(ability : Ability) -> bool:
	return not ability.hiddenFromGrid
