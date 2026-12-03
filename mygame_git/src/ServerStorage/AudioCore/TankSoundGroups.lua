--[[
	AudioCore/TankSoundGroups.lua
	Создаёт Interior/Exterior SoundGroup для каждого танка
]]

local SoundService = game:GetService("SoundService")
local HttpService = game:GetService("HttpService")

local TankSoundGroups = {}

-- Создание SoundGroup для одного танка
local function setupTankSoundGroups(tankModel)
	if not tankModel:IsA("Model") then return end
	if not tankModel:FindFirstChild("Turret_Section") then return end

	-- Создаём УНИКАЛЬНЫЙ ID для танка (используем GUID)
	local uniqueID = tankModel:GetAttribute("TankSoundID")
	if not uniqueID then
		uniqueID = HttpService:GenerateGUID(false) -- Генерируем уникальный ID
		tankModel:SetAttribute("TankSoundID", uniqueID)
	end

	-- Interior: гильзы, шаги, механизмы, ambient
	local interiorGroup = Instance.new("SoundGroup")
	interiorGroup.Name = "TankInterior_" .. uniqueID
	interiorGroup.Volume = 1.0
	interiorGroup.Parent = SoundService

	local interiorEQ = Instance.new("EqualizerSoundEffect")
	interiorEQ.Name = "WallEffect"
	interiorEQ.HighGain = 0
	interiorEQ.MidGain = 0
	interiorEQ.LowGain = 0
	interiorEQ.Parent = interiorGroup

	-- Exterior: выстрелы, двигатель
	local exteriorGroup = Instance.new("SoundGroup")
	exteriorGroup.Name = "TankExterior_" .. uniqueID
	exteriorGroup.Volume = 1.0
	exteriorGroup.Parent = SoundService

	local exteriorEQ = Instance.new("EqualizerSoundEffect")
	exteriorEQ.Name = "WallEffect"
	exteriorEQ.HighGain = 0
	exteriorEQ.MidGain = 0
	exteriorEQ.LowGain = 0
	exteriorEQ.Parent = exteriorGroup

	-- Назначаем существующие звуки
	for _, desc in ipairs(tankModel:GetDescendants()) do
		if desc:IsA("Sound") then
			if desc.Name:find("[Ss]hoot") or desc.Name == "Engine" or desc.Name:find("[Ee]ngine") then
				-- Shoot и Engine → EXTERIOR (слышно снаружи, глушится внутри)
				desc.SoundGroup = exteriorGroup
			else
				-- TankAmbient, гильзы, механизмы → INTERIOR (слышно внутри, глушится снаружи)
				desc.SoundGroup = interiorGroup
			end
		end
	end

	-- Назначаем новые звуки автоматически
	tankModel.DescendantAdded:Connect(function(desc)
		if desc:IsA("Sound") then
			task.wait(0.05)

			-- Пропускаем если уже назначено
			if desc.SoundGroup == interiorGroup or desc.SoundGroup == exteriorGroup then
				return
			end

			if desc.Name:find("[Ss]hoot") or desc.Name == "Engine" or desc.Name:find("[Ee]ngine") then
				desc.SoundGroup = exteriorGroup
			else
				desc.SoundGroup = interiorGroup
			end
		end
	end)

	print(string.format("✅ [TANK_SOUND_GROUPS] Танк '%s' настроен (ID: %s)", tankModel.Name, uniqueID))
end

function TankSoundGroups.Initialize()
	-- Обрабатываем существующие танки
	for _, model in ipairs(workspace:GetChildren()) do
		setupTankSoundGroups(model)
	end

	-- Отслеживаем новые танки
	workspace.ChildAdded:Connect(function(child)
		task.wait(0.1)
		setupTankSoundGroups(child)
	end)

	print("✅ [TANK_SOUND_GROUPS] Система инициализирована")
end

return TankSoundGroups
