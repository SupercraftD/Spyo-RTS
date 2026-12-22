class_name ReturnMenuAbility extends MenuAbility

func display(ability : Ability) -> bool:
	return ability==null or not ability.hiddenFromGrid 
