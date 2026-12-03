--[[
	ArmorCalculator
	Расчёт пробития брони и координация эффектов
]]

local ServerStorage = game:GetService("ServerStorage")
local UtilityCore = ServerStorage:WaitForChild("UtilityCore")
local ArmorCore = ServerStorage:WaitForChild("ArmorCore")
local ArmorPenetration = require(ArmorCore:WaitForChild("ArmorPenetration"))
local ArmorCoreManager = require(ArmorCore:WaitForChild("Manager"))
local FXCore = require(ServerStorage:WaitForChild("FXCore"):WaitForChild("Manager"))

local ArmorCalculator = {}

-- Находит модель танка из hit part
local function getTankFromPart(part)
	local current = part
	while current and current ~= workspace do
		if current:IsA("Model") and current:FindFirstChild("Turret_Section") then
			return current
		end
		current = current.Parent
	end
	return nil
end

function ArmorCalculator.processHit(hitPart, hitPosition, normal, shellData, thickness)
	-- Защита от повторной обработки
	if shellData.ActiveCuttingParts[hitPart] then
		return { Action = "PASS_CUTTING", Thickness = thickness }
	end

	shellData.ActiveCuttingParts[hitPart] = true
	task.delay(0.15, function()
		shellData.ActiveCuttingParts[hitPart] = nil
	end)

	-- Рассчитываем пробитие
	local calc = ArmorPenetration.calculateImpact(thickness, shellData.CurrentVelocity, normal, shellData.CurrentPenetration)
	local victimTank = getTankFromPart(hitPart)

	if calc.Verdict == "PENETRATION" then
		-- ПРОБИЛ - контузия экипажа ВНУТРИ ПОДБИТОГО танка!
		shellData.CurrentPenetration = shellData.CurrentPenetration - calc.EffectiveArmor

		FXCore.playImpactFX("PENETRATION", hitPosition, normal, calc.BulletDirection, victimTank)
		ArmorCoreManager.processArmorDamage(hitPart, hitPosition, calc.BulletDirection, true, calc.AngleDeg)

		-- 💥 КОНТУЗИЯ игроков ВНУТРИ ЭТОГО танка
		FXCore.applyContusionFromArmorHit(hitPart, hitPosition)

		local newVelocity = shellData.CurrentVelocity * 0.4
		local studsThickness = (thickness / 280) + 0.3
		local exitPosition = hitPosition + (calc.BulletDirection * studsThickness)

		FXCore.playImpactFX("PEN_EXIT", exitPosition, normal, calc.BulletDirection)

		-- Осколки (spall)
		local SpallMechanics = require(ArmorCore:WaitForChild("SpallMechanics"))
		SpallMechanics.generateSpallCone(exitPosition, calc.BulletDirection, hitPart, shellData.Instance)

		return {
			Action = "PENETRATED",
			ExitPosition = exitPosition,
			NewVelocity = newVelocity,
			Direction = calc.BulletDirection,
			Thickness = thickness
		}

	elseif calc.Verdict == "RICOCHET" then
		-- РИКОШЕТ
		FXCore.playRicochetSound(shellData.Instance:FindFirstChild("Ricochet"), hitPosition)
		FXCore.playImpactFX("RICOCHET", hitPosition, normal, calc.BulletDirection)

		-- Рассчитываем отскок
		local reflectDirection = calc.BulletDirection - 2 * calc.BulletDirection:Dot(normal) * normal
		reflectDirection = reflectDirection.Unit
		local reflectVelocity = reflectDirection * (shellData.CurrentVelocity.Magnitude * 0.5)
		local safeExitPos = hitPosition + (normal * 0.3)

		-- Создаём след рикошета
		ArmorCoreManager.processArmorDamage(hitPart, hitPosition, calc.BulletDirection, false, calc.AngleDeg, reflectDirection)

		return {
			Action = "RICOCHETED",
			SafeExitPos = safeExitPos,
			ReflectVelocity = reflectVelocity,
			ReflectDirection = reflectDirection
		}
	else
		-- НЕ ПРОБИЛ
		FXCore.playImpactFX("NON_PENETRATION", hitPosition, normal, calc.BulletDirection)
		ArmorCoreManager.processArmorDamage(hitPart, hitPosition, calc.BulletDirection, false, calc.AngleDeg)

		return { Action = "DESTROY" }
	end
end

return ArmorCalculator
