local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local CrewAnimationEvent = ReplicatedStorage:FindFirstChild("CrewAnimationEvent") or Instance.new("RemoteEvent")
CrewAnimationEvent.Name = "CrewAnimationEvent"
CrewAnimationEvent.Parent = ReplicatedStorage

local playerJoints = {}
local playerDebugFolders = {}

local function createOrUpdateDebugVisuals(character, data)
	if not data.debugVisualize then 
		if playerDebugFolders[character] then
			playerDebugFolders[character]:Destroy()
			playerDebugFolders[character] = nil
		end
		return 
	end

	local seatPart = character:FindFirstChild("Humanoid") and character.Humanoid.SeatPart
	if not seatPart then return end

	local debugFolder = playerDebugFolders[character]
	if not debugFolder then
		debugFolder = Instance.new("Folder")
		debugFolder.Name = "ServerDebug_" .. character.Name
		debugFolder.Parent = workspace
		playerDebugFolders[character] = debugFolder
	end

	local function createOrUpdatePart(name, cframe, size, color)
		local part = debugFolder:FindFirstChild(name)
		if not part then
			part = Instance.new("Part")
			part.Name = name
			part.Anchored = true
			part.CanCollide = false
			part.Material = Enum.Material.Neon
			part.Transparency = 0.7
			part.Size = size
			part.Parent = debugFolder
		end
		part.CFrame = cframe
		part.Color = color
		return part
	end

	local seatCF = seatPart.CFrame
	local seatCenter = seatCF.Position
	local seatRadius = data.seatRadius or 0.6

	createOrUpdatePart("ServerSeatCenter", CFrame.new(seatCenter), Vector3.new(0.25, 0.25, 0.25), Color3.new(1, 0.5, 0))

	local circlePoints = 16
	for i = 0, circlePoints - 1 do
		local angle = (i / circlePoints) * math.pi * 2
		local x = math.sin(angle) * seatRadius
		local z = -math.cos(angle) * seatRadius
		local worldPos = seatCF:PointToWorldSpace(Vector3.new(x, 0, z))
		createOrUpdatePart("ServerCircle" .. i, CFrame.new(worldPos), Vector3.new(0.08, 0.4, 0.08), Color3.new(1, 0.5, 0))
	end

	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp then
		createOrUpdatePart("ServerActualPos", CFrame.new(hrp.Position), Vector3.new(0.25, 1.2, 0.25), Color3.new(1, 0.5, 0))
	end
end

local function cacheJoints(player)
	local character = player.Character
	if not character then return end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	local torso = character:FindFirstChild("Torso")
	if not hrp or not torso then return end

	local rootJoint = hrp:FindFirstChild("RootJoint")
	local neck = torso:FindFirstChild("Neck")
	local leftHip = torso:FindFirstChild("Left Hip")
	local rightHip = torso:FindFirstChild("Right Hip")

	if not rootJoint or not neck or not leftHip or not rightHip then return end

	playerJoints[player] = {
		rootJoint = rootJoint,
		neck = neck,
		leftHip = leftHip,
		rightHip = rightHip,
		originalRootJointC0 = rootJoint.C0,
		originalNeckC0 = neck.C0,
		originalLeftHipC0 = leftHip.C0,
		originalRightHipC0 = rightHip.C0
	}
end

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function()
		task.wait(0.5)
		cacheJoints(player)
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	playerJoints[player] = nil
	local character = player.Character
	if character and playerDebugFolders[character] then
		playerDebugFolders[character]:Destroy()
		playerDebugFolders[character] = nil
	end
end)

