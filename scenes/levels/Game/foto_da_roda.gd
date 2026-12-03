extends Inspectable

const MAX_REACH_ABOVE_FEET := 48.0


func is_available(actor: Node2D) -> bool:
	return (
		is_visible_in_tree() and actor is CharacterBody2D and actor.is_on_floor()
		and PlatformMotion.bounds(actor).end.y <= global_position.y + MAX_REACH_ABOVE_FEET
		and super.is_available(actor)
	)
