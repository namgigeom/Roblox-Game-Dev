-- 기본 바다와 물결 생성
-- 서버에서 한 번 실행되어 모든 플레이어에게 같은 바다를 보여줍니다.

local Workspace = game:GetService("Workspace")
local Terrain = Workspace.Terrain

-- Rojo 기본 프로젝트에 포함된 회색 바닥판을 숨깁니다.
local baseplate = Workspace:FindFirstChild("Baseplate")
if baseplate then
	baseplate.Transparency = 1
	baseplate.CanCollide = false
	baseplate.CanTouch = false
	baseplate.CanQuery = false
end

-- 이전에 만들었던 파란색 Part 바다를 제거합니다.
local oldOcean = Workspace:FindFirstChild("Ocean")
if oldOcean then
	oldOcean:Destroy()
end

-- 실제 물결이 움직이는 Terrain 물의 모양과 움직임을 설정합니다.
Terrain.WaterColor = Color3.fromRGB(18, 92, 135)
Terrain.WaterTransparency = 0.22
Terrain.WaterReflectance = 0.12
Terrain.WaterWaveSize = 0.28
Terrain.WaterWaveSpeed = 16

-- 바다의 부피를 채웁니다.
-- 중심은 y=-4, 높이는 8이므로 물 표면은 대략 y=0에 위치합니다.
Terrain:FillBlock(
	CFrame.new(0, -4, 0),
	Vector3.new(2048, 8, 2048),
	Enum.Material.Water
)

print("실제 물결이 움직이는 바다가 생성되었습니다.")
