-- 보트 아이템 소환과 낚싯대 기본 시스템
-- Server = 서버: 보트 생성, 이동, 낚시 보상처럼 공정성이 필요한 처리를 담당합니다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local remoteFolder = ReplicatedStorage:FindFirstChild("FishingRemotes") or Instance.new("Folder")
remoteFolder.Name = "FishingRemotes"
remoteFolder.Parent = ReplicatedStorage

local castRemote = remoteFolder:FindFirstChild("CastFishingLine") or Instance.new("RemoteEvent")
castRemote.Name = "CastFishingLine"
castRemote.Parent = remoteFolder

local boats = {}
local lastCast = {}
local fishingStates = {}
local fishingRandom = Random.new()

local function makePart(parent, name, size, cframe, color, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Anchored = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function weldTo(root, part)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = root
end

local function buildBoat(player, spawnCFrame)
	if boats[player] and boats[player].Parent then
		return
	end

	local model = Instance.new("Model")
	model.Name = player.Name .. "_Boat"
	model:SetAttribute("OwnerUserId", player.UserId)
	local hull = makePart(model, "Hull", Vector3.new(14, 1.35, 6.8), spawnCFrame, Color3.fromRGB(104, 65, 39), Enum.Material.WoodPlanks)
	hull.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.25, 0.05, 1, 1)
	model.PrimaryPart = hull

	local function detail(name, size, localCFrame, color, material, shape)
		local part = makePart(model, name, size, spawnCFrame * localCFrame, color, material)
		if shape then part.Shape = shape end
		part.CanCollide = false
		weldTo(hull, part)
		return part
	end

	-- 겹겹이 쌓인 선측 판재와 상단 레일로 실제 목재 스키프(skiff, 소형 평저 보트) 느낌을 만듭니다.
	for _, side in ipairs({-1, 1}) do
		for layer = 1, 3 do
			detail("HullSidePlank", Vector3.new(13.6, 0.48, 0.38),
				CFrame.new(0, 0.15 + layer * 0.43, side * (2.75 + layer * 0.16)),
				layer == 2 and Color3.fromRGB(137, 88, 51) or Color3.fromRGB(119, 75, 43), Enum.Material.Wood)
		end
		detail("Gunwale", Vector3.new(14.2, 0.42, 0.62), CFrame.new(0, 1.75, side * 3.05),
			Color3.fromRGB(166, 116, 69), Enum.Material.Wood)
		detail("GunwaleTrim", Vector3.new(13.8, 0.12, 0.66), CFrame.new(0, 1.99, side * 3.05),
			Color3.fromRGB(206, 158, 99), Enum.Material.Wood)
	end

	-- 뾰족한 선수와 둥근 선미를 시각적으로 분할한 목재 외판.
	for _, side in ipairs({-1, 1}) do
		detail("BowCheek", Vector3.new(4.8, 1.0, 2.0),
			CFrame.new(6.0, 0.2, side * 1.25) * CFrame.Angles(0, 0, math.rad(side * -13)),
			Color3.fromRGB(126, 80, 46), Enum.Material.Wood)
	end
	detail("BowCap", Vector3.new(2.1, 0.25, 4.0), CFrame.new(6.7, 1.0, 0),
		Color3.fromRGB(177, 125, 73), Enum.Material.WoodPlanks)

	-- 내부 바닥 판자와 가로 좌석.
	for index = -2, 2 do
		detail("InteriorFloorBoard", Vector3.new(2.2, 0.12, 4.9), CFrame.new(index * 2.35, 0.78, 0),
			index % 2 == 0 and Color3.fromRGB(145, 98, 58) or Color3.fromRGB(129, 85, 49), Enum.Material.WoodPlanks)
	end
	for _, z in ipairs({-1.65, 1.65}) do
		detail("BenchSeat", Vector3.new(3.0, 0.42, 5.0), CFrame.new(-2.0, 1.35, z),
			Color3.fromRGB(165, 119, 73), Enum.Material.WoodPlanks)
	end
	detail("SternBench", Vector3.new(2.4, 0.42, 5.0), CFrame.new(-5.1, 1.35, 0),
		Color3.fromRGB(165, 119, 73), Enum.Material.WoodPlanks)

	-- 선체 외곽의 얇은 장식 띠와 뱃머리 금속 고리.
	for _, side in ipairs({-1, 1}) do
		detail("WaterlineTrim", Vector3.new(12.8, 0.14, 0.12), CFrame.new(-0.1, -0.35, side * 3.28),
			Color3.fromRGB(75, 49, 31), Enum.Material.Wood)
	end
	local bowRing = detail("BowMooringRing", Vector3.new(0.35, 0.35, 0.35), CFrame.new(7.35, 1.1, 0),
		Color3.fromRGB(178, 158, 115), Enum.Material.Metal, Enum.PartType.Ball)
	bowRing.Shape = Enum.PartType.Ball

	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2.5, 0.8, 2.5)
	seat.CFrame = spawnCFrame * CFrame.new(-3.6, 1.8, 0)
	seat.Color = Color3.fromRGB(65, 57, 45)
	seat.Material = Enum.Material.Wood
	seat.Anchored = false
	seat.Parent = model
	weldTo(hull, seat)

	local motor = Instance.new("BodyVelocity")
	motor.Name = "BoatMotor"
	motor.MaxForce = Vector3.new(1e6, 0, 1e6)
	motor.P = 7000
	motor.Velocity = Vector3.zero
	motor.Parent = hull

	local stabilizer = Instance.new("BodyGyro")
	stabilizer.Name = "BoatSteering"
	stabilizer.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
	stabilizer.P = 9000
	stabilizer.D = 900
	stabilizer.CFrame = hull.CFrame
	stabilizer.Parent = hull

	model.Parent = Workspace
	-- 선체 전체 무게를 지지하는 임시 부력. 실제 파도 반응은 후속 단계에서 구현합니다.
	local buoyancy = Instance.new("BodyForce")
	buoyancy.Name = "PrototypeBuoyancy"
	buoyancy.Force = Vector3.new(0, hull.AssemblyMass * Workspace.Gravity, 0)
	buoyancy.Parent = hull
	boats[player] = model
	pcall(function() hull:SetNetworkOwner(player) end)

	local _, yaw, _ = spawnCFrame:ToOrientation()
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		if not model.Parent or not player.Parent then
			connection:Disconnect()
			return
		end
		local throttle = seat.Occupant and seat.ThrottleFloat or 0
		local steer = seat.Occupant and seat.SteerFloat or 0
		yaw -= steer * dt * 1.45
		local forward = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
		motor.Velocity = forward * throttle * 34
		stabilizer.CFrame = CFrame.new(hull.Position) * CFrame.Angles(0, yaw, 0)
	end)
