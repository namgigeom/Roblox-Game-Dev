-- 보트 대여와 낚싯대 기본 시스템
-- Server = 서버: 보트 생성, 이동, 낚시 보상처럼 공정성이 필요한 처리를 담당합니다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local dock = Workspace:WaitForChild("GeneratedArchipelago"):WaitForChild("MainIslandDock")
local remoteFolder = ReplicatedStorage:FindFirstChild("FishingRemotes") or Instance.new("Folder")
remoteFolder.Name = "FishingRemotes"
remoteFolder.Parent = ReplicatedStorage

local castRemote = remoteFolder:FindFirstChild("CastFishingLine") or Instance.new("RemoteEvent")
castRemote.Name = "CastFishingLine"
castRemote.Parent = remoteFolder

local boats = {}
local lastCast = {}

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

local function buildBoat(player)
	if boats[player] and boats[player].Parent then
		boats[player]:Destroy()
	end

	local model = Instance.new("Model")
	model.Name = player.Name .. "_RentalBoat"
	model:SetAttribute("OwnerUserId", player.UserId)

	local spawnCFrame = CFrame.new(194, 1.2, 18) * CFrame.Angles(0, math.rad(90), 0)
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

	local yaw = math.rad(90)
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
local rentalPost = Instance.new("Part")
rentalPost.Name = "BoatRentalPromptPost"
rentalPost.Size = Vector3.new(1, 4, 1)
rentalPost.Position = Vector3.new(222, 7, 0)
rentalPost.Anchored = true
rentalPost.Transparency = 1
rentalPost.CanCollide = false
rentalPost.Parent = dock

local prompt = Instance.new("ProximityPrompt")
prompt.Name = "RentBoatPrompt"
prompt.ActionText = "보트 대여"
prompt.ObjectText = "BOAT RENTAL"
prompt.KeyboardKeyCode = Enum.KeyCode.E
prompt.HoldDuration = 0.5
prompt.MaxActivationDistance = 12
prompt.Parent = rentalPost
prompt.Triggered:Connect(buildBoat)

local function giveRod(player)
	local backpack = player:WaitForChild("Backpack")
	if backpack:FindFirstChild("BasicFishingRod") or (player.Character and player.Character:FindFirstChild("BasicFishingRod")) then return end
	local tool = Instance.new("Tool")
	tool.Name = "BasicFishingRod"
	tool.ToolTip = "바다를 향해 클릭해 낚싯줄을 던지세요."
	tool.RequiresHandle = true
	tool.CanBeDropped = false

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Shape = Enum.PartType.Cylinder
	handle.Size = Vector3.new(0.24, 4.8, 0.24)
	handle.CFrame = CFrame.Angles(0, 0, math.rad(90))
	handle.Color = Color3.fromRGB(125, 82, 45)
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local function rodDetail(name, size, cframe, color, material, shape)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = cframe
		part.Color = color
		part.Material = material
		part.Anchored = false
		part.CanCollide = false
		part.Massless = true
		if shape then part.Shape = shape end
		part.Parent = tool
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = handle
		return part
	end

	-- 손잡이 가죽 그립과 금속 릴(reel, 낚싯줄 감개).
	rodDetail("CorkGrip", Vector3.new(0.48, 1.25, 0.48), CFrame.new(0, -1.55, 0),
		Color3.fromRGB(176, 133, 83), Enum.Material.Wood, Enum.PartType.Cylinder)
	rodDetail("ReelStem", Vector3.new(0.18, 0.85, 0.18), CFrame.new(0.22, -0.65, 0),
		Color3.fromRGB(75, 76, 73), Enum.Material.Metal, Enum.PartType.Cylinder)
	rodDetail("ReelSpool", Vector3.new(0.72, 0.42, 0.72), CFrame.new(0.38, -0.35, 0),
		Color3.fromRGB(48, 57, 60), Enum.Material.Metal, Enum.PartType.Cylinder)
	rodDetail("ReelHub", Vector3.new(0.28, 0.18, 0.28), CFrame.new(0.78, -0.35, 0),
		Color3.fromRGB(180, 145, 85), Enum.Material.Metal, Enum.PartType.Cylinder)
	rodDetail("ReelHandleArm", Vector3.new(0.12, 0.65, 0.12), CFrame.new(0.82, -0.68, 0),
		Color3.fromRGB(75, 76, 73), Enum.Material.Metal, Enum.PartType.Cylinder)
	rodDetail("ReelKnob", Vector3.new(0.25, 0.35, 0.25), CFrame.new(0.82, -0.98, 0),
		Color3.fromRGB(119, 77, 43), Enum.Material.Wood, Enum.PartType.Cylinder)

	-- 끝으로 갈수록 가늘어지는 낚싯대 마디와 줄 가이드.
	for index = 1, 4 do
		local y = 0.15 + index * 0.72
		local thickness = 0.19 - index * 0.027
		rodDetail("RodSection", Vector3.new(thickness, 1.0, thickness), CFrame.new(0, y, 0),
			index % 2 == 0 and Color3.fromRGB(145, 101, 57) or Color3.fromRGB(113, 77, 44),
			Enum.Material.Wood, Enum.PartType.Cylinder)
		rodDetail("LineGuide", Vector3.new(0.12, 0.12, 0.12), CFrame.new(0, y + 0.5, 0),
			Color3.fromRGB(190, 174, 133), Enum.Material.Metal, Enum.PartType.Ball)
	end
	rodDetail("RodTip", Vector3.new(0.07, 0.85, 0.07), CFrame.new(0, 3.55, 0),
		Color3.fromRGB(195, 159, 103), Enum.Material.Wood, Enum.PartType.Cylinder)
	tool.Parent = backpack
end

Players.PlayerAdded:Connect(function(player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player
	local fish = Instance.new("IntValue")
	fish.Name = "Fish"
	fish.Value = 0
	fish.Parent = leaderstats
	giveRod(player)
	player.CharacterAdded:Connect(function()
		task.wait(0.5)
		giveRod(player)
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	if boats[player] then boats[player]:Destroy() end
	boats[player] = nil
	lastCast[player] = nil
end)

castRemote.OnServerEvent:Connect(function(player, targetPosition)
	if typeof(targetPosition) ~= "Vector3" then return end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or (targetPosition - root.Position).Magnitude > 85 then return end
	if targetPosition.Y > 8 or targetPosition.Y < -12 then return end
	local now = os.clock()
	if lastCast[player] and now - lastCast[player] < 5 then return end
	lastCast[player] = now

	local tool = character:FindFirstChild("BasicFishingRod")
	if not tool then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end

	task.delay(3, function()
		if not player.Parent or not character.Parent then return end
		local fishStat = player:FindFirstChild("leaderstats") and player.leaderstats:FindFirstChild("Fish")
		if fishStat then
			fishStat.Value += 1
			castRemote:FireClient(player, "Caught", fishStat.Value)
		end
	end)
end)
