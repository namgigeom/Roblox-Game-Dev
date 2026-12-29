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
	local hull = makePart(model, "Hull", Vector3.new(14, 1.5, 7), spawnCFrame, Color3.fromRGB(91, 57, 35), Enum.Material.WoodPlanks)
	hull.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.25, 0.05, 1, 1)
	model.PrimaryPart = hull

	for _, side in ipairs({-1, 1}) do
		local rail = makePart(model, "SideRail", Vector3.new(14, 2.2, 0.55), spawnCFrame * CFrame.new(0, 1.25, side * 3.25), Color3.fromRGB(119, 77, 45), Enum.Material.Wood)
		weldTo(hull, rail)
	end
	local bow = makePart(model, "Bow", Vector3.new(3, 1.5, 7), spawnCFrame * CFrame.new(7.5, 0, 0), Color3.fromRGB(119, 77, 45), Enum.Material.Wood)
	weldTo(hull, bow)

	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2.5, 1, 2.5)
	seat.CFrame = spawnCFrame * CFrame.new(-2, 1.4, 0)
	seat.Color = Color3.fromRGB(55, 61, 66)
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

	local promptPart = makePart(model, "BoatNameplate", Vector3.new(0.2, 0.2, 0.2), spawnCFrame * CFrame.new(0, 3, 0), Color3.new(1,1,1), Enum.Material.SmoothPlastic)
	promptPart.Transparency = 1
	promptPart.CanCollide = false
	weldTo(hull, promptPart)

	model.Parent = Workspace
	-- 임시 부력: 실제 파도 부력 전 단계로 선체가 중력 때문에 가라앉지 않게 지지합니다.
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
	handle.Size = Vector3.new(0.22, 4.2, 0.22)
	handle.Color = Color3.fromRGB(116, 77, 43)
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local grip = Instance.new("Part")
	grip.Name = "Grip"
	grip.Size = Vector3.new(0.34, 1.1, 0.34)
	grip.Color = Color3.fromRGB(48, 49, 52)
	grip.Material = Enum.Material.Rubber
	grip.CanCollide = false
	grip.Massless = true
	grip.CFrame = handle.CFrame * CFrame.new(0, -1.35, 0)
	grip.Parent = tool
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = grip
	weld.Parent = handle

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
