local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()
local Players = game:GetService('Players')
local RS = game:GetService('ReplicatedStorage')
local UIS = game:GetService('UserInputService')
local RunService = game:GetService('RunService')
local Stats = game:GetService('Stats')
local LP = Players.LocalPlayer
local MatchState = require(RS.Client.Modules.MatchState)
local CFG = {
    Aimbot = true, WallCheck = true, ESP = true, FOVRing = true,
    FOV = 200, MaxDist = 1000, AutoPred = true, Smooth = 8,
    RingThick = 2, RingColor = Color3.fromRGB(0, 255, 0), RingRainbow = false,
    ESPColor = Color3.fromRGB(255, 60, 60), ESPRainbow = false,
    Triggerbot = false, TriggerPart = 'Head',
}
getgenv().__mvsa = (getgenv().__mvsa or 0) + 1
local GEN = getgenv().__mvsa
local pickTarget
local espObjects
local isEnemy
local getGun
local lastTrigger = 0

pcall(function()
    local roots = {(gethui and gethui()) or game:GetService('CoreGui'), game:GetService('CoreGui')}
    for _, root in ipairs(roots) do
        for _, g in ipairs(root:GetChildren()) do
            if g:IsA('ScreenGui') and g.Name:sub(1, 8) == 'MVSAFov_' then g:Destroy() end
        end
    end
end)
for _, d in ipairs(workspace:GetDescendants()) do
    if d:IsA('Highlight') and d:GetAttribute('MVSAESP') then pcall(function() d:Destroy() end) end
end

local gui = Instance.new('ScreenGui')
gui.Name = 'MVSAFov_' .. GEN
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = (gethui and gethui()) or game:GetService('CoreGui')
local ring = Instance.new('Frame')
ring.AnchorPoint = Vector2.new(0.5, 0.5)
ring.BackgroundTransparency = 1
ring.BorderSizePixel = 0
local corner = Instance.new('UICorner'); corner.CornerRadius = UDim.new(1, 0); corner.Parent = ring
local stroke = Instance.new('UIStroke')
stroke.Color = Color3.fromRGB(0, 255, 0); stroke.Thickness = 2; stroke.Transparency = 0.4
stroke.Parent = ring
ring.Parent = gui
RunService.RenderStepped:Connect(function()
    if getgenv().__mvsa ~= GEN then
        ring.Visible = false
        return
    end
    ring.Visible = CFG.FOVRing
    local s = UIS:GetMouseLocation()
    ring.Position = UDim2.fromOffset(s.X, s.Y)
    ring.Size = UDim2.fromOffset(CFG.FOV * 2, CFG.FOV * 2)
    stroke.Thickness = CFG.RingThick
    stroke.Color = CFG.RingRainbow and Color3.fromHSV(os.clock() % 1, 1, 1) or CFG.RingColor
    if CFG.ESPRainbow then
        local hue = os.clock() % 1
        local c = Color3.fromHSV(hue, 0.85, 1)
        for _, e in pairs(espObjects) do
            e.hl.FillColor = c
            e.hl.OutlineColor = Color3.fromHSV((hue + 0.08) % 1, 0.6, 1)
        end
    end
    if CFG.Aimbot and pickTarget then
        local _, pos = pickTarget()
        local cam = workspace.CurrentCamera
        if pos and cam then
            pos = pos + Vector3.new(
                (math.random() - 0.5) * 0.8,
                (math.random() - 0.5) * 0.8,
                (math.random() - 0.5) * 0.8
            )
            local goal = CFrame.lookAt(cam.CFrame.Position, pos)
            local a = math.clamp(1 / math.max(CFG.Smooth, 1), 0.02, 1)
            cam.CFrame = cam.CFrame:Lerp(goal, a)
        end
    end
    if CFG.Triggerbot and isEnemy and getGun then
        local cam = workspace.CurrentCamera
        local char = LP.Character
        if cam and char then
            local rp = RaycastParams.new()
            rp.FilterType = Enum.RaycastFilterType.Exclude
            rp.FilterDescendantsInstances = { char }
            local res = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 1000, rp)
            if res then
                local model = res.Instance:FindFirstAncestorOfClass('Model')
                local pl = model and Players:GetPlayerFromCharacter(model)
                if pl and isEnemy(pl) then
                    local partOK = CFG.TriggerPart == 'Body' or res.Instance.Name == 'Head'
                    if partOK and os.clock() - lastTrigger > 0.2 then
                        lastTrigger = os.clock()
                        local gun = getGun()
                        if gun then pcall(function() gun:Activate() end) end
                    end
                end
            end
        end
    end
