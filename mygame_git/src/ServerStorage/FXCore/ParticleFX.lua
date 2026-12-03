--[[
	ParticleFX
	Управление визуальными эффектами (частицы, взрывы)
]]

local ServerStorage = game:GetService("ServerStorage")
local Debris = game:GetService("Debris")

local ParticleFX = {}

-- Кешируем шаблоны
local fxFolder = ServerStorage:WaitForChild("FX_Templates")
local fxNonPenTemplate = fxFolder:WaitForChild("FX_NonPen")
local fxPenEntranceTemplate = fxFolder:FindFirstChild("FX_PenEntrance") or fxNonPenTemplate
local fxPenExitTemplate = fxFolder:FindFirstChild("FX_PenExit") or fxNonPenTemplate

local function spawnExplosion(template, position, lookDirection)
	if not template then return end

	local fxClone = template:Clone()
	fxClone.CanQuery = false
	fxClone.CanCollide = false
	fxClone.CanTouch = false
	fxClone.Parent = workspace
	fxClone.Position = position
	fxClone.CFrame = CFrame.lookAt(position, position + lookDirection)

	for _, emitter in ipairs(fxClone:GetDescendants()) do
		if emitter:IsA("ParticleEmitter") then
			emitter.Lifetime = NumberRange.new(0.1, 0.15)
			emitter.Enabled = true
			emitter:Emit(35)
			emitter.Enabled = false
		end
	end

	Debris:AddItem(fxClone, 2)
end

-- Проигрывает эффект удара
function ParticleFX.playImpact(verdict, hitPosition, impactNormal, bulletDirection)
	if verdict == "PENETRATION" then
		spawnExplosion(fxPenEntranceTemplate, hitPosition, -impactNormal)

	elseif verdict == "PEN_EXIT" then
		spawnExplosion(fxPenExitTemplate, hitPosition, bulletDirection)

	elseif verdict == "RICOCHET" then
		spawnExplosion(fxNonPenTemplate, hitPosition, -impactNormal)

		-- Дополнительные искры для рикошета
		local sparksClone = fxNonPenTemplate:Clone()
		sparksClone.Position = hitPosition
		sparksClone.Parent = workspace
		for _, emitter in ipairs(sparksClone:GetDescendants()) do
			if emitter:IsA("ParticleEmitter") then
				emitter:Emit(15)
				emitter.Enabled = false
			end
		end
		Debris:AddItem(sparksClone, 2)

	elseif verdict == "NON_PENETRATION" then
		spawnExplosion(fxNonPenTemplate, hitPosition, -impactNormal)
	end
end

-- Debug линии
function ParticleFX.drawDebugLine(startPos, endPos, color)
	local distance = (endPos - startPos).Magnitude
	if distance < 0.05 then return end

	local line = Instance.new("Part")
	line.Name = "Debug_Laser_Shrapnel_Line"
	line.Anchored = true
	line.CanCollide = false
	line.CanTouch = false
	line.CanQuery = false
	line.Material = Enum.Material.Neon
	line.Color = color
	line.Size = Vector3.new(0.04, 0.04, distance)
	line.CFrame = CFrame.lookAt(startPos, endPos) * CFrame.new(0, 0, -distance/2)
	line.Parent = workspace

	task.defer(function()
		local steps = 6
		local shrinkChunk = distance / steps
		for step = 1, steps do
			task.wait(0.02)
			if not line or not line.Parent then break end
			local currentSize = line.Size
			if currentSize.Z <= shrinkChunk then break end
			line.Size = Vector3.new(currentSize.X, currentSize.Y, currentSize.Z - shrinkChunk)
			line.CFrame = line.CFrame * CFrame.new(0, 0, -shrinkChunk / 2)
		end
		if line and line.Parent then line:Destroy() end
	end)
end

return ParticleFX
