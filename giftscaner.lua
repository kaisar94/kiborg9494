-- Luau, Roblox executor, client-side (SOLARA-friendly)
-- Kaisar Lite v53.3 — Event tab: gift delivery to Christmas tree
-- NEW: Event tab — scan presents, TP, pickup, instant TP to spawn, deliver to tree
-- NEW: auto-scan presents, auto-find tree, event loop with progress
-- Kept: 2 original tabs + Event, settings in Admin, instant TP on hold-E from v53.2

-- ═══════════ RE-INJECT GUARD ═══════════
if _G.__KAISAR_V533 then
    local prev = _G.__KAISAR_V533
    for _, c in pairs(prev._conns or {}) do
        pcall(function() c:Disconnect() end)
    end
    if prev._gui then pcall(function() prev._gui:Destroy() end) end
    if prev._afkThread then pcall(function() task.cancel(prev._afkThread) end) end
end

-- ═══════════ SERVICES ═══════════
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenSvc = game:GetService("TweenService")
local HttpSvc = game:GetService("HttpService")
local SoundSvc = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local CS = game:GetService("CollectionService")
local WS = workspace
local LP = Players.LocalPlayer

-- ═══════════ STRING OBFUSCATION ═══════════
local function _d(s, k)
    k = k or 0x5A
    local t = {}
    for i = 1, #s do
        t[i] = string.char(bit32.bxor(string.byte(s, i), k))
    end
    return table.concat(t)
end
local GUI_NAME = _d("\17\59\51\41\59\40\22\51\46\63")
local PRINT_PREFIX = _d("\17\59\51\41\59\40")
local BV_NAME = _d("\28\54\35\24\53\62\35\12\63\54\53\57\51\46\35")
local BG_NAME = "FlyBodyGyro"

-- ═══════════ JITTER / SP-CALL ═══════════
local function jitter(base, pct)
    pct = pct or 0.35
    return base * (1 + (math.random() - 0.5) * 2 * pct)
