-- Luau, Roblox executor, client-side (SOLARA-friendly)
-- Kaisar Lite v58.2 — full (IY/HACK removed + regions dropdown + one-shot + full list + autofarm v2)
-- FIXES over v58.1:
--   #1  refreshItemESP: Highlight.Adornee через getAdornee (Tool больше не падает)
--   #2  charAdded watchdog получил stop-флаг и сохраняется в S (утечка устранена)
--   #3  cleanupAll отменяет watchdog (соединения не воскресают)
--   #4  refreshItemESP всегда под spcall
--   #5  screenPulse поколенческий счётчик (гонка при повторном вызове)
--   #6  scanAllProgressive обновляет myChar/myPos каждые 200 итераций
--   #7  loadOverlay авто-скрытие при зависании
--   #8  stopSpectate не ломает Freecam
--   #11 saveProg throttle в автофарме
--   #12 S.ScanAbort + STOP ALL реально прерывает скан
-- FEATURES:
--   A) Удалены вкладки IY и HACK (движок хака выпилен)
--   B) Ваншот — мобы умирают с одного удара (аура + TakeDamage)
--   C) Идеальный выбор региона — дропдаун со всеми локациями + счётчики
--   D) Список показывает ВСЕ найденные предметы (батч-рендер, без капа)
--   E) Автофарм v2 — ближний-первым, счётчик провалов, тик saveProg

-- ═══════════ RE-INJECT GUARD ═══════════
for _, key in ipairs({ "__KAISAR_V582", "__KAISAR_V581", "__KAISAR_V580", "__KAISAR_V570" }) do
    if _G[key] then
        local prev = _G[key]
        if prev._cleanup then pcall(prev._cleanup) end
        for _, c in pairs(prev._conns or {}) do pcall(function() c:Disconnect() end) end
        if prev._gui then pcall(function() prev._gui:Destroy() end) end
        if prev._afkThread then pcall(function() task.cancel(prev._afkThread) end) end
        if prev._autoFarmThread then pcall(function() task.cancel(prev._autoFarmThread) end) end
        if prev._scanThread then pcall(function() task.cancel(prev._scanThread) end) end
        if prev._charWatchdog then pcall(function() task.cancel(prev._charWatchdog) end) end
        prev._charWatchdogRun = false
    end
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
    for i = 1, #s do t[i] = string.char(bit32.bxor(string.byte(s, i), k)) end
    return table.concat(t)
end
local GUI_NAME = _d("\17\59\51\41\59\40\22\51\46\63")
local PRINT_PREFIX = _d("\17\59\51\41\59\40")
local BV_NAME = _d("\28\54\35\24\53\62\35\12\63\54\53\57\51\46\35")
local BG_NAME = _d("\28\54\35\24\53\62\35\29\35\40\53")

-- ═══════════ JITTER / SP-CALL ═══════════
local function jitter(base, pct)
    pct = pct or 0.35
    return base * (1 + (math.random() - 0.5) * 2 * pct)
