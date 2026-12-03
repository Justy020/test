--[[
	🎯 CREW ANIMATION MANAGER
	Главный контроллер процедурной анимации экипажа танков
	
	Функции:
	- Отслеживает посадку игроков в Seat
	- Инициализирует цепочку Блок 1 (процедурный) + Блок 2 (первое лицо)
	- Управляет жизненным циклом анимации
--]]

local Manager = {}
Manager.__index = Manager

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Подмодули
local Body = require(script.Parent.BodyController)

-- Активные экземпляры анимации экипажа
local activeCrewMembers = {} -- [character] = CrewAnimationInstance

print("🎯 [CREW_MANAGER] Менеджер анимации экипажа инициализирован")

--═══════════════════════════════════════════════════════════
-- 📦 СОЗДАНИЕ ЭКЗЕМПЛЯРА АНИМАЦИИ
--═══════════════════════════════════════════════════════════

function Manager.new(character, seat, seatType)
	local self = setmetatable({}, Manager)

	self.character = character
	self.seat = seat
	self.seatType = seatType or "simple" -- simple, gunner, driver, commander
	self.humanoid = character:FindFirstChildOfClass("Humanoid")

	-- Подсистемы
	self.body = Body.new(character, seatType)

	-- Состояние
	self.isActive = false
	self.connections = {}

	print("🎯 [CREW_MANAGER] Создан экземпляр анимации для:", character.Name, "тип:", seatType)

	return self
end

--═══════════════════════════════════════════════════════════
-- ▶️ СТАРТ АНИМАЦИИ
--═══════════════════════════════════════════════════════════

function Manager:start()
	if self.isActive then return end
	self.isActive = true

	print("▶️ [CREW_MANAGER] Запуск анимации для:", self.character.Name)

	-- Запускаем систему Body (процедурная анимация)
	self.body:start()

	-- Heartbeat цикл для координации (если нужен)
	self.connections.heartbeat = RunService.Heartbeat:Connect(function()
		if not self.isActive then return end
		-- Здесь можно добавить глобальную логику
	end)
end

--═══════════════════════════════════════════════════════════
-- ⏸️ ОСТАНОВКА АНИМАЦИИ
--═══════════════════════════════════════════════════════════

function Manager:stop()
	if not self.isActive then return end
	self.isActive = false

	print("⏸️ [CREW_MANAGER] Остановка анимации для:", self.character.Name)

	-- Останавливаем Body
	if self.body then
		self.body:stop()
	end

	-- Отключаем connections
	for name, connection in pairs(self.connections) do
		if connection then connection:Disconnect() end
	end
	self.connections = {}
end

--═══════════════════════════════════════════════════════════
-- 🗑️ ОЧИСТКА
--═══════════════════════════════════════════════════════════

function Manager:destroy()
	self:stop()

	-- Очищаем подсистемы
	if self.body then
		self.body:destroy()
	end

	self.character = nil
	self.seat = nil

	print("🗑️ [CREW_MANAGER] Экземпляр уничтожен")
end

--═══════════════════════════════════════════════════════════
-- 🌐 ГЛОБАЛЬНЫЕ МЕТОДЫ
--═══════════════════════════════════════════════════════════

-- Инициализация для персонажа при посадке
function Manager.initForCharacter(character, seat, seatType)
	if activeCrewMembers[character] then
		-- Уже есть активная анимация, останавливаем старую
		activeCrewMembers[character]:destroy()
	end

	local instance = Manager.new(character, seat, seatType)
	activeCrewMembers[character] = instance
	instance:start()

	return instance
end

-- Остановка при выходе из сиденья
function Manager.stopForCharacter(character)
	local instance = activeCrewMembers[character]
	if instance then
		instance:destroy()
		activeCrewMembers[character] = nil
	end
end

-- Получить активный экземпляр
function Manager.getInstance(character)
	return activeCrewMembers[character]
end

return Manager
