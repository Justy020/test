--[[
	AudioCore/Manager.lua
	Центральная координация всей звуковой системы танков
]]

local TankSoundGroups = require(script.Parent.TankSoundGroups)

local Manager = {}

function Manager.Initialize()
	-- Инициализируем систему SoundGroups для всех танков
	TankSoundGroups.Initialize()

	print("✅ [AUDIO_CORE] Звуковая система инициализирована")
end

return Manager
