-- Luau, Roblox executor, client-side (SOLARA-friendly)
-- Kaisar Lite v57.0
-- NEW: Russian UI
-- NEW: HACK tab — scan RemoteEvents/Functions + Value objects, classify, fire/local-write
-- CHANGED: full list without cap (yield every 20)
-- KEPT: everything else from v56.0

-- ═══════════ RE-INJECT GUARD ═══════════
if _G.__KAISAR_V570 then
    local prev = _G.__KAISAR_V570
    for _, c in pairs(prev._conns or {}) do
        pcall(function() c:Disconnect() end)
    end
    if prev._gui then pcall(function() prev._gui:Destroy() end) end
    if prev._afkThread then pcall(function() task.cancel(prev._afkThread) end) end
    if prev._autoFarmThread then pcall(function() task.cancel(prev._autoFarmThread) end) end
    if prev._hackThread then pcall(function() task.cancel(prev._hackThread) end) end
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
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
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
    ScanRunning = false,
    ScanComplete = false,
    Speed={on=false, val=100}, Jump={on=false, val=300},
    God=false, AFK=true, afkThread=nil,
    Fly={on=false, speed=50},
    Noclip={on=false}, Invisible={on=false}, Fullbright={on=false, saved=nil},
    ESPPlayers={on=false, highlights={}, drawings={}},
    ItemESP={on=false, highlights={}, billboards={}, drawings={}},
    Freecam={on=false, savedType=nil, savedCF=nil, pos=nil, rot=nil},
    AntiVoid={on=false}, ClickTP={on=false}, Spectate={on=false, target=nil},
    AntiRagdoll={on=false}, CharScale={on=false, val=1},
    DeepScan=false,
    SpawnPos=nil,
    Items={}, ScanRange=5e8,
    ListQuery="", ListFilter="all", ListSort="dist_desc",
    ListLocation="all",
    Total=0, SessionTaken=0, TPCount=0,
    Progress={},
    Det={MinTPInterval=0.05, lastTP=0, PromptCooldown=0.05, lastPrompt=0},
    ScanStats={objects=0, found=0, time=0, tpAttempt=0, tpSuccess=0, tpFail=0,
        grabAttempt=0, grabDestroyed=0, grabHeld=0, grabHoldDuration=0,
        tpBackCount=0, lastScanProgress=0, lastScanTotal=0, lastScanFound=0,
        byKind={fruit=0, egg=0, prompt=0, click=0, tool=0, touch=0, npc=0, location=0},
        locations=0},
    Prof={scanMs=0, tpMs=0, grabMs=0, tpCount=0, grabCount=0, lastScanAt=0},
    _conns={},
    _lastEventText="",
    Minimized=false, CompactUI=false, ActiveTab="farm",
    WinX=0, WinY=0, WinXSaved=false, WinYSaved=false,
    Debug=true,
    AutoFarm={on=false, mode="all", delay=0.15, thread=nil},
    Hack={items={}, scanning=false, lastScanAt=0, scanCount=0, thread=nil, autoFiring=false},
}

_G.__KAISAR_V570 = { _conns = S._conns, _gui = nil, _afkThread = nil, _autoFarmThread = nil, _hackThread = nil }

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
if not PlayerGui then warn(PRINT_PREFIX..": no PlayerGui"); return end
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
    Drawing = (type(Drawing) == "table" and type(Drawing.new) == "function"),
}
local function executorName()
    if API.identifyexecutor then
        local ok2, n = pcall(identifyexecutor)
        return ok2 and tostring(n) or "unknown"
    end
    return "unknown"
end

-- ═══════════ COLORS — slate + cyan ═══════════
local C = {
    bg=Color3.fromRGB(13,16,22), bgDeep=Color3.fromRGB(7,9,13), card=Color3.fromRGB(22,27,36),
    card2=Color3.fromRGB(30,37,50), hover=Color3.fromRGB(44,54,70),
    accent=Color3.fromRGB(56,189,248), accent2=Color3.fromRGB(14,165,233), neon=Color3.fromRGB(103,232,249),
    cyan=Color3.fromRGB(125,211,252), green=Color3.fromRGB(52,211,153), red=Color3.fromRGB(248,113,113),
    gold=Color3.fromRGB(251,191,36), orange=Color3.fromRGB(251,146,60),
    text=Color3.fromRGB(226,232,240), text2=Color3.fromRGB(148,163,184),
    dim=Color3.fromRGB(100,116,139), border=Color3.fromRGB(45,55,72), border2=Color3.fromRGB(58,72,94),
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
    if d >= 1000 then return ("%.1fкм"):format(d/1000) end
    return ("%.0fм"):format(d)
end
local function fmtNum(n)
    if n >= 1e9 then return ("%.1fB"):format(n/1e9) end
    if n >= 1e6 then return ("%.1fM"):format(n/1e6) end
    if n >= 1e3 then return ("%.1fK"):format(n/1e3) end
    return tostring(n)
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
local SFX = { ok=12221967, fail=4612375236, tp=6895079853, spawn=9118823103 }

-- ═══════════ CUSTOM LOWERCASE ═══════════
local function customLower(s)
    if type(s) ~= "string" then return "" end
    local r = string.lower(s)
    r = r:gsub("А","а"):gsub("Б","б"):gsub("В","в"):gsub("Г","г"):gsub("Д","д")
    r = r:gsub("Е","е"):gsub("Ё","ё"):gsub("Ж","ж"):gsub("З","з"):gsub("И","и")
    r = r:gsub("Й","й"):gsub("К","к"):gsub("Л","л"):gsub("М","м"):gsub("Н","н")
    r = r:gsub("О","о"):gsub("П","п"):gsub("Р","р"):gsub("С","с"):gsub("Т","т")
    r = r:gsub("У","у"):gsub("Ф","ф"):gsub("Х","х"):gsub("Ц","ц"):gsub("Ч","ч")
    r = r:gsub("Ш","ш"):gsub("Щ","щ"):gsub("Ъ","ъ"):gsub("Ы","ы"):gsub("Ь","ь")
    r = r:gsub("Э","э"):gsub("Ю","ю"):gsub("Я","я")
    return r
end

-- ═══════════ CONFIG ═══════════
local CFG = "kaisar_v570.json"
local PROG = "kaisar_v570_progress.json"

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
        ScanRange=S.ScanRange, DeepScan=S.DeepScan, ItemESP=S.ItemESP.on,
        SpawnPos=S.SpawnPos and {X=S.SpawnPos.X, Y=S.SpawnPos.Y, Z=S.SpawnPos.Z} or nil,
        CompactUI=S.CompactUI, Debug=S.Debug,
        WinX=S.WinXSaved and S.WinX or nil, WinY=S.WinYSaved and S.WinY or nil,
        ListFilter=S.ListFilter, ListSort=S.ListSort,
        AutoFarm={on=S.AutoFarm.on, mode=S.AutoFarm.mode, delay=S.AutoFarm.delay},
    })
end
local function cfgApply(c)
    if type(c) ~= "table" then return end
    if type(c.Speed)=="table" then S.Speed.on=c.Speed.on==true; S.Speed.val=tonumber(c.Speed.val) or S.Speed.val end
    if type(c.Jump)=="table" then S.Jump.on=c.Jump.on==true; S.Jump.val=tonumber(c.Jump.val) or S.Jump.val end
    if type(c.Fly)=="table" then S.Fly.on=c.Fly.on==true; S.Fly.speed=tonumber(c.Fly.speed) or S.Fly.speed end
    S.God = c.God == true; S.AFK = c.AFK ~= false
    S.Debug = c.Debug ~= false
    S.DeepScan = c.DeepScan == true
    S.ItemESP.on = c.ItemESP == true
    local sr2 = tonumber(c.ScanRange); if not sr2 or sr2 < 1000 then sr2 = 5e8 end
    S.ScanRange = sr2
    if c.SpawnPos then pcall(function() S.SpawnPos = Vector3.new(c.SpawnPos.X, c.SpawnPos.Y, c.SpawnPos.Z) end) end
    S.CompactUI = c.CompactUI == true
    if type(c.WinX) == "number" and type(c.WinY) == "number" then
        S.WinX = c.WinX; S.WinY = c.WinY; S.WinXSaved = true; S.WinYSaved = true
    end
    if c.ListFilter and c.ListFilter ~= "" then S.ListFilter = c.ListFilter end
    if c.ListSort and c.ListSort ~= "" then S.ListSort = c.ListSort end
    if type(c.AutoFarm) == "table" then
        S.AutoFarm.on = c.AutoFarm.on == true
        S.AutoFarm.mode = c.AutoFarm.mode or "all"
        S.AutoFarm.delay = tonumber(c.AutoFarm.delay) or 0.15
    end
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

-- ═══════════ KIND DETECT ═══════════
local KIND_INFO = {
    fruit={icon="🍎", color=Color3.fromRGB(251,191,36), name="Фрукты"},
    egg={icon="🥚", color=Color3.fromRGB(253,224,71), name="Яйца"},
    prompt={icon="🔘", color=Color3.fromRGB(56,189,248), name="Промпты"},
    click={icon="👆", color=Color3.fromRGB(125,211,252), name="Клики"},
    tool={icon="🛠", color=Color3.fromRGB(52,211,153), name="Инструменты"},
    touch={icon="👋", color=Color3.fromRGB(251,146,60), name="Касания"},
    npc={icon="👤", color=Color3.fromRGB(248,113,113), name="НПС"},
    location={icon="📍", color=Color3.fromRGB(14,165,233), name="Локации"},
}
local PICKABLE_KINDS = {fruit=true, egg=true, prompt=true, click=true, tool=true, touch=true}

local KEYWORDS = {
    collectibles = {"coin","gem","crystal","orb","pickup","collect","loot","token",
        "shard","fragment","star","cash","money","gold","silver","ring","pearl",
        "chest","drop","reward","item","xp","exp","soul","core","essence","rune",
        "badge","trophy","collectible","egg","seed","fruit"},
    weapons = {"sword","gun","knife","blade","rifle","pistol","shotgun","bow",
        "axe","hammer","weapon","dagger","spear","staff","wand","launcher",
        "cannon","musket","sniper","smg","ak","m4","glock","uzi","revolver",
        "crossbow","flamethrower","grenade","bomb","explosive","saber","katana"},
    health = {"health","medkit","heal","hp","potion","aid","bandage","regen",
        "medipack","firstaid","kit","life","cure","antidote","food","drink",
        "flask","elixir","berry","mushroom","meat","bread"},
    locations = {"spawn","checkpoint","waypoint","gate","door","portal","region",
        "zone","area","base","flag","point","node","objective","marker",
        "platform","lobby","teleport","exit","entrance","hub","warp",
        "shop","npc","vendor","boss","arena","safe","vault","tower"},
}

local function matchKeywords(name, kws)
    if type(name) ~= "string" then return false end
    local low = string.lower(name)
    for _, kw in ipairs(kws) do
        if string.find(low, kw, 1, true) then return true end
    end
    return false
