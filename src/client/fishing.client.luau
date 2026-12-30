-- 낚싯대 입력, 낚시 HUD, 찌/낚싯줄 및 스타듀밸리식 낚시 미니게임을 처리합니다.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("FishingRemotes"):WaitForChild("CastFishingLine")

local activeFishing = false
local minigameActive = false
local holding = false
local lineBobber = nil
local lineBeam = nil
local lineOrigin = nil
local minigameConnection = nil
local barBottom = 0.08
local fishPosition = 0.5
local fishVelocity = 0.2
local progress = 0
local timeLeft = 18
local directionChangeAt = 0

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "FishingHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 20
screenGui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "StatusPanel"
panel.AnchorPoint = Vector2.new(0.5, 0)
panel.Position = UDim2.new(0.5, 0, 0.06, 0)
panel.Size = UDim2.fromOffset(360, 58)
panel.BackgroundColor3 = Color3.fromRGB(16, 35, 48)
panel.BackgroundTransparency = 0.12
panel.BorderSizePixel = 0
panel.Visible = true
panel.Parent = screenGui

local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 12)
panelCorner.Parent = panel

local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "Status"
statusLabel.BackgroundTransparency = 1
statusLabel.Position = UDim2.fromOffset(12, 4)
statusLabel.Size = UDim2.new(1, -24, 1, -8)
statusLabel.Font = Enum.Font.GothamBold
statusLabel.Text = "낚싯대를 장착하고 바다를 클릭하세요."
statusLabel.TextColor3 = Color3.fromRGB(245, 239, 220)
statusLabel.TextSize = 16
statusLabel.TextWrapped = true
statusLabel.Parent = panel

local hookButton = Instance.new("TextButton")
hookButton.Name = "HookButton"
hookButton.AnchorPoint = Vector2.new(0.5, 1)
hookButton.Position = UDim2.new(0.5, 0, 0.9, 0)
hookButton.Size = UDim2.fromOffset(190, 62)
hookButton.BackgroundColor3 = Color3.fromRGB(221, 151, 62)
hookButton.BorderSizePixel = 0
hookButton.Font = Enum.Font.GothamBlack
hookButton.Text = "챔질!"
hookButton.TextColor3 = Color3.fromRGB(35, 31, 24)
hookButton.TextSize = 23
hookButton.Visible = false
hookButton.Parent = screenGui

local buttonCorner = Instance.new("UICorner")
buttonCorner.CornerRadius = UDim.new(0, 14)
buttonCorner.Parent = hookButton

local gameFrame = Instance.new("Frame")
gameFrame.Name = "FishingMinigame"
gameFrame.AnchorPoint = Vector2.new(0.5, 0.5)
gameFrame.Position = UDim2.new(0.5, 0, 0.53, 0)
gameFrame.Size = UDim2.fromOffset(92, 330)
gameFrame.BackgroundTransparency = 1
gameFrame.Visible = false
gameFrame.Parent = screenGui

local track = Instance.new("Frame")
track.Name = "Track"
track.Position = UDim2.fromOffset(14, 0)
track.Size = UDim2.new(1, -28, 1, -48)
track.BackgroundColor3 = Color3.fromRGB(31, 43, 48)
track.BorderSizePixel = 0
track.ClipsDescendants = true
track.Parent = gameFrame

local trackCorner = Instance.new("UICorner")
trackCorner.CornerRadius = UDim.new(0, 9)
trackCorner.Parent = track

local trackStroke = Instance.new("UIStroke")
trackStroke.Color = Color3.fromRGB(224, 214, 187)
trackStroke.Thickness = 2
trackStroke.Parent = track

local catchBar = Instance.new("Frame")
catchBar.Name = "CatchBar"
catchBar.AnchorPoint = Vector2.new(0.5, 1)
catchBar.Position = UDim2.new(0.5, 0, 0.92, 0)
catchBar.Size = UDim2.new(1, -8, 0.24, 0)
catchBar.BackgroundColor3 = Color3.fromRGB(79, 190, 119)
catchBar.BackgroundTransparency = 0.08
catchBar.BorderSizePixel = 0
catchBar.Parent = track

local catchCorner = Instance.new("UICorner")
catchCorner.CornerRadius = UDim.new(0, 6)
catchCorner.Parent = catchBar

local fishMarker = Instance.new("Frame")
fishMarker.Name = "FishMarker"
fishMarker.AnchorPoint = Vector2.new(0.5, 0.5)
fishMarker.Position = UDim2.new(0.5, 0, 0.5, 0)
fishMarker.Size = UDim2.new(1, -10, 0, 13)
fishMarker.BackgroundColor3 = Color3.fromRGB(255, 220, 112)
fishMarker.BorderSizePixel = 0
fishMarker.Parent = track

local fishCorner = Instance.new("UICorner")
fishCorner.CornerRadius = UDim.new(1, 0)
fishCorner.Parent = fishMarker

local progressBack = Instance.new("Frame")
progressBack.Name = "ProgressBack"
progressBack.Position = UDim2.new(0, 0, 1, -34)
progressBack.Size = UDim2.new(1, 0, 0, 12)
progressBack.BackgroundColor3 = Color3.fromRGB(42, 49, 51)
progressBack.BorderSizePixel = 0
progressBack.Parent = gameFrame