end
local function giveBoat(player)
	local backpack = player:WaitForChild("Backpack")
	if backpack:FindFirstChild("WoodenBoat") or (player.Character and player.Character:FindFirstChild("WoodenBoat")) then
		return
	end

	local tool = Instance.new("Tool")
	tool.Name = "WoodenBoat"
	tool.ToolTip = "장착한 뒤 클릭하면 앞쪽 바다에 보트를 소환합니다."
	tool.RequiresHandle = true
	tool.CanBeDropped = false

	-- 인벤토리와 손에 표시되는 작은 목재 보트 모양 아이템.
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1.5, 0.28, 0.62)
	handle.Color = Color3.fromRGB(119, 75, 43)
	handle.Material = Enum.Material.WoodPlanks
	handle.CanCollide = false
	handle.Massless = true
	handle.TopSurface = Enum.SurfaceType.Smooth
	handle.BottomSurface = Enum.SurfaceType.Smooth
	handle.Parent = tool

	local function addMiniPart(name, size, offset, color)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = handle.CFrame * CFrame.new(offset)
		part.Color = color
		part.Material = Enum.Material.Wood
		part.Anchored = false
		part.CanCollide = false
		part.Massless = true
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = tool

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = handle
	end

	addMiniPart("MiniBow", Vector3.new(0.35, 0.22, 0.48), Vector3.new(0.78, 0.12, 0),
		Color3.fromRGB(166, 116, 69))
	addMiniPart("MiniSeat", Vector3.new(0.18, 0.12, 0.52), Vector3.new(-0.12, 0.19, 0),
		Color3.fromRGB(206, 158, 99))

	tool.Activated:Connect(function()
		if tool.Parent ~= player.Character then return end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then return end
		if boats[player] and boats[player].Parent then return end

		local look = root.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		if flatLook.Magnitude < 0.01 then return end
		flatLook = flatLook.Unit

		local spawnPosition = root.Position + flatLook * 24
		spawnPosition = Vector3.new(spawnPosition.X, 1.5, spawnPosition.Z)
		local yaw = math.atan2(-flatLook.Z, flatLook.X)
		buildBoat(player, CFrame.new(spawnPosition) * CFrame.Angles(0, yaw, 0))
	end)

	tool.Parent = backpack
