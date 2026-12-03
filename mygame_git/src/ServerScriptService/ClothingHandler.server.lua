-- ClothingHandler
-- Script — ServerScriptService

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local events = ReplicatedStorage:WaitForChild("Events", 10)
if not events then return end

local evWearClothing = events:WaitForChild("WearClothing")
local evRemoveClothing = events:WaitForChild("RemoveClothing")

-- 🔥 ДОБАВИЛИ HEAD ДЛЯ ШЛЕМА
local FOLDER_TO_BODY = {
	Main          = "Torso",
	Head          = "Head",       -- Шлемофон и очки
	RightShoulder = "Right Arm",
	LeftShoulder  = "Left Arm",
	RightLeg      = "Right Leg",
	LeftLeg       = "Left Leg",
}

evWearClothing.OnServerEvent:Connect(function(player, templateName)
	local char = player.Character
	if not char then return end

	local torso = char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
	if not torso then return end

	-- Ищем шаблон
	local template = ReplicatedStorage:FindFirstChild(templateName)
	if not template then
		local items = ReplicatedStorage:FindFirstChild("Items")
		local clothes = items and items:FindFirstChild("Clothes")
		if clothes then template = clothes:FindFirstChild(templateName) end
	end
	if not template then return end

	local existing = char:FindFirstChild(templateName .. "_worn")
	if existing then existing:Destroy() end

	local clothing = template:Clone()
	clothing.Name = templateName .. "_worn"

	-- 1. Ищем PrimaryPart
	if not clothing.PrimaryPart then
		local priority = {"Main", "Head", "LeftLeg", "RightLeg", "LeftShoulder", "RightShoulder"}
		for _, fn in ipairs(priority) do
			local f = clothing:FindFirstChild(fn)
			if f then
				local p = f:FindFirstChildWhichIsA("BasePart", true)
				if p then clothing.PrimaryPart = p ; break end
			end
		end
	end

	-- 2. Выравниваем всю модель по нужной части тела
	local pivotTarget = torso
	if clothing.PrimaryPart then
		for folderName, bodyPartName in pairs(FOLDER_TO_BODY) do
			local folder = clothing:FindFirstChild(folderName)
			if folder and folder:IsAncestorOf(clothing.PrimaryPart) then
				pivotTarget = char:FindFirstChild(bodyPartName) or torso
				break
			end
		end
		clothing:PivotTo(pivotTarget.CFrame)
	end

	-- 3. Смещения для ног (например, для ботинок)
	local legYOffset = -0.9
	if template:GetAttribute("LegYOffset") ~= nil then
		legYOffset = template:GetAttribute("LegYOffset")
	elseif templateName ~= "ClassicBoots" then
		legYOffset = 0.1
	end

	local FOLDER_Y_OFFSET = {
		RightLeg = legYOffset,
		LeftLeg  = legYOffset,
	}

	-- 🔥 4. СТАВИМ В T-POSE (как в старом рабочем коде)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local prevWalkSpeed = hum and hum.WalkSpeed or 16
	local prevJumpPower = hum and hum.JumpPower or 50
	if hum then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
	end

	task.wait(0.15)

	for _, motor in ipairs(char:GetDescendants()) do
		if motor:IsA("Motor6D") then
			motor.Transform = CFrame.new()
		end
	end

	task.wait(0.05)

	-- 5. Велдим детали к частям тела
	for folderName, bodyPartName in pairs(FOLDER_TO_BODY) do
		local folder = clothing:FindFirstChild(folderName)
		if not folder then continue end
		local bodyPart = char:FindFirstChild(bodyPartName)
		if not bodyPart then continue end

		local yOffset = FOLDER_Y_OFFSET[folderName] or 0
		for _, part in ipairs(folder:GetDescendants()) do
			if not part:IsA("BasePart") then continue end

			part.Anchored   = false
			part.CanCollide = false
			part.Massless   = true

			if yOffset ~= 0 then
				part.CFrame = part.CFrame + Vector3.new(0, yOffset, 0)
			end

			local weld = Instance.new("WeldConstraint")
			weld.Part0  = bodyPart
			weld.Part1  = part
			weld.Parent = part
		end
	end

	clothing.Parent = char

	-- 6. Возвращаем движение
	task.delay(0.1, function()
		if hum and hum.Parent then
			hum.WalkSpeed = prevWalkSpeed
			hum.JumpPower = prevJumpPower
		end
	end)

	print("[Clothing] Надета одежда:", templateName)
end)

evRemoveClothing.OnServerEvent:Connect(function(player, templateName)
	local char = player.Character
	if not char then return end
	local worn = char:FindFirstChild(templateName .. "_worn")
	if worn then worn:Destroy() end
end)