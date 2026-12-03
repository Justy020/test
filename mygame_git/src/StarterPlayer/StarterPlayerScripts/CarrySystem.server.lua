-- CarrySystem (LocalScript)
-- АРХИТЕКТУРА: клиент запрашивает NetworkOwnership предмета → физика
-- движет предмет на клиенте → сервер видит позицию через репликацию физики.
-- Больше нет PivotTo() каждый кадр без ведома сервера.
--
-- CarryUI встроен сюда напрямую (был отдельным файлом — убран).
-- Прицел управляется через CrosshairController (ModuleScript).

local Players           = game:GetService("Players")
local UserInputService  = game:GetService("UserInputService")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrosshairController = require(ReplicatedStorage:WaitForChild("ClientModules"):WaitForChild("CrosshairController"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local MAX_GRAB_DIST  = 20
local HOLD_DIST      = 5
local LERP_SPEED     = 12   -- насколько быстро BodyPosition догоняет цель
local ROTATE_SPEED   = 0.02

-- Состояние захвата
local grabbed      = nil   -- модель или Part
local grabPrimary  = nil   -- BasePart с физикой
local grabDist     = HOLD_DIST
local isStabilized = false
local isSpinMode   = false
local spinCF       = nil   -- зафиксированная ориентация при вращении

-- Физические объекты (крепятся к grabPrimary)
local bodyPos  = nil   -- BodyPosition
local bodyGyro = nil   -- BodyGyro

-- ════════════════════════════════════════════════════════
-- CARRY UI (встроен)
-- ════════════════════════════════════════════════════════

local carryGui = Instance.new("ScreenGui")
carryGui.Name          = "CarryHUD"
carryGui.ResetOnSpawn  = false
carryGui.IgnoreGuiInset = true
carryGui.Parent        = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Size             = UDim2.new(0, 200, 0, 110)
panel.Position         = UDim2.new(1, -220, 1, -140)
panel.BackgroundColor3 = Color3.fromRGB(15, 15, 18)
panel.BackgroundTransparency = 0.3
panel.BorderSizePixel  = 0
panel.Visible          = false
panel.Parent           = carryGui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 6)
local stroke = Instance.new("UIStroke")
stroke.Color, stroke.Thickness, stroke.Transparency = Color3.fromRGB(80,80,80), 1, 0.5
stroke.Parent = panel

local layout = Instance.new("UIListLayout")
layout.Padding, layout.SortOrder = UDim.new(0,4), Enum.SortOrder.LayoutOrder
layout.Parent = panel
local padding = Instance.new("UIPadding")
padding.PaddingLeft, padding.PaddingTop = UDim.new(0,10), UDim.new(0,10)
padding.Parent = panel

local wearRow = nil

local function makeRow(key, desc, order)
	local row = Instance.new("Frame")
	row.Size, row.BackgroundTransparency, row.LayoutOrder = UDim2.new(1,-10,0,16), 1, order
	row.Parent = panel
	local kl = Instance.new("TextLabel")
	kl.Size, kl.BackgroundTransparency = UDim2.new(0,35,1,0), 1
	kl.Text, kl.TextColor3 = key, Color3.fromRGB(255,185,0)
	kl.Font, kl.TextSize, kl.TextXAlignment = Enum.Font.Code, 13, Enum.TextXAlignment.Left
	kl.Parent = row
	local dl = Instance.new("TextLabel")
	dl.Size, dl.Position, dl.BackgroundTransparency = UDim2.new(1,-35,1,0), UDim2.new(0,35,0,0), 1
	dl.Text, dl.TextColor3 = desc, Color3.fromRGB(200,200,200)
	dl.Font, dl.TextSize, dl.TextXAlignment = Enum.Font.GothamMedium, 12, Enum.TextXAlignment.Left
	dl.Parent = row
	return row
end

makeRow("[LMB]", "Бросить",  1)
makeRow("[Z]",   "Выровнять", 2)
makeRow("[X]",   "Крутить",  3)
wearRow = makeRow("[C]", "Надеть", 4)
wearRow.Visible = false

local function showCarryUI(isWearable)
	panel.Visible   = true
	wearRow.Visible = isWearable or false
end

local function hideCarryUI()
	panel.Visible = false
end

-- ════════════════════════════════════════════════════════
-- ВСПОМОГАТЕЛЬНЫЕ
-- ════════════════════════════════════════════════════════

local function isSeated()
	local char = player.Character
	local hum  = char and char:FindFirstChildOfClass("Humanoid")
	return hum and hum.Sit
end

local function screenRaycast()
	local vp  = camera.ViewportSize
	local ray = camera:ViewportPointToRay(vp.X / 2, vp.Y / 2)
	local p   = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	if player.Character then table.insert(ignore, player.Character) end
	if grabbed          then table.insert(ignore, grabbed) end
	p.FilterDescendantsInstances = ignore
	return workspace:Raycast(ray.Origin, ray.Direction * MAX_GRAB_DIST, p)
end

local function checkInteractable(part)
	if not part then return nil, false end
	local cur = part
	while cur and cur ~= workspace do
		if (cur:IsA("Model") or cur:IsA("BasePart")) and cur:GetAttribute("Carriable") then
			return cur, true
		end
		cur = cur.Parent
	end
	return nil, false
end

local function getPrimary(model)
	if model:IsA("BasePart") then return model end
	if model.PrimaryPart     then return model.PrimaryPart end
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then return p end
	end
	return nil
end

-- ════════════════════════════════════════════════════════
-- ФИЗИЧЕСКИЕ ОБЪЕКТЫ ДЛЯ ПЕРЕНОСКИ
-- ════════════════════════════════════════════════════════

local function attachPhysics(primary)
	-- BodyPosition — тянет предмет к цели
	bodyPos = Instance.new("BodyPosition")
	bodyPos.MaxForce   = Vector3.new(1e5, 1e5, 1e5)
	bodyPos.D          = 500
	bodyPos.P          = 5000
	bodyPos.Position   = primary.Position
	bodyPos.Parent     = primary

	-- BodyGyro — держит ориентацию
	bodyGyro = Instance.new("BodyGyro")
	bodyGyro.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
	bodyGyro.D         = 200
	bodyGyro.P         = 3000
	bodyGyro.CFrame    = primary.CFrame
	bodyGyro.Parent    = primary
end

local function detachPhysics()
	if bodyPos  and bodyPos.Parent  then bodyPos:Destroy()  end
	if bodyGyro and bodyGyro.Parent then bodyGyro:Destroy() end
	bodyPos, bodyGyro = nil, nil
end

-- ════════════════════════════════════════════════════════
-- ЗАХВАТ / ОТПУСКАНИЕ
-- ════════════════════════════════════════════════════════

local events = nil  -- папка Events в ReplicatedStorage (лениво)
local function getEvents()
	if not events then events = ReplicatedStorage:FindFirstChild("Events") end
	return events
end

local function grab(hitPart, hitPos)
	local model, ok = checkInteractable(hitPart)
	if not ok then return end

	local primary = getPrimary(model)
	if not primary then return end

	-- Отрываем ТОЛЬКО внешние сварки (к казённику и т.п.)
	-- Сварки между деталями внутри самой гильзы/снаряда НЕ трогаем
	for _, w in ipairs(model:GetDescendants()) do
		if w:IsA("WeldConstraint") or w:IsA("Weld") then
			local p0 = w.Part0
			local p1 = w.Part1
			local p0inside = p0 and (p0 == model or p0:IsDescendantOf(model))
			local p1inside = p1 and (p1 == model or p1:IsDescendantOf(model))
			-- Рвём только если ровно одна сторона снаружи
			if p0inside ~= p1inside then
				w:Destroy()
			end
		end
	end

	grabbed     = model
	grabPrimary = primary
	grabDist    = math.clamp((hitPos - camera.CFrame.Position).Magnitude, 2, MAX_GRAB_DIST)
	isStabilized = false
	isSpinMode   = false
	spinCF       = primary.CFrame - primary.CFrame.Position  -- только ориентация

	-- Физика движет предмет, клиент только обновляет цель
	primary.Anchored = false
	attachPhysics(primary)

	_G.HeldItem = grabbed

	-- Сообщаем серверу о подъёме (сервер даёт NetworkOwnership игроку)
	local ev = getEvents()
	if ev and ev:FindFirstChild("PickUpItem") then
		ev.PickUpItem:FireServer(model)
	end

	local isWearable = model:GetAttribute("Activatable") == true
	showCarryUI(isWearable)
	CrosshairController.setActive(true)
end

local function release()
	if not grabbed then return end

	hideCarryUI()
	CrosshairController.setActive(false)
	_G.HeldItem = nil

	local model   = grabbed
	local primary = grabPrimary

	grabbed, grabPrimary = nil, nil
	isStabilized, isSpinMode = false, false

	detachPhysics()

	-- Возвращаем NetworkOwnership серверу
	local ev = getEvents()
	if ev then
		local evMove = ev:FindFirstChild("MoveItem")
		if evMove and primary then
			evMove:FireServer(model, primary.CFrame)
		end

		task.delay(0.05, function()
			local evDown = ev:FindFirstChild("PutDownItem")
			if evDown then
				evDown:FireServer(model, camera.CFrame.LookVector * 2)
			end
		end)
	end
end

-- ════════════════════════════════════════════════════════
-- ОСНОВНОЙ ЦИКЛ (RenderStepped)
-- ════════════════════════════════════════════════════════

local prevHovered = false

RunService.RenderStepped:Connect(function(dt)
	if isSeated() then
		if grabbed then release() end
		CrosshairController.setActive(false)
		return
	end

	if not grabbed then
		-- Подсветка прицела при наведении на подбираемый объект
		local result = screenRaycast()
		local _, ok  = checkInteractable(result and result.Instance)
		if ok ~= prevHovered then
			prevHovered = ok
			CrosshairController.setActive(ok)
		end
		return
	end

	-- Проверка что предмет ещё существует
	if not grabbed.Parent or not grabPrimary or not grabPrimary.Parent then
		release()
		return
	end

	-- Обновляем цель BodyPosition — сервер видит это через физическую репликацию
	local targetPos = camera.CFrame.Position + camera.CFrame.LookVector * grabDist

	if bodyPos and bodyPos.Parent then
		bodyPos.Position = targetPos
	end

	-- Ориентация
	if bodyGyro and bodyGyro.Parent then
		if isSpinMode and spinCF then
			bodyGyro.CFrame = CFrame.new(grabPrimary.Position) * spinCF
		elseif isStabilized then
			local _, camYaw, _ = camera.CFrame:ToEulerAnglesYXZ()
			bodyGyro.CFrame = CFrame.new(targetPos) * CFrame.Angles(0, camYaw, 0)
		end
	end
end)

-- ════════════════════════════════════════════════════════
-- ВВОД
-- ════════════════════════════════════════════════════════

UserInputService.InputBegan:Connect(function(input, gp)
	if gp or isSeated() then return end

	-- Загрузка снаряда в пушку (F)
	if input.KeyCode == Enum.KeyCode.F then
		if not grabbed or not grabbed:GetAttribute("Type_Ammo") then return end
		local char = player.Character
		local hrp  = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then return end

		local parts       = workspace:GetPartBoundsInRadius(hrp.Position, 6)
		local interactZone = nil
		for _, p in ipairs(parts) do
			if p.Name == "InteractZone" then interactZone = p break end
		end

		if interactZone then
			local gunModel = interactZone:FindFirstAncestorOfClass("Model")
			if gunModel and gunModel.Name == "RammerBase" then gunModel = gunModel.Parent end

			local loadZone = gunModel and gunModel:FindFirstChild("LoadZone", true)
			if loadZone then
				local ev = getEvents()
				if ev and ev:FindFirstChild("LoadShellEvent") then
					ev.LoadShellEvent:FireServer(gunModel, grabbed, loadZone)
					-- Снимаем физические объекты перед передачей серверу
					detachPhysics()
					hideCarryUI()
					_G.HeldItem = nil
					grabbed, grabPrimary = nil, nil
					isStabilized, isSpinMode = false, false
				end
			end
		end
		return
	end

	-- Захват / отпускание (ЛКМ)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if grabbed then
			release()
		else
			local result = screenRaycast()
			if result then grab(result.Instance, result.Position) end
		end
		return
	end

	if not grabbed then return end

	-- Выравнивание (Z)
	if input.KeyCode == Enum.KeyCode.Z then
		isStabilized = not isStabilized
		isSpinMode   = false
	end

	-- Вращение мышью (X)
	if input.KeyCode == Enum.KeyCode.X then
		isSpinMode   = not isSpinMode
		isStabilized = false
		if isSpinMode and grabPrimary then
			spinCF = grabPrimary.CFrame - grabPrimary.CFrame.Position
		end
	end

	-- Надевание одежды (C)
	if input.KeyCode == Enum.KeyCode.C then
		if not grabbed:GetAttribute("Activatable") then return end
		if grabbed:GetAttribute("ActivateType") ~= "clothing" then return end

		local templateName = grabbed:GetAttribute("TemplateName")
		if not templateName then return end

		local ev = getEvents()
		if not ev then return end

		local modelToDestroy = grabbed
		release()

		task.delay(0.6, function()
			local evWear = ev:FindFirstChild("WearClothing")
			if evWear then evWear:FireServer(templateName) end
			task.delay(0.1, function()
				if modelToDestroy and modelToDestroy.Parent then
					modelToDestroy:Destroy()
				end
			end)
		end)
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not grabbed or isSeated() then return end

	-- Колёсико — дистанция удержания
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		grabDist = math.clamp(grabDist - input.Position.Z * 1.5, 2, MAX_GRAB_DIST)
	end

	-- Вращение мышью в режиме X
	if isSpinMode and input.UserInputType == Enum.UserInputType.MouseMovement then
		if not spinCF then return end
		local dx = input.Delta.X * ROTATE_SPEED
		local dy = input.Delta.Y * ROTATE_SPEED
		spinCF = spinCF * CFrame.Angles(0, -dx, 0) * CFrame.Angles(-dy, 0, 0)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if not grabbed then return end
	-- Ничего дополнительного при отпускании клавиш
end)
