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
    AimPart = 'Head', Miss = 15,
}
getgenv().__mvsa = (getgenv().__mvsa or 0) + 1
local GEN = getgenv().__mvsa
local pickTarget
local espObjects
local isEnemy
local getGun
local lastTrigger = 0
local lastAimTarget = nil
local aimAcquireTime = 0

pcall(function()
    local roots = {(gethui and gethui()) or game:GetService('CoreGui'), game:GetService('CoreGui')}
    for _, root in ipairs(roots) do
        for _, g in ipairs(root:GetChildren()) do
            if g:IsA('ScreenGui') and (g.Name:sub(1, 7) == 'MVSAUI_' or g.Name:sub(1, 8) == 'MVSAFov_') then g:Destroy() end
        end
    end
end)
for _, d in ipairs(workspace:GetDescendants()) do
    if d:IsA('Highlight') and d:GetAttribute('MVSAESP') then pcall(function() d:Destroy() end) end
end

-- Drawing-based visuals: zero Instances in the game tree
local fovRing = Drawing.new('Circle')
fovRing.Thickness = CFG.RingThick
fovRing.NumSides = 64
fovRing.Filled = false
fovRing.Color = CFG.RingColor
fovRing.Transparency = 0.4
fovRing.Visible = false
fovRing.ZIndex = 10

local function espColor()
    if CFG.ESPRainbow then
        return Color3.fromHSV(os.clock() % 1, 0.85, 1)
    end
    return CFG.ESPColor
end