end
local function isEggStr(name)
    if type(name) ~= "string" then return false end
    return string.find(string.lower(name), "egg", 1, true) ~= nil
end
local function isFruitStr(name)
    if type(name) ~= "string" then return false end
    return string.find(string.lower(name), "fruit", 1, true) ~= nil
end
local function isFruitObject(o)
    if isFruitStr(o.Name) then return true end
    local cur = o.Parent
    local depth = 0
    while cur and cur ~= WS and depth < 3 do
        if isFruitStr(cur.Name) then return true end
        cur = cur.Parent
        depth = depth + 1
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
        if o:IsA("Tool") then
            if isFruitObject(o) then return "fruit", "Fruit tool" end
            return "tool", "Tool"
        end
        if (o:IsA("Model") or o:IsA("BasePart")) and isFruitObject(o) then
            return "fruit", "Fruit"
        end
        if isEggStr(o.Name) then return "egg", "egg name" end
        if S.DeepScan then
            if matchKeywords(o.Name, KEYWORDS.collectibles) then return "fruit", "collectible" end
            if matchKeywords(o.Name, KEYWORDS.weapons) then return "tool", "weapon" end
            if matchKeywords(o.Name, KEYWORDS.health) then return "touch", "health" end
        end
        if not (o:IsA("Model") or o:IsA("BasePart")) then return nil end
        local prompt = o:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt then
            if prompt.Enabled or S.DeepScan then
                return "prompt", (prompt.ActionText or "?")
            end
        end
        local click = o:FindFirstChildWhichIsA("ClickDetector", true)
        if click then
            if click.Enabled ~= false or S.DeepScan then
                return "click", "Click"
            end
        end
        if o:IsA("BasePart") then
            if o:FindFirstChildWhichIsA("TouchTransmitter", true) or o:FindFirstChildWhichIsA("TouchInterest", true) then
                return "touch", "Touch"
            end
        end
        if o:IsA("Model") and o:FindFirstChildOfClass("Humanoid") then
            local isPlayer = false
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr.Character == o then isPlayer = true; break end
            end
            if not isPlayer then return "npc", "NPC" end
        end
        if S.DeepScan and matchKeywords(o.Name, KEYWORDS.locations) then
            return "location", o.Name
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

-- ═══════════ FULL LOCATION PATH ═══════════
local locationCache = setmetatable({}, {__mode = "k"})
local function getLocation(o)
    local cached = locationCache[o]
    if cached then return cached end
    local parts = {}
    local cur = o.Parent
    local depth = 0
    while cur and cur ~= WS and cur ~= game and depth < 5 do
        if cur:IsA("Folder") or cur:IsA("Model") or cur:IsA("Configuration") then
            local nm = cur.Name
            if #nm > 0 and not nm:match("^%d+$") and not nm:match("^%-?%d+$") then
                table.insert(parts, 1, nm)
            end
        end
        cur = cur.Parent
        depth = depth + 1
    end
    local result
    if #parts > 0 then
        result = table.concat(parts, " / ")
    else
        local p = objPos(o)
        if p then
            local cx = math.floor(p.X / 500) * 500
            local cz = math.floor(p.Z / 500) * 500
            result = ("Зона %d,%d"):format(cx/500, cz/500)
        else
            result = "Неизвестно"
        end
    end
    locationCache[o] = result
    return result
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

-- ═══════════ NOCLIP / INVIS / FULLBRIGHT ═══════════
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
    for _, d in pairs(S.ESPPlayers.drawings) do
        if type(d) == "table" then
            for _, obj in pairs(d) do
                if obj and obj.Remove then pcall(function() obj:Remove() end) end
            end
        end
    end
    S.ESPPlayers.drawings = {}
    for _, hl in pairs(S.ESPPlayers.highlights) do
        if hl and hl.Parent then spcall(function() hl:Destroy() end) end
    end
    S.ESPPlayers.highlights = {}
    if not S.ESPPlayers.on then return end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            if API.Drawing then
                local d = {}
                d.box = Drawing.new("Square"); d.box.Thickness = 2; d.box.Color = C.red
                d.box.Filled = false; d.box.Visible = false
                d.name = Drawing.new("Text"); d.name.Size = 14; d.name.Center = true
                d.name.Outline = true; d.name.Color = C.gold; d.name.Visible = false
                d.healthBar = Drawing.new("Square"); d.healthBar.Thickness = 1
                d.healthBar.Color = C.green; d.healthBar.Filled = true; d.healthBar.Visible = false
                S.ESPPlayers.drawings[plr] = d
            else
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
end
local function startPlayerESP()
    S.ESPPlayers.on = true
    refreshPlayerESP()
    if API.Drawing then
        untrack("espDrawLoop")
        track("espDrawLoop", RunService.RenderStepped:Connect(function()
            if not S.ESPPlayers.on then return end
            local cam = WS.CurrentCamera; if not cam then return end
            for plr, d in pairs(S.ESPPlayers.drawings) do
                if plr.Character then
                    local head = plr.Character:FindFirstChild("Head")
                    local root = plr.Character:FindFirstChild("HumanoidRootPart")
                    if head and root then
                        local headPos, onScreen = cam:WorldToViewportPoint(head.Position)
                        local rootPos = cam:WorldToViewportPoint(root.Position)
                        if onScreen and rootPos then
                            local height = math.abs(rootPos.Y - headPos.Y) * 1.5
                            local width = height * 0.6
                            d.box.Size = Vector2.new(width, height)
                            d.box.Position = Vector2.new(headPos.X - width/2, headPos.Y - height*0.3)
                            d.box.Visible = true
                            d.name.Text = plr.Name
                            d.name.Position = Vector2.new(headPos.X, headPos.Y - 20)
                            d.name.Visible = true
                            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                            if hum then
                                local healthPct = hum.Health / math.max(hum.MaxHealth, 1)
                                d.healthBar.Size = Vector2.new(3, height * healthPct)
                                d.healthBar.Position = Vector2.new(headPos.X - width/2 - 6, headPos.Y + height*0.7 - height*healthPct)
                                d.healthBar.Color = healthPct > 0.5 and C.green or (healthPct > 0.25 and C.gold or C.red)
                                d.healthBar.Visible = true
                            end
                        else
                            d.box.Visible = false; d.name.Visible = false; d.healthBar.Visible = false
                        end
                    end
                else
                    d.box.Visible = false; d.name.Visible = false; d.healthBar.Visible = false
                end
            end
        end))
    end
end
local function stopPlayerESP()
    S.ESPPlayers.on = false
    untrack("espDrawLoop")
    refreshPlayerESP()
end
track("espPlayerAdded", Players.PlayerAdded:Connect(function()
    if S.ESPPlayers.on then task.defer(refreshPlayerESP) end
end))
track("espPlayerRemoving", Players.PlayerRemoving:Connect(function()
    if S.ESPPlayers.on then task.defer(refreshPlayerESP) end
end))

local ESP_MAX_ITEMS = 150
local refreshItemESP
local function startItemESP() S.ItemESP.on = true; if refreshItemESP then refreshItemESP() end end
local function stopItemESP() S.ItemESP.on = false; if refreshItemESP then refreshItemESP() end end

-- ═══════════ FREECAM / ANTIVOID / CLICKTP / SPECTATE / ANTIRAGDOLL / CHARSCALE ═══════════
local function startFreecam()
    local cam = WS.CurrentCamera; if not cam then return end
    S.Freecam.on = true; S.Freecam.savedType = cam.CameraType
    S.Freecam.savedCF = cam.CFrame
    S.Freecam.pos = cam.CFrame.Position; S.Freecam.rot = cam.CFrame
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
local function stopAntiVoid() S.AntiVoid.on = false; untrack("antivoid") end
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
local function stopClickTP() S.ClickTP.on = false; untrack("clicktp") end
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
local function stopAntiRagdoll() S.AntiRagdoll.on = false; untrack("ragdoll") end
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

-- ═══════════ TP / SPAWN ═══════════
local function tpTo(p)
    if not p or not getRoot() then return false end
    local r = getRoot(); if not r then return false end
    S.Det.lastTP = tick()
    local t0 = tick(); S.Prof.tpCount = S.Prof.tpCount + 1
    spcall(function()
        r.CFrame = CFrame.new(p)
        r.AssemblyLinearVelocity = Vector3.zero
        r.AssemblyAngularVelocity = Vector3.zero
    end)
    S.Prof.tpMs = S.Prof.tpMs * 0.9 + (tick() - t0) * 1000 * 0.1
    return true
end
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
    if not p then local r = getRoot(); if r then p = r.Position end end
    if p then S.SpawnPos = p; saveCfg(); return true end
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

local function forceTPSpawn(silent, isGrab, channel)
    if not S.SpawnPos then if not autoSpawn(silent) then return false end end
    local spawnPos = S.SpawnPos + Vector3.new(0, 3, 0)
    S.Det.lastTP = tick()
    local t0 = tick(); S.Prof.tpCount = S.Prof.tpCount + 1
    local char = LP.Character
    if char then spcall(function() char:PivotTo(CFrame.new(spawnPos)) end) end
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
    S._lastEventText = ("↩ спавн (%s)"):format(channel or "вручную")
    if not silent then
        if isGrab then visualGrabBurst(); sound(SFX.ok)
        else screenPulse(C.cyan, false); sound(SFX.spawn) end
    end
    return true
end

track("charAdded", LP.CharacterAdded:Connect(function()
    task.wait(0.6)
    if S.God then startGod() end
    if not S.SpawnPos then autoSpawn() end
    if S.Invisible.on then task.wait(0.3); applyInvisible() end
    if S.CharScale.on then task.wait(0.3); applyCharScale() end
end))
task.delay(1, function() if S.God then startGod() end end)

-- ═══════════ SCAN ENGINE ═══════════
local function scanAllProgressive(onProgress)
    local t0 = tick()
    S.Items = {}
    S.ScanStats.byKind = {fruit=0, egg=0, prompt=0, click=0, tool=0, touch=0, npc=0, location=0}
    local r = getRoot()
    if not r then return 0 end
    local myPos = r.Position

    local candidates, seen = {}, {}
    spcall(function()
        for _, tag in ipairs(CS:GetTags()) do
            for _, o in ipairs(CS:GetTagged(tag)) do
                if o and o.Parent and not seen[o] then
                    seen[o] = true; table.insert(candidates, o)
                end
            end
        end
    end)

    local desc_ok, desc = pcall(function() return WS:GetDescendants() end)
    if desc_ok and desc then
        for i, o in ipairs(desc) do
            if not seen[o] then seen[o] = true; table.insert(candidates, o) end
            if i % 200 == 0 then task.wait() end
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

    local locationSet = {}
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
            if not PICKABLE_KINDS[kind] and kind ~= "npc" and kind ~= "location" then return end
            local p = objPos(o)
            if not p then return end
            local d = (p - myPos).Magnitude
            if d > S.ScanRange then return end
            local loc = getLocation(o)
            local key = o.Name.."_"..math.floor(p.X).."_"..math.floor(p.Y).."_"..math.floor(p.Z)
            table.insert(S.Items, {
                obj=o, pos=p, dist=d, name=o.Name, key=key,
                kind=kind, action=action, location=loc,
            })
            found = found + 1
            if S.ScanStats.byKind[kind] then
                S.ScanStats.byKind[kind] = S.ScanStats.byKind[kind] + 1
            end
            locationSet[loc] = true
        end)
        if i % 200 == 0 then
            S.ScanStats.lastScanProgress = i
            S.ScanStats.lastScanFound = found
            if onProgress then spcall(onProgress, i, total, found) end
            task.wait()
        end
    end

    local locCount = 0
    for _ in pairs(locationSet) do locCount = locCount + 1 end
    S.ScanStats.locations = locCount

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

