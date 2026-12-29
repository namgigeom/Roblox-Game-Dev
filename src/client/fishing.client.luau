-- 낚싯대 입력 처리: 마우스로 바다를 클릭하면 서버에 낚시 시도를 요청합니다.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("FishingRemotes"):WaitForChild("CastFishingLine")

local function connectTool(tool)
	if not tool:IsA("Tool") or tool.Name ~= "BasicFishingRod" then return end
	if tool:GetAttribute("FishingInputConnected") then return end
	tool:SetAttribute("FishingInputConnected", true)

	tool.Activated:Connect(function()
		local mouse = player:GetMouse()
		if mouse and mouse.Hit then
			remote:FireServer(mouse.Hit.Position)
		end
	end)
end

local function watch(container)
	for _, child in ipairs(container:GetChildren()) do connectTool(child) end
	container.ChildAdded:Connect(connectTool)
end

watch(player:WaitForChild("Backpack"))
if player.Character then watch(player.Character) end
player.CharacterAdded:Connect(watch)

remote.OnClientEvent:Connect(function(kind, amount)
	if kind == "Caught" then
		print("물고기 획득! 현재 보유:", amount)
	end
end)