end)

isEnemy = function(p)
    if p == LP or not p.Character then return false end
    local okT, sameT = pcall(MatchState.sameTeam, p, LP)
    if okT and sameT then return false end
    local okG, sameG = pcall(MatchState.sameGame, p, LP)
    if okG and not sameG then return false end
    return true
end

local predictors = {}
espObjects = {}
local function refreshESP()
    for m, e in pairs(espObjects) do pcall(function() e.hl:Destroy() end) end
    espObjects = {}
    for p in pairs(predictors) do
        if not p.Character then predictors[p] = nil end
    end
    if not CFG.ESP or getgenv().__mvsa ~= GEN then return end
    for _, p in ipairs(Players:GetPlayers()) do
        if isEnemy(p) and p.Character then
            local hl = Instance.new('Highlight')
            hl.FillColor = CFG.ESPColor
            hl.OutlineColor = CFG.ESPColor:Lerp(Color3.new(1, 1, 1), 0.4)
            hl.FillTransparency = 0.75; hl.OutlineTransparency = 0
            hl.Adornee = p.Character; hl.Parent = p.Character
            hl:SetAttribute('MVSAESP', true)
            espObjects[p.Character] = { hl = hl }
        end
    end
end

getGun = function()
    local c = LP.Character
    if not c then return nil end
    for _, t in ipairs(c:GetChildren()) do
        if t:FindFirstChild('fire') and t:FindFirstChild('showBeam') and t:FindFirstChild('Handle') then
            return t
        end
    end
    return nil
end

local function visible(pos, targetChar)
    local cam = workspace.CurrentCamera
    if not cam then return false end
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    rp.FilterDescendantsInstances = { LP.Character }
    local res = workspace:Raycast(cam.CFrame.Position, pos - cam.CFrame.Position, rp)
    if not res then return true end
    if targetChar and res.Instance:IsDescendantOf(targetChar) then return true end
    return (res.Position - pos).Magnitude < 3
end

local function getPing()
    local ok, v = pcall(function()
        return Stats.Network.ServerStatsItem['Data Ping']:GetValue()
    end)
    if ok and type(v) == 'number' then return v / 1000 end
    return 0.1
end

local function partVelocity(part)
    local ok, v = pcall(function() return part.AssemblyLinearVelocity end)
    if ok and typeof(v) == 'Vector3' then return v end
    return Vector3.zero
end

local function getLead()
    if CFG.AutoPred then
        return math.clamp(getPing() * 1.2 + 0.02, 0.03, 0.2)
    end
    return 0
end

local function predictPos(p, head, hrpPart)
    local now = os.clock()
    local lead = getLead()
    local st = predictors[p]
    if not st or st.hrp ~= hrpPart then
        st = { hrp = hrpPart, pos = hrpPart.Position, t = now, vel = Vector3.zero }
        predictors[p] = st
    end
    local dt = now - st.t
    if dt > 0.001 and dt < 1 then
        local measured = (hrpPart.Position - st.pos) / dt
        local phys = partVelocity(hrpPart)
        local target = phys.Magnitude > 0.5 and phys:Lerp(measured, 0.4) or measured
        st.vel = st.vel:Lerp(target, math.clamp(dt * 12, 0, 1))
        st.pos, st.t = hrpPart.Position, now
    elseif dt >= 1 then
        st.pos, st.t = hrpPart.Position, now
    end
    return head.Position + st.vel * lead
end

