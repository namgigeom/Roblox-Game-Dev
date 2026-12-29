-- Roblox에서 가능한 Subsurface Scattering(표면 아래 산란) 느낌을 위한 조명 보정.
-- Roblox에는 일반적인 SSS 셰이더가 없으므로 Future 조명 + 은은한 Bloom/ColorCorrection으로 근사합니다.
-- 실제 잎/지느러미의 빛 투과는 해당 메시의 재질/텍스처 설정이 추가로 필요합니다.

local Lighting = game:GetService("Lighting")

-- 반사광과 환경광을 충분히 활용합니다.
Lighting.EnvironmentDiffuseScale = 1
Lighting.EnvironmentSpecularScale = 1
Lighting.GlobalShadows = true
Lighting.ShadowSoftness = 0.35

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

colorCorrection.Brightness = 0.015
colorCorrection.Contrast = 0.035
colorCorrection.Saturation = 0.06
colorCorrection.TintColor = Color3.fromRGB(255, 247, 232)
colorCorrection.Enabled = true

print("Subsurface Look 조명 보정 적용 완료 (Future + Bloom + ColorCorrection).")
