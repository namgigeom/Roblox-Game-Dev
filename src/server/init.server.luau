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
Terrain.WaterReflectance = 1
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
	{name = "MainIsland", x = 0, z = 0, radius = 85, height = 1.05},
	{name = "Island_East", x = 760, z = -220, radius = 34, height = 0.82},
	{name = "Island_West", x = -790, z = 260, radius = 30, height = 0.78},
	{name = "Island_North", x = 180, z = 850, radius = 27, height = 0.72},
	{name = "Island_SouthWest", x = -790, z = -740, radius = 36, height = 0.88},
	{name = "Island_SouthEast", x = 820, z = 690, radius = 25, height = 0.70},
	{name = "Island_FarSouth", x = -160, z = -900, radius = 23, height = 0.68},
}

local function fillIsland(island, islandIndex)
	local center = Vector3.new(island.x, 0, island.z)
	local radius = island.radius
	local heightScale = island.height

	-- 중앙 허브 섬은 기존 모양을 그대로 유지합니다.
	if island.name == "MainIsland" then
		Terrain:FillBall(center + Vector3.new(0, -60, 0), 110, Enum.Material.Sand)
		Terrain:FillBall(center + Vector3.new(0, -radius * 0.45, 0), radius, Enum.Material.Sand)
		Terrain:FillBall(center + Vector3.new(radius * 0.48, -radius * 0.48, radius * 0.12), radius * 0.58, Enum.Material.Sand)
		Terrain:FillBall(center + Vector3.new(-radius * 0.42, -radius * 0.50, -radius * 0.18), radius * 0.52, Enum.Material.Sand)

		local grassRadius = radius * 0.78
		local grassCenterY = -radius * 0.12 + radius * 0.06 * heightScale
		Terrain:FillBall(center + Vector3.new(0, grassCenterY, 0), grassRadius, Enum.Material.Grass)
		Terrain:FillBall(center + Vector3.new(radius * 0.30, grassCenterY + 2, radius * 0.18), grassRadius * 0.58, Enum.Material.Grass)
		Terrain:FillBall(center + Vector3.new(-radius * 0.28, grassCenterY + 1, -radius * 0.22), grassRadius * 0.52, Enum.Material.Grass)
		Terrain:FillBall(center + Vector3.new(-radius * 0.08, radius * 0.48 * heightScale, -radius * 0.12), radius * 0.30, Enum.Material.Rock)
		Terrain:FillBall(center + Vector3.new(radius * 0.58, -radius * 0.02, -radius * 0.12), radius * 0.16, Enum.Material.Rock)
		return
	end

	-- 주변 섬은 섬마다 다른 시드로 노이즈를 적용해 해안선과 언덕을 다르게 만듭니다.
	local seed = islandIndex * 17.31
	local function islandNoise(angle, layer)
		local nx = math.cos(angle) * 1.7 + seed
		local nz = math.sin(angle) * 1.7 - seed
		return math.noise(nx, nz, layer + seed * 0.13)
	end

	-- 두 겹의 모래 덩어리와 22개의 해안 돌출부를 겹쳐 둥근 원형을 깨뜨립니다.
	Terrain:FillBall(center + Vector3.new(0, -radius * 0.48, 0), radius * 0.78, Enum.Material.Sand)
	for segment = 1, 22 do
		local angle = (segment / 22) * math.pi * 2
		local coastNoise = islandNoise(angle, 1)
		local lobeRadius = radius * (0.48 + coastNoise * 0.10)
		local distance = radius * (0.40 + coastNoise * 0.045)
		local offset = Vector3.new(math.cos(angle) * distance, -radius * 0.47, math.sin(angle) * distance)
		Terrain:FillBall(center + offset, lobeRadius, Enum.Material.Sand)
	end

	-- 잔디는 해안 안쪽에만 배치하고, 서로 다른 높이의 둔덕을 만들어 평평한 느낌을 줄입니다.
	local grassBaseY = -radius * 0.18 + radius * 0.05 * heightScale
	Terrain:FillBall(center + Vector3.new(0, grassBaseY, 0), radius * 0.58, Enum.Material.Grass)
	for mound = 1, 9 do
		local angle = (mound / 9) * math.pi * 2 + seed
		local moundNoise = islandNoise(angle, 3)
		local distance = radius * (0.20 + 0.12 * math.abs(moundNoise))
		local moundHeight = radius * (0.10 + 0.10 * (moundNoise + 1) * 0.5) * heightScale
		local moundSize = radius * (0.27 + 0.045 * moundNoise)
		local offset = Vector3.new(math.cos(angle) * distance, grassBaseY + moundHeight * 0.35, math.sin(angle) * distance)
		Terrain:FillBall(center + offset, moundSize, Enum.Material.Grass)
	end

	-- 바위 봉우리와 해안 암반을 불규칙하게 섞어 섬마다 실루엣을 차별화합니다.
	for peak = 1, 3 do
		local angle = peak * 2.17 + seed
		local peakNoise = islandNoise(angle, 5)
		local distance = radius * (0.12 + 0.20 * math.abs(peakNoise))
		local peakHeight = radius * (0.30 + 0.16 * (peakNoise + 1) * 0.5) * heightScale
		local peakSize = radius * (0.13 + 0.035 * peakNoise)
		local offset = Vector3.new(math.cos(angle) * distance, peakHeight - radius * 0.15, math.sin(angle) * distance)
		Terrain:FillBall(center + offset, peakSize, Enum.Material.Rock)
	end

	-- 일부 섬에는 해안 바깥으로 낮은 암초가 드러나도록 추가합니다.
	for reef = 1, 4 do
		local angle = reef * 1.57 + seed * 0.7
		local reefNoise = islandNoise(angle, 7)
		local distance = radius * (0.82 + reefNoise * 0.08)
		local reefSize = radius * (0.12 + 0.025 * reefNoise)
		local offset = Vector3.new(math.cos(angle) * distance, -radius * 0.52, math.sin(angle) * distance)
		Terrain:FillBall(center + offset, reefSize, Enum.Material.Sand)
	end
