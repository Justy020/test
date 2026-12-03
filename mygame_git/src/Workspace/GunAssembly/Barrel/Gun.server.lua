-- GunController (Script внутри Barrel)
print("🟢 [GUN] Скрипт пушки успешно загружен!")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage     = game:GetService("ServerStorage")
local Players           = game:GetService("Players")
local TweenService      = game:GetService("TweenService")
local rng               = Random.new()

local gunState = "Empty" -- Empty, Loaded, Ready, Fired

-- ==========================================
-- 1. ИВЕНТЫ
-- ==========================================

local events = ReplicatedStorage:FindFirstChild("Events")
if not events then
	events        = Instance.new("Folder")
	events.Name   = "Events"
	events.Parent = ReplicatedStorage
end

for _, name in ipairs({"LoadShellEvent", "PickUpItem", "MoveItem", "PutDownItem"}) do
	if not events:FindFirstChild(name) then
		local ev = Instance.new("RemoteEvent")
		ev.Name, ev.Parent = name, events
	end
end

local loadEvent   = events:FindFirstChild("LoadShellEvent")
local pickUpEvent = events:FindFirstChild("PickUpItem")

-- ==========================================
-- 2. ДЕТАЛИ (без дублирования)
-- ==========================================

local barrel   = script.Parent
local gunModel = barrel.Parent  -- GunAssembly

local loadZone    = gunModel:FindFirstChild("LoadZone",    true)
local breechBlock = gunModel:FindFirstChild("BreechBlock", true)
local muzzle      = gunModel:FindFirstChild("Muzzle", true) or barrel:FindFirstChild("Muzzle")
local breech      = gunModel:FindFirstChild("Breech", true) or barrel:FindFirstChild("Breech")
local fireClick   = gunModel:FindFirstChild("FireClick", true) or barrel:FindFirstChild("ClickDetector")

local rammer    = gunModel:FindFirstChild("TriggerLevel", true) or gunModel:FindFirstChild("Rammer", true)
local prismatic = rammer and rammer:FindFirstChildOfClass("PrismaticConstraint")
local rammerPart = rammer
if rammer and rammer:IsA("Model") then
	rammerPart = rammer:FindFirstChildWhichIsA("BasePart")
end
local rammerClick = gunModel:FindFirstChild("click", true)

local casingTemplate = ServerStorage:FindFirstChild("AP_Casing")

-- ==========================================
-- 3. ЗВУКИ
-- ==========================================

local soundsFolder   = gunModel:FindFirstChild("sounds") or barrel:FindFirstChild("sounds")
local sndLoadShell   = soundsFolder and soundsFolder:FindFirstChild("loadshell")
local sndRammerOpen  = soundsFolder and soundsFolder:FindFirstChild("rammerOpen")
local sndRammerBack  = soundsFolder and soundsFolder:FindFirstChild("rammerBack")
local sndRammerGo    = soundsFolder and soundsFolder:FindFirstChild("rammerGo(0.01)")
local sndReload      = soundsFolder and soundsFolder:FindFirstChild("reload")
local sndShootInside = soundsFolder and soundsFolder:FindFirstChild("shootInside")
local sndSteam       = soundsFolder and soundsFolder:FindFirstChild("steam")
local shootSound     = barrel:FindFirstChild("shoot")
	or gunModel:FindFirstChild("shoot", true)
	or (soundsFolder and soundsFolder:FindFirstChild("shoot"))

-- ==========================================
-- 4. БАЛЛИСТИКА (BindableFunction из ProjectileManager)
-- ==========================================

local spawnShellBF = ServerStorage:WaitForChild("SpawnTankShell", 10)
if not spawnShellBF then
	warn("⚠️ [GUN] SpawnTankShell не найден — ProjectileManager не загрузился?")
end

-- ==========================================
-- 5. ЗАТВОР
-- ==========================================

local originalBreechSize   = breechBlock and breechBlock.Size
local originalBreechCFrame = breechBlock and breechBlock.CFrame

local function openBreech()
	if not breechBlock then return end
	if sndRammerOpen then sndRammerOpen:Play() end
	-- Анимация открытия (сжимаем по Y)
	local openSize = Vector3.new(originalBreechSize.X, originalBreechSize.Y * 0.1, originalBreechSize.Z)
	TweenService:Create(breechBlock, TweenInfo.new(0.15, Enum.EasingStyle.Quad), {Size = openSize}):Play()
	task.delay(0.1, function() if sndRammerBack then sndRammerBack:Play() end end)
end

local function closeBreech()
	if not breechBlock then return end
	TweenService:Create(breechBlock, TweenInfo.new(0.15, Enum.EasingStyle.Quad), {Size = originalBreechSize}):Play()
end

-- ==========================================
-- 6. ЗАГРУЗКА СНАРЯДА (кнопка F через CarrySystem)
-- ==========================================

