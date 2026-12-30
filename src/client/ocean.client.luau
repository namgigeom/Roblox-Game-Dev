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
oceanSurface.Transparency = 0.12
oceanSurface.Reflectance = 0.32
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
	{direction = Vector2.new(1.0, 0.22).Unit, amplitude = 4.8, wavelength = 300, speed = 0.62, steepness = 0.42, phase = 0.4},
	{direction = Vector2.new(0.35, 1.0).Unit, amplitude = 2.6, wavelength = 190, speed = 0.78, steepness = 0.34, phase = 2.1},
	{direction = Vector2.new(-0.72, 0.55).Unit, amplitude = 1.35, wavelength = 105, speed = 1.05, steepness = 0.22, phase = 4.0},
	{direction = Vector2.new(0.82, -0.48).Unit, amplitude = 0.65, wavelength = 58, speed = 1.32, steepness = 0.16, phase = 5.2},
}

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
	-- surfaceRadius는 화면용 바다 메시가 비워야 할 육지 영역입니다.
	{position = Vector2.new(0, 0), radius = 112, surfaceRadius = 136},
	{position = Vector2.new(760, -220), radius = 34, surfaceRadius = 42},
	{position = Vector2.new(-790, 260), radius = 30, surfaceRadius = 38},
	{position = Vector2.new(180, 850), radius = 27, surfaceRadius = 35},
	{position = Vector2.new(-790, -740), radius = 36, surfaceRadius = 44},
	{position = Vector2.new(820, 690), radius = 25, surfaceRadius = 33},
	{position = Vector2.new(-160, -900), radius = 23, surfaceRadius = 31},
}

local shallowColor = Color3.fromRGB(80, 205, 185)
local deepColor = Color3.fromRGB(12, 48, 82)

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

-- 바다 메시가 섬 지형 위를 덮지 않도록 섬의 육지 영역에 투명 구멍을 만듭니다.
-- Terrain Water는 그대로 남아 있으므로 섬 바깥의 실제 물/수영 판정에는 영향이 없습니다.
local function getOceanAlpha(worldX, worldZ, shallow)
	local nearestShore = math.huge
	for _, island in ipairs(islandShallows) do
		local dx = worldX - island.position.X
		local dz = worldZ - island.position.Y
		local distance = math.sqrt(dx * dx + dz * dz)
		nearestShore = math.min(nearestShore, distance - island.surfaceRadius)
	end

	-- 육지 안쪽은 완전히 투명하게 하고, 해안 바깥 24스터드에서 자연스럽게 바다 표면을 되살립니다.
	local shorelineFade = math.clamp(nearestShore / 24, 0, 1)
	local oceanAlpha = 0.88 - shallow * 0.34
	return oceanAlpha * shorelineFade
end

-- 파도마루에 나타나는 작은 포말 조각들(클라이언트 전용).
local foamFolder = Instance.new("Folder")
foamFolder.Name = "LocalOceanFoam"
foamFolder.Parent = Workspace
local foamPieces = {}
for index = 1, 28 do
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

local function getFoamSample(sampleIndex, timeNow, centerX, centerZ)
	local angle = sampleIndex * 2.399963
	local radius = 35 + (sampleIndex % 7) * 19
	local base = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
	local point = getWavePosition(base, timeNow, centerX, centerZ)
	local worldX = centerX + point.X
	local worldZ = centerZ + point.Z
	local crest = 0
	for _, wave in ipairs(waves) do
		local k = (2 * math.pi) / wave.wavelength
		local theta = k * (wave.direction.X * worldX + wave.direction.Y * worldZ) - timeNow * wave.speed + wave.phase
		crest = math.max(crest, math.abs(math.cos(theta)) * wave.amplitude / 4.8)
	end
	return point, crest
end

local elapsed = 0
local colorElapsed = 0
local foamElapsed = 0
local connection
connection = RunService.RenderStepped:Connect(function(deltaTime)
	elapsed += deltaTime
	colorElapsed += deltaTime
	foamElapsed += deltaTime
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
				local alpha = getOceanAlpha(worldX, worldZ, shallow)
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
			local point, crest = getFoamSample(index, timeNow, centerX, centerZ)
			local visible = crest > 0.78
			foam.Transparency = visible and math.clamp(0.78 - crest * 0.28, 0.28, 0.68) or 1
			foam.Size = Vector3.new(0.08, 0.8 + crest * 1.2, 0.28 + crest * 0.45)
			foam.CFrame = CFrame.new(centerX + point.X, SURFACE_HEIGHT + point.Y + 0.12, centerZ + point.Z)
				* CFrame.Angles(0, timeNow * 0.18 + index, math.rad(90))
		end
		foamElapsed = 0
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
	if editableMesh then
		editableMesh:Destroy()
	end
end)

print("커스텀 거스트너 파도 표면이 생성되었습니다.")