end

for islandIndex, island in ipairs(islands) do
	fillIsland(island, islandIndex)
	print("섬 생성:", island.name)
end

-- 메인 섬 동쪽 해안에서 바다 쪽(+X 방향)으로 이어지는 나무 부두
local dockFolder = Instance.new("Model")
dockFolder.Name = "MainIslandDock"
dockFolder.Parent = mapFolder

local woodColor = Color3.fromRGB(112, 78, 48)
local darkWoodColor = Color3.fromRGB(76, 52, 34)
local deckY = 20
local dockWidth = 20
local dockStartX = 72
local dockEndX = 230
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
for x = 78, 220, 24 do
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



-- 메인 섬을 상점과 편의시설이 있는 출발 허브로 구성합니다.
local hubFolder = Instance.new("Model")
hubFolder.Name = "MainIslandVillage"
hubFolder.Parent = mapFolder

local function makeHubPart(name, size, position, color, material, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = position
	part.Anchored = true
	part.Material = material or Enum.Material.Wood
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent or hubFolder
	return part
end

-- 해변과 마을 사이에 넓은 모래 광장을 깔아 기본 바닥의 격자/얼룩이 보이지 않게 합니다.
makeHubPart(
	"MainIslandSandPlaza",
	Vector3.new(150, 2, 118),
	Vector3.new(0, 48, -4),
	Color3.fromRGB(218, 197, 151),
	Enum.Material.Sand
)

-- 부두에서 마을로 이어지는 나무 산책로
makeHubPart(
	"DockToVillageWalkway",
	Vector3.new(14, 1.2, 56),
	Vector3.new(66, 50, -20),
	Color3.fromRGB(126, 91, 57),
	Enum.Material.WoodPlanks
)

local function addShopSign(shopName, position, parent)
	local sign = makeHubPart(
		"ShopSign",
		Vector3.new(13, 3.2, 0.5),
		position,
		Color3.fromRGB(82, 55, 34),
		Enum.Material.Wood,
		parent
	)
	local surface = Instance.new("SurfaceGui")
	surface.Name = "ShopSignGui"
	surface.Face = Enum.NormalId.Front
	surface.CanvasSize = Vector2.new(600, 150)
	surface.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = shopName
	label.TextColor3 = Color3.fromRGB(255, 238, 190)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Parent = surface
end

local function buildShop(shopName, centerX, centerZ, accentColor)
	local shop = Instance.new("Model")
	shop.Name = shopName:gsub("%s+", "") .. "Shop"
	shop.Parent = hubFolder

	local floorY = 51.5
	local halfX = 9
	local halfZ = 6
	makeHubPart("ShopFloor", Vector3.new(20, 1.2, 14), Vector3.new(centerX, floorY, centerZ), Color3.fromRGB(132, 94, 59), Enum.Material.WoodPlanks, shop)

	for _, xOffset in ipairs({-halfX, halfX}) do
		for _, zOffset in ipairs({-halfZ, halfZ}) do
			makeHubPart("WoodPost", Vector3.new(1.1, 11, 1.1), Vector3.new(centerX + xOffset, floorY + 5.5, centerZ + zOffset), Color3.fromRGB(91, 62, 39), Enum.Material.Wood, shop)
		end
	end

	makeHubPart("Counter", Vector3.new(15, 3, 2), Vector3.new(centerX, floorY + 2, centerZ - 3.8), Color3.fromRGB(111, 76, 46), Enum.Material.Wood, shop)
	makeHubPart("Roof", Vector3.new(23, 1.5, 17), Vector3.new(centerX, floorY + 12, centerZ), accentColor, Enum.Material.WoodPlanks, shop)
	makeHubPart("RoofTrim", Vector3.new(23.5, 0.6, 1), Vector3.new(centerX, floorY + 11.1, centerZ + 8), Color3.fromRGB(245, 220, 166), Enum.Material.Wood, shop)
	addShopSign(shopName, Vector3.new(centerX, floorY + 9, centerZ + 7.15), shop)

	-- 상점 앞에 작은 상품 진열대
	for index = -1, 1 do
		makeHubPart("DisplayCrate", Vector3.new(2.2, 2.2, 2.2), Vector3.new(centerX + index * 4.2, floorY + 1.7, centerZ - 1), Color3.fromRGB(151, 111, 66), Enum.Material.Wood, shop)
	end
end

buildShop("GENERAL STORE", -29, -37, Color3.fromRGB(166, 111, 65))
buildShop("BAIT & TACKLE", 0, -37, Color3.fromRGB(64, 132, 126))
buildShop("BOAT RENTAL", 29, -37, Color3.fromRGB(76, 112, 153))

-- 광장 주변 휴식용 벤치
for _, x in ipairs({-54, 54}) do
	makeHubPart("VillageBenchSeat", Vector3.new(12, 1, 3), Vector3.new(x, 51, 20), Color3.fromRGB(117, 79, 48), Enum.Material.Wood)
	makeHubPart("VillageBenchBack", Vector3.new(12, 4, 1), Vector3.new(x, 53, 21), Color3.fromRGB(117, 79, 48), Enum.Material.Wood)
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
spawn.Position = Vector3.new(145, deckY + 1.1, 0)
spawn.Anchored = true
spawn.Neutral = true
spawn.Duration = 0
spawn.Material = Enum.Material.WoodPlanks
spawn.Color = Color3.fromRGB(164, 126, 78)
spawn.TopSurface = Enum.SurfaceType.Smooth
spawn.BottomSurface = Enum.SurfaceType.Smooth
spawn.Parent = dockFolder

print("섬 7개, 메인 부두, 부두 리스폰 지점 생성 완료.")
