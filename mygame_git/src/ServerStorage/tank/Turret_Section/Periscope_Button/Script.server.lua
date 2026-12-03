local ClickDetector = script.Parent:FindFirstChildOfClass("ClickDetector") or script.Parent:WaitForChild("ClickDetector")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TogglePeriscopeEvent = ReplicatedStorage:WaitForChild("TogglePeriscope")

print("👁️ [PERISCOPE_SERVER] Серверный тумблер оптики наводчика запущен!")

ClickDetector.MouseClick:Connect(function(player)
	-- Ищем кубик камеры на пушке танка. 
	-- Скрипт ищет его внутри родительской папки, где лежит кнопка
	local tankFolder = script.Parent.Parent
	local cameraPart = tankFolder:FindFirstChild("Periscope_Camera", true)

	if cameraPart then
		-- СЕРВЕР ИМЕЕТ ПРАВО ТОЛЬКО ВЫЗЫВАТЬ FireClient!
		TogglePeriscopeEvent:FireClient(player, cameraPart)
		print("📡 [PERISCOPE_SIGNAL] Сигнал переключения отправлен на клиент игрока: " .. player.Name)
	else
		print("❌ [PERISCOPE_ERROR] Кубик 'Periscope_Camera' с атрибутами и велдом не найден в танке!")
	end
end)
