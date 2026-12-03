--[[
	InitializeRemotes
	Создаёт все RemoteEvent при старте сервера + инициализирует AudioCore
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- Создаём RemoteEvents
local contusionEvent = Instance.new("RemoteEvent")
contusionEvent.Name = "ContusionEvent"
contusionEvent.Parent = ReplicatedStorage

local interiorSoundEvent = Instance.new("RemoteEvent")
interiorSoundEvent.Name = "InteriorSoundEvent"
interiorSoundEvent.Parent = ReplicatedStorage

local RespawnEvent = Instance.new("RemoteEvent")
RespawnEvent.Name = "RespawnEvent"
RespawnEvent.Parent = ReplicatedStorage

local CrewReplicationEvent = Instance.new("RemoteEvent")
CrewReplicationEvent.Name = "CrewReplicationEvent"
CrewReplicationEvent.Parent = ReplicatedStorage

local TogglePeriscope = Instance.new("RemoteEvent")
TogglePeriscope.Name = "TogglePeriscope"
TogglePeriscope.Parent = ReplicatedStorage

local gunShakeEvent = Instance.new("RemoteEvent")
gunShakeEvent.Name = "GunShakeEvent"
gunShakeEvent.Parent = ReplicatedStorage

print("✅ [INIT] RemoteEvents созданы")

-- Инициализируем AudioCore
local AudioCore = require(ServerStorage.AudioCore.Manager)
AudioCore.Initialize()

print("✅ [INIT] Инициализация завершена")

local RS = game:GetService("ReplicatedStorage")

-- Создаем папку Events, если её нет
local events = RS:FindFirstChild("Events")
if not events then
	events = Instance.new("Folder")
	events.Name = "Events"
	events.Parent = RS
	print("[Setup] Папка Events создана")
end

-- Функция для создания ивента, если его нет
local function createEvent(name)
	local ev = events:FindFirstChild(name)
	if not ev then
		ev = Instance.new("RemoteEvent")
		ev.Name = name
		ev.Parent = events
	end
	return ev
end

-- Создаем нужные для одежды и CarrySystem ивенты
createEvent("WearClothing")
createEvent("RemoveClothing")
createEvent("PickUpItem")
createEvent("PutDownItem")
createEvent("MoveItem")

print("[Setup] Все нужные ивенты для одежды и захвата предметов готовы!")
