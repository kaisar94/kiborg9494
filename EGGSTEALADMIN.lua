-- Luau, Roblox executor, client-side (SOLARA-friendly)
-- Kaisar Lite v51 — v50 + Fly + Admin (noclip, invis, fullbright, esp, spectate, clicktp и т.д.)

print("[Kaisar Lite v51] BOOT")
local ok, err = pcall(function()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenSvc = game:GetService("TweenService")
local HttpSvc = game:GetService("HttpService")
local SoundSvc = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local WS = workspace
local LP = Players.LocalPlayer

local function getPG() return LP:FindFirstChildOfClass("PlayerGui") end
local PlayerGui = getPG()
if not PlayerGui then
    local t0 = tick()
    repeat task.wait(0.1); PlayerGui = getPG() until PlayerGui or tick() - t0 > 10
end
if not PlayerGui then warn("[Kaisar v51] нет PlayerGui"); return end
for _, o in ipairs(PlayerGui:GetChildren()) do
    if o:IsA("ScreenGui") and o.Name:match("^Kaisar") then pcall(function() o:Destroy() end) end
end

local CFG = "kaisar_v51.json"
local PROG = "kaisar_v51_progress.json"
local SEL = "kaisar_v51_selected.json"

local C = {
    bg=Color3.fromRGB(10,10,14), bgDeep=Color3.fromRGB(6,6,10), card=Color3.fromRGB(20,20,28),
    card2=Color3.fromRGB(28,28,40), hover=Color3.fromRGB(46,46,66),
    accent=Color3.fromRGB(168,85,247), accent2=Color3.fromRGB(99,102,241), neon=Color3.fromRGB(217,70,239),
    cyan=Color3.fromRGB(34,211,238), green=Color3.fromRGB(34,197,94), red=Color3.fromRGB(239,68,68),
    gold=Color3.fromRGB(250,204,21), orange=Color3.fromRGB(251,146,60),
    text=Color3.fromRGB(240,240,248), text2=Color3.fromRGB(180,180,200),
    dim=Color3.fromRGB(120,120,140), border=Color3.fromRGB(48,48,68), border2=Color3.fromRGB(64,64,92),
}

local function mk(cls, props, parent)
    local o = Instance.new(cls)
    for k, v in pairs(props) do pcall(function() o[k] = v end) end
    o.Parent = parent; return o
end
local function round(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 8); c.Parent = o; return c end
local function stroke(o, col, th, tr)
    local s = Instance.new("UIStroke"); s.Color = col or C.border; s.Thickness = th or 1
    s.Transparency = tr or 0; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = o; return s
end
local function pad(o, p)
    local pd = Instance.new("UIPadding")
    pd.PaddingLeft = UDim.new(0, p); pd.PaddingRight = UDim.new(0, p)
    pd.PaddingTop = UDim.new(0, p); pd.PaddingBottom = UDim.new(0, p); pd.Parent = o
end
local function grad(o, c1, c2, rot)
    local g = Instance.new("UIGradient"); g.Color = ColorSequence.new(c1, c2); g.Rotation = rot or 90; g.Parent = o; return g
end
local function gradTri(o, c1, c2, c3, rot)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, c1),
        ColorSequenceKeypoint.new(0.5, c2),
        ColorSequenceKeypoint.new(1, c3),
    })
    g.Rotation = rot or 90; g.Parent = o; return g
end
local function tween(o, ti, props) local t = TweenSvc:Create(o, ti, props); t:Play(); return t end
local function fmtDist(d) if d >= 1000 then return ("%.1fkm"):format(d/1000) end return ("%.0fm"):format(d) end

local function getHum() local c = LP.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local function getRoot() local c = LP.Character; return c and c:FindFirstChild("HumanoidRootPart") end
local function getBP() return LP:FindFirstChildOfClass("Backpack") end
local function objPos(o)
    local ok2, p = pcall(function()
        if o:IsA("BasePart") then return o.Position end
        local pp = o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")
        return pp and pp.Position
    end)
    return ok2 and p or nil
end
local function sound(id)
    pcall(function()
        local s = Instance.new("Sound"); s.SoundId = "rbxassetid://"..id
        s.Volume = 0.22; s.Parent = SoundSvc; s:Play()
        task.delay(4, function() if s then s:Destroy() end end)
    end)
end
local SFX = { ok=12221967, fail=4612375236, tp=6895079853, spawn=9118823103 }

local API = {
    fireclickdetector = type(fireclickdetector) == "function",
    firetouchinterest = type(firetouchinterest) == "function",
    fireproximityprompt = type(fireproximityprompt) == "function",
    writefile = type(writefile) == "function",
    readfile = type(readfile) == "function",
    identifyexecutor = type(identifyexecutor) == "function",
}
local function executorName()
    if API.identifyexecutor then local ok2, n = pcall(identifyexecutor); return ok2 and tostring(n) or "unknown" end
    return "unknown"
end

local function isEggStr(name)
    if type(name) ~= "string" then return false end
    return string.find(string.lower(name), "egg", 1, true) ~= nil
end

local KIND_INFO = {
    egg={icon="🥚", color=Color3.fromRGB(250,204,21), name="Яйца"},
    prompt={icon="🔘", color=Color3.fromRGB(34,211,238), name="Prompt"},
    click={icon="👆", color=Color3.fromRGB(168,85,247), name="Click"},
    tool={icon="🛠", color=Color3.fromRGB(34,197,94), name="Tool"},
    model={icon="📦", color=Color3.fromRGB(148,163,184), name="Model"},
    part={icon="🔷", color=Color3.fromRGB(148,163,184), name="Part"},
}

local function detectKind(o)
    local ok2, res = pcall(function()
        if o == WS then return nil end
        if LP.Character and o:IsDescendantOf(LP.Character) then return nil end
        local bp = getBP(); if bp and o:IsDescendantOf(bp) then return nil end
        if o:IsA("Tool") then return "tool", "Tool" end
        if isEggStr(o.Name) then return "egg", "egg name" end
        if not (o:IsA("Model") or o:IsA("BasePart")) then return nil end
        local prompt = o:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt and prompt.Enabled then return "prompt", (prompt.ActionText or "?") end
        local click = o:FindFirstChildWhichIsA("ClickDetector", true)
        if click and click.Enabled ~= false then return "click", "Click" end
        if o:IsA("Model") then return "model", "Model" end
        if o:IsA("BasePart") then return "part", "Part" end
        return nil
    end)
    if ok2 then return res end
    return nil
end

local S = {
    Speed={on=false, val=100, conn=nil}, Jump={on=false, val=300, conn=nil},
    God=false, godConn=nil, AFK=true, afkThread=nil,
    Fly={on=false, speed=50, conn=nil},
    -- Admin features
    Noclip={on=false, conn=nil},
    Invisible={on=false, conn=nil},
    Fullbright={on=false, saved=nil},
    ESPPlayers={on=false, highlights={}},
    Freecam={on=false, conn=nil, mouseConn=nil, savedType=nil, savedCF=nil, pos=nil, rot=nil},
    AntiVoid={on=false, conn=nil},
    ClickTP={on=false, conn=nil},
    Spectate={on=false, target=nil},
    AntiRagdoll={on=false, conn=nil},
    CharScale={on=false, val=1, conn=nil},
    SpawnPos=nil,
    Items={}, Selected={}, ScanRange=5e8,
    GrabTimeout=10, MaxHoldDuration=15,
    Minimized=false, CompactUI=false, Progress={}, ActiveTab="farm",
    SessionTaken=0,
    GlobalWatch = true,
    PickupRadius = 50,
    IncludeModels = false,
    IncludeParts = false,
    _lastTPAt = 0,
    _lastTPName = "",
    _lastChannel = "",
    _lastEventText = "",
    _ePressedAt = 0,
    Debug = true,
    TPCount = 0,
    Det={MinTPInterval=0.05, lastTP=0, lastPrompt=0, PromptCooldown=0.05},
    ScanStats={objects=0, found=0, time=0, tpAttempt=0, tpSuccess=0, tpFail=0, lastMethod="",
        grabAttempt=0, grabDestroyed=0, grabHeld=0, grabHoldDuration=0,
        lastScanProgress=0, lastScanTotal=0, lastScanFound=0,
        tpBackCount=0, tpWatcherCount=0, globalTPCount=0, eggsWatched=0, ignoredCount=0,
        byKind={egg=0, prompt=0, click=0, tool=0, model=0, part=0}},
}

local function detCanTP()
    local now = tick()
    if now - S.Det.lastTP < S.Det.MinTPInterval then task.wait(S.Det.MinTPInterval - (now - S.Det.lastTP)) end
    S.Det.lastTP = tick()
end
local function detCanPrompt()
    local now = tick()
    if now - S.Det.lastPrompt < S.Det.PromptCooldown then task.wait(S.Det.PromptCooldown - (now - S.Det.lastPrompt)) end
    S.Det.lastPrompt = tick()
end

local function sw(p,d) if API.writefile then pcall(function() writefile(p,d) end) end end
local function sr(p) if not API.readfile then return nil end local ok2,d; pcall(function() d=readfile(p) end); return d end
local function cfgSer()
    return HttpSvc:JSONEncode({
        Speed={on=S.Speed.on,val=S.Speed.val}, Jump={on=S.Jump.on,val=S.Jump.val},
        God=S.God, AFK=S.AFK,
        Fly={on=S.Fly.on, speed=S.Fly.speed},
        ScanRange=S.ScanRange, PickupRadius=S.PickupRadius,
        IncludeModels=S.IncludeModels, IncludeParts=S.IncludeParts,
        SpawnPos=S.SpawnPos and {X=S.SpawnPos.X,Y=S.SpawnPos.Y,Z=S.SpawnPos.Z} or nil,
        CompactUI=S.CompactUI, GlobalWatch=S.GlobalWatch, Debug=S.Debug,
        -- Admin flags (не сохраняем transient: noclip/invis/etc — выключаются при рестарте)
    })
end
local function cfgApply(c)
    if type(c)~="table" then return end
    if type(c.Speed)=="table" then S.Speed.on=c.Speed.on==true; S.Speed.val=tonumber(c.Speed.val) or S.Speed.val end
    if type(c.Jump)=="table" then S.Jump.on=c.Jump.on==true; S.Jump.val=tonumber(c.Jump.val) or S.Jump.val end
    if type(c.Fly)=="table" then S.Fly.on=c.Fly.on==true; S.Fly.speed=tonumber(c.Fly.speed) or S.Fly.speed end
    S.God = c.God == true; S.AFK = c.AFK ~= false
    S.GlobalWatch = c.GlobalWatch ~= false
    S.Debug = c.Debug ~= false
    local sr2 = tonumber(c.ScanRange); if not sr2 or sr2 < 1000 then sr2 = 5e8 end
    S.ScanRange = sr2
    S.PickupRadius = tonumber(c.PickupRadius) or S.PickupRadius
    S.IncludeModels = c.IncludeModels == true
    S.IncludeParts = c.IncludeParts == true
    if c.SpawnPos then pcall(function() S.SpawnPos=Vector3.new(c.SpawnPos.X,c.SpawnPos.Y,c.SpawnPos.Z) end) end
    S.CompactUI=c.CompactUI==true
end
local function saveCfg() sw(CFG, cfgSer()) end
local function loadCfg()
    local r = sr(CFG); if not r or r=="" then return end
    local ok2,c = pcall(function() return HttpSvc:JSONDecode(r) end)
    if ok2 then cfgApply(c) end
end
local function saveProg() local l={}; for k in pairs(S.Progress) do table.insert(l,k) end sw(PROG, HttpSvc:JSONEncode(l)) end
local function loadProg()
    local r = sr(PROG); if not r or r=="" then return end
    local ok2,l = pcall(function() return HttpSvc:JSONDecode(r) end)
    if ok2 and type(l)=="table" then for _,n in ipairs(l) do S.Progress[n]=true end end
