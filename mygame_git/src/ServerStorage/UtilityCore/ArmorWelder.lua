--[[
	ArmorWelder
	Система сварки брони к базовым частям
]]

local ArmorWelder = {}

function ArmorWelder.weldToParentBase(newUnion, basePartName, neighborParent)
	if not newUnion or not newUnion.Parent then return end

	-- Снимаем якорь
	newUnion.Anchored = false

	-- Зачистка старых велдов в Union
	for _, child in ipairs(newUnion:GetChildren()) do
		if child:IsA("WeldConstraint") or child:IsA("Weld") or child.Name:lower():find("weld") then
			child:Destroy()
		end
	end

	-- Чистим базу-родителя от старых связей
	if neighborParent then
		for _, oldWeld in ipairs(neighborParent:GetDescendants()) do
			if (oldWeld:IsA("WeldConstraint") or oldWeld:IsA("Weld")) and 
				(oldWeld.Part0 == newUnion or oldWeld.Part1 == newUnion or oldWeld.Name:find(newUnion.Name)) then
				oldWeld:Destroy()
			end
		end
	end

	-- 1. Ищем базу в текущей папке
	local targetBase = basePartName and neighborParent:FindFirstChild(basePartName)

	-- 2. Если не нашли - ищем рекурсивно
	if not targetBase and basePartName then
		local mainTankModel = neighborParent.Parent
		if mainTankModel then
			targetBase = mainTankModel:FindFirstChild(basePartName, true)
		end
	end

	-- 3. Привариваем к найденной базе
	if targetBase and targetBase:IsA("BasePart") then
		local oldDuplicate = targetBase:FindFirstChild("Weld_" .. newUnion.Name)
		if oldDuplicate then oldDuplicate:Destroy() end

		local newWeld = Instance.new("WeldConstraint")
		newWeld.Name = "Weld_" .. newUnion.Name
		newWeld.Part0 = targetBase
		newWeld.Part1 = newUnion
		newWeld.Parent = targetBase

		newUnion:SetAttribute("MyPhysicalBaseName", basePartName)
		newUnion.Anchored = false
	else
		-- 4. Аварийный режим: приварка к Chassis_Root
		local mainTankModel = neighborParent.Parent
		local hardBackupBase = mainTankModel and (mainTankModel:FindFirstChild("Chassis_Root", true) or mainTankModel:FindFirstChild("Turret_Base", true))

		if hardBackupBase then
			local oldDuplicate = hardBackupBase:FindFirstChild("Weld_HardBackup_" .. newUnion.Name) or hardBackupBase:FindFirstChild("Weld_" .. newUnion.Name)
			if oldDuplicate then oldDuplicate:Destroy() end

			local newWeld = Instance.new("WeldConstraint")
			newWeld.Name = "Weld_HardBackup_" .. newUnion.Name
			newWeld.Part0 = hardBackupBase
			newWeld.Part1 = newUnion
			newWeld.Parent = hardBackupBase

			newUnion:SetAttribute("MyPhysicalBaseName", hardBackupBase.Name)
			newUnion.Anchored = false
		else
			newUnion.Anchored = false
		end
	end
end

return ArmorWelder
