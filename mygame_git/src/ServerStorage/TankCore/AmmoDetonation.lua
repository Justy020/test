--[[
	AmmoDetonation
	Обработка взрыва боеукладки
]]

local ServerStorage = game:GetService("ServerStorage")
local Debris = game:GetService("Debris")
local FXCore = require(ServerStorage:WaitForChild("FXCore"):WaitForChild("Manager"))
local TurretEjection = require(script.Parent:WaitForChild("TurretEjection"))

local AmmoDetonation = {}
local rng = Random.new()

local BURN_DURATION = 2.2
local FIRE_DURATION = 12

function AmmoDetonation.detonate(ammoRackPart)
	local modulesFolder = ammoRackPart.Parent
	local tankModel = modulesFolder and modulesFolder.Parent
	if not tankModel then return end

	-- Защита от повторного взрыва
	if tankModel:GetAttribute("IsExploded") then return end
	tankModel:SetAttribute("IsExploded", true)

	local turretSection = tankModel:FindFirstChild("Turret_Section")
	local mainTurretPart = turretSection and (turretSection:FindFirstChild("Turret_Base") or turretSection:FindFirstChildOfClass("BasePart"))
	local explosionPosition = ammoRackPart.Position

	-- СТУПЕНЬ 1: Горение пороха
	local burnSound, burnAttachment = FXCore.playAmmoBurnWhistle(explosionPosition)

	-- Искры из люков башни
	local sparkAttachment = Instance.new("Attachment")
	if mainTurretPart then
		sparkAttachment.Position = mainTurretPart.Position
	else
		sparkAttachment.Position = explosionPosition
	end
	sparkAttachment.Parent = workspace.Terrain

	local preSparks = Instance.new("ParticleEmitter")
	preSparks.Texture = "rbxassetid://242317140"
	preSparks.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6)})
	preSparks.Lifetime = NumberRange.new(0.3, 0.6)
	preSparks.Speed = NumberRange.new(15, 25)
	preSparks.SpreadAngle = Vector2.new(30, 30)
	preSparks.Parent = sparkAttachment
	preSparks.Enabled = true

	task.wait(BURN_DURATION)

	preSparks.Enabled = false
	Debris:AddItem(sparkAttachment, 0.5)
	if burnAttachment and burnAttachment.Parent then
		burnAttachment:Destroy()
	end

	-- СТУПЕНЬ 2: Взрыв
	FXCore.playAmmoFinalExplosion(explosionPosition)

	-- Выбрасываем башню
	TurretEjection.ejectTurret(tankModel, turretSection, mainTurretPart, explosionPosition)

	-- 💥 КОНТУЗИЯ всех игроков в радиусе 50 стадов
	local FXCore = require(ServerStorage:WaitForChild("FXCore"):WaitForChild("Manager"))
	FXCore.applyContusionInRadius(explosionPosition, 50)

	-- Огонь из погона
	local turretPivot = turretSection and turretSection:FindFirstChild("Turret_Pivot")
	local fireAttachment = Instance.new("Attachment")
	if turretPivot then
		fireAttachment.Position = turretPivot.Position
	else
		fireAttachment.Position = explosionPosition
	end
	fireAttachment.Parent = workspace.Terrain

	local fireEmitter = Instance.new("ParticleEmitter")
	fireEmitter.Texture = "rbxassetid://242317140"
	fireEmitter.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 6), NumberSequenceKeypoint.new(1, 15)})
	fireEmitter.Lifetime = NumberRange.new(1.8, 2.8)
	fireEmitter.Speed = NumberRange.new(20, 35)
	fireEmitter.SpreadAngle = Vector2.new(50, 50)
	fireEmitter.Parent = fireAttachment

	Debris:AddItem(fireAttachment, FIRE_DURATION)

	-- Убиваем экипаж
	for _, part in ipairs(tankModel:GetDescendants()) do
		if part:IsA("Humanoid") then
			part.Health = 0
			local char = part.Parent
			if char then
				char:SetAttribute("IsDead", true)
			end
		end
	end
end

return AmmoDetonation