local progressFill = Instance.new("Frame")
progressFill.Name = "ProgressFill"
progressFill.Size = UDim2.new(0, 0, 1, 0)
progressFill.BackgroundColor3 = Color3.fromRGB(88, 210, 132)
progressFill.BorderSizePixel = 0
progressFill.Parent = progressBack

local holdButton = Instance.new("TextButton")
holdButton.Name = "HoldButton"
holdButton.AnchorPoint = Vector2.new(0.5, 1)
holdButton.Position = UDim2.new(0.5, 0, 0.94, 0)
holdButton.Size = UDim2.fromOffset(230, 62)
holdButton.BackgroundColor3 = Color3.fromRGB(73, 153, 108)
holdButton.BorderSizePixel = 0
holdButton.Font = Enum.Font.GothamBlack
holdButton.Text = "누르고 유지"
holdButton.TextColor3 = Color3.fromRGB(255, 255, 255)
holdButton.TextSize = 21
holdButton.Visible = false
holdButton.Parent = screenGui

local holdCorner = Instance.new("UICorner")
holdCorner.CornerRadius = UDim.new(0, 14)
holdCorner.Parent = holdButton

local function setStatus(message)
	statusLabel.Text = message
end

local function clearFishingLine()
	if lineBeam then
		lineBeam:Destroy()
		lineBeam = nil
	end
	if lineOrigin then
		lineOrigin:Destroy()
		lineOrigin = nil
	end
	if lineBobber then
		lineBobber:Destroy()
		lineBobber = nil
	end
end

local function createFishingLine(targetPosition)
	clearFishingLine()

	local character = player.Character
	local rod = character and character:FindFirstChild("BasicFishingRod")
	local handle = rod and rod:FindFirstChild("Handle")
	if not handle then return end

	lineOrigin = Instance.new("Attachment")
	lineOrigin.Name = "LocalFishingLineOrigin"
	lineOrigin.Position = Vector3.new(0, 2.1, 0)
	lineOrigin.Parent = handle

	lineBobber = Instance.new("Part")
	lineBobber.Name = "LocalFishingBobber"
	lineBobber.Shape = Enum.PartType.Ball
	lineBobber.Size = Vector3.new(0.38, 0.38, 0.38)
	lineBobber.Position = targetPosition + Vector3.new(0, 0.55, 0)
	lineBobber.Anchored = true
	lineBobber.CanCollide = false
	lineBobber.CanTouch = false
	lineBobber.CanQuery = false
	lineBobber.CastShadow = false
	lineBobber.Material = Enum.Material.SmoothPlastic
	lineBobber.Color = Color3.fromRGB(235, 91, 62)
	lineBobber.Parent = Workspace

	local bobberAttachment = Instance.new("Attachment")
	bobberAttachment.Name = "LineEnd"
	bobberAttachment.Parent = lineBobber

	lineBeam = Instance.new("Beam")
	lineBeam.Name = "LocalFishingLine"
	lineBeam.Attachment0 = lineOrigin
	lineBeam.Attachment1 = bobberAttachment
	lineBeam.Width0 = 0.025
	lineBeam.Width1 = 0.018
	lineBeam.FaceCamera = true
	lineBeam.Color = ColorSequence.new(Color3.fromRGB(235, 229, 208))
	lineBeam.LightEmission = 0.15
	lineBeam.Parent = lineBobber
end

local function finishMinigame(success)
	if not minigameActive then return end
	minigameActive = false
	holding = false
	holdButton.Visible = false
	gameFrame.Visible = false
	if minigameConnection then
		minigameConnection:Disconnect()
		minigameConnection = nil
	end
	setStatus(success and "물고기를 끌어올리는 중..." or "물고기가 도망갔습니다.")
	remote:FireServer("FightResult", success)
end

local function startMinigame(duration)
	minigameActive = true
	holding = false
	progress = 0
	barBottom = 0.08
	fishPosition = 0.55
	fishVelocity = 0.25
	timeLeft = duration or 18
	directionChangeAt = os.clock() + 0.8
	gameFrame.Visible = true
	holdButton.Visible = true
	hookButton.Visible = false
	holdButton.Text = "누르고 유지"
	progressFill.Size = UDim2.new(0, 0, 1, 0)
	setStatus("초록 칸 안에 물고기를 유지하세요!")

	if minigameConnection then
		minigameConnection:Disconnect()
	end

	minigameConnection = RunService.RenderStepped:Connect(function(dt)
		if not minigameActive then return end
		timeLeft -= dt

		if holding then
			barBottom = math.min(0.76, barBottom + dt * 0.82)
		else
			barBottom = math.max(0, barBottom - dt * 0.48)
		end

		if os.clock() >= directionChangeAt then
			local speed = math.random(25, 65) / 100
			fishVelocity = (math.random(0, 1) == 0 and -1 or 1) * speed
			if math.random() < 0.22 then
				fishVelocity *= 1.45
			end
			directionChangeAt = os.clock() + math.random(45, 110) / 100
		end

		fishPosition += fishVelocity * dt
		if fishPosition > 0.96 then
			fishPosition = 0.96
			fishVelocity = -math.abs(fishVelocity)
		elseif fishPosition < 0.04 then
			fishPosition = 0.04
			fishVelocity = math.abs(fishVelocity)
		end

		local barHeight = 0.24
		local inside = fishPosition >= barBottom and fishPosition <= barBottom + barHeight
		if inside then
			progress = math.min(1, progress + dt * 0.34)
		else
			progress = math.max(0, progress - dt * 0.20)
		end

		catchBar.Position = UDim2.new(0.5, 0, 1 - barBottom, 0)
		fishMarker.Position = UDim2.new(0.5, 0, 1 - fishPosition, 0)
		progressFill.Size = UDim2.new(progress, 0, 1, 0)

		if progress >= 1 then
			finishMinigame(true)
		elseif timeLeft <= 0 then
			finishMinigame(false)
		end
	end)
