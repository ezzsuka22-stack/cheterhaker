-- DSV99 - Water Hack: auto-bhop above water, nothing else.
-- Over water: writes HRP Y each frame to surfaceY + Distance + hop arc.
-- Not over water: writes nothing. No land lock, no spoof stream, no extras.

local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local LP = Players.LocalPlayer

getgenv().__dsvwater = (getgenv().__dsvwater or 0) + 1
local GEN = getgenv().__dsvwater
-- kill any leftover loop from the old spoof script (different gen counter)
getgenv().__dsvspoof = (getgenv().__dsvspoof or 0) + 1

for _, root in ipairs({ game:GetService('CoreGui'), (gethui and gethui()) }) do
	if root then
		pcall(function()
			for _, g in ipairs(root:GetChildren()) do
				if g:IsA('ScreenGui') and g.Name:find('Water Hack') then g:Destroy() end
			end
		end)
	end
end

local Lighting = game:GetService('Lighting')

local CFG = { On = false, Dist = 3, NightVision = false }
local savedLighting = nil

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()
local Window = Rayfield:CreateWindow({
	Name = 'Water Hack',
	LoadingTitle = 'Loading',
	LoadingSubtitle = 'water bhop',
	ConfigurationSaving = { Enabled = false },
	KeySystem = false,
})
local Tab = Window:CreateTab('Main', 'waves')
Tab:CreateToggle({
	Name = 'Water Hack', CurrentValue = false,
	Callback = function(v) CFG.On = v end,
})
Tab:CreateSlider({
	Name = 'Distance From Water', Range = { 1, 10 }, Increment = 0.5,
	CurrentValue = 3, Callback = function(v) CFG.Dist = v end,
})
Tab:CreateToggle({
	Name = 'Night Vision', CurrentValue = false,
	Callback = function(v)
		CFG.NightVision = v
		if v and not savedLighting then
			savedLighting = {
				Brightness = Lighting.Brightness,
				ClockTime = Lighting.ClockTime,
				Ambient = Lighting.Ambient,
				OutdoorAmbient = Lighting.OutdoorAmbient,
				FogEnd = Lighting.FogEnd,
				FogStart = Lighting.FogStart,
			}
			local atmo = Lighting:FindFirstChildOfClass('Atmosphere')
			if atmo then savedLighting.AtmoDensity, savedLighting.AtmoHaze = atmo.Density, atmo.Haze end
			Lighting.Brightness = 2.5
			Lighting.ClockTime = 12
			Lighting.Ambient = Color3.new(1, 1, 1)
			Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
			Lighting.FogEnd = 1000000
			Lighting.FogStart = 0
			local atmo2 = Lighting:FindFirstChildOfClass('Atmosphere')
			if atmo2 then atmo2.Density, atmo2.Haze = 0, 0 end
		elseif not v and savedLighting then
			Lighting.Brightness = savedLighting.Brightness
			Lighting.ClockTime = savedLighting.ClockTime
			Lighting.Ambient = savedLighting.Ambient
			Lighting.OutdoorAmbient = savedLighting.OutdoorAmbient
			Lighting.FogEnd = savedLighting.FogEnd
			Lighting.FogStart = savedLighting.FogStart
			local atmo3 = Lighting:FindFirstChildOfClass('Atmosphere')
			if atmo3 and savedLighting.AtmoDensity then
				atmo3.Density, atmo3.Haze = savedLighting.AtmoDensity, savedLighting.AtmoHaze
			end
			savedLighting = nil
		end
	end,
})

Rayfield:Notify({ Title = 'Water Hack', Content = 'loaded', Duration = 3 })

local RP = RaycastParams.new()
RP.FilterType = Enum.RaycastFilterType.Exclude

RunService.Heartbeat:Connect(function(dt)
	if GEN ~= getgenv().__dsvwater or not CFG.On then return end
	local char = LP.Character
	local hrp = char and char:FindFirstChild('HumanoidRootPart')
	local hum = char and char:FindFirstChildOfClass('Humanoid')
	if not (hrp and hum) or hum.Health <= 0 then return end

	-- over water = ray down hits terrain (the game's water) or a water part
	-- before any solid ground
	RP.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(hrp.Position + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), RP)
	if not hit then return end
	local isWater = hit.Instance:IsA('Terrain')
		or hit.Material.Name:find('Water') ~= nil
		or hit.Material.Name:find('Lava') ~= nil
	if not isWater then return end

	-- perpetual hop arc above the surface; XZ untouched, Y eased to target
	local surfY = hit.Position.Y
	local phase = (os.clock() % 0.55) / 0.55
	local arcY = math.sin(phase * math.pi) * CFG.Dist * 0.6
	local targetY = surfY + CFG.Dist * 0.5 + arcY

	local pos = hrp.Position
	local y = pos.Y + math.clamp(targetY - pos.Y, -1.2, 1.2)
	hrp.CFrame = hrp.CFrame + Vector3.new(0, y - pos.Y, 0)
end)

print('[DSVWater] loaded GEN=' .. GEN)
