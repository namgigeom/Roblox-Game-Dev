-- [SYNC_DIAG_20270102_CLIENT] 이 문구가 Output에 보이면 최신 ocean.client.luau가 실행 중입니다.
print("[SYNC_DIAG_20270102_CLIENT] 최신 클라이언트 바다 스크립트 실행됨")

-- 커스텀 바다 표면: 불규칙한 거스트너 파도
-- Terrain 물은 물리/수영 판정용으로 남기고, 이 스크립트는 화면에 보이는 파도 표면만 만듭니다.
-- EditableMesh는 클라이언트에서 생성하므로 각 플레이어의 화면에서만 보입니다.

local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")

local OCEAN_SIZE = 2048 -- 플레이어를 따라 이동하는 시각 파도 타일 크기
local GRID_SEGMENTS = 64 -- 64 x 64 칸, 정점 4,225개로 파도 표면의 큰 격자/면 경계를 완화
local SURFACE_HEIGHT = 0.25
local UPDATE_INTERVAL = 1 / 30
local COLOR_UPDATE_INTERVAL = 0.12
local FOAM_UPDATE_INTERVAL = 0.10

-- 노멀 맵은 Roblox에 업로드한 뒤 아래 문자열에 에셋 ID를 넣으면 연결할 수 있습니다.
-- 아직 업로드 전이므로 빈 문자열로 두었습니다.
local NORMAL_MAP_ASSET_ID = ""

local oldSurface = Workspace:FindFirstChild("GerstnerOceanVisual")
if oldSurface then
	oldSurface:Destroy()
end

local success, editableMeshOrError = pcall(function()
	return AssetService:CreateEditableMesh()
end)

if not success or not editableMeshOrError then
	warn("EditableMesh 생성 실패. Experience Settings > Security에서 Allow Mesh / Image APIs 설정을 확인하세요.", editableMeshOrError)
	return
end

local editableMesh = editableMeshOrError

local vertexIds = {}
local uvIds = {}
local basePositions = {}
local vertexColorIds = {}

local halfSize = OCEAN_SIZE / 2
local step = OCEAN_SIZE / GRID_SEGMENTS

-- 격자 정점과 UV를 생성합니다.
for zIndex = 0, GRID_SEGMENTS do
	vertexIds[zIndex] = {}
	uvIds[zIndex] = {}
	basePositions[zIndex] = {}
	vertexColorIds[zIndex] = {}

	for xIndex = 0, GRID_SEGMENTS do
		local x = -halfSize + xIndex * step
		local z = -halfSize + zIndex * step
		local position = Vector3.new(x, 0, z)

		vertexIds[zIndex][xIndex] = editableMesh:AddVertex(position)
		uvIds[zIndex][xIndex] = editableMesh:AddUV(Vector2.new(xIndex / GRID_SEGMENTS * 8, zIndex / GRID_SEGMENTS * 8))
		basePositions[zIndex][xIndex] = position
	end
end

-- 삼각형 면을 만들고, 각 모서리에 반복 가능한 UV를 연결합니다.
for zIndex = 0, GRID_SEGMENTS - 1 do
	for xIndex = 0, GRID_SEGMENTS - 1 do
		local v00 = vertexIds[zIndex][xIndex]
		local v10 = vertexIds[zIndex][xIndex + 1]
		local v01 = vertexIds[zIndex + 1][xIndex]
		local v11 = vertexIds[zIndex + 1][xIndex + 1]

		local uv00 = uvIds[zIndex][xIndex]
		local uv10 = uvIds[zIndex][xIndex + 1]
		local uv01 = uvIds[zIndex + 1][xIndex]
		local uv11 = uvIds[zIndex + 1][xIndex + 1]

		local faceA = editableMesh:AddTriangle(v00, v01, v10)
		editableMesh:SetFaceUVs(faceA, {uv00, uv01, uv10})

		local faceB = editableMesh:AddTriangle(v10, v01, v11)
		editableMesh:SetFaceUVs(faceB, {uv10, uv01, uv11})
	end
end

-- 정점별 색상 속성 ID: 해안의 얕은 옥색과 먼바다의 짙은 청색을 보간합니다.
for zIndex = 0, GRID_SEGMENTS do
	for xIndex = 0, GRID_SEGMENTS do
		vertexColorIds[zIndex][xIndex] = editableMesh:GetVertexColors(vertexIds[zIndex][xIndex])
	end
end

local meshPartSuccess, meshPartOrError = pcall(function()
	return AssetService:CreateMeshPartAsync(Content.fromObject(editableMesh), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Performance,
	})
end)

