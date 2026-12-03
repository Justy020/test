-- ClothingService.lua
-- ModuleScript — ServerStorage

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ClothingService = {}

-- Маппинг папок в шаблоне одежды к частям тела R6
local FOLDER_TO_BODY = {
	Head          = "Head",        -- 🔥 Для шлемофонов и очков
	Main          = "Torso",
	RightShoulder = "Right Arm",
	LeftShoulder  = "Left Arm",
	RightLeg      = "Right Leg",
	LeftLeg       = "Left Leg",
}

-- Базовые позиции частей R6 в T-pose (нужны, чтобы вычислить смещение одежды)
local BODY_ORIGIN = {
	Torso         = CFrame.new(0, 3, 0),
	["Right Arm"] = CFrame.new(1.5, 3, 0),
	["Left Arm"]  = CFrame.new(-1.5, 3, 0),
	["Right Leg"] = CFrame.new(0.5, 1, 0),
	["Left Leg"]  = CFrame.new(-0.5, 1, 0),
}

function ClothingService.Wear(character, templateName, color)
	local template = ReplicatedStorage:FindFirstChild(templateName)
	if not template then
		-- Если одежда лежит в папке Items/Clothes
		local items = ReplicatedStorage:FindFirstChild("Items")
		local clothes = items and items:FindFirstChild("Clothes")
		if clothes then template = clothes:FindFirstChild(templateName) end
	end

	if not template then
		warn("[Clothing] Шаблон не найден:", templateName)
		return
	end

	-- Удаляем старую надетую одежду, если есть
	local existing = character:FindFirstChild(templateName .. "_worn")
	if existing then existing:Destroy() end

	local clothing = template:Clone()
	clothing.Name = templateName .. "_worn"

	-- Проходим по папкам (Main, RightShoulder и т.д.)
	for folderName, bodyPartName in pairs(FOLDER_TO_BODY) do
		local folder = clothing:FindFirstChild(folderName)
		local bodyPart = character:FindFirstChild(bodyPartName)

		if folder and bodyPart then
			local templateBodyCF = BODY_ORIGIN[bodyPartName]

			-- Привариваем каждую деталь одежды из этой папки к части тела
			for _, part in ipairs(folder:GetDescendants()) do
				if part:IsA("BasePart") then
					-- Настраиваем физику (чтобы не мешала)
					part.Anchored = false
					part.CanCollide = false
					part.Massless = true

					-- Красим (кроме молний, если есть)
					if color and part.Name ~= "ZipperNoColorChange" then
						part.Color = color
					end

					-- 🔥 МАТЕМАТИКА СМЕЩЕНИЯ: 
					-- Считаем, как деталь расположена относительно тела в шаблоне,
					-- и переносим это на реальное тело игрока.
					local offsetCF = templateBodyCF:ToObjectSpace(part.CFrame)
					part.CFrame = bodyPart.CFrame * offsetCF

					-- 🔥 ПРИВАРИВАЕМ ЧЕРЕЗ WELDCONSTRAINT (не ломает анимации)
					local weld = Instance.new("WeldConstraint")
					weld.Part0 = bodyPart
					weld.Part1 = part
					weld.Parent = part
				end
			end
		end
	end

	clothing.Parent = character
	print("[Clothing] Надета одежда:", templateName)
	return clothing
end

function ClothingService.Remove(character, templateName)
	local worn = character:FindFirstChild(templateName .. "_worn")
	if worn then
		worn:Destroy()
		print("[Clothing] Снята одежда:", templateName)
	end
end

return ClothingService