-- ═══════════ GRAB + VERIFY ═══════════
local function grabAndVerify(o, holdBarFrame, holdBarFill)
    if not o or not o.Parent then return false, "пропал" end
    if not isAlive() then return false, "мёртв" end

    local now = tick()
    local minGap = jitter(S.Det.PromptCooldown, 0.4)
    if now - S.Det.lastPrompt < minGap then
        task.wait(minGap - (now - S.Det.lastPrompt))
    end
    S.Det.lastPrompt = tick()

    local t0 = tick(); S.Prof.grabCount = S.Prof.grabCount + 1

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
                if activated then tpBackIfPossible("grab-hold"); break end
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
    return false, "нет пути"
end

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
    local kindInfo = KIND_INFO[item.kind] or KIND_INFO.prompt
    if okG then
        S.Total = S.Total + 1
        S.SessionTaken = S.SessionTaken + 1
        if not S.Progress[item.key] then S.Progress[item.key] = true; saveProg() end
        return true, kindInfo
    end
    return false, why
end

-- ═══════════ AUTOFARM ═══════════
local function autoFarmLoop()
    while S.AutoFarm.on do
        local target = nil
        for _, item in ipairs(S.Items) do
            if item.obj and item.obj.Parent and not S.Progress[item.key] then
                if S.AutoFarm.mode == "all" then target = item; break
                elseif S.AutoFarm.mode == item.kind then target = item; break end
            end
        end
        if not target then
            scanAllProgressive(nil)
            task.wait(1)
            continue
        end
        local okG = stealOne(target, nil, nil)
        if okG then
            sound(SFX.ok)
            S._lastEventText = ("Автофарм: %s"):format(target.name)
        else
            S._lastEventText = ("Автофарм провал: %s"):format(target.name)
        end
        task.wait(S.AutoFarm.delay)
    end
end
local function startAutoFarm()
    if S.AutoFarm.thread then return end
    S.AutoFarm.on = true
    S.AutoFarm.thread = task.spawn(function()
        autoFarmLoop()
        S.AutoFarm.thread = nil
    end)
    _G.__KAISAR_V570._autoFarmThread = S.AutoFarm.thread
end
local function stopAutoFarm()
    S.AutoFarm.on = false
    if S.AutoFarm.thread then
        pcall(function() task.cancel(S.AutoFarm.thread) end)
        S.AutoFarm.thread = nil
    end
end

-- ═══════════ HACK ENGINE — SCAN + CLASSIFY + FIRE ═══════════
local HACK_CATEGORIES = {
    coins = {label="Монеты", icon="💰", color=Color3.fromRGB(251,191,36),
        words={"coin","money","cash","gold","dollar","gem","diamond","crystal","ruby",
               "emerald","sapphire","ticket","token","currency","buck","bucks","$"}},
    strength = {label="Сила", icon="💪", color=Color3.fromRGB(248,113,113),
        words={"strength","power","force","might","attack","damage","dmg","punch",
               "hit","combat","muscle","rage","fury"}},
    speed = {label="Скорость", icon="⚡", color=Color3.fromRGB(125,211,252),
        words={"speed","velocity","walk","sprint","haste","swift","run","dash"}},
    health = {label="Здоровье", icon="❤", color=Color3.fromRGB(52,211,153),
        words={"health","hp","life","vitality","regen","heal","maxhealth"}},
    xp = {label="Опыт", icon="⭐", color=Color3.fromRGB(103,232,249),
        words={"xp","exp","experience","level","lvl","rank","prestige"}},
    items = {label="Предметы", icon="🎁", color=Color3.fromRGB(168,85,247),
        words={"item","inventory","backpack","tool","weapon","sword","gun","reward"}},
    misc = {label="Прочее", icon="🔧", color=Color3.fromRGB(100,116,139),
        words={"give","add","reward","bonus","free","hack","cheat","admin","vip",
               "premium","grant","award","gift","spawn","drop","unlock","purchase","buy"}},
}

local function classifyHackName(name)
    if type(name) ~= "string" then return "misc" end
    local low = string.lower(name)
    for cat, info in pairs(HACK_CATEGORIES) do
        for _, w in ipairs(info.words) do
            if string.find(low, w, 1, true) then return cat end
        end
    end
    return "misc"
end

local HACKABLE_CLASSES = {
    RemoteEvent=true, RemoteFunction=true,
    IntValue=true, NumberValue=true, StringValue=true, BoolValue=true,
}

local function scanForHackables(onProgress)
    local found = {}
    local seen = {}
    local t0 = tick()

    local function add(o, src)
        if seen[o] then return end
        local ok2, cls = pcall(function() return o.ClassName end)
        if not ok2 or not cls or not HACKABLE_CLASSES[cls] then return end
        seen[o] = true
        local cat = classifyHackName(o.Name)
        local okp, path = pcall(function() return o:GetFullName() end)
        if not okp then path = o.Name end
        table.insert(found, {
            obj=o, type=cls, name=o.Name, path=path, cat=cat, source=src or "?",
        })
    end

    local containers = {
        {ReplicatedStorage, "ReplicatedStorage"},
        {ReplicatedFirst, "ReplicatedFirst"},
        {WS, "Workspace"},
        {LP, "Player"},
        {LP.Character, "Character"},
        {LP:FindFirstChildOfClass("Backpack"), "Backpack"},
        {LP:FindFirstChild("PlayerGui"), "PlayerGui"},
    }

    local scanned = 0
    for _, pair in ipairs(containers) do
        local c, cname = pair[1], pair[2]
        if c then
            local ok2, desc = pcall(function() return c:GetDescendants() end)
            if ok2 and desc then
                for i, d in ipairs(desc) do
                    add(d, cname)
                    scanned = scanned + 1
                    if i % 300 == 0 then
                        if onProgress then spcall(onProgress, scanned, cname) end
                        task.wait()
                    end
                end
            end
        end
    end

    table.sort(found, function(a, b)
        local order = {coins=1, strength=2, speed=3, health=4, xp=5, items=6, misc=7}
        local oa = order[a.cat] or 99
        local ob = order[b.cat] or 99
        if oa ~= ob then return oa < ob end
        return a.name < b.name
    end)

    return found, scanned, tick() - t0
end

local function fireHackItem(item, value)
    if not item or not item.obj or not item.obj.Parent then return false, "пропал" end
    local ok2, res = pcall(function()
        if item.type == "RemoteEvent" then
            item.obj:FireServer(value)
            return "выстрел"
        elseif item.type == "RemoteFunction" then
            local r = item.obj:InvokeServer(value)
            return "вызов → "..tostring(r)
        end
        return nil
    end)
    if not ok2 then return false, tostring(res) end
    if res == nil then return false, "не Remote" end
    return true, res
end

local function localWriteHack(item, value)
    if not item or not item.obj or not item.obj.Parent then return false, "пропал" end
    local ok2, err2 = pcall(function()
        if item.type == "IntValue" or item.type == "NumberValue" then
            item.obj.Value = tonumber(value) or 0
        elseif item.type == "StringValue" then
            item.obj.Value = tostring(value)
        elseif item.type == "BoolValue" then
            item.obj.Value = true
        end
    end)
    if not ok2 then return false, tostring(err2) end
    return true, ("записано: "..tostring(value))
end

-- ═══════════ UI BUILD ═══════════
gui = Instance.new("ScreenGui")
gui.Name = GUI_NAME
gui.ResetOnSpawn = false
gui.DisplayOrder = 100
gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
gui.Parent = PlayerGui
gui.IgnoreGuiInset = true
_G.__KAISAR_V570._gui = gui

tpFlash = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.cyan, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 150 }, gui)
tpBurst = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.green, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 152 }, gui)

-- ═══════════ ITEM ESP ═══════════
local function getAdornee(item)
    local o = item.obj
    if not o or not o.Parent then return nil end
    if o:IsA("BasePart") then return o end
    if o:IsA("Model") then return o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart") end
    if o:IsA("Tool") then return o:FindFirstChild("Handle") or o:FindFirstChildWhichIsA("BasePart") end
    return nil
end

refreshItemESP = function()
    for _, hl in pairs(S.ItemESP.highlights) do
        if hl and hl.Parent then pcall(function() hl:Destroy() end) end
    end
    S.ItemESP.highlights = {}
    for _, bb in pairs(S.ItemESP.billboards) do
        if bb and bb.Parent then pcall(function() bb:Destroy() end) end
    end
    S.ItemESP.billboards = {}
    for _, d in pairs(S.ItemESP.drawings or {}) do
        if type(d) == "table" then
            for _, obj in pairs(d) do
                if obj and obj.Remove then pcall(function() obj:Remove() end) end
            end
        end
    end
    S.ItemESP.drawings = {}

    if not S.ItemESP.on then return end

    local candidates = {}
    for _, item in ipairs(S.Items) do
        if item.obj and item.obj.Parent then table.insert(candidates, item) end
    end
    table.sort(candidates, function(a, b) return a.dist < b.dist end)

    local created = 0
    for i, item in ipairs(candidates) do
        if created >= ESP_MAX_ITEMS then break end
        local kInfo = KIND_INFO[item.kind] or KIND_INFO.prompt
        local taken = S.Progress[item.key] == true

        local hl = Instance.new("Highlight")
        hl.FillColor = taken and C.green or kInfo.color
        hl.OutlineColor = C.gold
        hl.FillTransparency = 0.55; hl.OutlineTransparency = 0
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Adornee = item.obj
        local parented = false
        pcall(function() hl.Parent = game:GetService("CoreGui"); parented = true end)
        if not parented then pcall(function() hl.Parent = PlayerGui end) end
        S.ItemESP.highlights[item.key] = hl

        local adornee = getAdornee(item)
        if adornee and adornee:IsA("BasePart") then
            local bg = Instance.new("BillboardGui")
            bg.Adornee = adornee
            bg.Size = UDim2.new(0, 130, 0, 46)
            bg.AlwaysOnTop = true
            bg.StudsOffset = Vector3.new(0, 3.5, 0)
            bg.MaxDistance = 500
            bg.LightInfluence = 0

            local nameLbl = Instance.new("TextLabel")
            nameLbl.Size = UDim2.new(1, 0, 0.42, 0); nameLbl.Position = UDim2.new(0, 0, 0, 0)
            nameLbl.BackgroundTransparency = 1
            nameLbl.Text = item.name
            nameLbl.TextColor3 = taken and C.green or kInfo.color
            nameLbl.TextStrokeTransparency = 0
            nameLbl.TextStrokeColor3 = Color3.fromRGB(0,0,0)
            nameLbl.Font = Enum.Font.GothamBold; nameLbl.TextSize = 10
            nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
            nameLbl.Parent = bg

            local locLbl = Instance.new("TextLabel")
            locLbl.Size = UDim2.new(1, 0, 0.3, 0); locLbl.Position = UDim2.new(0, 0, 0.42, 0)
            locLbl.BackgroundTransparency = 1
            locLbl.Text = item.location or "?"
            locLbl.TextColor3 = C.text2
            locLbl.TextStrokeTransparency = 0
            locLbl.TextStrokeColor3 = Color3.fromRGB(0,0,0)
            locLbl.Font = Enum.Font.GothamMedium; locLbl.TextSize = 8
            locLbl.TextTruncate = Enum.TextTruncate.AtEnd
            locLbl.Parent = bg

            local distLbl = Instance.new("TextLabel")
            distLbl.Size = UDim2.new(1, 0, 0.28, 0); distLbl.Position = UDim2.new(0, 0, 0.72, 0)
            distLbl.BackgroundTransparency = 1
            distLbl.Text = fmtDist(item.dist)
            distLbl.TextColor3 = C.cyan
            distLbl.TextStrokeTransparency = 0
            distLbl.TextStrokeColor3 = Color3.fromRGB(0,0,0)
            distLbl.Font = Enum.Font.GothamBold; distLbl.TextSize = 9
            distLbl.Parent = bg

            bg.Parent = gui
            S.ItemESP.billboards[item.key] = bg
        end

        created = created + 1
        if i % 15 == 0 then task.wait() end
    end