end
local function spcall(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then pcall(function() print(PRINT_PREFIX .. " ERR: " .. tostring(err)) end) end
    return ok, err
end

local ok, err = pcall(function()

-- ═══════════ STATE ═══════════
local S = {
    ScanRunning = false, ScanComplete = false, ScanAbort = false, ScanThread = nil,
    Speed={on=false, val=100}, Jump={on=false, val=300},
    God=false, OneShot={on=false}, AFK=true, afkThread=nil,
    Fly={on=false, speed=50},
    Noclip={on=false, saved=setmetatable({}, {__mode="k"})},
    Invisible={on=false, saved=setmetatable({}, {__mode="k"})},
    Fullbright={on=false, saved=nil},
    ESPPlayers={on=false, highlights={}, drawings={}},
    ItemESP={on=false, highlights={}, billboards={}, drawings={}},
    Freecam={on=false, savedType=nil, savedCF=nil, pos=nil, rot=nil},
    AntiVoid={on=false}, ClickTP={on=false}, Spectate={on=false, target=nil},
    AntiRagdoll={on=false}, CharScale={on=false, val=1},
    DeepScan=false, SpawnPos=nil,
    Items={}, ScanRange=5e8,
    ListQuery="", ListFilter="all", ListSort="dist_asc", ListLocation="all",
    Total=0, SessionTaken=0, TPCount=0, Progress={},
    Det={PromptCooldown=0.05, lastPrompt=0},
    ScanStats={objects=0, found=0, time=0, tpAttempt=0, tpSuccess=0, tpFail=0,
        grabAttempt=0, grabDestroyed=0, grabHeld=0, grabHoldDuration=0,
        tpBackCount=0, lastScanProgress=0, lastScanTotal=0, lastScanFound=0,
        byKind={fruit=0, egg=0, prompt=0, click=0, tool=0, touch=0, npc=0, location=0},
        locations=0},
    Prof={scanMs=0, tpMs=0, grabMs=0, tpCount=0, grabCount=0, lastScanAt=0},
    _conns={}, _lastEventText="",
    Minimized=false, CompactUI=false, ActiveTab="farm",
    WinX=0, WinY=0, WinXSaved=false, WinYSaved=false,
    Debug=true,
    AutoFarm={on=false, mode="all", delay=0.15, thread=nil, failed={}},
    _itemRows = {},
}

_G.__KAISAR_V582 = {
    _conns = S._conns, _gui = nil, _afkThread = nil, _autoFarmThread = nil,
    _scanThread = nil, _cleanup = nil, _charWatchdog = nil, _charWatchdogRun = true,
}

-- ═══════════ CONN REGISTRY ═══════════
local function track(name, conn)
    if S._conns[name] then pcall(function() S._conns[name]:Disconnect() end) end
    S._conns[name] = conn; return conn
end
local function untrack(name)
    if S._conns[name] then pcall(function() S._conns[name]:Disconnect() end); S._conns[name] = nil end
end
local function disconnectAll(prefix)
    for k, c in pairs(S._conns) do
        if not prefix or k:sub(1, #prefix) == prefix then
            pcall(function() c:Disconnect() end); S._conns[k] = nil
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
    HttpGet = type(game.HttpGet) == "function",
    loadstring = type(loadstring) == "function",
    hookmetamethod = type(hookmetamethod) == "function",
    getnamecallmethod = type(getnamecallmethod) == "function",
    Drawing = (type(Drawing) == "table" and type(Drawing.new) == "function"),
}

-- ═══════════ COLORS ═══════════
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
        ColorSequenceKeypoint.new(0, c1), ColorSequenceKeypoint.new(0.5, c2), ColorSequenceKeypoint.new(1, c3),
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
    local h = getHum(); return h and h.Health > 0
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
local _soundPool = {}
local function sound(id)
    pcall(function()
        local key = tostring(id)
        local s = _soundPool[key]
        if s and s.Parent then s.TimePosition = 0; s:Play(); return end
        local s2 = Instance.new("Sound"); s2.SoundId = "rbxassetid://"..id
        s2.Volume = 0.22; s2.Parent = SoundSvc; s2:Play()
        _soundPool[key] = s2
    end)
end
local SFX = { ok=12221967, fail=4612375236, tp=6895079853, spawn=9118823103 }

-- ═══════════ CONFIG ═══════════
local CFG = "kaisar_v582.json"
local PROG = "kaisar_v582_progress.json"

local function sw(p, d) if API.writefile then pcall(function() writefile(p, d) end) end end
local function sr(p)
    if not API.readfile then return nil end
    local ok2, d; pcall(function() d = readfile(p) end)
    return d
end
local function cfgSer()
    return HttpSvc:JSONEncode({
        Speed={on=S.Speed.on, val=S.Speed.val}, Jump={on=S.Jump.on, val=S.Jump.val},
        God=S.God, OneShot=S.OneShot.on, AFK=S.AFK, Fly={on=S.Fly.on, speed=S.Fly.speed},
        ScanRange=S.ScanRange, DeepScan=S.DeepScan, ItemESP=S.ItemESP.on, ESPPlayers=S.ESPPlayers.on,
        Noclip=S.Noclip.on, Invisible=S.Invisible.on, Fullbright=S.Fullbright.on,
        ClickTP=S.ClickTP.on, AntiVoid=S.AntiVoid.on, AntiRagdoll=S.AntiRagdoll.on,
        CharScale={on=S.CharScale.on, val=S.CharScale.val},
        SpawnPos=S.SpawnPos and {X=S.SpawnPos.X, Y=S.SpawnPos.Y, Z=S.SpawnPos.Z} or nil,
        CompactUI=S.CompactUI, Debug=S.Debug, Minimized=S.Minimized, ActiveTab=S.ActiveTab,
        WinX=S.WinXSaved and S.WinX or nil, WinY=S.WinYSaved and S.WinY or nil,
        ListFilter=S.ListFilter, ListSort=S.ListSort, ListLocation=S.ListLocation,
        AutoFarm={on=S.AutoFarm.on, mode=S.AutoFarm.mode, delay=S.AutoFarm.delay},
    })
end
local function cfgApply(c)
    if type(c) ~= "table" then return end
    if type(c.Speed)=="table" then S.Speed.on=c.Speed.on==true; S.Speed.val=tonumber(c.Speed.val) or S.Speed.val end
    if type(c.Jump)=="table" then S.Jump.on=c.Jump.on==true; S.Jump.val=tonumber(c.Jump.val) or S.Jump.val end
    if type(c.Fly)=="table" then S.Fly.on=c.Fly.on==true; S.Fly.speed=tonumber(c.Fly.speed) or S.Fly.speed end
    S.God = c.God == true
    S.OneShot.on = c.OneShot == true
    S.AFK = c.AFK ~= false
    S.Debug = c.Debug ~= false
    S.DeepScan = c.DeepScan == true
    S.ItemESP.on = c.ItemESP == true
    S.ESPPlayers.on = c.ESPPlayers == true
    S.Noclip.on = c.Noclip == true
    S.Invisible.on = c.Invisible == true
    S.Fullbright.on = c.Fullbright == true
    S.ClickTP.on = c.ClickTP == true
    S.AntiVoid.on = c.AntiVoid == true
    S.AntiRagdoll.on = c.AntiRagdoll == true
    if type(c.CharScale) == "table" then
        S.CharScale.on = c.CharScale.on == true
        S.CharScale.val = tonumber(c.CharScale.val) or S.CharScale.val
    end
    local sr2 = tonumber(c.ScanRange); if not sr2 or sr2 < 1000 then sr2 = 5e8 end
    S.ScanRange = sr2
    if c.SpawnPos then pcall(function() S.SpawnPos = Vector3.new(c.SpawnPos.X, c.SpawnPos.Y, c.SpawnPos.Z) end) end
    S.CompactUI = c.CompactUI == true
    S.Minimized = c.Minimized == true
    if c.ActiveTab and c.ActiveTab ~= "" then S.ActiveTab = c.ActiveTab end
    if type(c.WinX) == "number" and type(c.WinY) == "number" then
        S.WinX = c.WinX; S.WinY = c.WinY; S.WinXSaved = true; S.WinYSaved = true
    end
    if c.ListFilter and c.ListFilter ~= "" then S.ListFilter = c.ListFilter end
    if c.ListSort and c.ListSort ~= "" then S.ListSort = c.ListSort end
    if c.ListLocation and c.ListLocation ~= "" then S.ListLocation = c.ListLocation end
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
local function clearProg()
    S.Progress = {}; saveProg()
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
local KIND_ORDER = {"all", "fruit", "egg", "prompt", "click", "tool", "touch", "npc", "location"}
local LIST_FILTER_ORDER = {"all", "not_taken", "taken", "fruit", "egg", "prompt", "click", "tool", "touch", "npc", "location"}
local LIST_SORT_ORDER = {"dist_asc", "dist_desc", "name_asc", "name_desc", "kind", "loc"}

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
    local cur = o.Parent; local depth = 0
    while cur and cur ~= WS and depth < 3 do
        if isFruitStr(cur.Name) then return true end
        cur = cur.Parent; depth = depth + 1
    end
    return false
end

local kindCache = setmetatable({}, {__mode = "k"})
local KIND_CACHE_TTL = 2.0
local function detectKind(o)
    local cached = kindCache[o]
    if cached ~= nil then
        if cached.hit == false then
            if tick() - (cached.t or 0) < KIND_CACHE_TTL then return nil end
        elseif cached.exp and tick() < cached.exp then
            return cached[1], cached[2]
        end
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
            if prompt.Enabled or S.DeepScan then return "prompt", (prompt.ActionText or "?") end
        end
        local click = o:FindFirstChildWhichIsA("ClickDetector", true)
        if click then
            if click.Enabled ~= false or S.DeepScan then return "click", "Click" end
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
        if S.DeepScan and matchKeywords(o.Name, KEYWORDS.locations) then return "location", o.Name end
        return nil
    end)
    if ok2 and k then
        kindCache[o] = {k, a, exp = tick() + KIND_CACHE_TTL, hit = true}
        return k, a
    end
    kindCache[o] = {t = tick(), hit = false}
    return nil
end

-- ═══════════ LOCATION PATH ═══════════
local locationCache = setmetatable({}, {__mode = "k"})
local function getLocation(o)
    local cached = locationCache[o]; if cached then return cached end
    local parts = {}; local cur = o.Parent; local depth = 0
    while cur and cur ~= WS and cur ~= game and depth < 5 do
        if cur:IsA("Folder") or cur:IsA("Model") or cur:IsA("Configuration") then
            local nm = cur.Name
            if #nm > 0 and not nm:match("^%d+$") and not nm:match("^%-?%d+$") then
                table.insert(parts, 1, nm)
            end
        end
        cur = cur.Parent; depth = depth + 1
    end
    local result
    if #parts > 0 then result = table.concat(parts, " / ")
    else
        local p = objPos(o)
        if p then
            local cx = math.floor(p.X / 500) * 500
            local cz = math.floor(p.Z / 500) * 500
            result = ("Зона %d,%d"):format(cx/500, cz/500)
        else result = "Неизвестно" end
    end
    locationCache[o] = result; return result
end

-- ═══════════ STATE MUTATORS ═══════════
local function setSpeed(on, val)
    S.Speed.on = on; if val then S.Speed.val = val end
    untrack("speed")
    if not on then
        local h = getHum(); if h then spcall(function() h.WalkSpeed = 16 end) end; return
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
        local h = getHum(); if h then spcall(function() h.UseJumpPower = true; h.JumpPower = 50 end) end; return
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

local function startAFK()
    S.AFK = true
    if S.afkThread then pcall(function() task.cancel(S.afkThread) end) end
    S.afkThread = task.spawn(function()
        while S.AFK do
            task.wait(jitter(60, 0.2))
            if not S.AFK then break end
            pcall(function()
                local vim = game:GetService("VirtualUser")
                vim:CaptureController()
                local p = Vector2.new(math.random(200, 800), math.random(200, 600))
                local p2 = p + Vector2.new(math.random(-60, 60), math.random(-60, 60))
                vim:MoveMouse(p, p2)
                if math.random() < 0.4 then vim:ClickButton1(p2) end
            end)
        end
    end)
    _G.__KAISAR_V582._afkThread = S.afkThread
end
local function stopAFK()
    S.AFK = false
    if S.afkThread then pcall(function() task.cancel(S.afkThread) end); S.afkThread = nil end
end

-- ═══════════ FLY ═══════════
local function startFly()
    S.Fly.on = true; untrack("fly")
    track("fly", RunService.Heartbeat:Connect(function()
        if not S.Fly.on then return end
        local char = LP.Character; if not char then return end
        local hrp = char:FindFirstChild("HumanoidRootPart"); if not hrp then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then spcall(function() hum.PlatformStand = true end) end
        local bv = hrp:FindFirstChild(BV_NAME)
        if not bv then
            bv = Instance.new("BodyVelocity"); bv.Name = BV_NAME
            bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
            bv.P = 12500; bv.Parent = hrp
        end
        local bg = hrp:FindFirstChild(BG_NAME)
        if not bg then
            bg = Instance.new("BodyGyro"); bg.Name = BG_NAME
            bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
            bg.P = 12500; bg.D = 100; bg.Parent = hrp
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
    S.Fly.on = false; untrack("fly")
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
    S.Noclip.on = true; untrack("noclip")
    track("noclip", RunService.Stepped:Connect(function()
        if not S.Noclip.on then return end
        local ch = LP.Character; if not ch then return end
        local saved = S.Noclip.saved
        for _, p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then
                if saved[p] == nil then saved[p] = p.CanCollide end
                if p.CanCollide then spcall(function() p.CanCollide = false end) end
            end
        end
    end))
end
local function stopNoclip()
    S.Noclip.on = false; untrack("noclip")
    for part, orig in pairs(S.Noclip.saved) do
        if part and part.Parent then spcall(function() part.CanCollide = orig end) end
    end
    S.Noclip.saved = setmetatable({}, {__mode = "k"})
end
local function applyInvisible()
    local ch = LP.Character; if not ch then return end
    local saved = S.Invisible.saved
    for _, p in ipairs(ch:GetDescendants()) do
        if p:IsA("BasePart") then
            if saved[p] == nil then saved[p] = { t = p.Transparency, l = p.LocalTransparencyModifier } end
            spcall(function() p.LocalTransparencyModifier = 1; p.Transparency = 1 end)
        elseif p:IsA("Decal") then
            if saved[p] == nil then saved[p] = { t = p.Transparency } end
            spcall(function() p.Transparency = 1 end)
        end
    end
end
local function startInvisible()
    S.Invisible.on = true; applyInvisible(); untrack("invis")
    track("invis", RunService.Heartbeat:Connect(function()
        if S.Invisible.on then applyInvisible() end
    end))
end
local function stopInvisible()
    S.Invisible.on = false; untrack("invis")
    for obj, orig in pairs(S.Invisible.saved) do
        if obj and obj.Parent then
            if obj:IsA("BasePart") then
                spcall(function() obj.LocalTransparencyModifier = orig.l or 0; obj.Transparency = orig.t or 0 end)
            elseif obj:IsA("Decal") then
                spcall(function() obj.Transparency = orig.t or 0 end)
            end
        end
    end
    S.Invisible.saved = setmetatable({}, {__mode = "k"})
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
    Lighting.Ambient = Color3.new(1,1,1); Lighting.OutdoorAmbient = Color3.new(1,1,1)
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
                spcall(function() hl.Adornee = plr.Character end)
                local parented = false
                spcall(function() hl.Parent = game:GetService("CoreGui"); parented = true end)
                if not parented then spcall(function() hl.Parent = PlayerGui end) end
                S.ESPPlayers.highlights[plr] = hl
            end
        end
    end
end
local function startPlayerESP()
    S.ESPPlayers.on = true; spcall(refreshPlayerESP)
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
    S.ESPPlayers.on = false; untrack("espDrawLoop"); spcall(refreshPlayerESP)
end
track("espPlayerAdded", Players.PlayerAdded:Connect(function()
    if S.ESPPlayers.on then task.defer(refreshPlayerESP) end
end))
track("espPlayerRemoving", Players.PlayerRemoving:Connect(function()
    if S.ESPPlayers.on then task.defer(refreshPlayerESP) end
end))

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
    S.Freecam.on = false; untrack("freecam"); untrack("freecamMouse")
    local cam = WS.CurrentCamera
    if cam and S.Freecam.savedType then
        cam.CameraType = S.Freecam.savedType
        if S.Freecam.savedCF then cam.CFrame = S.Freecam.savedCF end
    end
end
local function startAntiVoid()
    S.AntiVoid.on = true; untrack("antivoid")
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
    S.ClickTP.on = true; local mouse = LP:GetMouse(); untrack("clicktp")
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
    S.AntiRagdoll.on = true; untrack("ragdoll")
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
    S.CharScale.on = true; applyCharScale(); untrack("scale")
    track("scale", RunService.Heartbeat:Connect(function()
        if S.CharScale.on then applyCharScale() end
    end))
end
local function stopCharScale()
    S.CharScale.on = false; untrack("scale")
    S.CharScale.val = 1; applyCharScale()
end
local function startSpectate(plr)
    if not plr or not plr.Character then return false end
    S.Spectate.on = true; S.Spectate.target = plr; untrack("spectate")
    track("spectate", RunService.RenderStepped:Connect(function()
        if not S.Spectate.on then return end
        local t = S.Spectate.target
        if not t or not t.Character then return end
        local hrp = t.Character:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local cam = WS.CurrentCamera
        if cam then
            cam.CameraType = Enum.CameraType.Scriptable
            cam.CFrame = hrp.CFrame
        end
    end))
    return true
end
local function stopSpectate()
    local wasOn = S.Spectate.on
    S.Spectate.on = false; S.Spectate.target = nil; untrack("spectate")
    -- FIX #8: не сбрасывать камеру, если Freecam активен
    if wasOn and not S.Freecam.on then
        local cam = WS.CurrentCamera
        if cam then cam.CameraType = Enum.CameraType.Custom end
    end
end

-- ═══════════ ONE SHOT (NEW) ═══════════
local _oneshotLast = 0
local _oneShotHumanoids = {}
local _oneShotLastScan = 0

local function oneShotAuraTick()
    local myChar = LP.Character; if not myChar then return end
    local hrp = myChar:FindFirstChild("HumanoidRootPart"); if not hrp then return end
    local myPos = hrp.Position

    -- обновлять кэш гуманоидов раз в 2 сек
    if tick() - _oneShotLastScan > 2 then
        _oneShotLastScan = tick()
        _oneShotHumanoids = {}
        local okD, desc = pcall(function() return WS:GetDescendants() end)
        if okD and desc then
            for _, o in ipairs(desc) do
                if o:IsA("Humanoid") then table.insert(_oneShotHumanoids, o) end
            end
        end
    end

    for _, o in ipairs(_oneShotHumanoids) do
        if o.Parent and o.Health > 0 then
            local parent = o.Parent
            if not Players:GetPlayerFromCharacter(parent) then
                local root = parent:FindFirstChild("HumanoidRootPart") or parent:FindFirstChildWhichIsA("BasePart")
                if root and (root.Position - myPos).Magnitude <= 15 then
                    spcall(function()
                        if o.TakeDamage then pcall(function() o:TakeDamage(math.huge) end) end
                        if o.Health > 0 then pcall(function() o.Health = 0 end) end
                    end)
                end
            end
        end
    end
end

local function startOneShot()
    S.OneShot.on = true
    untrack("oneshotAura")
    track("oneshotAura", RunService.Heartbeat:Connect(function()
        if not S.OneShot.on then return end
        if tick() - _oneshotLast < 0.15 then return end
        _oneshotLast = tick()
        spcall(oneShotAuraTick)
    end))
end
local function stopOneShot()
    S.OneShot.on = false
    untrack("oneshotAura")
end

-- ═══════════ TP / SPAWN ═══════════
local function tpTo(p)
    if not p or not getRoot() then return false end
    local r = getRoot(); if not r then return false end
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

-- ═══════════ VISUAL FX (pooled) ═══════════
local gui, tpFlash, tpBurst, diagPanel, diagText
local pulseRing, pulseStroke, pulseTween, pulseStrokeTween, pulseBusy, pulseGen = nil, nil, nil, nil, false, 0

local function ensurePulseRing()
    if pulseRing and pulseRing.Parent then return end
    pulseRing = mk("Frame", {
        Size = UDim2.new(0, 80, 0, 80), Position = UDim2.new(0.5, -40, 0.5, -40),
        BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 151, Visible = false,
    }, gui)
    round(pulseRing, 40)
    pulseStroke = stroke(pulseRing, C.cyan, 4, 0)
end

local function screenPulse(col, big)
    -- FIX #5: поколенческий счётчик
    pulseGen = pulseGen + 1
    local myGen = pulseGen
    spcall(function()
        ensurePulseRing()
        if pulseTween then pcall(function() pulseTween:Cancel() end) end
        if pulseStrokeTween then pcall(function() pulseStrokeTween:Cancel() end) end
        pulseBusy = true
        local startSize = big and 120 or 80
        local endSize = big and 700 or 520
        pulseRing.Size = UDim2.new(0, startSize, 0, startSize)
        pulseRing.Position = UDim2.new(0.5, -startSize/2, 0.5, -startSize/2)
        pulseRing.Visible = true
        if pulseStroke then pulseStroke.Color = col or C.cyan; pulseStroke.Thickness = big and 6 or 4; pulseStroke.Transparency = 0 end
        local dur = big and 0.75 or 0.55
        pulseTween = TweenSvc:Create(pulseRing, TweenInfo.new(dur, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Size = UDim2.new(0, endSize, 0, endSize),
            Position = UDim2.new(0.5, -endSize/2, 0.5, -endSize/2),
        })
        pulseTween:Play()
        if pulseStroke then
            pulseStrokeTween = TweenSvc:Create(pulseStroke, TweenInfo.new(dur), {Transparency = 1})
            pulseStrokeTween:Play()
        end
        task.delay(dur + 0.1, function()
            if pulseGen == myGen then
                pulseBusy = false
                if pulseRing then spcall(function() pulseRing.Visible = false end) end
            end
        end)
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

-- FIX #2/#3: watchdog с флагом остановки
_G.__KAISAR_V582._charWatchdogRun = true
_G.__KAISAR_V582._charWatchdog = task.spawn(function()
    while _G.__KAISAR_V582 and _G.__KAISAR_V582._charWatchdogRun do
        task.wait(5)
        if not _G.__KAISAR_V582 or not _G.__KAISAR_V582._charWatchdogRun then break end
        if not S._conns.charAdded then
            spcall(function()
                track("charAdded", LP.CharacterAdded:Connect(function()
                    task.wait(0.6)
                    if S.God then startGod() end
                    if not S.SpawnPos then autoSpawn() end
                    if S.Invisible.on then task.wait(0.3); applyInvisible() end
                    if S.CharScale.on then task.wait(0.3); applyCharScale() end
                end))
            end)
        end
    end
end)

-- ═══════════ SCAN ENGINE ═══════════
-- forward-declared: refreshItemList и locDD определяются в tabFarm, используются автофармом
local refreshItemList, locDD

local function scanAllProgressive(onProgress)
    S.ScanAbort = false
    local t0 = tick()
    S.Items = {}
    S.ScanStats.byKind = {fruit=0, egg=0, prompt=0, click=0, tool=0, touch=0, npc=0, location=0}
    local r = getRoot()
    if not r then return 0 end
    local myPos = r.Position

    kindCache = setmetatable({}, {__mode = "k"})
    locationCache = setmetatable({}, {__mode = "k"})

    local candidates, seen = {}, {}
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
    local uid = 0
    local myChar = LP.Character
    local bp = getBP()
    local skipRoots = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then table.insert(skipRoots, plr.Character) end
    end

    local locationSet = {}
    for i = 1, total do
        -- FIX #12: прерывание скана
        if S.ScanAbort then break end
        -- FIX #6: обновление myChar/myPos каждые 200 итераций
        if i % 200 == 0 then
            myChar = LP.Character
            local r2 = getRoot()
            if r2 then myPos = r2.Position end
        end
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
            local key
            if kind == "npc" then
                key = o:GetFullName()
            else
                key = o.Name.."_"..math.floor(p.X).."_"..math.floor(p.Y).."_"..math.floor(p.Z)
            end
            uid = uid + 1
            table.insert(S.Items, {
                uid=uid, obj=o, pos=p, dist=d, name=o.Name, key=key,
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

    table.sort(S.Items, function(a, b) return a.dist < b.dist end)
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
            local fired = false

            if API.fireproximityprompt then
                local okFire = spcall(function() fireproximityprompt(prompt) end)
                if okFire then
                    fired = true
                    task.wait(0.3)
                    if not prompt.Parent or not prompt.Enabled then
                        activated = true
                        tpBackIfPossible("grab-prompt")
                    end
                end
            end

            if not activated and not fired and prompt.Parent and prompt.Enabled then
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

            if activated or fired then
                if not activated then
                    activated = true
                    tpBackIfPossible("grab-prompt-fired")
                end
                S.Prof.grabMs = S.Prof.grabMs * 0.9 + (tick() - t0) * 1000 * 0.1
                return true, "prompt"
            end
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
        S.Prof.grabMs = S.Prof.grabMs * 0.9 + (tick() - t0) * 1000 * 0.1
        return true, "click"
    end

    if API.firetouchinterest then
        local myChar = LP.Character
        if myChar then
            local myPart = myChar:FindFirstChild("HumanoidRootPart") or myChar:FindFirstChildWhichIsA("BasePart")
            local touchPart = nil
            if o:IsA("BasePart") then touchPart = o
            elseif o:IsA("Model") then touchPart = o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart") end
            if myPart and touchPart then
                spcall(function() firetouchinterest(touchPart, myPart, 0) end)
                task.wait(0.05)
                spcall(function() firetouchinterest(touchPart, myPart, 1) end)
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
    if not item or not item.obj or not item.obj.Parent then return false, "пропал" end
    if not getRoot() then return false, "нет персонажа" end
    if not S.SpawnPos then
        if not autoSpawn() then return false, "спавн не задан" end
    end
    S.ScanStats.grabAttempt = S.ScanStats.grabAttempt + 1
    sound(SFX.tp)
    local grabPos = item.pos + Vector3.new(0, 2, 0)
    tpTo(grabPos)
    task.wait(0.05)
    local okG, why = grabAndVerify(item.obj, holdBarFrame, holdBarFill)
    task.wait(0.25)
    if okG then
        S.Total = S.Total + 1
        S.SessionTaken = S.SessionTaken + 1
        if not S.Progress[item.key] then S.Progress[item.key] = true end
        -- targeted ESP cleanup для этого предмета
        if S.ItemESP.on and item.uid then
            spcall(function()
                local hl = S.ItemESP.highlights[item.uid]
                if hl and hl.Parent then hl:Destroy() end
                S.ItemESP.highlights[item.uid] = nil
                local bb = S.ItemESP.billboards[item.uid]
                if bb and bb.Parent then bb:Destroy() end
                S.ItemESP.billboards[item.uid] = nil
            end)
        end
        -- мгновенно обновить строку в списке
        if S._itemRows and S._itemRows[item.uid] then
            local r2 = S._itemRows[item.uid]
            if r2.nm then r2.nm.TextColor3 = C.green end
            if r2.markBtn then
                r2.markBtn.Text = "✓"
                r2.markBtn.BackgroundColor3 = C.green
            end
        end
        return true, "ok"
    end
    return false, why or "провал"
end

-- ═══════════ AUTOFARM v2 ═══════════
local AUTOFARM_MAX_RETRIES = 3
local _afSaveTick = 0

local function pickAutofarmTarget()
    local myChar = LP.Character; if not myChar then return nil end
    local hrp = myChar:FindFirstChild("HumanoidRootPart"); if not hrp then return nil end
    local myPos = hrp.Position
    local best, bestScore = nil, math.huge
    local mode = S.AutoFarm.mode
    for _, item in ipairs(S.Items) do
        if item.obj and item.obj.Parent and not S.Progress[item.key] and item.kind ~= "location" then
            local fails = S.AutoFarm.failed[item.key] or 0
            if fails < AUTOFARM_MAX_RETRIES then
                if mode == "all" or mode == item.kind then
                    local score = item.dist or ((item.pos - myPos).Magnitude)
                    if score < bestScore then best = item; bestScore = score end
                end
            end
        end
    end
    return best
end

local function autoFarmStats()
    local total, taken, failed = 0, 0, 0
    for _, item in ipairs(S.Items) do
        if item.kind ~= "location" then
            total = total + 1
            if S.Progress[item.key] then taken = taken + 1
            elseif (S.AutoFarm.failed[item.key] or 0) >= AUTOFARM_MAX_RETRIES then
                failed = failed + 1
            end
        end
    end
    return total, taken, failed
end

local function autoFarmLoop()
    S._lastEventText = "Автофарм: старт"
    while S.AutoFarm.on do
        if not isAlive() or not getRoot() then
            task.wait(0.5); continue
        end

        local target = pickAutofarmTarget()
        if not target then
            if S.ScanRunning then task.wait(0.3); continue end
            local total, taken, failed = autoFarmStats()
            if total > 0 and taken + failed >= total then
                S.AutoFarm.failed = {}
                S._lastEventText = "Автофарм: полный проход, сброс провалов"
            end
            S._lastEventText = "Автофарм: пересканирование..."
            scanAllProgressive(nil)
            if locDD then spcall(locDD.Refresh) end
            if refreshItemList then spcall(refreshItemList) end
            if S.ItemESP.on and refreshItemESP then spcall(refreshItemESP) end
            task.wait(0.8)
            continue
        end

        local okG, why = stealOne(target, nil, nil)
        if okG then
            S.AutoFarm.failed[target.key] = nil
            local t, tk, fl = autoFarmStats()
            S._lastEventText = ("Автофарм ✓ %s | %d/%d (✗%d)"):format(target.name, tk, t, fl)
        else
            local cur = (S.AutoFarm.failed[target.key] or 0) + 1
            S.AutoFarm.failed[target.key] = cur
            S._lastEventText = ("Автофарм ✗ %s (%s) ×%d"):format(target.name, tostring(why), cur)
        end

        -- FIX #11: throttle saveProg
        if tick() - _afSaveTick > 5 then
            saveProg()
            _afSaveTick = tick()
        end

        task.wait(S.AutoFarm.delay)
    end
end

local function startAutoFarm()
    if S.AutoFarm.thread then return end
    S.AutoFarm.on = true
    _afSaveTick = tick()
    S.AutoFarm.thread = task.spawn(function()
        spcall(autoFarmLoop)
        S.AutoFarm.thread = nil
        saveProg()
        S._lastEventText = "Автофарм: стоп"
    end)
    _G.__KAISAR_V582._autoFarmThread = S.AutoFarm.thread
end

local function stopAutoFarm()
    S.AutoFarm.on = false
    if S.AutoFarm.thread then
        pcall(function() task.cancel(S.AutoFarm.thread) end)
        S.AutoFarm.thread = nil
    end
end

-- ═══════════ UI BUILD ═══════════
gui = Instance.new("ScreenGui")
gui.Name = GUI_NAME
gui.ResetOnSpawn = false
gui.DisplayOrder = 100
gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
gui.Parent = PlayerGui
gui.IgnoreGuiInset = true
_G.__KAISAR_V582._gui = gui

tpFlash = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.cyan, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 150 }, gui)
tpBurst = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.green, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 152 }, gui)

-- ═══════════ ITEM ESP ═══════════
local ESP_MAX_ITEMS = 150
local refreshItemESP
local function startItemESP() S.ItemESP.on = true; if refreshItemESP then spcall(refreshItemESP) end end
local function stopItemESP() S.ItemESP.on = false; if refreshItemESP then spcall(refreshItemESP) end end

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
    for _, d in pairs(S.ItemESP.drawings) do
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
        -- FIX #1: Adornee через getAdornee (Tool/Model безопасно)
        local adornee = getAdornee(item)
        if adornee then
            local kInfo = KIND_INFO[item.kind] or KIND_INFO.prompt
            local taken = S.Progress[item.key] == true
            local id = item.uid or item.key

            local hl = Instance.new("Highlight")
            hl.FillColor = taken and C.green or kInfo.color
            hl.OutlineColor = C.gold
            hl.FillTransparency = 0.55; hl.OutlineTransparency = 0
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            spcall(function() hl.Adornee = adornee end)
            local parented = false
            pcall(function() hl.Parent = game:GetService("CoreGui"); parented = true end)
            if not parented then pcall(function() hl.Parent = PlayerGui end) end
            S.ItemESP.highlights[id] = hl

            if adornee:IsA("BasePart") then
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
                S.ItemESP.billboards[id] = bg
            end
            created = created + 1
        end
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
            spcall(function() diagPanel.Visible = false end); continue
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
        if S.OneShot.on then flags = flags.."1S " end
        if S.ScanRunning then flags = flags.."СКАН " end
        if flags == "" then flags = "—" end
        local bk = S.ScanStats.byKind
        local scanState = S.ScanRunning and "идёт" or (S.ScanComplete and "готово" or "ожидание")
        spcall(function()
            diagText.Text = ('ТП:#%d ↩#%d | 📍%s | 👤%s\n🖐%d 🎒%d | 📋%d | 🗺️%d | <font color="#fbbf24">%s</font>\n<font color="#38bdf8">🍎%d 🥚%d 🔘%d 👆%d 🛠%d 👋%d 👤%d 📍%d</font>\n<font color="#94a3b8">скан %s · %.1fмс · тп %.1fмс · грэб %.1fмс</font>\n<font color="#94a3b8">%s</font>'):format(
                S.TPCount, S.ScanStats.tpBackCount, spawnTxt, posTxt,
                toolsInChar, toolsInBP, #S.Items, S.ScanStats.locations, flags,
                bk.fruit or 0, bk.egg or 0, bk.prompt or 0, bk.click or 0,
                bk.tool or 0, bk.touch or 0, bk.npc or 0, bk.location or 0,
                scanState, S.Prof.scanMs, S.Prof.tpMs, S.Prof.grabMs,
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
    -- FIX #7: авто-скрытие при зависании
    task.delay(90, function()
        if loadOverlay and loadOverlay.Visible and not S.ScanRunning then
            spcall(function() loadOverlay.Visible = false end)
        end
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
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "v58.2", TextColor3 = Color3.new(1,1,1),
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

-- ═══════════ CLEANUP ═══════════
local function cleanupAll()
    pcall(stopAutoFarm)
    if S.ScanThread then pcall(function() task.cancel(S.ScanThread) end); S.ScanThread = nil end
    if S.afkThread then pcall(function() task.cancel(S.afkThread) end); S.afkThread = nil end
    pcall(stopOneShot)
    pcall(stopFly); pcall(stopFreecam); pcall(stopSpectate)
    pcall(stopNoclip); pcall(stopInvisible); pcall(stopFullbright)
    pcall(stopAntiVoid); pcall(stopClickTP); pcall(stopAntiRagdoll)
    pcall(stopCharScale); pcall(stopGod)
    pcall(setSpeed, false); pcall(setJump, false)
    pcall(stopItemESP); pcall(stopPlayerESP)
    S.God = false; S.AFK = false
    S.ScanRunning = false; S.ScanAbort = true; S.ScanComplete = false
    S.AutoFarm.on = false
    -- FIX #3: остановить watchdog
    if _G.__KAISAR_V582 then _G.__KAISAR_V582._charWatchdogRun = false end
    if _G.__KAISAR_V582 and _G.__KAISAR_V582._charWatchdog then
        pcall(function() task.cancel(_G.__KAISAR_V582._charWatchdog) end)
    end
    spcall(function() loadOverlay.Visible = false end)
    disconnectAll()
end
_G.__KAISAR_V582._cleanup = cleanupAll

local minBtn = mkHeaderBtn("−", -60, function() setMinimized(not S.Minimized) end)
local closeBtn = mkHeaderBtn("✕", -30, function()
    saveCfg(); saveProg(); cleanupAll(); gui:Destroy(); _G.__KAISAR_V582 = nil
end)
closeBtn.BackgroundColor3 = C.red

local progBg = mk("Frame", { Size = UDim2.new(1, -20, 0, 4), Position = UDim2.new(0, 10, 0, 52),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 3 }, header)
round(progBg, 2)
local progressBar = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.green,
    BorderSizePixel = 0, ZIndex = 4 }, progBg)
round(progressBar, 2); gradTri(progressBar, C.green, C.cyan, C.accent, 0)

-- ═══════════ TABS (3 tabs: farm, admin, auto) ═══════════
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
    if not tabFrames[name] then name = "farm" end
    S.ActiveTab = name
    for k, f in pairs(tabFrames) do f.Visible = (k == name) end
    for k, b in pairs(tabButtons) do
        spcall(function()
            if k == name then tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.accent, TextColor3 = Color3.new(1,1,1)})
            else tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.card2, TextColor3 = C.text2}) end
        end)
    end
    saveCfg()