end

local function giveRod(player)
	local backpack = player:WaitForChild("Backpack")
	if backpack:FindFirstChild("BasicFishingRod") or (player.Character and player.Character:FindFirstChild("BasicFishingRod")) then return end
	local tool = Instance.new("Tool")
	tool.Name = "BasicFishingRod"
	tool.ToolTip = "바다를 향해 클릭해 낚싯줄을 던지세요."
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -1.25, 0) * CFrame.Angles(math.rad(-8), 0, 0)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.18, 4.6, 0.18)
	handle.Color = Color3.fromRGB(119, 78, 43)
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Massless = true
	handle.TopSurface = Enum.SurfaceType.Smooth
	handle.BottomSurface = Enum.SurfaceType.Smooth
	handle.Parent = tool

	local function rodPart(name, size, offset, color, material, shape, rotation)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.Color = color
		part.Material = material
		part.Shape = shape or Enum.PartType.Block
		part.CFrame = handle.CFrame * CFrame.new(offset) * (rotation or CFrame.new())
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = tool
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = handle
		return part
	end

	-- 열대 바다 테마의 코르크 그립과 청록색 실 감김.
	rodPart("CorkHandle", Vector3.new(0.34, 1.0, 0.34), Vector3.new(0, -1.55, 0),
		Color3.fromRGB(190, 151, 101), Enum.Material.Wood)
	for index = 1, 7 do
		rodPart("GripWrap", Vector3.new(0.37, 0.045, 0.37), Vector3.new(0, -2.02 + index * 0.135, 0),
			index % 2 == 0 and Color3.fromRGB(24, 91, 87) or Color3.fromRGB(49, 57, 51), Enum.Material.Fabric)
	end
	-- 손잡이 끝의 황동 장식 링과 릴 시트.
	for _, y in ipairs({-2.12, -1.02, -0.88}) do
		rodPart("BrassGripCollar", Vector3.new(0.39, 0.075, 0.39), Vector3.new(0, y, 0),
			Color3.fromRGB(190, 151, 79), Enum.Material.Metal, Enum.PartType.Cylinder, CFrame.Angles(0, 0, math.rad(90)))
	end
	rodPart("ReelMount", Vector3.new(0.14, 0.72, 0.14), Vector3.new(0.18, -0.48, 0),
		Color3.fromRGB(54, 67, 65), Enum.Material.Metal)
	rodPart("ReelBody", Vector3.new(0.56, 0.42, 0.48), Vector3.new(0.39, -0.58, 0),
		Color3.fromRGB(31, 83, 79), Enum.Material.Metal, Enum.PartType.Ball)
	rodPart("ReelSpool", Vector3.new(0.76, 0.24, 0.76), Vector3.new(0.48, -0.58, 0),
		Color3.fromRGB(49, 58, 59), Enum.Material.Metal, Enum.PartType.Cylinder)
	rodPart("ReelSpoolLip", Vector3.new(0.81, 0.075, 0.81), Vector3.new(0.48, -0.58, 0),
		Color3.fromRGB(190, 151, 79), Enum.Material.Metal, Enum.PartType.Cylinder)
	rodPart("ReelSideCap", Vector3.new(0.28, 0.14, 0.28), Vector3.new(0.88, -0.58, 0),
		Color3.fromRGB(210, 176, 105), Enum.Material.Metal, Enum.PartType.Cylinder)
	rodPart("ReelCrankArm", Vector3.new(0.10, 0.42, 0.10), Vector3.new(0.91, -0.88, 0),
		Color3.fromRGB(178, 180, 165), Enum.Material.Metal)
	rodPart("ReelKnob", Vector3.new(0.22, 0.25, 0.22), Vector3.new(0.91, -1.12, 0),
		Color3.fromRGB(190, 151, 101), Enum.Material.Wood, Enum.PartType.Ball)
	-- 낚싯대의 마디마다 황동 연결부를 넣어 수제품 느낌을 강조.
	for index = 1, 3 do
		local y = 0.78 + index * 0.72
		local thickness = 0.15 - index * 0.027
		rodPart("TaperedRodSection", Vector3.new(thickness, 1.05, thickness), Vector3.new(0, y, 0),
			index == 1 and Color3.fromRGB(117, 76, 43) or Color3.fromRGB(153, 111, 67),
			Enum.Material.Wood, Enum.PartType.Cylinder, CFrame.Angles(0, 0, math.rad(90)))
		rodPart("BrassFerrule", Vector3.new(thickness + 0.035, 0.09, thickness + 0.035), Vector3.new(0, y - 0.49, 0),
			Color3.fromRGB(190, 151, 79), Enum.Material.Metal, Enum.PartType.Cylinder, CFrame.Angles(0, 0, math.rad(90)))
		rodPart("LineGuide", Vector3.new(0.15, 0.15, 0.15), Vector3.new(0.10, y + 0.50, 0),
			Color3.fromRGB(205, 190, 151), Enum.Material.Metal, Enum.PartType.Ball)
	end
	rodPart("RodTip", Vector3.new(0.055, 0.72, 0.055), Vector3.new(0, 2.58, 0),
		Color3.fromRGB(207, 171, 112), Enum.Material.Metal, Enum.PartType.Cylinder, CFrame.Angles(0, 0, math.rad(90)))
	rodPart("TipGuide", Vector3.new(0.13, 0.13, 0.13), Vector3.new(0.08, 2.94, 0),
		Color3.fromRGB(218, 198, 155), Enum.Material.Metal, Enum.PartType.Ball)
	tool.Parent = backpack