end
local function spcall(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        pcall(function() print(PRINT_PREFIX .. " ERR: " .. tostring(err)) end)
    end
    return ok, err
end

local ok, err = pcall(function()

-- ═══════════ STATE ═══════════
local S = {
    Speed={on=false, val=100}, Jump={on=false, val=300},
    God=false, AFK=true, afkThread=nil,
    Fly={on=false, speed=50},
    Noclip={on=false}, Invisible={on=false}, Fullbright={on=false, saved=nil},
    ESPPlayers={on=false, highlights={}},
    Freecam={on=false, savedType=nil, savedCF=nil, pos=nil, rot=nil},
    AntiVoid={on=false}, ClickTP={on=false}, Spectate={on=false, target=nil},
    AntiRagdoll={on=false}, CharScale={on=false, val=1},
    SpawnPos=nil,
    Items={}, ScanRange=5e8,
    IncludeModels=false, IncludeParts=false,
    ListQuery="", ListFilter="all",
    Total=0, SessionTaken=0, TPCount=0,
    Progress={},
    Det={MinTPInterval=0.05, lastTP=0, PromptCooldown=0.05, lastPrompt=0},
    ScanStats={objects=0, found=0, time=0, tpAttempt=0, tpSuccess=0, tpFail=0,
        grabAttempt=0, grabDestroyed=0, grabHeld=0, grabHoldDuration=0,
        tpBackCount=0, lastScanProgress=0, lastScanTotal=0, lastScanFound=0,
        byKind={egg=0, prompt=0, click=0, tool=0, model=0, part=0, touch=0}},
    Prof={scanMs=0, tpMs=0, grabMs=0, tpCount=0, grabCount=0, lastScanAt=0},
    _conns={},
    _lastEventText="",
    Minimized=false, CompactUI=false, ActiveTab="farm",
    WinX=0, WinY=0, WinXSaved=false, WinYSaved=false,
    Debug=true,

    -- NEW: Event state
    Presents = {},
    PresentScanStats = {objects=0, found=0, time=0},
    Tree = {obj=nil, prompts={}},
    Event = {running=false, delivered=0, attempts=0, lastMsg="idle", total=0, activeItem=nil},
}

_G.__KAISAR_V533 = { _conns = S._conns, _gui = nil, _afkThread = nil }

-- ═══════════ CONN REGISTRY ═══════════
local function track(name, conn)
    if S._conns[name] then
        pcall(function() S._conns[name]:Disconnect() end)
    end
    S._conns[name] = conn
    return conn
end
local function untrack(name)
    if S._conns[name] then
        pcall(function() S._conns[name]:Disconnect() end)
        S._conns[name] = nil
    end
end
local function disconnectAll(prefix)
    for k, c in pairs(S._conns) do
        if not prefix or k:sub(1, #prefix) == prefix then
            pcall(function() c:Disconnect() end)
            S._conns[k] = nil
        end
    end
end

-- ═══════════ PLAYER GUI ═══════════
local function getPG() return LP:FindFirstChildOfClass("PlayerGui") end
local PlayerGui = getPG()
if not PlayerGui then
    local t0 = tick()
    repeat task.wait(0.1); PlayerGui = getPG() until PlayerGui or tick() - t0 > 10
end
if not PlayerGui then warn(PRINT_PREFIX..": нет PlayerGui"); return end
for _, o in ipairs(PlayerGui:GetChildren()) do
    if o:IsA("ScreenGui") and o.Name == GUI_NAME then pcall(function() o:Destroy() end) end
end

-- ═══════════ API DETECT ═══════════
local API = {
    fireclickdetector = type(fireclickdetector) == "function",
    firetouchinterest = type(firetouchinterest) == "function",
    fireproximityprompt = type(fireproximityprompt) == "function",
    writefile = type(writefile) == "function",
    readfile = type(readfile) == "function",
    identifyexecutor = type(identifyexecutor) == "function",
}
local function executorName()
    if API.identifyexecutor then
        local ok2, n = pcall(identifyexecutor)
        return ok2 and tostring(n) or "unknown"
    end
    return "unknown"
end

-- ═══════════ COLORS ═══════════
local C = {
    bg=Color3.fromRGB(10,10,14), bgDeep=Color3.fromRGB(6,6,10), card=Color3.fromRGB(20,20,28),
    card2=Color3.fromRGB(28,28,40), hover=Color3.fromRGB(46,46,66),
    accent=Color3.fromRGB(168,85,247), accent2=Color3.fromRGB(99,102,241), neon=Color3.fromRGB(217,70,239),
    cyan=Color3.fromRGB(34,211,238), green=Color3.fromRGB(34,197,94), red=Color3.fromRGB(239,68,68),
    gold=Color3.fromRGB(250,204,21), orange=Color3.fromRGB(251,146,60),
    text=Color3.fromRGB(240,240,248), text2=Color3.fromRGB(180,180,200),
    dim=Color3.fromRGB(120,120,140), border=Color3.fromRGB(48,48,68), border2=Color3.fromRGB(64,64,92),
}

-- ═══════════ UI HELPERS ═══════════
local function mk(cls, props, parent)
    local o = Instance.new(cls)
    for k, v in pairs(props) do pcall(function() o[k] = v end) end
    o.Parent = parent; return o
end
local function round(o, r)
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 8); c.Parent = o; return c
end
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
local function tween(o, ti, props)
    local t = TweenSvc:Create(o, ti, props); t:Play(); return t
end
local function fmtDist(d)
    if d >= 1000 then return ("%.1fkm"):format(d/1000) end
    return ("%.0fm"):format(d)
end

-- ═══════════ CHAR HELPERS ═══════════
local function getHum() local c = LP.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local function getRoot() local c = LP.Character; return c and c:FindFirstChild("HumanoidRootPart") end
local function getBP() return LP:FindFirstChildOfClass("Backpack") end
local function isAlive()
    local h = getHum()
    return h and h.Health > 0
end
local function objPos(o)
    local ok2, p = pcall(function()
        if o:IsA("BasePart") then return o.Position end
        local pp = o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")
        return pp and pp.Position
    end)
    return ok2 and p or nil
end

-- ═══════════ SOUND ═══════════
local function sound(id)
    pcall(function()
        local s = Instance.new("Sound"); s.SoundId = "rbxassetid://"..id
        s.Volume = 0.22; s.Parent = SoundSvc; s:Play()
        task.delay(4, function() if s then s:Destroy() end end)
    end)
end
local SFX = { ok=12221967, fail=4612375236, tp=6895079853, spawn=9118823103, gift=9046852607 }

-- ═══════════ CONFIG PERSISTENCE ═══════════
local CFG = "kaisar_v533.json"
local PROG = "kaisar_v533_progress.json"

local function sw(p, d) if API.writefile then pcall(function() writefile(p, d) end) end end
local function sr(p)
    if not API.readfile then return nil end
    local ok2, d; pcall(function() d = readfile(p) end)
    return d
end
local function cfgSer()
    return HttpSvc:JSONEncode({
        Speed={on=S.Speed.on, val=S.Speed.val}, Jump={on=S.Jump.on, val=S.Jump.val},
        God=S.God, AFK=S.AFK, Fly={on=S.Fly.on, speed=S.Fly.speed},
        ScanRange=S.ScanRange,
        IncludeModels=S.IncludeModels, IncludeParts=S.IncludeParts,
        SpawnPos=S.SpawnPos and {X=S.SpawnPos.X, Y=S.SpawnPos.Y, Z=S.SpawnPos.Z} or nil,
        CompactUI=S.CompactUI, Debug=S.Debug,
        WinX=S.WinXSaved and S.WinX or nil, WinY=S.WinYSaved and S.WinY or nil,
        ListFilter=S.ListFilter,
    })
end
local function cfgApply(c)
    if type(c) ~= "table" then return end
    if type(c.Speed)=="table" then S.Speed.on=c.Speed.on==true; S.Speed.val=tonumber(c.Speed.val) or S.Speed.val end
    if type(c.Jump)=="table" then S.Jump.on=c.Jump.on==true; S.Jump.val=tonumber(c.Jump.val) or S.Jump.val end
    if type(c.Fly)=="table" then S.Fly.on=c.Fly.on==true; S.Fly.speed=tonumber(c.Fly.speed) or S.Fly.speed end
    S.God = c.God == true; S.AFK = c.AFK ~= false
    S.Debug = c.Debug ~= false
    local sr2 = tonumber(c.ScanRange); if not sr2 or sr2 < 1000 then sr2 = 5e8 end
    S.ScanRange = sr2
    S.IncludeModels = c.IncludeModels == true
    S.IncludeParts = c.IncludeParts == true
    if c.SpawnPos then pcall(function() S.SpawnPos = Vector3.new(c.SpawnPos.X, c.SpawnPos.Y, c.SpawnPos.Z) end) end
    S.CompactUI = c.CompactUI == true
    if type(c.WinX) == "number" and type(c.WinY) == "number" then
        S.WinX = c.WinX; S.WinY = c.WinY; S.WinXSaved = true; S.WinYSaved = true
    end
    if c.ListFilter and c.ListFilter ~= "" then S.ListFilter = c.ListFilter end
end
local function saveCfg() sw(CFG, cfgSer()) end
local function loadCfg()
    local r = sr(CFG); if not r or r == "" then return end
    local ok2, c = pcall(function() return HttpSvc:JSONDecode(r) end)
    if ok2 then cfgApply(c) end
end
local function saveProg()
    local l = {}; for k in pairs(S.Progress) do table.insert(l, k) end
    sw(PROG, HttpSvc:JSONEncode(l))
end
local function loadProg()
    local r = sr(PROG); if not r or r == "" then return end
    local ok2, l = pcall(function() return HttpSvc:JSONDecode(r) end)
    if ok2 and type(l) == "table" then for _, n in ipairs(l) do S.Progress[n] = true end end
end
loadCfg(); loadProg()
if S.ScanRange < 1000 then S.ScanRange = 5e8 end

-- ═══════════ KIND DETECT + WEAK CACHE ═══════════
local KIND_INFO = {
    egg={icon="🥚", color=Color3.fromRGB(250,204,21), name="Яйца"},
    prompt={icon="🔘", color=Color3.fromRGB(34,211,238), name="Prompt"},
    click={icon="👆", color=Color3.fromRGB(168,85,247), name="Click"},
    tool={icon="🛠", color=Color3.fromRGB(34,197,94), name="Tool"},
    model={icon="📦", color=Color3.fromRGB(148,163,184), name="Model"},
    part={icon="🔷", color=Color3.fromRGB(148,163,184), name="Part"},
    touch={icon="👋", color=Color3.fromRGB(251,146,60), name="Touch"},
}
local function isEggStr(name)
    if type(name) ~= "string" then return false end
    return string.find(string.lower(name), "egg", 1, true) ~= nil
end

-- ═══════════ PRESENT / TREE DETECT (NEW) ═══════════
local PRESENT_KEYWORDS = {
    "present","gift","подарок","подар","giftbox","gift-box",
    "santa","christmas","xmas","holiday","wrapped","ribbon",
}
local TREE_KEYWORDS = {
    "tree","ёлка","елка","christmastree","christmas_tree","xmas_tree","newyear","новогодн",
}
local function isPresentStr(name)
    if type(name) ~= "string" then return false end
    local lower = string.lower(name)
    for _, kw in ipairs(PRESENT_KEYWORDS) do
        if string.find(lower, kw, 1, true) then return true end
    end
    return false
end
local function isTreeStr(name)
    if type(name) ~= "string" then return false end
    local lower = string.lower(name)
    for _, kw in ipairs(TREE_KEYWORDS) do
        if string.find(lower, kw, 1, true) then return true end
    end
    return false
end

local kindCache = setmetatable({}, {__mode = "k"})

local function detectKind(o)
    local cached = kindCache[o]
    if cached ~= nil then
        if cached == false then return nil end
        return cached[1], cached[2]
    end
    local ok2, k, a = pcall(function()
        if o == WS then return nil end
        local myChar = LP.Character
        if myChar and o:IsDescendantOf(myChar) then return nil end
        local bp = getBP(); if bp and o:IsDescendantOf(bp) then return nil end
        if o:IsA("Tool") then return "tool", "Tool" end
        if isEggStr(o.Name) then return "egg", "egg name" end
        if not (o:IsA("Model") or o:IsA("BasePart")) then return nil end
        local prompt = o:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt and prompt.Enabled then return "prompt", (prompt.ActionText or "?") end
        local click = o:FindFirstChildWhichIsA("ClickDetector", true)
        if click and click.Enabled ~= false then return "click", "Click" end
        if o:IsA("Model") then return "model", "Model" end
        if o:IsA("BasePart") then
            if o:FindFirstChildWhichIsA("TouchTransmitter", true) or o:FindFirstChildWhichIsA("TouchInterest", true) then
                return "touch", "Touch"
            end
            return "part", "Part"
        end
        return nil
    end)
    if ok2 and k then
        kindCache[o] = {k, a}
        return k, a
    end
    kindCache[o] = false
    return nil
end

-- ═══════════ STATE MUTATORS ═══════════
local function setSpeed(on, val)
    S.Speed.on = on; if val then S.Speed.val = val end
    untrack("speed")
    if not on then
        local h = getHum(); if h then spcall(function() h.WalkSpeed = 16 end) end
        return
    end
    track("speed", RunService.Heartbeat:Connect(function()
        local h = getHum()
        if h then spcall(function() h.WalkSpeed = S.Speed.val end) end
    end))
end
local function setJump(on, val)
    S.Jump.on = on; if val then S.Jump.val = val end
    untrack("jump")
    if not on then
        local h = getHum(); if h then spcall(function() h.UseJumpPower = true; h.JumpPower = 50 end) end
        return
    end
    track("jump", RunService.Heartbeat:Connect(function()
        local h = getHum()
        if h then spcall(function() h.UseJumpPower = true; h.JumpPower = S.Jump.val end) end
    end))
end
local function startGod()
    if S._conns.god then return end
    track("god", RunService.Heartbeat:Connect(function()
        if not S.God then return end
        local h = getHum()
        if h then spcall(function() h.MaxHealth = math.huge; h.Health = h.MaxHealth end) end
    end))
end
local function stopGod() untrack("god") end

-- ═══════════ FLY ═══════════
local function startFly()
    S.Fly.on = true
    untrack("fly")
    track("fly", RunService.Heartbeat:Connect(function()
        if not S.Fly.on then return end
        local char = LP.Character
        if not char then return end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then spcall(function() hum.PlatformStand = true end) end
        local bv = hrp:FindFirstChild(BV_NAME)
        if not bv then
            bv = Instance.new("BodyVelocity")
            bv.Name = BV_NAME
            bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
            bv.P = 12500
            bv.Parent = hrp
        end
        local bg = hrp:FindFirstChild(BG_NAME)
        if not bg then
            bg = Instance.new("BodyGyro")
            bg.Name = BG_NAME
            bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
            bg.P = 12500; bg.D = 100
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
            bv.Velocity = move.Magnitude > 0 and (move.Unit * S.Fly.speed) or Vector3.zero
        end
    end))
end
local function stopFly()
    S.Fly.on = false
    untrack("fly")
    local char = LP.Character
    if char then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if hrp then
            local bv = hrp:FindFirstChild(BV_NAME); if bv then bv:Destroy() end
            local bg = hrp:FindFirstChild(BG_NAME); if bg then bg:Destroy() end
        end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then spcall(function() hum.PlatformStand = false end) end
    end
end

-- ═══════════ NOCLIP ═══════════
local function startNoclip()
    S.Noclip.on = true
    untrack("noclip")
    track("noclip", RunService.Stepped:Connect(function()
        if not S.Noclip.on then return end
        local ch = LP.Character
        if not ch then return end
        for _, p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then spcall(function() p.CanCollide = false end) end
        end
    end))
end
local function stopNoclip()
    S.Noclip.on = false
    untrack("noclip")
    local ch = LP.Character
    if ch then
        for _, p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
                spcall(function() p.CanCollide = true end)
            end
        end
    end
end

-- ═══════════ INVISIBLE ═══════════
local function applyInvisible()
    local ch = LP.Character; if not ch then return end
    for _, p in ipairs(ch:GetDescendants()) do
        if p:IsA("BasePart") then
            spcall(function() p.LocalTransparencyModifier = 1; p.Transparency = 1 end)
        elseif p:IsA("Decal") then
            spcall(function() p.Transparency = 1 end)
        end
    end
end
local function startInvisible()
    S.Invisible.on = true
    applyInvisible()
    untrack("invis")
    track("invis", RunService.Heartbeat:Connect(function()
        if S.Invisible.on then applyInvisible() end
    end))
end
local function stopInvisible()
    S.Invisible.on = false
    untrack("invis")
    local ch = LP.Character
    if ch then
        for _, p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then
                spcall(function() p.LocalTransparencyModifier = 0; p.Transparency = 0 end)
            elseif p:IsA("Decal") then
                spcall(function() p.Transparency = 0 end)
            end
        end
    end
end

-- ═══════════ FULLBRIGHT ═══════════
local function startFullbright()
    S.Fullbright.on = true
    if not S.Fullbright.saved then
        S.Fullbright.saved = {
            Ambient=Lighting.Ambient, OutdoorAmbient=Lighting.OutdoorAmbient,
            Brightness=Lighting.Brightness, ClockTime=Lighting.ClockTime,
            FogEnd=Lighting.FogEnd, GlobalShadows=Lighting.GlobalShadows,
        }
    end
    Lighting.Ambient = Color3.new(1,1,1)
    Lighting.OutdoorAmbient = Color3.new(1,1,1)
    Lighting.Brightness = 2; Lighting.ClockTime = 14
    Lighting.FogEnd = 100000; Lighting.GlobalShadows = false
end
local function stopFullbright()
    S.Fullbright.on = false
    if S.Fullbright.saved then
        local s = S.Fullbright.saved
        Lighting.Ambient = s.Ambient; Lighting.OutdoorAmbient = s.OutdoorAmbient
        Lighting.Brightness = s.Brightness; Lighting.ClockTime = s.ClockTime
        Lighting.FogEnd = s.FogEnd; Lighting.GlobalShadows = s.GlobalShadows
        S.Fullbright.saved = nil
    end
end

-- ═══════════ ESP PLAYERS ═══════════
local function refreshPlayerESP()
    for _, hl in pairs(S.ESPPlayers.highlights) do
        if hl and hl.Parent then spcall(function() hl:Destroy() end) end
    end
    S.ESPPlayers.highlights = {}
    if not S.ESPPlayers.on then return end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local hl = Instance.new("Highlight")
            hl.FillColor = C.red; hl.OutlineColor = C.gold
            hl.FillTransparency = 0.55; hl.OutlineTransparency = 0
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Adornee = plr.Character
            local parented = false
            spcall(function() hl.Parent = game:GetService("CoreGui"); parented = true end)
            if not parented then spcall(function() hl.Parent = PlayerGui end) end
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
track("espPlayerAdded", Players.PlayerAdded:Connect(function()
    if S.ESPPlayers.on then task.defer(refreshPlayerESP) end
end))
track("espPlayerRemoving", Players.PlayerRemoving:Connect(function()
    if S.ESPPlayers.on then task.defer(refreshPlayerESP) end
end))

-- ═══════════ FREECAM ═══════════
local function startFreecam()
    local cam = WS.CurrentCamera; if not cam then return end
    S.Freecam.on = true
    S.Freecam.savedType = cam.CameraType
    S.Freecam.savedCF = cam.CFrame
    S.Freecam.pos = cam.CFrame.Position
    S.Freecam.rot = cam.CFrame
    cam.CameraType = Enum.CameraType.Scriptable
    untrack("freecam"); untrack("freecamMouse")
    track("freecam", RunService.RenderStepped:Connect(function(dt)
        if not S.Freecam.on then return end
        local cam2 = WS.CurrentCamera; if not cam2 then return end
        local move = Vector3.zero
        if UIS:IsKeyDown(Enum.KeyCode.W) then move = move + S.Freecam.rot.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.S) then move = move - S.Freecam.rot.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.A) then move = move - S.Freecam.rot.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.D) then move = move + S.Freecam.rot.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.Space) then move = move + Vector3.new(0, 1, 0) end
        if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then move = move - Vector3.new(0, 1, 0) end
        if move.Magnitude > 0 then S.Freecam.pos = S.Freecam.pos + move.Unit * 80 * dt end
        S.Freecam.rot = CFrame.new(S.Freecam.pos) * (S.Freecam.rot - S.Freecam.rot.Position)
        cam2.CFrame = S.Freecam.rot
    end))
    track("freecamMouse", UIS.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement then
            local d = input.Delta
            S.Freecam.rot = S.Freecam.rot * CFrame.Angles(-d.Y * 0.005, -d.X * 0.005, 0)
        end
    end))
end
local function stopFreecam()
    S.Freecam.on = false
    untrack("freecam"); untrack("freecamMouse")
    local cam = WS.CurrentCamera
    if cam and S.Freecam.savedType then
        cam.CameraType = S.Freecam.savedType
        if S.Freecam.savedCF then cam.CFrame = S.Freecam.savedCF end
    end
end

-- ═══════════ ANTI-VOID ═══════════
local function startAntiVoid()
    S.AntiVoid.on = true
    untrack("antivoid")
    track("antivoid", RunService.Heartbeat:Connect(function()
        if not S.AntiVoid.on then return end
        local r = getRoot()
        if r and r.Position.Y < -500 and S.SpawnPos then
            spcall(function() r.CFrame = CFrame.new(S.SpawnPos + Vector3.new(0, 5, 0)) end)
            spcall(function() r.AssemblyLinearVelocity = Vector3.zero end)
        end
    end))
end
local function stopAntiVoid()
    S.AntiVoid.on = false
    untrack("antivoid")
end

-- ═══════════ CLICK TP ═══════════
local function startClickTP()
    S.ClickTP.on = true
    local mouse = LP:GetMouse()
    untrack("clicktp")
    track("clicktp", mouse.Button1Down:Connect(function()
        if not S.ClickTP.on then return end
        local ok2, focus = pcall(function() return UIS:GetFocusedTextBox() end)
        if ok2 and focus then return end
        local target = mouse.Hit
        if target then
            local r = getRoot()
            if r then
                spcall(function() r.CFrame = target + Vector3.new(0, 3, 0) end)
                spcall(function() r.AssemblyLinearVelocity = Vector3.zero end)
                sound(SFX.tp)
            end
        end
    end))
