-- 낚싯대 입력, 낚시 HUD, 낚싯줄/찌의 로컬 시각 효과를 처리합니다.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("FishingRemotes"):WaitForChild("CastFishingLine")

local activeFishing = false
local lineBobber = nil
local lineBeam = nil
local lineOrigin = nil

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "FishingHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 20
screenGui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "StatusPanel"
panel.AnchorPoint = Vector2.new(0.5, 0)
panel.Position = UDim2.new(0.5, 0, 0.08, 0)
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
hookButton.Position = UDim2.new(0.5, 0, 0.88, 0)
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

local function setStatus(message)
	statusLabel.Text = message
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
if player.Character then
	watch(player.Character)
end
player.CharacterAdded:Connect(function(character)
	watch(character)
	clearFishingLine()
	activeFishing = false
	hookButton.Visible = false
	setStatus("낚싯대를 장착하고 바다를 클릭하세요.")
end)

hookButton.Activated:Connect(function()
	if activeFishing and hookButton.Visible then
		hookButton.Visible = false
		setStatus("챔질!")
		remote:FireServer("Hook")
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
	elseif kind == "Caught" then
		activeFishing = false
		hookButton.Visible = false
		clearFishingLine()
		local fishName, rarity, price, totalFish, totalCoins = table.unpack(args)
		setStatus(string.format(
			"%s 획득! [%s] +%d 코인  |  보유 물고기 %d마리 · 코인 %d",
			tostring(fishName),
			tostring(rarity),
			tonumber(price) or 0,
			tonumber(totalFish) or 0,
			tonumber(totalCoins) or 0
		))
	elseif kind == "Missed" then
		activeFishing = false
		hookButton.Visible = false
		clearFishingLine()
		setStatus(args[1] or "입질을 놓쳤습니다.")
	elseif kind == "Cancelled" then
		activeFishing = false
		hookButton.Visible = false
		clearFishingLine()
		setStatus(args[1] or "낚시가 취소되었습니다.")
	elseif kind == "Error" then
		setStatus(args[1] or "낚시할 수 없습니다.")
	end
end)
