-- 바다, 멀리 떨어진 섬들, 메인 섬 부두와 리스폰 지점 생성
-- Terrain 물은 물리/수영 판정용이며, 화면의 파도는 클라이언트 스크립트가 담당합니다.

local Workspace = game:GetService("Workspace")
local Terrain = Workspace.Terrain

-- 최신 코드 동기화 확인용 고유 진단 로그
print("[WORLD_BUILD_DIAG_20261230_A] 최신 메인섬 지형 진단 코드 실행됨")

local OCEAN_SIZE = 16384 -- 섬 주변을 훨씬 넘어서는 넓은 바다 영역
local CLEANUP_SIZE = 2048 -- 기존 생성 지형이 있던 중앙 구역만 정리
local OCEAN_CENTER_Y = -4
local OCEAN_DEPTH = 8

-- 기본 Baseplate 숨기기
local baseplate = Workspace:FindFirstChild("Baseplate")
if baseplate then
	-- Rojo 기본 템플릿이 만든 큰 격자 Baseplate를 완전히 제거합니다.
	baseplate:Destroy()
end

-- 이전 실행에서 만든 섬/부두 모델 제거
local oldMap = Workspace:FindFirstChild("GeneratedArchipelago")
if oldMap then
	oldMap:Destroy()
end

-- 현재 프로젝트의 절차 생성 지형(기존 섬 포함)을 정리한 뒤 바다를 다시 채웁니다.
-- 새 섬 위치가 이전 위치와 겹치지 않으므로 이전 섬 잔여물이 남지 않게 합니다.
Terrain:FillBlock(
	CFrame.new(0, -128, 0),
	Vector3.new(CLEANUP_SIZE, 512, CLEANUP_SIZE),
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

-- 주요 섬들이 있는 중앙 항해 구역 아래에 모래 해저를 만듭니다.
-- 바다 물리 영역의 바닥(Y=-8)에 해저 윗면을 맞춰 물과 모래 사이 틈을 방지합니다.
-- 2,048 스터드 구역은 메인섬과 주변 6개 섬을 모두 포함하며, 섬 지형은 이후 생성 과정에서 덮어씁니다.
local SEABED_SIZE = 2048
local SEABED_TOP_Y = -8
local SEABED_DEPTH = 20
Terrain:FillBlock(
	CFrame.new(0, SEABED_TOP_Y - SEABED_DEPTH * 0.5, 0),
	Vector3.new(SEABED_SIZE, SEABED_DEPTH, SEABED_SIZE),
	Enum.Material.Sand
)

local mapFolder = Instance.new("Folder")
mapFolder.Name = "GeneratedArchipelago"
mapFolder.Parent = Workspace

-- 섬 사이의 바다를 넓게 확보했습니다.
-- 중앙 섬에서 다른 섬까지는 대략 650~1,200 스터드 거리입니다.
local islands = {
	{name = "MainIsland", x = 0, z = 0, radius = 108, height = 1.05},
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

	-- 메인섬은 좌표별 높이 함수(heightmap)로 생성합니다.
	-- 4스터드 간격으로 표면 높이를 계산하고, 바닷속 기초부터 지형을 쌓아 네모난 받침을 없앱니다.
	if island.name == "MainIsland" then
		local BASE_Y = -240 -- 메인섬 중심부를 깊은 해저까지 하나의 연속된 땅덩어리로 채웁니다.
		local MAIN_RADIUS = 108
		local BASE_TRANSITION_RADIUS = MAIN_RADIUS + 16
		local STEP = 4

		local function smoothStep(edge0, edge1, value)
			local t = math.clamp((value - edge0) / (edge1 - edge0), 0, 1)
			return t * t * (3 - 2 * t)
		end

		-- 중심은 Y=-240까지 깊게 채우고, 섬 외곽으로 갈수록 기존 해저 높이(-88)에 부드럽게 연결합니다.
		local function getIslandBaseY(distance)
			return BASE_Y + (-88 - BASE_Y) * smoothStep(0, BASE_TRANSITION_RADIUS, distance)
		end

		local function getMainIslandHeight(worldX, worldZ)
			local x = worldX - island.x
			local z = worldZ - island.z
			local distance = math.sqrt(x * x + z * z)

			-- 큰 해안 굴곡과 작은 표면 노이즈를 섞어 원형 테두리를 깨뜨립니다.
			local coastNoise = math.noise(x / 34, z / 34, 11.7) * 10
				+ math.noise(x / 15, z / 15, 4.2) * 2.2
			local effectiveDistance = distance + coastNoise
			if effectiveDistance > MAIN_RADIUS + 12 then
				return nil
			end

			local t = math.clamp(1 - effectiveDistance / (MAIN_RADIUS + 12), 0, 1)
			local height = -11 + (28 * (t ^ 1.32))

			-- 북서쪽에 완만한 언덕을 만들고, 정상부는 암반이 드러나도록 합니다.
			local hillDistance = math.sqrt((x + 17) ^ 2 + (z + 28) ^ 2)
			local hill = math.max(0, 1 - hillDistance / 49)
			height += 22 * (hill ^ 1.65)

			-- 상점 3개가 놓이는 마을 중심은 부드러운 타원형 평탄지로 만듭니다.
			-- 사각형 Part를 깔지 않고 지형 함수 자체를 평탄하게 보정합니다.
			local villageDistance = math.sqrt((x / 52) ^ 2 + ((z + 37) / 31) ^ 2)
			local villageWeight = 1 - smoothStep(0.72, 1.18, villageDistance)
			height = height * (1 - villageWeight) + 13.5 * villageWeight

			-- 동쪽 부두로 이어지는 낮고 완만한 모래 길.
			local pathDistance = math.abs(z)
			local pathWeight = (1 - smoothStep(10, 19, pathDistance))
				* smoothStep(48, 65, x) * (1 - smoothStep(99, 116, x))
			if pathWeight > 0 then
				height = height * (1 - pathWeight) + 3.7 * pathWeight
			end

			-- 잔잔한 지표 굴곡. 마을 바닥과 부두 길에는 적용량을 줄입니다.
			local detail = math.noise(x / 11, z / 11, 3.1) * 1.25
			height += detail * (1 - villageWeight * 0.9) * (1 - pathWeight * 0.85)
			return height
		end

		-- 외부의 기존 Terrain/바다는 건드리지 않고 메인섬 범위 안의 열만 채웁니다.
		for x = -MAIN_RADIUS - 16, MAIN_RADIUS + 16, STEP do
			for z = -MAIN_RADIUS - 16, MAIN_RADIUS + 16, STEP do
				local worldX = island.x + x
				local worldZ = island.z + z
				local surfaceY = getMainIslandHeight(worldX, worldZ)
				if surfaceY and surfaceY > BASE_Y then
					local baseY = getIslandBaseY(math.sqrt(x * x + z * z))
					local columnHeight = surfaceY - baseY
					local columnCenterY = baseY + columnHeight * 0.5
					local topMaterial = Enum.Material.Sand
					if surfaceY >= 4 then
						topMaterial = Enum.Material.Grass
					end
					if surfaceY >= 27 then
						topMaterial = Enum.Material.Rock
					end

					-- 아래쪽은 모래 기반, 표면 마지막 4스터드는 지형 높이에 따라 재질 적용.
					if columnHeight > STEP then
						local lowerHeight = columnHeight - STEP
						Terrain:FillBlock(
							CFrame.new(worldX, baseY + lowerHeight * 0.5, worldZ),
							Vector3.new(STEP, lowerHeight, STEP),
							Enum.Material.Sand
						)
					end
				Terrain:FillBlock(
						CFrame.new(worldX, surfaceY - STEP * 0.5, worldZ),
						Vector3.new(STEP, STEP, STEP),
						topMaterial
					)
				end
			end
		end

		-- 메인섬 해안에서 사방으로 멀어질수록 깊어지는 수중 대륙붕을 만듭니다.
		-- 섬 밑면은 중심 Y=-240부터 외곽 Y=-88까지 모래 Terrain으로 꽉 채우고,
		-- 반경 112~320 구간은 수중 표면을 Y=-12에서 Y=-80까지 서서히 낮춥니다.
		local SLOPE_START_RADIUS = 112
		local SLOPE_END_RADIUS = 320
		local SLOPE_OUTER_FLOOR_Y = -80
		for x = -SLOPE_END_RADIUS, SLOPE_END_RADIUS, STEP do
			for z = -SLOPE_END_RADIUS, SLOPE_END_RADIUS, STEP do
				local distance = math.sqrt(x * x + z * z)
				if distance >= SLOPE_START_RADIUS and distance <= SLOPE_END_RADIUS then
					local alpha = (distance - SLOPE_START_RADIUS) / (SLOPE_END_RADIUS - SLOPE_START_RADIUS)
					local easedAlpha = alpha * alpha * (3 - 2 * alpha)
					local surfaceY = -12 + (SLOPE_OUTER_FLOOR_Y + 12) * easedAlpha
					local baseY = getIslandBaseY(distance)
					local columnHeight = math.max(STEP, surfaceY - baseY)
					Terrain:FillBlock(
						CFrame.new(island.x + x, baseY + columnHeight * 0.5, island.z + z),
						Vector3.new(STEP, columnHeight, STEP),
						Enum.Material.Sand
					)
				end
			end
		end

		-- 상점/부두가 사용할 수 있도록 같은 높이 함수를 외부 범위에서도 참조합니다.
		_G.GetMainIslandHeight = getMainIslandHeight
		return
	end

	-- 주변 섬은 섬마다 다른 시드로 노이즈를 적용해 해안선과 언덕을 다르게 만듭니다.
	local seed = islandIndex * 17.31
	local function islandNoise(angle, layer)
		local nx = math.cos(angle) * 1.7 + seed
		local nz = math.sin(angle) * 1.7 - seed
		return math.noise(nx, nz, layer + seed * 0.13)
	end

	-- 해수면 아래까지 이어지는 둥근 암반/모래 기반을 먼저 생성합니다.
	-- 섬 아래에 빈 공간이 생기지 않도록 바닥을 깊게 채우며, 구형 단면으로 네모난 받침을 피합니다.
	Terrain:FillBall(center + Vector3.new(0, -radius * 2.5, 0), radius * 2.5, Enum.Material.Sand)

	-- 기존 해안 돌출부와 22개의 해안 디테일을 겹쳐 자연스러운 해안선을 만듭니다.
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

-- 주변 6개 섬에 열대 식생과 바위 장식을 배치합니다. 중앙 상점섬은 건드리지 않습니다.
local decorationFolder = Instance.new("Folder")
decorationFolder.Name = "OuterIslandDecorations"
decorationFolder.Parent = mapFolder

local groundRayParams = RaycastParams.new()
groundRayParams.FilterType = Enum.RaycastFilterType.Exclude
groundRayParams.FilterDescendantsInstances = {mapFolder}
groundRayParams.IgnoreWater = true

local function makeDecorPart(parent, name, size, cframe, color, material, shape)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Material = material
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		part.Shape = shape
	end
	part.Parent = parent
	return part
end

local function findIslandGround(x, z)
	local result = Workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -180, 0), groundRayParams)
	if result and (result.Material == Enum.Material.Grass or result.Material == Enum.Material.Rock) then
		return result.Position, result.Material
	end
	return nil, nil
