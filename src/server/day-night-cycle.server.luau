-- 6개 시간대별 Skybox 자동 전환
-- Lighting 안에 사용자가 삽입한 Sky 객체를 찾아 ServerStorage에 보관하고,
-- 현재 시간대의 Sky만 Lighting에 복제합니다.

local Lighting = game:GetService("Lighting")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local CYCLE_START_HOUR = 5
local REAL_SECONDS_PER_GAME_HOUR = 60 -- 실제 24분에 게임 내 하루
local TRANSITION_SECONDS = 12

local templateFolder = ServerStorage:FindFirstChild("SkyboxTemplates")
if not templateFolder then
	templateFolder = Instance.new("Folder")
	templateFolder.Name = "SkyboxTemplates"
	templateFolder.Parent = ServerStorage
end

local function normalizedName(value)
	return string.lower(value):gsub("[%s_%-]", "")
end

local function isDefaultStudioSky(sky)
	-- 스크린샷에서 확인된 기본 Roblox 하늘의 Back 텍스처 ID.
	-- 기본 하늘은 시간대 에셋으로 취급하지 않습니다.
	return string.find(sky.SkyboxBk, "1014342", 1, true) ~= nil
end

local found = {}
for _, child in ipairs(Lighting:GetChildren()) do
	if child:IsA("Sky") then
		table.insert(found, child)
	end
end

local skyByKey = {}
local genericSkies = {}

for _, sky in ipairs(found) do
	local name = normalizedName(sky.Name)
	if string.find(name, "early sunrise", 1, true) or string.find(name, "early sunrise", 1, true) then
		skyByKey.dawn = sky
	elseif string.find(name, "candymorning", 1, true) then
		skyByKey.morning = sky
	elseif string.find(name, "brightbluesky", 1, true) then
		skyByKey.day = sky
	elseif name == "sunset" then
		skyByKey.sunset = sky
	elseif not isDefaultStudioSky(sky) then
		table.insert(genericSkies, sky)
	end
end

-- Creator Store에서 삽입된 일부 Sky는 이름이 기본값인 "Sky"로 들어옵니다.
-- 남은 두 개를 황혼/밤으로 사용합니다.
if not skyByKey.twilight then
	skyByKey.twilight = genericSkies[1]
end
if not skyByKey.night then
	skyByKey.night = genericSkies[2]
end

local requiredKeys = {"dawn", "morning", "day", "sunset", "twilight", "night"}
local missing = {}
for _, key in ipairs(requiredKeys) do
	if not skyByKey[key] then
		table.insert(missing, key)
	end
end

if #missing > 0 then
	warn("시간대 Skybox를 모두 찾지 못했습니다. 누락: " .. table.concat(missing, ", "))
	warn("Lighting에 삽입한 Sky 이름과 기본 하늘 여부를 확인해야 합니다.")
end

-- 원본 Sky들은 ServerStorage에 보관해 여러 Sky가 동시에 렌더링되지 않게 합니다.
for key, sky in pairs(skyByKey) do
	if sky and sky.Parent == Lighting then
		sky.Name = "Template_" .. key
		sky.Parent = templateFolder
	end
end

-- 기본 Studio Sky도 화면에 남지 않도록 템플릿 폴더로 옮깁니다.
for _, sky in ipairs(found) do
	if sky.Parent == Lighting then
		sky.Name = "Unused_" .. sky.Name
		sky.Parent = templateFolder
	end
end

local activeSky = nil
local currentPeriod = nil

local periods = {
	{key = "dawn", startHour = 5, endHour = 7, brightness = 2.0, ambient = Color3.fromRGB(105, 100, 125), outdoor = Color3.fromRGB(145, 125, 130), exposure = -0.05},
	{key = "morning", startHour = 7, endHour = 10, brightness = 2.4, ambient = Color3.fromRGB(135, 145, 155), outdoor = Color3.fromRGB(165, 175, 185), exposure = 0.05},
	{key = "day", startHour = 10, endHour = 16, brightness = 3.0, ambient = Color3.fromRGB(150, 160, 170), outdoor = Color3.fromRGB(185, 195, 205), exposure = 0.1},
	{key = "sunset", startHour = 16, endHour = 19, brightness = 2.0, ambient = Color3.fromRGB(150, 105, 90), outdoor = Color3.fromRGB(190, 130, 100), exposure = 0.0},
	{key = "twilight", startHour = 19, endHour = 21, brightness = 1.2, ambient = Color3.fromRGB(75, 75, 115), outdoor = Color3.fromRGB(95, 85, 130), exposure = -0.15},
	{key = "night", startHour = 21, endHour = 5, brightness = 0.65, ambient = Color3.fromRGB(35, 45, 75), outdoor = Color3.fromRGB(45, 55, 90), exposure = -0.35},
}

local function getPeriod(hour)
	for _, period in ipairs(periods) do
		if period.startHour < period.endHour then
			if hour >= period.startHour and hour < period.endHour then
				return period
			end
		elseif hour >= period.startHour or hour < period.endHour then
			return period
		end
	end
	return periods[1]
end

local function activatePeriod(period)
	if currentPeriod == period.key then
		return
	end
	currentPeriod = period.key

	if activeSky then
		activeSky:Destroy()
		activeSky = nil
	end

	local template = skyByKey[period.key]
	if template then
		activeSky = template:Clone()
		activeSky.Name = "ActiveTimeOfDaySky"
		activeSky.Parent = Lighting
	else
		warn("Skybox 템플릿이 없어 기존 하늘을 유지합니다: " .. period.key)
	end

	local tweenInfo = TweenInfo.new(TRANSITION_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	TweenService:Create(Lighting, tweenInfo, {
		Brightness = period.brightness,
		Ambient = period.ambient,
		OutdoorAmbient = period.outdoor,
		ExposureCompensation = period.exposure,
	}):Play()

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		local atmosphereColor = period.outdoor:Lerp(Color3.fromRGB(210, 220, 230), 0.35)
		TweenService:Create(atmosphere, tweenInfo, {
			Color = atmosphereColor,
			Density = period.key == "night" and 0.28 or 0.22,
			Haze = period.key == "day" and 1.0 or 1.6,
			Glare = period.key == "sunset" and 0.25 or 0.08,
		}):Play()
	end

	print(string.format("시간대 변경: %s (게임 시각 %.2f)", period.key, Lighting.ClockTime))
end

local startedAt = os.clock()
local elapsedGameHours = 0

while true do
	elapsedGameHours = (os.clock() - startedAt) / REAL_SECONDS_PER_GAME_HOUR
	local gameHour = (CYCLE_START_HOUR + elapsedGameHours) % 24
	Lighting.ClockTime = gameHour
	activatePeriod(getPeriod(gameHour))
	task.wait(1)
end