end

local fishCatalog = {
	{name = "정어리", rarity = "일반", weight = 52, price = 8},
	{name = "열대어", rarity = "일반", weight = 30, price = 15},
	{name = "복어", rarity = "희귀", weight = 14, price = 45},
	{name = "황금 참치", rarity = "전설", weight = 4, price = 180},
}

local function cancelFishing(player, message)
	local state = fishingStates[player]
	if not state then return end
	fishingStates[player] = nil
	castRemote:FireClient(player, "Cancelled", message or "낚시가 취소되었습니다.")
end

local function chooseFish()
	local totalWeight = 0
	for _, fishData in ipairs(fishCatalog) do
		totalWeight += fishData.weight
	end

	local roll = fishingRandom:NextNumber(0, totalWeight)
	local cursor = 0
	for _, fishData in ipairs(fishCatalog) do
		cursor += fishData.weight
		if roll <= cursor then
			return fishData
		end
	end
	return fishCatalog[1]
end

local function getEquippedRod(player)
	local character = player.Character
	if not character then return nil end
	local tool = character:FindFirstChild("BasicFishingRod")
	if tool and tool:IsA("Tool") then
		return tool
	end
	return nil
end

local function addFishToInventory(player, fishData)
	local inventory = player:FindFirstChild("FishInventory")
	if not inventory then
		inventory = Instance.new("Folder")
		inventory.Name = "FishInventory"
		inventory.Parent = player
	end

	local fishCount = inventory:FindFirstChild(fishData.name)
	if not fishCount then
		fishCount = Instance.new("IntValue")
		fishCount.Name = fishData.name
		fishCount.Value = 0
		fishCount.Parent = inventory
	end
	fishCount.Value += 1

	local leaderstats = player:FindFirstChild("leaderstats")
	local totalFish = leaderstats and leaderstats:FindFirstChild("Fish")
	local coins = leaderstats and leaderstats:FindFirstChild("Coins")
	if totalFish then totalFish.Value += 1 end
	if coins then coins.Value += fishData.price end

	return totalFish and totalFish.Value or fishCount.Value, coins and coins.Value or 0
end

