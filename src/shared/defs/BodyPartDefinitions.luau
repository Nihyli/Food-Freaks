--!strict
local Types = require(script.Parent.Parent.Types)

type PartDefinition = Types.PartDefinition

local BodyPartDefinitions: { [string]: PartDefinition } = {
	-- HEADS (balanced stats)
	burger_head = {
		id = "burger_head",
		slot = "Head",
		displayName = "Burger Head",
		nameFragment = "Burger",
		baseStats = { hp = 30, atk = 25, spd = 20 },
		traitPool = { "greasy", "sweet" },
		visual = {
			{ shape = "Cylinder", size = Vector3.new(1.6, 0.5, 1.6), offset = CFrame.new(0, 0, 0), color = Color3.fromRGB(210, 160, 60), material = Enum.Material.SmoothPlastic },
			{ shape = "Cylinder", size = Vector3.new(1.7, 0.2, 1.7), offset = CFrame.new(0, 0.35, 0), color = Color3.fromRGB(230, 180, 50), material = Enum.Material.SmoothPlastic },
			{ shape = "Block", size = Vector3.new(1.4, 0.15, 1.4), offset = CFrame.new(0, 0.1, 0), color = Color3.fromRGB(50, 180, 50), material = Enum.Material.Grass },
		},
	},
	pineapple_head = {
		id = "pineapple_head",
		slot = "Head",
		displayName = "Pineapple Head",
		nameFragment = "Pineapple",
		baseStats = { hp = 25, atk = 28, spd = 22 },
		traitPool = { "sweet", "spicy" },
		visual = {
			{ shape = "Ball", size = Vector3.new(1.4, 1.8, 1.4), offset = CFrame.new(0, 0, 0), color = Color3.fromRGB(220, 190, 40), material = Enum.Material.SmoothPlastic },
			{ shape = "Wedge", size = Vector3.new(0.3, 0.8, 0.3), offset = CFrame.new(0, 1.2, 0), color = Color3.fromRGB(40, 160, 30), material = Enum.Material.Grass },
			{ shape = "Wedge", size = Vector3.new(0.25, 0.6, 0.25), offset = CFrame.new(0.2, 1.1, 0.1), color = Color3.fromRGB(50, 170, 40), material = Enum.Material.Grass },
		},
	},
	donut_head = {
		id = "donut_head",
		slot = "Head",
		displayName = "Donut Head",
		nameFragment = "Donut",
		baseStats = { hp = 28, atk = 22, spd = 25 },
		traitPool = { "sweet", "sticky", "greasy" },
		visual = {
			{ shape = "Cylinder", size = Vector3.new(1.8, 0.6, 1.8), offset = CFrame.new(0, 0, 0), color = Color3.fromRGB(210, 140, 80), material = Enum.Material.SmoothPlastic },
			{ shape = "Cylinder", size = Vector3.new(1.9, 0.15, 1.9), offset = CFrame.new(0, 0.3, 0), color = Color3.fromRGB(255, 100, 180), material = Enum.Material.SmoothPlastic },
		},
	},

	-- BODIES (hp-heavy)
	noodle_body = {
		id = "noodle_body",
		slot = "Body",
		displayName = "Noodle Body",
		nameFragment = "Noodle",
		baseStats = { hp = 50, atk = 15, spd = 15 },
		traitPool = { "sticky", "greasy" },
		visual = {
			{ shape = "Block", size = Vector3.new(1.8, 2.4, 1.2), offset = CFrame.new(0, 0, 0), color = Color3.fromRGB(240, 220, 140), material = Enum.Material.SmoothPlastic },
			{ shape = "Cylinder", size = Vector3.new(0.2, 2.0, 0.2), offset = CFrame.new(0.3, 0.2, 0.3), color = Color3.fromRGB(245, 230, 160), material = Enum.Material.Fabric },
			{ shape = "Cylinder", size = Vector3.new(0.2, 1.8, 0.2), offset = CFrame.new(-0.3, 0.1, -0.2), color = Color3.fromRGB(245, 230, 160), material = Enum.Material.Fabric },
		},
	},
	soda_can_body = {
		id = "soda_can_body",
		slot = "Body",
		displayName = "Soda Can Body",
		nameFragment = "Soda",
		baseStats = { hp = 45, atk = 18, spd = 18 },
		traitPool = { "frozen", "sweet" },
		visual = {
			{ shape = "Cylinder", size = Vector3.new(1.6, 2.6, 1.6), offset = CFrame.new(0, 0, 0), color = Color3.fromRGB(220, 30, 30), material = Enum.Material.Metal },
			{ shape = "Cylinder", size = Vector3.new(1.2, 0.3, 1.2), offset = CFrame.new(0, 1.3, 0), color = Color3.fromRGB(190, 190, 190), material = Enum.Material.Metal },
		},
	},
	toast_body = {
		id = "toast_body",
		slot = "Body",
		displayName = "Toast Body",
		nameFragment = "Toast",
		baseStats = { hp = 55, atk = 12, spd = 12 },
		traitPool = { "stale", "greasy", "spicy" },
		visual = {
			{ shape = "Block", size = Vector3.new(1.6, 2.8, 0.8), offset = CFrame.new(0, 0, 0), color = Color3.fromRGB(200, 150, 70), material = Enum.Material.SmoothPlastic },
			{ shape = "Block", size = Vector3.new(1.4, 2.4, 0.1), offset = CFrame.new(0, 0, 0.4), color = Color3.fromRGB(230, 180, 80), material = Enum.Material.SmoothPlastic },
		},
	},

	-- ARMS (atk-heavy)
	baguette_arms = {
		id = "baguette_arms",
		slot = "Arms",
		displayName = "Baguette Arms",
		nameFragment = "Baguette",
		baseStats = { hp = 15, atk = 45, spd = 18 },
		traitPool = { "stale", "spicy" },
		visual = {
			{ shape = "Cylinder", size = Vector3.new(0.5, 2.0, 0.5), offset = CFrame.new(-0.8, 0, 0) * CFrame.Angles(0, 0, math.rad(10)), color = Color3.fromRGB(200, 160, 60), material = Enum.Material.SmoothPlastic },
			{ shape = "Cylinder", size = Vector3.new(0.5, 2.0, 0.5), offset = CFrame.new(0.8, 0, 0) * CFrame.Angles(0, 0, math.rad(-10)), color = Color3.fromRGB(200, 160, 60), material = Enum.Material.SmoothPlastic },
		},
	},
	fork_arms = {
		id = "fork_arms",
		slot = "Arms",
		displayName = "Fork Arms",
		nameFragment = "Fork",
		baseStats = { hp = 12, atk = 50, spd = 15 },
		traitPool = { "spicy", "frozen" },
		visual = {
			{ shape = "Block", size = Vector3.new(0.15, 2.2, 0.15), offset = CFrame.new(-0.8, 0, 0), color = Color3.fromRGB(200, 200, 200), material = Enum.Material.Metal },
			{ shape = "Block", size = Vector3.new(0.15, 2.2, 0.15), offset = CFrame.new(0.8, 0, 0), color = Color3.fromRGB(200, 200, 200), material = Enum.Material.Metal },
			{ shape = "Block", size = Vector3.new(0.08, 0.5, 0.08), offset = CFrame.new(-0.7, 1.3, 0), color = Color3.fromRGB(200, 200, 200), material = Enum.Material.Metal },
			{ shape = "Block", size = Vector3.new(0.08, 0.5, 0.08), offset = CFrame.new(0.7, 1.3, 0), color = Color3.fromRGB(200, 200, 200), material = Enum.Material.Metal },
		},
	},
	sausage_arms = {
		id = "sausage_arms",
		slot = "Arms",
		displayName = "Sausage Arms",
		nameFragment = "Sausage",
		baseStats = { hp = 18, atk = 42, spd = 20 },
		traitPool = { "greasy", "spicy", "sticky" },
		visual = {
			{ shape = "Cylinder", size = Vector3.new(0.6, 1.8, 0.6), offset = CFrame.new(-0.9, 0, 0), color = Color3.fromRGB(180, 80, 60), material = Enum.Material.SmoothPlastic },
			{ shape = "Cylinder", size = Vector3.new(0.6, 1.8, 0.6), offset = CFrame.new(0.9, 0, 0), color = Color3.fromRGB(180, 80, 60), material = Enum.Material.SmoothPlastic },
		},
	},

	-- LEGS (spd-heavy)
	drumstick_legs = {
		id = "drumstick_legs",
		slot = "Legs",
		displayName = "Drumstick Legs",
		nameFragment = "Drumstick",
		baseStats = { hp = 18, atk = 15, spd = 45 },
		traitPool = { "greasy", "spicy" },
		visual = {
			{ shape = "Ball", size = Vector3.new(0.8, 1.0, 0.8), offset = CFrame.new(-0.5, -0.8, 0), color = Color3.fromRGB(190, 130, 50), material = Enum.Material.SmoothPlastic },
			{ shape = "Cylinder", size = Vector3.new(0.3, 1.4, 0.3), offset = CFrame.new(-0.5, 0.2, 0), color = Color3.fromRGB(240, 230, 200), material = Enum.Material.SmoothPlastic },
			{ shape = "Ball", size = Vector3.new(0.8, 1.0, 0.8), offset = CFrame.new(0.5, -0.8, 0), color = Color3.fromRGB(190, 130, 50), material = Enum.Material.SmoothPlastic },
			{ shape = "Cylinder", size = Vector3.new(0.3, 1.4, 0.3), offset = CFrame.new(0.5, 0.2, 0), color = Color3.fromRGB(240, 230, 200), material = Enum.Material.SmoothPlastic },
		},
	},
	fry_legs = {
		id = "fry_legs",
		slot = "Legs",
		displayName = "Fry Legs",
		nameFragment = "Fry",
		baseStats = { hp = 12, atk = 12, spd = 50 },
		traitPool = { "greasy", "stale", "spicy" },
		visual = {
			{ shape = "Block", size = Vector3.new(0.3, 2.0, 0.3), offset = CFrame.new(-0.4, 0, 0), color = Color3.fromRGB(240, 210, 60), material = Enum.Material.SmoothPlastic },
			{ shape = "Block", size = Vector3.new(0.3, 2.0, 0.3), offset = CFrame.new(0.4, 0, 0), color = Color3.fromRGB(240, 210, 60), material = Enum.Material.SmoothPlastic },
		},
	},
	jelly_legs = {
		id = "jelly_legs",
		slot = "Legs",
		displayName = "Jelly Legs",
		nameFragment = "Jelly",
		baseStats = { hp = 20, atk = 15, spd = 42 },
		traitPool = { "sweet", "sticky", "frozen" },
		visual = {
			{ shape = "Ball", size = Vector3.new(0.7, 1.6, 0.7), offset = CFrame.new(-0.4, 0, 0), color = Color3.fromRGB(180, 50, 200), material = Enum.Material.Glass },
			{ shape = "Ball", size = Vector3.new(0.7, 1.6, 0.7), offset = CFrame.new(0.4, 0, 0), color = Color3.fromRGB(180, 50, 200), material = Enum.Material.Glass },
		},
	},

	-- TOPPINGS (small all-around)
	cheese_topping = {
		id = "cheese_topping",
		slot = "Topping",
		displayName = "Cheese Topping",
		nameFragment = "Cheese",
		baseStats = { hp = 12, atk = 12, spd = 12 },
		traitPool = { "sticky", "greasy" },
		visual = {
			{ shape = "Wedge", size = Vector3.new(1.0, 0.4, 1.0), offset = CFrame.new(0, 0, 0), color = Color3.fromRGB(255, 210, 40), material = Enum.Material.SmoothPlastic },
			{ shape = "Block", size = Vector3.new(0.2, 0.2, 0.2), offset = CFrame.new(0.2, 0.1, 0.2), color = Color3.fromRGB(240, 190, 30), material = Enum.Material.SmoothPlastic },
		},
	},
	chili_topping = {
		id = "chili_topping",
		slot = "Topping",
		displayName = "Chili Topping",
		nameFragment = "Chili",
		baseStats = { hp = 8, atk = 16, spd = 10 },
		traitPool = { "spicy", "frozen" },
		visual = {
			{ shape = "Cylinder", size = Vector3.new(0.3, 0.9, 0.3), offset = CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(15)), color = Color3.fromRGB(200, 20, 20), material = Enum.Material.SmoothPlastic },
			{ shape = "Ball", size = Vector3.new(0.15, 0.15, 0.15), offset = CFrame.new(0, 0.5, 0), color = Color3.fromRGB(40, 150, 30), material = Enum.Material.Grass },
		},
	},
	ice_cream_topping = {
		id = "ice_cream_topping",
		slot = "Topping",
		displayName = "Ice Cream Topping",
		nameFragment = "Sundae",
		baseStats = { hp = 10, atk = 10, spd = 14 },
		traitPool = { "frozen", "sweet", "sticky" },
		visual = {
			{ shape = "Ball", size = Vector3.new(0.9, 0.9, 0.9), offset = CFrame.new(0, 0.3, 0), color = Color3.fromRGB(255, 220, 220), material = Enum.Material.SmoothPlastic },
			{ shape = "Cylinder", size = Vector3.new(0.6, 0.8, 0.6), offset = CFrame.new(0, -0.3, 0), color = Color3.fromRGB(200, 160, 80), material = Enum.Material.SmoothPlastic },
			{ shape = "Cylinder", size = Vector3.new(0.08, 0.6, 0.08), offset = CFrame.new(0.1, 0.8, 0), color = Color3.fromRGB(255, 50, 50), material = Enum.Material.SmoothPlastic },
		},
	},
}

return BodyPartDefinitions