end
local function stopClickTP()
    S.ClickTP.on = false
    untrack("clicktp")
end

-- ═══════════ SPECTATE ═══════════
local function startSpectate(targetPlayer)
    if not targetPlayer or not targetPlayer.Character then return end
    local hum = targetPlayer.Character:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    S.Spectate.on = true; S.Spectate.target = targetPlayer
    local cam = WS.CurrentCamera
    if cam then cam.CameraSubject = hum; cam.CameraType = Enum.CameraType.Custom end
end
local function stopSpectate()
    S.Spectate.on = false; S.Spectate.target = nil
    local cam = WS.CurrentCamera
    local hum = getHum()
    if cam and hum then cam.CameraSubject = hum; cam.CameraType = Enum.CameraType.Custom end
end

-- ═══════════ ANTI-RAGDOLL ═══════════
local function startAntiRagdoll()
    S.AntiRagdoll.on = true
    untrack("ragdoll")
    track("ragdoll", RunService.Heartbeat:Connect(function()
        if not S.AntiRagdoll.on then return end
        local hum = getHum()
        if hum then
            if hum.PlatformStand then spcall(function() hum.PlatformStand = false end) end
            spcall(function()
                local state = hum:GetState()
                if state == Enum.HumanoidStateType.Physics or state == Enum.HumanoidStateType.Ragdoll then
                    hum:ChangeState(Enum.HumanoidStateType.GettingUp)
                end
            end)
        end
    end))
end
local function stopAntiRagdoll()
    S.AntiRagdoll.on = false
    untrack("ragdoll")
end

-- ═══════════ CHAR SCALE ═══════════
local function applyCharScale()
    local ch = LP.Character; if not ch then return end
    local hum = ch:FindFirstChildOfClass("Humanoid"); if not hum then return end
    local s = S.CharScale.val
    spcall(function() hum.BodyHeightScale.Value = s end)
    spcall(function() hum.BodyWidthScale.Value = s end)
    spcall(function() hum.BodyDepthScale.Value = s end)
    spcall(function() hum.HeadScale.Value = s end)
end
local function startCharScale()
    S.CharScale.on = true; applyCharScale()
    untrack("scale")
    track("scale", RunService.Heartbeat:Connect(function()
        if S.CharScale.on then applyCharScale() end
    end))
end
local function stopCharScale()
    S.CharScale.on = false
    untrack("scale")
    S.CharScale.val = 1; applyCharScale()
end

-- ═══════════ TP TO PLAYER / FLING ═══════════
local function tpToPlayer(plr)
    if not plr or not plr.Character then return end
    local theirRoot = plr.Character:FindFirstChild("HumanoidRootPart")
    if not theirRoot then return end
    local r = getRoot(); if not r then return end
    spcall(function()
        r.CFrame = theirRoot.CFrame + Vector3.new(0, 0, 3)
        r.AssemblyLinearVelocity = Vector3.zero
    end)
    sound(SFX.tp)
end
local function flingPlayers()
    local myChar = LP.Character; if not myChar then return end
    local myRoot = myChar:FindFirstChild("HumanoidRootPart"); if not myRoot then return end
    local count = 0
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local theirRoot = plr.Character:FindFirstChild("HumanoidRootPart")
            if theirRoot and (theirRoot.Position - myRoot.Position).Magnitude < 30 then
                spcall(function()
                    theirRoot.AssemblyLinearVelocity = Vector3.new(
                        math.random(-1, 1) * 1500, 1500, math.random(-1, 1) * 1500)
                end)
                count = count + 1
            end
        end
    end
    return count
end

-- ═══════════ INSTANT TP ═══════════
local function tpTo(p)
    if not p or not getRoot() then return false end
    local r = getRoot()
    if not r then return false end
    S.Det.lastTP = tick()
    local t0 = tick()
    S.Prof.tpCount = S.Prof.tpCount + 1
    spcall(function()
        r.CFrame = CFrame.new(p)
        r.AssemblyLinearVelocity = Vector3.zero
        r.AssemblyAngularVelocity = Vector3.zero
    end)
    S.Prof.tpMs = S.Prof.tpMs * 0.9 + (tick() - t0) * 1000 * 0.1
    return true
end

-- ═══════════ SPAWN DETECT ═══════════
local function detectSpawnLoc()
    local sp = WS:FindFirstChildOfClass("SpawnLocation")
    if sp then return sp.Position end
    for _, d in ipairs(WS:GetDescendants()) do
        if d:IsA("SpawnLocation") then return d.Position end
    end
end
local function rememberSpawn()
    local r = getRoot()
    if r then S.SpawnPos = r.Position; saveCfg(); return true end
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
        return true
    end
    return false
end

-- ═══════════ VISUAL FX ═══════════
local gui, tpFlash, tpBurst, diagPanel, diagText

local function screenPulse(col, big)
    spcall(function()
        local startSize = big and 120 or 80
        local endSize = big and 700 or 520
        local ring = mk("Frame", {
            Size = UDim2.new(0, startSize, 0, startSize),
            Position = UDim2.new(0.5, -startSize/2, 0.5, -startSize/2),
            BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 151
        }, gui)
        round(ring, startSize/2)
        local s = stroke(ring, col or C.cyan, big and 6 or 4, 0)
        TweenSvc:Create(ring, TweenInfo.new(big and 0.75 or 0.55, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Size = UDim2.new(0, endSize, 0, endSize),
            Position = UDim2.new(0.5, -endSize/2, 0.5, -endSize/2),
        }):Play()
        if s then TweenSvc:Create(s, TweenInfo.new(big and 0.75 or 0.55), {Transparency = 1}):Play() end
        task.delay(big and 0.85 or 0.65, function() if ring then ring:Destroy() end end)
    end)
end
local function visualGrabBurst()
    spcall(function()
        if not tpBurst then return end
        tpBurst.BackgroundColor3 = C.green
        tpBurst.BackgroundTransparency = 0.25
        TweenSvc:Create(tpBurst, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
            {BackgroundTransparency = 1}):Play()
    end)
    screenPulse(C.green, true)
end

-- ═══════════ FORCE TP SPAWN — INSTANT ═══════════
local function forceTPSpawn(silent, isGrab, channel)
    if not S.SpawnPos then
        if not autoSpawn(silent) then return false end
    end
    local spawnPos = S.SpawnPos + Vector3.new(0, 3, 0)
    S.Det.lastTP = tick()
    local t0 = tick()
    S.Prof.tpCount = S.Prof.tpCount + 1
    local char = LP.Character
    if char then
        spcall(function() char:PivotTo(CFrame.new(spawnPos)) end)
    end
    local r = getRoot()
    if r then
        spcall(function()
            r.CFrame = CFrame.new(spawnPos)
            r.AssemblyLinearVelocity = Vector3.zero
            r.AssemblyAngularVelocity = Vector3.zero
        end)
    end
    S.Prof.tpMs = S.Prof.tpMs * 0.9 + (tick() - t0) * 1000 * 0.1
    S.TPCount = S.TPCount + 1
    S.ScanStats.tpBackCount = S.ScanStats.tpBackCount + 1
    S._lastEventText = ("↩ spawn (%s)"):format(channel or "manual")
    if not silent then
        if isGrab then visualGrabBurst(); sound(SFX.ok)
        else screenPulse(C.cyan, false); sound(SFX.spawn) end
    end
    return true
end

-- ═══════════ CHAR ADDED HOOK ═══════════
track("charAdded", LP.CharacterAdded:Connect(function()
    task.wait(0.6)
    if S.God then startGod() end
    if not S.SpawnPos then autoSpawn() end
    if S.Invisible.on then task.wait(0.3); applyInvisible() end
    if S.CharScale.on then task.wait(0.3); applyCharScale() end
end))
task.delay(1, function()
    if S.God then startGod() end
end)

-- ═══════════ SCAN ENGINE v2 ═══════════
local function scanAllProgressive(onProgress)
    local t0 = tick()
    S.Items = {}
    S.ScanStats.byKind = {egg=0, prompt=0, click=0, tool=0, model=0, part=0, touch=0}
    local r = getRoot()
    if not r then return 0 end
    local myPos = r.Position

    local candidates = {}
    local seen = {}

    spcall(function()
        for _, tag in ipairs(CS:GetTags()) do
            for _, o in ipairs(CS:GetTagged(tag)) do
                if o and o.Parent and not seen[o] then
                    seen[o] = true
                    table.insert(candidates, o)
                end
            end
        end
    end)

    local desc_ok, desc = pcall(function() return WS:GetDescendants() end)
    if desc_ok and desc then
        for _, o in ipairs(desc) do
            if not seen[o] then
                seen[o] = true
                table.insert(candidates, o)
            end
        end
    end

    local total = #candidates
    S.ScanStats.lastScanTotal = total
    local found = 0
    local myChar = LP.Character
    local bp = getBP()
    local skipRoots = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then table.insert(skipRoots, plr.Character) end
    end

    for i = 1, total do
        local o = candidates[i]
        spcall(function()
            if o == WS then return end
            if myChar and o:IsDescendantOf(myChar) then return end
            if bp and o:IsDescendantOf(bp) then return end
            for _, sr0 in ipairs(skipRoots) do
                if o:IsDescendantOf(sr0) then return end
            end
            local kind, action = detectKind(o)
            if not kind then return end
            if kind == "model" and not S.IncludeModels then return end
            if kind == "part" and not S.IncludeParts then return end
            local p = objPos(o)
            if not p then return end
            local d = (p - myPos).Magnitude
            if d > S.ScanRange then return end
            local key = o.Name.."_"..math.floor(p.X).."_"..math.floor(p.Y).."_"..math.floor(p.Z)
            table.insert(S.Items, {obj=o, pos=p, dist=d, name=o.Name, key=key, kind=kind, action=action})
            found = found + 1
            if S.ScanStats.byKind[kind] then
                S.ScanStats.byKind[kind] = S.ScanStats.byKind[kind] + 1
            end
        end)
        if i % 200 == 0 then
            S.ScanStats.lastScanProgress = i
            S.ScanStats.lastScanFound = found
            if onProgress then spcall(onProgress, i, total, found) end
            task.wait()
        end
    end

    table.sort(S.Items, function(a, b) return a.dist > b.dist end)
    S.ScanStats.objects = total
    S.ScanStats.found = found
    S.ScanStats.time = tick() - t0
    S.Prof.scanMs = S.ScanStats.time * 1000
    S.Prof.lastScanAt = tick()
    S.ScanStats.lastScanProgress = total
    S.ScanStats.lastScanFound = found
    if onProgress then spcall(onProgress, total, total, found) end
    return found
end