end

-- ═══════════ DIAG PANEL ═══════════
diagPanel = mk("Frame", {
    Size = UDim2.new(0, 440, 0, 170),
    Position = UDim2.new(1, -450, 1, -180),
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
        task.wait(0.25)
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
        local spawnTxt = S.SpawnPos and ("%.0f,%.0f"):format(S.SpawnPos.X, S.SpawnPos.Z) or "НЕТ"
        local posTxt = "?"
        local r = getRoot()
        if r then posTxt = ("%.0f,%.0f"):format(r.Position.X, r.Position.Z) end
        local flags = ""
        if S.Noclip.on then flags = flags.."NC " end
        if S.Invisible.on then flags = flags.."INV " end
        if S.Fullbright.on then flags = flags.."FB " end
        if S.Freecam.on then flags = flags.."FC " end
        if S.Fly.on then flags = flags.."FLY " end
        if S.ESPPlayers.on then flags = flags.."ESP " end
        if S.ItemESP.on then flags = flags.."IESP " end
        if S.DeepScan then flags = flags.."DEEP " end
        if S.AutoFarm.on then flags = flags.."AF " end
        if S.ScanRunning then flags = flags.."СКАН " end
        if S.Hack.scanning then flags = flags.."ХАК " end
        if flags == "" then flags = "—" end
        local bk = S.ScanStats.byKind
        local scanState = S.ScanRunning and "идёт" or (S.ScanComplete and "готово" or "ожидание")
        spcall(function()
            diagText.Text = ('ТП:#%d ↩#%d | 📍%s | 👤%s\n🖐%d 🎒%d | 📋%d | 🗺️%d | <font color="#fbbf24">%s</font>\n<font color="#38bdf8">🍎%d 🥚%d 🔘%d 👆%d 🛠%d 👋%d 👤%d 📍%d</font>\n<font color="#94a3b8">скан %s · %.1fмс · тп %.1fмс · грэб %.1fмс · хак %d</font>\n<font color="#94a3b8">%s</font>'):format(
                S.TPCount, S.ScanStats.tpBackCount, spawnTxt, posTxt,
                toolsInChar, toolsInBP, #S.Items, S.ScanStats.locations, flags,
                bk.fruit or 0, bk.egg or 0, bk.prompt or 0, bk.click or 0,
                bk.tool or 0, bk.touch or 0, bk.npc or 0, bk.location or 0,
                scanState, S.Prof.scanMs, S.Prof.tpMs, S.Prof.grabMs, #S.Hack.items,
                S._lastEventText ~= "" and S._lastEventText or "—"
            )
        end)
    end
end)

-- ═══════════ HOLD BAR / LOAD OVERLAY ═══════════
local holdBarFrame = mk("Frame", {
    Size = UDim2.new(0, 300, 0, 14), Position = UDim2.new(0.5, -150, 1, -80),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 160, Visible = false,
}, gui)
round(holdBarFrame, 7); stroke(holdBarFrame, C.cyan, 2, 0)
local holdBarFill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.cyan,
    BorderSizePixel = 0, ZIndex = 161 }, holdBarFrame)
round(holdBarFill, 7); grad(holdBarFill, C.cyan, C.green, 0)
mk("TextLabel", { Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, -1, -6),
    BackgroundTransparency = 1, Text = "УДЕРЖИВАЙ E", TextColor3 = C.cyan,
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
mk("TextLabel", { Size = UDim2.new(1, -90, 0, 26), Position = UDim2.new(0, 82, 0, 26),
    BackgroundTransparency = 1, Text = "Сканирование...", TextColor3 = C.text,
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

local function showLoadOverlay()
    spcall(function()
        loadOverlay.Visible = true; loadOverlay.BackgroundTransparency = 0.4
        loadProgFill.Size = UDim2.new(0, 0, 1, 0); loadCount.Text = "0 / 0"
        loadFound.Text = "Найдено: 0"; loadKindBreakdown.Text = ""
    end)
end
local function updateLoadProgress(i, total, found)
    spcall(function()
        local pct = total > 0 and (i/total) or 0
        loadProgFill.Size = UDim2.new(pct, 0, 1, 0)
        loadCount.Text = ("%d / %d  (%.0f%%)"):format(i, total, pct*100)
        loadFound.Text = ("Найдено: %d"):format(found)
        local bk = S.ScanStats.byKind
        loadKindBreakdown.Text = ("🍎%d 🥚%d 🔘%d 👆%d 🛠%d 👋%d 👤%d 📍%d"):format(
            bk.fruit or 0, bk.egg or 0, bk.prompt or 0, bk.click or 0,
            bk.tool or 0, bk.touch or 0, bk.npc or 0, bk.location or 0)
    end)
end
local function hideLoadOverlay()
    spcall(function() loadOverlay.Visible = false end)
end

-- ═══════════ MAIN WINDOW ═══════════
local WIN_W, WIN_H = 560, 820
local COLL_W, COLL_H = 280, 54

local winX = S.WinXSaved and S.WinX or 100
local winY = S.WinYSaved and S.WinY or 100
local win = mk("Frame", {
    Size = UDim2.new(0, WIN_W, 0, WIN_H),
    Position = UDim2.new(0, winX, 0, winY),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true, ClipsDescendants = true, ZIndex = 1,
}, gui)
round(win, 14); stroke(win, C.border, 1, 0.25)

local header = mk("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = C.card,
    BorderSizePixel = 0, ZIndex = 2 }, win)
round(header, 14)
local accentBar = mk("Frame", { Size = UDim2.new(1, -4, 0, 3), Position = UDim2.new(0, 2, 0, 0),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 5 }, header)
round(accentBar, 2); gradTri(accentBar, C.accent, C.neon, C.accent2, 0)

local logoF = mk("Frame", { Size = UDim2.new(0, 36, 0, 36), Position = UDim2.new(0, 12, 0, 10),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 3 }, header)
round(logoF, 10); gradTri(logoF, C.accent, C.neon, C.accent2, 135)
mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "K",
    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 20, ZIndex = 4 }, logoF)

mk("TextLabel", { Size = UDim2.new(0, 260, 0, 20), Position = UDim2.new(0, 58, 0, 8),
    BackgroundTransparency = 1, Text = "KAISAR", TextColor3 = C.text,
    Font = Enum.Font.GothamBlack, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)

local verBadge = mk("TextLabel", { Size = UDim2.new(0, 42, 0, 14), Position = UDim2.new(0, 118, 0, 12),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "v57.0", TextColor3 = Color3.new(1,1,1),
    Font = Enum.Font.GothamBold, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, header)
round(verBadge, 4)

local statusL = mk("TextLabel", { Size = UDim2.new(0, 220, 0, 16), Position = UDim2.new(0, 12, 0.5, -8),
    BackgroundTransparency = 1, Text = "ожидание", TextColor3 = C.cyan,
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
    stopAutoFarm()
end)
closeBtn.BackgroundColor3 = C.red

local progBg = mk("Frame", { Size = UDim2.new(1, -20, 0, 4), Position = UDim2.new(0, 10, 0, 52),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 3 }, header)
round(progBg, 2)
local progressBar = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.green,
    BorderSizePixel = 0, ZIndex = 4 }, progBg)
round(progressBar, 2); gradTri(progressBar, C.green, C.cyan, C.accent, 0)

-- ═══════════ TABS ═══════════
local TAB_COUNT = 4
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

local closeLocationDropdown

local function switchTab(name)
    S.ActiveTab = name
    for k, f in pairs(tabFrames) do f.Visible = (k == name) end
    for k, b in pairs(tabButtons) do
        spcall(function()
            if k == name then tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.accent, TextColor3 = Color3.new(1,1,1)})
            else tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.card2, TextColor3 = C.text2}) end
        end)
    end
    if closeLocationDropdown then spcall(closeLocationDropdown) end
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
local tabAuto = addTab("auto", "Автофарм", "🤖")
local tabHack = addTab("hack", "HACK", "💀")

setMinimized = function(v)
    S.Minimized = v
    if v then
        tween(win, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, COLL_W, 0, COLL_H)})
        contentHost.Visible = false; tabBar.Visible = false
        logoF.Visible = false; verBadge.Visible = false; progBg.Visible = false
        statusL.Visible = true; minBtn.Text = "+"
        if closeLocationDropdown then spcall(closeLocationDropdown) end
    else
        tween(win, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, WIN_W, 0, WIN_H)})
        contentHost.Visible = true; tabBar.Visible = true
        logoF.Visible = true; verBadge.Visible = true; progBg.Visible = true
        statusL.Visible = false; minBtn.Text = "−"
    end
end

-- Drag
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
            if closeLocationDropdown then spcall(closeLocationDropdown) end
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
local nHost = mk("Frame", { Size = UDim2.new(0, 280, 0, 80), Position = UDim2.new(1, -300, 0, 70),
    BackgroundTransparency = 1, ZIndex = 20 }, gui)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5) }, nHost)

