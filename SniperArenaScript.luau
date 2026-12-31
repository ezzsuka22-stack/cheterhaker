local Rayfield
local okRF = pcall(function()
    Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
end)
if not (okRF and Rayfield) then Rayfield = nil end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local LP = Players.LocalPlayer
local CFG = { MaxDist = 1000, ScreenFOV = 150, Silent = true, ESP = true, WallCheck = true, Sticky = true, Pred = 0.15 }
getgenv().__saGen = (getgenv().__saGen or 0) + 1
local GEN = getgenv().__saGen
getgenv().__sa = { CFG = CFG }
local stickyEntry = nil
-- kill leftovers from previous loads
pcall(function()
    local roots = {(gethui and gethui()) or game:GetService("CoreGui"), game:GetService("CoreGui")}
    for _, root in ipairs(roots) do
        for _, g in ipairs(root:GetChildren()) do
            if g:IsA("ScreenGui") and g.Name:sub(1, 9) == "ArcadeFOV" then g:Destroy() end
        end
    end
end)
for _, d in ipairs(workspace:GetDescendants()) do
    if d:IsA("Highlight") and d:GetAttribute("ArcadeESP") then pcall(function() d:Destroy() end) end
end
local targetList = {}
local espObjects = {}
local function cam() return workspace.CurrentCamera end
local gui = Instance.new("ScreenGui")
gui.Name = "ArcadeFOV3"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
local ring = Instance.new("Frame")
ring.AnchorPoint = Vector2.new(0.5, 0.5)
ring.BackgroundTransparency = 1
ring.BorderSizePixel = 0
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = ring
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(0, 255, 0)
stroke.Thickness = 2
stroke.Transparency = 0.4
stroke.Parent = ring
ring.Parent = gui
RunService.RenderStepped:Connect(function()
    local m = UIS:GetMouseLocation()
    ring.Position = UDim2.fromOffset(m.X, m.Y)
    ring.Size = UDim2.fromOffset(CFG.ScreenFOV * 2, CFG.ScreenFOV * 2)
end)
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
local function isCharacterPart(inst)
    local node = inst
    while node and node ~= workspace do
        if node:IsA("Model") and (node:FindFirstChildOfClass("Humanoid") or node:GetAttribute("Health") ~= nil or node:GetAttribute("hp") ~= nil or node:GetAttribute("FakeUserId") ~= nil or node:GetAttribute("State") ~= nil) then
            return true
        end
        node = node.Parent
    end
    return false
end
local function inRange(hrp, camPos)
    local ok, near = pcall(function()
        return hrp.Parent ~= nil and (hrp.Position - camPos).Magnitude <= CFG.MaxDist
    end)
    return ok and near == true
