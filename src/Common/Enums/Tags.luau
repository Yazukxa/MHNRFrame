return {
	Victim = "Victim", -- characters the monster can hurt: every player who is not the monster, and dummies
	Monster = "Monster",
	RevivePrompt = "RevivePrompt",
	RescuePrompt = "RescuePrompt", -- on someone pinned to a wall or a floor
	FlickerLight = "FlickerLight", -- put on the map's lights in Studio; they fail as the monster comes near
	IndoorZone = "IndoorZone", -- put on parts that fill the indoors in Studio, if roofs and walls are not enough to tell
	Weapon = "Weapon", -- put on models or parts in Studio for survivors to pick up and swing at the monster
	Flare = "Flare", -- the same, to throw and blind it
	BearTrap = "BearTrap", -- the same, to set on the ground and hold it
	ItemPrompt = "ItemPrompt",
	Door = "Door", -- put on door models in Studio, placed shut, with the model's pivot on the hinge
	Pushable = "Pushable", -- put on furniture models in Studio for survivors to push in front of doors
	DoorPrompt = "DoorPrompt",
	PushPrompt = "PushPrompt",
	HidingSpot = "HidingSpot", -- put on models in Studio that survivors can hide in, with an Attachment named Hide inside
	HidePrompt = "HidePrompt",
	Corpse = "Corpse", -- added on death; the monster can still grab and rip these
}