if not meshPartSuccess or not meshPartOrError then
	editableMesh:Destroy()
	warn("바다 MeshPart 생성 실패:", meshPartOrError)
	return
end

local oceanSurface = meshPartOrError
oceanSurface.Name = "GerstnerOceanVisual"
oceanSurface.Anchored = true
oceanSurface.CanCollide = false
oceanSurface.CanTouch = false
oceanSurface.CanQuery = false
oceanSurface.CastShadow = false
oceanSurface.Material = Enum.Material.SmoothPlastic
oceanSurface.Color = Color3.fromRGB(255, 255, 255)
oceanSurface.Transparency = 0.10
oceanSurface.Reflectance = 0.38
oceanSurface.CFrame = CFrame.new(0, SURFACE_HEIGHT, 0)
oceanSurface.Parent = Workspace

-- 실제 노멀 맵 파일은 Roblox에 업로드한 후에만 SurfaceAppearance에 연결할 수 있습니다.
if NORMAL_MAP_ASSET_ID ~= "" then
	local appearanceSuccess, appearanceOrError = pcall(function()
		return AssetService:CreateSurfaceAppearanceAsync({
			NormalMap = Content.fromUri("rbxassetid://" .. NORMAL_MAP_ASSET_ID),
		})
	end)

	if appearanceSuccess and appearanceOrError then
		appearanceOrError.Parent = oceanSurface
	else
		warn("노멀 맵 연결 실패. 에셋 ID와 권한을 확인하세요:", appearanceOrError)
	end
end

-- 여러 방향/파장/높이의 파도를 합칩니다.
-- 파도 높이도 위치에 따라 천천히 달라져 넓은 구간마다 큰 파도와 작은 파도가 섞입니다.
local waves = {
	{direction = Vector2.new(1.0, 0.22).Unit, amplitude = 3.6, wavelength = 300, speed = 0.58, steepness = 0.36, phase = 0.4},
	{direction = Vector2.new(0.35, 1.0).Unit, amplitude = 1.9, wavelength = 190, speed = 0.72, steepness = 0.30, phase = 2.1},
	{direction = Vector2.new(-0.72, 0.55).Unit, amplitude = 0.95, wavelength = 105, speed = 0.96, steepness = 0.20, phase = 4.0},
	{direction = Vector2.new(0.82, -0.48).Unit, amplitude = 0.42, wavelength = 58, speed = 1.18, steepness = 0.14, phase = 5.2},
}

-- 낮은 높이의 보조 파도들을 서로 다른 방향/주기/위상으로 섞어 반복감이 적은 물결을 만듭니다.
-- 고정 시드로 모든 클라이언트에서 같은 패턴을 사용해 멀티플레이 화면 차이를 줄입니다.
local waveRandom = Random.new(271828)
for index = 1, 5 do
	local angle = waveRandom:NextNumber(0, math.pi * 2)
	table.insert(waves, {
		direction = Vector2.new(math.cos(angle), math.sin(angle)),
		amplitude = waveRandom:NextNumber(0.22, 0.48),
		wavelength = waveRandom:NextNumber(88, 142),
		speed = waveRandom:NextNumber(0.72, 1.22),
		steepness = waveRandom:NextNumber(0.10, 0.19),
		phase = waveRandom:NextNumber(0, math.pi * 2),
	})
end

local function getWavePosition(basePosition, timeNow, centerX, centerZ)
	local x = basePosition.X + centerX
	local z = basePosition.Z + centerZ

	-- 부드러운 공간 변화값: 넓은 곳마다 파도의 세기가 달라집니다.
	local regionA = math.sin(x * 0.0021 + math.sin(z * 0.0013) * 1.7)
	local regionB = math.sin(z * 0.0018 - x * 0.0011 + 1.4)
	local swell = 0.58 + 0.34 * ((regionA + 1) * 0.5) + 0.28 * ((regionB + 1) * 0.5)

	local displacedX = x
	local displacedZ = z
	local displacedY = 0

	for _, wave in ipairs(waves) do
		local k = (2 * math.pi) / wave.wavelength
		local direction = wave.direction
		local theta = k * (direction.X * x + direction.Y * z) - timeNow * wave.speed + wave.phase
		local waveAmplitude = wave.amplitude * swell

		displacedX += direction.X * wave.steepness * waveAmplitude * math.cos(theta)
		displacedZ += direction.Y * wave.steepness * waveAmplitude * math.cos(theta)
		displacedY += waveAmplitude * math.sin(theta)
	end

	return Vector3.new(displacedX - centerX, displacedY, displacedZ - centerZ)
end