end
local function addTab(name, label, icon)
    local btn = mk("TextButton", { Size = UDim2.new(1/TAB_COUNT, -4, 1, 0),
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

setMinimized = function(v)
    S.Minimized = v; saveCfg()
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

-- Drag
do
    local drag, ds, sp = false, nil, nil
    header.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then
            drag = true; ds = i.Position; sp = win.Position
        end
    end)
    track("uiDragEnd", UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 and drag then
            drag = false
            S.WinX = win.Position.X.Offset; S.WinY = win.Position.Y.Offset
            S.WinXSaved = true; S.WinYSaved = true
            saveCfg()
        end
    end))
    track("uiDragMove", UIS.InputChanged:Connect(function(i)
        if drag and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - ds
            win.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
        end
    end))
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
local slider_conn_seq = 0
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
    slider_conn_seq = slider_conn_seq + 1
    local cid = slider_conn_seq
    track("sliderBegin_"..cid, db.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then dg = true; setX(i.Position.X) end
    end))
    track("sliderMove_"..cid, UIS.InputChanged:Connect(function(i)
        if dg and i.UserInputType == Enum.UserInputType.MouseMovement then setX(i.Position.X) end
    end))
    track("sliderEnd_"..cid, UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then dg = false end
    end))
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
local function mkInput(parent, placeholder, init, cb, order, height)
    local wrap = mk("Frame", { Size = UDim2.new(1,0,0,height or 32), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(wrap, 8); stroke(wrap, C.border, 1, 0.3)
    local tb = mk("TextBox", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0, 8, 0, 0),
        BackgroundTransparency = 1, Text = init or "", PlaceholderText = placeholder or "",
        PlaceholderColor3 = C.dim, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false, ZIndex = 4 }, wrap)
    local deb = 0
    tb:GetPropertyChangedSignal("Text"):Connect(function()
        deb = deb + 1
        local my = deb
        task.delay(0.2, function()
            if deb == my then spcall(cb, tb.Text) end
        end)
    end)
    return tb