end
local function saveSelected() local l={}; for k in pairs(S.Selected) do table.insert(l,k) end sw(SEL, HttpSvc:JSONEncode(l)) end
local function loadSelected()
    local r = sr(SEL); if not r or r=="" then return end
    local ok2,l = pcall(function() return HttpSvc:JSONDecode(r) end)
    if ok2 and type(l)=="table" then for _,n in ipairs(l) do S.Selected[n]=true end end
end
loadCfg(); loadProg(); loadSelected()
if S.ScanRange < 1000 then S.ScanRange = 5e8 end

local function setSpeed(on, val)
    S.Speed.on = on; if val then S.Speed.val = val end
    if S.Speed.conn then S.Speed.conn:Disconnect(); S.Speed.conn=nil end
    if not on then local h=getHum(); if h then pcall(function() h.WalkSpeed=16 end) end; return end
    S.Speed.conn = RunService.Heartbeat:Connect(function() local h=getHum(); if h then pcall(function() h.WalkSpeed=S.Speed.val end) end end)
    local h=getHum(); if h then pcall(function() h.WalkSpeed=S.Speed.val end) end
end
local function setJump(on, val)
    S.Jump.on = on; if val then S.Jump.val = val end
    if S.Jump.conn then S.Jump.conn:Disconnect(); S.Jump.conn=nil end
    if not on then local h=getHum(); if h then pcall(function() h.UseJumpPower=true; h.JumpPower=50 end) end; return end
    S.Jump.conn = RunService.Heartbeat:Connect(function() local h=getHum(); if h then pcall(function() h.UseJumpPower=true; h.JumpPower=S.Jump.val end) end end)
end
local function startGod()
    if S.godConn then return end
    S.godConn = RunService.Heartbeat:Connect(function()
        if not S.God then return end
        local h=getHum(); if h then pcall(function() h.MaxHealth=math.huge; h.Health=h.MaxHealth end) end
    end)
end
local function stopGod() if S.godConn then S.godConn:Disconnect(); S.godConn=nil end end
local function startAFK()
    if S.afkThread then return end
    S.afkThread = task.spawn(function()
        while S.AFK do
            pcall(function() local vu=game:GetService("VirtualUser"); vu:CaptureController(); vu:ClickButton2(Vector2.new()) end)
            pcall(function() local h=getHum(); if h then h.Jump=true end end)
            task.wait(200)
        end
    end)
end
local function stopAFK() if S.afkThread then pcall(task.cancel, S.afkThread); S.afkThread = nil end end

-- ═════════ FLY ═════════
local function startFly()
    S.Fly.on = true
    if S.Fly.conn then S.Fly.conn:Disconnect(); S.Fly.conn = nil end
    S.Fly.conn = RunService.Heartbeat:Connect(function()
        if not S.Fly.on then return end
        local char = LP.Character
        if not char then return end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum.PlatformStand = true end) end
        local bv = hrp:FindFirstChild("FlyBodyVelocity")
        if not bv then
            bv = Instance.new("BodyVelocity")
            bv.Name = "FlyBodyVelocity"
            bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
            bv.P = 12500
            bv.Parent = hrp
        end
        local bg = hrp:FindFirstChild("FlyBodyGyro")
        if not bg then
            bg = Instance.new("BodyGyro")
            bg.Name = "FlyBodyGyro"
            bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
            bg.P = 12500
            bg.D = 100
            bg.Parent = hrp
        end
        local cam = WS.CurrentCamera
        if cam then
            bg.CFrame = cam.CFrame
            local move = Vector3.zero
            if UIS:IsKeyDown(Enum.KeyCode.W) then move = move + cam.CFrame.LookVector end
            if UIS:IsKeyDown(Enum.KeyCode.S) then move = move - cam.CFrame.LookVector end
            if UIS:IsKeyDown(Enum.KeyCode.A) then move = move - cam.CFrame.RightVector end
            if UIS:IsKeyDown(Enum.KeyCode.D) then move = move + cam.CFrame.RightVector end
            if UIS:IsKeyDown(Enum.KeyCode.Space) then move = move + Vector3.new(0, 1, 0) end
            if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then move = move - Vector3.new(0, 1, 0) end
            if move.Magnitude > 0 then
                bv.Velocity = move.Unit * S.Fly.speed
            else
                bv.Velocity = Vector3.zero
            end
        end
    end)
end
local function stopFly()
    S.Fly.on = false
    if S.Fly.conn then S.Fly.conn:Disconnect(); S.Fly.conn = nil end
    local char = LP.Character
    if char then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if hrp then
            local bv = hrp:FindFirstChild("FlyBodyVelocity"); if bv then bv:Destroy() end
            local bg = hrp:FindFirstChild("FlyBodyGyro"); if bg then bg:Destroy() end
        end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum.PlatformStand = false end) end
    end
end

-- ═════════ ADMIN: NOCLIP ═════════
local function startNoclip()
    S.Noclip.on = true
    if S.Noclip.conn then S.Noclip.conn:Disconnect() end
    S.Noclip.conn = RunService.Stepped:Connect(function()
        if not S.Noclip.on then return end
        local ch = LP.Character
        if not ch then return end
        for _, p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then
                pcall(function() p.CanCollide = false end)
            end
        end
    end)
end
local function stopNoclip()
    S.Noclip.on = false
    if S.Noclip.conn then S.Noclip.conn:Disconnect(); S.Noclip.conn = nil end
    local ch = LP.Character
    if ch then
        for _, p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
                pcall(function() p.CanCollide = true end)
            end
        end
    end
end

-- ═════════ ADMIN: INVISIBLE ═════════
local function applyInvisible()
    local ch = LP.Character
    if not ch then return end
    for _, p in ipairs(ch:GetDescendants()) do
        if p:IsA("BasePart") then
            pcall(function()
                p.LocalTransparencyModifier = 1
                p.Transparency = 1
            end)
        elseif p:IsA("Decal") then
            pcall(function() p.Transparency = 1 end)
        end
    end
end
local function startInvisible()
    S.Invisible.on = true
    applyInvisible()
    if S.Invisible.conn then S.Invisible.conn:Disconnect() end
    S.Invisible.conn = RunService.Heartbeat:Connect(function()
        if S.Invisible.on then applyInvisible() end
    end)
end
local function stopInvisible()
    S.Invisible.on = false
    if S.Invisible.conn then S.Invisible.conn:Disconnect(); S.Invisible.conn = nil end
    local ch = LP.Character
    if ch then
        for _, p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then
                pcall(function()
                    p.LocalTransparencyModifier = 0
                    p.Transparency = 0
                end)
            elseif p:IsA("Decal") then
                pcall(function() p.Transparency = 0 end)
            end
        end
    end
end

-- ═════════ ADMIN: FULLBRIGHT ═════════
local function startFullbright()
    S.Fullbright.on = true
    if not S.Fullbright.saved then
        S.Fullbright.saved = {
            Ambient = Lighting.Ambient,
            OutdoorAmbient = Lighting.OutdoorAmbient,
            Brightness = Lighting.Brightness,
            ClockTime = Lighting.ClockTime,
            FogEnd = Lighting.FogEnd,
            GlobalShadows = Lighting.GlobalShadows,
        }
    end
    Lighting.Ambient = Color3.new(1, 1, 1)
    Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
    Lighting.Brightness = 2
    Lighting.ClockTime = 14
    Lighting.FogEnd = 100000
    Lighting.GlobalShadows = false
end
local function stopFullbright()
    S.Fullbright.on = false
    if S.Fullbright.saved then
        local s = S.Fullbright.saved
        Lighting.Ambient = s.Ambient
        Lighting.OutdoorAmbient = s.OutdoorAmbient
        Lighting.Brightness = s.Brightness
        Lighting.ClockTime = s.ClockTime
        Lighting.FogEnd = s.FogEnd
        Lighting.GlobalShadows = s.GlobalShadows
        S.Fullbright.saved = nil
    end
end

-- ═════════ ADMIN: ESP PLAYERS ═════════
local function refreshPlayerESP()
    for _, hl in pairs(S.ESPPlayers.highlights) do
        if hl and hl.Parent then pcall(function() hl:Destroy() end) end
    end
    S.ESPPlayers.highlights = {}
    if not S.ESPPlayers.on then return end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local hl = Instance.new("Highlight")
            hl.FillColor = C.red
            hl.OutlineColor = C.gold
            hl.FillTransparency = 0.55
            hl.OutlineTransparency = 0
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Adornee = plr.Character
            local parented = false
            pcall(function() hl.Parent = game:GetService("CoreGui"); parented = true end)
            if not parented then pcall(function() hl.Parent = PlayerGui end) end
            S.ESPPlayers.highlights[plr] = hl
        end
    end
end
local function startPlayerESP()
    S.ESPPlayers.on = true
    refreshPlayerESP()
end
local function stopPlayerESP()
    S.ESPPlayers.on = false
    refreshPlayerESP()
end

-- ═════════ ADMIN: FREECAM ═════════
local function startFreecam()
    local cam = WS.CurrentCamera
    if not cam then return end
    S.Freecam.on = true
    S.Freecam.savedType = cam.CameraType
    S.Freecam.savedCF = cam.CFrame
    S.Freecam.pos = cam.CFrame.Position
    S.Freecam.rot = cam.CFrame
    cam.CameraType = Enum.CameraType.Scriptable
    S.Freecam.conn = RunService.RenderStepped:Connect(function(dt)
        if not S.Freecam.on then return end
        local cam2 = WS.CurrentCamera
        if not cam2 then return end
        local move = Vector3.zero
        if UIS:IsKeyDown(Enum.KeyCode.W) then move = move + S.Freecam.rot.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.S) then move = move - S.Freecam.rot.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.A) then move = move - S.Freecam.rot.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.D) then move = move + S.Freecam.rot.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.Space) then move = move + Vector3.new(0, 1, 0) end
        if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then move = move - Vector3.new(0, 1, 0) end
        if move.Magnitude > 0 then
            S.Freecam.pos = S.Freecam.pos + move.Unit * 80 * dt
        end
        S.Freecam.rot = CFrame.new(S.Freecam.pos) * (S.Freecam.rot - S.Freecam.rot.Position)
        cam2.CFrame = S.Freecam.rot
    end)
    S.Freecam.mouseConn = UIS.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Delta
            S.Freecam.rot = S.Freecam.rot * CFrame.Angles(-delta.Y * 0.005, -delta.X * 0.005, 0)
        end
    end)
end
local function stopFreecam()
    S.Freecam.on = false
    if S.Freecam.conn then S.Freecam.conn:Disconnect(); S.Freecam.conn = nil end
    if S.Freecam.mouseConn then S.Freecam.mouseConn:Disconnect(); S.Freecam.mouseConn = nil end
    local cam = WS.CurrentCamera
    if cam and S.Freecam.savedType then
        cam.CameraType = S.Freecam.savedType
        if S.Freecam.savedCF then cam.CFrame = S.Freecam.savedCF end
    end
end

-- ═════════ ADMIN: ANTI-VOID ═════════
local function startAntiVoid()
    S.AntiVoid.on = true
    if S.AntiVoid.conn then S.AntiVoid.conn:Disconnect() end
    S.AntiVoid.conn = RunService.Heartbeat:Connect(function()
        if not S.AntiVoid.on then return end
        local r = getRoot()
        if r and r.Position.Y < -500 then
            if S.SpawnPos then
                pcall(function() r.CFrame = CFrame.new(S.SpawnPos + Vector3.new(0, 5, 0)) end)
                pcall(function() r.AssemblyLinearVelocity = Vector3.zero end)
            end
        end
    end)
