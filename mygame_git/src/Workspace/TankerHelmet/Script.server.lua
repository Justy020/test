-- ClothingItemScript.lua
-- Скрипт для предмета в Workspace, который можно поднять и надеть

local RS = game:GetService("ReplicatedStorage")
local model = script.Parent

-- 🔥 УКАЖИ ЗДЕСЬ ИМЯ ТАКОЕ ЖЕ, КАК В REPLICATEDSTORAGE
-- (Это то, что реально наденется на игрока)
local TEMPLATE_NAME = "TankerHelmet" -- Имя шаблона из ReplicatedStorage!

task.wait(0.1)

-- 1. Настраиваем PrimaryPart (чтобы предмет не разваливался при поднятии)
local primary = model.PrimaryPart
if not primary then
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			primary = p
			model.PrimaryPart = p
			break
		end
	end
end

if primary then
	primary.Anchored = true
	-- Привариваем остальные детали к PrimaryPart
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and part ~= primary then
			part.Anchored = false
			part.CanCollide = false

			local hasWeld = false
			for _, c in ipairs(part:GetChildren()) do
				if c:IsA("WeldConstraint") then hasWeld = true ; break end
			end
			if not hasWeld then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = primary
				weld.Part1 = part
				weld.Parent = part
			end
		end
	end
end

-- 2. Выставляем атрибуты для CarrySystem
model:SetAttribute("Carriable", true)      -- Можно поднять
model:SetAttribute("Activatable", true)    -- Можно нажать C
model:SetAttribute("ActivateType", "clothing") -- Тип действия (одежда)
model:SetAttribute("TemplateName", TEMPLATE_NAME) -- Какой шаблон надевать

print("[Предмет] " .. model.Name .. " готов к поднятию! Шаблон: " .. TEMPLATE_NAME)