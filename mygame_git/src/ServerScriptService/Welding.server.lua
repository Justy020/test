print("🔗 [WELD_INIT] Оптимизированный маркировщик брони запущен!")

-- Константы для оптимизации
local ARMOR_PARTS = {"Gun_Pivot", "Chassis_Root", "Turret_Base", "Front_Base"}

local function setupSingleArmorPart(part)
	if not part:IsA("BasePart") or not part:GetAttribute("Thickness") then return end
	if part:GetAttribute("MyPhysicalBaseName") then return end

	local folder = part.Parent
	if not folder then return end

	-- Оптимизация: ищем опорные элементы с помощью кеша
	local realPhysicalBase
	for _, baseName in ipairs(ARMOR_PARTS) do
		realPhysicalBase = folder:FindFirstChild(baseName)
		if realPhysicalBase and realPhysicalBase ~= part then
			break
		end
	end

	-- Если нашли монументальный фундамент — привязываем плиту
	if realPhysicalBase then
		part:SetAttribute("MyPhysicalBaseName", realPhysicalBase.Name)
		return
	end

	-- Предохранитель: ищем любую деталь со сваркой (кроме ствола)
	for _, weld in ipairs(part:GetChildren()) do
		if weld:IsA("WeldConstraint") or weld:IsA("Weld") then
			local physicalBase = (weld.Part0 == part) and weld.Part1 or weld.Part0
			if physicalBase and physicalBase ~= part and not physicalBase.Name:lower():find("barrel") then
				part:SetAttribute("MyPhysicalBaseName", physicalBase.Name)
				return
			end
		end
	end
end

-- Оптимизированный сканер карты со старта
for _, descendant in ipairs(workspace:GetDescendants()) do
	if descendant:IsA("BasePart") and descendant:GetAttribute("Thickness") then
		setupSingleArmorPart(descendant)
	end
end

-- Караулим новые спавны (оптимизация: проверяем только BasePart)
workspace.DescendantAdded:Connect(function(descendant)
	if descendant:IsA("BasePart") then
		task.wait(0.2)
		setupSingleArmorPart(descendant)
	end
end)