end
local function stopAntiVoid()
    S.AntiVoid.on = false
    if S.AntiVoid.conn then S.AntiVoid.conn:Disconnect(); S.AntiVoid.conn = nil end
end

-- ═════════ ADMIN: CLICK TP ═════════
local function startClickTP()
    S.ClickTP.on = true
    local mouse = LP:GetMouse()
    S.ClickTP.conn = mouse.Button1Down:Connect(function()
        if not S.ClickTP.on then return end
        local ok2, focus = pcall(function() return UIS:GetFocusedTextBox() end)
        if ok2 and focus then return end
        local target = mouse.Hit
        if target then
            local r = getRoot()
            if r then
                pcall(function() r.CFrame = target + Vector3.new(0, 3, 0) end)
                pcall(function() r.AssemblyLinearVelocity = Vector3.zero end)
                sound(SFX.tp)
            end
        end
    end)
end
local function stopClickTP()
    S.ClickTP.on = false
    if S.ClickTP.conn then S.ClickTP.conn:Disconnect(); S.ClickTP.conn = nil end
end

-- ═════════ ADMIN: SPECTATE ═════════
local function startSpectate(targetPlayer)
    if not targetPlayer or not targetPlayer.Character then return end
    local hum = targetPlayer.Character:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    S.Spectate.on = true
    S.Spectate.target = targetPlayer
    local cam = WS.CurrentCamera
    if cam then
        cam.CameraSubject = hum
        cam.CameraType = Enum.CameraType.Custom
    end
end
local function stopSpectate()
    S.Spectate.on = false
    S.Spectate.target = nil
    local cam = WS.CurrentCamera
    local hum = getHum()
    if cam and hum then
        cam.CameraSubject = hum
        cam.CameraType = Enum.CameraType.Custom
    end
end

-- ═════════ ADMIN: ANTI-RAGDOLL ═════════
local function startAntiRagdoll()
    S.AntiRagdoll.on = true
    if S.AntiRagdoll.conn then S.AntiRagdoll.conn:Disconnect() end
    S.AntiRagdoll.conn = RunService.Heartbeat:Connect(function()
        if not S.AntiRagdoll.on then return end
        local hum = getHum()
        if hum then
            if hum.PlatformStand then
                pcall(function() hum.PlatformStand = false end)
            end
            pcall(function()
                local state = hum:GetState()
                if state == Enum.HumanoidStateType.Physics or state == Enum.HumanoidStateType.Ragdoll then
                    hum:ChangeState(Enum.HumanoidStateType.GettingUp)
                end
            end)
        end
    end)
end
local function stopAntiRagdoll()
    S.AntiRagdoll.on = false
    if S.AntiRagdoll.conn then S.AntiRagdoll.conn:Disconnect(); S.AntiRagdoll.conn = nil end
end

-- ═════════ ADMIN: CHAR SCALE ═════════
local function applyCharScale()
    local ch = LP.Character
    if not ch then return end
    local hum = ch:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    local scale = S.CharScale.val
    pcall(function() hum.BodyHeightScale.Value = scale end)
    pcall(function() hum.BodyWidthScale.Value = scale end)
    pcall(function() hum.BodyDepthScale.Value = scale end)
    pcall(function() hum.HeadScale.Value = scale end)
end
local function startCharScale()
    S.CharScale.on = true
    applyCharScale()
    if S.CharScale.conn then S.CharScale.conn:Disconnect() end
    S.CharScale.conn = RunService.Heartbeat:Connect(function()
        if S.CharScale.on then applyCharScale() end
    end)
end
local function stopCharScale()
    S.CharScale.on = false
    if S.CharScale.conn then S.CharScale.conn:Disconnect(); S.CharScale.conn = nil end
    S.CharScale.val = 1
    applyCharScale()
end

-- ═════════ ADMIN: TP TO PLAYER ═════════
local function tpToPlayer(plr)
    if not plr or not plr.Character then return end
    local theirRoot = plr.Character:FindFirstChild("HumanoidRootPart")
    if not theirRoot then return end
    local r = getRoot()
    if not r then return end
    pcall(function()
        r.CFrame = theirRoot.CFrame + Vector3.new(0, 0, 3)
        r.AssemblyLinearVelocity = Vector3.zero
    end)
    sound(SFX.tp)
    log("🚀 TP → "..plr.DisplayName, C.cyan)
end

-- ═════════ ADMIN: FLING ═════════
local function flingPlayers()
    local myChar = LP.Character
    if not myChar then return end
    local myRoot = myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return end
    local count = 0
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local theirRoot = plr.Character:FindFirstChild("HumanoidRootPart")
            if theirRoot and (theirRoot.Position - myRoot.Position).Magnitude < 30 then
                pcall(function()
                    theirRoot.AssemblyLinearVelocity = Vector3.new(math.random(-1, 1) * 1500, 1500, math.random(-1, 1) * 1500)
                end)
                count = count + 1
            end
        end
    end
    log(("fling %d игроков"):format(count), count > 0 and C.green or C.gold)
end

local function getVIM() local ok2, v = pcall(function() return game:GetService("VirtualInputManager") end) return ok2 and v or nil end

local function tpTo(p)
    if not p or not getRoot() then return false end
    detCanTP()
    local r = getRoot()
    pcall(function() r.CFrame = CFrame.new(p) end)
    task.wait(0.05)
    local r2 = getRoot()
    if r2 and (r2.Position - p).Magnitude < 10 then
        pcall(function() r2.AssemblyLinearVelocity = Vector3.zero; r2.AssemblyAngularVelocity = Vector3.zero end)
        return true
    end
    local h = getHum()
    if h then pcall(function() h:MoveTo(p) end) end
    task.wait(0.2)
    local r3 = getRoot()
    if r3 and (r3.Position - p).Magnitude < 40 then
        pcall(function() r3.AssemblyLinearVelocity = Vector3.zero end)
        return true
    end
    return false
end

local function detectSpawnLoc()
    local sp = WS:FindFirstChildOfClass("SpawnLocation")
    if sp then return sp.Position end
    for _,d in ipairs(WS:GetDescendants()) do if d:IsA("SpawnLocation") then return d.Position end end
end
local function rememberSpawn()
    local r=getRoot()
    if r then S.SpawnPos=r.Position; saveCfg(); return true end
    return false
end
local function autoSpawn(silent)
    local p = detectSpawnLoc()
    if not p then
        local r = getRoot()
        if r then p = r.Position end
    end
    if p then
        S.SpawnPos = p
        saveCfg()
        if not silent then log(("📍 автоспавн: %.0f,%.0f,%.0f"):format(p.X,p.Y,p.Z), C.green) end
        return true
    end
    return false
end

local tpFlash, tpBurst, gui, diagPanel, diagText, tpCounterText

local function screenPulse(col, big)
    pcall(function()
        local startSize = big and 120 or 80
        local endSize = big and 700 or 520
        local ring = mk("Frame", {
            Size = UDim2.new(0, startSize, 0, startSize),
            Position = UDim2.new(0.5, -startSize/2, 0.5, -startSize/2),
            BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 151
        }, gui)
        round(ring, startSize/2); local s = stroke(ring, col or C.cyan, big and 6 or 4, 0)
        TweenSvc:Create(ring, TweenInfo.new(big and 0.75 or 0.55, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Size = UDim2.new(0, endSize, 0, endSize),
            Position = UDim2.new(0.5, -endSize/2, 0.5, -endSize/2),
        }):Play()
        if s then TweenSvc:Create(s, TweenInfo.new(big and 0.75 or 0.55), {Transparency = 1}):Play() end
        task.delay(big and 0.85 or 0.65, function() if ring then ring:Destroy() end end)
    end)
end

local function visualGrabBurst()
    pcall(function()
        if not tpBurst then return end
        tpBurst.BackgroundColor3 = C.green
        tpBurst.BackgroundTransparency = 0.25
        TweenSvc:Create(tpBurst, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
            {BackgroundTransparency = 1}):Play()
    end)
    screenPulse(C.green, true)
end

local function updateDiag(txt)
    if diagText then pcall(function() diagText.Text = txt end) end
end

local function forceTPSpawn(silent, isGrab, channel)
    if not S.SpawnPos then
        if not autoSpawn(silent) then log("⚠ TP: SpawnPos=nil", C.red); return false end
    end
    local char = LP.Character
    if not char then log("⚠ TP: Character=nil", C.red); return false end
    local spawnCF = CFrame.new(S.SpawnPos + Vector3.new(0, 3, 0))

    local function tryTP()
        local c = LP.Character
        if not c then return false end
        pcall(function() c:PivotTo(spawnCF) end)
        local r = c:FindFirstChild("HumanoidRootPart")
        if r then
            pcall(function()
                r.CFrame = spawnCF
                r.AssemblyLinearVelocity = Vector3.zero
                r.AssemblyAngularVelocity = Vector3.zero
            end)
        end
        return true
    end

    tryTP()
    task.defer(function() pcall(tryTP) end)
    task.delay(0.03, function() pcall(tryTP) end)
    task.delay(0.1, function() pcall(tryTP) end)
    task.delay(0.25, function() pcall(tryTP) end)

    S._lastTPAt = tick()
    S._lastChannel = channel or "?"
    S.TPCount = S.TPCount + 1
    S.ScanStats.tpBackCount = S.ScanStats.tpBackCount + 1

    if not silent then
        if isGrab then visualGrabBurst(); sound(SFX.ok)
        else screenPulse(C.cyan, false); sound(SFX.spawn) end
    end
    return true
end

LP.CharacterAdded:Connect(function()
    task.wait(0.6)
    if S.God then startGod() end
    if not S.SpawnPos then autoSpawn() end
    if S.Invisible.on then task.wait(0.3); applyInvisible() end
    if S.CharScale.on then task.wait(0.3); applyCharScale() end
end)
task.delay(1, function()
    if S.God then startGod() end
    if S.AFK then startAFK() end
end)

local function scanAllProgressive(onProgress)
    local t0 = tick()
    S.Items = {}
    S.ScanStats.byKind = {egg=0, prompt=0, click=0, tool=0, model=0, part=0}
    local r = getRoot()
    if not r then if onProgress then onProgress(1, 1, 0) end; return 0 end
    local myPos = r.Position
    local desc_ok, desc = pcall(function() return WS:GetDescendants() end)
    if not desc_ok or not desc then if onProgress then onProgress(1, 1, 0) end; return 0 end
    local total = #desc
    S.ScanStats.lastScanTotal = total
    local found = 0
    local myChar = LP.Character
    local bp = getBP()
    local skipRoots = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then table.insert(skipRoots, plr.Character) end
    end
    for i = 1, total do
        local o = desc[i]
        pcall(function()
            if o == WS then return end
            if myChar and o:IsDescendantOf(myChar) then return end
            if bp and o:IsDescendantOf(bp) then return end
            for _, sr0 in ipairs(skipRoots) do if o:IsDescendantOf(sr0) then return end end
            local kind, action = detectKind(o)
            if not kind then return end
            if kind == "model" and not S.IncludeModels then return end
            if kind == "part" and not S.IncludeParts then return end
            local p = objPos(o); if not p then return end
            local d = (p - myPos).Magnitude
            if d > S.ScanRange then return end
            local key = o.Name .. "_" .. math.floor(p.X) .. "_" .. math.floor(p.Y) .. "_" .. math.floor(p.Z)
            table.insert(S.Items, {obj=o, pos=p, dist=d, name=o.Name, key=key, kind=kind, action=action})
            found = found + 1
            if S.ScanStats.byKind[kind] then S.ScanStats.byKind[kind] = S.ScanStats.byKind[kind] + 1 end
        end)
        if i % 500 == 0 then
            S.ScanStats.lastScanProgress = i
            S.ScanStats.lastScanFound = found
            if onProgress then pcall(onProgress, i, total, found) end
            task.wait()
        end
    end
    table.sort(S.Items, function(a, b) return a.dist > b.dist end)
    S.ScanStats.objects = total; S.ScanStats.found = found
    S.ScanStats.time = tick() - t0
    S.ScanStats.lastScanProgress = total; S.ScanStats.lastScanFound = found
    if onProgress then pcall(onProgress, total, total, found) end
    return found