RunService.RenderStepped:Connect(function()
    if getgenv().__mvsa ~= GEN then
        fovRing.Visible = false
        if espObjects then
            for _, e in pairs(espObjects) do pcall(function() e.box.Visible = false end) end
        end
        return
    end
    fovRing.Visible = CFG.FOVRing
    if CFG.FOVRing then
        local s = UIS:GetMouseLocation()
        fovRing.Position = s
        fovRing.Radius = CFG.FOV
        fovRing.Thickness = CFG.RingThick
        fovRing.Color = CFG.RingRainbow and Color3.fromHSV(os.clock() % 1, 1, 1) or CFG.RingColor
    end
    if CFG.ESPRainbow and espObjects then
        local c = espColor()
        for _, e in pairs(espObjects) do e.box.Color = c end
    end
    if espObjects then
        local cam = workspace.CurrentCamera
        for char, e in pairs(espObjects) do
            local hrp = char and char:FindFirstChild('HumanoidRootPart')
            local head = char and char:FindFirstChild('Head')
            if not (cam and hrp and head) then
                e.box.Visible = false
            else
                local top = cam:WorldToViewportPoint(head.Position + Vector3.new(0, 0.6, 0))
                local bot = cam:WorldToViewportPoint(hrp.Position - Vector3.new(0, 3, 0))
                if top and bot and top.Z > 0 and bot.Z > 0 then
                    local h = math.abs(bot.Y - top.Y)
                    local w = h * 0.45
                    e.box.Size = Vector2.new(w, h)
                    e.box.Position = Vector2.new((top.X + bot.X) / 2 - w / 2, math.min(top.Y, bot.Y))
                    e.box.Visible = CFG.ESP
                    e.box.Thickness = 1.5
                    e.box.Color = espColor()
                else
                    e.box.Visible = false
                end
            end
        end
    end
    if CFG.Aimbot and pickTarget then
        local targetP, pos = pickTarget()
        local cam = workspace.CurrentCamera
        if pos and cam then
            if targetP ~= lastAimTarget then
                lastAimTarget = targetP
                aimAcquireTime = os.clock()
            end
            if os.clock() - aimAcquireTime >= 0.12 then
                local jitter = CFG.Miss > 0 and math.random() * 100 < CFG.Miss
                local spread = jitter and 3.5 or 0.8
                pos = pos + Vector3.new(
                    (math.random() - 0.5) * spread,
                    (math.random() - 0.5) * spread,
                    (math.random() - 0.5) * spread
                )
                local goal = CFrame.lookAt(cam.CFrame.Position, pos)
                local a = math.clamp(1 / math.max(CFG.Smooth, 1), 0.02, 1)
                cam.CFrame = cam.CFrame:Lerp(goal, a)
            end
        else
            lastAimTarget = nil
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
    for char, e in pairs(espObjects) do
        pcall(function() e.box:Remove() end)
        espObjects[char] = nil
    end
    for p in pairs(predictors) do
        if not p.Character then predictors[p] = nil end
    end
    if not CFG.ESP or getgenv().__mvsa ~= GEN then return end
    for _, p in ipairs(Players:GetPlayers()) do
        local hum = p.Character and p.Character:FindFirstChildOfClass('Humanoid')
        if isEnemy(p) and p.Character and (not hum or hum.Health > 0) and not espObjects[p.Character] then
            local box = Drawing.new('Square')
            box.Filled = false
            box.Thickness = 1.5
            box.Color = espColor()
            box.Visible = false
            box.ZIndex = 10
            espObjects[p.Character] = { box = box, player = p }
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
        return math.clamp(getPing() * 0.8 + 0.01, 0.02, 0.12)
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
            local char = p.Character
            local aimPart
            if CFG.AimPart == 'Body' then
                aimPart = char and (char:FindFirstChild('UpperTorso', true)
                    or char:FindFirstChild('Torso', true)
                    or char:FindFirstChild('HumanoidRootPart', true))
            else
                aimPart = char and (char:FindFirstChild('Head', true)
                    or char:FindFirstChild('HumanoidRootPart', true))
            end
            local tHRP = char and char:FindFirstChild('HumanoidRootPart', true)
            local thum = char and char:FindFirstChildOfClass('Humanoid')
            if aimPart and tHRP and thum and thum.Health > 0 then
                local aimPos = predictPos(p, aimPart, tHRP)
                if (aimPart.Position - hrp.Position).Magnitude <= CFG.MaxDist then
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

local ATab = Window:CreateTab('Aimbot', 'crosshair')
ATab:CreateToggle({ Name = 'Aimbot (Camera Lock)', CurrentValue = true, Callback = function(v) CFG.Aimbot = v end })
ATab:CreateToggle({ Name = 'Wall Check', CurrentValue = true, Callback = function(v) CFG.WallCheck = v end })
ATab:CreateToggle({ Name = 'Prediction (auto ping)', CurrentValue = true, Callback = function(v) CFG.AutoPred = v end })
ATab:CreateDropdown({ Name = 'Aim Part', Options = { 'Head', 'Body' }, CurrentOption = 'Head', Callback = function(v) CFG.AimPart = v end })
ATab:CreateSlider({ Name = 'FOV', Range = { 50, 800 }, Increment = 10, CurrentValue = 200, Callback = function(v) CFG.FOV = v end })
ATab:CreateSlider({ Name = 'Max Distance', Range = { 50, 3000 }, Increment = 50, CurrentValue = 1000, Callback = function(v) CFG.MaxDist = v; refreshESP() end })
ATab:CreateSlider({ Name = 'Smooth (higher=slower)', Range = { 1, 30 }, Increment = 1, CurrentValue = 8, Callback = function(v) CFG.Smooth = v end })
ATab:CreateSlider({ Name = 'Miss %', Range = { 0, 50 }, Increment = 5, CurrentValue = 15, Callback = function(v) CFG.Miss = v end })

local VTab = Window:CreateTab('Visuals')
VTab:CreateToggle({ Name = 'ESP', CurrentValue = true, Callback = function(v) CFG.ESP = v; refreshESP() end })
VTab:CreateColorPicker({ Name = 'ESP Color', Color = CFG.ESPColor, Callback = function(v) CFG.ESPColor = v; refreshESP() end })
VTab:CreateToggle({ Name = 'Rainbow ESP', CurrentValue = false, Callback = function(v) CFG.ESPRainbow = v; refreshESP() end })
VTab:CreateToggle({ Name = 'FOV Ring', CurrentValue = true, Callback = function(v) CFG.FOVRing = v end })
VTab:CreateSlider({ Name = 'Ring Thickness', Range = { 1, 10 }, Increment = 1, CurrentValue = 2, Callback = function(v) CFG.RingThick = v end })
VTab:CreateColorPicker({ Name = 'Ring Color', Color = CFG.RingColor, Callback = function(v) CFG.RingColor = v end })
VTab:CreateToggle({ Name = 'Rainbow Ring', CurrentValue = false, Callback = function(v) CFG.RingRainbow = v end })

local CTab = Window:CreateTab('Combat')
CTab:CreateToggle({ Name = 'Triggerbot', CurrentValue = false, Callback = function(v) CFG.Triggerbot = v end })
CTab:CreateDropdown({ Name = 'Trigger Part', Options = { 'Head', 'Body' }, CurrentOption = 'Head', Callback = function(v) CFG.TriggerPart = v end })

Rayfield:Notify({ Title = 'MV Aimbot', Content = 'Loomy - enjoy', Duration = 4 })
refreshESP()
while true do
    if getgenv().__mvsa == GEN then refreshESP() end
    task.wait(1)
end
