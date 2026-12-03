--[[
	Инициализация Instant Respawn System.
	Требуется на сервере, вызывается один раз.
]]

local ServerStorage = game:GetService("ServerStorage")

local RespawnCore = require(
	ServerStorage:WaitForChild("RespawnCore"):WaitForChild("Manager")
)

RespawnCore.initialize()
print("✅ [RESPAWN] System initialized")