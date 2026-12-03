-- ClothingItemScript.lua
-- Script — вставить ВНУТРЬ модели предмета одежды

local RS = game:GetService("ReplicatedStorage")
local model = script.Parent

local TEMPLATE_NAME = script:GetAttribute("TemplateName") or model.Name

task.wait(0.1)

-- 1. PRIMARYPART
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

if not primary then
	warn("[ClothingItem] Нет ни одного BasePart в модели!")
	return
end

primary.Anchored = true

-- 2. WELD всех деталей к PrimaryPart
for _, part in ipairs(model:GetDescendants()) do
	if part:IsA("BasePart") and part ~= primary then
		part.Anchored   = false
		part.CanCollide = false

		local hasWeld = false
		for _, c in ipairs(part:GetChildren()) do
			if c:IsA("WeldConstraint") then hasWeld = true ; break end
		end

		if not hasWeld then
			local weld  = Instance.new("WeldConstraint")
			weld.Part0  = primary
			weld.Part1  = part
			weld.Parent = part
		end
	end
end

-- 🔥 БЛОК ПОКРАСКИ ПОЛНОСТЬЮ УДАЛЕН
-- Теперь цвет остается таким, каким ты его сделал в модели!

-- 3. АТРИБУТЫ ДЛЯ CARRYSYSTEM
model:SetAttribute("Carriable",    true)
model:SetAttribute("Activatable",  true)
model:SetAttribute("ActivateType", "clothing")
model:SetAttribute("TemplateName", TEMPLATE_NAME)

print("[ClothingItem] " .. model.Name .. " готов.")