-- ═══════════ GRAB + VERIFY v2 (with instant TP-to-spawn) ═══════════
local function grabAndVerify(o, holdBarFrame, holdBarFill)
    if not o or not o.Parent then return false, "gone" end
    if not isAlive() then return false, "dead" end

    local now = tick()
    local minGap = jitter(S.Det.PromptCooldown, 0.4)
    if now - S.Det.lastPrompt < minGap then
        task.wait(minGap - (now - S.Det.lastPrompt))
    end
    S.Det.lastPrompt = tick()

    local t0 = tick()
    S.Prof.grabCount = S.Prof.grabCount + 1

    local tpHappened = false
    local function tpBackIfPossible(channel)
        if tpHappened then return end
        if not S.SpawnPos then return end
        tpHappened = true
        spcall(function() forceTPSpawn(false, true, channel or "grab") end)
        S.ScanStats.grabHeld = S.ScanStats.grabHeld + 1
    end

    local prompts = {}
    spcall(function()
        for _, d in ipairs(o:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d.Enabled then table.insert(prompts, d) end
        end
        if o:IsA("BasePart") then
            local p = o:FindFirstChildOfClass("ProximityPrompt")
            if p and p.Enabled and not table.find(prompts, p) then table.insert(prompts, p) end
        end
    end)

    if #prompts > 0 then
        for _, prompt in ipairs(prompts) do
            if not prompt.Parent or not prompt.Enabled then continue end
            local target = prompt.Parent
            if not target:IsA("BasePart") then
                target = o:IsA("BasePart") and o or o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")
            end
            if target and target:IsA("BasePart") then
                local root = getRoot()
                if root then
                    local maxAct = prompt.MaxActivationDistance or 10
                    local yOff = maxAct < 3 and 0.5 or 1.5
                    spcall(function()
                        root.CFrame = CFrame.new(target.Position + Vector3.new(0, yOff, 0))
                        root.AssemblyLinearVelocity = Vector3.zero
                        root.AssemblyAngularVelocity = Vector3.zero
                    end)
                    task.wait(0.08)
                end
            end

            local holdDur = math.clamp(prompt.HoldDuration or 0.5, 0.1, 15)
            S.ScanStats.grabHoldDuration = holdDur
            local activated = false

            if API.fireproximityprompt then
                spcall(function() fireproximityprompt(prompt) end)
                task.wait(0.25)
                if not prompt.Parent or not prompt.Enabled then
                    activated = true
                    tpBackIfPossible("grab-prompt")
                end
            end

            if not activated and prompt.Parent and prompt.Enabled then
                spcall(function() prompt:InputHoldBegin() end)
                if holdBarFrame and holdBarFill then
                    holdBarFrame.Visible = true; holdBarFill.Size = UDim2.new(0, 0, 1, 0)
                end
                local startT = tick()
                local maxWait = holdDur + 0.5
                while tick() - startT < maxWait do
                    if not prompt.Parent or not prompt.Enabled then activated = true; break end
                    local pct = math.min(1, (tick() - startT) / holdDur)
                    if holdBarFill then spcall(function() holdBarFill.Size = UDim2.new(pct, 0, 1, 0) end) end
                    task.wait(0.03)
                end
                spcall(function() prompt:InputHoldEnd() end)
                if holdBarFrame then holdBarFrame.Visible = false end
                task.wait(0.15)
                if activated then
                    tpBackIfPossible("grab-hold")
                    break
                end
            end
        end
        if #prompts > 0 then
            S.Prof.grabMs = S.Prof.grabMs * 0.9 + (tick() - t0) * 1000 * 0.1
            return true, "prompt"
        end
    end

    local clicks = {}
    spcall(function()
        for _, d in ipairs(o:GetDescendants()) do
            if d:IsA("ClickDetector") and d.Enabled ~= false then table.insert(clicks, d) end
        end
    end)
    if #clicks > 0 and API.fireclickdetector then
        for _, cd in ipairs(clicks) do
            spcall(function() fireclickdetector(cd, 10) end)
            task.wait(0.1)
        end
        task.wait(0.3)
        tpBackIfPossible("grab-click")
        return true, "click"
    end

    if API.firetouchinterest then
        local myChar = LP.Character
        if myChar then
            local myPart = myChar:FindFirstChild("HumanoidRootPart") or myChar:FindFirstChildWhichIsA("BasePart")
            if myPart then
                spcall(function() firetouchinterest(o, myPart, 0) end)
                task.wait(0.05)
                spcall(function() firetouchinterest(o, myPart, 1) end)
                task.wait(0.15)
                tpBackIfPossible("grab-touch")
                S.Prof.grabMs = S.Prof.grabMs * 0.9 + (tick() - t0) * 1000 * 0.1
                return true, "touch"
            end
        end
    end

    S.Prof.grabMs = S.Prof.grabMs * 0.9 + (tick() - t0) * 1000 * 0.1
    return false, "no-path"
end

-- ═══════════ STEAL ONE ═══════════
local function stealOne(item, holdBarFrame, holdBarFill)
    if not item or not item.obj or not item.obj.Parent then return false end
    if not getRoot() then return false end
    if not S.SpawnPos then autoSpawn() end
    if not S.SpawnPos then return false end
    S.ScanStats.grabAttempt = S.ScanStats.grabAttempt + 1
    sound(SFX.tp)
    local grabPos = item.pos + Vector3.new(0, 2, 0)
    tpTo(grabPos)
    task.wait(0.05)
    local okG, why = grabAndVerify(item.obj, holdBarFrame, holdBarFill)
    task.wait(0.25)
    local kindInfo = KIND_INFO[item.kind] or KIND_INFO.egg
    if okG then
        S.Total = S.Total + 1
        S.SessionTaken = S.SessionTaken + 1
        if not S.Progress[item.key] then S.Progress[item.key] = true; saveProg() end
        return true, kindInfo
    end
    return false, why
end

-- ═══════════ EVENT: PRESENT SCAN (NEW) ═══════════
local function scanPresents(onProgress)
    local t0 = tick()
    S.Presents = {}
    local r = getRoot()
    if not r then return 0 end
    local myPos = r.Position

    local candidates = {}
    local seen = {}

    spcall(function()
        for _, tag in ipairs(CS:GetTags()) do
            for _, o in ipairs(CS:GetTagged(tag)) do
                if o and o.Parent and not seen[o] then
                    seen[o] = true
                    table.insert(candidates, o)
                end
            end
        end
    end)

    local desc_ok, desc = pcall(function() return WS:GetDescendants() end)
    if desc_ok and desc then
        for _, o in ipairs(desc) do
            if not seen[o] then
                seen[o] = true
                table.insert(candidates, o)
            end
        end
    end

    local total = #candidates
    local found = 0
    local myChar = LP.Character
    local bp = getBP()
    local skipRoots = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then table.insert(skipRoots, plr.Character) end
    end

    for i = 1, total do
        local o = candidates[i]
        spcall(function()
            if o == WS then return end
            if myChar and o:IsDescendantOf(myChar) then return end
            if bp and o:IsDescendantOf(bp) then return end
            for _, sr0 in ipairs(skipRoots) do
                if o:IsDescendantOf(sr0) then return end
            end
            if not isPresentStr(o.Name) then return end
            if not (o:IsA("Model") or o:IsA("BasePart") or o:IsA("Tool")) then return end
            local p = objPos(o)
            if not p then return end
            local d = (p - myPos).Magnitude
            if d > S.ScanRange then return end
            local key = o.Name.."_"..math.floor(p.X).."_"..math.floor(p.Y).."_"..math.floor(p.Z)
            table.insert(S.Presents, {
                obj=o, pos=p, dist=d, name=o.Name, key=key, delivered=false,
            })
            found = found + 1
        end)
        if i % 200 == 0 then
            if onProgress then spcall(onProgress, i, total, found) end
            task.wait()
        end
    end

    table.sort(S.Presents, function(a, b) return a.dist < b.dist end)
    S.PresentScanStats.objects = total
    S.PresentScanStats.found = found
    S.PresentScanStats.time = tick() - t0
    if onProgress then spcall(onProgress, total, total, found) end
    return found
end

-- ═══════════ EVENT: PICKUP PRESENT (NEW) ═══════════
local function pickPresent(presentObj)
    if not presentObj or not presentObj.Parent then return false, "gone" end

    -- Already Tool in Character?
    local myChar = LP.Character
    if presentObj:IsA("Tool") and myChar and presentObj:IsDescendantOf(myChar) then
        return true, "already-held"
    end

    -- 1. ProximityPrompt
    local prompts = {}
    spcall(function()
        for _, d in ipairs(presentObj:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d.Enabled then table.insert(prompts, d) end
        end
    end)
    if #prompts > 0 and API.fireproximityprompt then
        for _, pr in ipairs(prompts) do
            if not pr.Parent or not pr.Enabled then continue end
            spcall(function() fireproximityprompt(pr) end)
            task.wait(0.15)
            if not pr.Parent or not pr.Enabled then return true, "prompt" end
        end
    end

    -- 2. ClickDetector
    local clicks = {}
    spcall(function()
        for _, d in ipairs(presentObj:GetDescendants()) do
            if d:IsA("ClickDetector") and d.Enabled ~= false then table.insert(clicks, d) end
        end
    end)
    if #clicks > 0 and API.fireclickdetector then
        for _, cd in ipairs(clicks) do
            spcall(function() fireclickdetector(cd, 10) end)
            task.wait(0.1)
        end
        task.wait(0.2)
        return true, "click"
    end

    -- 3. Touch
    if API.firetouchinterest then
        if myChar then
            local myPart = myChar:FindFirstChild("HumanoidRootPart") or myChar:FindFirstChildWhichIsA("BasePart")
            if myPart then
                spcall(function() firetouchinterest(presentObj, myPart, 0) end)
                task.wait(0.05)
                spcall(function() firetouchinterest(presentObj, myPart, 1) end)
                task.wait(0.15)
                return true, "touch"
            end
        end
    end

    return false, "no-path"
end

-- ═══════════ EVENT: CHECK HOLDING (NEW) ═══════════
local function isHoldingPresent()
    local ch = LP.Character
    if not ch then return false, nil end
    for _, c in ipairs(ch:GetChildren()) do
        if c:IsA("Tool") and isPresentStr(c.Name) then return true, c end
    end
    return false, nil
end

-- ═══════════ EVENT: FIND TREE (NEW) ═══════════
local function findTreeDeliverPrompt()
    local foundTree, foundPrompts = nil, {}
    local desc_ok, desc = pcall(function() return WS:GetDescendants() end)
    if not desc_ok or not desc then return nil, {} end
    for _, o in ipairs(desc) do
        if isTreeStr(o.Name) and (o:IsA("Model") or o:IsA("BasePart")) then
            local prompts = {}
            spcall(function()
                for _, d in ipairs(o:GetDescendants()) do
                    if d:IsA("ProximityPrompt") and d.Enabled then table.insert(prompts, d) end
                end
            end)
            if #prompts > 0 then
                foundTree = o
                foundPrompts = prompts
                break
            end
        end
    end
    S.Tree.obj = foundTree
    S.Tree.prompts = foundPrompts
    return foundTree, foundPrompts
end

-- ═══════════ EVENT: LOOP (NEW) ═══════════
local eventToggle
local updPresentList

local function stopEventLoop()
    S.Event.running = false
    S.Event.lastMsg = "остановлено"
    if eventToggle and eventToggle.Set then eventToggle.Set(false, false) end
end

local function runEventLoop()
    if S.Event.running then return end
    S.Event.running = true
    S.Event.delivered = 0
    S.Event.attempts = 0
    S.Event.lastMsg = "старт"
    S.Event.total = #S.Presents

    if not S.SpawnPos then autoSpawn() end
    findTreeDeliverPrompt()

    task.spawn(function()
        -- если список пуст — автоскан
        if #S.Presents == 0 then
            S.Event.lastMsg = "скан подарков..."
            scanPresents()
            S.Event.total = #S.Presents
        end

        while S.Event.running do
            -- Найти следующий необработанный подарок
            local nextPresent = nil
            for _, p in ipairs(S.Presents) do
                if not p.delivered and p.obj and p.obj.Parent then
                    nextPresent = p
                    break
                end
            end

            if not nextPresent then
                S.Event.lastMsg = "подарков больше нет"
                break
            end

            S.Event.attempts = S.Event.attempts + 1
            if S.Event.attempts > 200 then
                S.Event.lastMsg = "лимит попыток"
                break
            end

            S.Event.activeItem = nextPresent

            -- 1. TP к подарку
            if not S.SpawnPos then autoSpawn() end
            tpTo(nextPresent.pos + Vector3.new(0, 2, 0))
            task.wait(0.15)

            if not S.Event.running then break end

            -- 2. Взять подарок
            local okPick, why = pickPresent(nextPresent.obj)
            if okPick then
                S.Event.lastMsg = ("взят %s (%s)"):format(nextPresent.name, why)
                sound(SFX.gift)
                task.wait(0.15)

                -- 3. Мгновенный TP на спавн (к ёлке)
                if S.SpawnPos then
                    forceTPSpawn(false, true, "event")
                    task.wait(0.25)
                end

                if not S.Event.running then break end

                -- 4. Сдать на ёлку (если найден prompt)
                local tree, treePrompts = findTreeDeliverPrompt()
                if tree and #treePrompts > 0 then
                    for _, pr in ipairs(treePrompts) do
                        if not pr.Parent or not pr.Enabled then continue end
                        if API.fireproximityprompt then
                            spcall(function() fireproximityprompt(pr) end)
                            task.wait(0.15)
                        end
                    end
                    S.Event.lastMsg = ("сдан %s"):format(nextPresent.name)
                    sound(SFX.ok)
                    screenPulse(C.gold, true)
                else
                    S.Event.lastMsg = ("взят %s, ёлка не найдена"):format(nextPresent.name)
                end

                nextPresent.delivered = true
                S.Event.delivered = S.Event.delivered + 1
                if updPresentList then task.defer(updPresentList) end
            else
                S.Event.lastMsg = ("не взять %s (%s)"):format(nextPresent.name, why)
                nextPresent.delivered = true -- пропустить, чтобы не зацикливаться
                if updPresentList then task.defer(updPresentList) end
            end

            task.wait(0.3)
        end

        S.Event.running = false
        S.Event.activeItem = nil
        if eventToggle and eventToggle.Set then eventToggle.Set(false, false) end
    end)
end

-- ═══════════ UI BUILD ═══════════
gui = Instance.new("ScreenGui")
gui.Name = GUI_NAME
gui.ResetOnSpawn = false
gui.DisplayOrder = 100
gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
gui.Parent = PlayerGui
gui.IgnoreGuiInset = true
_G.__KAISAR_V533._gui = gui

tpFlash = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.cyan, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 150 }, gui)
tpBurst = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.green, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 152 }, gui)