local function notify(text, color)
    local c = mk("Frame", { Size = UDim2.new(1,0,0,32), Position = UDim2.new(1,320,0,0),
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
            tween(c, TweenInfo.new(0.25), {Position = UDim2.new(1,320,0,0), BackgroundTransparency = 1})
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

-- ═══════════ FARM TAB (RU) ═══════════
local updItemList, updateStatusBadge, updSpawnBadge
local rebuildLocationList, updateLocationTrigger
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
    else notify("SpawnLocation не найден", C.gold) end
end)
mkSpawnBtn("↩ К спавну [L]", C.cyan, function()
    if forceTPSpawn(false, false, "вручную") then notify("На спавне", C.cyan)
    else notify("Спавн не задан", C.gold) end
end)

section(tabFarm, "Сканер", "🔍", ord, C.neon); ord = ord + 1
toggle(tabFarm, "Показать диагностику", S.Debug, function(on) S.Debug = on; saveCfg() end, ord); ord = ord + 1
slider(tabFarm, "Радиус (студы)", 5000, 1e9, S.ScanRange,
    function(v) S.ScanRange = math.floor(v); saveCfg() end, ord); ord = ord + 1
local deepScanToggle = toggle(tabFarm, "Глубокий скан — ключи, НПС, локации", S.DeepScan, function(on)
    S.DeepScan = on; saveCfg()
    log(on and "Глубокий скан ВКЛ — полная классификация" or "Глубокий скан ВЫКЛ", on and C.green or C.gold)
end, ord); ord = ord + 1
local itemEspToggle = toggle(tabFarm, "🎯 ESP найденных (Highlight + Billboard)", S.ItemESP.on, function(on)
    if on then startItemESP() else stopItemESP() end
    saveCfg()
    log(on and "Item ESP ВКЛ" or "Item ESP ВЫКЛ", on and C.green or C.gold)
end, ord); ord = ord + 1

local doScan
doScan = function()
    if S.ScanRunning then
        notify("Скан уже идёт", C.gold); return
    end
    S.ScanRunning = true
    S.ScanComplete = false
    showLoadOverlay()
    task.spawn(function()
        local ok2, n = pcall(scanAllProgressive, function(i, total, found)
            updateLoadProgress(i, total, found)
        end)
        if not ok2 then
            warn(PRINT_PREFIX.." ошибка скана: "..tostring(n))
            n = 0
        end
        hideLoadOverlay()
        S.ScanRunning = false
        S.ScanComplete = true

        task.spawn(function()
            spcall(updItemList)
            spcall(updateStatusBadge)
            if rebuildLocationList then spcall(rebuildLocationList) end
            if updateLocationTrigger then spcall(updateLocationTrigger) end
            if S.ItemESP.on then spcall(refreshItemESP) end
        end)

        local bk = S.ScanStats.byKind
        notify(("Найдено %d в %d локациях: 🍎%d 🥚%d 🔘%d 👆%d 🛠%d 👋%d 👤%d 📍%d"):format(
            n, S.ScanStats.locations, bk.fruit, bk.egg, bk.prompt, bk.click,
            bk.tool, bk.touch, bk.npc, bk.location),
            n > 0 and C.green or C.gold)
        log(("скан %dмс · %d объектов · %d локаций"):format(math.floor(S.Prof.scanMs), n, S.ScanStats.locations), C.cyan)
    end)
end
button(tabFarm, "🔍  Сканировать всё [F3]", C.accent, doScan, ord); ord = ord + 1
local statusBadge = badge(tabFarm, "Нажми Скан", C.dim, ord, 22); ord = ord + 1

updateStatusBadge = function()
    if #S.Items > 0 then
        local bk = S.ScanStats.byKind
        statusBadge.Text = ("%d объектов · %d лок · 🍎%d 🥚%d 🔘%d 👆%d 🛠%d 👋%d 👤%d 📍%d"):format(
            #S.Items, S.ScanStats.locations, bk.fruit, bk.egg, bk.prompt, bk.click,
            bk.tool, bk.touch, bk.npc, bk.location)
        statusBadge.TextColor3 = C.green
    else
        statusBadge.Text = "Нажми Скан"; statusBadge.TextColor3 = C.dim
    end
end

section(tabFarm, "Поиск, фильтр, сортировка", "📋", ord, C.gold); ord = ord + 1

local searchBox = mk("TextBox", { Size = UDim2.new(1,0,0,28), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, Text = "", PlaceholderText = "🔎 фрукт / яйцо / промпт / локация / взято / не взято / нпс...",
    PlaceholderColor3 = C.dim, TextColor3 = C.text, Font = Enum.Font.GothamMedium,
    TextSize = 11, ClearTextOnFocus = false, LayoutOrder = ord, ZIndex = 3 }, tabFarm)
round(searchBox, 7); stroke(searchBox, C.border, 1, 0.5); pad(searchBox, 6)
ord = ord + 1
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    S.ListQuery = searchBox.Text
    if updItemList then updItemList() end
end)
searchBox.FocusLost:Connect(function()
    S.ListQuery = searchBox.Text
    if updItemList then updItemList() end
end)

badge(tabFarm, "Пробуй: fruit, egg, prompt, взято, невзято, зона, нпс", C.dim, ord, 20); ord = ord + 1

local catLabel = mk("TextLabel", { Size = UDim2.new(1,0,0,14), BackgroundTransparency = 1,
    Text = "Категория:", TextColor3 = C.dim, Font = Enum.Font.GothamBold, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = ord, ZIndex = 3 }, tabFarm)
ord = ord + 1

local filterRow = mk("Frame", { Size = UDim2.new(1,0,0,26), BackgroundTransparency = 1,
    LayoutOrder = ord, ZIndex = 3 }, tabFarm)