CrewAnimationEvent.OnServerEvent:Connect(function(player, data)
	if type(data) ~= "table" then return end

	-- 🔥 ФИКС: Если клиент просит сбросить суставы (встал с сидушки)
	if data.resetJoints then
		if playerJoints[player] then
			local joints = playerJoints[player]
			if joints.rootJoint and joints.rootJoint.Parent then
				-- 🔥 ЖЕСТКИЙ СБРОС НА СТАНДАРТ R6 (чтобы не брать сломанные углы)
				joints.rootJoint.C0 = CFrame.new(0, 0, 0) * CFrame.Angles(-math.pi/2, 0, math.pi)
				joints.neck.C0 = CFrame.new(0, 1, 0) * CFrame.Angles(-math.pi/2, 0, math.pi)
				joints.leftHip.C0 = CFrame.new(-1, -1, 0) * CFrame.Angles(0, -math.pi/2, 0)
				joints.rightHip.C0 = CFrame.new(1, -1, 0) * CFrame.Angles(0, math.pi/2, 0)
			end
			playerJoints[player] = nil -- Полностью очищаем кэш, чтобы в следующий раз заново считать
		end

		for _, otherPlayer in pairs(Players:GetPlayers()) do
			if otherPlayer ~= player and player.Character then
				CrewAnimationEvent:FireClient(otherPlayer, player.Character, { resetJoints = true })
			end
		end
		return
	end

	if not data.tYaw or not data.tPitch or not data.hYaw or not data.hPitch or not data.sX or not data.sZ then return end

	if not playerJoints[player] then cacheJoints(player) end
	local joints = playerJoints[player]
	if not joints or not joints.rootJoint.Parent or not joints.neck.Parent then return end

	local torsoYawCF   = CFrame.Angles(0, data.tYaw, 0)
	local torsoPitchCF = CFrame.Angles(math.clamp(data.tPitch, -math.rad(60), math.rad(45)), 0, 0)
	local positionShift = Vector3.new(data.sX, data.sY or 0, data.sZ)
	joints.rootJoint.C0 = CFrame.new(positionShift) * torsoYawCF * torsoPitchCF * joints.originalRootJointC0

	joints.neck.C0 = joints.originalNeckC0 * CFrame.Angles(-data.hPitch, 0, data.hYaw)

	local serverLegMode = data.lMode or 1
	local dynamicLegFlex = data.lFlex or 0
	local finalHeightOffset = data.lHeight or 0
	local seatCircEnabled = data.seatCircEnabled or false
	local totalLegShiftY, totalLegShiftZ

	if seatCircEnabled and serverLegMode == 3 then
		dynamicLegFlex = data.lFlex or math.rad(65)
		totalLegShiftY = data.ikLegShiftY or (data.lCircHeight or 0.1)
		totalLegShiftZ = data.ikLegShiftZ or (data.lCircForward or -1.75)
	elseif seatCircEnabled then
		dynamicLegFlex = data.lFlex or math.rad(60)
		totalLegShiftY = data.lCircHeight or 0.1
		totalLegShiftZ = data.lCircForward or -1.75
	else
		if serverLegMode == 1 then
			dynamicLegFlex = math.rad(85) - data.tPitch
		elseif serverLegMode == 2 then
			dynamicLegFlex = math.rad(40) - (data.tPitch * 0.4) - (data.sZ * 0.2)
		elseif serverLegMode == 3 then
			if math.abs(data.sZ or 0) > 0 and (data.lHeight or 0) > 0 then
				dynamicLegFlex = math.rad(85) - data.tPitch
			else
				dynamicLegFlex = data.lFlex or 0
				finalHeightOffset = 0
			end
		end

		totalLegShiftY = (data.sY or 0) + finalHeightOffset
		totalLegShiftZ = data.sZ + (data.lForward or 0)

		local flexFactor = math.sin(math.abs(dynamicLegFlex))
		totalLegShiftZ = totalLegShiftZ - (flexFactor * 0.25)
		totalLegShiftY = totalLegShiftY - (flexFactor * 0.14)
	end

	local legTranslation = CFrame.new(0, -totalLegShiftY, totalLegShiftZ)
	local legRotation    = CFrame.Angles(-dynamicLegFlex, 0, 0)

	joints.leftHip.C0  = legTranslation * legRotation * joints.originalLeftHipC0
	joints.rightHip.C0 = legTranslation * legRotation * joints.originalRightHipC0

	createOrUpdateDebugVisuals(player.Character, data)

	for _, otherPlayer in pairs(Players:GetPlayers()) do
		if otherPlayer ~= player then
			CrewAnimationEvent:FireClient(otherPlayer, player.Character, data)
		end
	end
end)