-- ═══════════ DIAG PANEL ═══════════
diagPanel = mk("Frame", {
    Size = UDim2.new(0, 380, 0, 130),
    Position = UDim2.new(1, -390, 1, -140),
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
            spcall(function() diagPanel.Visible = false end)
            continue
        end
        spcall(function() diagPanel.Visible = true end)
        local ch = LP.Character
        local toolsInChar, toolsInBP = 0, 0
        if ch then
            for _, c in ipairs(ch:GetChildren()) do
                if c:IsA("Tool") then toolsInChar = toolsInChar + 1 end
            end
        end
        local bp = getBP()
        if bp then
            for _, c in ipairs(bp:GetChildren()) do
                if c:IsA("Tool") then toolsInBP = toolsInBP + 1 end
            end
        end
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
        if S.Event.running then adminFlags = adminFlags.."EVT " end
        if adminFlags == "" then adminFlags = "—" end
        local evtLine = ""
        if S.Event.running or S.Event.delivered > 0 then
            evtLine = ('\n<font color="#facc15">🎁 %d/%d</font> <font color="#f87171">%s</font>'):format(
                S.Event.delivered, S.Event.total, S.Event.lastMsg ~= "" and S.Event.lastMsg or "—")
        end
        spcall(function()
            diagText.Text = ('TP:#%d ↩#%d | 📍%s | 👤%s\n🖐%d 🎒%d | 📋%d obj | 🎁%d | <font color="#facc15">%s</font>\n<font color="#22d3ee">scan %.1fms · tp %.1fms · grab %.1fms</font><font color="#a0a0b8">%s</font>'):format(
                S.TPCount, S.ScanStats.tpBackCount, spawnTxt, posTxt,
                toolsInChar, toolsInBP, #S.Items, #S.Presents,
                adminFlags,
                S.Prof.scanMs, S.Prof.tpMs, S.Prof.grabMs,
                evtLine
            )
        end)
    end
end)

-- ═══════════ HOLD BAR ═══════════
local holdBarFrame = mk("Frame", {
    Size = UDim2.new(0, 300, 0, 14), Position = UDim2.new(0.5, -150, 1, -80),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 160, Visible = false,
}, gui)
round(holdBarFrame, 7); stroke(holdBarFrame, C.cyan, 2, 0)
local holdBarFill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.cyan,
    BorderSizePixel = 0, ZIndex = 161 }, holdBarFrame)
round(holdBarFill, 7); grad(holdBarFill, C.cyan, C.green, 0)
mk("TextLabel", { Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, -1, -6),
    BackgroundTransparency = 1, Text = "HOLD E", TextColor3 = C.cyan,
    Font = Enum.Font.GothamBlack, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 161 }, holdBarFrame)

-- ═══════════ LOAD OVERLAY ═══════════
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
mk("TextLabel", { Size = UDim2.new(1, -90, 0, 26), Position = UDim2.new(0, 82, 0, 26),
    BackgroundTransparency = 1, Text = "Сканирую...", TextColor3 = C.text,
    Font = Enum.Font.GothamBlack, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)
local loadProgBg = mk("Frame", { Size = UDim2.new(1, -40, 0, 10), Position = UDim2.new(0, 20, 0, 100),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 203 }, loadCard)
round(loadProgBg, 5)
local loadProgFill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.green,
    BorderSizePixel = 0, ZIndex = 204 }, loadProgBg)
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

local function showLoadOverlay(title)
    spcall(function()
        loadOverlay.Visible = true; loadOverlay.BackgroundTransparency = 0.4
        loadProgFill.Size = UDim2.new(0, 0, 1, 0); loadCount.Text = "0 / 0"
        loadFound.Text = "Найдено: 0"; loadKindBreakdown.Text = ""
        -- обновить заголовок если есть TextLabel (кроме иконки)
        for _, ch2 in ipairs(loadCard:GetChildren()) do
            if ch2:IsA("TextLabel") and ch2.TextSize == 18 then
                ch2.Text = title or "Сканирую..."
            end
        end
    end)
end
local function updateLoadProgress(i, total, found, breakdown)
    spcall(function()
        local pct = total > 0 and (i/total) or 0
        loadProgFill.Size = UDim2.new(pct, 0, 1, 0)
        loadCount.Text = ("%d / %d  (%.0f%%)"):format(i, total, pct*100)
        loadFound.Text = ("Найдено: %d"):format(found)
        if breakdown then loadKindBreakdown.Text = breakdown end
    end)
end
local function hideLoadOverlay()
    spcall(function() loadOverlay.Visible = false end)
end

-- ═══════════ MAIN WINDOW ═══════════
local WIN_W, WIN_H = 520, 780
local COLL_W, COLL_H = 280, 54

local winX = S.WinXSaved and S.WinX or 100
local winY = S.WinYSaved and S.WinY or 100
local win = mk("Frame", {
    Size = UDim2.new(0, WIN_W, 0, WIN_H),
    Position = UDim2.new(0, winX, 0, winY),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true, ClipsDescendants = true, ZIndex = 1,
}, gui)
round(win, 16); stroke(win, C.border, 1, 0.2)

local header = mk("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = C.card,
    BorderSizePixel = 0, ZIndex = 2 }, win)
round(header, 16)
local accentBar = mk("Frame", { Size = UDim2.new(1, -4, 0, 3), Position = UDim2.new(0, 2, 0, 0),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 5 }, header)
round(accentBar, 2); gradTri(accentBar, C.accent, C.neon, C.cyan, 0)

local logoF = mk("Frame", { Size = UDim2.new(0, 36, 0, 36), Position = UDim2.new(0, 12, 0, 10),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 3 }, header)
round(logoF, 10); gradTri(logoF, C.accent, C.neon, C.accent2, 135)
mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "K",
    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 20, ZIndex = 4 }, logoF)

mk("TextLabel", { Size = UDim2.new(0, 260, 0, 20), Position = UDim2.new(0, 58, 0, 8),
    BackgroundTransparency = 1, Text = "KAISAR", TextColor3 = C.text,
    Font = Enum.Font.GothamBlack, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)

local verBadge = mk("TextLabel", { Size = UDim2.new(0, 42, 0, 14), Position = UDim2.new(0, 118, 0, 12),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "v53.3", TextColor3 = Color3.new(1,1,1),
    Font = Enum.Font.GothamBold, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, header)
round(verBadge, 4)

local statusL = mk("TextLabel", { Size = UDim2.new(0, 220, 0, 16), Position = UDim2.new(0, 12, 0.5, -8),
    BackgroundTransparency = 1, Text = "idle", TextColor3 = C.cyan,
    Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
    Visible = false, ZIndex = 3 }, header)

local setMinimized
local function mkHeaderBtn(text, x, cb)
    local b = mk("TextButton", { Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(1, x, 0.5, -13),
        BackgroundColor3 = C.card2, BorderSizePixel = 0, Text = text, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = false, Active = true, ZIndex = 4 }, header)
    round(b, 7); stroke(b, C.border, 1)
    b.MouseButton1Click:Connect(function() spcall(cb) end)
    return b
end
local minBtn = mkHeaderBtn("−", -60, function() setMinimized(not S.Minimized) end)
local closeBtn = mkHeaderBtn("✕", -30, function()
    saveCfg(); gui:Destroy()
    disconnectAll()
end)
closeBtn.BackgroundColor3 = C.red

local progBg = mk("Frame", { Size = UDim2.new(1, -20, 0, 4), Position = UDim2.new(0, 10, 0, 52),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 3 }, header)
round(progBg, 2)
local progressBar = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.green,
    BorderSizePixel = 0, ZIndex = 4 }, progBg)
round(progressBar, 2); gradTri(progressBar, C.green, C.cyan, C.accent, 0)

-- ═══════════ TABS (farm, event, admin) ═══════════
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
    for k, f in pairs(tabFrames) do f.Visible = (k == name) end
    for k, b in pairs(tabButtons) do
        spcall(function()
            if k == name then tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.accent, TextColor3 = Color3.new(1,1,1)})
            else tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.card2, TextColor3 = C.text2}) end
        end)
    end
    if name == "event" and updPresentList then task.defer(updPresentList) end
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
local tabEvent = addTab("event", "Ивент", "🎁")   -- NEW
local tabAdmin = addTab("admin", "Админ", "👑")

setMinimized = function(v)
    S.Minimized = v
    if v then
        tween(win, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, COLL_W, 0, COLL_H)})
        contentHost.Visible = false; tabBar.Visible = false
        logoF.Visible = false; verBadge.Visible = false; progBg.Visible = false
        statusL.Visible = true; minBtn.Text = "+"
    else
        tween(win, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, WIN_W, 0, WIN_H)})
        contentHost.Visible = true; tabBar.Visible = true
        logoF.Visible = true; verBadge.Visible = true; progBg.Visible = true
        statusL.Visible = false; minBtn.Text = "−"
    end
end

-- Drag + pos save
do
    local drag, ds, sp = false, nil, nil
    header.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then
            drag = true; ds = i.Position; sp = win.Position
        end
    end)
    UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 and drag then
            drag = false
            S.WinX = win.Position.X.Offset
            S.WinY = win.Position.Y.Offset
            S.WinXSaved = true; S.WinYSaved = true
            saveCfg()
        end
    end)
    UIS.InputChanged:Connect(function(i)
        if drag and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - ds
            win.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
        end
    end)
end

