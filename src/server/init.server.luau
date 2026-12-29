-- 기본 바다와 물리용 Terrain 물 생성
-- 화면에 보이는 커스텀 파도는 StarterPlayerScripts의 클라이언트 스크립트가 담당합니다.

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

-- 이전 버전의 평평한 Part 바다를 제거합니다.
local oldOcean = Workspace:FindFirstChild("Ocean")
if oldOcean then
	oldOcean:Destroy()
end

-- Terrain 물은 물리/수영 판정용으로 유지합니다.
-- 커스텀 파도 표면과 겹쳐 보이는 기본 물결은 약하게 설정합니다.
Terrain.WaterColor = Color3.fromRGB(18, 92, 135)
Terrain.WaterTransparency = 0.28
Terrain.WaterReflectance = 0.08
Terrain.WaterWaveSize = 0.08
Terrain.WaterWaveSpeed = 8

Terrain:FillBlock(
	CFrame.new(0, -4, 0),
	Vector3.new(2048, 8, 2048),
	Enum.Material.Water
)

print("물리용 Terrain 바다가 준비되었습니다.")
