-- 기본 바다와 흩어진 섬 생성
-- Terrain 물은 물리/수영 판정용으로 유지하고, 섬은 Terrain 지형으로 만듭니다.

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

-- 바다 설정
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

-- 섬 배치 데이터
-- x, z는 섬 중심 위치이며 radius는 섬의 대략적인 크기입니다.
-- 원점에는 시작 지점을 고려한 큰 섬, 주변에는 간격을 둔 작은 섬을 배치합니다.
local islands = {
	{name = "MainIsland", x = 0, z = 0, radius = 58, height = 1.0},
	{name = "Island_East", x = 370, z = -180, radius = 34, height = 0.82},
	{name = "Island_West", x = -390, z = 170, radius = 30, height = 0.78},
	{name = "Island_North", x = 120, z = 470, radius = 27, height = 0.72},
	{name = "Island_SouthWest", x = -470, z = -420, radius = 36, height = 0.88},
	{name = "Island_SouthEast", x = 520, z = 360, radius = 25, height = 0.70},
	{name = "Island_FarSouth", x = -100, z = -650, radius = 23, height = 0.68},
}

local function fillIsland(island)
	local center = Vector3.new(island.x, 0, island.z)
	local radius = island.radius
	local heightScale = island.height

	-- 바닷속까지 이어지는 모래 기반과 해변 외곽을 만듭니다.
	Terrain:FillBall(
		center + Vector3.new(0, -radius * 0.45, 0),
		radius,
		Enum.Material.Sand
	)

	-- 좌우로 작은 모래 덩어리를 더해 완벽한 원형을 피합니다.
	Terrain:FillBall(
		center + Vector3.new(radius * 0.48, -radius * 0.48, radius * 0.12),
		radius * 0.58,
		Enum.Material.Sand
	)
	Terrain:FillBall(
		center + Vector3.new(-radius * 0.42, -radius * 0.50, -radius * 0.18),
		radius * 0.52,
		Enum.Material.Sand
	)

	-- 해변보다 조금 높고 안쪽에 잔디 지형을 올립니다.
	local grassRadius = radius * 0.78
	local grassCenterY = -radius * 0.12 + radius * 0.06 * heightScale
	Terrain:FillBall(
		center + Vector3.new(0, grassCenterY, 0),
		grassRadius,
		Enum.Material.Grass
	)
	Terrain:FillBall(
		center + Vector3.new(radius * 0.30, grassCenterY + 2, radius * 0.18),
		grassRadius * 0.58,
		Enum.Material.Grass
	)
	Terrain:FillBall(
		center + Vector3.new(-radius * 0.28, grassCenterY + 1, -radius * 0.22),
		grassRadius * 0.52,
		Enum.Material.Grass
	)

	-- 중앙 뒤쪽에 낮은 바위 언덕을 만들어 섬마다 입체감을 줍니다.
	Terrain:FillBall(
		center + Vector3.new(-radius * 0.08, radius * 0.48 * heightScale, -radius * 0.12),
		radius * 0.30,
		Enum.Material.Rock
	)

	-- 작은 바위 노출부를 섬 가장자리 일부에 배치합니다.
	Terrain:FillBall(
		center + Vector3.new(radius * 0.58, -radius * 0.02, -radius * 0.12),
		radius * 0.16,
		Enum.Material.Rock
	)
end

for _, island in ipairs(islands) do
	fillIsland(island)
	print("섬 생성:", island.name)
end

print("바다와 흩어진 섬 7개가 생성되었습니다.")