-- ═══════════ UI PRIMITIVES ═══════════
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
    local trackF = mk("Frame", { Size = UDim2.new(0, 42, 0, 22), Position = UDim2.new(1,-52,0.5,-11),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, card)
    round(trackF, 11); local trSt = stroke(trackF, C.border2, 1, 0.4)
    local knob = mk("Frame", { Size = UDim2.new(0, 16, 0, 16), Position = UDim2.new(0, 3, 0.5, -8),
        BackgroundColor3 = C.dim, BorderSizePixel = 0, ZIndex = 5 }, trackF)
    round(knob, 8)
    local click = mk("TextButton", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1,
        Text = "", Active = true, ZIndex = 6 }, card)
    local st = { Value = init or false }
    local function render()
        if st.Value then
            tween(trackF, TweenInfo.new(0.18), {BackgroundColor3 = C.green})
            tween(knob, TweenInfo.new(0.18), {Position = UDim2.new(1,-19,0.5,-8), BackgroundColor3 = Color3.new(1,1,1)})
            spcall(function() tween(trSt, TweenInfo.new(0.18), {Color = C.green}) end)
        else
            tween(trackF, TweenInfo.new(0.18), {BackgroundColor3 = C.bgDeep})
            tween(knob, TweenInfo.new(0.18), {Position = UDim2.new(0,3,0.5,-8), BackgroundColor3 = C.dim})
            spcall(function() tween(trSt, TweenInfo.new(0.18), {Color = C.border2}) end)
        end
    end
    st.Set = function(v, fire)
        st.Value = v and true or false; render()
        if fire ~= false then spcall(cb, st.Value) end
    end
    render(); click.MouseButton1Click:Connect(function() st.Set(not st.Value) end)
    return st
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
    local trackF = mk("Frame", { Size = UDim2.new(1,-28,0,5), Position = UDim2.new(0, 14, 0, 28),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, card)
    round(trackF, 3)
    local fill = mk("Frame", { Size = UDim2.new(0,0,1,0), BackgroundColor3 = C.accent,
        BorderSizePixel = 0, ZIndex = 5 }, trackF)
    round(fill, 3); grad(fill, C.accent, C.cyan, 0)
    local knob = mk("Frame", { Size = UDim2.new(0, 12, 0, 12), Position = UDim2.new(0,-6,0.5,-6),
        BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, ZIndex = 6 }, trackF)
    round(knob, 6)
    local db = mk("TextButton", { Size = UDim2.new(1,20,1,24), Position = UDim2.new(0,-10,0,-9),
        BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 7 }, trackF)
    local st = { Value = def }
    local function fmt(v)
        if decimals == 0 then return tostring(math.floor(v)) end
        return string.format("%."..decimals.."f", v)
    end
    local function setX(x, fire)
        local pct = math.clamp((x - trackF.AbsolutePosition.X) / math.max(trackF.AbsoluteSize.X, 1), 0, 1)
        local val = minv + (maxv - minv) * pct
        st.Value = val; fill.Size = UDim2.new(pct,0,1,0); knob.Position = UDim2.new(pct,-6,0.5,-6)
        vlbl.Text = fmt(val); if fire ~= false then spcall(cb, val) end
    end
    local function setV(v, fire)
        v = math.clamp(v or def, minv, maxv)
        local pct = (v - minv) / (maxv - minv)
        st.Value = v; fill.Size = UDim2.new(pct,0,1,0); knob.Position = UDim2.new(pct,-6,0.5,-6)
        vlbl.Text = fmt(v); if fire ~= false then spcall(cb, v) end
    end
    st.Set = setV; setV(def, false)
    local dg = false
    db.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then dg = true; setX(i.Position.X) end
    end)
    UIS.InputChanged:Connect(function(i)
        if dg and i.UserInputType == Enum.UserInputType.MouseMovement then setX(i.Position.X) end
    end)
    UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then dg = false end
    end)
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
    b.MouseButton1Click:Connect(function() spcall(cb) end)
    return b
end
local function badge(parent, text, color, order, height)
    local l = mk("TextLabel", { Size = UDim2.new(1,0,0,height or 24), BackgroundColor3 = C.bgDeep,
        BorderSizePixel = 0, Text = text, TextColor3 = color or C.cyan,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center,
        LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(l, 7); stroke(l, color or C.cyan, 1, 0.5); pad(l, 4)
    return l
end

-- ═══════════ NOTIFICATIONS ═══════════
local nHost = mk("Frame", { Size = UDim2.new(0, 260, 0, 80), Position = UDim2.new(1, -280, 0, 70),
    BackgroundTransparency = 1, ZIndex = 20 }, gui)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5) }, nHost)

local function notify(text, color)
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

-- ═══════════ LOG ═══════════
local logLbl, logLines = nil, {}
local function log(msg, color)
    table.insert(logLines, 1, {text = tostring(msg), color = color or C.text2})
    if #logLines > 30 then table.remove(logLines) end
    if logLbl then
        spcall(function()
            local arr = {}
            for i = 1, math.min(6, #logLines) do
                local l = logLines[i]
                table.insert(arr, ('<font color="#%s">%s</font>'):format(l.color:ToHex(), l.text))
            end
            logLbl.Text = table.concat(arr, "\n")
        end)
    end
    print("["..PRINT_PREFIX.."] "..tostring(msg))
    if color == C.red or color == C.orange or color == C.gold then
        pcall(function() warn("["..PRINT_PREFIX.."] "..tostring(msg)) end)
    end
end

-- ═══════════ FARM TAB ═══════════
local updItemList, updateStatusBadge, updSpawnBadge
local ord = 1

section(tabFarm, "Спавн", "🏠", ord, C.accent); ord = ord + 1
local spawnBadge = badge(tabFarm, "📍 не задан", C.dim, ord); ord = ord + 1
updSpawnBadge = function()
    if S.SpawnPos then
        spawnBadge.Text = ("📍 %.0f, %.0f, %.0f"):format(S.SpawnPos.X, S.SpawnPos.Y, S.SpawnPos.Z)
        spawnBadge.TextColor3 = C.green
        local s = spawnBadge:FindFirstChildOfClass("UIStroke")
        if s then spcall(function() s.Color = C.green end) end
    else
        spawnBadge.Text = "📍 не задан — нажми Запомнить"; spawnBadge.TextColor3 = C.dim
    end
end
updSpawnBadge()

local spawnRow = mk("Frame", { Size = UDim2.new(1,0,0,34), BackgroundTransparency = 1,
    LayoutOrder = ord, ZIndex = 3 }, tabFarm)
ord = ord + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 5), VerticalAlignment = Enum.VerticalAlignment.Center }, spawnRow)
local function mkSpawnBtn(text, col, cb)
    local b = mk("TextButton", { Size = UDim2.new(1/3, -4, 1, 0), BackgroundColor3 = col,
        BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = text, TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = false, Active = true, ZIndex = 4 }, spawnRow)
    round(b, 7); stroke(b, col, 1, 0.3)
    b.MouseButton1Click:Connect(function() spcall(cb) end)
    return b
end
mkSpawnBtn("📍 Запомнить", C.accent2, function()
    if rememberSpawn() then updSpawnBadge(); notify("Спавн сохранён", C.green) end
end)
mkSpawnBtn("🎯 Найти", C.accent, function()
    if autoSpawn() then updSpawnBadge(); notify("SpawnLocation найден", C.green)
    else notify("SpawnLocation нет", C.gold) end
end)
mkSpawnBtn("↩ На спавн [L]", C.cyan, function()
    if forceTPSpawn(false, false, "manual") then notify("На спавне", C.cyan)
    else notify("Спавн не задан", C.gold) end
end)

section(tabFarm, "Сканер", "🔍", ord, C.neon); ord = ord + 1
toggle(tabFarm, "Показать диагностику", S.Debug, function(on) S.Debug = on; saveCfg() end, ord); ord = ord + 1
slider(tabFarm, "Радиус (студ)", 5000, 1e9, S.ScanRange,
    function(v) S.ScanRange = math.floor(v); saveCfg() end, ord); ord = ord + 1
toggle(tabFarm, "Показать Models", S.IncludeModels,
    function(on) S.IncludeModels = on; saveCfg() end, ord); ord = ord + 1
toggle(tabFarm, "Показать Parts", S.IncludeParts,
    function(on) S.IncludeParts = on; saveCfg() end, ord); ord = ord + 1

local doScan
doScan = function()
    if S.ScanStats.lastScanProgress > 0 and S.ScanStats.lastScanProgress < S.ScanStats.lastScanTotal then
        notify("Скан уже идёт", C.gold); return
    end
    showLoadOverlay("Сканирую...")
    task.spawn(function()
        local n = scanAllProgressive(function(i, total, found)
            local bk = S.ScanStats.byKind
            updateLoadProgress(i, total, found, ("🥚%d 🔘%d 👆%d 🛠%d 👋%d"):format(
                bk.egg or 0, bk.prompt or 0, bk.click or 0, bk.tool or 0, bk.touch or 0))
        end)
        hideLoadOverlay()
        updItemList(); updateStatusBadge()
        local bk = S.ScanStats.byKind
        notify(("Найдено %d: 🥚%d 🔘%d 👆%d 🛠%d 👋%d"):format(
            n, bk.egg, bk.prompt, bk.click, bk.tool, bk.touch), n > 0 and C.green or C.gold)
        log(("scan %dms"):format(math.floor(S.Prof.scanMs)), C.cyan)
    end)
end
button(tabFarm, "🔍  Сканировать всё [F3]", C.accent, doScan, ord); ord = ord + 1
local statusBadge = badge(tabFarm, "Нажми Сканировать", C.dim, ord, 22); ord = ord + 1

updateStatusBadge = function()
    if #S.Items > 0 then
        local bk = S.ScanStats.byKind
        statusBadge.Text = ("Всего %d · 🥚%d 🔘%d 👆%d 🛠%d 👋%d"):format(
            #S.Items, bk.egg, bk.prompt, bk.click, bk.tool, bk.touch)
        statusBadge.TextColor3 = C.green
    else
        statusBadge.Text = "Нажми Сканировать"; statusBadge.TextColor3 = C.dim
    end
end

section(tabFarm, "Список (дальние сверху)", "📋", ord, C.gold); ord = ord + 1

local searchBox = mk("TextBox", { Size = UDim2.new(1,0,0,28), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, Text = "", PlaceholderText = "🔎 поиск по имени...",
    PlaceholderColor3 = C.dim, TextColor3 = C.text, Font = Enum.Font.GothamMedium,
    TextSize = 11, ClearTextOnFocus = false, LayoutOrder = ord, ZIndex = 3 }, tabFarm)
round(searchBox, 7); stroke(searchBox, C.border, 1, 0.5); pad(searchBox, 6)
ord = ord + 1
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    S.ListQuery = searchBox.Text
    if updItemList then updItemList() end
end)

local filterRow = mk("Frame", { Size = UDim2.new(1,0,0,26), BackgroundTransparency = 1,
    LayoutOrder = ord, ZIndex = 3 }, tabFarm)
ord = ord + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center }, filterRow)
local filterChips = {}
local function mkFilterChip(key, label, col)
    local b = mk("TextButton", { Size = UDim2.new(0, 56, 1, 0), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, Text = label, TextColor3 = C.text2,
        Font = Enum.Font.GothamBold, TextSize = 9, AutoButtonColor = false, Active = true, ZIndex = 4 }, filterRow)
    round(b, 6); stroke(b, col, 1, 0.4)
    b.MouseButton1Click:Connect(function()
        S.ListFilter = key
        for k, chip in pairs(filterChips) do
            spcall(function()
                if k == key then
                    chip.BackgroundColor3 = col; chip.TextColor3 = Color3.new(1,1,1)
                else
                    chip.BackgroundColor3 = C.card2; chip.TextColor3 = C.text2
                end
            end)
        end
        saveCfg()
        if updItemList then updItemList() end
    end)
    filterChips[key] = b
    if key == S.ListFilter then
        b.BackgroundColor3 = col; b.TextColor3 = Color3.new(1,1,1)
    end
    return b
end
mkFilterChip("all", "Все", C.accent)
mkFilterChip("egg", "🥚", C.gold)
mkFilterChip("prompt", "🔘", C.cyan)
mkFilterChip("click", "👆", C.neon)
mkFilterChip("tool", "🛠", C.green)
mkFilterChip("touch", "👋", C.orange)

local listScroll = mk("ScrollingFrame", { Size = UDim2.new(1,0,0,220), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.accent, LayoutOrder = ord, ZIndex = 3 }, tabFarm)
round(listScroll, 8); stroke(listScroll, C.border, 1, 0.5); pad(listScroll, 5)
pcall(function() listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, listScroll)
ord = ord + 1

