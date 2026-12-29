-- 바다, 멀리 떨어진 섬들, 메인 섬 부두와 리스폰 지점 생성
-- Terrain 물은 물리/수영 판정용이며, 화면의 파도는 클라이언트 스크립트가 담당합니다.

local Workspace = game:GetService("Workspace")
local Terrain = Workspace.Terrain

local OCEAN_SIZE = 16384 -- 섬 주변을 훨씬 넘어서는 넓은 바다 영역
local CLEANUP_SIZE = 2048 -- 기존 생성 지형이 있던 중앙 구역만 정리
local OCEAN_CENTER_Y = -4
local OCEAN_DEPTH = 8

-- 기본 Baseplate 숨기기
local baseplate = Workspace:FindFirstChild("Baseplate")
if baseplate then
	baseplate.Transparency = 1
	baseplate.CanCollide = false
	baseplate.CanTouch = false
	baseplate.CanQuery = false
end

-- 이전 실행에서 만든 섬/부두 모델 제거
local oldMap = Workspace:FindFirstChild("GeneratedArchipelago")
if oldMap then
	oldMap:Destroy()
end

-- 현재 프로젝트의 절차 생성 지형(기존 섬 포함)을 정리한 뒤 바다를 다시 채웁니다.
-- 새 섬 위치가 이전 위치와 겹치지 않으므로 이전 섬 잔여물이 남지 않게 합니다.
Terrain:FillBlock(
	CFrame.new(0, 0, 0),
	Vector3.new(CLEANUP_SIZE, 160, CLEANUP_SIZE),
	Enum.Material.Air
)

Terrain.WaterColor = Color3.fromRGB(18, 92, 135)
Terrain.WaterTransparency = 0.28
Terrain.WaterReflectance = 0.08
Terrain.WaterWaveSize = 0.08
Terrain.WaterWaveSpeed = 8

Terrain:FillBlock(
	CFrame.new(0, OCEAN_CENTER_Y, 0),
	Vector3.new(OCEAN_SIZE, OCEAN_DEPTH, OCEAN_SIZE),
	Enum.Material.Water
)

local mapFolder = Instance.new("Folder")
mapFolder.Name = "GeneratedArchipelago"
mapFolder.Parent = Workspace

-- 섬 사이의 바다를 넓게 확보했습니다.
-- 중앙 섬에서 다른 섬까지는 대략 650~1,200 스터드 거리입니다.
local islands = {
	{name = "MainIsland", x = 0, z = 0, radius = 58, height = 1.0},
	{name = "Island_East", x = 760, z = -220, radius = 34, height = 0.82},
	{name = "Island_West", x = -790, z = 260, radius = 30, height = 0.78},
	{name = "Island_North", x = 180, z = 850, radius = 27, height = 0.72},
	{name = "Island_SouthWest", x = -790, z = -740, radius = 36, height = 0.88},
	{name = "Island_SouthEast", x = 820, z = 690, radius = 25, height = 0.70},
	{name = "Island_FarSouth", x = -160, z = -900, radius = 23, height = 0.68},
}

local function fillIsland(island)
	local center = Vector3.new(island.x, 0, island.z)
	local radius = island.radius
	local heightScale = island.height

	Terrain:FillBall(
		center + Vector3.new(0, -radius * 0.45, 0),
		radius,
		Enum.Material.Sand
	)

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

	Terrain:FillBall(
		center + Vector3.new(-radius * 0.08, radius * 0.48 * heightScale, -radius * 0.12),
		radius * 0.30,
		Enum.Material.Rock
	)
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

-- 메인 섬 동쪽 해안에서 바다 쪽(+X 방향)으로 이어지는 나무 부두
local dockFolder = Instance.new("Model")
dockFolder.Name = "MainIslandDock"
dockFolder.Parent = mapFolder

local woodColor = Color3.fromRGB(112, 78, 48)
local darkWoodColor = Color3.fromRGB(76, 52, 34)
local deckY = 20
local dockWidth = 18
local dockStartX = 42
local dockEndX = 190
local plankLength = 12

for x = dockStartX, dockEndX, plankLength do
	local plank = Instance.new("Part")
	plank.Name = "DockPlank"
	plank.Size = Vector3.new(plankLength - 0.25, 1.2, dockWidth)
	plank.Position = Vector3.new(x, deckY, 0)
	plank.Anchored = true
	plank.Material = Enum.Material.WoodPlanks
	plank.Color = woodColor
	plank.TopSurface = Enum.SurfaceType.Smooth
	plank.BottomSurface = Enum.SurfaceType.Smooth
	plank.Parent = dockFolder
end

-- 부두 아래를 받치는 기둥
for x = 48, 180, 24 do
	for _, z in ipairs({-7, 7}) do
		local post = Instance.new("Part")
		post.Name = "DockSupport"
		post.Size = Vector3.new(2.2, 22, 2.2)
		post.Position = Vector3.new(x, 9, z)
		post.Anchored = true
		post.Material = Enum.Material.Wood
		post.Color = darkWoodColor
		post.Parent = dockFolder
	end
end

-- 부두 끝에 배를 묶을 수 있는 짧은 계류 기둥
for _, z in ipairs({-7, 7}) do
	local mooringPost = Instance.new("Part")
	mooringPost.Name = "MooringPost"
	mooringPost.Size = Vector3.new(3, 5, 3)
	mooringPost.Position = Vector3.new(dockEndX - 4, deckY + 2.5, z)
	mooringPost.Anchored = true
	mooringPost.Material = Enum.Material.Wood
	mooringPost.Color = darkWoodColor
	mooringPost.Parent = dockFolder
end

-- 이전에 섬 안쪽에 남아 있는 SpawnLocation을 모두 제거합니다.
-- 부두 스폰 하나만 남겨야 Roblox가 다른 스폰 지점을 선택하지 않습니다.
for _, descendant in ipairs(Workspace:GetDescendants()) do
	if descendant:IsA("SpawnLocation") then
		descendant:Destroy()
	end
end

-- 섬 해안에서 충분히 떨어진 부두 바깥쪽에 리스폰 지점 배치
local spawn = Instance.new("SpawnLocation")
spawn.Name = "IslandDockSpawn"
spawn.Size = Vector3.new(8, 1, 8)
spawn.Position = Vector3.new(110, deckY + 1.1, 0)
spawn.Anchored = true
spawn.Neutral = true
spawn.Duration = 0
spawn.Material = Enum.Material.WoodPlanks
spawn.Color = Color3.fromRGB(164, 126, 78)
spawn.TopSurface = Enum.SurfaceType.Smooth
spawn.BottomSurface = Enum.SurfaceType.Smooth
spawn.Parent = dockFolder

print("섬 7개, 메인 부두, 부두 리스폰 지점 생성 완료.")