ord = ord + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center }, filterRow)
local filterChips = {}
local function mkFilterChip(key, label, col, w)
    local b = mk("TextButton", { Size = UDim2.new(0, w or 54, 1, 0), BackgroundColor3 = C.card2,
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
mkFilterChip("all", "Все", C.accent, 46)
mkFilterChip("untaken", "Открытые", C.cyan, 70)
mkFilterChip("fruit", "🍎", C.gold, 42)
mkFilterChip("egg", "🥚", C.gold, 42)
mkFilterChip("prompt", "🔘", C.cyan, 42)
mkFilterChip("click", "👆", C.neon, 42)
mkFilterChip("tool", "🛠", C.green, 42)
mkFilterChip("touch", "👋", C.orange, 42)
mkFilterChip("npc", "👤", C.red, 42)
mkFilterChip("location", "📍", C.accent2, 42)

-- ═══════════ LOCATION DROPDOWN ═══════════
local locLabel = mk("TextLabel", { Size = UDim2.new(1,0,0,14), BackgroundTransparency = 1,
    Text = "Локация:", TextColor3 = C.dim, Font = Enum.Font.GothamBold, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = ord, ZIndex = 3 }, tabFarm)
ord = ord + 1

local locationTriggerBtn = mk("TextButton", { Size = UDim2.new(1,0,0,32), BackgroundColor3 = C.card,
    BorderSizePixel = 0, Text = "🗺️  Все локации  ▾", TextColor3 = C.cyan,
    Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
    AutoButtonColor = false, Active = true, LayoutOrder = ord, ZIndex = 3 }, tabFarm)
round(locationTriggerBtn, 8); stroke(locationTriggerBtn, C.cyan, 1, 0.5)
pad(locationTriggerBtn, 10)
ord = ord + 1

local locationOverlay = mk("TextButton", {
    Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundTransparency = 1, Text = "", Active = true,
    ZIndex = 249, Visible = false,
}, gui)

local locationDropdownFrame = mk("Frame", {
    Size = UDim2.new(0, 360, 0, 400),
    Position = UDim2.new(0, 0, 0, 0),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0,
    ZIndex = 250, Visible = false,
}, gui)
round(locationDropdownFrame, 10); stroke(locationDropdownFrame, C.cyan, 2, 0)

local locationSearchBox = mk("TextBox", {
    Size = UDim2.new(1, -16, 0, 32), Position = UDim2.new(0, 8, 0, 8),
    BackgroundColor3 = C.card, BorderSizePixel = 0, Text = "",
    PlaceholderText = "🔎 поиск локации...", PlaceholderColor3 = C.dim,
    TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = 11,
    ClearTextOnFocus = false, ZIndex = 251,
}, locationDropdownFrame)
round(locationSearchBox, 7); stroke(locationSearchBox, C.border, 1, 0.5); pad(locationSearchBox, 6)

local locationListFrame = mk("ScrollingFrame", {
    Size = UDim2.new(1, -16, 1, -52), Position = UDim2.new(0, 8, 0, 44),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0,
    CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.cyan, ZIndex = 251,
}, locationDropdownFrame)
round(locationListFrame, 6)
pcall(function() locationListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, locationListFrame)

local locationChips = {}

closeLocationDropdown = function()
    if locationDropdownFrame then locationDropdownFrame.Visible = false end
    if locationOverlay then locationOverlay.Visible = false end
end

locationOverlay.MouseButton1Click:Connect(function() spcall(closeLocationDropdown) end)

updateLocationTrigger = function()
    local text
    if S.ListLocation == "all" then
        text = ("🗺️  Все локации  (%d)  ▾"):format(#S.Items)
    elseif S.ListLocation == "untaken" then
        local cnt = 0
        for _, it in ipairs(S.Items) do
            if S.Progress[it.key] ~= true then cnt = cnt + 1 end
        end
        text = ("🗺️  Открытые  (%d)  ▾"):format(cnt)
    else
        local cnt = 0
        for _, it in ipairs(S.Items) do
            if (it.location or "Неизвестно") == S.ListLocation then cnt = cnt + 1 end
        end
        text = ("🗺️  %s  (%d)  ▾"):format(S.ListLocation, cnt)
    end
    if locationTriggerBtn then locationTriggerBtn.Text = text end
end

local function selectLocation(key)
    S.ListLocation = key
    updateLocationTrigger()
    if updItemList then updItemList() end
    spcall(closeLocationDropdown)
end

local function mkLocItem(key, label, count, color, selectable)
    local b = mk("TextButton", {
        Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, Text = "", AutoButtonColor = false,
        Active = true, ZIndex = 252,
    }, locationListFrame)
    round(b, 6); stroke(b, C.border, 1, 0.4)

    local nameLbl = mk("TextLabel", {
        Size = UDim2.new(1, -56, 1, 0), Position = UDim2.new(0, 12, 0, 0),
        BackgroundTransparency = 1, Text = label, TextColor3 = color or C.text,
        Font = Enum.Font.GothamBold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 253,
    }, b)

    local countLbl = mk("TextLabel", {
        Size = UDim2.new(0, 42, 1, 0), Position = UDim2.new(1, -46, 0, 0),
        BackgroundTransparency = 1, Text = ("(%d)"):format(count or 0),
        TextColor3 = C.dim, Font = Enum.Font.GothamBold, TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 253,
    }, b)

    if key == S.ListLocation then
        b.BackgroundColor3 = C.cyan
        nameLbl.TextColor3 = Color3.new(0,0,0)
        countLbl.TextColor3 = Color3.new(0,0,0)
    end

    if selectable then
        b.MouseButton1Click:Connect(function()
            spcall(function() selectLocation(key) end)
        end)
    end

    locationChips[key] = b
    return b
end

rebuildLocationList = function()
    for _, c in ipairs(locationListFrame:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    locationChips = {}

    local counts = {}
    for _, it in ipairs(S.Items) do
        local loc = it.location or "Неизвестно"
        counts[loc] = (counts[loc] or 0) + 1
    end

    local searchQ = customLower(locationSearchBox.Text or "")
    local function matchSearch(label)
        if searchQ == "" then return true end
        return string.find(customLower(label), searchQ, 1, true) ~= nil
    end

    if matchSearch("все локации") then
        mkLocItem("all", "Все локации", #S.Items, C.accent, true)
    end
    if matchSearch("открытые") then
        local untakenCnt = 0
        for _, it in ipairs(S.Items) do
            if S.Progress[it.key] ~= true then untakenCnt = untakenCnt + 1 end
        end
        mkLocItem("untaken", "Открытые", untakenCnt, C.cyan, true)
    end

    local sep = mk("Frame", { Size = UDim2.new(1, -8, 0, 1), Position = UDim2.new(0, 4, 0, 0),
        BackgroundColor3 = C.border, BorderSizePixel = 0, ZIndex = 252 }, locationListFrame)

    local locList = {}
    for loc, cnt in pairs(counts) do
        if matchSearch(loc) then table.insert(locList, {loc=loc, cnt=cnt}) end
    end
    table.sort(locList, function(a, b)
        if a.cnt ~= b.cnt then return a.cnt > b.cnt end
        return customLower(a.loc) < customLower(b.loc)
    end)

    if #locList == 0 then
        mk("TextLabel", {
            Size = UDim2.new(1, -16, 0, 30), BackgroundTransparency = 1,
            Text = searchQ == "" and "Нет локаций — сначала скан" or "Нет совпадений",
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 252,
        }, locationListFrame)
    else
        for _, l in ipairs(locList) do
            mkLocItem(l.loc, l.loc, l.cnt, C.text, true)
        end
    end

    if S.ListLocation ~= "all" and S.ListLocation ~= "untaken" and not counts[S.ListLocation] then
        S.ListLocation = "all"
        updateLocationTrigger()
    end
end

locationSearchBox:GetPropertyChangedSignal("Text"):Connect(function()
    if rebuildLocationList then spcall(rebuildLocationList) end
end)

local function openLocationDropdown()
    if not locationDropdownFrame or not locationTriggerBtn then return end
    local absPos = locationTriggerBtn.AbsolutePosition
    local absSize = locationTriggerBtn.AbsoluteSize
    local popupW = 360
    local popupH = 400
    local vs = WS.CurrentCamera and WS.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
    local x = absPos.X
    local y = absPos.Y + absSize.Y + 6
    if x + popupW > vs.X then x = vs.X - popupW - 8 end
    if x < 8 then x = 8 end
    if y + popupH > vs.Y then y = absPos.Y - popupH - 6 end
    if y < 8 then y = 8 end
    locationDropdownFrame.Position = UDim2.new(0, x, 0, y)
    locationDropdownFrame.Size = UDim2.new(0, popupW, 0, popupH)
    locationSearchBox.Text = ""
    rebuildLocationList()
    locationDropdownFrame.Visible = true
    locationOverlay.Visible = true
end

locationTriggerBtn.MouseButton1Click:Connect(function()
    if locationDropdownFrame.Visible then spcall(closeLocationDropdown)
    else spcall(openLocationDropdown) end
end)

-- Sort row
local sortLabel = mk("TextLabel", { Size = UDim2.new(1,0,0,14), BackgroundTransparency = 1,
    Text = "Сортировка:", TextColor3 = C.dim, Font = Enum.Font.GothamBold, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = ord, ZIndex = 3 }, tabFarm)
ord = ord + 1

local sortRow = mk("Frame", { Size = UDim2.new(1,0,0,26), BackgroundTransparency = 1,
    LayoutOrder = ord, ZIndex = 3 }, tabFarm)
ord = ord + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center }, sortRow)
local sortChips = {}
local SORT_OPTIONS = {
    {key="dist_desc",   label="↓ Дист",    w=60},
    {key="dist_asc",    label="↑ Дист",    w=60},
    {key="name_asc",    label="А→Я",       w=54},
    {key="name_desc",   label="Я→А",       w=54},
    {key="location_asc", label="🗺️ А→Я",  w=68},
    {key="location_desc", label="🗺️ Я→А", w=68},
    {key="taken_first", label="✓ Взято",   w=66},
    {key="taken_last",  label="✗ Взято",   w=66},
}
local function mkSortChip(opt)
    local col = (opt.key == S.ListSort) and C.cyan or C.border2
    local b = mk("TextButton", { Size = UDim2.new(0, opt.w or 58, 1, 0), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, Text = opt.label, TextColor3 = C.text2,
        Font = Enum.Font.GothamBold, TextSize = 9, AutoButtonColor = false, Active = true, ZIndex = 4 }, sortRow)
    round(b, 6); stroke(b, col, 1, 0.4)
    if opt.key == S.ListSort then
        b.BackgroundColor3 = C.cyan; b.TextColor3 = Color3.new(0,0,0)
    end
    b.MouseButton1Click:Connect(function()
        S.ListSort = opt.key
        for k, chip in pairs(sortChips) do
            spcall(function()
                if k == opt.key then
                    chip.BackgroundColor3 = C.cyan; chip.TextColor3 = Color3.new(0,0,0)
                else
                    chip.BackgroundColor3 = C.card2; chip.TextColor3 = C.text2
                end
            end)
        end
        saveCfg()
        if updItemList then updItemList() end
    end)
    sortChips[opt.key] = b
    return b
end
for _, opt in ipairs(SORT_OPTIONS) do mkSortChip(opt) end

local listScroll = mk("ScrollingFrame", { Size = UDim2.new(1,0,0,220), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.accent, LayoutOrder = ord, ZIndex = 3 }, tabFarm)
round(listScroll, 8); stroke(listScroll, C.border, 1, 0.5); pad(listScroll, 5)
pcall(function() listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, listScroll)
ord = ord + 1

local function matchQuery(item, q)
    if not q or q == "" then return true end
    if type(item) ~= "table" then return false end
    local hay = customLower(item.name or "")
    if item.action and type(item.action) == "string" then
        hay = hay .. " " .. customLower(item.action)
    end
    if item.kind then hay = hay .. " " .. customLower(item.kind) end
    if item.location then hay = hay .. " " .. customLower(item.location) end
    if S.Progress[item.key] then
        hay = hay .. " взято забрано"
    else
        hay = hay .. " невзято доступно свободно"
    end
    for token in string.gmatch(q, "%S+") do
        if string.find(hay, token, 1, true) == nil then return false end
    end
    return true
end

local SORT_FN = {
    dist_desc = function(a, b) return a.dist > b.dist end,
    dist_asc  = function(a, b) return a.dist < b.dist end,
    name_asc  = function(a, b) return customLower(a.name) < customLower(b.name) end,
    name_desc = function(a, b) return customLower(a.name) > customLower(b.name) end,
    location_asc = function(a, b)
        local la = customLower(a.location or "")
        local lb = customLower(b.location or "")
        if la ~= lb then return la < lb end
        return a.dist < b.dist
    end,
    location_desc = function(a, b)
        local la = customLower(a.location or "")
        local lb = customLower(b.location or "")
        if la ~= lb then return la > lb end
        return a.dist < b.dist
    end,
    taken_first = function(a, b)
        local ta = S.Progress[a.key] == true and 1 or 0
        local tb = S.Progress[b.key] == true and 1 or 0
        if ta ~= tb then return ta > tb end
        return a.dist < b.dist
    end,
    taken_last = function(a, b)
        local ta = S.Progress[a.key] == true and 1 or 0
        local tb = S.Progress[b.key] == true and 1 or 0
        if ta ~= tb then return ta < tb end
        return a.dist < b.dist
    end,
}

-- ═══════════ FULL LIST — БЕЗ КАПА, yield каждые 20 ═══════════
local updItemListPending = false
updItemList = function()
    if updItemListPending then return end
    updItemListPending = true
    task.spawn(function()
        updItemListPending = false

        for _, c in ipairs(listScroll:GetChildren()) do
            if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
        end
        local q = customLower(S.ListQuery or "")
        local filt = S.ListFilter or "all"
        local locFilter = S.ListLocation or "all"
        local visible = {}
        for _, it in ipairs(S.Items) do
            local okQ = matchQuery(it, q)
            local okF
            if filt == "all" then okF = true
            elseif filt == "untaken" then okF = S.Progress[it.key] ~= true
            else okF = it.kind == filt end
            local okL
            if locFilter == "all" then okL = true
            elseif locFilter == "untaken" then okL = S.Progress[it.key] ~= true
            else okL = (it.location or "Неизвестно") == locFilter end
            if okQ and okF and okL then table.insert(visible, it) end
        end
        local cmp = SORT_FN[S.ListSort] or SORT_FN.dist_desc
        table.sort(visible, cmp)

        if #visible == 0 then
            local e = mk("Frame", { Size = UDim2.new(1,0,0,40), BackgroundColor3 = C.card2,
                BorderSizePixel = 0, ZIndex = 4 }, listScroll)
            round(e, 6)
            mk("TextLabel", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0,10,0,0),
                BackgroundTransparency = 1, Text = #S.Items == 0 and "Пусто — нажми Скан" or "Ничего не найдено",
                TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, e)
            return
        end

        -- Показываем ВСЁ найденное, yield каждые 20 строк
        for i = 1, #visible do
            local item = visible[i]
            local taken = S.Progress[item.key] == true
            local kInfo = KIND_INFO[item.kind] or KIND_INFO.prompt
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

            local subtitle = "🗺️ " .. (item.location or "?") .. " · " .. item.kind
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
                        log(("📡 ТП → %s"):format(item.name), C.cyan)
                        notify(("ТП: %s"):format(item.name), C.cyan)
                    else
                        log(("📡 ТП провал: %s"):format(item.name), C.red)
                        notify("ТП провал", C.red)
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
                    if not S.SpawnPos then notify("Спавн не задан — нажми 📍", C.gold); return end
                    local okG, info = stealOne(item, holdBarFrame, holdBarFill)
                    if okG then
                        log(("✓ %s → %s (↩ спавн)"):format(info.icon, item.name), C.green)
                        notify(("Взято: %s"):format(item.name), C.green)
                    else
                        log(("✗ провал: %s (%s)"):format(item.name, tostring(info)), C.red)
                    end
                    updItemList(); updateStatusBadge()
                    if S.ItemESP.on then refreshItemESP() end
                end)
            end)

            if i % 20 == 0 then task.wait() end
        end
    end)
end

updateLocationTrigger()

section(tabFarm, "Лог", "📜", ord, C.cyan); ord = ord + 1
logLbl = mk("TextLabel", { Size = UDim2.new(1,0,0,80), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, Text = "Ожидание...", TextColor3 = C.text, Font = Enum.Font.Code, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, RichText = true, LayoutOrder = ord, ZIndex = 3 }, tabFarm)
round(logLbl, 8); stroke(logLbl, C.border, 1, 0.5); pad(logLbl, 6)