end

local function triggerPickup(name, channel)
    if not S.GlobalWatch then return end
    if tick() - S._lastTPAt < 0.05 then return end
    if not S.SpawnPos then autoSpawn(true) end
    if not S.SpawnPos then log("⚠ trigger: SpawnPos=nil", C.red); return end
    S._lastTPAt = tick()
    S._lastTPName = tostring(name or "?")
    S._lastEventText = ("%s via %s"):format(tostring(name), tostring(channel))
    S.ScanStats.globalTPCount = S.ScanStats.globalTPCount + 1
    S.ScanStats.tpWatcherCount = S.ScanStats.tpWatcherCount + 1
    log(("⚡ [%s] %s → TP #%d"):format(tostring(channel), tostring(name), S.TPCount + 1), C.green)
    task.spawn(function() forceTPSpawn(false, true, channel) end)
end

local function startCharDiffPoll()
    task.spawn(function()
        local known = {}
        local ch = LP.Character
        if ch then for _, c in ipairs(ch:GetChildren()) do if c:IsA("Tool") then known[c] = true end end end
        while true do
            task.wait(0.016)
            if not S.GlobalWatch then continue end
            local ch2 = LP.Character
            if not ch2 then known = {} continue end
            local current = {}
            for _, c in ipairs(ch2:GetChildren()) do
                if c:IsA("Tool") then
                    current[c] = true
                    if not known[c] then
                        known[c] = true
                        triggerPickup(c.Name, "diff.char.Tool")
                    end
                end
            end
            for c in pairs(known) do
                if not current[c] and not c.Parent then
                    known[c] = nil
                end
            end
        end
    end)
end

local function startBackpackDiffPoll()
    task.spawn(function()
        local known = {}
        local bp = getBP()
        if bp then for _, c in ipairs(bp:GetChildren()) do if c:IsA("Tool") then known[c] = true end end end
        while true do
            task.wait(0.016)
            if not S.GlobalWatch then continue end
            local bp2 = getBP()
            if not bp2 then known = {} continue end
            local current = {}
            for _, c in ipairs(bp2:GetChildren()) do
                if c:IsA("Tool") then
                    current[c] = true
                    if not known[c] then
                        known[c] = true
                        triggerPickup(c.Name, "diff.backpack.Tool")
                    end
                end
            end
            for c in pairs(known) do
                if not current[c] and not c.Parent then
                    known[c] = nil
                end
            end
        end
    end)
end

local function startEquippedWatcher()
    local function attach(ch)
        if not ch then return end
        local h = ch:FindFirstChildOfClass("Humanoid")
        if not h then
            ch.ChildAdded:Connect(function(c) if c:IsA("Humanoid") then startEquippedWatcher() end end)
            return
        end
        h.EquippedTool:Connect(function(tool)
            if not tool then return end
            if not tool:IsA("Tool") then return end
            triggerPickup(tool.Name, "EquippedTool")
        end)
    end
    if LP.Character then attach(LP.Character) end
    LP.CharacterAdded:Connect(function(ch)
        task.wait(0.3)
        attach(ch)
    end)
end

local function startCharChildAdded()
    local function attach(ch)
        if not ch then return end
        local known = {}
        for _, c in ipairs(ch:GetChildren()) do known[c] = true end
        ch.ChildAdded:Connect(function(c)
            if known[c] then return end
            known[c] = true
            if c:IsA("Tool") then triggerPickup(c.Name, "char.Tool")
            elseif (c:IsA("Model") or c:IsA("BasePart")) and isEggStr(c.Name) then
                triggerPickup(c.Name, "char.egg")
            end
        end)
    end
    if LP.Character then attach(LP.Character) end
    LP.CharacterAdded:Connect(function(ch)
        task.wait(0.3)
        attach(ch)
    end)
end

local eggWatches = {}
local eggConns = {}
local eggLastPos = {}

local function onEggAncestryChange(obj, newParent)
    if not obj then return end
    if not eggWatches[obj] then return end
    local name = obj.Name or "?"
    local myChar = LP.Character
    local myBP = getBP()
    if newParent and myChar and (newParent == myChar or newParent:IsDescendantOf(myChar)) then
        eggWatches[obj] = nil
        local c = eggConns[obj]; if c then pcall(function() c:Disconnect() end) end
        eggConns[obj] = nil; eggLastPos[obj] = nil
        triggerPickup(name, "ancestry.char")
        return
    end
    if newParent and myBP and (newParent == myBP or newParent:IsDescendantOf(myBP)) then
        eggWatches[obj] = nil
        local c = eggConns[obj]; if c then pcall(function() c:Disconnect() end) end
        eggConns[obj] = nil; eggLastPos[obj] = nil
        triggerPickup(name, "ancestry.backpack")
        return
    end
    if newParent == nil then
        local lastPos = eggLastPos[obj]
        local root = getRoot()
        local near = false
        local distText = "?"
        if lastPos and root then
            local dist = (root.Position - lastPos).Magnitude
            distText = ("%.0fm"):format(dist)
            near = dist <= S.PickupRadius
        end
        local eRecent = (tick() - S._ePressedAt < 1.5)
        eggWatches[obj] = nil
        local c = eggConns[obj]; if c then pcall(function() c:Disconnect() end) end
        eggConns[obj] = nil; eggLastPos[obj] = nil
        if near then triggerPickup(name, ("ancestry.near%s"):format(distText))
        elseif eRecent then triggerPickup(name, "ancestry.afterE")
        else S.ScanStats.ignoredCount = S.ScanStats.ignoredCount + 1 end
    end
end

local function watchEgg(obj)
    if not obj or not obj.Parent then return end
    if eggWatches[obj] then return end
    eggWatches[obj] = true
    S.ScanStats.eggsWatched = S.ScanStats.eggsWatched + 1
    local p = objPos(obj)
    if p then eggLastPos[obj] = p end
    local conn = obj.AncestryChanged:Connect(function(_, newParent)
        if not eggWatches[obj] then return end
        onEggAncestryChange(obj, newParent)
    end)
    eggConns[obj] = conn
end

local function watchAllItems()
    local n = 0
    for _, it in ipairs(S.Items) do
        if it.obj and it.obj.Parent then
            watchEgg(it.obj)
            n = n + 1
        end
    end
    log(("🎯 watch %d объектов"):format(n), C.cyan)
end

local function startEggPolling()
    task.spawn(function()
        while true do
            task.wait(0.04)
            if not S.GlobalWatch then continue end
            for obj in pairs(eggWatches) do
                if not obj.Parent then
                    onEggAncestryChange(obj, nil)
                else
                    local p = objPos(obj)
                    if p then eggLastPos[obj] = p end
                end
            end
        end
    end)
end

local function startEKeyWatcher()
    UIS.InputBegan:Connect(function(i, gp)
        if gp then return end
        if i.KeyCode == Enum.KeyCode.E then
            local r = getRoot()
            if r then S._ePressedAt = tick() end
        end
    end)
end

local function grabAndVerify(o, holdBarFrame, holdBarFill)
    if not o or not o.Parent then return false, "gone" end
    detCanPrompt()
    local prompts = {}
    pcall(function()
        for _, d in ipairs(o:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d.Enabled then table.insert(prompts, d) end
        end
        if o:IsA("BasePart") then
            local p = o:FindFirstChildOfClass("ProximityPrompt")
            if p and p.Enabled and not table.find(prompts, p) then table.insert(prompts, p) end
        end
    end)
    if #prompts == 0 then
        pcall(function()
            for _, d in ipairs(o:GetDescendants()) do
                if d:IsA("ClickDetector") and d.Enabled ~= false and API.fireclickdetector then
                    pcall(function() fireclickdetector(d, 10) end); task.wait(0.1)
                end
            end
        end)
        task.wait(0.4)
        return true, "click"
    end
    for idx, prompt in ipairs(prompts) do
        if not prompt.Parent or not prompt.Enabled then continue end
        local target = prompt.Parent
        if not target:IsA("BasePart") then
            target = o:IsA("BasePart") and o or o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")
        end
        if target and target:IsA("BasePart") then
            local root = getRoot()
            if root then
                local maxAct = prompt.MaxActivationDistance or 10
                local yOffset = maxAct < 3 and 0.5 or 1.5
                pcall(function()
                    root.CFrame = CFrame.new(target.Position + Vector3.new(0, yOffset, 0))
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                end)
                task.wait(0.1)
            end
        end
        local holdDur = math.clamp(prompt.HoldDuration or 0.5, 0.1, S.MaxHoldDuration)
        if API.fireproximityprompt then
            pcall(function() fireproximityprompt(prompt) end)
            task.wait(0.4)
        end
        pcall(function() prompt:InputHoldBegin() end)
        local vim = getVIM()
        local eDown = false
        if vim then eDown = pcall(function() vim:SendKeyEvent(true, Enum.KeyCode.E, false, game) end) end
        if not eDown then pcall(function() local vu = game:GetService("VirtualUser"); if vu then vu:CaptureController(); vu:KeyPress(Enum.KeyCode.E) end end) end
        if holdBarFrame and holdBarFill then holdBarFrame.Visible = true; holdBarFill.Size = UDim2.new(0, 0, 1, 0) end
        local startT = tick()
        local maxWait = holdDur + 0.5
        while tick() - startT < maxWait do
            if not prompt.Parent then break end
            local pct = math.min(1, (tick() - startT) / holdDur)
            if holdBarFill then pcall(function() holdBarFill.Size = UDim2.new(pct, 0, 1, 0) end) end
            task.wait(0.03)
        end
        if vim and eDown then pcall(function() vim:SendKeyEvent(false, Enum.KeyCode.E, false, game) end) end
        pcall(function() prompt:InputHoldEnd() end)
        if holdBarFrame then holdBarFrame.Visible = false end
        task.wait(0.2)
    end
    return true, "done"
end

local function stealOne(item, holdBarFrame, holdBarFill)
    if not item or not item.obj or not item.obj.Parent then return false end
    if not getRoot() then return false end
    if not S.SpawnPos then autoSpawn() end
    if not S.SpawnPos then notify("Спавн не задан — жми 📍", C.gold); return false end
    S.ScanStats.grabAttempt = S.ScanStats.grabAttempt + 1
    sound(SFX.tp)
    local grabPos = item.pos + Vector3.new(0, 2, 0)
    tpTo(grabPos)
    task.wait(0.05)
    local okG, why = grabAndVerify(item.obj, holdBarFrame, holdBarFill)
    task.wait(0.3)
    local kindInfo = KIND_INFO[item.kind] or KIND_INFO.egg
    if okG then
        S.Total = S.Total + 1; S.SessionTaken = S.SessionTaken + 1
        if not S.Progress[item.key] then S.Progress[item.key]=true; saveProg() end
        log(("%s → %s"):format(kindInfo.icon, item.name), C.green)
    end
    return okG
end

-- UI
gui = Instance.new("ScreenGui")
gui.Name = "KaisarLite"; gui.ResetOnSpawn = false; gui.DisplayOrder = 100
gui.ZIndexBehavior = Enum.ZIndexBehavior.Global; gui.Parent = PlayerGui; gui.IgnoreGuiInset = true

tpFlash = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.cyan, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 150 }, gui)
tpBurst = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.green, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 152 }, gui)

