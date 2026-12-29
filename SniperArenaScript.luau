local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local LP = Players.LocalPlayer
local cam = workspace.CurrentCamera

local fovCircle = Drawing.new("Circle")
fovCircle.Thickness = 1.5
fovCircle.NumSides = 64
fovCircle.Radius = 250
fovCircle.Filled = false
fovCircle.Visible = true
fovCircle.Color = Color3.fromRGB(255, 255, 255)
fovCircle.Transparency = 0.6

local CFG = {
    FOV = 250,
    MaxDist = 1000,
    AimPart = "Head",
    TeamCheck = true,
    TargetNPCs = true,
}

local state = { Aimbot = false, Silent = false, FOVCircle = true }

-- NPC/dummy cache: models with Humanoid + HumanoidRootPart that aren't player characters
-- find the live Entities folder (World.<roomId>.Entities)
local function getEntitiesFolder()
    local world = workspace:FindFirstChild("World")
    if not world then return nil end
    for _, room in ipairs(world:GetChildren()) do
        local e = room:FindFirstChild("Entities")
        if e then return e end
    end
    return nil
end

local function npcEntries()
    local list = {}
    local ents = getEntitiesFolder()
    if not ents then return list end
    for _, d in ipairs(ents:GetChildren()) do
        if d:IsA("Model") then
            local hrp = d:FindFirstChild("HumanoidRootPart", true)
            local head = d:FindFirstChild("Head", true)
            local hum = d:FindFirstChildOfClass("Humanoid")
            if hrp and head and hum and hum.Health > 0 then
                list[#list + 1] = { model = d, hrp = hrp, head = head, hum = hum }
            end
        end
    end
    return list
end

local function candidates()
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and (not CFG.TeamCheck or p.Team ~= LP.Team) then
            local c = p.Character
            local hrp = c and c:FindFirstChild("HumanoidRootPart")
            local hum = c and c:FindFirstChildOfClass("Humanoid")
            if hrp and hum and hum.Health > 0 then
                list[#list + 1] = { root = hrp, head = c:FindFirstChild("Head"), model = c }
            end
        end
    end
    if CFG.TargetNPCs then
        for _, n in ipairs(npcEntries()) do
            list[#list + 1] = { root = n.hrp, head = n.head, model = n.model }
        end
    end
    return list
end

local function getTarget()
    if not cam then return nil end
    local m = UIS:GetMouseLocation()
    local best, bestD, bestCand
    for _, c in ipairs(candidates()) do
        local dist = (c.root.Position - cam.CFrame.Position).Magnitude
        if dist < CFG.MaxDist then
            local sp, onScreen = cam:WorldToViewportPoint(c.root.Position)
            if onScreen then
                local d = (Vector2.new(sp.X, sp.Y) - Vector2.new(m.X, m.Y)).Magnitude
                if d < CFG.FOV and (not bestD or d < bestD) then
                    best, bestD, bestCand = c.model, d, c
                end
            end
        end
    end
    return best, bestCand
end

local function aimPoint(target, cand)
    local part
    if cand and cand.head and CFG.AimPart == "Head" then
        part = cand.head
    elseif typeof(target) == "Instance" and target:IsA("Model") then
        part = target:FindFirstChild(CFG.AimPart, true) or (cand and cand.root)
    elseif cand then
        part = cand.root
    end
    return part and part.Position or nil
end

RunService.RenderStepped:Connect(function()
    local m = UIS:GetMouseLocation()
    fovCircle.Position = m
    fovCircle.Radius = CFG.FOV
    fovCircle.Visible = state.FOVCircle
end)

-- aimbot binds AFTER the game's camera controller so it isn't overwritten
RunService:BindToRenderStep("ArcadeAimbot", Enum.RenderPriority.Last.Value, function()
    if state.Aimbot then
        local model, cand = getTarget()
        local pos = model and aimPoint(model, cand)
        if pos then
            cam.CFrame = CFrame.lookAt(cam.CFrame.Position, pos)
        end
    end
end)

local function rewrite(args)
    if not (state.Silent and type(args) == "table") then return end
    if not (args.Direction and args.Start) then return end
    local model, cand = getTarget()
    if not model then return end
    local pos = aimPoint(model, cand)
    if not pos then return end
    local dir = (pos - args.Start).Unit
    args.Direction = dir
    if type(args.Bullets) == "table" then
        for _, b in ipairs(args.Bullets) do
            if type(b) == "table" then b.Direction = dir end
        end
    end
end

local ok, CombatService = pcall(require, RS.Remote.CombatService)
if ok and CombatService then
    for _, fname in ipairs({"InvokeAction", "FireAction", "FireUnreliableAction"}) do
        local old = CombatService[fname]
        if type(old) == "function" then
            CombatService[fname] = function(self, action, args, ...)
                rewrite(args)
                return old(self, action, args, ...)
            end
        end
    end
end

local Window = Rayfield:CreateWindow({
    Name = "Arcade Aimbot",
    LoadingTitle = "Loading",
    LoadingSubtitle = "by you",
    ConfigurationSaving = { Enabled = false },
    KeySystem = false,
})
local Tab = Window:CreateTab("Main", "crosshair")
Tab:CreateToggle({ Name = "Aimbot", CurrentValue = false, Callback = function(v) state.Aimbot = v end })
Tab:CreateToggle({ Name = "Silent Aim", CurrentValue = false, Callback = function(v) state.Silent = v end })
Tab:CreateToggle({ Name = "FOV Circle", CurrentValue = true, Callback = function(v) state.FOVCircle = v end })
Tab:CreateToggle({ Name = "Target NPCs/Dummies", CurrentValue = true, Callback = function(v) CFG.TargetNPCs = v end })
Tab:CreateSlider({ Name = "FOV Size", Range = { 50, 800 }, Increment = 10, CurrentValue = 250, Callback = function(v) CFG.FOV = v end })
Tab:CreateSlider({ Name = "Max Distance", Range = { 100, 5000 }, Increment = 50, CurrentValue = 1000, Callback = function(v) CFG.MaxDist = v end })
Tab:CreateToggle({ Name = "Team Check", CurrentValue = true, Callback = function(v) CFG.TeamCheck = v end })
Tab:CreateDropdown({ Name = "Aim Part", Options = { "Head", "HumanoidRootPart" }, CurrentOption = "Head", Callback = function(v) CFG.AimPart = v end })
Rayfield:Notify({ Title = "Arcade", Content = "Loaded - RightShift", Duration = 4 })