end

local function buildPalm(parent, groundPosition, rng, scale)
	local tree = Instance.new("Model")
	tree.Name = "TropicalPalm"
	tree.Parent = parent

	local trunkHeight = rng:NextNumber(13, 19) * scale
	local trunkColor = Color3.fromRGB(117 + rng:NextInteger(-8, 8), 82 + rng:NextInteger(-7, 7), 51 + rng:NextInteger(-5, 5))
	local trunk = makeDecorPart(
		tree, "PalmTrunk",
		Vector3.new(2.1 * scale, trunkHeight, 2.1 * scale),
		CFrame.new(groundPosition + Vector3.new(0, trunkHeight * 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		trunkColor, Enum.Material.Wood, Enum.PartType.Cylinder
	)
	trunk.CanCollide = true

	local crown = groundPosition + Vector3.new(0, trunkHeight, 0)
	for frond = 1, 7 do
		local angle = (frond / 7) * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
		local reach = rng:NextNumber(5.5, 8.0) * scale
		local leafCenter = crown + Vector3.new(math.cos(angle) * reach * 0.43, -reach * 0.20, math.sin(angle) * reach * 0.43)
		local leaf = makeDecorPart(
			tree, "PalmFrond",
			Vector3.new(2.0 * scale, 0.75 * scale, reach),
			CFrame.new(leafCenter) * CFrame.Angles(math.rad(18), -angle, math.rad(rng:NextNumber(-12, 12))),
			Color3.fromRGB(rng:NextInteger(42, 66), rng:NextInteger(119, 151), rng:NextInteger(54, 76)),
			Enum.Material.Grass, Enum.PartType.Ball
		)
		leaf.Shape = Enum.PartType.Ball
	end

	for coconut = 1, 3 do
		local angle = coconut * 2.1
		makeDecorPart(
			tree, "Coconut",
			Vector3.new(1.0, 1.0, 1.0) * scale,
			CFrame.new(crown + Vector3.new(math.cos(angle) * 0.9 * scale, -0.7 * scale, math.sin(angle) * 0.9 * scale)),
			Color3.fromRGB(102, 72, 42), Enum.Material.Wood, Enum.PartType.Ball
		)
	end
end

local function buildBush(parent, groundPosition, rng, scale)
	local bush = Instance.new("Model")
	bush.Name = "CoastalShrub"
	bush.Parent = parent
	local green = Color3.fromRGB(rng:NextInteger(48, 73), rng:NextInteger(105, 132), rng:NextInteger(48, 67))
	for cluster = 1, 5 do
		local offset = Vector3.new(rng:NextNumber(-2.2, 2.2), rng:NextNumber(1.0, 2.4) * scale, rng:NextNumber(-2.2, 2.2)) * scale
		makeDecorPart(
			bush, "LeafCluster",
			Vector3.new(rng:NextNumber(2.5, 4.0), rng:NextNumber(2.0, 3.0), rng:NextNumber(2.5, 4.0)) * scale,
			CFrame.new(groundPosition + offset),
			green, Enum.Material.Grass, Enum.PartType.Ball
		)
	end
end

local function buildBoulder(parent, groundPosition, rng, scale)
	local size = rng:NextNumber(3.0, 5.5) * scale
	local rock = makeDecorPart(
		parent, "CoastalBoulder",
		Vector3.new(size * rng:NextNumber(0.8, 1.4), size * rng:NextNumber(0.7, 1.2), size * rng:NextNumber(0.8, 1.5)),
		CFrame.new(groundPosition + Vector3.new(0, size * 0.28, 0)) * CFrame.Angles(
			math.rad(rng:NextNumber(-15, 15)), math.rad(rng:NextNumber(0, 180)), math.rad(rng:NextNumber(-15, 15))
		),
		Color3.fromRGB(rng:NextInteger(91, 119), rng:NextInteger(91, 112), rng:NextInteger(83, 101)),
		Enum.Material.Rock, Enum.PartType.Ball
	)
	rock.CanCollide = true
end

for islandIndex, island in ipairs(islands) do
	if island.name ~= "MainIsland" then
		local islandDecor = Instance.new("Folder")
		islandDecor.Name = island.name .. "_Nature"
		islandDecor.Parent = decorationFolder
		local rng = Random.new(islandIndex * 7919)
		local radius = island.radius

		-- 섬마다 3~5그루의 야자수, 관목, 해안 바위를 섞어 실루엣을 풍성하게 만듭니다.
		local palmCount = rng:NextInteger(3, 5)
		local placedPalms = 0
		local attempts = 0
		while placedPalms < palmCount and attempts < palmCount * 8 do
			attempts += 1
			local angle = rng:NextNumber(0, math.pi * 2)
			local distance = math.sqrt(rng:NextNumber()) * radius * 0.43
			local x = island.x + math.cos(angle) * distance
			local z = island.z + math.sin(angle) * distance
			local groundPosition = findIslandGround(x, z)
			if groundPosition then
				buildPalm(islandDecor, groundPosition, rng, rng:NextNumber(0.78, 1.08))
				placedPalms += 1
			end
		end

		for shrub = 1, 5 do
			local angle = rng:NextNumber(0, math.pi * 2)
			local distance = rng:NextNumber(0.18, 0.62) * radius
			local groundPosition = findIslandGround(island.x + math.cos(angle) * distance, island.z + math.sin(angle) * distance)
			if groundPosition then
				buildBush(islandDecor, groundPosition, rng, rng:NextNumber(0.75, 1.15))
			end
		end

		for rockIndex = 1, 5 do
			local angle = rng:NextNumber(0, math.pi * 2)
			local distance = rng:NextNumber(0.30, 0.82) * radius
			local groundPosition = findIslandGround(island.x + math.cos(angle) * distance, island.z + math.sin(angle) * distance)
			if groundPosition then
				buildBoulder(islandDecor, groundPosition, rng, rng:NextNumber(0.75, 1.25))
			end
		end
	end
end

-- 메인 섬 동쪽 해안에서 바다 쪽(+X 방향)으로 이어지는 나무 부두
local dockFolder = Instance.new("Model")
dockFolder.Name = "MainIslandDock"
dockFolder.Parent = mapFolder

local woodColor = Color3.fromRGB(112, 78, 48)
local darkWoodColor = Color3.fromRGB(76, 52, 34)
local deckY = 4.5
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
for x = 90, 210, 24 do
	for _, z in ipairs({-7, 7}) do
		local post = Instance.new("Part")
		post.Name = "DockSupport"
		post.Size = Vector3.new(2.2, deckY + 20, 2.2)
		post.Position = Vector3.new(x, (deckY - 20) * 0.5, z)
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

-- 별도 네모 광장 Part는 제거했습니다. 마을은 연속된 Terrain 표면 위에 배치합니다.

-- 별도 직사각형 산책로 Part는 제거했습니다. 부두는 모래 해안에 직접 접속합니다.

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
	surface.Face = Enum.NormalId.Back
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

	local groundY = (_G.GetMainIslandHeight and _G.GetMainIslandHeight(centerX, centerZ)) or 12.5
	local floorY = groundY + 0.6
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

buildShop("FISH SHOP", -29, -37, Color3.fromRGB(166, 111, 65))
buildShop("FISHING ROD SHOP", 0, -37, Color3.fromRGB(64, 132, 126))
buildShop("BOAT SHOP", 29, -37, Color3.fromRGB(76, 112, 153))

-- 광장 주변 휴식용 벤치
for _, x in ipairs({-54, 54}) do
	local benchGroundY = (_G.GetMainIslandHeight and _G.GetMainIslandHeight(x, 20)) or 8
	makeHubPart("VillageBenchSeat", Vector3.new(12, 1, 3), Vector3.new(x, benchGroundY + 0.5, 20), Color3.fromRGB(117, 79, 48), Enum.Material.Wood)
	makeHubPart("VillageBenchBack", Vector3.new(12, 4, 1), Vector3.new(x, benchGroundY + 2.5, 21), Color3.fromRGB(117, 79, 48), Enum.Material.Wood)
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