diagPanel = mk("Frame", {
    Size = UDim2.new(0, 320, 0, 96),
    Position = UDim2.new(1, -330, 1, -106),
    BackgroundColor3 = C.bgDeep, BackgroundTransparency = 0.15,
    BorderSizePixel = 0, ZIndex = 165, Visible = true,
}, gui)
round(diagPanel, 8); stroke(diagPanel, C.green, 2, 0)
diagText = mk("TextLabel", {
    Size = UDim2.new(1, -16, 1, -16), Position = UDim2.new(0, 8, 0, 8),
    BackgroundTransparency = 1, Text = "",
    TextColor3 = C.green, Font = Enum.Font.Code, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, RichText = true, ZIndex = 166,
}, diagPanel)

task.spawn(function()
    while true do
        task.wait(0.2)
        if not diagPanel or not diagPanel.Parent then break end
        if not S.Debug then
            pcall(function() diagPanel.Visible = false end)
            continue
        end
        pcall(function() diagPanel.Visible = true end)
        local ch = LP.Character
        local toolsInChar = {}
        if ch then for _, c in ipairs(ch:GetChildren()) do if c:IsA("Tool") then table.insert(toolsInChar, c.Name) end end end
        local toolsInBP = {}
        local bp = getBP()
        if bp then for _, c in ipairs(bp:GetChildren()) do if c:IsA("Tool") then table.insert(toolsInBP, c.Name) end end end
        local spawnTxt = S.SpawnPos and ("%.0f,%.0f"):format(S.SpawnPos.X, S.SpawnPos.Z) or "NIL"
        local posTxt = "?"
        local r = getRoot()
        if r then posTxt = ("%.0f,%.0f"):format(r.Position.X, r.Position.Z) end
        local adminFlags = ""
        if S.Noclip.on then adminFlags = adminFlags.."NC " end
        if S.Invisible.on then adminFlags = adminFlags.."INV " end
        if S.Fullbright.on then adminFlags = adminFlags.."FB " end
        if S.Freecam.on then adminFlags = adminFlags.."FC " end
        if S.Fly.on then adminFlags = adminFlags.."FLY " end
        if S.ESPPlayers.on then adminFlags = adminFlags.."ESP " end
        if adminFlags == "" then adminFlags = "—" end
        updateDiag(('<font color="#%s">GW:%s</font> TP:#%d | 📍%s | 👤%s\n🖐%d 🎒%d | 📋%d obj | <font color="#facc15">%s</font>\n<font color="#a0a0b8">last: %s</font>'):format(
            S.GlobalWatch and "34c759" or "ef4444",
            S.GlobalWatch and "ON" or "OFF",
            S.TPCount,
            spawnTxt, posTxt,
            #toolsInChar, #toolsInBP,
            #S.Items,
            adminFlags,
            S._lastEventText or "—"
        ))
    end
end)

local holdBarFrame = mk("Frame", {
    Size = UDim2.new(0, 300, 0, 14), Position = UDim2.new(0.5, -150, 1, -80),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 160, Visible = false,
}, gui)
round(holdBarFrame, 7); stroke(holdBarFrame, C.cyan, 2, 0)
local holdBarFill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.cyan, BorderSizePixel = 0, ZIndex = 161 }, holdBarFrame)
round(holdBarFill, 7); grad(holdBarFill, C.cyan, C.green, 0)
mk("TextLabel", { Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, -1, -6),
    BackgroundTransparency = 1, Text = "HOLD E", TextColor3 = C.cyan,
    Font = Enum.Font.GothamBlack, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 161 }, holdBarFrame)

local loadOverlay = mk("Frame", {
    Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = Color3.fromRGB(0,0,0), BackgroundTransparency = 0.4,
    BorderSizePixel = 0, ZIndex = 200, Visible = false,
}, gui)
local loadCard = mk("Frame", {
    Size = UDim2.new(0, 380, 0, 230), Position = UDim2.new(0.5, -190, 0.5, -115),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, ZIndex = 201,
}, loadOverlay)
round(loadCard, 16); stroke(loadCard, C.accent, 2, 0)
local loadIcon = mk("TextLabel", { Size = UDim2.new(0, 50, 0, 50), Position = UDim2.new(0, 20, 0, 24),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "🔍", TextColor3 = Color3.new(1,1,1),
    Font = Enum.Font.GothamBlack, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 203 }, loadCard)
round(loadIcon, 12); gradTri(loadIcon, C.accent, C.neon, C.accent2, 135)
local loadTitle = mk("TextLabel", { Size = UDim2.new(1, -90, 0, 26), Position = UDim2.new(0, 82, 0, 26),
    BackgroundTransparency = 1, Text = "Сканирую...", TextColor3 = C.text,
    Font = Enum.Font.GothamBlack, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)
local loadProgBg = mk("Frame", { Size = UDim2.new(1, -40, 0, 10), Position = UDim2.new(0, 20, 0, 100),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 203 }, loadCard)
round(loadProgBg, 5)
local loadProgFill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.green, BorderSizePixel = 0, ZIndex = 204 }, loadProgBg)
round(loadProgFill, 5); gradTri(loadProgFill, C.green, C.cyan, C.accent, 0)
local loadCount = mk("TextLabel", { Size = UDim2.new(1, -40, 0, 20), Position = UDim2.new(0, 20, 0, 120),
    BackgroundTransparency = 1, Text = "0 / 0", TextColor3 = C.text,
    Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)
local loadFound = mk("TextLabel", { Size = UDim2.new(1, -40, 0, 20), Position = UDim2.new(0, 20, 0, 140),
    BackgroundTransparency = 1, Text = "Найдено: 0", TextColor3 = C.gold,
    Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)
local loadKindBreakdown = mk("TextLabel", { Size = UDim2.new(1, -40, 0, 18), Position = UDim2.new(0, 20, 0, 162),
    BackgroundTransparency = 1, Text = "", TextColor3 = C.cyan,
    Font = Enum.Font.GothamMedium, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)

local function showLoadOverlay()
    pcall(function()
        loadOverlay.Visible = true; loadOverlay.BackgroundTransparency = 0.4
        loadProgFill.Size = UDim2.new(0, 0, 1, 0); loadCount.Text = "0 / 0"
        loadFound.Text = "Найдено: 0"; loadKindBreakdown.Text = ""; loadTitle.Text = "Сканирую..."
    end)
end
local function updateLoadProgress(i, total, found)
    pcall(function()
        local pct = total > 0 and (i/total) or 0
        loadProgFill.Size = UDim2.new(pct, 0, 1, 0)
        loadCount.Text = ("%d / %d  (%.0f%%)"):format(i, total, pct*100)
        loadFound.Text = ("Найдено: %d"):format(found)
        local bk = S.ScanStats.byKind
        loadKindBreakdown.Text = ("🥚%d 🔘%d 👆%d 🛠%d"):format(bk.egg or 0, bk.prompt or 0, bk.click or 0, bk.tool or 0)
    end)
end
local function hideLoadOverlay()
    pcall(function()
        loadTitle.Text = "Готово!"; loadIcon.Text = "✓"; loadIcon.BackgroundColor3 = C.green
        task.wait(0.3); loadOverlay.Visible = false
        loadTitle.Text = "Сканирую..."; loadIcon.Text = "🔍"; loadIcon.BackgroundColor3 = C.accent
    end)
end

local WIN_W, WIN_H = 480, 760
local COLL_W, COLL_H = 280, 54

local win = mk("Frame", { Size = UDim2.new(0, WIN_W, 0, WIN_H),
    Position = UDim2.new(0.5, -WIN_W/2, 0.5, -WIN_H/2),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true, ClipsDescendants = true, ZIndex = 1 }, gui)
round(win, 16); stroke(win, C.border, 1, 0.2)
mk("Frame", { Size = UDim2.new(1, 24, 1, 24), Position = UDim2.new(0, -12, 0, -12),
    BackgroundColor3 = C.accent, BackgroundTransparency = 0.92, BorderSizePixel = 0, ZIndex = 0 }, gui)

local header = mk("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 2 }, win)
round(header, 16)
local accentBar = mk("Frame", { Size = UDim2.new(1, -4, 0, 3), Position = UDim2.new(0, 2, 0, 0),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 5 }, header)
round(accentBar, 2); gradTri(accentBar, C.accent, C.neon, C.cyan, 0)

local logoF = mk("Frame", { Size = UDim2.new(0, 36, 0, 36), Position = UDim2.new(0, 12, 0, 10),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 3 }, header)
round(logoF, 10); gradTri(logoF, C.accent, C.neon, C.accent2, 135)
mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "K",
    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 20, ZIndex = 4 }, logoF)

local titleL = mk("TextLabel", { Size = UDim2.new(0, 260, 0, 20), Position = UDim2.new(0, 58, 0, 8),
    BackgroundTransparency = 1, Text = "KAISAR", TextColor3 = C.text,
    Font = Enum.Font.GothamBlack, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)

local verBadge = mk("TextLabel", { Size = UDim2.new(0, 40, 0, 14), Position = UDim2.new(0, 118, 0, 12),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "v51", TextColor3 = Color3.new(1,1,1),
    Font = Enum.Font.GothamBold, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, header)
round(verBadge, 4)

local statusL = mk("TextLabel", { Size = UDim2.new(0, 220, 0, 16), Position = UDim2.new(0, 12, 0.5, -8),
    BackgroundTransparency = 1, Text = "idle", TextColor3 = C.cyan,
    Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, Visible = false, ZIndex = 3 }, header)

local setMinimized
local function mkHeaderBtn(text, x, col, cb)
    local b = mk("TextButton", { Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(1, x, 0.5, -13),
        BackgroundColor3 = C.card2, BorderSizePixel = 0, Text = text, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = false, Active = true, ZIndex = 4 }, header)
    round(b, 7); stroke(b, C.border, 1)
    b.MouseButton1Click:Connect(function() pcall(cb) end)
    return b
end
local minBtn = mkHeaderBtn("−", -60, C.cyan, function() setMinimized(not S.Minimized) end)
mkHeaderBtn("✕", -30, C.red, function() saveCfg(); saveSelected(); gui:Destroy() end).BackgroundColor3 = C.red

local progBg = mk("Frame", { Size = UDim2.new(1, -20, 0, 4), Position = UDim2.new(0, 10, 0, 52),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 3 }, header)
round(progBg, 2)
local progressBar = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.green, BorderSizePixel = 0, ZIndex = 4 }, progBg)
round(progressBar, 2); gradTri(progressBar, C.green, C.cyan, C.accent, 0)

-- Tabs (3 теперь)
local TAB_COUNT = 3
local tabBar = mk("Frame", { Size = UDim2.new(1, -20, 0, 36), Position = UDim2.new(0, 10, 0, 64),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 2 }, win)
round(tabBar, 10); stroke(tabBar, C.border, 1, 0.4); pad(tabBar, 4)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center }, tabBar)

local tabFrames, tabButtons = {}, {}
local contentHost = mk("Frame", { Size = UDim2.new(1, -16, 1, -110), Position = UDim2.new(0, 8, 0, 106),
    BackgroundTransparency = 1, ZIndex = 2 }, win)

local function makeScroll()
    local sf = mk("ScrollingFrame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
        BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
        ScrollBarImageColor3 = C.accent, ZIndex = 2, Visible = false }, contentHost)
    pcall(function() sf.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, sf)
    return sf
end

local function switchTab(name)
    S.ActiveTab = name
    for k,f in pairs(tabFrames) do f.Visible = (k == name) end
    for k,b in pairs(tabButtons) do
        pcall(function()
            if k==name then tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.accent, TextColor3 = Color3.new(1,1,1)})
            else tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.card2, TextColor3 = C.text2}) end
        end)
    end
end