end

local function connectTool(tool)
	if not tool:IsA("Tool") or tool.Name ~= "BasicFishingRod" then return end
	if tool:GetAttribute("FishingInputConnected") then return end
	tool:SetAttribute("FishingInputConnected", true)

	tool.Activated:Connect(function()
		if activeFishing then return end
		local mouse = player:GetMouse()
		if mouse and mouse.Hit then
			remote:FireServer("Cast", mouse.Hit.Position)
		end
	end)
end

local function watch(container)
	for _, child in ipairs(container:GetChildren()) do
		connectTool(child)
	end
	container.ChildAdded:Connect(connectTool)
end

watch(player:WaitForChild("Backpack"))
if player.Character then watch(player.Character) end
player.CharacterAdded:Connect(function(character)
	watch(character)
	clearFishingLine()
	activeFishing = false
	minigameActive = false
	holding = false
	hookButton.Visible = false
	holdButton.Visible = false
	gameFrame.Visible = false
	if minigameConnection then
		minigameConnection:Disconnect()
		minigameConnection = nil
	end
	setStatus("낚싯대를 장착하고 바다를 클릭하세요.")
end)

hookButton.Activated:Connect(function()
	if activeFishing and hookButton.Visible then
		hookButton.Visible = false
		setStatus("물고기와 힘겨루기 시작!")
		remote:FireServer("Hook")
	end
end)

holdButton.InputBegan:Connect(function(input)
	if minigameActive and (input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch) then
		holding = true
		holdButton.BackgroundColor3 = Color3.fromRGB(45, 112, 79)
	end
end)

holdButton.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		holding = false
		holdButton.BackgroundColor3 = Color3.fromRGB(73, 153, 108)
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if minigameActive and input.KeyCode == Enum.KeyCode.Space then
		holding = true
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Space then
		holding = false
	end
end)

remote.OnClientEvent:Connect(function(kind, ...)
	local args = {...}

	if kind == "CastStarted" then
		activeFishing = true
		createFishingLine(args[1])
		setStatus("낚싯줄을 던졌습니다. 입질을 기다리세요.")
	elseif kind == "Waiting" then
		activeFishing = true
		hookButton.Visible = false
		setStatus("물고기가 미끼를 물 때까지 기다리는 중...")
	elseif kind == "Bite" then
		activeFishing = true
		hookButton.Visible = true
		setStatus("입질! 지금 챔질하세요!")
	elseif kind == "FightStarted" then
		activeFishing = true
		startMinigame(args[1])
	elseif kind == "Caught" then
		activeFishing = false
		minigameActive = false
		hookButton.Visible = false
		holdButton.Visible = false
		gameFrame.Visible = false
		clearFishingLine()
		if minigameConnection then
			minigameConnection:Disconnect()
			minigameConnection = nil
		end
		local fishName, rarity, price, totalFish, totalCoins = table.unpack(args)
		setStatus(string.format(
			"%s 획득! [%s] +%d 코인  |  보유 물고기 %d마리 · 코인 %d",
			tostring(fishName),
			tostring(rarity),
			tonumber(price) or 0,
			tonumber(totalFish) or 0,
			tonumber(totalCoins) or 0
		))
	elseif kind == "FightFailed" or kind == "Missed" then
		activeFishing = false
		minigameActive = false
		hookButton.Visible = false
		holdButton.Visible = false
		gameFrame.Visible = false
		clearFishingLine()
		if minigameConnection then
			minigameConnection:Disconnect()
			minigameConnection = nil
		end
		setStatus(args[1] or "낚시에 실패했습니다.")
	elseif kind == "Cancelled" then
		activeFishing = false
		minigameActive = false
		holding = false
		hookButton.Visible = false
		holdButton.Visible = false
		gameFrame.Visible = false
		clearFishingLine()
		if minigameConnection then
			minigameConnection:Disconnect()
			minigameConnection = nil
		end
		setStatus(args[1] or "낚시가 취소되었습니다.")
	elseif kind == "Error" then
		setStatus(args[1] or "낚시할 수 없습니다.")
	end
end)
