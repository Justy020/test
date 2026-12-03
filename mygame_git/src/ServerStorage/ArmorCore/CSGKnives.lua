--[[
	CSGKnives
	Создаёт ножи для CSG операций и выполняет SubtractAsync
]]

local CSGKnives = {}

-- Константы
local BALL_KNIFE_SIZE = 0.9
local CYLINDER_KNIFE_LENGTH = 3.5

-- Создаёт ножи для пробития (шар + цилиндр)
function CSGKnives.createPenetrationKnives(position, bulletDirection)
	local knives = {}

	-- СФЕРА
	local ballKnife = Instance.new("Part")
	ballKnife.Shape = Enum.PartType.Ball
	ballKnife.Size = Vector3.new(BALL_KNIFE_SIZE, BALL_KNIFE_SIZE, BALL_KNIFE_SIZE)
	ballKnife.Position = position - (bulletDirection * 0.2)
	ballKnife.Anchored = false
	ballKnife.CanCollide = false
	ballKnife.CanQuery = false
	ballKnife.Transparency = 1
	ballKnife.Color = Color3.fromRGB(255, 0, 0)
	ballKnife.Parent = workspace
	table.insert(knives, ballKnife)

	-- ЦИЛИHДР
	local cylinderKnife = Instance.new("Part")
	cylinderKnife.Shape = Enum.PartType.Cylinder
	cylinderKnife.Size = Vector3.new(CYLINDER_KNIFE_LENGTH, 0.4, 0.4)

	-- Ориентация: ось X = направление снаряда
	local rightVector = bulletDirection.Unit
	local upVector = Vector3.new(0, 1, 0)
	if math.abs(rightVector:Dot(upVector)) > 0.99 then
		upVector = Vector3.new(1, 0, 0)
	end
	local backVector = rightVector:Cross(upVector).Unit
	local finalUpVector = backVector:Cross(rightVector).Unit

	cylinderKnife.CFrame = CFrame.fromMatrix(position, rightVector, finalUpVector)
	cylinderKnife.Anchored = false
	cylinderKnife.CanCollide = false
	cylinderKnife.CanQuery = false
	cylinderKnife.Transparency = 1
	cylinderKnife.Color = Color3.fromRGB(255, 0, 0)
	cylinderKnife.Parent = workspace
	table.insert(knives, cylinderKnife)

	return knives
end

-- Создаёт нож для вмятины
function CSGKnives.createDentKnife(position, bulletDirection, angleDeg, thickness, armorPart)
	local knife = Instance.new("Part")

	if angleDeg > 30 then
		-- Цилиндрическая вмятина под углом
		knife.Shape = Enum.PartType.Cylinder
		knife.Size = Vector3.new(0.13, 0.23, 0.23)
		knife.CFrame = CFrame.lookAt(position, position + armorPart.CFrame.UpVector) * CFrame.Angles(0, math.rad(90), 0)
		knife.Position = position - (armorPart.CFrame.UpVector * 0.04)
	else
		-- Сферическая вмятина
		local safeDentSize = math.clamp((thickness / 280) * 0.7, 0.15, 0.4)
		knife.Shape = Enum.PartType.Ball
		knife.Size = Vector3.new(safeDentSize, safeDentSize, safeDentSize)
		knife.Position = position - (bulletDirection * (safeDentSize * 0.1))
	end

	knife.Anchored = false
	knife.CanCollide = false
	knife.CanQuery = false
	knife.Transparency = 1
	knife.Color = Color3.fromRGB(255, 0, 0)
	knife.Parent = workspace

	return knife
end

-- Создаёт нож для рикошета
function CSGKnives.createRicochetKnife(position, reflectDirection)
	local knife = Instance.new("Part")
	knife.Shape = Enum.PartType.Cylinder
	knife.Size = Vector3.new(1.5, 0.15, 0.15)

	-- Ориентация по направлению отскока
	local rightVector = reflectDirection.Unit
	local upVector = Vector3.new(0, 1, 0)
	if math.abs(rightVector:Dot(upVector)) > 0.99 then
		upVector = Vector3.new(1, 0, 0)
	end
	local backVector = rightVector:Cross(upVector).Unit
	local finalUpVector = backVector:Cross(rightVector).Unit
	knife.CFrame = CFrame.fromMatrix(position + reflectDirection * 0.3, rightVector, finalUpVector)

	knife.Anchored = false
	knife.CanCollide = false
	knife.CanQuery = false
	knife.Transparency = 1
	knife.Color = Color3.fromRGB(255, 0, 0)
	knife.Parent = workspace

	return knife
end

-- Создаёт шарик на конце рикошета
function CSGKnives.createRicochetBall(position, reflectDirection)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(0.25, 0.25, 0.25)
	ball.Position = position + reflectDirection * 0.7
	ball.Anchored = false
	ball.CanCollide = false
	ball.CanQuery = false
	ball.Transparency = 1
	ball.Color = Color3.fromRGB(255, 0, 0)
	ball.Parent = workspace

	return ball
end

-- Создаёт ножи для трещин
function CSGKnives.createCrackKnives(position, count)
	local knives = {}
	local rng = Random.new()

	for i = 1, count do
		local crack = Instance.new("Part")
		crack.Shape = Enum.PartType.Cylinder
		crack.Size = Vector3.new(0.8, 0.03, 0.03)

		local angle = (i / count) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 0.3
		crack.Position = position + offset
		crack.CFrame = CFrame.lookAt(position, position + offset) * CFrame.Angles(0, math.rad(90), 0)
		crack.Anchored = false
		crack.CanCollide = false
		crack.CanQuery = false
		crack.Transparency = 1
		crack.Color = Color3.fromRGB(180, 0, 0)
		crack.Parent = workspace

		table.insert(knives, crack)
	end

	return knives
end

-- Выполняет последовательность CSG операций
function CSGKnives.performCSGSequence(basePart, knives, plateData)
	local activeUnion = basePart

	for _, knife in ipairs(knives) do
		if not activeUnion or not activeUnion.Parent then break end

		local success, newUnion = pcall(function()
			return activeUnion:SubtractAsync({knife})
		end)

		knife:Destroy()

		if success and newUnion then
			-- Применяем метаданные
			newUnion.Name = plateData.Name
			newUnion.Color = plateData.Color
			newUnion.Material = plateData.Material
			newUnion.UsePartColor = true
			newUnion.Transparency = 1
			newUnion.Parent = plateData.Parent
			newUnion.CanCollide = false
			newUnion:SetAttribute("Thickness", plateData.Thickness)
			newUnion:SetAttribute("ArmorType", plateData.ArmorType)
			newUnion.CFrame = basePart.CFrame

			-- Удаляем старый Union
			if activeUnion ~= basePart and activeUnion.Parent then
				activeUnion:Destroy()
			end

			activeUnion = newUnion
		else
			break
		end
	end

	return activeUnion
end

return CSGKnives