updItemList = function()
    for _, c in ipairs(listScroll:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    local q = (S.ListQuery or ""):lower()
    local filt = S.ListFilter or "all"
    local visible = {}
    for _, it in ipairs(S.Items) do
        local okQ = q == "" or (it.name:lower():find(q, 1, true) ~= nil)
        local okF = filt == "all" or it.kind == filt
        if okQ and okF then table.insert(visible, it) end
    end
    if #visible == 0 then
        local e = mk("Frame", { Size = UDim2.new(1,0,0,40), BackgroundColor3 = C.card2,
            BorderSizePixel = 0, ZIndex = 4 }, listScroll)
        round(e, 6)
        mk("TextLabel", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0,10,0,0),
            BackgroundTransparency = 1, Text = #S.Items == 0 and "Пусто — нажми Сканировать" or "Ничего не найдено",
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, e)
        return
    end
    for i, item in ipairs(visible) do
        local taken = S.Progress[item.key] == true
        local kInfo = KIND_INFO[item.kind] or KIND_INFO.egg
        local row = mk("Frame", { Size = UDim2.new(1,0,0,34), BackgroundColor3 = C.card2,
            BorderSizePixel = 0, ZIndex = 4 }, listScroll)
        round(row, 6); stroke(row, C.border, 1, 0.5)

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
            Font = Enum.Font.GothamBold, TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 }, row)

        local btnTP = mk("TextButton", { Size = UDim2.new(0, 34, 0, 22), Position = UDim2.new(1, -128, 0.5, -11),
            BackgroundColor3 = C.cyan, BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = "📡",
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 12,
            AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
        round(btnTP, 5); stroke(btnTP, C.cyan, 1, 0.3)
        btnTP.MouseButton1Click:Connect(function()
            if not item.obj or not item.obj.Parent then notify("Объект исчез", C.gold); return end
            task.spawn(function()
                sound(SFX.tp)
                if tpTo(item.pos + Vector3.new(0, 2, 0)) then
                    log(("📡 TP → %s"):format(item.name), C.cyan)
                    notify(("TP: %s"):format(item.name), C.cyan)
                else
                    log(("📡 TP fail: %s"):format(item.name), C.red)
                    notify("TP fail", C.red)
                end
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
                local okG, info = stealOne(item, holdBarFrame, holdBarFill)
                if okG then
                    log(("✓ %s → %s (↩ спавн)"):format(info.icon, item.name), C.green)
                    notify(("Взял: %s"):format(item.name), C.green)
                else
                    log(("✗ fail: %s (%s)"):format(item.name, tostring(info)), C.red)
                end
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

-- ═══════════ EVENT TAB (NEW) ═══════════
local evOrd = 1

section(tabEvent, "Подарочный ивент", "🎁", evOrd, C.red); evOrd = evOrd + 1

local eventInfoBadge = badge(tabEvent, "🎁 Подарков не найдено — жми Скан", C.dim, evOrd, 22); evOrd = evOrd + 1

-- Кнопка скан подарков
button(tabEvent, "🔍  Найти все подарки", C.gold, function()
    showLoadOverlay("Ищу подарки...")
    task.spawn(function()
        local n = scanPresents(function(i, total, found)
            updateLoadProgress(i, total, found)
        end)
        hideLoadOverlay()
        if updPresentList then updPresentList() end
        notify(("Найдено подарков: %d"):format(n), n > 0 and C.green or C.gold)
        log(("gift scan: %d"):format(n), n > 0 and C.green or C.gold)
    end)
end, evOrd); evOrd = evOrd + 1

-- Toggle запуска ивента
eventToggle = toggle(tabEvent, "🎄 Таскать подарки на ёлку (авто)", false, function(on)
    if on then
        if not S.SpawnPos then autoSpawn() end
        if not S.SpawnPos then
            notify("Спавн не задан — жми 📍", C.gold)
            eventToggle.Set(false, false); return
        end
        runEventLoop()
    else
        stopEventLoop()
    end
end, evOrd); evOrd = evOrd + 1

-- Прогресс-бар + счётчик
local eventProgressBg = mk("Frame", { Size = UDim2.new(1,0,0,10), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, LayoutOrder = evOrd, ZIndex = 3 }, tabEvent)
round(eventProgressBg, 5); evOrd = evOrd + 1
local eventProgressFill = mk("Frame", { Size = UDim2.new(0,0,1,0), BackgroundColor3 = C.gold,
    BorderSizePixel = 0, ZIndex = 4 }, eventProgressBg)
round(eventProgressFill, 5); gradTri(eventProgressFill, C.gold, C.orange, C.red, 0)

local eventProgressBadge = badge(tabEvent, "🎁 Доставлено: 0 / 0", C.dim, evOrd, 24); evOrd = evOrd + 1

-- Лог ивента
local eventLogLbl = mk("TextLabel", { Size = UDim2.new(1,0,0,60), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, Text = "—", TextColor3 = C.gold, Font = Enum.Font.Code, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, RichText = true, LayoutOrder = evOrd, ZIndex = 3 }, tabEvent)
round(eventLogLbl, 8); stroke(eventLogLbl, C.gold, 1, 0.5); pad(eventLogLbl, 6)
evOrd = evOrd + 1

-- Периодическое обновление прогресс-бара и лога
task.spawn(function()
    while true do
        task.wait(0.25)
        if not eventProgressBadge or not eventProgressBadge.Parent then break end
        local total = S.Event.total
        if total == 0 then total = #S.Presents end
        local delivered = S.Event.delivered
        local pct = total > 0 and (delivered / total) or 0
        spcall(function()
            eventProgressFill.Size = UDim2.new(pct, 0, 1, 0)
            eventProgressBadge.Text = ("🎁 Доставлено: %d / %d"):format(delivered, total)
            eventProgressBadge.TextColor3 = S.Event.running and C.gold or (delivered > 0 and C.green or C.dim)
            eventLogLbl.Text = ("<font color='#facc15'>%s</font>"):format(S.Event.lastMsg ~= "" and S.Event.lastMsg or "—")
        end)
    end
end)

-- Инфо-бейдж про хоткеи
section(tabEvent, "Как работает", "ℹ", evOrd, C.cyan); evOrd = evOrd + 1
badge(tabEvent, "1) Найти все подарки → 2) Включить авто", C.dim, evOrd, 22); evOrd = evOrd + 1
badge(tabEvent, "Цикл: TP к подарку → взять → TP на спавн → сдать на ёлку", C.dim, evOrd, 22); evOrd = evOrd + 1
badge(tabEvent, "Ёлка ищется по имени: tree / ёлка / christmas", C.dim, evOrd, 22); evOrd = evOrd + 1

-- Список подарков
section(tabEvent, "Найденные подарки (ближние сверху)", "📋", evOrd, C.gold); evOrd = evOrd + 1

local presentsScroll = mk("ScrollingFrame", { Size = UDim2.new(1,0,0,260), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.gold, LayoutOrder = evOrd, ZIndex = 3 }, tabEvent)
round(presentsScroll, 8); stroke(presentsScroll, C.border, 1, 0.5); pad(presentsScroll, 5)
pcall(function() presentsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, presentsScroll)
evOrd = evOrd + 1

updPresentList = function()
    for _, c in ipairs(presentsScroll:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    if #S.Presents == 0 then
        local e = mk("Frame", { Size = UDim2.new(1,0,0,60), BackgroundColor3 = C.card2,
            BorderSizePixel = 0, ZIndex = 4 }, presentsScroll)
        round(e, 6)
        mk("TextLabel", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0,10,0,0),
            BackgroundTransparency = 1, Text = "Подарков не найдено — жми 🔍 Найти все подарки",
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, e)
        return
    end
    for i, item in ipairs(S.Presents) do
        local row = mk("Frame", { Size = UDim2.new(1,0,0,42), BackgroundColor3 = C.card2,
            BorderSizePixel = 0, ZIndex = 4 }, presentsScroll)
        round(row, 6)
        stroke(row, item.delivered and C.green or C.red, 1, 0.6)

        local bar = mk("Frame", { Size = UDim2.new(0, 4, 1, -6), Position = UDim2.new(0, 2, 0, 3),
            BackgroundColor3 = item.delivered and C.green or C.red, BorderSizePixel = 0, ZIndex = 5 }, row)
        round(bar, 2); grad(bar, item.delivered and C.green or C.red, C.gold, 90)

        mk("TextLabel", { Size = UDim2.new(0, 22, 1, 0), Position = UDim2.new(0, 8, 0, 0),
            BackgroundTransparency = 1, Text = "#"..i, TextColor3 = C.gold,
            Font = Enum.Font.GothamBold, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5 }, row)

        local iconBg = mk("Frame", { Size = UDim2.new(0, 30, 0, 30), Position = UDim2.new(0, 34, 0.5, -15),
            BackgroundColor3 = item.delivered and C.green or C.red, BackgroundTransparency = 0.75,
            BorderSizePixel = 0, ZIndex = 5 }, row)
        round(iconBg, 8)
        mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1,
            Text = item.delivered and "✓" or "🎁",
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 16,
            TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, iconBg)

        mk("TextLabel", { Size = UDim2.new(1, -220, 0, 16), Position = UDim2.new(0, 70, 0, 3),
            BackgroundTransparency = 1, Text = item.name,
            TextColor3 = item.delivered and C.green or C.text,
            Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)

        local statusTxt = item.delivered and "✓ доставлен" or "○ ожидает"
        if S.Event.activeItem == item and S.Event.running then statusTxt = "▶ в работе" end
        mk("TextLabel", { Size = UDim2.new(1, -220, 0, 12), Position = UDim2.new(0, 70, 0, 20),
            BackgroundTransparency = 1, Text = statusTxt,
            TextColor3 = item.delivered and C.green or (S.Event.activeItem == item and C.gold or C.orange),
            Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)

        mk("TextLabel", { Size = UDim2.new(0, 56, 0, 16), Position = UDim2.new(1, -168, 0, 4),
            BackgroundTransparency = 1, Text = fmtDist(item.dist),
            TextColor3 = item.dist >= 1000 and C.gold or C.cyan,
            Font = Enum.Font.GothamBlack, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 }, row)

        local coordsTxt = ("%.0f, %.0f"):format(item.pos.X, item.pos.Z)
        mk("TextLabel", { Size = UDim2.new(0, 56, 0, 12), Position = UDim2.new(1, -168, 0, 20),
            BackgroundTransparency = 1, Text = coordsTxt,
            TextColor3 = C.dim, Font = Enum.Font.Code, TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 }, row)

        -- Кнопка TP
        local btnTP = mk("TextButton", { Size = UDim2.new(0, 34, 0, 26), Position = UDim2.new(1, -108, 0.5, -13),
            BackgroundColor3 = C.cyan, BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = "📡",
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 13,
            AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
        round(btnTP, 6); stroke(btnTP, C.cyan, 1, 0.3)
        btnTP.MouseButton1Click:Connect(function()
            if not item.obj or not item.obj.Parent then notify("Исчез", C.gold); return end
            task.spawn(function()
                sound(SFX.tp)
                if tpTo(item.pos + Vector3.new(0, 2, 0)) then
                    log(("📡 TP → %s"):format(item.name), C.cyan)
                end
            end)
        end)

        -- Кнопка "Взять и на спавн"
        local btn = mk("TextButton", { Size = UDim2.new(0, 66, 0, 26), Position = UDim2.new(1, -72, 0.5, -13),
            BackgroundColor3 = C.red, BackgroundTransparency = 0.15, BorderSizePixel = 0, Text = "Забрать",
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 10,
            AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
        round(btn, 6); stroke(btn, C.gold, 1, 0.2)
        btn.MouseButton1Click:Connect(function()
            if not item.obj or not item.obj.Parent then notify("Уже взято", C.gold); return end
            task.spawn(function()
                if not S.SpawnPos then autoSpawn() end
                if not S.SpawnPos then notify("Спавн не задан — жми 📍", C.gold); return end
                tpTo(item.pos + Vector3.new(0, 2, 0))
                task.wait(0.15)
                local okP, why = pickPresent(item.obj)
                if okP then
                    sound(SFX.gift)
                    task.wait(0.15)
                    forceTPSpawn(false, true, "manual-gift")
                    task.wait(0.2)
                    local tree, treePrompts = findTreeDeliverPrompt()
                    if tree and #treePrompts > 0 then
                        for _, pr in ipairs(treePrompts) do
                            if pr.Parent and pr.Enabled and API.fireproximityprompt then
                                spcall(function() fireproximityprompt(pr) end)
                                task.wait(0.15)
                            end
                        end
                        log(("✓ %s → ёлка"):format(item.name), C.green)
                        notify(("Сдан: %s"):format(item.name), C.green)
                        screenPulse(C.gold, true)
                        item.delivered = true
                        S.Event.delivered = S.Event.delivered + 1
                    else
                        log(("✓ %s (ёлка не найдена)"):format(item.name), C.gold)
                        notify("Взят, но ёлка не найдена", C.gold)
                    end
                    if updPresentList then updPresentList() end
                else
                    log(("✗ не взять %s (%s)"):format(item.name, why), C.red)
                    notify(("Не взять: %s"):format(item.name), C.red)
                end
            end)
        end)
    end
end
updPresentList()

-- ═══════════ ADMIN TAB ═══════════
local admOrd = 1

section(tabAdmin, "Движение", "⚡", admOrd, C.gold); admOrd = admOrd + 1
local speedSlider, jumpSlider, flyToggle

toggle(tabAdmin, "Speedhack", S.Speed.on, function(on)
    setSpeed(on, (speedSlider and speedSlider.Value) or S.Speed.val); saveCfg()
end, admOrd); admOrd = admOrd + 1
speedSlider = slider(tabAdmin, "WalkSpeed", 16, 1000, S.Speed.val, function(v)
    S.Speed.val = math.floor(v)
    if S.Speed.on then setSpeed(true, S.Speed.val) end
    saveCfg()
end, admOrd); admOrd = admOrd + 1

toggle(tabAdmin, "Jumphack", S.Jump.on, function(on)
    setJump(on, (jumpSlider and jumpSlider.Value) or S.Jump.val); saveCfg()
end, admOrd); admOrd = admOrd + 1
jumpSlider = slider(tabAdmin, "JumpPower", 50, 1000, S.Jump.val, function(v)
    S.Jump.val = math.floor(v)
    if S.Jump.on then setJump(true, S.Jump.val) end
    saveCfg()
end, admOrd); admOrd = admOrd + 1

flyToggle = toggle(tabAdmin, "Fly mode [F6]", S.Fly.on, function(on)
    S.Fly.on = on; saveCfg()
    if on then startFly() else stopFly() end
    log(on and "🕊 Fly ON" or "🕊 Fly OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1
slider(tabAdmin, "Fly speed (studs/s)", 10, 500, S.Fly.speed, function(v)
    S.Fly.speed = math.floor(v); saveCfg()
end, admOrd); admOrd = admOrd + 1
badge(tabAdmin, "WASD · Space↑ · Shift↓ · F6 toggle", C.dim, admOrd, 22); admOrd = admOrd + 1

section(tabAdmin, "Здоровье", "❤", admOrd, C.red); admOrd = admOrd + 1
toggle(tabAdmin, "Godmode", S.God, function(on)
    S.God = on; saveCfg()
    if on then startGod() else stopGod() end
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Стелс", "👻", admOrd, C.cyan); admOrd = admOrd + 1
local noclipToggle = toggle(tabAdmin, "Noclip [F2] — сквозь стены", S.Noclip.on, function(on)
    if on then startNoclip() else stopNoclip() end
    log(on and "Noclip ON" or "Noclip OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1
local invisToggle = toggle(tabAdmin, "Invisible [F7] — невидимка", S.Invisible.on, function(on)
    if on then startInvisible() else stopInvisible() end
    log(on and "Invisible ON" or "Invisible OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1
toggle(tabAdmin, "Anti-Void — не падать в пустоту", S.AntiVoid.on, function(on)
    if on then startAntiVoid() else stopAntiVoid() end
    log(on and "Anti-Void ON" or "Anti-Void OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1
toggle(tabAdmin, "Anti-Ragdoll — не падать", S.AntiRagdoll.on, function(on)
    if on then startAntiRagdoll() else stopAntiRagdoll() end
    log(on and "Anti-Ragdoll ON" or "Anti-Ragdoll OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Освещение", "💡", admOrd, C.gold); admOrd = admOrd + 1
local fbToggle = toggle(tabAdmin, "Fullbright [F10]", S.Fullbright.on, function(on)
    if on then startFullbright() else stopFullbright() end
    log(on and "Fullbright ON" or "Fullbright OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Камера", "🎥", admOrd, C.accent); admOrd = admOrd + 1
local fcToggle = toggle(tabAdmin, "Freecam [F11] — WASD/Space/Shift", S.Freecam.on, function(on)
    if on then startFreecam() else stopFreecam() end
    log(on and "Freecam ON" or "Freecam OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1
toggle(tabAdmin, "Click TP — клик = телепорт", S.ClickTP.on, function(on)
    if on then startClickTP() else stopClickTP() end
    log(on and "Click TP ON" or "Click TP OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Игроки", "👥", admOrd, C.neon); admOrd = admOrd + 1
local espPlayersToggle = toggle(tabAdmin, "ESP Players [F8] — подсветка игроков", S.ESPPlayers.on, function(on)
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
        local e = mk("Frame", { Size = UDim2.new(1,0,0,26), BackgroundColor3 = C.card2,
            BorderSizePixel = 0, ZIndex = 4 }, playersScroll)
        round(e, 5)
        mk("TextLabel", { Size = UDim2.new(1,-12,1,0), Position = UDim2.new(0,8,0,0),
            BackgroundTransparency = 1, Text = "других игроков нет",
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, e)
        return
    end
    for _, plr in ipairs(list) do
        local row = mk("Frame", { Size = UDim2.new(1,0,0,26), BackgroundColor3 = C.card2,
            BorderSizePixel = 0, ZIndex = 4 }, playersScroll)
        round(row, 5)
        mk("TextLabel", { Size = UDim2.new(1,-160,0,14), Position = UDim2.new(0,8,0,2),
            BackgroundTransparency = 1, Text = plr.DisplayName or plr.Name,
            TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)
        local distTxt = "?"
        if plr.Character then
            local pr = plr.Character:FindFirstChild("HumanoidRootPart")
            local mr = getRoot()
            if pr and mr then distTxt = ("%.0fm"):format((pr.Position - mr.Position).Magnitude) end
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
        tpB.MouseButton1Click:Connect(function() spcall(function() tpToPlayer(plr) end) end)
        local specB = mk("TextButton", { Size = UDim2.new(0,58,0,20), Position = UDim2.new(1,-64,0.5,-10),
            BackgroundColor3 = C.accent, BackgroundTransparency = 0.8, BorderSizePixel = 0, Text = "Spec",
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9,
            AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
        round(specB, 4); stroke(specB, C.accent, 1, 0.3)
        specB.MouseButton1Click:Connect(function()
            spcall(function()
                if S.Spectate.target == plr then stopSpectate(); notify("Spectate off", C.gold)
                else startSpectate(plr); notify("Spectate → "..plr.DisplayName, C.cyan) end
            end)
        end)
    end
end
refreshPlayerList()
task.spawn(function()
    while true do
        task.wait(3)
        if gui and gui.Parent then spcall(refreshPlayerList) else break end
    end
end)

button(tabAdmin, "🔄 Fling игроков рядом (радиус 30)", C.orange, function()
    local n = flingPlayers()
    log(("fling %d игроков"):format(n), n > 0 and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Персонаж", "🧍", admOrd, C.green); admOrd = admOrd + 1
slider(tabAdmin, "Размер персонажа (0.5 - 5)", 0.5, 5, S.CharScale.val, function(v)
    S.CharScale.val = v
    if S.CharScale.on then applyCharScale() end
end, admOrd, 2); admOrd = admOrd + 1
toggle(tabAdmin, "Активный Scale", S.CharScale.on, function(on)
    if on then startCharScale() else stopCharScale() end
    log(on and "CharScale ON" or "CharScale OFF", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Утилиты", "🛡", admOrd, C.accent); admOrd = admOrd + 1
toggle(tabAdmin, "AFK-мод", S.AFK, function(on)
    S.AFK = on; saveCfg()
    if on then
        if S.afkThread then pcall(task.cancel, S.afkThread) end
        S.afkThread = task.spawn(function()
            while S.AFK do
                spcall(function()
                    local vu = game:GetService("VirtualUser")
                    vu:CaptureController(); vu:ClickButton2(Vector2.new())
                end)
                spcall(function() local h = getHum(); if h then h.Jump = true end end)
                task.wait(200)
            end
        end)
        _G.__KAISAR_V533._afkThread = S.afkThread
    else
        if S.afkThread then pcall(task.cancel, S.afkThread); S.afkThread = nil end
        _G.__KAISAR_V533._afkThread = nil
    end
end, admOrd); admOrd = admOrd + 1

button(tabAdmin, "🧹 Сброс прогресса", C.red, function()
    S.Progress = {}; saveProg(); updItemList(); updateStatusBadge(); notify("Прогресс сброшен", C.red)
end, admOrd); admOrd = admOrd + 1
badge(tabAdmin, ("Executor: "..executorName()):sub(1, 40), C.dim, admOrd, 22); admOrd = admOrd + 1

section(tabAdmin, "Хоткеи", "⌨", admOrd, C.dim); admOrd = admOrd + 1
badge(tabAdmin, "F2 Noclip · F6 Fly · F7 Invis · F8 ESP · F10 FB · F11 Freecam", C.dim, admOrd, 22); admOrd = admOrd + 1
badge(tabAdmin, "F1 Min · F3 Scan · F4 Farm · F5 Admin · F9 Event · L Spawn", C.dim, admOrd, 22); admOrd = admOrd + 1

-- ═══════════ HOTKEYS ═══════════
track("hotkeys", UIS.InputBegan:Connect(function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode.F1 then spcall(function() setMinimized(not S.Minimized) end) end
    if i.KeyCode == Enum.KeyCode.F2 then spcall(function()
        if S.Noclip.on then stopNoclip(); if noclipToggle then noclipToggle.Set(false, false) end
        else startNoclip(); if noclipToggle then noclipToggle.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F3 then spcall(doScan) end
    if i.KeyCode == Enum.KeyCode.F4 then spcall(function() switchTab("farm") end) end
    if i.KeyCode == Enum.KeyCode.F5 then spcall(function() switchTab("admin") end) end
    if i.KeyCode == Enum.KeyCode.F6 then spcall(function()
        S.Fly.on = not S.Fly.on; saveCfg()
        if S.Fly.on then startFly() else stopFly() end
        if flyToggle and flyToggle.Set then flyToggle.Set(S.Fly.on, false) end
    end) end
    if i.KeyCode == Enum.KeyCode.F7 then spcall(function()
        if S.Invisible.on then stopInvisible(); if invisToggle then invisToggle.Set(false, false) end
        else startInvisible(); if invisToggle then invisToggle.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F8 then spcall(function()
        if S.ESPPlayers.on then stopPlayerESP(); if espPlayersToggle then espPlayersToggle.Set(false, false) end
        else startPlayerESP(); if espPlayersToggle then espPlayersToggle.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F9 then spcall(function() switchTab("event") end) end
    if i.KeyCode == Enum.KeyCode.F10 then spcall(function()
        if S.Fullbright.on then stopFullbright(); if fbToggle then fbToggle.Set(false, false) end
        else startFullbright(); if fbToggle then fbToggle.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F11 then spcall(function()
        if S.Freecam.on then stopFreecam(); if fcToggle then fcToggle.Set(false, false) end
        else startFreecam(); if fcToggle then fcToggle.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.L then spcall(function()
        if not S.SpawnPos then autoSpawn() end
        if not S.SpawnPos then notify("Спавн не задан — жми 📍", C.gold); return end
        if forceTPSpawn(false, false, "L-key") then log("⌨ L → спавн", C.cyan) end
    end) end
end))

-- ═══════════ BOOT RESTORE + AUTO-SPAWN ═══════════
task.delay(0.3, function()
    if not S.SpawnPos then
        if autoSpawn(true) then
            spcall(updSpawnBadge)
            log("📍 Спавн авто-определён при запуске", C.green)
        else
            log("📍 Спавн не найден — жми Запомнить или L", C.gold)
        end
    else
        spcall(updSpawnBadge)
    end
    if S.Speed.on then setSpeed(true, S.Speed.val) end
    if S.Jump.on then setJump(true, S.Jump.val) end
    if S.Fly.on then startFly() end
    if S.God then startGod() end
end)

-- ═══════════ OPEN ANIMATION ═══════════
win.Size = UDim2.new(0, 0, 0, 0)
tween(win, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
    {Size = UDim2.new(0, WIN_W, 0, WIN_H)})

log("Kaisar v53.3 готов — подарочный ивент + авто-TP на спавн", C.cyan)
log(("executor: %s · writefile: %s · prompt: %s · touch: %s"):format(
    executorName(), tostring(API.writefile), tostring(API.fireproximityprompt), tostring(API.firetouchinterest)),
    C.dim)
log("F9 → вкладка Ивент · Скан подарков → авто-цикл: TP → взять → TP спавн → ёлка", C.green)
log("Подарки: present / gift / подарок / box / santa / christmas / xmas", C.gold)

end)  -- end of main pcall

if not ok then
    warn("["..PRINT_PREFIX.."] v53.3 boot err: "..tostring(err))
end