local function setupCharacter(player, character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid then
		humanoid.Died:Connect(function()
			cancelFishing(player, "쓰러져서 낚시가 취소되었습니다.")
		end)
	end
end

local function setupPlayer(player)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
	end

	local fish = leaderstats:FindFirstChild("Fish") or Instance.new("IntValue")
	fish.Name = "Fish"
	fish.Parent = leaderstats

	local coins = leaderstats:FindFirstChild("Coins") or Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = leaderstats

	giveRod(player)
	giveBoat(player)

	player.CharacterAdded:Connect(function(character)
		cancelFishing(player, "캐릭터가 다시 생성되어 낚시가 취소되었습니다.")
		task.spawn(setupCharacter, player, character)
		task.wait(0.5)
		giveRod(player)
		giveBoat(player)
	end)

	if player.Character then
		task.spawn(setupCharacter, player, player.Character)
	end
end

Players.PlayerAdded:Connect(setupPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(setupPlayer, player)
end

Players.PlayerRemoving:Connect(function(player)
	cancelFishing(player)
	if boats[player] then boats[player]:Destroy() end
	boats[player] = nil
	lastCast[player] = nil
	fishingStates[player] = nil
end)

castRemote.OnServerEvent:Connect(function(player, action, targetPosition)
	if action == "Cast" then
		if typeof(targetPosition) ~= "Vector3" then return end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 then return end
		if not getEquippedRod(player) then
			castRemote:FireClient(player, "Error", "낚싯대를 먼저 장착하세요.")
			return
		end
		if fishingStates[player] then
			castRemote:FireClient(player, "Error", "이미 낚시 중입니다.")
			return
		end

		local flatOffset = Vector3.new(targetPosition.X - root.Position.X, 0, targetPosition.Z - root.Position.Z)
		if flatOffset.Magnitude < 8 or flatOffset.Magnitude > 85 then
			castRemote:FireClient(player, "Error", "8~85 스터드 안쪽 바다를 선택하세요.")
			return
		end
		if targetPosition.Y < -12 or targetPosition.Y > 8 then
			castRemote:FireClient(player, "Error", "바다 표면을 향해 낚싯줄을 던지세요.")
			return
		end

		local now = os.clock()
		if lastCast[player] and now - lastCast[player] < 2 then return end
		lastCast[player] = now

		local state = {
			phase = "Waiting",
			character = character,
			target = targetPosition,
			biteDeadline = 0,
		}
		fishingStates[player] = state
		castRemote:FireClient(player, "CastStarted", targetPosition)
		castRemote:FireClient(player, "Waiting")

		local waitTime = fishingRandom:NextNumber(4, 8)
		task.delay(waitTime, function()
			if fishingStates[player] ~= state then return end
			if not player.Parent or player.Character ~= character or not getEquippedRod(player) then
				cancelFishing(player, "낚싯대를 놓아 낚시가 취소되었습니다.")
				return
			end

			state.phase = "Bite"
			state.biteDeadline = os.clock() + 3.5
			castRemote:FireClient(player, "Bite", 3.5)

			task.delay(3.5, function()
				if fishingStates[player] ~= state or state.phase ~= "Bite" then return end
				fishingStates[player] = nil
				castRemote:FireClient(player, "Missed", "입질을 놓쳤습니다. 다시 시도하세요.")
			end)
		end)

	elseif action == "Hook" then
		local state = fishingStates[player]
		if not state or state.phase ~= "Bite" then return end
		if os.clock() > state.biteDeadline then
			fishingStates[player] = nil
			castRemote:FireClient(player, "Missed", "챔질이 늦었습니다.")
			return
		end
		if player.Character ~= state.character or not getEquippedRod(player) then
			cancelFishing(player, "낚싯대를 놓아 낚시가 취소되었습니다.")
			return
		end

		state.phase = "Fight"
		state.fightStartedAt = os.clock()
		state.fightDeadline = state.fightStartedAt + 18
		castRemote:FireClient(player, "FightStarted", 18)

		task.delay(18, function()
			if fishingStates[player] ~= state or state.phase ~= "Fight" then return end
			fishingStates[player] = nil
			castRemote:FireClient(player, "FightFailed", "물고기가 도망갔습니다.")
		end)

	elseif action == "FightResult" then
		local state = fishingStates[player]
		if not state or state.phase ~= "Fight" then return end
		if typeof(targetPosition) ~= "boolean" then return end
		local elapsed = os.clock() - (state.fightStartedAt or os.clock())
		if elapsed > 18 then return end
		if elapsed < 5 then return end
		if player.Character ~= state.character or not getEquippedRod(player) then
			cancelFishing(player, "낚싯대를 놓아 낚시가 취소되었습니다.")
			return
		end

		fishingStates[player] = nil
		if not targetPosition then
			castRemote:FireClient(player, "FightFailed", "물고기가 도망갔습니다.")
			return
		end

		local fishData = chooseFish()
		local totalFish, totalCoins = addFishToInventory(player, fishData)
		castRemote:FireClient(
			player,
			"Caught",
			fishData.name,
			fishData.rarity,
			fishData.price,
			totalFish,
			totalCoins
		)
	end
end)
