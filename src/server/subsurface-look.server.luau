-- Roblox에서 가능한 Subsurface Scattering(표면 아래 산란) 느낌을 위한 조명 보정.
-- Roblox에는 일반적인 SSS 셰이더가 없으므로 Future 조명 + 은은한 Bloom/ColorCorrection으로 근사합니다.
-- 실제 잎/지느러미의 빛 투과는 해당 메시의 재질/텍스처 설정이 추가로 필요합니다.

local Lighting = game:GetService("Lighting")

-- 열대 해안에 맞춘 부드러운 환경광과 선명한 수면 반사.
Lighting.EnvironmentDiffuseScale = 0.7
Lighting.EnvironmentSpecularScale = 0.9
Lighting.GlobalShadows = true
Lighting.ShadowSoftness = 0.35

-- 시간대 스크립트가 이후 Density/Color/Haze 등을 자연스럽게 변화시킵니다.
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
if not atmosphere then
	atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "OceanAtmosphere"
	atmosphere.Parent = Lighting
end
atmosphere.Density = 0.22
atmosphere.Offset = 0.1
atmosphere.Color = Color3.fromRGB(190, 225, 225)
atmosphere.Decay = Color3.fromRGB(80, 155, 170)
atmosphere.Glare = 0.15
atmosphere.Haze = 1.1

-- 기존 효과가 있으면 중복 생성하지 않고 설정만 갱신합니다.
local bloom = Lighting:FindFirstChild("SubsurfaceLookBloom")
if not bloom then
	bloom = Instance.new("BloomEffect")
	bloom.Name = "SubsurfaceLookBloom"
	bloom.Parent = Lighting
end

bloom.Intensity = 0.18
bloom.Size = 24
bloom.Threshold = 1.15
bloom.Enabled = true

local colorCorrection = Lighting:FindFirstChild("SubsurfaceLookColor")
if not colorCorrection then
	colorCorrection = Instance.new("ColorCorrectionEffect")
	colorCorrection.Name = "SubsurfaceLookColor"
	colorCorrection.Parent = Lighting
end

colorCorrection.Brightness = 0.01
colorCorrection.Contrast = 0.08
colorCorrection.Saturation = 0.04
colorCorrection.TintColor = Color3.fromRGB(245, 255, 250)
colorCorrection.Enabled = true

print("Subsurface Look 조명 보정 적용 완료 (Future + Bloom + ColorCorrection).")