pickTarget = function()
    if not CFG.Aimbot then return nil end
    local cam = workspace.CurrentCamera
    local gun = getGun()
    if not cam or not gun then return nil end
    local hrp = LP.Character and LP.Character:FindFirstChild('HumanoidRootPart')
    local hum = LP.Character and LP.Character:FindFirstChildOfClass('Humanoid')
    if not (hrp and hum and hum.Health > 0) then return nil end
    local center = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
    local bestP, bestPos, bestGun, bestHrp
    local bestD
    for _, p in ipairs(Players:GetPlayers()) do
        if isEnemy(p) then
            local head = p.Character and (p.Character:FindFirstChild('Head', true)
                or p.Character:FindFirstChild('HumanoidRootPart', true))
            local tHRP = p.Character and p.Character:FindFirstChild('HumanoidRootPart', true)
            if head and tHRP then
                local aimPos = predictPos(p, head, tHRP)
                if (head.Position - hrp.Position).Magnitude <= CFG.MaxDist then
                    local sp, on = cam:WorldToViewportPoint(aimPos)
                    if on then
                        local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                        if d < CFG.FOV and (not bestD or d < bestD) then
                            if not CFG.WallCheck or visible(aimPos, p.Character) then
                                bestP, bestPos, bestGun, bestHrp, bestD = p, aimPos, gun, hrp, d
                            end
                        end
                    end
                end
            end
        end
    end
    return bestP, bestPos, bestGun, bestHrp
end

local Window = Rayfield:CreateWindow({ Name = 'MV Aimbot', LoadingTitle = 'Loading', LoadingSubtitle = 'Murderers VS Sheriffs', ConfigurationSaving = { Enabled = false }, KeySystem = false })
local Tab = Window:CreateTab('Aimbot', 'crosshair')
Tab:CreateToggle({ Name = 'Aimbot (Camera Lock)', CurrentValue = true, Callback = function(v) CFG.Aimbot = v end })
Tab:CreateToggle({ Name = 'Wall Check', CurrentValue = true, Callback = function(v) CFG.WallCheck = v end })
Tab:CreateSlider({ Name = 'FOV', Range = { 50, 800 }, Increment = 10, CurrentValue = 200, Callback = function(v) CFG.FOV = v end })
Tab:CreateSlider({ Name = 'Max Distance', Range = { 50, 3000 }, Increment = 50, CurrentValue = 1000, Callback = function(v) CFG.MaxDist = v; refreshESP() end })
Tab:CreateToggle({ Name = 'Prediction (auto ping)', CurrentValue = true, Callback = function(v) CFG.AutoPred = v end })
Tab:CreateSlider({ Name = 'Smooth (higher=slower)', Range = { 1, 30 }, Increment = 1, CurrentValue = 8, Callback = function(v) CFG.Smooth = v end })
Tab:CreateToggle({ Name = 'Triggerbot', CurrentValue = false, Callback = function(v) CFG.Triggerbot = v end })
Tab:CreateDropdown({ Name = 'Trigger Part', Options = { 'Head', 'Body' }, CurrentOption = 'Head', Callback = function(v) CFG.TriggerPart = v end })

local VTab = Window:CreateTab('Visuals')
VTab:CreateToggle({ Name = 'FOV Ring', CurrentValue = true, Callback = function(v) CFG.FOVRing = v end })
VTab:CreateSlider({ Name = 'Ring Thickness', Range = { 1, 10 }, Increment = 1, CurrentValue = 2, Callback = function(v) CFG.RingThick = v end })
VTab:CreateColorPicker({ Name = 'Ring Color', Color = CFG.RingColor, Callback = function(v) CFG.RingColor = v end })
VTab:CreateToggle({ Name = 'Rainbow Ring', CurrentValue = false, Callback = function(v) CFG.RingRainbow = v end })
VTab:CreateToggle({ Name = 'ESP (Highlight)', CurrentValue = true, Callback = function(v) CFG.ESP = v; refreshESP() end })
VTab:CreateColorPicker({ Name = 'ESP Color', Color = CFG.ESPColor, Callback = function(v) CFG.ESPColor = v; refreshESP() end })
VTab:CreateToggle({ Name = 'Rainbow ESP', CurrentValue = false, Callback = function(v) CFG.ESPRainbow = v; refreshESP() end })

Rayfield:Notify({ Title = 'MV Aimbot', Content = 'Enjoy - script from Loomy', Duration = 6 })
while true do
    if getgenv().__mvsa == GEN then refreshESP() end
    task.wait(1)
end