-- 서버에서 생성하는 7개 섬의 위치/반경과 같은 기준으로 얕은 물을 계산합니다.
local islandShallows = {
	{position = Vector2.new(0, 0), radius = 112},
	{position = Vector2.new(760, -220), radius = 34},
	{position = Vector2.new(-790, 260), radius = 30},
	{position = Vector2.new(180, 850), radius = 27},
	{position = Vector2.new(-790, -740), radius = 36},
	{position = Vector2.new(820, 690), radius = 25},
	{position = Vector2.new(-160, -900), radius = 23},
}

local shallowColor = Color3.fromRGB(72, 184, 169)
local deepColor = Color3.fromRGB(13, 57, 86)

local function getShallowFactor(worldX, worldZ)
	local nearest = math.huge
	for _, island in ipairs(islandShallows) do
		local dx = worldX - island.position.X
		local dz = worldZ - island.position.Y
		local distance = math.sqrt(dx * dx + dz * dz)
		nearest = math.min(nearest, distance - island.radius)
	end
	return math.clamp(1 - math.max(nearest, 0) / 150, 0, 1)
end

-- 파도마루에 나타나는 작은 포말 조각들(클라이언트 전용).
local foamFolder = Instance.new("Folder")
foamFolder.Name = "LocalOceanFoam"
foamFolder.Parent = Workspace
local foamPieces = {}
local foamRandom = Random.new(314159)
for index = 1, 42 do
	local foam = Instance.new("Part")
	foam.Name = "WaveFoam"
	foam.Shape = Enum.PartType.Cylinder
	foam.Size = Vector3.new(0.10, 1.4, 0.45)
	foam.Material = Enum.Material.SmoothPlastic
	foam.Color = Color3.fromRGB(238, 250, 247)
	foam.Transparency = 1
	foam.Anchored = true
	foam.CanCollide = false
	foam.CanTouch = false
	foam.CanQuery = false
	foam.CastShadow = false
	foam.Parent = foamFolder
	foamPieces[index] = foam
end

-- 얕은 연안 바닥에 비치는 카우스틱스(Caustics, 물속 빛무늬) 근사 패치.
-- Roblox Terrain에 임의의 실시간 광선 굴절 텍스처를 투영할 수 없어,
-- 반투명한 얇은 빛 조각을 수면 아래 얕은 수심에 배치하고 천천히 흔들어 표현합니다.
local causticFolder = Instance.new("Folder")
causticFolder.Name = "LocalShallowCaustics"
causticFolder.Parent = Workspace
local causticPatches = {}
for islandIndex, island in ipairs(islandShallows) do
	for patchIndex = 1, 5 do
		local patch = Instance.new("Part")
		patch.Name = "CausticLightPatch"
		patch.Anchored = true
		patch.CanCollide = false
		patch.CanTouch = false
		patch.CanQuery = false
		patch.CastShadow = false
		patch.Material = Enum.Material.Neon
		patch.Color = Color3.fromRGB(105, 245, 218)
		patch.Transparency = 0.78
		patch.Size = Vector3.new(0.12, 2.0 + (patchIndex % 3), 0.45 + (patchIndex % 2) * 0.4)
		patch.Parent = causticFolder
		table.insert(causticPatches, {
			part = patch,
			island = island,
			angle = (patchIndex / 5) * math.pi * 2 + islandIndex * 0.7,
			radius = island.radius + 8 + patchIndex * 7,
			phase = islandIndex * 1.7 + patchIndex * 0.9,
		})
	end
end

local function updateCaustics(timeNow)
	for _, item in ipairs(causticPatches) do
		local drift = math.sin(timeNow * 0.45 + item.phase) * 2.5
		local angle = item.angle + math.sin(timeNow * 0.22 + item.phase) * 0.18
		local x = item.island.position.X + math.cos(angle) * (item.radius + drift)
		local z = item.island.position.Y + math.sin(angle) * (item.radius + drift)
		local pulse = (math.sin(timeNow * 1.3 + item.phase) + 1) * 0.5
		item.part.Transparency = 0.84 - pulse * 0.12
		item.part.CFrame = CFrame.new(x, -2.35 + math.sin(timeNow + item.phase) * 0.08, z)
			* CFrame.Angles(0, angle + timeNow * 0.12, math.rad(90))
	end
end