local function addTab(name, label, icon)
    local btn = mk("TextButton", { Size = UDim2.new(1/TAB_COUNT, -3, 1, 0),
        BackgroundColor3 = C.card2, BorderSizePixel = 0,
        Text = (icon or "").." "..label, TextColor3 = C.text2,
        Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = false, Active = true, ZIndex = 3 }, tabBar)
    round(btn, 6)
    btn.MouseButton1Click:Connect(function() switchTab(name) end)
    tabButtons[name] = btn
    local sf = makeScroll(); tabFrames[name] = sf
    return sf
end

local tabFarm = addTab("farm", "Фарм", "🔍")
local tabAdmin = addTab("admin", "Админ", "👑")
local tabSettings = addTab("settings", "Настр", "⚙")

setMinimized = function(v)
    S.Minimized = v
    if v then
        tween(win, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, COLL_W, 0, COLL_H)})
        contentHost.Visible = false; tabBar.Visible = false
        logoF.Visible = false; titleL.Visible = false; verBadge.Visible = false; progBg.Visible = false
        statusL.Visible = true; minBtn.Text = "+"
    else
        tween(win, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, WIN_W, 0, WIN_H)})
        contentHost.Visible = true; tabBar.Visible = true
        logoF.Visible = true; titleL.Visible = true; verBadge.Visible = true; progBg.Visible = true
        statusL.Visible = false; minBtn.Text = "−"
    end
end

do
    local drag, ds, sp = false, nil, nil
    header.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then drag=true; ds=i.Position; sp=win.Position end end)
    UIS.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then drag=false end end)
    UIS.InputChanged:Connect(function(i)
        if drag and i.UserInputType==Enum.UserInputType.MouseMovement then
            local d = i.Position - ds
            win.Position = UDim2.new(sp.X.Scale, sp.X.Offset+d.X, sp.Y.Scale, sp.Y.Offset+d.Y)
        end
    end)
end