loadEvent.OnServerEvent:Connect(function(player, targetGun, shellModel, targetZone)
	if not targetGun or targetGun ~= gunModel then return end
	if gunState ~= "Empty" and gunState ~= "Fired" then return end
	if not loadZone then return end

	local char = player.Character
	if not char or not char:FindFirstChild("HumanoidRootPart") then return end
	if (char.HumanoidRootPart.Position - loadZone.Position).Magnitude > 15 then return end

	local primaryPart = shellModel.PrimaryPart or shellModel:FindFirstChildWhichIsA("BasePart")
	if not primaryPart then return end

	-- Якорим и склеиваем все части снаряда
	if shellModel:IsA("Model") then
		shellModel.PrimaryPart = primaryPart
		for _, part in ipairs(shellModel:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Anchored   = true
				part.CanCollide = false
				part.Massless   = true
				if part ~= primaryPart then
					for _, c in ipairs(part:GetChildren()) do
						if c:IsA("WeldConstraint") then c:Destroy() end
					end
					local w = Instance.new("WeldConstraint")
					w.Part0, w.Part1, w.Parent = primaryPart, part, primaryPart
				end
			end
		end
	else
		shellModel.Anchored   = true
		shellModel.CanCollide = false
		shellModel.Massless   = true
	end

	shellModel:PivotTo(loadZone.CFrame * CFrame.Angles(0, math.rad(90), 0))
	gunState = "Loaded"
	if sndLoadShell then sndLoadShell:Play() end
	print("✅ [GUN SERVER] Снаряд уложен.")

	task.wait(0.5)

	-- Анимация досылания
	local targetCF     = loadZone.CFrame * CFrame.new(0, 0, -2) * CFrame.Angles(0, math.rad(90), 0)
	local cframeValue  = Instance.new("CFrameValue")
	cframeValue.Value  = shellModel:GetPivot()
	local conn = cframeValue:GetPropertyChangedSignal("Value"):Connect(function()
		if shellModel and shellModel.Parent then
			shellModel:PivotTo(cframeValue.Value)
		end
	end)
	local tween = TweenService:Create(cframeValue, TweenInfo.new(0.4, Enum.EasingStyle.Linear), {Value = targetCF})
	tween:Play()
	tween.Completed:Wait()
	conn:Disconnect()
	cframeValue:Destroy()

	closeBreech()

	task.delay(0.2, function()
		if sndReload then sndReload:Play() end
		if shellModel and shellModel.Parent then shellModel:Destroy() end
		gunState = "Ready"
		print("✅ [GUN SERVER] Готово к выстрелу.")
	end)
end)

-- ==========================================
-- 7. ВЫСТРЕЛ
-- ==========================================

if fireClick then
	fireClick.MouseClick:Connect(function(player)
		if gunState ~= "Ready" then
			gunState = "Empty"
			return
		end

		print("💥 [GUN_FIRE] Залп!")
		gunState = "Fired"

		if shootSound    then shootSound:Play()    end
		if sndShootInside then sndShootInside:Play() end

		if spawnShellBF and muzzle and breech then
			-- task.spawn чтобы Invoke не блокировал этот поток
			task.spawn(function()
				spawnShellBF:Invoke(muzzle.WorldPosition, breech.WorldCFrame.RightVector, 65, "AP")
			end)
		end

		openBreech()

		-- ══ ЭФФЕКТЫ ВЫСТРЕЛА ══
		if muzzle then
			task.spawn(function()
				local Debris = game:GetService("Debris")

				-- 1. Световой импульс (PointLight)
				local light = Instance.new("PointLight")
				light.Brightness = 5
				light.Range       = math.random(15, 30)
				light.Color       = Color3.fromRGB(255, 200, 80)
				light.Parent      = muzzle
				Debris:AddItem(light, 0.07)

				-- 2. Дульная вспышка (BillboardGui)
				local bb = Instance.new("BillboardGui")
				bb.Size            = UDim2.new(0, 0, 0, 0)
				bb.StudsOffset     = Vector3.new(0, 0, 0)
				bb.AlwaysOnTop     = false
				bb.LightInfluence  = 0
				bb.Parent          = muzzle

				local img = Instance.new("ImageLabel")
				img.Size                   = UDim2.new(1, 0, 1, 0)
				img.BackgroundTransparency = 1
				img.Image                  = "rbxassetid://1642018183"
				img.ImageColor3            = Color3.fromRGB(255, 210, 100)
				img.Rotation               = math.random(0, 360)
				img.Parent                 = img and bb

				-- Размер вспышки случайный (5–10 studs)
				local flashSize = math.random(5, 10)
				bb.Size = UDim2.new(0, flashSize * 10, 0, flashSize * 10)

				Debris:AddItem(bb, 0.07)

				-- 3. Дым из ствола — используем готовые SmokeEffect1/SmokeEffect2 в Muzzle
				local smoke1 = muzzle:FindFirstChild("SmokeEffect1")
				local smoke2 = muzzle:FindFirstChild("SmokeEffect2")
				if smoke1 then smoke1:Emit(smoke1.Rate > 0 and math.ceil(smoke1.Rate * 0.3) or 20) end
				if smoke2 then smoke2:Emit(smoke2.Rate > 0 and math.ceil(smoke2.Rate * 0.3) or 20) end

				-- 4. Трассер (Beam между двумя Attachment на снаряде)
				-- Рисуем короткий луч по направлению выстрела
				if breech then
					local dir      = breech.WorldCFrame.RightVector
					local startPos = muzzle.WorldPosition
					local endPos   = startPos + dir * math.random(15, 25)

					local a0 = Instance.new("Attachment")
					local a1 = Instance.new("Attachment")
					a0.WorldPosition = startPos
					a1.WorldPosition = endPos
					a0.Parent = workspace.Terrain
					a1.Parent = workspace.Terrain

					local beam = Instance.new("Beam")
					beam.Attachment0   = a0
					beam.Attachment1   = a1
					beam.Width0        = 0.3
					beam.Width1        = 0.05
					beam.Color         = ColorSequence.new(Color3.fromRGB(255,240,180))
					beam.LightEmission = 1
					beam.Transparency  = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0),
						NumberSequenceKeypoint.new(1, 1),
					})
					beam.FaceCamera = true
					beam.Parent     = workspace.Terrain

					Debris:AddItem(a0,   0.08)
					Debris:AddItem(a1,   0.08)
					Debris:AddItem(beam, 0.08)
				end
			end)
		end

		-- Тряска для игроков рядом
		local gunShakeEvent = ReplicatedStorage:FindFirstChild("GunShakeEvent")
		if gunShakeEvent then
			local barrelPos = barrel:GetPivot().Position
			for _, p in ipairs(Players:GetPlayers()) do
				local char = p.Character
				if char and char:FindFirstChild("HumanoidRootPart") then
					if (char.HumanoidRootPart.Position - barrelPos).Magnitude < 15 then
						gunShakeEvent:FireClient(p, 0.8, 0.25)
					end
				end
			end
		end

		-- Спавн гильзы
		if casingTemplate then
			task.delay(0.2, function()
				local casing  = casingTemplate:Clone()
				casing.Name   = "SpentCasing"
				casing.Parent = workspace

				local mainPart = casing
				if casing:IsA("Model") then
					mainPart = casing.PrimaryPart or casing:FindFirstChildWhichIsA("BasePart")
					if mainPart then
						casing.PrimaryPart = mainPart
						for _, p in ipairs(casing:GetDescendants()) do
							if p:IsA("BasePart") and p ~= mainPart then
								for _, c in ipairs(p:GetChildren()) do
									if c:IsA("WeldConstraint") then c:Destroy() end
								end
								local w = Instance.new("WeldConstraint")
								w.Part0, w.Part1, w.Parent = mainPart, p, mainPart
							end
						end
					end
				end

				-- Физика на сервере
				local function initPart(p)
					p.Anchored    = false
					p:SetNetworkOwner(nil)
					p.CanCollide  = true
					p.Massless    = false
					p.CanQuery    = true
				end
				if casing:IsA("BasePart") then initPart(casing) end
				for _, p in ipairs(casing:GetDescendants()) do
					if p:IsA("BasePart") then initPart(p) end
				end

				local spawnCF = breech
					and (breech.WorldCFrame + breech.WorldCFrame.RightVector * 0.5)
					or loadZone.CFrame
				if casing:IsA("Model") then casing:PivotTo(spawnCF) else casing.CFrame = spawnCF end

				local fwd = breech and breech.WorldCFrame.RightVector or Vector3.new(1,0,0)
				local fwdH = Vector3.new(fwd.X, 0, fwd.Z).Unit
				local vel  = (-fwdH * rng:NextInteger(15,25)) + (Vector3.new(0,1,0) * rng:NextInteger(8,15))

				if mainPart then
					mainPart.AssemblyLinearVelocity  = vel
					mainPart.AssemblyAngularVelocity = Vector3.new(
						rng:NextInteger(5,12), rng:NextInteger(-5,5), rng:NextInteger(5,12)
					)
				end

				casing:SetAttribute("Carriable",  true)
				casing:SetAttribute("Type_Ammo",  "Casing")
			end)
		end
	end)
end

-- ==========================================
-- 8. ПОДБОР ГИЛЬЗЫ — передача NetworkOwnership клиенту
-- ==========================================

if pickUpEvent then
	pickUpEvent.OnServerEvent:Connect(function(player, model)
		if model:GetAttribute("Type_Ammo") ~= "Casing" then return end
		print("✋ [GUN SERVER] Гильза поднята — передаём физику игроку.")
		if model:IsA("BasePart") then model:SetNetworkOwner(player) end
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") then p:SetNetworkOwner(player) end
		end
	end)
end