end
local function addTarget(list, d)
    local ok, res = pcall(function()
        if not d:IsA("Model") then return nil end
        local hrp = d:FindFirstChild("HumanoidRootPart", true)
        local head = d:FindFirstChild("Head", true)
        if hrp and head then return { model = d, hrp = hrp, head = head } end
        return nil
    end)
    if ok and res then list[#list+1] = res end
end
local function scanTargets()
    local c = cam()
    if not c then targetList = {} return end
    local camPos = c.CFrame.Position
    local list = {}
    local function tryAdd(d)
        pcall(function()
            if not d:IsA("Model") then return end
            local hrp = d:FindFirstChild("HumanoidRootPart", true)
            if hrp and inRange(hrp, camPos) then addTarget(list, d) end
        end)
    end
    for _, d in ipairs(workspace:GetDescendants()) do
        if d.Name == "HighlightHolder" then
            local p = d.Parent
            local isEnemy = false
            while p and p ~= workspace do
                if p.Name == "Enemy" then isEnemy = true break end
                p = p.Parent
            end
            if isEnemy then
                for _, m in ipairs(d:GetChildren()) do tryAdd(m) end
            end
        end
    end
    local world = workspace:FindFirstChild("World")
    if world then
        for _, room in ipairs(world:GetChildren()) do
            local ef = room:FindFirstChild("Entities")
            if ef then
                for _, d in ipairs(ef:GetChildren()) do tryAdd(d) end
            end
        end
    end
    for _, d in ipairs(workspace:GetChildren()) do
        if d:IsA("Model") and d:FindFirstChild("HumanoidRootPart") then tryAdd(d) end
    end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            pcall(function()
                local ch = p.Character
                if ch then
                    local hrp = ch:FindFirstChild("HumanoidRootPart", true)
                    if hrp and inRange(hrp, camPos) then addTarget(list, ch) end
                end
            end)
        end
    end
    targetList = list
end
task.spawn(function()
    while getgenv().__saGen == GEN do
        pcall(scanTargets)
        task.wait()
    end
end)
local function visible(pos)
    local c = cam()
    if not c then return false end
    local origin = c.CFrame.Position
    rayParams.FilterDescendantsInstances = LP.Character and { LP.Character } or {}
    local result = workspace:Raycast(origin, pos - origin, rayParams)
    if not result then return true end
    if isCharacterPart(result.Instance) then return true end
    return (result.Position - pos).Magnitude < 3
end
local function partVelocity(part)
    local ok, v = pcall(function() return part.AssemblyLinearVelocity end)
    if ok and typeof(v) == "Vector3" then return v end
    local ok2, v2 = pcall(function() return part.Velocity end)
    if ok2 and typeof(v2) == "Vector3" then return v2 end
    return Vector3.zero
end
local function aimPosFor(t)
    local part = t.head or t.hrp
    if not (part and part.Parent) then return nil end
    local pos = part.Position
    if CFG.Pred > 0 then
        pos = pos + partVelocity(part) * CFG.Pred
    end
    return pos, part
end
local function pickTarget()
    local c = cam()
    if not c then return nil end
    local m = UIS:GetMouseLocation()
    if CFG.Sticky and stickyEntry then
        local part = stickyEntry.head or stickyEntry.hrp
        if part and part.Parent then
            local okP, sp, onScreen = pcall(function() return c:WorldToViewportPoint(part.Position) end)
            if okP and onScreen then
                local d = (Vector2.new(sp.X, sp.Y) - Vector2.new(m.X, m.Y)).Magnitude
                local clear = (not CFG.WallCheck) or visible(part.Position)
                if d < CFG.ScreenFOV and clear then
                    return stickyEntry
                end
            end
        end
        stickyEntry = nil
    end
    local bestEntry, bestScore
    for _, t in ipairs(targetList) do
        local part = t.head or t.hrp
        if part and part.Parent then
            local okP, sp, onScreen = pcall(function() return c:WorldToViewportPoint(part.Position) end)
            if okP and onScreen then
                local d = (Vector2.new(sp.X, sp.Y) - Vector2.new(m.X, m.Y)).Magnitude
                local clear = (not CFG.WallCheck) or visible(part.Position)
                if d < CFG.ScreenFOV and (not bestScore or d < bestScore) and clear then
                    bestScore, bestEntry = d, t
                end
            end
        end
    end
    stickyEntry = bestEntry
    return bestEntry
end
local function bestTargetPoint()
    local t = pickTarget()
    local pos = t and (aimPosFor(t)) or nil
    getgenv().__sa.target = t and t.model.Name or nil
    getgenv().__sa.count = #targetList
    return pos
end
local function rewrite(args)
    if getgenv().__saGen ~= GEN then return end
    if not (CFG.Silent and type(args) == "table") then return end
    if not (args.Direction and args.Start) then return end
    pcall(scanTargets)
    local ok2, pos = pcall(bestTargetPoint)
    if not ok2 or not pos then return end
    args.Direction = (pos - args.Start).Unit
    if type(args.Bullets) == "table" then
        for _, b in ipairs(args.Bullets) do
            if type(b) == "table" then b.Direction = args.Direction end
        end
    end
end
local ok, CombatService = pcall(require, RS.Remote.CombatService)
if ok and CombatService then
    for _, fname in ipairs({"InvokeAction","FireAction","FireUnreliableAction"}) do
        local old = CombatService[fname]
        if type(old) == "function" then
            CombatService[fname] = function(self, action, args, ...)
                rewrite(args)
                return old(self, action, args, ...)
            end
        end
    end
end
local function refreshESP()
    for m, e in pairs(espObjects) do
        pcall(function() e.hl:Destroy() end)
    end
    espObjects = {}
    if not CFG.ESP then return end
    for _, t in ipairs(targetList) do
        local hl = Instance.new("Highlight")
        hl.FillColor = Color3.fromRGB(255, 60, 60)
        hl.OutlineColor = Color3.fromRGB(255, 120, 120)
        hl.FillTransparency = 0.75
        hl.OutlineTransparency = 0
        hl.Adornee = t.model
        hl.Parent = t.model
        hl:SetAttribute("ArcadeESP", true)
        espObjects[t.model] = { hl = hl }
    end
end
task.spawn(function() while getgenv().__saGen == GEN do task.wait(1) refreshESP() end end)
if Rayfield then
    local Window = Rayfield:CreateWindow({ Name = "Arcade", LoadingTitle = "Loading", LoadingSubtitle = "silent aim + esp", ConfigurationSaving = { Enabled = false }, KeySystem = false })
    local Tab = Window:CreateTab("Main", "crosshair")
    Tab:CreateToggle({ Name = "Silent Aim", CurrentValue = true, Callback = function(v) CFG.Silent = v end })
    Tab:CreateToggle({ Name = "ESP (Highlight)", CurrentValue = true, Callback = function(v) CFG.ESP = v; refreshESP() end })
    Tab:CreateToggle({ Name = "FOV Ring", CurrentValue = true, Callback = function(v) ring.Visible = v end })
    Tab:CreateToggle({ Name = "Wall Check", CurrentValue = true, Callback = function(v) CFG.WallCheck = v end })
    Tab:CreateSlider({ Name = "Max Distance", Range = {100,3000}, Increment = 50, CurrentValue = 1000, Callback = function(v) CFG.MaxDist = v; refreshESP() end })
    Tab:CreateSlider({ Name = "Crosshair FOV", Range = {50,500}, Increment = 10, CurrentValue = 150, Callback = function(v) CFG.ScreenFOV = v end })
    Rayfield:Notify({ Title = "Arcade", Content = "Loaded - RightShift", Duration = 4 })
else
    -- no loadstring/HttpGet on this executor: keybind fallback
    -- RightShift = master on/off, G = wall check, F = FOV ring
    local master = true
    UIS.InputBegan:Connect(function(input, gpe)
        if gpe then return end
        if input.KeyCode == Enum.KeyCode.RightShift then
            master = not master
            CFG.Silent, CFG.ESP = master, master
            ring.Visible = master
            refreshESP()
            print("[Arcade] master", master and "ON" or "OFF")
        elseif input.KeyCode == Enum.KeyCode.G then
            CFG.WallCheck = not CFG.WallCheck
            print("[Arcade] wallcheck", CFG.WallCheck and "ON" or "OFF")
        elseif input.KeyCode == Enum.KeyCode.F then
            ring.Visible = not ring.Visible
        end
    end)
    print("[Arcade] loaded - no UI lib, RightShift=master G=wallcheck F=ring")
end
return "loaded - clean server, 150px fov"
