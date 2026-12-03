-- ShakeController (ModuleScript)
-- Общий модуль тряски камеры. Используется Contusion и GunShake.
-- Работает через BindToRenderStep с приоритетом Last,
-- поэтому срабатывает ПОСЛЕ CameraSystem и TankSeatSystem.

local RunService = game:GetService("RunService")
local camera     = workspace.CurrentCamera

local ShakeController = {}

-- Запустить тряску камеры
-- style = "contusion" (синусоидальное затухание) | "gun" (квадратичное затухание)
function ShakeController.shake(intensity, duration, style)
	style = style or "gun"
	local startTime = tick()
	local id = "Shake_" .. tostring(math.random(1, 1e7))

	RunService:BindToRenderStep(id, Enum.RenderPriority.Last.Value, function()
		local elapsed = tick() - startTime
		if elapsed >= duration then
			RunService:UnbindFromRenderStep(id)
			return
		end

		local progress = elapsed / duration
		local cur

		if style == "contusion" then
			cur = intensity * math.sin((1 - progress) * math.pi * 0.5)
		else
			cur = intensity * (1 - progress) ^ 2
		end

		local t = elapsed * (style == "contusion" and 15 or 40)
		camera.CFrame = camera.CFrame
			* CFrame.new(
				math.sin(t * 1.1) * cur * 0.35,
				math.sin(t * 0.9) * cur * 0.45,
				math.sin(t * 1.3) * cur * 0.2
			)
			* CFrame.Angles(
				math.rad(math.sin(t * 0.8) * cur * 2.5),
				math.rad(math.sin(t * 1.2) * cur * 2.5),
				math.rad(math.sin(t * 0.7) * cur * 1.5)
			)
	end)

	-- Возвращаем хэндл для принудительной остановки
	return {
		stop = function()
			RunService:UnbindFromRenderStep(id)
		end
	}
end

-- Покачивание (sway) — для контузии
function ShakeController.sway(intensity, duration)
	local startTime = tick()
	local id = "Sway_" .. tostring(math.random(1, 1e7))

	RunService:BindToRenderStep(id, Enum.RenderPriority.Last.Value - 1, function()
		local elapsed = tick() - startTime
		if elapsed >= duration then
			RunService:UnbindFromRenderStep(id)
			return
		end

		local cur = intensity * (1 - elapsed / duration)
		local t   = elapsed * 1.8
		camera.CFrame = camera.CFrame
			* CFrame.Angles(
				math.rad(math.cos(t * 0.7) * cur * 8),
				0,
				math.rad(math.sin(t) * cur * 15)
			)
	end)

	return {
		stop = function()
			RunService:UnbindFromRenderStep(id)
		end
	}
end

return ShakeController
