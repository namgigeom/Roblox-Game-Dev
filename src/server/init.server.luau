-- 기본 바다 생성
-- 이 코드는 서버에서 한 번 실행되어 모든 플레이어에게 같은 바다를 보여줍니다.

local Workspace = game:GetService("Workspace")

-- Rojo 기본 프로젝트에 포함된 회색 바닥판을 숨깁니다.
local baseplate = Workspace:FindFirstChild("Baseplate")
if baseplate then
	baseplate.Transparency = 1
	baseplate.CanCollide = false
	baseplate.CanTouch = false
	baseplate.CanQuery = false
end

-- 바다 판을 생성합니다.
local ocean = Instance.new("Part")
ocean.Name = "Ocean"
ocean.Size = Vector3.new(2048, 2, 2048)
ocean.Position = Vector3.new(0, -1, 0)
ocean.Anchored = true
ocean.CanCollide = false
ocean.CanTouch = false
ocean.CanQuery = false
ocean.Material = Enum.Material.SmoothPlastic
ocean.Color = Color3.fromRGB(24, 112, 170)
ocean.Transparency = 0.12
ocean.TopSurface = Enum.SurfaceType.Smooth
ocean.BottomSurface = Enum.SurfaceType.Smooth
ocean.Parent = Workspace

print("기본 바다가 생성되었습니다.")
