--[[
	🦴 BODY - Координатор анатомии
	Распределяет задачи между подмодулями: Torso, Head, Arms, Legs
--]]

local Body = {}
Body.__index = Body

local RunService = game:GetService("RunService")

-- Подмодули анатомии (исправленные пути)
local bodyFolder = script.Parent:FindFirstChild("Body")
if not bodyFolder then
	error("⚠️ [BODY] Папка Body не найдена!")
end

local Torso = require(bodyFolder.Torso)
local Head = require(bodyFolder.Head)
local Arms = require(bodyFolder.Arms)
local Legs = require(bodyFolder.Legs)

function Body.new(character, seatType)
	local self = setmetatable({}, Body)

	self.character = character
	self.seatType = seatType

	-- Части тела R6
	self.humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	self.torso = character:FindFirstChild("Torso")
	self.head = character:FindFirstChild("Head")
	self.leftArm = character:FindFirstChild("Left Arm")
	self.rightArm = character:FindFirstChild("Right Arm")
	self.leftLeg = character:FindFirstChild("Left Leg")
	self.rightLeg = character:FindFirstChild("Right Leg")

	if not self.torso or not self.head then
		warn("⚠️ [BODY] Отсутствуют критичные части тела!")
		return nil
	end

	-- Motor6D суставы
	self.rootJoint = self.humanoidRootPart and self.humanoidRootPart:FindFirstChild("RootJoint")
	self.neck = self.torso:FindFirstChild("Neck")
	self.leftShoulder = self.torso:FindFirstChild("Left Shoulder")
	self.rightShoulder = self.torso:FindFirstChild("Right Shoulder")
	self.leftHip = self.torso:FindFirstChild("Left Hip")
	self.rightHip = self.torso:FindFirstChild("Right Hip")

	-- Подсистемы
	self.torsoModule = Torso.new(self)
	self.headModule = Head.new(self)
	self.armsModule = Arms.new(self)
	self.legsModule = Legs.new(self)

	-- Состояние
	self.isActive = false
	self.connections = {}

	print("🦴 [BODY] Координатор анатомии создан для:", character.Name)

	return self
end

function Body:start()
	if self.isActive then return end
	self.isActive = true

	print("▶️ [BODY] Запуск анимации тела")

	-- Запускаем подмодули
	if self.torsoModule then self.torsoModule:start() end
	if self.headModule then self.headModule:start() end
	if self.armsModule then self.armsModule:start() end
	if self.legsModule then self.legsModule:start() end
end

function Body:stop()
	if not self.isActive then return end
	self.isActive = false

	print("⏸️ [BODY] Остановка анимации тела")

	-- Останавливаем подмодули
	if self.torsoModule then self.torsoModule:stop() end
	if self.headModule then self.headModule:stop() end
	if self.armsModule then self.armsModule:stop() end
	if self.legsModule then self.legsModule:stop() end
end

function Body:destroy()
	self:stop()

	-- Очистка подмодулей
	if self.torsoModule then self.torsoModule:destroy() end
	if self.headModule then self.headModule:destroy() end
	if self.armsModule then self.armsModule:destroy() end
	if self.legsModule then self.legsModule:destroy() end

	self.character = nil
	print("🗑️ [BODY] Координатор анатомии уничтожен")
end

return Body