-- 해안선 바로 바깥쪽에 포말 조각을 섬별 링 형태로 배치합니다.
-- 메인섬은 18개, 주변 6개 섬은 각 4개로 총 42개만 사용합니다.
-- 각 조각은 파도 높이/마루에 따라 밝아졌다 사라져 연속 거품처럼 보이게 합니다.
local foamSamples = {}
local foamIndex = 0
for islandIndex, island in ipairs(islandShallows) do
	local segmentCount = islandIndex == 1 and 18 or 4
	local shorelineRadius = island.radius + (islandIndex == 1 and 10 or 3)
	for segment = 1, segmentCount do
		foamIndex += 1
		local angle = (segment / segmentCount) * math.pi * 2
			+ (islandIndex * 0.37)
			+ foamRandom:NextNumber(-0.10, 0.10)
		local radius = shorelineRadius + foamRandom:NextNumber(-2.5, 2.5)
		foamSamples[foamIndex] = {
			position = Vector3.new(
				island.position.X + math.cos(angle) * radius,
				0,
				island.position.Y + math.sin(angle) * radius
			),
			angle = angle,
			phase = foamRandom:NextNumber(0, math.pi * 2),
			length = foamRandom:NextNumber(2.0, 4.2),
		}
	end
end

local function getFoamSample(sample, timeNow, centerX, centerZ)
	local localBase = Vector3.new(
		sample.position.X - centerX,
		0,
		sample.position.Z - centerZ
	)
	local point = getWavePosition(localBase, timeNow, centerX, centerZ)
	local worldX = centerX + point.X
	local worldZ = centerZ + point.Z
	local crest = 0
	local totalAmplitude = 0
	for _, wave in ipairs(waves) do
		local k = (2 * math.pi) / wave.wavelength
		local theta = k * (wave.direction.X * worldX + wave.direction.Y * worldZ)
			- timeNow * wave.speed + wave.phase
		crest += math.max(0, math.cos(theta)) * wave.amplitude
		totalAmplitude += wave.amplitude
	end
	local pulse = (math.sin(timeNow * 1.7 + sample.phase) + 1) * 0.5
	return point, crest / math.max(totalAmplitude, 0.001), pulse
end


-- 플레이어 수영/보트 이동 뒤에 생기는 이동 포말(wake) 시스템.
-- 캐릭터와 보트의 실제 수평 속도를 읽어 진행 방향 반대쪽으로 거품 조각을 늘어놓습니다.
local wakeFolder = Instance.new("Folder")
wakeFolder.Name = "LocalMovementFoam"
wakeFolder.Parent = Workspace

local wakePools = {}
local WAKE_SEGMENTS = 9
local WAKE_UPDATE_INTERVAL = 0.08
local wakeRandom = Random.new(161803)

local function createWakePool(key)
	local pool = {
		parts = {},
		phase = wakeRandom:NextNumber(0, math.pi * 2),
	}
	for index = 1, WAKE_SEGMENTS do
		local part = Instance.new("Part")
		part.Name = "MovementFoam"
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(0.7, 0.12, 0.7)
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(239, 250, 247)
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Parent = wakeFolder
		pool.parts[index] = part
	end
	wakePools[key] = pool
	return pool
end

local function hideWake(pool)
	for _, part in ipairs(pool.parts) do
		part.Transparency = 1
	end
end

local function updateWake(key, position, velocity, speed, timeNow, isSwimming)
	local pool = wakePools[key] or createWakePool(key)
	if speed < (isSwimming and 2.2 or 4.0) then
		hideWake(pool)
		return
	end

	local direction = Vector3.new(velocity.X, 0, velocity.Z)
	if direction.Magnitude < 0.1 then
		hideWake(pool)
		return
	end
	direction = direction.Unit
	local side = Vector3.new(-direction.Z, 0, direction.X)
	local wakeLength = math.clamp(speed * (isSwimming and 0.48 or 0.72), 5, 24)
	local width = math.clamp(speed * (isSwimming and 0.10 or 0.16), 0.7, 3.2)

	for index, part in ipairs(pool.parts) do
		local alpha = index / WAKE_SEGMENTS
		local behind = 1.8 + alpha * wakeLength
		local spread = (alpha ^ 1.25) * width
		local sideOffset = math.sin(timeNow * 2.2 + pool.phase + index * 0.9) * spread
		local ripple = math.sin(timeNow * 3.1 - index * 0.75 + pool.phase) * 0.22
		local point = position - direction * behind + side * sideOffset
		local size = (isSwimming and 0.42 or 0.65) + alpha * (isSwimming and 0.48 or 0.85)
		part.Size = Vector3.new(size * 1.5, 0.10, size)
		part.CFrame = CFrame.new(point.X, SURFACE_HEIGHT + 0.22 + ripple, point.Z)
			* CFrame.Angles(0, math.atan2(direction.X, direction.Z), 0)
		part.Transparency = math.clamp(0.22 + alpha * 0.58 + (1 - math.clamp(speed / 24, 0, 1)) * 0.16, 0.18, 0.92)
	end