-- ═══════════ ADMIN TAB (RU) ═══════════
local admOrd = 1

section(tabAdmin, "Движение", "⚡", admOrd, C.gold); admOrd = admOrd + 1
local speedSlider, jumpSlider, flyToggle

toggle(tabAdmin, "Спидхак", S.Speed.on, function(on)
    setSpeed(on, (speedSlider and speedSlider.Value) or S.Speed.val); saveCfg()
end, admOrd); admOrd = admOrd + 1
speedSlider = slider(tabAdmin, "Скорость ходьбы", 16, 1000, S.Speed.val, function(v)
    S.Speed.val = math.floor(v)
    if S.Speed.on then setSpeed(true, S.Speed.val) end
    saveCfg()
end, admOrd); admOrd = admOrd + 1

toggle(tabAdmin, "Прыжок-хак", S.Jump.on, function(on)
    setJump(on, (jumpSlider and jumpSlider.Value) or S.Jump.val); saveCfg()
end, admOrd); admOrd = admOrd + 1
jumpSlider = slider(tabAdmin, "Сила прыжка", 50, 1000, S.Jump.val, function(v)
    S.Jump.val = math.floor(v)
    if S.Jump.on then setJump(true, S.Jump.val) end
    saveCfg()
end, admOrd); admOrd = admOrd + 1