end
local function cycleBtn(parent, label, options, initIdx, cb, order, height)
    local idx = initIdx or 1
    local b = mk("TextButton", { Size = UDim2.new(1,0,0,height or 30), BackgroundColor3 = C.card,
        BorderSizePixel = 0, Text = "", TextColor3 = C.text, Font = Enum.Font.GothamBold,
        TextSize = 11, AutoButtonColor = false, Active = true, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(b, 7); stroke(b, C.border, 1, 0.3)
    local lbl = mk("TextLabel", { Size = UDim2.new(1,-20,1,0), Position = UDim2.new(0,10,0,0),
        BackgroundTransparency = 1, Text = "", TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, b)
    mk("TextLabel", { Size = UDim2.new(0,20,1,0), Position = UDim2.new(1,-20,0,0),
        BackgroundTransparency = 1, Text = "▾", TextColor3 = C.accent,
        Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, b)
    local function render()
        lbl.Text = label .. ": " .. tostring(options[idx])
    end
    render()
    b.MouseButton1Click:Connect(function()
        idx = idx % #options + 1
        render()
        spcall(cb, options[idx], idx)
    end)
    return b, function() return options[idx], idx end, function(i) idx = i; render() end
end

-- ═══════════ DROPDOWN (NEW — идеальные регионы) ═══════════
local function mkDropdown(parent, label, getOptions, onChange, order, height)
    height = height or 32
    local wrap = mk("Frame", { Size = UDim2.new(1,0,0,height), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3, ClipsDescendants = true }, parent)
    round(wrap, 8); stroke(wrap, C.border, 1, 0.3)
    local btn = mk("TextButton", { Size = UDim2.new(1,0,0,height), BackgroundColor3 = C.card,
        BorderSizePixel = 0, Text = "", AutoButtonColor = false, Active = true, ZIndex = 5 }, wrap)
    local lbl = mk("TextLabel", { Size = UDim2.new(1,-28,1,0), Position = UDim2.new(0,10,0,0),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 }, btn)
    mk("TextLabel", { Size = UDim2.new(0,20,1,0), Position = UDim2.new(1,-20,0,0),
        BackgroundTransparency = 1, Text = "▾", TextColor3 = C.accent,
        Font = Enum.Font.GothamBold, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, btn)

    local listFrame = mk("ScrollingFrame", { Size = UDim2.new(1,0,0,220),
        Position = UDim2.new(0,0,0,height), BackgroundColor3 = C.bgDeep,
        BorderSizePixel = 0, ZIndex = 10, Visible = false,
        CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
        ScrollBarImageColor3 = C.accent }, wrap)
    pcall(function() listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0,2) }, listFrame)

    local st = { Value = nil, Expanded = false }
    local function clearList()
        for _, c in ipairs(listFrame:GetChildren()) do
            if c:IsA("TextButton") or c:IsA("TextLabel") then c:Destroy() end
        end
    end
    local function render()
        clearList()
        local opts = getOptions and getOptions() or {}
        if #opts == 0 then
            mk("TextLabel", { Size = UDim2.new(1,-6,0,26), BackgroundTransparency = 1,
                Text = "пусто", TextColor3 = C.dim, Font = Enum.Font.GothamItalic,
                TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 11 }, listFrame)
            return
        end
        for i, opt in ipairs(opts) do
            local text = opt.label or tostring(opt)
            local b = mk("TextButton", { Size = UDim2.new(1,-6,0,26), BackgroundColor3 = C.card2,
                BorderSizePixel = 0, Text = text, TextColor3 = C.text,
                Font = Enum.Font.GothamSemibold, TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = false,
                Active = true, LayoutOrder = i, ZIndex = 11 }, listFrame)
            round(b, 6)
            mk("UIPadding", { PaddingLeft = UDim.new(0,8), PaddingRight = UDim.new(0,8) }, b)
            b.MouseButton1Click:Connect(function()
                st.Value = opt
                lbl.Text = label .. ": " .. text
                st.Expanded = false
                listFrame.Visible = false
                wrap.Size = UDim2.new(1,0,0,height)
                if onChange then spcall(onChange, opt) end
            end)
        end
    end
    btn.MouseButton1Click:Connect(function()
        st.Expanded = not st.Expanded
        listFrame.Visible = st.Expanded
        wrap.Size = st.Expanded and UDim2.new(1,0,0,height + 220) or UDim2.new(1,0,0,height)
        if st.Expanded then render() end
    end)
    st.Set = function(v)
        st.Value = v
        lbl.Text = label .. ": " .. tostring(v and (v.label or v) or "—")
    end
    st.Refresh = function() if st.Expanded then render() end end
    st.Collapse = function()
        st.Expanded = false
        listFrame.Visible = false
        wrap.Size = UDim2.new(1,0,0,height)
    end
    return st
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
    if #logLines > 100 then table.remove(logLines) end
    if logLbl and logLbl.Parent then
        local out = {}
        for i, e in ipairs(logLines) do
            if i > 15 then break end
            local c = e.color
            local colHex = string.format("%02x%02x%02x",
                math.floor(c.R*255), math.floor(c.G*255), math.floor(c.B*255))
            table.insert(out, ('<font color="#%s">%s</font>'):format(colHex, e.text))
        end
        logLbl.Text = table.concat(out, "\n")
    end
end

-- ═══════════ ITEM LIST (полный, без капа) ═══════════
local itemListFrame, itemListStatsLbl

local function getLocationList()
    local counts = {}
    local total = 0
    for _, item in ipairs(S.Items) do
        local loc = item.location or "Неизвестно"
        counts[loc] = (counts[loc] or 0) + 1
        total = total + 1
    end
    local list = { { location = "all", label = ("Все локации (%d)"):format(total), count = total } }
    local sorted = {}
    for loc, cnt in pairs(counts) do
        table.insert(sorted, { location = loc, count = cnt })
    end
    table.sort(sorted, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.location < b.location
    end)
    for _, e in ipairs(sorted) do
        table.insert(list, {
            location = e.location,
            label = ("%s  [%d]"):format(e.location, e.count),
            count = e.count,
        })
    end
    return list
end

local function getFilteredItems()
    local query = string.lower(S.ListQuery or "")
    local out = {}
    for _, item in ipairs(S.Items) do
        local pass = true
        if S.ListLocation and S.ListLocation ~= "all" then
            if item.location ~= S.ListLocation then pass = false end
        end
        if pass and S.ListFilter and S.ListFilter ~= "all" then
            if S.ListFilter == "taken" then
                if not S.Progress[item.key] then pass = false end
            elseif S.ListFilter == "not_taken" then
                if S.Progress[item.key] then pass = false end
            elseif S.ListFilter ~= item.kind then
                pass = false
            end
        end
        if pass and query ~= "" then
            if not string.find(string.lower(item.name), query, 1, true) then pass = false end
        end
        if pass then table.insert(out, item) end
    end
    local sort = S.ListSort or "dist_asc"
    if sort == "dist_asc" then
        table.sort(out, function(a, b) return a.dist < b.dist end)
    elseif sort == "dist_desc" then
        table.sort(out, function(a, b) return a.dist > b.dist end)
    elseif sort == "name_asc" then
        table.sort(out, function(a, b) return a.name < b.name end)
    elseif sort == "name_desc" then
        table.sort(out, function(a, b) return a.name > b.name end)
    elseif sort == "kind" then
        table.sort(out, function(a, b)
            if a.kind ~= b.kind then return a.kind < b.kind end
            return a.dist < b.dist
        end)
    elseif sort == "loc" then
        table.sort(out, function(a, b)
            if a.location ~= b.location then return a.location < b.location end
            return a.dist < b.dist
        end)
    end
    return out
end

local _renderGen = 0
local function makeItemRow(item, order)
    local taken = S.Progress[item.key] == true
    local kInfo = KIND_INFO[item.kind] or KIND_INFO.prompt
    local row = mk("Frame", { Size = UDim2.new(1, -8, 0, 44), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order, ZIndex = 3 }, itemListFrame)
    round(row, 6); stroke(row, taken and C.green or C.border, 1, 0.4)

    local ic = mk("TextLabel", { Size = UDim2.new(0, 28, 0, 28), Position = UDim2.new(0, 6, 0.5, -14),
        BackgroundColor3 = kInfo.color, BorderSizePixel = 0, Text = kInfo.icon,
        TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, row)
    round(ic, 6); ic.BackgroundTransparency = 0.7

    local nm = mk("TextLabel", { Size = UDim2.new(1, -230, 0, 14), Position = UDim2.new(0, 40, 0, 4),
        BackgroundTransparency = 1, Text = item.name, TextColor3 = taken and C.green or C.text,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 }, row)

    local loc = mk("TextLabel", { Size = UDim2.new(1, -230, 0, 12), Position = UDim2.new(0, 40, 0, 19),
        BackgroundTransparency = 1, Text = item.location or "?", TextColor3 = C.text2,
        Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 }, row)

    local dist = mk("TextLabel", { Size = UDim2.new(0, 48, 1, 0), Position = UDim2.new(1, -186, 0, 0),
        BackgroundTransparency = 1, Text = fmtDist(item.dist), TextColor3 = C.cyan,
        Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right,
        ZIndex = 4 }, row)

    local tpBtn = mk("TextButton", { Size = UDim2.new(0, 42, 0, 22), Position = UDim2.new(1, -134, 0.5, -11),
        BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "TP",
        TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9,
        AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
    round(tpBtn, 5)
    tpBtn.MouseButton1Click:Connect(function()
        if item.obj and item.obj.Parent then
            tpTo(item.pos + Vector3.new(0, 2, 0))
            sound(SFX.tp)
        end
    end)

    local stealBtn = mk("TextButton", { Size = UDim2.new(0, 42, 0, 22), Position = UDim2.new(1, -88, 0.5, -11),
        BackgroundColor3 = C.green, BorderSizePixel = 0, Text = "Взять",
        TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 8,
        AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
    round(stealBtn, 5)
    stealBtn.MouseButton1Click:Connect(function()
        spcall(function()
            local okG, why = stealOne(item, nil, nil)
            if okG then
                S._lastEventText = ("Взято: %s"):format(item.name)
            else
                S._lastEventText = ("Провал: %s (%s)"):format(item.name, tostring(why))
            end
            saveProg()
        end)
    end)

    local markBtn = mk("TextButton", { Size = UDim2.new(0, 42, 0, 22), Position = UDim2.new(1, -42, 0.5, -11),
        BackgroundColor3 = taken and C.green or C.card2, BorderSizePixel = 0,
        Text = taken and "✓" or "○", TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false,
        Active = true, ZIndex = 5 }, row)
    round(markBtn, 5)
    markBtn.MouseButton1Click:Connect(function()
        if S.Progress[item.key] then S.Progress[item.key] = nil
        else S.Progress[item.key] = true end
        saveProg()
        markBtn.Text = S.Progress[item.key] and "✓" or "○"
        markBtn.BackgroundColor3 = S.Progress[item.key] and C.green or C.card2
        nm.TextColor3 = S.Progress[item.key] and C.green or C.text
    end)

    S._itemRows[item.uid] = { row = row, nm = nm, markBtn = markBtn, stealBtn = stealBtn }
    return row
end

refreshItemList = function()
    if not itemListFrame then return end
    _renderGen = _renderGen + 1
    local myGen = _renderGen
    -- очистить старые строки
    for _, c in ipairs(itemListFrame:GetChildren()) do
        if c:IsA("Frame") or c:IsA("TextButton") then c:Destroy() end
    end
    S._itemRows = {}
    local items = getFilteredItems()
    local totalProgress = 0
    for _ in pairs(S.Progress) do totalProgress = totalProgress + 1 end
    if itemListStatsLbl then
        itemListStatsLbl.Text = ("Показано: %d / Найдено: %d / Взято: %d"):format(#items, #S.Items, totalProgress)
    end
    -- батч-рендер всех строк (без капа)
    task.spawn(function()
        local batch = 40
        local done = 0
        while done < #items and _renderGen == myGen do
            for i = done + 1, math.min(done + batch, #items) do
                if _renderGen ~= myGen then return end
                spcall(function() makeItemRow(items[i], i) end)
            end
            done = math.min(done + batch, #items)
            task.wait()
        end
    end)
end

-- ═══════════ TAB CONTENT — FARM ═══════════
section(tabFarm, "Сканирование", "🔍", 1, C.accent)

local scanStatsLbl = badge(tabFarm, "не сканировано", C.text2, 2, 24)

button(tabFarm, "🔍 Сканировать", C.accent, function()
    if S.ScanRunning then notify("Скан уже идёт", C.gold); return end
    task.spawn(function()
        S.ScanRunning = true
        S.ScanAbort = false
        showLoadOverlay()
        spcall(scanAllProgressive, updateLoadProgress)
        S.ScanRunning = false
        S.ScanComplete = true
        hideLoadOverlay()
        if refreshItemList then spcall(refreshItemList) end
        if locDD then spcall(locDD.Refresh) end
        if S.ItemESP.on and refreshItemESP then spcall(refreshItemESP) end
        sound(SFX.ok)
        notify(("Найдено: %d"):format(#S.Items), C.green)
        scanStatsLbl.Text = ("Найдено: %d · Локаций: %d"):format(S.ScanStats.found, S.ScanStats.locations)
    end)
end, 3, 36)

toggle(tabFarm, "Глубокий скан (Deep Scan)", S.DeepScan, function(v)
    S.DeepScan = v; saveCfg()
end, 4)

slider(tabFarm, "Дальность скана", 1000, 1e6, S.ScanRange, function(v)
    S.ScanRange = v; saveCfg()
end, 5, 0)

section(tabFarm, "Фильтры списка", "🎯", 10, C.gold)

-- DROPDOWN: локации (идеальный выбор региона)
locDD = mkDropdown(tabFarm, "Регион", function()
    return getLocationList()
end, function(opt)
    S.ListLocation = opt.location
    saveCfg()
    if refreshItemList then spcall(refreshItemList) end
end, 11, 32)
locDD.Set({ location = S.ListLocation,
    label = S.ListLocation == "all" and "Все локации" or S.ListLocation })

local filterLabels = {
    all = "Все", not_taken = "Не взято", taken = "Взято",
    fruit = "Фрукты", egg = "Яйца", prompt = "Промпты", click = "Клики",
    tool = "Инструменты", touch = "Касания", npc = "НПС", location = "Локации",
}
local filterIdx = 1
for i, k in ipairs(LIST_FILTER_ORDER) do if k == S.ListFilter then filterIdx = i; break end end
cycleBtn(tabFarm, "Фильтр", LIST_FILTER_ORDER, filterIdx, function(v)
    S.ListFilter = v
    saveCfg()
    if refreshItemList then spcall(refreshItemList) end
end, 12, 30)

local sortLabels = {
    dist_asc = "Ближние", dist_desc = "Дальние", name_asc = "А-Я",
    name_desc = "Я-А", kind = "По типу", loc = "По локации",
}
local sortIdx = 1
for i, k in ipairs(LIST_SORT_ORDER) do if k == S.ListSort then sortIdx = i; break end end
-- используем цикл-кнопку с локализованными подписями
do
    local idx2 = sortIdx
    local b = mk("TextButton", { Size = UDim2.new(1,0,0,30), BackgroundColor3 = C.card,
        BorderSizePixel = 0, Text = "", TextColor3 = C.text, Font = Enum.Font.GothamBold,
        TextSize = 11, AutoButtonColor = false, Active = true, LayoutOrder = 13, ZIndex = 3 }, tabFarm)
    round(b, 7); stroke(b, C.border, 1, 0.3)
    local lbl2 = mk("TextLabel", { Size = UDim2.new(1,-20,1,0), Position = UDim2.new(0,10,0,0),
        BackgroundTransparency = 1, Text = "", TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, b)
    mk("TextLabel", { Size = UDim2.new(0,20,1,0), Position = UDim2.new(1,-20,0,0),
        BackgroundTransparency = 1, Text = "▾", TextColor3 = C.accent,
        Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, b)
    local function render2()
        lbl2.Text = "Сортировка: " .. (sortLabels[LIST_SORT_ORDER[idx2]] or LIST_SORT_ORDER[idx2])
    end
    render2()
    b.MouseButton1Click:Connect(function()
        idx2 = idx2 % #LIST_SORT_ORDER + 1
        S.ListSort = LIST_SORT_ORDER[idx2]
        render2()
        saveCfg()
        if refreshItemList then spcall(refreshItemList) end
    end)
end

mkInput(tabFarm, "Поиск по имени...", S.ListQuery, function(v)
    S.ListQuery = v
    if refreshItemList then spcall(refreshItemList) end
end, 14, 32)

section(tabFarm, "Визуал", "👁", 20, C.cyan)

toggle(tabFarm, "ESP предметов", S.ItemESP.on, function(v)
    if v then startItemESP() else stopItemESP() end
    saveCfg()
end, 21)

toggle(tabFarm, "ESP игроков", S.ESPPlayers.on, function(v)
    if v then startPlayerESP() else stopPlayerESP() end
    saveCfg()
end, 22)

section(tabFarm, "Список найденных", "📋", 30, C.green)

itemListStatsLbl = badge(tabFarm, "0 / 0", C.text2, 31, 22)

-- список рендерится ВЕСЬ (без капа), батчами по 40
itemListFrame = mk("ScrollingFrame", {
    Size = UDim2.new(1, 0, 0, 440),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    ScrollBarThickness = 4,
    ScrollBarImageColor3 = C.accent,
    LayoutOrder = 32,
    ZIndex = 2,
}, tabFarm)
pcall(function() itemListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", {
    SortOrder = Enum.SortOrder.LayoutOrder,
    Padding = UDim.new(0, 3),
}, itemListFrame)

-- ═══════════ TAB CONTENT — ADMIN ═══════════
section(tabAdmin, "Движение", "🏃", 1, C.accent)

toggle(tabAdmin, "Speed Hack", S.Speed.on, function(v)
    setSpeed(v, S.Speed.val); saveCfg()
end, 2)

slider(tabAdmin, "WalkSpeed", 16, 1000, S.Speed.val, function(v)
    S.Speed.val = v
    if S.Speed.on then setSpeed(true, v) end
    saveCfg()
end, 3, 0)

toggle(tabAdmin, "Jump Power", S.Jump.on, function(v)
    setJump(v, S.Jump.val); saveCfg()
end, 4)

slider(tabAdmin, "JumpPower", 50, 2000, S.Jump.val, function(v)
    S.Jump.val = v
    if S.Jump.on then setJump(true, v) end
    saveCfg()
end, 5, 0)

toggle(tabAdmin, "Fly (WASD + Space/Shift)", S.Fly.on, function(v)
    if v then startFly() else stopFly() end
    saveCfg()
end, 6)

slider(tabAdmin, "Fly Speed", 10, 500, S.Fly.speed, function(v)
    S.Fly.speed = v; saveCfg()
end, 7, 0)

section(tabAdmin, "Защита", "🛡", 10, C.green)

toggle(tabAdmin, "God Mode", S.God, function(v)
    S.God = v
    if v then startGod() else stopGod() end
    saveCfg()
end, 11)

toggle(tabAdmin, "Ваншот (моб с 1 удара)", S.OneShot.on, function(v)
    if v then startOneShot() else stopOneShot() end
    saveCfg()
end, 12)

toggle(tabAdmin, "Anti-Void", S.AntiVoid.on, function(v)
    if v then startAntiVoid() else stopAntiVoid() end
    saveCfg()
end, 13)

toggle(tabAdmin, "Anti-Ragdoll", S.AntiRagdoll.on, function(v)
    if v then startAntiRagdoll() else stopAntiRagdoll() end
    saveCfg()
end, 14)

section(tabAdmin, "Стелс / Визуал", "👁", 20, C.cyan)

toggle(tabAdmin, "Noclip", S.Noclip.on, function(v)
    if v then startNoclip() else stopNoclip() end
    saveCfg()
end, 21)

toggle(tabAdmin, "Invisible", S.Invisible.on, function(v)
    if v then startInvisible() else stopInvisible() end
    saveCfg()
end, 22)

toggle(tabAdmin, "Fullbright", S.Fullbright.on, function(v)
    if v then startFullbright() else stopFullbright() end
    saveCfg()
end, 23)

toggle(tabAdmin, "Freecam", S.Freecam.on, function(v)
    if v then startFreecam() else stopFreecam() end
    saveCfg()
end, 24)

toggle(tabAdmin, "Click-TP (клик = телепорт)", S.ClickTP.on, function(v)
    if v then startClickTP() else stopClickTP() end
    saveCfg()
end, 25)

section(tabAdmin, "Персонаж", "🧍", 30, C.gold)

toggle(tabAdmin, "CharScale", S.CharScale.on, function(v)
    if v then startCharScale() else stopCharScale() end
    saveCfg()
end, 31)

slider(tabAdmin, "Масштаб", 0.5, 3.0, S.CharScale.val, function(v)
    S.CharScale.val = v; saveCfg()
end, 32, 2)

-- Spectate dropdown
do
    local spectateDD = mkDropdown(tabAdmin, "Спектатор", function()
        local list = { { player = nil, label = "Выкл" } }
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LP then
                table.insert(list, { player = plr, label = plr.Name })
            end
        end
        return list
    end, function(opt)
        if opt.player then
            startSpectate(opt.player)
            notify("Спектатор: "..opt.player.Name, C.cyan)
        else
            stopSpectate()
            notify("Спектатор: выкл", C.text2)
        end
    end, 33, 32)
    spectateDD.Set({ player = nil, label = "Выкл" })
end

section(tabAdmin, "Спавн", "📍", 40, C.accent)

button(tabAdmin, "📍 Запомнить текущую позицию", C.cyan, function()
    if rememberSpawn() then notify("Спавн запомнен", C.green)
    else notify("Не удалось", C.red) end
end, 41, 34)

button(tabAdmin, "🔙 Телепорт на спавн", C.accent, function()
    forceTPSpawn(false, false, "кнопка")
end, 42, 34)

button(tabAdmin, "🔍 Автоопределить спавн", C.accent2, function()
    if autoSpawn() then notify("Спавн найден", C.green)
    else notify("Спавн не найден", C.red) end
end, 43, 34)

-- ═══════════ TAB CONTENT — AUTOFARM ═══════════
section(tabAuto, "Автофарм", "🤖", 1, C.green)

toggle(tabAuto, "Автофарм", S.AutoFarm.on, function(v)
    if v then startAutoFarm() else stopAutoFarm() end
    saveCfg()
end, 2)

do
    local modes = {"all", "fruit", "egg", "prompt", "click", "tool", "touch", "npc"}
    local modeLabels = {all="Все", fruit="Фрукты", egg="Яйца", prompt="Промпты",
        click="Клики", tool="Инструменты", touch="Касания", npc="НПС"}
    local idx = 1
    for i, k in ipairs(modes) do if k == S.AutoFarm.mode then idx = i; break end end
    local b = mk("TextButton", { Size = UDim2.new(1,0,0,30), BackgroundColor3 = C.card,
        BorderSizePixel = 0, Text = "", TextColor3 = C.text, Font = Enum.Font.GothamBold,
        TextSize = 11, AutoButtonColor = false, Active = true, LayoutOrder = 3, ZIndex = 3 }, tabAuto)
    round(b, 7); stroke(b, C.border, 1, 0.3)
    local lbl = mk("TextLabel", { Size = UDim2.new(1,-20,1,0), Position = UDim2.new(0,10,0,0),
        BackgroundTransparency = 1, Text = "", TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, b)
    mk("TextLabel", { Size = UDim2.new(0,20,1,0), Position = UDim2.new(1,-20,0,0),
        BackgroundTransparency = 1, Text = "▾", TextColor3 = C.accent,
        Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, b)
    local function render()
        lbl.Text = "Режим: " .. (modeLabels[modes[idx]] or modes[idx])
    end
    render()
    b.MouseButton1Click:Connect(function()
        idx = idx % #modes + 1
        S.AutoFarm.mode = modes[idx]
        render()
        saveCfg()
    end)
end

slider(tabAuto, "Задержка (сек)", 0.05, 2.0, S.AutoFarm.delay, function(v)
    S.AutoFarm.delay = v; saveCfg()
end, 4, 2)

section(tabAuto, "Статистика", "📊", 10, C.cyan)

local afStatsLbl = badge(tabAuto, "0 / 0", C.cyan, 11, 26)
local afFailsLbl = badge(tabAuto, "провалов: 0", C.text2, 12, 22)

task.spawn(function()
    while true do
        task.wait(0.5)
        if afStatsLbl and afStatsLbl.Parent then
            local total, taken, failed = autoFarmStats()
            afStatsLbl.Text = ("Взято: %d / %d  (осталось %d)"):format(taken, total, math.max(0, total - taken - failed))
            afFailsLbl.Text = ("Провалов: %d"):format(failed)
        end
    end
end)

section(tabAuto, "Управление", "⚙", 20, C.gold)

button(tabAuto, "🛑 STOP ALL", C.red, function()
    stopAutoFarm()
    S.ScanAbort = true
    S.AutoFarm.failed = {}
    notify("Всё остановлено", C.red)
    sound(SFX.fail)
end, 21, 38)

button(tabAuto, "🗑 Сбросить прогресс", C.orange, function()
    clearProg()
    S.AutoFarm.failed = {}
    if refreshItemList then spcall(refreshItemList) end
    notify("Прогресс сброшен", C.orange)
end, 22, 38)

button(tabAuto, "🔍 Пересканировать", C.accent, function()
    if S.ScanRunning then notify("Скан уже идёт", C.gold); return end
    task.spawn(function()
        S.ScanRunning = true
        S.ScanAbort = false
        showLoadOverlay()
        spcall(scanAllProgressive, updateLoadProgress)
        S.ScanRunning = false
        S.ScanComplete = true
        hideLoadOverlay()
        if refreshItemList then spcall(refreshItemList) end
        if locDD then spcall(locDD.Refresh) end
        sound(SFX.ok)
    end)
end, 23, 34)

-- ═══════════ HOTKEYS ═══════════
local function _inputFocused()
    local ok2, f = pcall(function() return UIS:GetFocusedTextBox() end)
    return ok2 and f ~= nil
end

track("hotkeys", UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    if _inputFocused() then return end
    local key = input.KeyCode
    if key == Enum.KeyCode.F3 then
        if not S.ScanRunning then
            task.spawn(function()
                S.ScanRunning = true
                S.ScanAbort = false
                showLoadOverlay()
                spcall(scanAllProgressive, updateLoadProgress)
                S.ScanRunning = false
                S.ScanComplete = true
                hideLoadOverlay()
                if refreshItemList then spcall(refreshItemList) end
                if locDD then spcall(locDD.Refresh) end
                if S.ItemESP.on and refreshItemESP then spcall(refreshItemESP) end
                sound(SFX.ok)
            end)
        end
    elseif key == Enum.KeyCode.L then
        spcall(function() forceTPSpawn(false) end)
    elseif key == Enum.KeyCode.F1 then
        setMinimized(not S.Minimized)
    elseif key == Enum.KeyCode.Delete then
        saveCfg(); saveProg(); cleanupAll(); gui:Destroy(); _G.__KAISAR_V582 = nil
    elseif key == Enum.KeyCode.F4 then
        if S.ItemESP.on then stopItemESP() else startItemESP() end
    elseif key == Enum.KeyCode.F6 then
        S.God = not S.God
        if S.God then startGod() else stopGod() end
    end
end))

-- ═══════════ РЕСТОРЫ ПОСЛЕ ЗАГРУЗКИ ═══════════
if S.Minimized then setMinimized(true) end
if S.Speed.on then setSpeed(true, S.Speed.val) end
if S.Jump.on then setJump(true, S.Jump.val) end
if S.Fly.on then startFly() end
if S.God then startGod() end
if S.OneShot.on then startOneShot() end
if S.Noclip.on then startNoclip() end
if S.Invisible.on then startInvisible() end
if S.Fullbright.on then startFullbright() end
if S.AntiVoid.on then startAntiVoid() end
if S.ClickTP.on then startClickTP() end
if S.AntiRagdoll.on then startAntiRagdoll() end
if S.CharScale.on then startCharScale() end
if S.ESPPlayers.on then startPlayerESP() end
if S.ItemESP.on then startItemESP() end
if S.AFK then startAFK() end
switchTab(S.ActiveTab or "farm")

notify("Kaisar v58.2 загружен", C.green)
log("Kaisar v58.2 — IY/HACK удалены, ваншот, регионы, полный список, автофарм v2", C.accent)

end)  -- конец основного pcall

if not ok then
    pcall(function() warn(PRINT_PREFIX .. " INIT ERROR: " .. tostring(err)) end)
end