end

local function updateMovementWakes(timeNow)
	local activeKeys = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and root and humanoid.Health > 0 then
			local state = humanoid:GetState()
			local swimming = state == Enum.HumanoidStateType.Swimming
			local seated = humanoid.SeatPart ~= nil
			if swimming and not seated then
				local velocity = root.AssemblyLinearVelocity
				local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
				local key = "Swimmer_" .. player.UserId
				activeKeys[key] = true
				updateWake(key, root.Position, velocity, speed, timeNow, true)
			end
		end
	end

	for _, model in ipairs(Workspace:GetChildren()) do
		if model:IsA("Model") and model.Name:match("_Boat$") then
			local hull = model:FindFirstChild("Hull")
			if hull and hull:IsA("BasePart") then
				local velocity = hull.AssemblyLinearVelocity
				local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
				local key = "Boat_" .. model.Name
				activeKeys[key] = true
				updateWake(key, hull.Position, velocity, speed, timeNow, false)
			end
		end
	end

	for key, pool in pairs(wakePools) do
		if not activeKeys[key] then
			hideWake(pool)
		end
	end
end

local elapsed = 0
local colorElapsed = 0
local foamElapsed = 0
local wakeElapsed = 0
local connection
connection = RunService.RenderStepped:Connect(function(deltaTime)
	elapsed += deltaTime
	colorElapsed += deltaTime
	foamElapsed += deltaTime
	wakeElapsed += deltaTime
	if elapsed < UPDATE_INTERVAL then
		return
	end

	local timeNow = os.clock()
	local centerX = 0
	local centerZ = 0
	local player = Players.LocalPlayer
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		centerX = math.floor(root.Position.X / 256 + 0.5) * 256
		centerZ = math.floor(root.Position.Z / 256 + 0.5) * 256
	end
	oceanSurface.CFrame = CFrame.new(centerX, SURFACE_HEIGHT, centerZ)

	for zIndex = 0, GRID_SEGMENTS do
		for xIndex = 0, GRID_SEGMENTS do
			local basePosition = basePositions[zIndex][xIndex]
			local displaced = getWavePosition(basePosition, timeNow, centerX, centerZ)
			editableMesh:SetPosition(vertexIds[zIndex][xIndex], displaced)
			if colorElapsed >= COLOR_UPDATE_INTERVAL then
				local worldX = centerX + displaced.X
				local worldZ = centerZ + displaced.Z
				local shallow = getShallowFactor(worldX, worldZ)
				local color = deepColor:Lerp(shallowColor, shallow)
				local alpha = 0.88 - shallow * 0.34
				for _, colorId in ipairs(vertexColorIds[zIndex][xIndex]) do
					editableMesh:SetColor(colorId, color)
					editableMesh:SetColorAlpha(colorId, alpha)
				end
			end
		end
	end

	if colorElapsed >= COLOR_UPDATE_INTERVAL then
		colorElapsed = 0
	end

	if foamElapsed >= FOAM_UPDATE_INTERVAL then
		updateCaustics(timeNow)
		for index, foam in ipairs(foamPieces) do
			local sample = foamSamples[index]
			local point, crest, pulse = getFoamSample(sample, timeNow, centerX, centerZ)
			local foamStrength = math.clamp((crest - 0.30) / 0.70, 0, 1)
			local visible = foamStrength > 0.08
			foam.Transparency = visible and (0.82 - foamStrength * (0.34 + pulse * 0.12)) or 1
			local length = sample.length * (0.72 + foamStrength * 0.45)
			foam.Size = Vector3.new(0.07, length, 0.30 + foamStrength * 0.34)
			local tangentAngle = sample.angle + math.pi * 0.5
			foam.CFrame = CFrame.new(centerX + point.X, SURFACE_HEIGHT + point.Y + 0.14, centerZ + point.Z)
				* CFrame.Angles(0, tangentAngle, math.rad(90))
		end
		foamElapsed = 0
	end

	if wakeElapsed >= WAKE_UPDATE_INTERVAL then
		updateMovementWakes(timeNow)
		wakeElapsed = 0
	end

	elapsed = 0
end)

script.Destroying:Connect(function()
	if connection then
		connection:Disconnect()
	end
	if oceanSurface then
		oceanSurface:Destroy()
	end
	if foamFolder then
		foamFolder:Destroy()
	end
	if causticFolder then
		causticFolder:Destroy()
	end
	if wakeFolder then
		wakeFolder:Destroy()
	end
	if editableMesh then
		editableMesh:Destroy()
	end
end)

print("커스텀 거스트너 파도 표면이 생성되었습니다.")