local function section(parent, txt, icon, order, col)
    local f = mk("Frame", { Size = UDim2.new(1,0,0,26), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(f, 8); stroke(f, C.border2, 1, 0.5)
    local bar = mk("Frame", { Size = UDim2.new(0, 4, 0, 14), Position = UDim2.new(0, 10, 0.5, -7),
        BackgroundColor3 = col or C.accent, BorderSizePixel = 0, ZIndex = 4 }, f)
    round(bar, 2); grad(bar, col or C.accent, C.cyan, 90)
    mk("TextLabel", { Size = UDim2.new(1, -28, 1, 0), Position = UDim2.new(0, 22, 0, 0),
        BackgroundTransparency = 1, Text = (icon and icon.."  " or "")..txt, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, f)
end

local function toggle(parent, label, init, cb, order)
    local card = mk("Frame", { Size = UDim2.new(1,0,0,38), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(card, 8); stroke(card, C.border, 1, 0.3)
    mk("TextLabel", { Size = UDim2.new(1,-72,1,0), Position = UDim2.new(0, 14, 0, 0),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, card)
    local track = mk("Frame", { Size = UDim2.new(0, 42, 0, 22), Position = UDim2.new(1,-52,0.5,-11),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, card)
    round(track, 11); local trSt = stroke(track, C.border2, 1, 0.4)
    local knob = mk("Frame", { Size = UDim2.new(0, 16, 0, 16), Position = UDim2.new(0, 3, 0.5, -8),
        BackgroundColor3 = C.dim, BorderSizePixel = 0, ZIndex = 5 }, track)
    round(knob, 8)
    local click = mk("TextButton", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 6 }, card)
    local st = { Value = init or false }
    local function render()
        if st.Value then
            tween(track, TweenInfo.new(0.18), {BackgroundColor3 = C.green})
            tween(knob, TweenInfo.new(0.18), {Position = UDim2.new(1,-19,0.5,-8), BackgroundColor3 = Color3.new(1,1,1)})
            pcall(function() tween(trSt, TweenInfo.new(0.18), {Color = C.green}) end)
        else
            tween(track, TweenInfo.new(0.18), {BackgroundColor3 = C.bgDeep})
            tween(knob, TweenInfo.new(0.18), {Position = UDim2.new(0,3,0.5,-8), BackgroundColor3 = C.dim})
            pcall(function() tween(trSt, TweenInfo.new(0.18), {Color = C.border2}) end)
        end
    end
    st.Set = function(v, fire) st.Value = v and true or false; render(); if fire~=false then pcall(cb, st.Value) end end
    render(); click.MouseButton1Click:Connect(function() st.Set(not st.Value) end); return st
end

local function slider(parent, label, minv, maxv, def, cb, order, decimals)
    decimals = decimals or 0
    local card = mk("Frame", { Size = UDim2.new(1,0,0,46), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(card, 8); stroke(card, C.border, 1, 0.3)
    mk("TextLabel", { Size = UDim2.new(1,-90,0,14), Position = UDim2.new(0, 14, 0, 4),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text2,
        Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, card)
    local vlbl = mk("TextLabel", { Size = UDim2.new(0, 76, 0, 14), Position = UDim2.new(1,-90,0,4),
        BackgroundTransparency = 1, Text = "", TextColor3 = C.cyan,
        Font = Enum.Font.GothamBlack, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4 }, card)
    local track = mk("Frame", { Size = UDim2.new(1,-28,0,5), Position = UDim2.new(0, 14, 0, 28),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, card)
    round(track, 3)
    local fill = mk("Frame", { Size = UDim2.new(0,0,1,0), BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 5 }, track)
    round(fill, 3); grad(fill, C.accent, C.cyan, 0)
    local knob = mk("Frame", { Size = UDim2.new(0, 12, 0, 12), Position = UDim2.new(0,-6,0.5,-6),
        BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, ZIndex = 6 }, track)
    round(knob, 6)
    local db = mk("TextButton", { Size = UDim2.new(1,20,1,24), Position = UDim2.new(0,-10,0,-9),
        BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 7 }, track)
    local st = { Value = def }
    local function fmt(v) if decimals==0 then return tostring(math.floor(v)) else return string.format("%."..decimals.."f", v) end end
    local function setX(x, fire)
        local pct = math.clamp((x-track.AbsolutePosition.X)/math.max(track.AbsoluteSize.X,1), 0, 1)
        local val = minv + (maxv-minv)*pct
        st.Value = val; fill.Size = UDim2.new(pct,0,1,0); knob.Position = UDim2.new(pct,-6,0.5,-6)
        vlbl.Text = fmt(val); if fire~=false then pcall(cb, val) end
    end
    local function setV(v, fire)
        v = math.clamp(v or def, minv, maxv)
        local pct = (v-minv)/(maxv-minv)
        st.Value = v; fill.Size = UDim2.new(pct,0,1,0); knob.Position = UDim2.new(pct,-6,0.5,-6)
        vlbl.Text = fmt(v); if fire~=false then pcall(cb, v) end
    end
    st.Set = setV; setV(def, false)
    local dg = false
    db.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then dg=true; setX(i.Position.X) end end)
    UIS.InputChanged:Connect(function(i) if dg and i.UserInputType==Enum.UserInputType.MouseMovement then setX(i.Position.X) end end)
    UIS.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then dg=false end end)
    return st
end

local function button(parent, label, color, cb, order, height)
    local b = mk("TextButton", { Size = UDim2.new(1,0,0,height or 34), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, Text = label, TextColor3 = C.text, Font = Enum.Font.GothamBold,
        TextSize = 11, AutoButtonColor = false, Active = true, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(b, 8); stroke(b, C.border, 1, 0.3)
    if color then
        b.BackgroundColor3 = color; b.BackgroundTransparency = 0.85; b.TextColor3 = Color3.new(1,1,1)
        local g = mk("Frame", { Size = UDim2.new(1,0,1,0), BackgroundColor3 = color,
            BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 2 }, b)
        round(g, 8); grad(g, color, C.accent2, 0)
    end
    b.MouseButton1Click:Connect(function() pcall(cb) end); return b
end

local function badge(parent, text, color, order, height)
    local l = mk("TextLabel", { Size = UDim2.new(1,0,0,height or 24), BackgroundColor3 = C.bgDeep,
        BorderSizePixel = 0, Text = text, TextColor3 = color or C.cyan,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center,
        LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(l, 7); stroke(l, color or C.cyan, 1, 0.5); pad(l, 4); return l
end

local nHost = mk("Frame", { Size = UDim2.new(0, 260, 0, 80), Position = UDim2.new(1, -280, 0, 70),
    BackgroundTransparency = 1, ZIndex = 20 }, gui)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5) }, nHost)
function notify(text, color)
    local c = mk("Frame", { Size = UDim2.new(1,0,0,32), Position = UDim2.new(1,300,0,0),
        BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 21 }, nHost)
    round(c, 8); stroke(c, color or C.accent, 1, 0.2)
    local bar = mk("Frame", { Size = UDim2.new(0, 3, 0, 22), Position = UDim2.new(0, 7, 0.5, -11),
        BackgroundColor3 = color or C.accent, BorderSizePixel = 0, ZIndex = 22 }, c)
    round(bar, 2); grad(bar, color or C.accent, C.cyan, 90)
    mk("TextLabel", { Size = UDim2.new(1,-22,1,0), Position = UDim2.new(0, 18, 0, 0),
        BackgroundTransparency = 1, Text = text, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true, ZIndex = 22 }, c)
    tween(c, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Position = UDim2.new(0,0,0,0)})
    task.delay(3, function()
        if c and c.Parent then
            tween(c, TweenInfo.new(0.25), {Position = UDim2.new(1,300,0,0), BackgroundTransparency = 1})
            task.wait(0.25); if c then c:Destroy() end
        end
    end)
end

local logLbl, logLines = nil, {}
function log(msg, color)
    table.insert(logLines, 1, {text=tostring(msg), color=color or C.text2})
    if #logLines > 30 then table.remove(logLines) end
    if logLbl then
        pcall(function()
            local arr = {}
            for i = 1, math.min(6, #logLines) do
                local l = logLines[i]
                table.insert(arr, ('<font color="#%s">%s</font>'):format(l.color:ToHex(), l.text))
            end
            logLbl.Text = table.concat(arr, "\n")
        end)
    end
    print("[Kaisar] "..tostring(msg))
    -- дублируем важное в warn (видно в F9 консоли Roblox)
    if color == C.red or color == C.orange or color == C.gold then
        pcall(function() warn("[Kaisar] "..tostring(msg)) end)
    end
end

local updItemList, updateStatusBadge, updSpawnBadge

-- ═════════ FARM TAB ═════════
local ord = 1
section(tabFarm, "Спавн", "🏠", ord, C.accent); ord = ord + 1
local spawnBadge = badge(tabFarm, "📍 не задан", C.dim, ord); ord = ord + 1
updSpawnBadge = function()
    if S.SpawnPos then
        spawnBadge.Text = ("📍 %.0f, %.0f, %.0f"):format(S.SpawnPos.X, S.SpawnPos.Y, S.SpawnPos.Z)
        spawnBadge.TextColor3 = C.green
        local s = spawnBadge:FindFirstChildOfClass("UIStroke"); if s then pcall(function() s.Color = C.green end) end
    else
        spawnBadge.Text = "📍 не задан — нажми Запомнить"; spawnBadge.TextColor3 = C.dim
    end
end
updSpawnBadge()

local spawnRow = mk("Frame", { Size = UDim2.new(1,0,0,34), BackgroundTransparency = 1, LayoutOrder = ord, ZIndex = 3 }, tabFarm)
ord = ord + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 5), VerticalAlignment = Enum.VerticalAlignment.Center }, spawnRow)
local function mkSpawnBtn(text, col, cb)
    local b = mk("TextButton", { Size = UDim2.new(1/3, -4, 1, 0), BackgroundColor3 = col, BackgroundTransparency = 0.85,
        BorderSizePixel = 0, Text = text, TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = false, Active = true, ZIndex = 4 }, spawnRow)
    round(b, 7); stroke(b, col, 1, 0.3); b.MouseButton1Click:Connect(function() pcall(cb) end); return b
end
mkSpawnBtn("📍 Запомнить", C.accent2, function() if rememberSpawn() then updSpawnBadge(); notify("Спавн сохранён", C.green) end end)
mkSpawnBtn("🎯 Найти", C.accent, function() if autoSpawn() then updSpawnBadge(); notify("SpawnLocation найден", C.green) else notify("SpawnLocation нет", C.gold) end end)
mkSpawnBtn("↩ На спавн [L]", C.cyan, function() if forceTPSpawn(false, false, "manual") then notify("На спавне", C.cyan) else notify("Спавн не задан", C.gold) end end)

section(tabFarm, "TP когда подобрал", "⚡", ord, C.green); ord = ord + 1
local gwBadge = badge(tabFarm, "⚡ TP ON — diff polling 60fps", C.green, ord); ord = ord + 1
toggle(tabFarm, "TP при подборе (глобально)", S.GlobalWatch, function(on)
    S.GlobalWatch = on
    saveCfg()
    if on then
        gwBadge.Text = "⚡ TP ON — diff polling 60fps"
        gwBadge.TextColor3 = C.green
        local s = gwBadge:FindFirstChildOfClass("UIStroke"); if s then pcall(function() s.Color = C.green end) end
        log("⚡ TP watcher ВКЛ", C.green)
    else
        gwBadge.Text = "⏸ TP OFF"
        gwBadge.TextColor3 = C.dim
        local s = gwBadge:FindFirstChildOfClass("UIStroke"); if s then pcall(function() s.Color = C.dim end) end
        log("⏸ TP watcher ВЫКЛ", C.gold)
    end
end, ord); ord = ord + 1
slider(tabFarm, "Радиус подбора (студ)", 5, 100, S.PickupRadius, function(v) S.PickupRadius = math.floor(v); saveCfg() end, ord); ord = ord + 1
toggle(tabFarm, "Показать диагностику", S.Debug, function(on) S.Debug = on; saveCfg() end, ord); ord = ord + 1

section(tabFarm, "Сканер", "🔍", ord, C.neon); ord = ord + 1
slider(tabFarm, "Радиус (студ)", 5000, 1e9, S.ScanRange, function(v) S.ScanRange = math.floor(v); saveCfg() end, ord); ord = ord + 1
toggle(tabFarm, "Показать Models", S.IncludeModels, function(on) S.IncludeModels = on; saveCfg() end, ord); ord = ord + 1
toggle(tabFarm, "Показать Parts", S.IncludeParts, function(on) S.IncludeParts = on; saveCfg() end, ord); ord = ord + 1

local doScan
doScan = function()
    if S.ScanStats.lastScanProgress > 0 and S.ScanStats.lastScanProgress < S.ScanStats.lastScanTotal then
        notify("Скан уже идёт", C.gold); return
    end
    for obj, conn in pairs(eggConns) do pcall(function() conn:Disconnect() end) end
    eggConns = {}; eggWatches = {}; eggLastPos = {}
    S.ScanStats.eggsWatched = 0

    showLoadOverlay(); S.ScanStats._scanStart = tick()
    task.spawn(function()
        local n = scanAllProgressive(function(i, total, found) updateLoadProgress(i, total, found) end)
        hideLoadOverlay(); updItemList(); updateStatusBadge()
        watchAllItems()
        local bk = S.ScanStats.byKind
        notify(("Найдено %d: 🥚%d 🔘%d 👆%d 🛠%d"):format(n, bk.egg, bk.prompt, bk.click, bk.tool), n > 0 and C.green or C.gold)
    end)
end
button(tabFarm, "🔍  Сканировать всё [F3]", C.accent, doScan, ord); ord = ord + 1
local statusBadge = badge(tabFarm, "Нажми Сканировать", C.dim, ord, 22); ord = ord + 1

updateStatusBadge = function()
    if #S.Items > 0 then
        local bk = S.ScanStats.byKind
        statusBadge.Text = ("Всего %d · 🥚%d 🔘%d 👆%d 🛠%d"):format(#S.Items, bk.egg, bk.prompt, bk.click, bk.tool)
        statusBadge.TextColor3 = C.green
    else statusBadge.Text = "Нажми Сканировать"; statusBadge.TextColor3 = C.dim end
end

section(tabFarm, "Список (дальние сверху, ВСЕ)", "📋", ord, C.gold); ord = ord + 1
local listScroll = mk("ScrollingFrame", { Size = UDim2.new(1,0,0,220), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.accent, LayoutOrder = ord, ZIndex = 3 }, tabFarm)
round(listScroll, 8); stroke(listScroll, C.border, 1, 0.5); pad(listScroll, 5)
pcall(function() listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, listScroll)
ord = ord + 1

updItemList = function()
    for _,c in ipairs(listScroll:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    if #S.Items == 0 then
        local e = mk("Frame", { Size = UDim2.new(1,0,0,40), BackgroundColor3 = C.card2, BorderSizePixel = 0, ZIndex = 4 }, listScroll)
        round(e, 6)
        mk("TextLabel", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0,10,0,0),
            BackgroundTransparency = 1, Text = "Пусто — нажми Сканировать", TextColor3 = C.dim,
            Font = Enum.Font.GothamMedium, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, e)
        return
    end
    for i, item in ipairs(S.Items) do
        local taken = S.Progress[item.key] == true
        local kInfo = KIND_INFO[item.kind] or KIND_INFO.egg
        local row = mk("Frame", { Size = UDim2.new(1,0,0,34), BackgroundColor3 = C.card2, BorderSizePixel = 0, ZIndex = 4 }, listScroll)
        round(row, 6)
        stroke(row, C.border, 1, 0.5)

        mk("TextLabel", { Size = UDim2.new(0, 26, 1, 0), Position = UDim2.new(0, 2, 0, 0),
            BackgroundTransparency = 1, Text = "#"..i, TextColor3 = C.dim,
            Font = Enum.Font.GothamBold, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5 }, row)

        local iconBg = mk("Frame", { Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(0, 30, 0.5, -13),
            BackgroundColor3 = kInfo.color, BackgroundTransparency = 0.8, BorderSizePixel = 0, ZIndex = 5 }, row)
        round(iconBg, 6)
        mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = kInfo.icon,
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, iconBg)

        mk("TextLabel", { Size = UDim2.new(1, -260, 0, 16), Position = UDim2.new(0, 60, 0, 2),
            BackgroundTransparency = 1, Text = item.name,
            TextColor3 = taken and C.green or C.text2,
            Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)

        local subtitle = item.kind
        if item.action and item.action ~= "" then subtitle = subtitle.." · "..item.action end
        mk("TextLabel", { Size = UDim2.new(1, -260, 0, 12), Position = UDim2.new(0, 60, 0, 18),
            BackgroundTransparency = 1, Text = subtitle, TextColor3 = kInfo.color,
            Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)

        mk("TextLabel", { Size = UDim2.new(0, 52, 1, 0), Position = UDim2.new(1, -184, 0, 0),
            BackgroundTransparency = 1, Text = fmtDist(item.dist),
            TextColor3 = item.dist >= 1000 and C.gold or C.cyan,
            Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 }, row)

        local btnTP = mk("TextButton", { Size = UDim2.new(0, 34, 0, 22), Position = UDim2.new(1, -128, 0.5, -11),
            BackgroundColor3 = C.cyan, BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = "📡",
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 12,
            AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
        round(btnTP, 5); stroke(btnTP, C.cyan, 1, 0.3)
        btnTP.MouseButton1Click:Connect(function()
            if not item.obj or not item.obj.Parent then notify("Объект исчез", C.gold); return end
            task.spawn(function()
                sound(SFX.tp)
                local okTP = tpTo(item.pos + Vector3.new(0, 2, 0))
                if okTP then log(("📡 TP → %s"):format(item.name), C.cyan); notify(("TP: %s"):format(item.name), C.cyan)
                else log(("📡 TP fail: %s"):format(item.name), C.red); notify("TP fail", C.red) end
            end)
        end)

        local btn = mk("TextButton", { Size = UDim2.new(0, 54, 0, 22), Position = UDim2.new(1, -90, 0.5, -11),
            BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "Взять", TextColor3 = Color3.new(1,1,1),
            Font = Enum.Font.GothamBold, TextSize = 9, AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
        round(btn, 5)
        btn.MouseButton1Click:Connect(function()
            if not item.obj or not item.obj.Parent then notify("Уже взято", C.gold); return end
            task.spawn(function()
                if not S.SpawnPos then autoSpawn() end
                if not S.SpawnPos then notify("Спавн не задан — жми 📍", C.gold); return end
                log(("Вручную → %s"):format(item.name), C.cyan)
                stealOne(item, holdBarFrame, holdBarFill)
                updItemList(); updateStatusBadge()
            end)
        end)
    end
end

section(tabFarm, "Лог", "📜", ord, C.cyan); ord = ord + 1
logLbl = mk("TextLabel", { Size = UDim2.new(1,0,0,80), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, Text = "Жду...", TextColor3 = C.text, Font = Enum.Font.Code, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, RichText = true, LayoutOrder = ord, ZIndex = 3 }, tabFarm)
round(logLbl, 8); stroke(logLbl, C.border, 1, 0.5); pad(logLbl, 6)

-- ═════════ ADMIN TAB ═════════
local admOrd = 1

-- Невидимость
section(tabAdmin, "Невидимость", "👻", admOrd, C.cyan); admOrd = admOrd + 1
local noclipToggle = toggle(tabAdmin, "Noclip [F2] — сквозь стены", S.Noclip.on, function(on)
    S.Noclip.on = on
    if on then startNoclip() else stopNoclip() end
    log(on and "Noclip ON" or "Noclip OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1
local invisToggle = toggle(tabAdmin, "Invisible [F7] — невидимка", S.Invisible.on, function(on)
    S.Invisible.on = on
    if on then startInvisible() else stopInvisible() end
    log(on and "Invisible ON" or "Invisible OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1

-- Освещение
section(tabAdmin, "Освещение", "💡", admOrd, C.gold); admOrd = admOrd + 1
local fbToggle = toggle(tabAdmin, "Fullbright [F10]", S.Fullbright.on, function(on)
    S.Fullbright.on = on
    if on then startFullbright() else stopFullbright() end
    log(on and "Fullbright ON" or "Fullbright OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1
toggle(tabAdmin, "Anti-Void — не падать в пустоту", S.AntiVoid.on, function(on)
    S.AntiVoid.on = on
    if on then startAntiVoid() else stopAntiVoid() end
    log(on and "Anti-Void ON" or "Anti-Void OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1

-- Камера
section(tabAdmin, "Камера", "🎥", admOrd, C.accent); admOrd = admOrd + 1
local fcToggle = toggle(tabAdmin, "Freecam [F11] — WASD/Space/Shift", S.Freecam.on, function(on)
    S.Freecam.on = on
    if on then startFreecam() else stopFreecam() end
    log(on and "Freecam ON" or "Freecam OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1
local clickTPToggle = toggle(tabAdmin, "Click TP — клик = телепорт", S.ClickTP.on, function(on)
    S.ClickTP.on = on
    if on then startClickTP() else stopClickTP() end
    log(on and "Click TP ON" or "Click TP OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1

-- Игроки
section(tabAdmin, "Игроки", "👥", admOrd, C.neon); admOrd = admOrd + 1
local espPlayersToggle = toggle(tabAdmin, "ESP Players [F8] — подсветка игроков", S.ESPPlayers.on, function(on)
    S.ESPPlayers.on = on
    if on then startPlayerESP() else stopPlayerESP() end
    log(on and "ESP Players ON" or "ESP Players OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1

local playersScroll = mk("ScrollingFrame", { Size = UDim2.new(1,0,0,140), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.accent, LayoutOrder = admOrd, ZIndex = 3 }, tabAdmin)
round(playersScroll, 8); stroke(playersScroll, C.border, 1, 0.5); pad(playersScroll, 5)
pcall(function() playersScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, playersScroll)
admOrd = admOrd + 1

local function refreshPlayerList()
    for _, c in ipairs(playersScroll:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    local list = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP then table.insert(list, plr) end
    end
    if #list == 0 then
        local e = mk("Frame", { Size = UDim2.new(1,0,0,26), BackgroundColor3 = C.card2, BorderSizePixel = 0, ZIndex = 4 }, playersScroll)
        round(e, 5)
        mk("TextLabel", { Size = UDim2.new(1,-12,1,0), Position = UDim2.new(0,8,0,0),
            BackgroundTransparency = 1, Text = "других игроков нет",
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, e)
        return
    end
    for i, plr in ipairs(list) do
        local row = mk("Frame", { Size = UDim2.new(1,0,0,26), BackgroundColor3 = C.card2, BorderSizePixel = 0, ZIndex = 4 }, playersScroll)
        round(row, 5)
        mk("TextLabel", { Size = UDim2.new(1,-160,0,14), Position = UDim2.new(0,8,0,2),
            BackgroundTransparency = 1, Text = plr.DisplayName or plr.Name,
            TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)
        local distTxt = "?"
        if plr.Character then
            local pr = plr.Character:FindFirstChild("HumanoidRootPart")
            local mr = getRoot()
            if pr and mr then
                distTxt = ("%.0fm"):format((pr.Position - mr.Position).Magnitude)
            end
        end
        mk("TextLabel", { Size = UDim2.new(1,-160,0,10), Position = UDim2.new(0,8,0,15),
            BackgroundTransparency = 1, Text = ("@"..plr.Name.." · "..distTxt),
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, row)
        local tpB = mk("TextButton", { Size = UDim2.new(0,46,0,20), Position = UDim2.new(1,-112,0.5,-10),
            BackgroundColor3 = C.cyan, BackgroundTransparency = 0.8, BorderSizePixel = 0, Text = "TP",
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9,
            AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
        round(tpB, 4); stroke(tpB, C.cyan, 1, 0.3)
        tpB.MouseButton1Click:Connect(function() pcall(function() tpToPlayer(plr) end) end)
        local specB = mk("TextButton", { Size = UDim2.new(0,58,0,20), Position = UDim2.new(1,-64,0.5,-10),
            BackgroundColor3 = C.accent, BackgroundTransparency = 0.8, BorderSizePixel = 0, Text = "Spec",
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9,
            AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
        round(specB, 4); stroke(specB, C.accent, 1, 0.3)
        specB.MouseButton1Click:Connect(function()
            pcall(function()
                if S.Spectate.target == plr then
                    stopSpectate()
                    notify("Spectate off", C.gold)
                else
                    startSpectate(plr)
                    notify("Spectate → "..plr.DisplayName, C.cyan)
                end
            end)
        end)
    end
end
refreshPlayerList()
task.spawn(function()
    while true do
        task.wait(3)
        if gui and gui.Parent then
            pcall(refreshPlayerList)
        else break end
    end
end)

button(tabAdmin, "🔄 Fling игроков рядом (радиус 30)", C.orange, function()
    flingPlayers()
end, admOrd); admOrd = admOrd + 1

-- Персонаж
section(tabAdmin, "Персонаж", "🧍", admOrd, C.green); admOrd = admOrd + 1
slider(tabAdmin, "Размер персонажа (0.5 - 5)", 0.5, 5, S.CharScale.val, function(v)
    S.CharScale.val = v
    if S.CharScale.on then applyCharScale() end
end, admOrd, 2); admOrd = admOrd + 1
local scaleToggle = toggle(tabAdmin, "Активный Scale", S.CharScale.on, function(on)
    S.CharScale.on = on
    if on then startCharScale() else stopCharScale() end
    log(on and "CharScale ON" or "CharScale OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1
toggle(tabAdmin, "Anti-Ragdoll — не падать", S.AntiRagdoll.on, function(on)
    S.AntiRagdoll.on = on
    if on then startAntiRagdoll() else stopAntiRagdoll() end
    log(on and "Anti-Ragdoll ON" or "Anti-Ragdoll OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1

-- Хоткеи инфо
section(tabAdmin, "Хоткеи", "⌨", admOrd, C.dim); admOrd = admOrd + 1
badge(tabAdmin, "F2 Noclip · F6 Fly · F7 Invisible · F8 ESP · F10 Fullbright · F11 Freecam", C.dim, admOrd, 22); admOrd = admOrd + 1

-- ═════════ SETTINGS TAB ═════════
local setOrd = 1
section(tabSettings, "Скорость", "⚡", setOrd, C.gold); setOrd = setOrd + 1
toggle(tabSettings, "Speedhack", S.Speed.on, function(on) setSpeed(on, (speedSlider and speedSlider.Value) or S.Speed.val); saveCfg() end, setOrd); setOrd = setOrd + 1
local speedSlider = slider(tabSettings, "WalkSpeed", 16, 1000, S.Speed.val, function(v) S.Speed.val = math.floor(v); if S.Speed.on then setSpeed(true, S.Speed.val) end; saveCfg() end, setOrd); setOrd = setOrd + 1

section(tabSettings, "Прыжок", "🦘", setOrd, C.cyan); setOrd = setOrd + 1
toggle(tabSettings, "Jumphack", S.Jump.on, function(on) setJump(on, (jumpSlider and jumpSlider.Value) or S.Jump.val); saveCfg() end, setOrd); setOrd = setOrd + 1
local jumpSlider = slider(tabSettings, "JumpPower", 50, 1000, S.Jump.val, function(v) S.Jump.val = math.floor(v); if S.Jump.on then setJump(true, S.Jump.val) end; saveCfg() end, setOrd); setOrd = setOrd + 1

section(tabSettings, "Полёт", "🕊", setOrd, C.cyan); setOrd = setOrd + 1
local flyToggle
flyToggle = toggle(tabSettings, "Fly mode [F6]", S.Fly.on, function(on)
    S.Fly.on = on; saveCfg()
    if on then startFly() else stopFly() end
    log(on and "🕊 Fly ON" or "🕊 Fly OFF", on and C.green or C.gold)
end, setOrd); setOrd = setOrd + 1
slider(tabSettings, "Fly speed (studs/s)", 10, 500, S.Fly.speed, function(v)
    S.Fly.speed = math.floor(v); saveCfg()
end, setOrd); setOrd = setOrd + 1
badge(tabSettings, "WASD · Space↑ · Shift↓ · F6 toggle", C.dim, setOrd, 22); setOrd = setOrd + 1

section(tabSettings, "Здоровье", "❤", setOrd, C.red); setOrd = setOrd + 1
toggle(tabSettings, "Godmode", S.God, function(on) S.God = on; saveCfg(); if on then startGod() else stopGod() end end, setOrd); setOrd = setOrd + 1

section(tabSettings, "Утилиты", "🛡", setOrd, C.accent); setOrd = setOrd + 1
toggle(tabSettings, "AFK-мод", S.AFK, function(on) S.AFK = on; saveCfg(); if on then startAFK() else stopAFK() end end, setOrd); setOrd = setOrd + 1

button(tabSettings, "🧹 Сброс прогресса", C.red, function()
    S.Progress = {}; saveProg(); updItemList(); updateStatusBadge(); notify("Прогресс сброшен", C.red)
end, setOrd); setOrd = setOrd + 1
badge(tabSettings, ("Executor: "..executorName()):sub(1, 40), C.dim, setOrd, 22)

-- ═════════ HOTKEYS ═════════
UIS.InputBegan:Connect(function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode.F1 then pcall(function() setMinimized(not S.Minimized) end) end
    if i.KeyCode == Enum.KeyCode.F2 then pcall(function()
        if S.Noclip.on then stopNoclip(); if noclipToggle then noclipToggle.Set(false, false) end
        else startNoclip(); if noclipToggle then noclipToggle.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F3 then pcall(doScan) end
    if i.KeyCode == Enum.KeyCode.F4 then pcall(function() switchTab("farm") end) end
    if i.KeyCode == Enum.KeyCode.F5 then pcall(function() switchTab("settings") end) end
    if i.KeyCode == Enum.KeyCode.F6 then pcall(function()
        S.Fly.on = not S.Fly.on; saveCfg()
        if S.Fly.on then startFly() else stopFly() end
        if flyToggle and flyToggle.Set then flyToggle.Set(S.Fly.on, false) end
    end) end
    if i.KeyCode == Enum.KeyCode.F7 then pcall(function()
        if S.Invisible.on then stopInvisible(); if invisToggle then invisToggle.Set(false, false) end
        else startInvisible(); if invisToggle then invisToggle.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F8 then pcall(function()
        if S.ESPPlayers.on then stopPlayerESP(); if espPlayersToggle then espPlayersToggle.Set(false, false) end
        else startPlayerESP(); if espPlayersToggle then espPlayersToggle.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F10 then pcall(function()
        if S.Fullbright.on then stopFullbright(); if fbToggle then fbToggle.Set(false, false) end
        else startFullbright(); if fbToggle then fbToggle.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F11 then pcall(function()
        if S.Freecam.on then stopFreecam(); if fcToggle then fcToggle.Set(false, false) end
        else startFreecam(); if fcToggle then fcToggle.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.L then pcall(function()
        if not S.SpawnPos then autoSpawn() end
        if not S.SpawnPos then notify("Спавн не задан — жми 📍", C.gold); return end
        if forceTPSpawn(false, false, "L-key") then log("⌨ L → спавн", C.cyan) end
    end) end
end)

if S.Speed.on then task.delay(0.3, function() setSpeed(true, S.Speed.val) end) end
if S.Jump.on then task.delay(0.3, function() setJump(true, S.Jump.val) end) end
if S.Fly.on then task.delay(0.3, function() startFly() end) end

win.Size = UDim2.new(0, 0, 0, 0)
tween(win, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
    {Size = UDim2.new(0, WIN_W, 0, WIN_H)})

switchTab("farm"); updItemList(); updateStatusBadge()
notify("Kaisar v51 · Farm + Admin + Fly", C.green)

task.spawn(function()
    task.wait(0.5)
    if not S.SpawnPos then
        if autoSpawn() then pcall(updSpawnBadge) else log("⚠ SpawnLocation не найден — 📍 вручную", C.gold) end
    else
        pcall(updSpawnBadge)
    end

    task.wait(0.5)
    pcall(function()
        showLoadOverlay(); S.ScanStats._scanStart = tick()
        local n = scanAllProgressive(function(i, total, found) updateLoadProgress(i, total, found) end)
        hideLoadOverlay(); updItemList(); updateStatusBadge()
        watchAllItems()
    end)

    startCharDiffPoll()
    startBackpackDiffPoll()
    startEquippedWatcher()
    startCharChildAdded()
    startEggPolling()
    startEKeyWatcher()

    log("⚡ 6 каналов детекта активны", C.green)
    log("👑 Admin tab: Noclip, Invisible, Fullbright, Freecam, ESP, Spectate, Anti-void, Fly", C.gold)
    log("🕊 Fly: WASD · Space↑ · Shift↓ · F6 toggle", C.cyan)
end)

end)

if ok then print("[Kaisar Lite v51] ✓ OK")
else warn("[Kaisar Lite v51] FATAL: " .. tostring(err)); if debug and debug.traceback then warn(debug.traceback()) end end
