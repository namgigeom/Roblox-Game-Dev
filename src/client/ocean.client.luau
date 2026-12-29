-- 커스텀 바다 표면: 불규칙한 거스트너 파도
-- Terrain 물은 물리/수영 판정용으로 남기고, 이 스크립트는 화면에 보이는 파도 표면만 만듭니다.
-- EditableMesh는 클라이언트에서 생성하므로 각 플레이어의 화면에서만 보입니다.

local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local OCEAN_SIZE = 2048 -- 플레이어를 따라 이동하는 시각 파도 타일 크기
local GRID_SEGMENTS = 40 -- 40 x 40 칸, 정점 1,681개
local SURFACE_HEIGHT = 0.25
local UPDATE_INTERVAL = 1 / 30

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

local halfSize = OCEAN_SIZE / 2
local step = OCEAN_SIZE / GRID_SEGMENTS

-- 격자 정점과 UV를 생성합니다.
for zIndex = 0, GRID_SEGMENTS do
	vertexIds[zIndex] = {}
	uvIds[zIndex] = {}
	basePositions[zIndex] = {}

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
oceanSurface.Color = Color3.fromRGB(24, 125, 175)
oceanSurface.Transparency = 0.08
oceanSurface.Reflectance = 0.08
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

local elapsed = 0
local connection
connection = RunService.RenderStepped:Connect(function(deltaTime)
	elapsed += deltaTime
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
			editableMesh:SetPosition(
				vertexIds[zIndex][xIndex],
				getWavePosition(basePosition, timeNow, centerX, centerZ)
			)
		end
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
	if editableMesh then
		editableMesh:Destroy()
	end
end)

print("커스텀 거스트너 파도 표면이 생성되었습니다.")