flyToggle = toggle(tabAdmin, "Полёт [F6]", S.Fly.on, function(on)
    S.Fly.on = on; saveCfg()
    if on then startFly() else stopFly() end
    log(on and "🕊 Полёт ВКЛ" or "🕊 Полёт ВЫКЛ", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1
slider(tabAdmin, "Скорость полёта (студ/с)", 10, 500, S.Fly.speed, function(v)
    S.Fly.speed = math.floor(v); saveCfg()
end, admOrd); admOrd = admOrd + 1
badge(tabAdmin, "WASD · Пробел↑ · Shift↓ · F6 переключить", C.dim, admOrd, 22); admOrd = admOrd + 1

section(tabAdmin, "Здоровье", "❤", admOrd, C.red); admOrd = admOrd + 1
toggle(tabAdmin, "Бессмертие", S.God, function(on)
    S.God = on; saveCfg()
    if on then startGod() else stopGod() end
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Скрытность", "👻", admOrd, C.cyan); admOrd = admOrd + 1
local noclipToggle = toggle(tabAdmin, "Noclip [F2] — сквозь стены", S.Noclip.on, function(on)
    if on then startNoclip() else stopNoclip() end
    log(on and "Noclip ВКЛ" or "Noclip ВЫКЛ", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1
local invisToggle = toggle(tabAdmin, "Невидимость [F7]", S.Invisible.on, function(on)
    if on then startInvisible() else stopInvisible() end
    log(on and "Невидимость ВКЛ" or "Невидимость ВЫКЛ", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1
toggle(tabAdmin, "Анти-пустота", S.AntiVoid.on, function(on)
    if on then startAntiVoid() else stopAntiVoid() end
    log(on and "Анти-пустота ВКЛ" or "Анти-пустота ВЫКЛ", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1
toggle(tabAdmin, "Анти-регдолл", S.AntiRagdoll.on, function(on)
    if on then startAntiRagdoll() else stopAntiRagdoll() end
    log(on and "Анти-регдолл ВКЛ" or "Анти-регдолл ВЫКЛ", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Освещение", "💡", admOrd, C.gold); admOrd = admOrd + 1
toggle(tabAdmin, "Полная яркость", S.Fullbright.on, function(on)
    if on then startFullbright() else stopFullbright() end
    log(on and "Яркость ВКЛ" or "Яркость ВЫКЛ", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "ESP и зрение", "👁", admOrd, C.neon); admOrd = admOrd + 1
toggle(tabAdmin, "ESP игроков (бокс + имя + HP)", S.ESPPlayers.on, function(on)
    if on then startPlayerESP() else stopPlayerESP() end
    saveCfg()
    log(on and "Player ESP ВКЛ" or "Player ESP ВЫКЛ", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1
badge(tabAdmin, API.Drawing and "Drawing API активен (быстро)" or "Highlight fallback (медленнее)", C.dim, admOrd, 20); admOrd = admOrd + 1

section(tabAdmin, "Камера и прочее", "🎥", admOrd, C.accent2); admOrd = admOrd + 1
toggle(tabAdmin, "Свободная камера", S.Freecam.on, function(on)
    if on then startFreecam() else stopFreecam() end
    log(on and "Freecam ВКЛ" or "Freecam ВЫКЛ", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1
toggle(tabAdmin, "ТП по клику (телепорт к мыши)", S.ClickTP.on, function(on)
    if on then startClickTP() else stopClickTP() end
    log(on and "Клик-ТП ВКЛ" or "Клик-ТП ВЫКЛ", on and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1

section(tabAdmin, "Персонаж", "🧍", admOrd, C.accent); admOrd = admOrd + 1
local charScaleToggle = toggle(tabAdmin, "Масштаб персонажа", S.CharScale.on, function(on)
    if on then startCharScale() else stopCharScale() end
end, admOrd); admOrd = admOrd + 1
slider(tabAdmin, "Масштаб", 0.5, 3, 1, function(v)
    S.CharScale.val = v
    if S.CharScale.on then applyCharScale() end
end, admOrd, 2); admOrd = admOrd + 1

section(tabAdmin, "Действия", "🎯", admOrd, C.orange); admOrd = admOrd + 1
button(tabAdmin, "🔫 Швырнуть игроков (радиус 30)", C.red, function()
    local count = flingPlayers()
    notify(("Швырнуто: %d"):format(count), count > 0 and C.green or C.gold)
end, admOrd); admOrd = admOrd + 1

local function flingPlayers()
    local myChar = LP.Character; if not myChar then return 0 end
    local myRoot = myChar:FindFirstChild("HumanoidRootPart"); if not myRoot then return 0 end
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

-- ═══════════ AUTOFARM TAB (RU) ═══════════
local autoOrd = 1

section(tabAuto, "Автофарм — автоматический сбор", "🤖", autoOrd, C.accent); autoOrd = autoOrd + 1

toggle(tabAuto, "Включить автофарм", S.AutoFarm.on, function(on)
    S.AutoFarm.on = on
    saveCfg()
    if on then startAutoFarm() else stopAutoFarm() end
    log(on and "Автофарм ВКЛ" or "Автофарм ВЫКЛ", on and C.green or C.gold)
end, autoOrd); autoOrd = autoOrd + 1

badge(tabAuto, "Автофарм сканирует, телепортируется, берёт и возвращается на спавн.", C.dim, autoOrd, 20); autoOrd = autoOrd + 1

local modeLabel = mk("TextLabel", { Size = UDim2.new(1,0,0,14), BackgroundTransparency = 1,
    Text = "Режим фарма:", TextColor3 = C.dim, Font = Enum.Font.GothamBold, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = autoOrd, ZIndex = 3 }, tabAuto)
autoOrd = autoOrd + 1

local modeRow = mk("Frame", { Size = UDim2.new(1,0,0,28), BackgroundTransparency = 1,
    LayoutOrder = autoOrd, ZIndex = 3 }, tabAuto)
autoOrd = autoOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center }, modeRow)

local MODES = {
    {key="all", label="Все", w=44},
    {key="fruit", label="🍎 Фрукт", w=72},
    {key="egg", label="🥚 Яйцо", w=64},
    {key="tool", label="🛠 Тул", w=58},
    {key="prompt", label="🔘 Промпт", w=74},
    {key="click", label="👆 Клик", w=62},
}
local modeChips = {}
for _, m in ipairs(MODES) do
    local b = mk("TextButton", { Size = UDim2.new(0, m.w, 1, 0), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, Text = m.label, TextColor3 = C.text2,
        Font = Enum.Font.GothamBold, TextSize = 9, AutoButtonColor = false, Active = true, ZIndex = 4 }, modeRow)
    round(b, 6); stroke(b, C.border2, 1, 0.4)
    if m.key == S.AutoFarm.mode then
        b.BackgroundColor3 = C.cyan; b.TextColor3 = Color3.new(0,0,0)
    end
    b.MouseButton1Click:Connect(function()
        S.AutoFarm.mode = m.key
        for k, chip in pairs(modeChips) do
            spcall(function()
                if k == m.key then
                    chip.BackgroundColor3 = C.cyan; chip.TextColor3 = Color3.new(0,0,0)
                else
                    chip.BackgroundColor3 = C.card2; chip.TextColor3 = C.text2
                end
            end)
        end
        saveCfg()
    end)
    modeChips[m.key] = b
end

slider(tabAuto, "Задержка между взятиями (с)", 0.05, 2, S.AutoFarm.delay, function(v)
    S.AutoFarm.delay = v; saveCfg()
end, autoOrd, 2); autoOrd = autoOrd + 1

badge(tabAuto, "Автофарм использует тот же пайплайн, что и ручное взятие.", C.dim, autoOrd, 22); autoOrd = autoOrd + 1

section(tabAuto, "Прогресс", "📊", autoOrd, C.green); autoOrd = autoOrd + 1
local progBadge = badge(tabAuto, "Взято за сессию: 0", C.green, autoOrd, 24); autoOrd = autoOrd + 1

task.spawn(function()
    while true do
        task.wait(0.5)
        if progBadge and progBadge.Parent then
            spcall(function()
                progBadge.Text = ("Взято за сессию: %d · Всего: %d"):format(S.SessionTaken, S.Total)
            end)
        end
    end
end)

-- ═══════════ HACK TAB (RU) ═══════════
local hackOrd = 1
local hackListScroll, hackStatsBadge, hackCatChips
local hackCatFilter = "all"

section(tabHack, "HACK — автоматический поиск взломов", "💀", hackOrd, C.red); hackOrd = hackOrd + 1

badge(tabHack, "Сканирует RemoteEvent/RemoteFunction и Value-объекты. Классификация по именам: монеты, сила, скорость, HP, XP.", C.dim, hackOrd, 34); hackOrd = hackOrd + 1

local doHackScan
doHackScan = function()
    if S.Hack.scanning then notify("Хак-скан уже идёт", C.gold); return end
    S.Hack.scanning = true
    notify("Сканирую Remote и Values...", C.cyan)
    log("💀 Хак-скан запущен", C.cyan)
    task.spawn(function()
        local ok2, found, scanned, elapsed = pcall(scanForHackables)
        if not ok2 or not found then
            warn(PRINT_PREFIX.." хак-скан err: "..tostring(found))
            S.Hack.scanning = false
            notify("Ошибка скана", C.red)
            return
        end
        S.Hack.items = found
        S.Hack.lastScanAt = tick()
        S.Hack.scanCount = S.Hack.scanCount + 1
        S.Hack.scanning = false

        task.spawn(function()
            if updHackList then spcall(updHackList) end
        end)

        local byCat = {}
        for _, it in ipairs(found) do
            byCat[it.cat] = (byCat[it.cat] or 0) + 1
        end
        local parts = {}
        for cat, info in pairs(HACK_CATEGORIES) do
            local n = byCat[cat] or 0
            if n > 0 then
                table.insert(parts, ("%s%d"):format(info.icon, n))
            end
        end
        notify(("Хак-скан: %d найдено · %s"):format(#found, table.concat(parts, " ")), #found > 0 and C.green or C.gold)
        log(("💀 Хак-скан: %d объектов за %dмс"):format(#found, math.floor(elapsed*1000)), C.cyan)
    end)
end

button(tabHack, "🔍  Сканировать Remote-ы и Values", C.red, doHackScan, hackOrd); hackOrd = hackOrd + 1

hackStatsBadge = badge(tabHack, "Нажми скан чтобы найти взломы", C.dim, hackOrd, 22); hackOrd = hackOrd + 1

-- Категории фильтра
local hackCatLabel = mk("TextLabel", { Size = UDim2.new(1,0,0,14), BackgroundTransparency = 1,
    Text = "Категория:", TextColor3 = C.dim, Font = Enum.Font.GothamBold, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = hackOrd, ZIndex = 3 }, tabHack)
hackOrd = hackOrd + 1

local hackCatRow = mk("Frame", { Size = UDim2.new(1,0,0,26), BackgroundTransparency = 1,
    LayoutOrder = hackOrd, ZIndex = 3 }, tabHack)
hackOrd = hackOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center }, hackCatRow)
hackCatChips = {}
local hackCatOrder = {"all", "coins", "strength", "speed", "health", "xp", "items", "misc"}
for _, cat in ipairs(hackCatOrder) do
    local info = cat == "all" and {label="Все", icon="", color=C.accent} or HACK_CATEGORIES[cat]
    local b = mk("TextButton", { Size = UDim2.new(0, 60, 1, 0), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, Text = info.icon..info.label, TextColor3 = C.text2,
        Font = Enum.Font.GothamBold, TextSize = 9, AutoButtonColor = false, Active = true, ZIndex = 4 }, hackCatRow)
    round(b, 6); stroke(b, info.color, 1, 0.4)
    if cat == "all" then
        b.BackgroundColor3 = C.accent; b.TextColor3 = Color3.new(1,1,1)
    end
    b.MouseButton1Click:Connect(function()
        hackCatFilter = cat
        for k, chip in pairs(hackCatChips) do
            local ci = k == "all" and {color=C.accent} or HACK_CATEGORIES[k]
            spcall(function()
                if k == cat then
                    chip.BackgroundColor3 = ci.color or C.accent
                    chip.TextColor3 = Color3.new(1,1,1)
                else
                    chip.BackgroundColor3 = C.card2
                    chip.TextColor3 = C.text2
                end
            end)
        end
        if updHackList then spcall(updHackList) end
    end)
    hackCatChips[cat] = b
end

-- Кнопка "Hack All"
local hackAllBtn
local function doHackAll()
    if #S.Hack.items == 0 then
        notify("Сначала скан", C.gold); return
    end
    if S.Hack.autoFiring then
        notify("Уже стреляю", C.gold); return
    end
    S.Hack.autoFiring = true
    notify("Массовый взлом запущен...", C.orange)
    log("💀 Массовый взлом: попытка всех Remote и локальной записи Values", C.orange)
    S.Hack.thread = task.spawn(function()
        local fired, written, failed = 0, 0, 0
        for _, item in ipairs(S.Hack.items) do
            if not S.Hack.autoFiring then break end
            if item.obj and item.obj.Parent then
                if item.type == "RemoteEvent" or item.type == "RemoteFunction" then
                    local ok2 = fireHackItem(item, 999999)
                    if ok2 then fired = fired + 1 else failed = failed + 1 end
                    task.wait(0.15)
                    fireHackItem(item, 1)
                    task.wait(0.1)
                    fireHackItem(item, 100)
                    task.wait(0.1)
                else
                    local ok2 = localWriteHack(item, 999999)
                    if ok2 then written = written + 1 else failed = failed + 1 end
                    task.wait(0.05)
                end
            end
        end
        S.Hack.autoFiring = false
        S.Hack.thread = nil
        notify(("Массовый взлом: fire %d · write %d · fail %d"):format(fired, written, failed),
            (fired+written) > 0 and C.green or C.gold)
        log(("💀 Массовый взлом готов: fire %d · write %d · fail %d"):format(fired, written, failed), C.cyan)
        if updHackList then spcall(updHackList) end
    end)
    _G.__KAISAR_V570._hackThread = S.Hack.thread
end
hackAllBtn = button(tabHack, "💥  Взломать всё (fire + local write)", C.red, doHackAll, hackOrd); hackOrd = hackOrd + 1

badge(tabHack, "⚠ Массовый fire может привлечь античит. Используй по одному для теста.", C.orange, hackOrd, 24); hackOrd = hackOrd + 1

-- Список хак-объектов
local hackListLabel = mk("TextLabel", { Size = UDim2.new(1,0,0,14), BackgroundTransparency = 1,
    Text = "Найденные взломы:", TextColor3 = C.dim, Font = Enum.Font.GothamBold, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = hackOrd, ZIndex = 3 }, tabHack)
hackOrd = hackOrd + 1

hackListScroll = mk("ScrollingFrame", { Size = UDim2.new(1,0,0,300), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.red, LayoutOrder = hackOrd, ZIndex = 3 }, tabHack)
round(hackListScroll, 8); stroke(hackListScroll, C.border, 1, 0.5); pad(hackListScroll, 5)
pcall(function() hackListScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, hackListScroll)
hackOrd = hackOrd + 1

local updHackListPending = false
local updHackList = function()
    if updHackListPending then return end
    updHackListPending = true
    task.spawn(function()
        updHackListPending = false
        for _, c in ipairs(hackListScroll:GetChildren()) do
            if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
        end

        local visible = {}
        for _, it in ipairs(S.Hack.items) do
            if hackCatFilter == "all" or it.cat == hackCatFilter then
                table.insert(visible, it)
            end
        end

        hackStatsBadge.Text = ("Найдено %d · показано %d · скан #%d"):format(#S.Hack.items, #visible, S.Hack.scanCount)
        hackStatsBadge.TextColor3 = #S.Hack.items > 0 and C.green or C.dim

        if #visible == 0 then
            local e = mk("Frame", { Size = UDim2.new(1,0,0,40), BackgroundColor3 = C.card2,
                BorderSizePixel = 0, ZIndex = 4 }, hackListScroll)
            round(e, 6)
            mk("TextLabel", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0,10,0,0),
                BackgroundTransparency = 1, Text = #S.Hack.items == 0 and "Нажми скан выше" or "Нет в категории",
                TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, e)
            return
        end

        for i = 1, #visible do
            local item = visible[i]
            local catInfo = HACK_CATEGORIES[item.cat] or HACK_CATEGORIES.misc
            local row = mk("Frame", { Size = UDim2.new(1,0,0,44), BackgroundColor3 = C.card2,
                BorderSizePixel = 0, ZIndex = 4 }, hackListScroll)
            round(row, 6); stroke(row, catInfo.color, 1, 0.4)

            local iconBg = mk("Frame", { Size = UDim2.new(0, 30, 0, 30), Position = UDim2.new(0, 6, 0.5, -15),
                BackgroundColor3 = catInfo.color, BackgroundTransparency = 0.8, BorderSizePixel = 0, ZIndex = 5 }, row)
            round(iconBg, 7)
            mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = catInfo.icon,
                TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 16,
                TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, iconBg)

            mk("TextLabel", { Size = UDim2.new(1, -260, 0, 16), Position = UDim2.new(0, 44, 0, 2),
                BackgroundTransparency = 1, Text = item.name, TextColor3 = C.text,
                Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)

            mk("TextLabel", { Size = UDim2.new(1, -260, 0, 14), Position = UDim2.new(0, 44, 0, 18),
                BackgroundTransparency = 1, Text = ("%s · %s · %s"):format(item.type, catInfo.label, item.source),
                TextColor3 = catInfo.color, Font = Enum.Font.GothamMedium, TextSize = 9,
                TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)

            local isRemote = item.type == "RemoteEvent" or item.type == "RemoteFunction"

            if isRemote then
                -- Кнопки для Remote: 1 / 100 / 999999
                local mkFireBtn = function(lbl, val, xOff, col)
                    local b = mk("TextButton", { Size = UDim2.new(0, 46, 0, 20), Position = UDim2.new(1, xOff, 0.5, -10),
                        BackgroundColor3 = col, BorderSizePixel = 0, Text = lbl,
                        TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9,
                        AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
                    round(b, 5); stroke(b, col, 1, 0.3)
                    b.MouseButton1Click:Connect(function()
                        task.spawn(function()
                            local ok2, res = fireHackItem(item, val)
                            if ok2 then
                                log(("✓ Пнул %s(%s) → %s"):format(item.name, tostring(val), tostring(res)), C.green)
                                notify(("Пнул: %s"):format(item.name), C.green)
                            else
                                log(("✗ %s(%s) → %s"):format(item.name, tostring(val), tostring(res)), C.red)
                            end
                        end)
                    end)
                    return b
                end
                mkFireBtn("1", 1, -152, C.green)
                mkFireBtn("100", 100, -104, C.gold)
                mkFireBtn("999999", 999999, -56, C.red)
            else
                -- Value: локальная запись
                local wb = mk("TextButton", { Size = UDim2.new(0, 100, 0, 20), Position = UDim2.new(1, -104, 0.5, -10),
                    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "Записать 999999",
                    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9,
                    AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
                round(wb, 5)
                wb.MouseButton1Click:Connect(function()
                    task.spawn(function()
                        local ok2, res = localWriteHack(item, 999999)
                        if ok2 then
                            log(("✓ Записал %s = 999999 (локально)"):format(item.name), C.green)
                            notify(("Записано: %s"):format(item.name), C.green)
                        else
                            log(("✗ %s → %s"):format(item.name, tostring(res)), C.red)
                        end
                    end)
                end)
            end

            if i % 15 == 0 then task.wait() end
        end
    end)
end

-- ═══════════ KEYBINDS ═══════════
track("keybinds", UIS.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    local kc = input.KeyCode
    if kc == Enum.KeyCode.F2 then
        noclipToggle:Set(not S.Noclip.on)
    elseif kc == Enum.KeyCode.F3 then
        spcall(doScan)
    elseif kc == Enum.KeyCode.F6 then
        flyToggle:Set(not S.Fly.on)
    elseif kc == Enum.KeyCode.F7 then
        invisToggle:Set(not S.Invisible.on)
    elseif kc == Enum.KeyCode.L then
        spcall(function() forceTPSpawn(false, false, "клавиша") end)
    elseif kc == Enum.KeyCode.F8 then
        spcall(doHackScan)
    end
end))

-- ═══════════ INITIAL RENDER ═══════════
switchTab("farm")
updItemList()
updateStatusBadge()

if S.AutoFarm.on then
    task.delay(1, startAutoFarm)
end

end) -- pcall

if not ok then
    warn(PRINT_PREFIX .. " FATAL: " .. tostring(err))
end
