-- Luau, Roblox, executor-friendly
-- Kaisar Lite v54.7-mini — COMPACT UI + safe XOR (no bit32) + LP wait
-- CHANGED: _d uses math-XOR (no bit32 dep) → fixes "attempt to call nil"
-- CHANGED: wait for LocalPlayer before start
-- CHANGED: compact UI — 420x640 window, all sizes ~50% smaller
-- KEPT: all functions from v54.6 (scanner, monitor, spawn, ESP, drops)

-- ═══════════ RE-INJECT ═══════════
if _G.__K547 then
    local p = _G.__K547
    for _, c in pairs(p._conns or {}) do pcall(function() c:Disconnect() end) end
    if p._gui then pcall(function() p._gui:Destroy() end) end
    if p._afk then pcall(function() task.cancel(p._afk) end) end
    if p._monT then pcall(function() task.cancel(p._monT) end) end
    if p._monC then for _, c in pairs(p._monC) do pcall(function() c:Disconnect() end) end end
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Tween = game:GetService("TweenService")
local Http = game:GetService("HttpService")
local Sound = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local CS = game:GetService("CollectionService")
local WS = workspace
local LP = Players.LocalPlayer

-- wait for LP (fix potential nil)
if not LP then
    local t0 = tick()
    repeat task.wait(0.1); LP = Players.LocalPlayer until LP or tick() - t0 > 15
end
if not LP then warn("[KAISAR] LocalPlayer nil"); return end

-- ═══════════ SAFE XOR (no bit32) ═══════════
local function _d(s, k)
    k = k or 0x5A
    local t = {}
    for i = 1, #s do
        local b = string.byte(s, i)
        local x, p = 0, 1
        for bit = 0, 7 do
            local bb = math.floor(b / p) % 2
            local kk = math.floor(k / p) % 2
            if bb ~= kk then x = x + p end
            p = p * 2
        end
        t[i] = string.char(x)
    end
    return table.concat(t)
end
local GUI_NAME = _d("\17\59\51\41\59\40\22\51\46\63")
local PREFIX = _d("\17\59\51\41\59\40")
local BV = _d("\28\54\35\24\53\62\35\12\63\54\53\57\51\46\35")
local BG = "FlyBodyGyro"

local function jit(b, p) return b * (1 + (math.random() - 0.5) * 2 * (p or 0.35)) end
local function sp(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then pcall(function() print(PREFIX .. " ERR: " .. tostring(err)) end) end
    return ok, err
end

local ok, err = pcall(function()

-- ═══════════ STATE ═══════════
local S = {
    Speed={on=false,val=100}, Jump={on=false,val=300}, God=false, AFK=true,
    Fly={on=false, speed=50},
    Noclip=false, Invisible=false, Fullbright=false, FB_saved=nil,
    ESPP={on=false, hls={}},
    IESP={on=false, hls={}, bbs={}},
    Freecam={on=false, st=nil, scf=nil, pos=nil, rot=nil},
    AntiVoid=false, ClickTP=false, Spectate={on=false, tgt=nil},
    AntiRagdoll=false, CharScale={on=false, val=1},
    DeepScan=false, LoS=true,
    Filters={MaxSize=0, MaxTrans=1, OnlyAnch=false},
    Monitor={on=false, int=5, th=nil, filter="pickable", ev={}, scans=0, add=0, rem=0, cA=nil, cR=nil},
    Spawn=nil,
    Items={}, Prev={}, New={}, Gone=0,
    Range=5e8,
    Query="", Filt="all", Sort="priority", Loc="all",
    Total=0, Taken=0, TPC=0,
    Prog={}, Succ={}, Fail={}, Dead={},
    Hot={loc="", cnt=0},
    Det={lastTP=0, lastPrompt=0, PromptCd=0.05},
    Stats={obj=0, found=0, tpBack=0, byK={fruit=0,egg=0,prompt=0,click=0,tool=0,touch=0,moving=0}, locs=0},
    Prof={scanMs=0},
    _conns={}, _lastEv="",
    Min=false, Tab="farm",
    WinX=0, WinY=0, WinXS=false, WinYS=false,
    Debug=true,
}
_G.__K547 = { _conns=S._conns, _gui=nil, _afk=nil, _monT=nil, _monC=nil }

local function track(n, c)
    if S._conns[n] then pcall(function() S._conns[n]:Disconnect() end) end
    S._conns[n] = c; return c
end
local function untrack(n)
    if S._conns[n] then pcall(function() S._conns[n]:Disconnect() end); S._conns[n] = nil end
end
local function discAll()
    for k, c in pairs(S._conns) do pcall(function() c:Disconnect() end); S._conns[k] = nil end
end

-- PlayerGui wait
local PG
do
    local t0 = tick()
    repeat PG = LP:FindFirstChildOfClass("PlayerGui"); if not PG then task.wait(0.1) end until PG or tick() - t0 > 10
end
if not PG then warn(PREFIX.." no PlayerGui"); return end
for _, o in ipairs(PG:GetChildren()) do
    if o:IsA("ScreenGui") and o.Name == GUI_NAME then pcall(function() o:Destroy() end) end
end

-- API
local API = {
    click = type(fireclickdetector) == "function",
    touch = type(firetouchinterest) == "function",
    prompt = type(fireproximityprompt) == "function",
    wf = type(writefile) == "function",
    rf = type(readfile) == "function",
    id = type(identifyexecutor) == "function",
}
local function exName()
    if API.id then local ok2, n = pcall(identifyexecutor); return ok2 and tostring(n) or "?" end
    return "?"
end

-- colors (compact palette)
local C = {
    bg=Color3.fromRGB(10,10,14), bgD=Color3.fromRGB(6,6,10), cd=Color3.fromRGB(20,20,28),
    cd2=Color3.fromRGB(28,28,40), acc=Color3.fromRGB(168,85,247), acc2=Color3.fromRGB(99,102,241),
    neon=Color3.fromRGB(217,70,239), cy=Color3.fromRGB(34,211,238), gr=Color3.fromRGB(34,197,94),
    rd=Color3.fromRGB(239,68,68), gd=Color3.fromRGB(250,204,21), or=Color3.fromRGB(251,146,60),
    pk=Color3.fromRGB(236,72,153), txt=Color3.fromRGB(240,240,248), t2=Color3.fromRGB(180,180,200),
    dim=Color3.fromRGB(120,120,140), brd=Color3.fromRGB(48,48,68), brd2=Color3.fromRGB(64,64,92),
}

-- UI helpers
local function mk(cls, props, par)
    local o = Instance.new(cls)
    for k, v in pairs(props) do pcall(function() o[k] = v end) end
    o.Parent = par; return o
end
local function rnd(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 6); c.Parent = o; return c end
local function stk(o, col, th, tr)
    local s = Instance.new("UIStroke"); s.Color = col or C.brd; s.Thickness = th or 1
    s.Transparency = tr or 0; s.Parent = o; return s
end
local function pd(o, p)
    local x = Instance.new("UIPadding")
    x.PaddingLeft = UDim.new(0, p); x.PaddingRight = UDim.new(0, p)
    x.PaddingTop = UDim.new(0, p); x.PaddingBottom = UDim.new(0, p); x.Parent = o
end
local function gr(o, c1, c2, r)
    local g = Instance.new("UIGradient"); g.Color = ColorSequence.new(c1, c2); g.Rotation = r or 90; g.Parent = o; return g
end
local function tw(o, ti, props) local t = Tween:Create(o, ti, props); t:Play(); return t end
local function fmtD(d) return d >= 1000 and ("%.1fkm"):format(d/1000) or ("%.0fm"):format(d) end

-- Char helpers
local function getHum() local c = LP.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local function getRoot() local c = LP.Character; return c and c:FindFirstChild("HumanoidRootPart") end
local function getBP() return LP:FindFirstChildOfClass("Backpack") end
local function alive() local h = getHum(); return h and h.Health > 0 end
local function posOf(o)
    local ok2, p = pcall(function()
        if o:IsA("BasePart") then return o.Position end
        local pp = o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")
        return pp and pp.Position
    end)
    return ok2 and p or nil
end

local function sfx(id)
    pcall(function()
        local s = Instance.new("Sound"); s.SoundId = "rbxassetid://"..id
        s.Volume = 0.2; s.Parent = Sound; s:Play()
        task.delay(3, function() if s then s:Destroy() end end)
    end)
end
local SFX = { ok=12221967, tp=6895079853, spawn=9118823103 }

-- lower (cyrillic)
local function low(s)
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

-- Config
local CFG, PROG = "k547.json", "k547_prog.json"
local function sw(p, d) if API.wf then pcall(function() writefile(p, d) end) end end
local function sr(p) if not API.rf then return nil end; local ok2, d; pcall(function() d=readfile(p) end); return d end
local function saveCfg()
    sw(CFG, Http:JSONEncode({
        Sp={on=S.Speed.on,v=S.Speed.val}, Jp={on=S.Jump.on,v=S.Jump.val},
        Gd=S.God, AF=S.AFK, Fl={on=S.Fly.on,v=S.Fly.speed},
        Rng=S.Range, DS=S.DeepScan, IE=S.IESP.on, LoS=S.LoS,
        F={s=S.Filters.MaxSize, t=S.Filters.MaxTrans, a=S.Filters.OnlyAnch},
        Mn={on=S.Monitor.on,i=S.Monitor.int,f=S.Monitor.filter},
        Sp_P=S.Spawn and {x=S.Spawn.X,y=S.Spawn.Y,z=S.Spawn.Z} or nil,
        Db=S.Debug, Flt=S.Filt, Srt=S.Sort,
        WX=S.WinXS and S.WinX or nil, WY=S.WinYS and S.WinY or nil,
    }))
end
local function loadCfg()
    local r = sr(CFG); if not r or r == "" then return end
    local ok2, c = pcall(function() return Http:JSONDecode(r) end); if not ok2 then return end
    if type(c.Sp)=="table" then S.Speed.on=c.Sp.on==true; S.Speed.val=tonumber(c.Sp.v) or 100 end
    if type(c.Jp)=="table" then S.Jump.on=c.Jp.on==true; S.Jump.val=tonumber(c.Jp.v) or 300 end
    if type(c.Fl)=="table" then S.Fly.on=c.Fl.on==true; S.Fly.speed=tonumber(c.Fl.v) or 50 end
    S.God = c.Gd == true; S.AFK = c.AF ~= false; S.Debug = c.Db ~= false
    S.DeepScan = c.DS == true; S.IESP.on = c.IE == true; S.LoS = c.LoS ~= false
    if tonumber(c.Rng) and tonumber(c.Rng) > 1000 then S.Range = tonumber(c.Rng) end
    if type(c.F)=="table" then
        S.Filters.MaxSize = tonumber(c.F.s) or 0
        S.Filters.MaxTrans = tonumber(c.F.t) or 1
        S.Filters.OnlyAnch = c.F.a == true
    end
    if type(c.Mn)=="table" then
        S.Monitor.on = c.Mn.on == true
        S.Monitor.int = tonumber(c.Mn.i) or 5
        if c.Mn.f then S.Monitor.filter = c.Mn.f end
    end
    if c.Sp_P then pcall(function() S.Spawn = Vector3.new(c.Sp_P.x, c.Sp_P.y, c.Sp_P.z) end) end
    if c.Flt then S.Filt = c.Flt end
    if c.Srt then S.Sort = c.Srt end
    if type(c.WX)=="number" and type(c.WY)=="number" then S.WinX=c.WX; S.WinY=c.WY; S.WinXS=true; S.WinYS=true end
end
local function saveProg()
    local l={}; for k in pairs(S.Prog) do table.insert(l, k) end
    sw(PROG, Http:JSONEncode(l))
end
local function loadProg()
    local r = sr(PROG); if not r or r == "" then return end
    local ok2, l = pcall(function() return Http:JSONDecode(r) end)
    if ok2 and type(l)=="table" then for _, n in ipairs(l) do S.Prog[n] = true end end
end
loadCfg(); loadProg()
if S.Range < 1000 then S.Range = 5e8 end

-- Kind detect
local KIND = {
    fruit={ic="🍎", cl=C.gd}, egg={ic="🥚", cl=C.gd},
    prompt={ic="🔘", cl=C.cy}, click={ic="👆", cl=C.neon},
    tool={ic="🛠", cl=C.gr}, touch={ic="👋", cl=C.or}, moving={ic="✨", cl=C.pk},
}
local PICK = {fruit=1, egg=1, prompt=1, click=1, tool=1, touch=1, moving=1}

local FRUIT_KW = {
    "rocket","spin","chop","spring","bomb","smoke","spike","flame","falcon","ice-fruit",
    "sand","dark","diamond","light-fruit","rubber","barrier","ghost","magma","quake",
    "buddha","love","spider","sound","phoenix","portal","rumble","paw","gravity","dough",
    "shadow","venom","control","spirit","dragon","leopard","kitsune","gas-fruit","blizzard",
    "pain","creation","eagle","mammoth","trex","t-rex","yeti","biscuit","zushi","gomu",
    "mero","suna","magu","gura","jiki","ryu","uo","hie","yami","pika","ore","kage",
    "kumo","nagi","tono","suke","doku","mink",
}

local function isEgg(s)
    if type(s) ~= "string" then return false end
    return string.find(string.lower(s), "egg", 1, true) ~= nil
end
local function isFruit(s)
    if type(s) ~= "string" then return false end
    local l = string.lower(s)
    if string.find(l, "fruit", 1, true) then return true end
    if string.find(l, "basket", 1, true) then return false end
    for _, kw in ipairs(FRUIT_KW) do
        if string.find(l, kw, 1, true) then return true end
    end
    return false
end
local function isFruitObj(o)
    if isFruit(o.Name) then return true end
    local cur, d = o.Parent, 0
    while cur and cur ~= WS and d < 3 do
        if isFruit(cur.Name) then return true end
        cur = cur.Parent; d = d + 1
    end
    return false
end

local function meta(o)
    local m = {tags={}}
    pcall(function()
        m.v = o:GetAttribute("Value"); m.fi = o:GetAttribute("FruitId")
        m.it = o:GetAttribute("ItemType"); m.ifr = o:GetAttribute("IsFruit")
        m.ie = o:GetAttribute("IsEgg"); m.ip = o:GetAttribute("IsPickup")
        m.ipi = o:GetAttribute("IsPickable"); m.ii = o:GetAttribute("IsItem")
        m.cp = o:GetAttribute("CanPickup"); m.pk = o:GetAttribute("Pickup")
        for _, t in ipairs(CS:GetTags(o)) do table.insert(m.tags, t) end
        for _, c in ipairs(o:GetChildren()) do
            if c:IsA("StringValue") and (c.Name=="FruitId" or c.Name=="ItemType") then m.fi = c.Value
            elseif c:IsA("NumberValue") and c.Name=="Value" then m.v = c.Value
            elseif c:IsA("BoolValue") and (c.Name=="IsPickup" or c.Name=="IsPickable" or c.Name=="IsItem") then m.ip = c.Value end
        end
    end)
    return m
end

local function hasVal(m)
    if not m:IsA("Model") then return false end
    local ok2, r = pcall(function()
        for _, c in ipairs(m:GetChildren()) do
            if c:IsA("NumberValue") and c.Value > 0 then return true end
            if c:IsA("StringValue") and c.Value ~= "" and #c.Value >= 3 then return true end
        end
        return false
    end)
    return ok2 and r or false
end

local function isMoving(o)
    if not o:IsA("BasePart") or o.Anchored then return false end
    local ok2, v = pcall(function() return o.AssemblyLinearVelocity end)
    if not ok2 or not v or v.Magnitude < 5 then return false end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr.Character and o:IsDescendantOf(plr.Character) then return false end
    end
    local s = o.Size
    if math.max(s.X, s.Y, s.Z) > 8 then return false end
    return true
end

local kc = setmetatable({}, {__mode="k"})
local function kindOf(o)
    local c = kc[o]
    if c ~= nil then if c == false then return nil end; return c[1], c[2] end
    local ok2, k, a = pcall(function()
        if o == WS then return nil end
        local mc = LP.Character
        if mc and o:IsDescendantOf(mc) then return nil end
        local bp = getBP(); if bp and o:IsDescendantOf(bp) then return nil end
        local m = meta(o)
        if m.ip == true or m.ipi == true or m.ii == true or m.cp == true or m.pk == true then
            if m.ifr == true or (m.it and low(m.it):find("fruit", 1, true)) then return "fruit", "attr" end
            if m.ie == true or (m.it and low(m.it):find("egg", 1, true)) then return "egg", "attr" end
            return "prompt", "attr"
        end
        if m.ifr == true or m.it == "Fruit" then return "fruit", "attr" end
        if m.ie == true or m.it == "Egg" then return "egg", "attr" end
        for _, t in ipairs(m.tags) do
            local lt = low(t)
            if string.find(lt, "fruit", 1, true) then return "fruit", "tag" end
            if string.find(lt, "egg", 1, true) then return "egg", "tag" end
            if string.find(lt, "pickup", 1, true) or string.find(lt, "pickable", 1, true) then return "prompt", "tag" end
        end
        if o:IsA("Tool") then
            if isFruitObj(o) then return "fruit", "tool" end
            return "tool", "tool"
        end
        if (o:IsA("Model") or o:IsA("BasePart")) and isFruitObj(o) then return "fruit", "name" end
        if o:IsA("Model") and hasVal(o) and (m.v or 0) > 0 then return "fruit", "model+val" end
        if isEgg(o.Name) then return "egg", "egg" end
        if o:IsA("Model") or o:IsA("BasePart") then
            local p = o:FindFirstChildWhichIsA("ProximityPrompt", true)
            if p and (p.Enabled or S.DeepScan) then return "prompt", (p.ActionText or "?") end
            local ck = o:FindFirstChildWhichIsA("ClickDetector", true)
            if ck and (ck.Enabled ~= false or S.DeepScan) then return "click", "Click" end
            if o:IsA("BasePart") and (o:FindFirstChildWhichIsA("TouchTransmitter", true) or o:FindFirstChildWhichIsA("TouchInterest", true)) then
                return "touch", "Touch"
            end
        end
        if isMoving(o) then return "moving", "vel" end
        return nil
    end)
    if ok2 and k then kc[o] = {k, a}; return k, a end
    kc[o] = false; return nil
end

local lc = setmetatable({}, {__mode="k"})
local function locOf(o)
    local c = lc[o]; if c then return c end
    local p, cur = {}, o.Parent
    while cur and cur ~= WS and cur ~= game and #p < 2 do
        if cur:IsA("Folder") or cur:IsA("Model") then table.insert(p, 1, cur.Name) end
        cur = cur.Parent
    end
    local r
    if #p > 0 then r = table.concat(p, "/")
    else
        local pp = posOf(o)
        if pp then r = ("Z%d,%d"):format(math.floor(pp.X/1000), math.floor(pp.Z/1000))
        else r = "?" end
    end
    lc[o] = r; return r
end

-- LoS / contested / filters / priority
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
local function blocked(it)
    if not S.LoS then return false end
    local r = getRoot(); if not r or not it.pos then return false end
    local fl = {LP.Character}; if it.obj and it.obj.Parent then table.insert(fl, it.obj) end
    rp.FilterDescendantsInstances = fl
    local d = it.pos - r.Position
    if d.Magnitude < 3 then return false end
    return WS:Raycast(r.Position, d.Unit * (d.Magnitude - 2), rp) ~= nil
end
local function contested(it)
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local r = plr.Character:FindFirstChild("HumanoidRootPart")
            if r and (r.Position - it.pos).Magnitude < 12 then return true end
        end
    end
    return false
end
local function passFilter(o)
    local f = S.Filters
    if o:IsA("BasePart") then
        if f.MaxSize and f.MaxSize > 0 then
            local s = o.Size; if math.max(s.X, s.Y, s.Z) > f.MaxSize then return false end
        end
        if f.MaxTrans and f.MaxTrans < 1 and o.Transparency >= f.MaxTrans then return false end
        if f.OnlyAnch and not o.Anchored then return false end
    end
    return true
end
local function prio(it)
    local p = 0
    if it.hasPrompt then p = p + 10 end
    if it.kind == "fruit" then p = p + 15
    elseif it.kind == "egg" then p = p + 10
    elseif it.kind == "prompt" then p = p + 5
    elseif it.kind == "moving" then p = p + 8
    elseif it.kind == "tool" then p = p + 3 end
    if S.Prog[it.key] then p = p - 20 end
    if S.Dead[it.key] then p = p - 50 end
    if it.blk then p = p - 15 end
    if it.cont then p = p - 10 end
    p = p - math.min((it.dist or 0) / 50, 20)
    if it.meta and it.meta.v then p = p + math.min(it.meta.v, 10) end
    if it.isNew then p = p + 5 end
    return math.floor(p)
end

-- State mutators
local function setSpeed(on, v)
    S.Speed.on = on; if v then S.Speed.val = v end
    untrack("sp")
    if not on then local h = getHum(); if h then sp(function() h.WalkSpeed = 16 end) end; return end
    track("sp", RunService.Heartbeat:Connect(function()
        local h = getHum(); if h then sp(function() h.WalkSpeed = S.Speed.val end) end
    end))
end
local function setJump(on, v)
    S.Jump.on = on; if v then S.Jump.val = v end
    untrack("jp")
    if not on then local h = getHum(); if h then sp(function() h.UseJumpPower=true; h.JumpPower=50 end) end; return end
    track("jp", RunService.Heartbeat:Connect(function()
        local h = getHum(); if h then sp(function() h.UseJumpPower=true; h.JumpPower=S.Jump.val end) end
    end))
end
local function startGod()
    if S._conns.gd then return end
    track("gd", RunService.Heartbeat:Connect(function()
        if not S.God then return end
        local h = getHum(); if h then sp(function() h.MaxHealth=math.huge; h.Health=h.MaxHealth end) end
    end))
end
local function stopGod() untrack("gd") end

local function startFly()
    S.Fly.on = true; untrack("fl")
    track("fl", RunService.Heartbeat:Connect(function()
        if not S.Fly.on then return end
        local c = LP.Character; if not c then return end
        local hrp = c:FindFirstChild("HumanoidRootPart"); if not hrp then return end
        local hum = c:FindFirstChildOfClass("Humanoid")
        if hum then sp(function() hum.PlatformStand=true end) end
        local bv = hrp:FindFirstChild(BV)
        if not bv then bv = Instance.new("BodyVelocity"); bv.Name=BV; bv.MaxForce=Vector3.new(1e9,1e9,1e9); bv.P=12500; bv.Parent=hrp end
        local bg = hrp:FindFirstChild(BG)
        if not bg then bg = Instance.new("BodyGyro"); bg.Name=BG; bg.MaxTorque=Vector3.new(1e9,1e9,1e9); bg.P=12500; bg.D=100; bg.Parent=hrp end
        local cam = WS.CurrentCamera
        if cam then
            bg.CFrame = cam.CFrame
            local mv = Vector3.zero
            if UIS:IsKeyDown(Enum.KeyCode.W) then mv = mv + cam.CFrame.LookVector end
            if UIS:IsKeyDown(Enum.KeyCode.S) then mv = mv - cam.CFrame.LookVector end
            if UIS:IsKeyDown(Enum.KeyCode.A) then mv = mv - cam.CFrame.RightVector end
            if UIS:IsKeyDown(Enum.KeyCode.D) then mv = mv + cam.CFrame.RightVector end
            if UIS:IsKeyDown(Enum.KeyCode.Space) then mv = mv + Vector3.new(0,1,0) end
            if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then mv = mv - Vector3.new(0,1,0) end
            bv.Velocity = mv.Magnitude > 0 and (mv.Unit * S.Fly.speed) or Vector3.zero
        end
    end))
end
local function stopFly()
    S.Fly.on = false; untrack("fl")
    local c = LP.Character
    if c then
        local hrp = c:FindFirstChild("HumanoidRootPart")
        if hrp then
            local bv = hrp:FindFirstChild(BV); if bv then bv:Destroy() end
            local bg = hrp:FindFirstChild(BG); if bg then bg:Destroy() end
        end
        local hum = c:FindFirstChildOfClass("Humanoid")
        if hum then sp(function() hum.PlatformStand=false end) end
    end
end

local function startNoclip()
    S.Noclip = true; untrack("nc")
    track("nc", RunService.Stepped:Connect(function()
        if not S.Noclip then return end
        local c = LP.Character; if not c then return end
        for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then sp(function() p.CanCollide=false end) end end
    end))
end
local function stopNoclip()
    S.Noclip = false; untrack("nc")
    local c = LP.Character
    if c then for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") and p.Name~="HumanoidRootPart" then sp(function() p.CanCollide=true end) end end end
end

local function applyInv()
    local c = LP.Character; if not c then return end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") then sp(function() p.LocalTransparencyModifier=1; p.Transparency=1 end)
        elseif p:IsA("Decal") then sp(function() p.Transparency=1 end) end
    end
end
local function startInv()
    S.Invisible = true; applyInv(); untrack("iv")
    track("iv", RunService.Heartbeat:Connect(function() if S.Invisible then applyInv() end end))
end
local function stopInv()
    S.Invisible = false; untrack("iv")
    local c = LP.Character
    if c then for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") then sp(function() p.LocalTransparencyModifier=0; p.Transparency=0 end)
        elseif p:IsA("Decal") then sp(function() p.Transparency=0 end) end
    end end
end

local function startFB()
    S.Fullbright = true
    if not S.FB_saved then
        S.FB_saved = {A=Lighting.Ambient, OA=Lighting.OutdoorAmbient, B=Lighting.Brightness,
            CT=Lighting.ClockTime, FE=Lighting.FogEnd, GS=Lighting.GlobalShadows}
    end
    Lighting.Ambient = Color3.new(1,1,1); Lighting.OutdoorAmbient = Color3.new(1,1,1)
    Lighting.Brightness = 2; Lighting.ClockTime = 14; Lighting.FogEnd = 100000; Lighting.GlobalShadows = false
end
local function stopFB()
    S.Fullbright = false
    if S.FB_saved then
        local s = S.FB_saved
        Lighting.Ambient = s.A; Lighting.OutdoorAmbient = s.OA; Lighting.Brightness = s.B
        Lighting.ClockTime = s.CT; Lighting.FogEnd = s.FE; Lighting.GlobalShadows = s.GS
        S.FB_saved = nil
    end
end

local function refreshPESP()
    for _, h in pairs(S.ESPP.hls) do if h and h.Parent then sp(function() h:Destroy() end) end end
    S.ESPP.hls = {}
    if not S.ESPP.on then return end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local h = Instance.new("Highlight")
            h.FillColor = C.rd; h.OutlineColor = C.gd; h.FillTransparency = 0.55
            h.OutlineTransparency = 0; h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            h.Adornee = plr.Character
            local p = false; sp(function() h.Parent = game:GetService("CoreGui"); p=true end)
            if not p then sp(function() h.Parent = PG end) end
            S.ESPP.hls[plr] = h
        end
    end
end
local function startPESP() S.ESPP.on = true; refreshPESP() end
local function stopPESP() S.ESPP.on = false; refreshPESP() end
track("pA", Players.PlayerAdded:Connect(function() if S.ESPP.on then task.defer(refreshPESP) end end))
track("pR", Players.PlayerRemoving:Connect(function() if S.ESPP.on then task.defer(refreshPESP) end end))

local refreshIESP
local function startIESP() S.IESP.on = true; if refreshIESP then refreshIESP() end end
local function stopIESP() S.IESP.on = false; if refreshIESP then refreshIESP() end end

local function startFreecam()
    local cam = WS.CurrentCamera; if not cam then return end
    S.Freecam.on = true; S.Freecam.st = cam.CameraType; S.Freecam.scf = cam.CFrame
    S.Freecam.pos = cam.CFrame.Position; S.Freecam.rot = cam.CFrame
    cam.CameraType = Enum.CameraType.Scriptable
    untrack("fc"); untrack("fcM")
    track("fc", RunService.RenderStepped:Connect(function(dt)
        if not S.Freecam.on then return end
        local c = WS.CurrentCamera; if not c then return end
        local mv = Vector3.zero
        if UIS:IsKeyDown(Enum.KeyCode.W) then mv = mv + S.Freecam.rot.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.S) then mv = mv - S.Freecam.rot.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.A) then mv = mv - S.Freecam.rot.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.D) then mv = mv + S.Freecam.rot.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.Space) then mv = mv + Vector3.new(0,1,0) end
        if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then mv = mv - Vector3.new(0,1,0) end
        if mv.Magnitude > 0 then S.Freecam.pos = S.Freecam.pos + mv.Unit * 80 * dt end
        S.Freecam.rot = CFrame.new(S.Freecam.pos) * (S.Freecam.rot - S.Freecam.rot.Position)
        c.CFrame = S.Freecam.rot
    end))
    track("fcM", UIS.InputChanged:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseMovement then
            local d = inp.Delta
            S.Freecam.rot = S.Freecam.rot * CFrame.Angles(-d.Y*0.005, -d.X*0.005, 0)
        end
    end))
end
local function stopFreecam()
    S.Freecam.on = false; untrack("fc"); untrack("fcM")
    local cam = WS.CurrentCamera
    if cam and S.Freecam.st then cam.CameraType = S.Freecam.st; if S.Freecam.scf then cam.CFrame = S.Freecam.scf end end
end

local function startAV()
    S.AntiVoid = true; untrack("av")
    track("av", RunService.Heartbeat:Connect(function()
        if not S.AntiVoid then return end
        local r = getRoot()
        if r and r.Position.Y < -500 and S.Spawn then
            sp(function() r.CFrame = CFrame.new(S.Spawn + Vector3.new(0,5,0)) end)
            sp(function() r.AssemblyLinearVelocity = Vector3.zero end)
        end
    end))
end
local function stopAV() S.AntiVoid = false; untrack("av") end

local function startCTP()
    S.ClickTP = true
    local m = LP:GetMouse(); untrack("ctp")
    track("ctp", m.Button1Down:Connect(function()
        if not S.ClickTP then return end
        local ok2, f = pcall(function() return UIS:GetFocusedTextBox() end); if ok2 and f then return end
        local t = m.Hit
        if t then local r = getRoot(); if r then
            sp(function() r.CFrame = t + Vector3.new(0,3,0) end)
            sp(function() r.AssemblyLinearVelocity = Vector3.zero end); sfx(SFX.tp)
        end end
    end))
end
local function stopCTP() S.ClickTP = false; untrack("ctp") end

local function startSpec(plr)
    if not plr or not plr.Character then return end
    local h = plr.Character:FindFirstChildOfClass("Humanoid"); if not h then return end
    S.Spectate.on = true; S.Spectate.tgt = plr
    local cam = WS.CurrentCamera; if cam then cam.CameraSubject = h; cam.CameraType = Enum.CameraType.Custom end
end
local function stopSpec()
    S.Spectate.on = false; S.Spectate.tgt = nil
    local cam = WS.CurrentCamera; local h = getHum()
    if cam and h then cam.CameraSubject = h; cam.CameraType = Enum.CameraType.Custom end
end

local function startAR()
    S.AntiRagdoll = true; untrack("ar")
    track("ar", RunService.Heartbeat:Connect(function()
        if not S.AntiRagdoll then return end
        local h = getHum()
        if h then
            if h.PlatformStand then sp(function() h.PlatformStand=false end) end
            sp(function()
                local s = h:GetState()
                if s == Enum.HumanoidStateType.Physics or s == Enum.HumanoidStateType.Ragdoll then
                    h:ChangeState(Enum.HumanoidStateType.GettingUp)
                end
            end)
        end
    end))
end
local function stopAR() S.AntiRagdoll = false; untrack("ar") end

local function applyCS()
    local c = LP.Character; if not c then return end
    local h = c:FindFirstChildOfClass("Humanoid"); if not h then return end
    local s = S.CharScale.val
    sp(function() h.BodyHeightScale.Value = s end); sp(function() h.BodyWidthScale.Value = s end)
    sp(function() h.BodyDepthScale.Value = s end); sp(function() h.HeadScale.Value = s end)
end
local function startCS()
    S.CharScale.on = true; applyCS(); untrack("cs")
    track("cs", RunService.Heartbeat:Connect(function() if S.CharScale.on then applyCS() end end))
end
local function stopCS() S.CharScale.on = false; untrack("cs"); S.CharScale.val = 1; applyCS() end

local function tpToPlr(plr)
    if not plr or not plr.Character then return end
    local r = plr.Character:FindFirstChild("HumanoidRootPart"); if not r then return end
    local mr = getRoot(); if not mr then return end
    sp(function() mr.CFrame = r.CFrame + Vector3.new(0,0,3); mr.AssemblyLinearVelocity = Vector3.zero end)
    sfx(SFX.tp)
end
local function fling()
    local mc = LP.Character; if not mc then return 0 end
    local mr = mc:FindFirstChild("HumanoidRootPart"); if not mr then return 0 end
    local n = 0
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local r = plr.Character:FindFirstChild("HumanoidRootPart")
            if r and (r.Position - mr.Position).Magnitude < 30 then
                sp(function() r.AssemblyLinearVelocity = Vector3.new(math.random(-1500,1500), 1500, math.random(-1500,1500)) end)
                n = n + 1
            end
        end
    end
    return n
end

local function tpTo(p)
    if not p or not getRoot() then return false end
    local r = getRoot(); S.Det.lastTP = tick()
    sp(function() r.CFrame = CFrame.new(p); r.AssemblyLinearVelocity = Vector3.zero; r.AssemblyAngularVelocity = Vector3.zero end)
    return true
end

local function findSpawn()
    local sp1 = WS:FindFirstChildOfClass("SpawnLocation")
    if sp1 then return sp1.Position end
    for _, d in ipairs(WS:GetDescendants()) do if d:IsA("SpawnLocation") then return d.Position end end
end
local function remSpawn()
    local r = getRoot(); if r then S.Spawn = r.Position; saveCfg(); return true end
    return false
end
local function autoSpawn()
    local p = findSpawn()
    if not p then local r = getRoot(); if r then p = r.Position end end
    if p then S.Spawn = p; saveCfg(); return true end
    return false
end

local gui, diagP, diagT

local function pulse(col, big)
    sp(function()
        local ss, es = big and 100 or 70, big and 550 or 420
        local ring = mk("Frame", {Size=UDim2.new(0,ss,0,ss), Position=UDim2.new(0.5,-ss/2,0.5,-ss/2),
            BackgroundTransparency=1, BorderSizePixel=0, ZIndex=151}, gui)
        rnd(ring, ss/2); local s = stk(ring, col or C.cy, big and 5 or 3, 0)
        Tween:Create(ring, TweenInfo.new(0.55), {Size=UDim2.new(0,es,0,es), Position=UDim2.new(0.5,-es/2,0.5,-es/2)}):Play()
        if s then Tween:Create(s, TweenInfo.new(0.55), {Transparency=1}):Play() end
        task.delay(0.65, function() if ring then ring:Destroy() end end)
    end)
end

local function forceSpawn(silent, isGrab, ch)
    if not S.Spawn then if not autoSpawn() then return false end end
    local spPos = S.Spawn + Vector3.new(0,3,0)
    local c = LP.Character
    if c then sp(function() c:PivotTo(CFrame.new(spPos)) end) end
    local r = getRoot()
    if r then sp(function() r.CFrame = CFrame.new(spPos); r.AssemblyLinearVelocity = Vector3.zero; r.AssemblyAngularVelocity = Vector3.zero end) end
    S.TPC = S.TPC + 1; S.Stats.tpBack = S.Stats.tpBack + 1
    S._lastEv = ("↩ spawn (%s)"):format(ch or "?")
    if not silent then
        if isGrab then pulse(C.gr, true); sfx(SFX.ok) else pulse(C.cy, false); sfx(SFX.spawn) end
    end
    return true
end

track("ca", LP.CharacterAdded:Connect(function()
    task.wait(0.5)
    if S.God then startGod() end
    if not S.Spawn then autoSpawn() end
    if S.Invisible then task.wait(0.2); applyInv() end
    if S.CharScale.on then task.wait(0.2); applyCS() end
end))
task.delay(1, function() if S.God then startGod() end end)

-- ═══════════ SCAN ═══════════
local function scanAll(onProg)
    local t0 = tick()
    S.Items = {}
    S.Stats.byK = {fruit=0,egg=0,prompt=0,click=0,tool=0,touch=0,moving=0}
    local r = getRoot(); if not r then return 0 end
    local mp = r.Position
    local cand, seen = {}, {}
    sp(function()
        for _, tag in ipairs(CS:GetTags()) do
            for _, o in ipairs(CS:GetTagged(tag)) do
                if o and o.Parent and not seen[o] then seen[o]=true; table.insert(cand, o) end
            end
        end
    end)
    local dok, desc = pcall(function() return WS:GetDescendants() end)
    if dok and desc then for _, o in ipairs(desc) do if not seen[o] then seen[o]=true; table.insert(cand, o) end end end
    local total = #cand
    local found = 0
    local mc = LP.Character; local bp = getBP()
    local skip = {}
    for _, plr in ipairs(Players:GetPlayers()) do if plr ~= LP and plr.Character then table.insert(skip, plr.Character) end end
    local lset = {}
    for i = 1, total do
        local o = cand[i]
        sp(function()
            if o == WS then return end
            if mc and o:IsDescendantOf(mc) then return end
            if bp and o:IsDescendantOf(bp) then return end
            for _, sr0 in ipairs(skip) do if o:IsDescendantOf(sr0) then return end end
            if not passFilter(o) then return end
            local k, a = kindOf(o); if not k or not PICK[k] then return end
            local p = posOf(o); if not p then return end
            local d = (p - mp).Magnitude; if d > S.Range then return end
            local loc = locOf(o); local m = meta(o)
            local key = o.Name.."_"..math.floor(p.X).."_"..math.floor(p.Y).."_"..math.floor(p.Z)
            table.insert(S.Items, {obj=o, pos=p, dist=d, name=o.Name, key=key, kind=k, action=a,
                location=loc, meta=m, hasPrompt=o:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil})
            found = found + 1
            if S.Stats.byK[k] then S.Stats.byK[k] = S.Stats.byK[k] + 1 end
            lset[loc] = true
        end)
        if i % 200 == 0 then if onProg then sp(onProg, i, total, found) end; task.wait() end
    end
    -- delta
    local nMap = {}
    for _, it in ipairs(S.Items) do nMap[it.key] = it end
    local pMap = S.Prev
    S.New = {}; S.Gone = 0
    for k in pairs(nMap) do if not pMap[k] then S.New[k] = true end end
    for k in pairs(pMap) do if not nMap[k] then S.Gone = S.Gone + 1 end end
    S.Prev = nMap
    -- LoS / contested / priority
    table.sort(S.Items, function(a, b) return a.dist < b.dist end)
    for i, it in ipairs(S.Items) do
        it.isNew = S.New[it.key] == true
        if i <= 50 then it.blk = blocked(it); it.cont = contested(it)
        else it.blk = false; it.cont = false end
        it.priority = prio(it)
    end
    -- hotspot
    local lCnt = 0; local hLoc, hCnt = "", 0; local lMap = {}
    for loc in pairs(lset) do lCnt = lCnt + 1; lMap[loc] = 0 end
    for _, it in ipairs(S.Items) do local l = it.location or "?"; lMap[l] = (lMap[l] or 0) + 1 end
    for loc, c in pairs(lMap) do if c > hCnt then hCnt = c; hLoc = loc end end
    S.Hot.loc = hLoc; S.Hot.cnt = hCnt
    S.Stats.locs = lCnt; S.Stats.obj = total; S.Stats.found = found
    S.Prof.scanMs = (tick() - t0) * 1000
    if onProg then sp(onProg, total, total, found) end
    return found
end

local function grabVerify(o, hb, hf)
    if not o or not o.Parent then return false, "gone" end
    if not alive() then return false, "dead" end
    local now = tick()
    if now - S.Det.lastPrompt < jit(S.Det.PromptCd, 0.4) then
        task.wait(math.max(0.01, S.Det.PromptCd - (now - S.Det.lastPrompt)))
    end
    S.Det.lastPrompt = tick()
    local tpDone = false
    local function tpB(ch)
        if tpDone or not S.Spawn then return end
        tpDone = true
        sp(function() forceSpawn(false, true, ch or "grab") end)
    end
    local ps = {}
    sp(function()
        for _, d in ipairs(o:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d.Enabled then table.insert(ps, d) end
        end
        if o:IsA("BasePart") then
            local p = o:FindFirstChildOfClass("ProximityPrompt")
            if p and p.Enabled and not table.find(ps, p) then table.insert(ps, p) end
        end
    end)
    if #ps > 0 then
        for _, pr in ipairs(ps) do
            if not pr.Parent or not pr.Enabled then continue end
            local tgt = pr.Parent
            if not tgt:IsA("BasePart") then tgt = o:IsA("BasePart") and o or o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart") end
            if tgt and tgt:IsA("BasePart") then
                local rt = getRoot()
                if rt then
                    local y = (pr.MaxActivationDistance or 10) < 3 and 0.4 or 1.2
                    sp(function() rt.CFrame = CFrame.new(tgt.Position + Vector3.new(0,y,0)); rt.AssemblyLinearVelocity = Vector3.zero end)
                    task.wait(0.06)
                end
            end
            local hd = math.clamp(pr.HoldDuration or 0.5, 0.1, 15)
            local act = false
            if API.prompt then
                sp(function() fireproximityprompt(pr) end)
                task.wait(0.2)
                if not pr.Parent or not pr.Enabled then act = true; tpB("prompt") end
            end
            if not act and pr.Parent and pr.Enabled then
                sp(function() pr:InputHoldBegin() end)
                if hb and hf then hb.Visible=true; hf.Size=UDim2.new(0,0,1,0) end
                local st = tick()
                while tick() - st < hd + 0.4 do
                    if not pr.Parent or not pr.Enabled then act = true; break end
                    if hf then sp(function() hf.Size = UDim2.new(math.min(1, (tick()-st)/hd), 0, 1, 0) end) end
                    task.wait(0.025)
                end
                sp(function() pr:InputHoldEnd() end)
                if hb then hb.Visible = false end
                task.wait(0.12)
                if act then tpB("hold"); break end
            end
        end
        if #ps > 0 then return true, "prompt" end
    end
    local cds = {}
    sp(function()
        for _, d in ipairs(o:GetDescendants()) do if d:IsA("ClickDetector") and d.Enabled ~= false then table.insert(cds, d) end end
    end)
    if #cds > 0 and API.click then
        for _, cd in ipairs(cds) do sp(function() fireclickdetector(cd, 10) end); task.wait(0.08) end
        task.wait(0.25); tpB("click"); return true, "click"
    end
    if API.touch then
        local mc = LP.Character
        if mc then
            local mp = mc:FindFirstChild("HumanoidRootPart") or mc:FindFirstChildWhichIsA("BasePart")
            if mp then
                sp(function() firetouchinterest(o, mp, 0) end); task.wait(0.04)
                sp(function() firetouchinterest(o, mp, 1) end); task.wait(0.12)
                tpB("touch"); return true, "touch"
            end
        end
    end
    return false, "no-path"
end

local function steal(it, hb, hf)
    if not it or not it.obj or not it.obj.Parent then return false, "gone" end
    if not getRoot() then return false, "no-root" end
    if not S.Spawn then autoSpawn() end
    if not S.Spawn then return false, "no-spawn" end
    sfx(SFX.tp); tpTo(it.pos + Vector3.new(0,2,0)); task.wait(0.04)
    local okG, why = grabVerify(it.obj, hb, hf)
    task.wait(0.2)
    if okG then
        S.Total = S.Total + 1; S.Taken = S.Taken + 1
        if not S.Prog[it.key] then S.Prog[it.key] = true; saveProg() end
        if not S.Succ[it.kind] then S.Succ[it.kind] = {} end
        S.Succ[it.kind][why] = (S.Succ[it.kind][why] or 0) + 1
        return true, KIND[it.kind] or KIND.prompt
    else
        S.Fail[it.key] = (S.Fail[it.key] or 0) + 1
        if S.Fail[it.key] >= 3 then S.Dead[it.key] = true end
        return false, why
    end
end

-- ═══════════ UI BUILD — COMPACT ═══════════
gui = Instance.new("ScreenGui")
gui.Name = GUI_NAME; gui.ResetOnSpawn = false; gui.DisplayOrder = 100
gui.ZIndexBehavior = Enum.ZIndexBehavior.Global; gui.Parent = PG; gui.IgnoreGuiInset = true
_G.__K547._gui = gui

local diagPanel, diagText
diagPanel = mk("Frame", {Size=UDim2.new(0, 300, 0, 100), Position=UDim2.new(1,-310,1,-110),
    BackgroundColor3=C.bgD, BackgroundTransparency=0.15, BorderSizePixel=0, ZIndex=165, Visible=true}, gui)
rnd(diagPanel, 6); stk(diagPanel, C.gr, 1.5, 0)
diagText = mk("TextLabel", {Size=UDim2.new(1,-12,1,-12), Position=UDim2.new(0,6,0,6),
    BackgroundTransparency=1, Text="", TextColor3=C.gr, Font=Enum.Font.Code, TextSize=9,
    TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top,
    TextWrapped=true, RichText=true, ZIndex=166}, diagPanel)

task.spawn(function()
    while true do
        task.wait(0.4)
        if not diagPanel or not diagPanel.Parent then break end
        if not S.Debug then sp(function() diagPanel.Visible=false end); continue end
        sp(function() diagPanel.Visible=true end)
        local spTxt = S.Spawn and ("%.0f,%.0f"):format(S.Spawn.X, S.Spawn.Z) or "NIL"
        local fl = ""
        if S.Noclip then fl = fl.."NC " end
        if S.Invisible then fl = fl.."INV " end
        if S.Fullbright then fl = fl.."FB " end
        if S.Freecam.on then fl = fl.."FC " end
        if S.Fly.on then fl = fl.."FLY " end
        if S.ESPP.on then fl = fl.."ESP " end
        if S.IESP.on then fl = fl.."IESP " end
        if S.DeepScan then fl = fl.."DEEP " end
        if S.Monitor.on then fl = fl.."MON " end
        if S.LoS then fl = fl.."LoS " end
        if fl == "" then fl = "—" end
        local bk = S.Stats.byK
        local newC = 0; for _ in pairs(S.New) do newC = newC + 1 end
        sp(function()
            diagText.Text = ('TP:%d ↩%d | 📍%s | 📋%d | 🆕%d -%d | 🗺️%d\n<font color="#facc15">%s</font>\n<font color="#22d3ee">🍎%d 🥚%d 🔘%d 👆%d 🛠%d 👋%d ✨%d</font>\n<font color="#a0a0b8">scan %.0fms · %s</font>'):format(
                S.TPC, S.Stats.tpBack, spTxt, #S.Items, newC, S.Gone, S.Stats.locs, fl,
                bk.fruit or 0, bk.egg or 0, bk.prompt or 0, bk.click or 0, bk.tool or 0, bk.touch or 0, bk.moving or 0,
                S.Prof.scanMs, S._lastEv ~= "" and S._lastEv or "—"
            )
        end)
    end
end)

local holdBar = mk("Frame", {Size=UDim2.new(0, 240, 0, 10), Position=UDim2.new(0.5,-120,1,-60),
    BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=160, Visible=false}, gui)
rnd(holdBar, 5); stk(holdBar, C.cy, 1.5, 0)
local holdFill = mk("Frame", {Size=UDim2.new(0,0,1,0), BackgroundColor3=C.cy, BorderSizePixel=0, ZIndex=161}, holdBar)
rnd(holdFill, 5); gr(holdFill, C.cy, C.gr, 0)

-- Main window (COMPACT 420x640)
local WW, WH = 420, 640
local CW, CH = 200, 36
local wx = S.WinXS and S.WinX or 50
local wy = S.WinYS and S.WinY or 50
local win = mk("Frame", {Size=UDim2.new(0,WW,0,WH), Position=UDim2.new(0,wx,0,wy),
    BackgroundColor3=C.bg, BorderSizePixel=0, Active=true, ClipsDescendants=true, ZIndex=1}, gui)
rnd(win, 10); stk(win, C.brd, 1, 0.2)

-- Header (44)
local header = mk("Frame", {Size=UDim2.new(1,0,0,44), BackgroundColor3=C.cd, BorderSizePixel=0, ZIndex=2}, win)
rnd(header, 10)
local accBar = mk("Frame", {Size=UDim2.new(1,-4,0,2), Position=UDim2.new(0,2,0,0),
    BackgroundColor3=C.acc, BorderSizePixel=0, ZIndex=5}, header)
rnd(accBar, 1); gr(accBar, C.acc, C.cy, 0)

local logo = mk("Frame", {Size=UDim2.new(0,28,0,28), Position=UDim2.new(0,8,0,8),
    BackgroundColor3=C.acc, BorderSizePixel=0, ZIndex=3}, header)
rnd(logo, 7); gr(logo, C.acc, C.acc2, 135)
mk("TextLabel", {Size=UDim2.new(1,0,1,0), BackgroundTransparency=1, Text="K",
    TextColor3=Color3.new(1,1,1), Font=Enum.Font.GothamBlack, TextSize=16, ZIndex=4}, logo)

mk("TextLabel", {Size=UDim2.new(0,200,0,16), Position=UDim2.new(0,44,0,6),
    BackgroundTransparency=1, Text="KAISAR", TextColor3=C.txt,
    Font=Enum.Font.GothamBlack, TextSize=14, TextXAlignment=Enum.TextXAlignment.Left, ZIndex=3}, header)

local vB = mk("TextLabel", {Size=UDim2.new(0,40,0,12), Position=UDim2.new(0,100,0,9),
    BackgroundColor3=C.acc, BorderSizePixel=0, Text="v54.7", TextColor3=Color3.new(1,1,1),
    Font=Enum.Font.GothamBold, TextSize=8, TextXAlignment=Enum.TextXAlignment.Center, ZIndex=4}, header)
rnd(vB, 3)

local liveS = mk("TextLabel", {Size=UDim2.new(1,-70,0,12), Position=UDim2.new(0,44,0,24),
    BackgroundTransparency=1, Text="Ready", TextColor3=C.cy,
    Font=Enum.Font.GothamSemibold, TextSize=9, TextXAlignment=Enum.TextXAlignment.Left, ZIndex=3}, header)

local setMin
local function mkHB(t, x, cb)
    local b = mk("TextButton", {Size=UDim2.new(0,22,0,22), Position=UDim2.new(1,x,0.5,-11),
        BackgroundColor3=C.cd2, BorderSizePixel=0, Text=t, TextColor3=C.txt,
        Font=Enum.Font.GothamBold, TextSize=11, AutoButtonColor=false, Active=true, ZIndex=4}, header)
    rnd(b, 5); stk(b, C.brd, 1)
    b.MouseButton1Click:Connect(function() sp(cb) end)
    return b
end
local minB = mkHB("−", -52, function() setMin(not S.Min) end)
local clsB = mkHB("✕", -26, function()
    saveCfg()
    if S.Monitor.cA then pcall(function() S.Monitor.cA:Disconnect() end) end
    if S.Monitor.cR then pcall(function() S.Monitor.cR:Disconnect() end) end
    if S.Monitor.th then pcall(function() task.cancel(S.Monitor.th) end) end
    gui:Destroy(); discAll()
end)
clsB.BackgroundColor3 = C.rd

local pBg = mk("Frame", {Size=UDim2.new(1,-16,0,3), Position=UDim2.new(0,8,0,41),
    BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=3}, header)
rnd(pBg, 1.5)

-- Tabs (26) — 3 tabs
local TCNT = 3
local tabBar = mk("Frame", {Size=UDim2.new(1,-16,0,26), Position=UDim2.new(0,8,0,48),
    BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=2}, win)
rnd(tabBar, 8); stk(tabBar, C.brd, 1, 0.4); pd(tabBar, 3)
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, FillDirection=Enum.FillDirection.Horizontal,
    Padding=UDim.new(0,3), VerticalAlignment=Enum.VerticalAlignment.Center}, tabBar)

local tabF, tabB = {}, {}
local cHost = mk("Frame", {Size=UDim2.new(1,-12,1,-80), Position=UDim2.new(0,6,0,76),
    BackgroundTransparency=1, ZIndex=2}, win)

local function mkScroll()
    local sf = mk("ScrollingFrame", {Size=UDim2.new(1,0,1,0), BackgroundTransparency=1,
        BorderSizePixel=0, CanvasSize=UDim2.new(0,0,0,0), ScrollBarThickness=2,
        ScrollBarImageColor3=C.acc, ZIndex=2, Visible=false}, cHost)
    pcall(function() sf.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
    mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, Padding=UDim.new(0,4)}, sf)
    return sf
end

local closeLocDD, closeSortDD
local function swTab(name)
    S.Tab = name
    for k, f in pairs(tabF) do f.Visible = (k == name) end
    for k, b in pairs(tabB) do
        sp(function()
            if k == name then tw(b, TweenInfo.new(0.15), {BackgroundColor3=C.acc, TextColor3=Color3.new(1,1,1)})
            else tw(b, TweenInfo.new(0.15), {BackgroundColor3=C.cd2, TextColor3=C.t2}) end
        end)
    end
    if closeLocDD then sp(closeLocDD) end
    if closeSortDD then sp(closeSortDD) end
end
local function addTab(name, lbl, ic)
    local b = mk("TextButton", {Size=UDim2.new(1/TCNT,-2,1,0), BackgroundColor3=C.cd2,
        BorderSizePixel=0, Text=(ic or "").." "..lbl, TextColor3=C.t2,
        Font=Enum.Font.GothamBold, TextSize=9, AutoButtonColor=false, Active=true, ZIndex=3}, tabBar)
    rnd(b, 5)
    b.MouseButton1Click:Connect(function() swTab(name) end)
    tabB[name] = b
    local sf = mkScroll(); tabF[name] = sf
    return sf
end

local tabFarm = addTab("farm", "Farm", "🔍")
local tabQuick = addTab("quick", "Quick", "⚡")
local tabAdmin = addTab("admin", "Admin", "👑")

setMin = function(v)
    S.Min = v
    if v then
        tw(win, TweenInfo.new(0.2), {Size=UDim2.new(0,CW,0,CH)})
        cHost.Visible=false; tabBar.Visible=false; logo.Visible=false; vB.Visible=false; pBg.Visible=false
        minB.Text = "+"
        if closeLocDD then sp(closeLocDD) end
        if closeSortDD then sp(closeSortDD) end
    else
        tw(win, TweenInfo.new(0.2), {Size=UDim2.new(0,WW,0,WH)})
        cHost.Visible=true; tabBar.Visible=true; logo.Visible=true; vB.Visible=true; pBg.Visible=true
        minB.Text = "−"
    end
end

-- Drag
do
    local dg, ds, sp0 = false, nil, nil
    header.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dg=true; ds=i.Position; sp0=win.Position end end)
    UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 and dg then
        dg=false; S.WinX=win.Position.X.Offset; S.WinY=win.Position.Y.Offset
        S.WinXS=true; S.WinYS=true; saveCfg()
        if closeLocDD then sp(closeLocDD) end; if closeSortDD then sp(closeSortDD) end
    end end)
    UIS.InputChanged:Connect(function(i) if dg and i.UserInputType == Enum.UserInputType.MouseMovement then
        local d = i.Position - ds
        win.Position = UDim2.new(sp0.X.Scale, sp0.X.Offset+d.X, sp0.Y.Scale, sp0.Y.Offset+d.Y)
    end end)
end

-- UI primitives (COMPACT)
local function sec(par, txt, ic, ord2, col)
    local f = mk("Frame", {Size=UDim2.new(1,0,0,22), BackgroundColor3=C.cd2, BorderSizePixel=0, LayoutOrder=ord2 or 0, ZIndex=3}, par)
    rnd(f, 6); stk(f, col or C.acc, 1, 0.4)
    local bar = mk("Frame", {Size=UDim2.new(0,3,0,12), Position=UDim2.new(0,7,0.5,-6), BackgroundColor3=col or C.acc, BorderSizePixel=0, ZIndex=4}, f)
    rnd(bar, 1.5); gr(bar, col or C.acc, C.cy, 90)
    mk("TextLabel", {Size=UDim2.new(1,-24,1,0), Position=UDim2.new(0,16,0,0), BackgroundTransparency=1,
        Text=(ic and ic.." " or "")..txt, TextColor3=C.txt, Font=Enum.Font.GothamBlack, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left, ZIndex=4}, f)
end
local function tgl(par, lbl, init, cb, ord2)
    local card = mk("Frame", {Size=UDim2.new(1,0,0,28), BackgroundColor3=C.cd, BorderSizePixel=0, LayoutOrder=ord2 or 0, ZIndex=3}, par)
    rnd(card, 6); stk(card, C.brd, 1, 0.3)
    mk("TextLabel", {Size=UDim2.new(1,-56,1,0), Position=UDim2.new(0,10,0,0), BackgroundTransparency=1,
        Text=lbl, TextColor3=C.txt, Font=Enum.Font.GothamSemibold, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left, ZIndex=4}, card)
    local trF = mk("Frame", {Size=UDim2.new(0,34,0,18), Position=UDim2.new(1,-42,0.5,-9),
        BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=4}, card)
    rnd(trF, 9); local trS = stk(trF, C.brd2, 1, 0.4)
    local kn = mk("Frame", {Size=UDim2.new(0,12,0,12), Position=UDim2.new(0,3,0.5,-6),
        BackgroundColor3=C.dim, BorderSizePixel=0, ZIndex=5}, trF)
    rnd(kn, 6)
    local ck = mk("TextButton", {Size=UDim2.new(1,0,1,0), BackgroundTransparency=1, Text="", Active=true, ZIndex=6}, card)
    local st = {Value = init or false}
    local function render()
        if st.Value then
            tw(trF, TweenInfo.new(0.15), {BackgroundColor3=C.gr})
            tw(kn, TweenInfo.new(0.15), {Position=UDim2.new(1,-15,0.5,-6), BackgroundColor3=Color3.new(1,1,1)})
            sp(function() tw(trS, TweenInfo.new(0.15), {Color=C.gr}) end)
        else
            tw(trF, TweenInfo.new(0.15), {BackgroundColor3=C.bgD})
            tw(kn, TweenInfo.new(0.15), {Position=UDim2.new(0,3,0.5,-6), BackgroundColor3=C.dim})
            sp(function() tw(trS, TweenInfo.new(0.15), {Color=C.brd2}) end)
        end
    end
    st.Set = function(v, fire) st.Value=v and true or false; render(); if fire~=false then sp(cb, st.Value) end end
    render(); ck.MouseButton1Click:Connect(function() st.Set(not st.Value) end)
    return st
end
local function sld(par, lbl, mn, mx, df, cb, ord2, dec)
    dec = dec or 0
    local card = mk("Frame", {Size=UDim2.new(1,0,0,38), BackgroundColor3=C.cd, BorderSizePixel=0, LayoutOrder=ord2 or 0, ZIndex=3}, par)
    rnd(card, 6); stk(card, C.brd, 1, 0.3)
    mk("TextLabel", {Size=UDim2.new(1,-70,0,12), Position=UDim2.new(0,10,0,2), BackgroundTransparency=1,
        Text=lbl, TextColor3=C.t2, Font=Enum.Font.GothamSemibold, TextSize=9,
        TextXAlignment=Enum.TextXAlignment.Left, ZIndex=4}, card)
    local vl = mk("TextLabel", {Size=UDim2.new(0,60,0,12), Position=UDim2.new(1,-70,0,2), BackgroundTransparency=1,
        Text="", TextColor3=C.cy, Font=Enum.Font.GothamBlack, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Right, ZIndex=4}, card)
    local trF = mk("Frame", {Size=UDim2.new(1,-20,0,5), Position=UDim2.new(0,10,0,22), BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=4}, card)
    rnd(trF, 2.5); stk(trF, C.brd, 1, 0.6)
    local fl = mk("Frame", {Size=UDim2.new(0,0,1,0), BackgroundColor3=C.acc, BorderSizePixel=0, ZIndex=5}, trF)
    rnd(fl, 2.5); gr(fl, C.acc, C.cy, 0)
    local kn = mk("Frame", {Size=UDim2.new(0,11,0,11), Position=UDim2.new(0,-5.5,0.5,-5.5),
        BackgroundColor3=Color3.new(1,1,1), BorderSizePixel=0, ZIndex=6}, trF)
    rnd(kn, 5.5); stk(kn, C.acc, 1, 0)
    local db = mk("TextButton", {Size=UDim2.new(1,16,1,20), Position=UDim2.new(0,-8,0,-7), BackgroundTransparency=1, Text="", Active=true, ZIndex=7}, trF)
    local st = {Value = df}
    local function fmt(v) return dec==0 and tostring(math.floor(v)) or string.format("%."..dec.."f", v) end
    local function sx(x, fire)
        local p = math.clamp((x - trF.AbsolutePosition.X)/math.max(trF.AbsoluteSize.X,1), 0, 1)
        local v = mn + (mx-mn)*p
        st.Value = v; fl.Size = UDim2.new(p,0,1,0); kn.Position = UDim2.new(p,-5.5,0.5,-5.5)
        vl.Text = fmt(v); if fire~=false then sp(cb, v) end
    end
    local function sv(v, fire)
        v = math.clamp(v or df, mn, mx)
        local p = (v-mn)/(mx-mn)
        st.Value = v; fl.Size = UDim2.new(p,0,1,0); kn.Position = UDim2.new(p,-5.5,0.5,-5.5)
        vl.Text = fmt(v); if fire~=false then sp(cb, v) end
    end
    st.Set = sv; sv(df, false)
    local dg = false
    db.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dg=true; sx(i.Position.X) end end)
    UIS.InputChanged:Connect(function(i) if dg and i.UserInputType == Enum.UserInputType.MouseMovement then sx(i.Position.X) end end)
    UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dg=false end end)
    return st
end
local function btn(par, lbl, col, cb, ord2, h)
    local b = mk("TextButton", {Size=UDim2.new(1,0,0,h or 26), BackgroundColor3=C.cd2, BorderSizePixel=0,
        Text=lbl, TextColor3=C.txt, Font=Enum.Font.GothamBlack, TextSize=10,
        AutoButtonColor=false, Active=true, LayoutOrder=ord2 or 0, ZIndex=3}, par)
    rnd(b, 6); stk(b, col or C.brd, 1, 0.3)
    if col then
        b.BackgroundColor3=col; b.BackgroundTransparency=0.85; b.TextColor3=Color3.new(1,1,1)
        local g = mk("Frame", {Size=UDim2.new(1,0,1,0), BackgroundColor3=col, BackgroundTransparency=0.7,
            BorderSizePixel=0, ZIndex=2}, b)
        rnd(g, 6); gr(g, col, C.acc2, 0)
    end
    b.MouseEnter:Connect(function() sp(function() tw(b, TweenInfo.new(0.12), {BackgroundTransparency=0.7}) end) end)
    b.MouseLeave:Connect(function() sp(function() tw(b, TweenInfo.new(0.12), {BackgroundTransparency=0.85}) end) end)
    b.MouseButton1Click:Connect(function() sp(cb) end)
    return b
end
local function bdg(par, txt, col, ord2, h)
    local l = mk("TextLabel", {Size=UDim2.new(1,0,0,h or 18), BackgroundColor3=C.bgD, BorderSizePixel=0,
        Text=txt, TextColor3=col or C.cy, Font=Enum.Font.GothamBold, TextSize=9,
        TextXAlignment=Enum.TextXAlignment.Center, LayoutOrder=ord2 or 0, ZIndex=3}, par)
    rnd(l, 5); stk(l, col or C.cy, 1, 0.5); pd(l, 3)
    return l
end

-- Notifications (compact)
local nH = mk("Frame", {Size=UDim2.new(0,220,0,60), Position=UDim2.new(1,-230,0,50), BackgroundTransparency=1, ZIndex=20}, gui)
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, Padding=UDim.new(0,4)}, nH)
local function notify(t, col)
    local c = mk("Frame", {Size=UDim2.new(1,0,0,26), Position=UDim2.new(1,240,0,0), BackgroundColor3=C.cd, BorderSizePixel=0, ZIndex=21}, nH)
    rnd(c, 6); stk(c, col or C.acc, 1, 0.2)
    local b = mk("Frame", {Size=UDim2.new(0,3,0,18), Position=UDim2.new(0,5,0.5,-9), BackgroundColor3=col or C.acc, BorderSizePixel=0, ZIndex=22}, c)
    rnd(b, 1.5)
    mk("TextLabel", {Size=UDim2.new(1,-18,1,0), Position=UDim2.new(0,14,0,0), BackgroundTransparency=1,
        Text=t, TextColor3=C.txt, Font=Enum.Font.GothamSemibold, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left, TextWrapped=true, ZIndex=22}, c)
    tw(c, TweenInfo.new(0.2), {Position=UDim2.new(0,0,0,0)})
    task.delay(2.5, function()
        if c and c.Parent then tw(c, TweenInfo.new(0.2), {Position=UDim2.new(1,240,0,0), BackgroundTransparency=1}); task.wait(0.2); if c then c:Destroy() end end
    end)
end

local logL, logLines = nil, {}
local function logIt(t, col)
    table.insert(logLines, 1, {t=tostring(t), c=col or C.t2})
    if #logLines > 30 then table.remove(logLines) end
    if logL then sp(function()
        local a = {}
        for i = 1, math.min(5, #logLines) do
            local l = logLines[i]; table.insert(a, ('<font color="#%s">%s</font>'):format(l.c:ToHex(), l.t))
        end
        logL.Text = table.concat(a, "\n")
    end) end
    print("["..PREFIX.."] "..tostring(t))
end

-- ═══════════ FARM TAB ═══════════
local updSpawnB, rebuildLoc, updLocTrig, updList
local doScan
local ord = 1

-- SPAWN SECTION (restored)
sec(tabFarm, "Spawn", "🏠", ord, C.acc); ord = ord + 1
local spB = bdg(tabFarm, "📍 spawn: not set", C.dim, ord); ord = ord + 1
updSpawnB = function()
    if S.Spawn then spB.Text = ("📍 %.0f,%.0f,%.0f"):format(S.Spawn.X, S.Spawn.Y, S.Spawn.Z); spB.TextColor3 = C.gr
    else spB.Text = "📍 not set"; spB.TextColor3 = C.dim end
end
updSpawnB()

local spRow = mk("Frame", {Size=UDim2.new(1,0,0,26), BackgroundTransparency=1, LayoutOrder=ord, ZIndex=3}, tabFarm)
ord = ord + 1
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, FillDirection=Enum.FillDirection.Horizontal,
    Padding=UDim.new(0,3), VerticalAlignment=Enum.VerticalAlignment.Center}, spRow)
local function mkSB(t, col, cb)
    local b = mk("TextButton", {Size=UDim2.new(1/3,-2,1,0), BackgroundColor3=col, BackgroundTransparency=0.85,
        BorderSizePixel=0, Text=t, TextColor3=Color3.new(1,1,1), Font=Enum.Font.GothamBold, TextSize=9,
        AutoButtonColor=false, Active=true, ZIndex=4}, spRow)
    rnd(b, 5); stk(b, col, 1, 0.3)
    b.MouseButton1Click:Connect(function() sp(cb) end)
    return b
end
mkSB("📍 Save", C.acc2, function() if remSpawn() then updSpawnB(); notify("Spawn saved", C.gr) end end)
mkSB("🎯 Find", C.acc, function() if autoSpawn() then updSpawnB(); notify("Spawn found", C.gr) else notify("No spawn", C.gd) end end)
mkSB("↩ [L]", C.cy, function() if forceSpawn(false, false, "manual") then notify("At spawn", C.cy) else notify("No spawn", C.gd) end end)

-- SCANNER
sec(tabFarm, "Scanner", "🔍", ord, C.neon); ord = ord + 1

local scRow = mk("Frame", {Size=UDim2.new(1,0,0,28), BackgroundTransparency=1, LayoutOrder=ord, ZIndex=3}, tabFarm)
ord = ord + 1
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, FillDirection=Enum.FillDirection.Horizontal,
    Padding=UDim.new(0,4), VerticalAlignment=Enum.VerticalAlignment.Center}, scRow)

local scBtn = mk("TextButton", {Size=UDim2.new(0.55,-2,1,0), BackgroundColor3=C.acc, BorderSizePixel=0,
    Text="🔍 Scan [F3]", TextColor3=Color3.new(1,1,1), Font=Enum.Font.GothamBlack, TextSize=10,
    AutoButtonColor=false, Active=true, ZIndex=4}, scRow)
rnd(scBtn, 6); stk(scBtn, C.neon, 1, 0.3)

local mnBtn = mk("TextButton", {Size=UDim2.new(0.45,-2,1,0), BackgroundColor3=C.cd2, BorderSizePixel=0,
    Text="👁 Mon: OFF", TextColor3=C.t2, Font=Enum.Font.GothamBlack, TextSize=10,
    AutoButtonColor=false, Active=true, ZIndex=4}, scRow)
rnd(mnBtn, 6); stk(mnBtn, C.brd, 1, 0.3)

-- Monitor functions (needed before button connect)
local refreshMonUI

local function monPass(o, k)
    if S.Monitor.filter == "all" then return true end
    if S.Monitor.filter == "fruit" then return k == "fruit" end
    return PICK[k] ~= nil
end
local function monEv(t, col)
    table.insert(S.Monitor.ev, 1, {t=t, c=col or C.cy})
    if #S.Monitor.ev > 20 then table.remove(S.Monitor.ev) end
    if refreshMonUI then task.defer(refreshMonUI) end
end
local function monNew(o)
    if not S.Monitor.on then return end
    if not o or not o.Parent or not passFilter(o) then return end
    local k, a = kindOf(o); if not k or not monPass(o, k) then return end
    local p = posOf(o); if not p then return end
    local r = getRoot(); if not r then return end
    if (p - r.Position).Magnitude > S.Range then return end
    local key = o.Name.."_"..math.floor(p.X).."_"..math.floor(p.Y).."_"..math.floor(p.Z)
    for _, it in ipairs(S.Items) do if it.key == key then return end end
    local loc = locOf(o); local m = meta(o)
    local item = {obj=o, pos=p, dist=(p-r.Position).Magnitude, name=o.Name, key=key, kind=k, action=a,
        location=loc, meta=m, hasPrompt=o:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil,
        isNew=true, blk=false, cont=false}
    item.priority = prio(item)
    table.insert(S.Items, item); S.New[key] = true
    if S.Stats.byK[k] then S.Stats.byK[k] = S.Stats.byK[k] + 1 end
    S.Monitor.add = S.Monitor.add + 1
    monEv(("+ %s (%s)"):format(item.name, k), C.gr)
    if updList then task.defer(updList) end
    if S.IESP.on and refreshIESP then task.defer(refreshIESP) end
end
local function monRem(o)
    if not S.Monitor.on or not o then return end
    for i = #S.Items, 1, -1 do
        if S.Items[i].obj == o then
            local rm = table.remove(S.Items, i)
            S.Monitor.rem = S.Monitor.rem + 1
            monEv(("- %s"):format(rm.name), C.rd)
            if updList then task.defer(updList) end
            return
        end
    end
end
local function startMon()
    if S.Monitor.on then return end
    S.Monitor.on = true
    local _c = {}
    local c1 = WS.DescendantAdded:Connect(function(o) task.defer(function() sp(monNew, o) end) end)
    table.insert(_c, c1); S.Monitor.cA = c1
    local c2 = WS.DescendantRemoving:Connect(function(o) task.defer(function() sp(monRem, o) end) end)
    table.insert(_c, c2); S.Monitor.cR = c2
    _G.__K547._monC = _c
    S.Monitor.th = task.spawn(function()
        while S.Monitor.on do
            task.wait(math.max(1, S.Monitor.int))
            if not S.Monitor.on then break end
            S.Monitor.scans = S.Monitor.scans + 1
            sp(function()
                local dok, desc = pcall(function() return WS:GetDescendants() end)
                if not dok or not desc then return end
                local seen = {}
                for _, it in ipairs(S.Items) do if it.obj then seen[it.obj] = true end end
                for _, o in ipairs(desc) do if not seen[o] and o.Parent then monNew(o) end end
            end)
            if refreshMonUI then task.defer(refreshMonUI) end
        end
    end)
    _G.__K547._monT = S.Monitor.th
end
local function stopMon()
    S.Monitor.on = false
    if S.Monitor.cA then pcall(function() S.Monitor.cA:Disconnect() end); S.Monitor.cA = nil end
    if S.Monitor.cR then pcall(function() S.Monitor.cR:Disconnect() end); S.Monitor.cR = nil end
    if S.Monitor.th then pcall(function() task.cancel(S.Monitor.th) end); S.Monitor.th = nil end
    _G.__K547._monT = nil; _G.__K547._monC = nil
end

mnBtn.MouseButton1Click:Connect(function() sp(function()
    if S.Monitor.on then
        stopMon(); mnBtn.Text="👁 Mon: OFF"; mnBtn.BackgroundColor3=C.cd2; mnBtn.TextColor3=C.t2
        logIt("Monitor OFF", C.gd)
    else
        startMon(); mnBtn.Text="👁 Mon: ON"; mnBtn.BackgroundColor3=C.gr; mnBtn.TextColor3=Color3.new(1,1,1)
        logIt("Monitor ON", C.gr)
    end
    saveCfg()
    if refreshMonUI then task.defer(refreshMonUI) end
end) end)
if S.Monitor.on then mnBtn.Text="👁 Mon: ON"; mnBtn.BackgroundColor3=C.gr; mnBtn.TextColor3=Color3.new(1,1,1) end

-- Filter chips row
local fRow = mk("Frame", {Size=UDim2.new(1,0,0,22), BackgroundTransparency=1, LayoutOrder=ord, ZIndex=3}, tabFarm)
ord = ord + 1
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, FillDirection=Enum.FillDirection.Horizontal,
    Padding=UDim.new(0,3), VerticalAlignment=Enum.VerticalAlignment.Center}, fRow)
local fChips = {}
local function mkFC(key, lbl, col, w)
    local b = mk("TextButton", {Size=UDim2.new(0, w or 40, 1, 0), BackgroundColor3=C.cd2, BorderSizePixel=0,
        Text=lbl, TextColor3=C.t2, Font=Enum.Font.GothamBold, TextSize=9,
        AutoButtonColor=false, Active=true, ZIndex=4}, fRow)
    rnd(b, 5); stk(b, col, 1, 0.4)
    b.MouseButton1Click:Connect(function()
        S.Filt = key
        for k, c in pairs(fChips) do sp(function()
            if k == key then c.BackgroundColor3=col; c.TextColor3=Color3.new(1,1,1)
            else c.BackgroundColor3=C.cd2; c.TextColor3=C.t2 end
        end) end
        saveCfg()
        if updList then updList() end
    end)
    fChips[key] = b
    if key == S.Filt then b.BackgroundColor3=col; b.TextColor3=Color3.new(1,1,1) end
    return b
end
mkFC("all", "All", C.acc, 36)
mkFC("untaken", "Open", C.cy, 42)
mkFC("fruit", "🍎", C.gd, 36)
mkFC("egg", "🥚", C.gd, 36)
mkFC("prompt", "🔘", C.cy, 36)
mkFC("click", "👆", C.neon, 36)
mkFC("tool", "🛠", C.gr, 36)
mkFC("touch", "👋", C.or, 36)
mkFC("moving", "✨", C.pk, 36)
mkFC("new", "🆕", C.gr, 36)

-- extra filter toggles (Deep, LoS, Anch)
local fRow2 = mk("Frame", {Size=UDim2.new(1,0,0,22), BackgroundTransparency=1, LayoutOrder=ord, ZIndex=3}, tabFarm)
ord = ord + 1
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, FillDirection=Enum.FillDirection.Horizontal,
    Padding=UDim.new(0,3), VerticalAlignment=Enum.VerticalAlignment.Center}, fRow2)
local fExtras = {}
local function mkFEx(key, lbl, col, w)
    local b = mk("TextButton", {Size=UDim2.new(0, w or 60, 1, 0), BackgroundColor3=C.cd2, BorderSizePixel=0,
        Text=lbl, TextColor3=C.t2, Font=Enum.Font.GothamBold, TextSize=9,
        AutoButtonColor=false, Active=true, ZIndex=4}, fRow2)
    rnd(b, 5); stk(b, col, 1, 0.4)
    local act = false
    b.MouseButton1Click:Connect(function()
        act = not act
        sp(function()
            if key == "Deep" then S.DeepScan = act
            elseif key == "LoS" then S.LoS = act
            elseif key == "Anch" then S.Filters.OnlyAnch = act end
            if act then b.BackgroundColor3=col; b.TextColor3=Color3.new(1,1,1)
            else b.BackgroundColor3=C.cd2; b.TextColor3=C.t2 end
            saveCfg()
        end)
    end)
    fExtras[key] = {btn=b, set=function(v) act = v; if v then b.BackgroundColor3=col; b.TextColor3=Color3.new(1,1,1)
        else b.BackgroundColor3=C.cd2; b.TextColor3=C.t2 end end}
    return b
end
mkFEx("Deep", "🔽 Deep", C.neon, 56)
mkFEx("LoS", "🎯 LoS", C.cy, 50)
mkFEx("Anch", "⚓ Anch", C.gd, 50)
if S.DeepScan then fExtras.Deep.set(true) end
if S.LoS then fExtras.LoS.set(true) end
if S.Filters.OnlyAnch then fExtras.Anch.set(true) end

-- ESP toggle
tgl(tabFarm, "🎯 ESP items (Highlight + Billboard)", S.IESP.on, function(on)
    if on then startIESP() else stopIESP() end
    saveCfg()
    logIt(on and "Item ESP ON" or "Item ESP OFF", on and C.gr or C.gd)
end, ord); ord = ord + 1

-- Advanced
sec(tabFarm, "Adv", "⚙", ord, C.dim); ord = ord + 1
sld(tabFarm, "Radius", 5000, 1e9, S.Range, function(v) S.Range = math.floor(v); saveCfg() end, ord); ord = ord + 1
sld(tabFarm, "MaxSize (0=off)", 0, 200, S.Filters.MaxSize, function(v) S.Filters.MaxSize = math.floor(v); saveCfg() end, ord); ord = ord + 1
sld(tabFarm, "MaxTrans (1=off)", 0.1, 1, S.Filters.MaxTrans, function(v) S.Filters.MaxTrans = v; saveCfg() end, ord, 2); ord = ord + 1
tgl(tabFarm, "Show diagnostics", S.Debug, function(on) S.Debug = on; saveCfg() end, ord); ord = ord + 1

-- Search
sec(tabFarm, "Search & Sort", "📋", ord, C.gd); ord = ord + 1

local sBox = mk("TextBox", {Size=UDim2.new(1,0,0,24), BackgroundColor3=C.bgD, BorderSizePixel=0,
    Text="", PlaceholderText="🔎 fruit / egg / prompt / location...", PlaceholderColor3=C.dim,
    TextColor3=C.txt, Font=Enum.Font.GothamMedium, TextSize=10, ClearTextOnFocus=false,
    LayoutOrder=ord, ZIndex=3}, tabFarm)
rnd(sBox, 6); stk(sBox, C.brd, 1, 0.5); pd(sBox, 5)
ord = ord + 1
sBox:GetPropertyChangedSignal("Text"):Connect(function() S.Query = sBox.Text; if updList then updList() end end)
sBox.FocusLost:Connect(function() S.Query = sBox.Text; if updList then updList() end end)

-- Location / Sort dropdowns
local ddRow = mk("Frame", {Size=UDim2.new(1,0,0,26), BackgroundTransparency=1, LayoutOrder=ord, ZIndex=3}, tabFarm)
ord = ord + 1
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, FillDirection=Enum.FillDirection.Horizontal,
    Padding=UDim.new(0,3), VerticalAlignment=Enum.VerticalAlignment.Center}, ddRow)

local locTrig = mk("TextButton", {Size=UDim2.new(0.65,-2,1,0), BackgroundColor3=C.cd, BorderSizePixel=0,
    Text="🗺️ All ▾", TextColor3=C.cy, Font=Enum.Font.GothamBold, TextSize=10,
    TextXAlignment=Enum.TextXAlignment.Left, AutoButtonColor=false, Active=true, ZIndex=3}, ddRow)
rnd(locTrig, 6); stk(locTrig, C.cy, 1, 0.5); pd(locTrig, 6)

local srtTrig = mk("TextButton", {Size=UDim2.new(0.35,-2,1,0), BackgroundColor3=C.cd, BorderSizePixel=0,
    Text="🔥 Priority ▾", TextColor3=C.gd, Font=Enum.Font.GothamBold, TextSize=10,
    TextXAlignment=Enum.TextXAlignment.Left, AutoButtonColor=false, Active=true, ZIndex=3}, ddRow)
rnd(srtTrig, 6); stk(srtTrig, C.gd, 1, 0.5); pd(srtTrig, 6)

-- shared overlay
local ddOverlay = mk("TextButton", {Size=UDim2.new(1,0,1,0), Position=UDim2.new(0,0,0,0),
    BackgroundTransparency=1, Text="", Active=true, ZIndex=249, Visible=false}, gui)

-- Location dropdown
local locDD = mk("Frame", {Size=UDim2.new(0,260,0,280), BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=250, Visible=false}, gui)
rnd(locDD, 8); stk(locDD, C.cy, 1.5, 0)
local locSearch = mk("TextBox", {Size=UDim2.new(1,-12,0,24), Position=UDim2.new(0,6,0,6),
    BackgroundColor3=C.cd, BorderSizePixel=0, Text="", PlaceholderText="🔎 search...",
    PlaceholderColor3=C.dim, TextColor3=C.txt, Font=Enum.Font.GothamMedium, TextSize=10,
    ClearTextOnFocus=false, ZIndex=251}, locDD)
rnd(locSearch, 6); stk(locSearch, C.brd, 1, 0.5); pd(locSearch, 5)
local locList = mk("ScrollingFrame", {Size=UDim2.new(1,-12,1,-38), Position=UDim2.new(0,6,0,32),
    BackgroundColor3=C.bgD, BorderSizePixel=0, CanvasSize=UDim2.new(0,0,0,0),
    ScrollBarThickness=2, ScrollBarImageColor3=C.cy, ZIndex=251}, locDD)
rnd(locList, 4)
pcall(function() locList.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, Padding=UDim.new(0,3)}, locList)

-- Sort dropdown
local srtDD = mk("Frame", {Size=UDim2.new(0,200,0,240), BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=250, Visible=false}, gui)
rnd(srtDD, 8); stk(srtDD, C.gd, 1.5, 0)
local srtList = mk("ScrollingFrame", {Size=UDim2.new(1,-12,1,-12), Position=UDim2.new(0,6,0,6),
    BackgroundColor3=C.bgD, BorderSizePixel=0, CanvasSize=UDim2.new(0,0,0,0),
    ScrollBarThickness=2, ScrollBarImageColor3=C.gd, ZIndex=251}, srtDD)
rnd(srtList, 4)
pcall(function() srtList.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, Padding=UDim.new(0,3)}, srtList)

local locChips = {}
closeLocDD = function()
    if locDD then locDD.Visible = false end
    if ddOverlay and not (srtDD and srtDD.Visible) then ddOverlay.Visible = false end
end
closeSortDD = function()
    if srtDD then srtDD.Visible = false end
    if ddOverlay and not (locDD and locDD.Visible) then ddOverlay.Visible = false end
end
ddOverlay.MouseButton1Click:Connect(function() sp(closeLocDD); sp(closeSortDD) end)

updLocTrig = function()
    local t
    if S.Loc == "all" then t = ("🗺️ All (%d) ▾"):format(#S.Items)
    elseif S.Loc == "untaken" then
        local c = 0; for _, it in ipairs(S.Items) do if S.Prog[it.key] ~= true then c = c + 1 end end
        t = ("🗺️ Open (%d) ▾"):format(c)
    else
        local c = 0; for _, it in ipairs(S.Items) do if (it.location or "?") == S.Loc then c = c + 1 end end
        t = ("🗺️ %s (%d) ▾"):format(S.Loc, c)
    end
    if locTrig then locTrig.Text = t end
end

local SORT_LBLS = {
    priority="🔥 Priority", dist_asc="↑ Dist", dist_desc="↓ Dist",
    name_asc="A→Z", name_desc="Z→A",
    location_asc="🗺️ A→Z", location_desc="🗺️ Z→A",
    taken_first="✓ First", taken_last="✗ First",
}
local updSortTrig = function() if srtTrig then srtTrig.Text = (SORT_LBLS[S.Sort] or S.Sort) .. " ▾" end end

local function selLoc(k)
    S.Loc = k; updLocTrig(); if updList then updList() end; sp(closeLocDD)
end
local function mkLocRow(k, lbl, cnt, col)
    local b = mk("TextButton", {Size=UDim2.new(1,0,0,26), BackgroundColor3=C.cd2, BorderSizePixel=0,
        Text="", AutoButtonColor=false, Active=true, ZIndex=252}, locList)
    rnd(b, 5); stk(b, C.brd, 1, 0.4)
    local nl = mk("TextLabel", {Size=UDim2.new(1,-42,1,0), Position=UDim2.new(0,8,0,0), BackgroundTransparency=1,
        Text=lbl, TextColor3=col or C.txt, Font=Enum.Font.GothamBold, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd, ZIndex=253}, b)
    local cl = mk("TextLabel", {Size=UDim2.new(0,34,1,0), Position=UDim2.new(1,-38,0,0), BackgroundTransparency=1,
        Text="("..tostring(cnt or 0)..")", TextColor3=C.dim, Font=Enum.Font.GothamBold, TextSize=9,
        TextXAlignment=Enum.TextXAlignment.Right, ZIndex=253}, b)
    if k == S.Loc then b.BackgroundColor3=C.cy; nl.TextColor3=Color3.new(0,0,0); cl.TextColor3=Color3.new(0,0,0) end
    b.MouseButton1Click:Connect(function() sp(function() selLoc(k) end) end)
    locChips[k] = b
    return b
end

rebuildLoc = function()
    for _, c in ipairs(locList:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    locChips = {}
    local cnts = {}
    for _, it in ipairs(S.Items) do
        local l = it.location or "?"; cnts[l] = (cnts[l] or 0) + 1
    end
    local sq = low(locSearch.Text or "")
    local function m(label) if sq == "" then return true end; return string.find(low(label), sq, 1, true) ~= nil end
    if m("all") then mkLocRow("all", "All locations", #S.Items, C.acc) end
    if m("open") then
        local u = 0; for _, it in ipairs(S.Items) do if S.Prog[it.key] ~= true then u = u + 1 end end
        mkLocRow("untaken", "Open / untaken", u, C.cy)
    end
    local ll = {}
    for loc, c in pairs(cnts) do if m(loc) then table.insert(ll, {l=loc, c=c}) end end
    table.sort(ll, function(a, b) if a.c ~= b.c then return a.c > b.c end; return low(a.l) < low(b.l) end)
    if #ll == 0 then
        mk("TextLabel", {Size=UDim2.new(1,-12,0,26), BackgroundTransparency=1,
            Text=sq == "" and "No locations" or "No matches",
            TextColor3=C.dim, Font=Enum.Font.GothamMedium, TextSize=10, ZIndex=252}, locList)
    else
        for _, x in ipairs(ll) do mkLocRow(x.l, x.l, x.c, C.txt) end
    end
    if S.Loc ~= "all" and S.Loc ~= "untaken" and not cnts[S.Loc] then S.Loc = "all"; updLocTrig() end
end
locSearch:GetPropertyChangedSignal("Text"):Connect(function() if rebuildLoc then sp(rebuildLoc) end end)

local function openLoc()
    if not locDD or not locTrig then return end
    local ap, asz = locTrig.AbsolutePosition, locTrig.AbsoluteSize
    local pw, ph = 260, 280
    local vs = WS.CurrentCamera and WS.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
    local x, y = ap.X, ap.Y + asz.Y + 4
    if x + pw > vs.X then x = vs.X - pw - 6 end; if x < 6 then x = 6 end
    if y + ph > vs.Y then y = ap.Y - ph - 4 end; if y < 6 then y = 6 end
    locDD.Position = UDim2.new(0, x, 0, y)
    locSearch.Text = ""
    rebuildLoc()
    locDD.Visible = true; ddOverlay.Visible = true
    sp(closeSortDD)
end
locTrig.MouseButton1Click:Connect(function() if locDD.Visible then sp(closeLocDD) else sp(openLoc) end end)

local SORT_OPTS = {
    {k="priority", l="🔥 Priority"}, {k="dist_asc", l="↑ Distance"},
    {k="dist_desc", l="↓ Distance"}, {k="name_asc", l="A→Z"}, {k="name_desc", l="Z→A"},
    {k="location_asc", l="🗺️ A→Z"}, {k="location_desc", l="🗺️ Z→A"},
    {k="taken_first", l="✓ Taken first"}, {k="taken_last", l="✗ Untaken first"},
}
local function buildSrt()
    for _, c in ipairs(srtList:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    for _, opt in ipairs(SORT_OPTS) do
        local b = mk("TextButton", {Size=UDim2.new(1,0,0,24), BackgroundColor3=C.cd2, BorderSizePixel=0,
            Text=opt.l, TextColor3=C.txt, Font=Enum.Font.GothamBold, TextSize=10,
            AutoButtonColor=false, TextXAlignment=Enum.TextXAlignment.Left, Active=true, ZIndex=252}, srtList)
        rnd(b, 5); stk(b, C.brd, 1, 0.3); pd(b, 6)
        if opt.k == S.Sort then b.BackgroundColor3=C.gd; b.TextColor3=Color3.new(0,0,0) end
        b.MouseButton1Click:Connect(function() sp(function()
            S.Sort = opt.k; updSortTrig(); saveCfg()
            if updList then updList() end; closeSortDD()
        end) end)
    end
end
local function openSrt()
    if not srtDD or not srtTrig then return end
    local ap, asz = srtTrig.AbsolutePosition, srtTrig.AbsoluteSize
    local pw, ph = 200, 240
    local vs = WS.CurrentCamera and WS.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
    local x, y = ap.X, ap.Y + asz.Y + 4
    if x + pw > vs.X then x = vs.X - pw - 6 end; if x < 6 then x = 6 end
    if y + ph > vs.Y then y = ap.Y - ph - 4 end; if y < 6 then y = 6 end
    srtDD.Position = UDim2.new(0, x, 0, y)
    buildSrt()
    srtDD.Visible = true; ddOverlay.Visible = true
    sp(closeLocDD)
end
srtTrig.MouseButton1Click:Connect(function() if srtDD.Visible then sp(closeSortDD) else sp(openSrt) end end)
updSortTrig()

-- ITEM LIST (compact rows 28px)
local lScroll = mk("ScrollingFrame", {Size=UDim2.new(1,0,0,220), BackgroundColor3=C.bgD, BorderSizePixel=0,
    CanvasSize=UDim2.new(0,0,0,0), ScrollBarThickness=2, ScrollBarImageColor3=C.acc,
    LayoutOrder=ord, ZIndex=3}, tabFarm)
rnd(lScroll, 6); stk(lScroll, C.brd, 1, 0.5); pd(lScroll, 4)
pcall(function() lScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, Padding=UDim.new(0,2)}, lScroll)
ord = ord + 1

local function matchQ(it, q)
    if not q or q == "" then return true end
    local h = low(it.name or "")
    if it.action and type(it.action) == "string" then h = h .. " " .. low(it.action) end
    if it.kind then h = h .. " " .. low(it.kind) end
    if it.location then h = h .. " " .. low(it.location) end
    if it.meta and it.meta.fi then h = h .. " " .. low(it.meta.fi) end
    if S.Prog[it.key] then h = h .. " taken grabbed" else h = h .. " untaken available" end
    if it.isNew then h = h .. " new" end
    if it.cont then h = h .. " contested" end
    if it.blk then h = h .. " blocked" end
    for tk in string.gmatch(q, "%S+") do if string.find(h, tk, 1, true) == nil then return false end end
    return true
end

local SORT_F = {
    priority = function(a, b) return (a.priority or 0) > (b.priority or 0) end,
    dist_desc = function(a, b) return a.dist > b.dist end,
    dist_asc = function(a, b) return a.dist < b.dist end,
    name_asc = function(a, b) return low(a.name) < low(b.name) end,
    name_desc = function(a, b) return low(a.name) > low(b.name) end,
    location_asc = function(a, b) local la, lb = low(a.location or ""), low(b.location or "")
        if la ~= lb then return la < lb end; return a.dist < b.dist end,
    location_desc = function(a, b) local la, lb = low(a.location or ""), low(b.location or "")
        if la ~= lb then return la > lb end; return a.dist < b.dist end,
    taken_first = function(a, b)
        local ta, tb = S.Prog[a.key] and 1 or 0, S.Prog[b.key] and 1 or 0
        if ta ~= tb then return ta > tb end; return a.dist < b.dist end,
    taken_last = function(a, b)
        local ta, tb = S.Prog[a.key] and 1 or 0, S.Prog[b.key] and 1 or 0
        if ta ~= tb then return ta < tb end; return a.dist < b.dist end,
}

updList = function()
    for _, c in ipairs(lScroll:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    local q = low(S.Query or "")
    local flt = S.Filt or "all"; local lf = S.Loc or "all"
    local vis = {}
    for _, it in ipairs(S.Items) do
        local okQ = matchQ(it, q)
        local okF = flt == "all" or (flt == "untaken" and S.Prog[it.key] ~= true) or
            (flt == "new" and it.isNew) or it.kind == flt
        local okL = lf == "all" or (lf == "untaken" and S.Prog[it.key] ~= true) or (it.location or "?") == lf
        if okQ and okF and okL then table.insert(vis, it) end
    end
    local cmp = SORT_F[S.Sort] or SORT_F.priority
    table.sort(vis, cmp)

    if #vis == 0 then
        local e = mk("Frame", {Size=UDim2.new(1,0,0,34), BackgroundColor3=C.cd2, BorderSizePixel=0, ZIndex=4}, lScroll)
        rnd(e, 5)
        mk("TextLabel", {Size=UDim2.new(1,-12,1,0), Position=UDim2.new(0,8,0,0), BackgroundTransparency=1,
            Text=#S.Items == 0 and "📭 Empty — Scan [F3]" or "Nothing",
            TextColor3=C.dim, Font=Enum.Font.GothamMedium, TextSize=10,
            TextXAlignment=Enum.TextXAlignment.Center, ZIndex=5}, e)
        return
    end
    for i, it in ipairs(vis) do
        local taken = S.Prog[it.key] == true
        local dead = S.Dead[it.key] == true
        local ki = KIND[it.kind] or KIND.prompt
        local row = mk("Frame", {Size=UDim2.new(1,0,0,28), BackgroundColor3=C.cd2, BorderSizePixel=0, ZIndex=4}, lScroll)
        rnd(row, 5); stk(row, taken and C.gr or (it.cont and C.rd or C.brd), 1, 0.5)

        -- pr bar
        local pp = math.clamp((it.priority or 0)/40 + 0.5, 0, 1)
        local bb = mk("Frame", {Size=UDim2.new(0,3,1,-4), Position=UDim2.new(0,1,0,2),
            BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=5}, row)
        rnd(bb, 1.5)
        local bf = mk("Frame", {Size=UDim2.new(1,0,pp,0), Position=UDim2.new(0,0,1-pp,0),
            BackgroundColor3=(it.priority or 0) > 10 and C.gr or ((it.priority or 0) > 0 and C.gd or C.dim),
            BorderSizePixel=0, ZIndex=6}, bb)
        rnd(bf, 1.5)

        -- icon
        local ib = mk("Frame", {Size=UDim2.new(0,20,0,20), Position=UDim2.new(0,8,0.5,-10),
            BackgroundColor3=ki.cl, BackgroundTransparency=0.75, BorderSizePixel=0, ZIndex=5}, row)
        rnd(ib, 5)
        mk("TextLabel", {Size=UDim2.new(1,0,1,0), BackgroundTransparency=1, Text=ki.ic,
            TextColor3=Color3.new(1,1,1), Font=Enum.Font.GothamBlack, TextSize=11,
            TextXAlignment=Enum.TextXAlignment.Center, ZIndex=6}, ib)

        local nameX = 32
        if it.isNew then
            local nb = mk("Frame", {Size=UDim2.new(0,26,0,10), Position=UDim2.new(0,32,0,3),
                BackgroundColor3=C.gr, BorderSizePixel=0, ZIndex=5}, row)
            rnd(nb, 2)
            mk("TextLabel", {Size=UDim2.new(1,0,1,0), BackgroundTransparency=1, Text="NEW",
                TextColor3=Color3.new(0,0,0), Font=Enum.Font.GothamBlack, TextSize=6,
                TextXAlignment=Enum.TextXAlignment.Center, ZIndex=6}, nb)
            nameX = 62
        end

        mk("TextLabel", {Size=UDim2.new(1,-nameX-170,0,12), Position=UDim2.new(0,nameX,0,1),
            BackgroundTransparency=1, Text=it.name,
            TextColor3=taken and C.gr or (dead and C.dim or C.txt),
            Font=Enum.Font.GothamBold, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left,
            TextTruncate=Enum.TextTruncate.AtEnd, ZIndex=5}, row)

        local sub = {"🗺️ "..(it.location or "?")}
        table.insert(sub, it.kind)
        if it.action and it.action ~= "" then table.insert(sub, it.action) end
        if it.cont then table.insert(sub, "⚔") end
        if it.blk then table.insert(sub, "🧱") end
        if it.meta and it.meta.v then table.insert(sub, "💰"..it.meta.v) end
        mk("TextLabel", {Size=UDim2.new(1,-nameX-170,0,10), Position=UDim2.new(0,nameX,0,14),
            BackgroundTransparency=1, Text=table.concat(sub, " · "),
            TextColor3=it.cont and C.or or (it.blk and C.dim or ki.cl),
            Font=Enum.Font.GothamMedium, TextSize=8, TextXAlignment=Enum.TextXAlignment.Left,
            TextTruncate=Enum.TextTruncate.AtEnd, ZIndex=5}, row)

        local prC = (it.priority or 0) > 10 and C.gr or ((it.priority or 0) > 0 and C.gd or C.dim)
        mk("TextLabel", {Size=UDim2.new(0,22,0,12), Position=UDim2.new(1,-164,0,2), BackgroundTransparency=1,
            Text="p"..(it.priority or 0), TextColor3=prC, Font=Enum.Font.GothamBold, TextSize=8,
            TextXAlignment=Enum.TextXAlignment.Right, ZIndex=5}, row)

        mk("TextLabel", {Size=UDim2.new(0,44,0,12), Position=UDim2.new(1,-164,0,14), BackgroundTransparency=1,
            Text=fmtD(it.dist), TextColor3=it.dist >= 1000 and C.gd or C.cy,
            Font=Enum.Font.GothamBold, TextSize=9, TextXAlignment=Enum.TextXAlignment.Right, ZIndex=5}, row)

        local tpBtn = mk("TextButton", {Size=UDim2.new(0,26,0,20), Position=UDim2.new(1,-116,0.5,-10),
            BackgroundColor3=C.cy, BackgroundTransparency=0.85, BorderSizePixel=0, Text="📡",
            TextColor3=Color3.new(1,1,1), Font=Enum.Font.GothamBold, TextSize=10,
            AutoButtonColor=false, Active=true, ZIndex=5}, row)
        rnd(tpBtn, 4); stk(tpBtn, C.cy, 1, 0.3)
        tpBtn.MouseButton1Click:Connect(function()
            if not it.obj or not it.obj.Parent then notify("gone", C.gd); return end
            task.spawn(function()
                sfx(SFX.tp)
                if tpTo(it.pos + Vector3.new(0,2,0)) then logIt(("📡 TP → %s"):format(it.name), C.cy) end
            end)
        end)

        local gBtn = mk("TextButton", {Size=UDim2.new(0,46,0,20), Position=UDim2.new(1,-86,0.5,-10),
            BackgroundColor3=C.acc, BorderSizePixel=0, Text="Grab", TextColor3=Color3.new(1,1,1),
            Font=Enum.Font.GothamBlack, TextSize=9, AutoButtonColor=false, Active=true, ZIndex=5}, row)
        rnd(gBtn, 4)
        gBtn.MouseButton1Click:Connect(function()
            if not it.obj or not it.obj.Parent then notify("taken", C.gd); return end
            task.spawn(function()
                if not S.Spawn then autoSpawn() end
                if not S.Spawn then notify("no spawn", C.gd); return end
                local okG, info = steal(it, holdBar, holdFill)
                if okG then logIt(("✓ %s → %s"):format(info.ic, it.name), C.gr); notify(("✓ %s"):format(it.name), C.gr)
                else logIt(("✗ %s (%s)"):format(it.name, tostring(info)), C.rd) end
                if updList then updList() end
                if S.IESP.on then refreshIESP() end
            end)
        end)
    end
end

sec(tabFarm, "Log", "📜", ord, C.cy); ord = ord + 1
logL = mk("TextLabel", {Size=UDim2.new(1,0,0,60), BackgroundColor3=C.bgD, BorderSizePixel=0,
    Text="idle", TextColor3=C.txt, Font=Enum.Font.Code, TextSize=9,
    TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top,
    TextWrapped=true, RichText=true, LayoutOrder=ord, ZIndex=3}, tabFarm)
rnd(logL, 6); stk(logL, C.brd, 1, 0.5); pd(logL, 5)

-- ═══════════ QUICK TAB ═══════════
local qOrd = 1

sec(tabQuick, "Hidden Monitor", "👁", qOrd, C.cy); qOrd = qOrd + 1
local monStatB = bdg(tabQuick, "Monitor: OFF", C.dim, qOrd, 20); qOrd = qOrd + 1

tgl(tabQuick, "Background monitor", S.Monitor.on, function(on)
    if on then startMon(); logIt("Monitor ON", C.gr)
    else stopMon(); logIt("Monitor OFF", C.gd) end
    if mnBtn then
        if on then mnBtn.Text="👁 Mon: ON"; mnBtn.BackgroundColor3=C.gr; mnBtn.TextColor3=Color3.new(1,1,1)
        else mnBtn.Text="👁 Mon: OFF"; mnBtn.BackgroundColor3=C.cd2; mnBtn.TextColor3=C.t2 end
    end
    saveCfg()
end, qOrd); qOrd = qOrd + 1

sld(tabQuick, "Interval (sec)", 1, 30, S.Monitor.int, function(v) S.Monitor.int = math.floor(v); saveCfg() end, qOrd); qOrd = qOrd + 1

local mfRow = mk("Frame", {Size=UDim2.new(1,0,0,22), BackgroundTransparency=1, LayoutOrder=qOrd, ZIndex=3}, tabQuick)
qOrd = qOrd + 1
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, FillDirection=Enum.FillDirection.Horizontal,
    Padding=UDim.new(0,3), VerticalAlignment=Enum.VerticalAlignment.Center}, mfRow)
local mfChips = {}
local function mkMF(k, l, c)
    local b = mk("TextButton", {Size=UDim2.new(1/3,-2,1,0), BackgroundColor3=C.cd2, BorderSizePixel=0,
        Text=l, TextColor3=C.t2, Font=Enum.Font.GothamBold, TextSize=9,
        AutoButtonColor=false, Active=true, ZIndex=4}, mfRow)
    rnd(b, 5); stk(b, c, 1, 0.4)
    if k == S.Monitor.filter then b.BackgroundColor3=c; b.TextColor3=Color3.new(1,1,1) end
    b.MouseButton1Click:Connect(function()
        S.Monitor.filter = k
        for kk, ch in pairs(mfChips) do sp(function()
            if kk == k then ch.BackgroundColor3=c; ch.TextColor3=Color3.new(1,1,1)
            else ch.BackgroundColor3=C.cd2; ch.TextColor3=C.t2 end
        end) end
        saveCfg()
    end)
    mfChips[k] = b
    return b
end
mkMF("pickable", "Pick", C.gr); mkMF("fruit", "🍎", C.gd); mkMF("all", "All", C.cy)

local monStat = mk("TextLabel", {Size=UDim2.new(1,0,0,30), BackgroundColor3=C.bgD, BorderSizePixel=0,
    Text="Scans: 0 · Add: 0 · Rem: 0", TextColor3=C.txt, Font=Enum.Font.Code, TextSize=9,
    TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top,
    TextWrapped=true, RichText=true, LayoutOrder=qOrd, ZIndex=3}, tabQuick)
rnd(monStat, 5); stk(monStat, C.cy, 1, 0.5); pd(monStat, 5); qOrd = qOrd + 1

local monEvL = mk("TextLabel", {Size=UDim2.new(1,0,0,70), BackgroundColor3=C.bgD, BorderSizePixel=0,
    Text="Events...", TextColor3=C.txt, Font=Enum.Font.Code, TextSize=9,
    TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top,
    TextWrapped=true, RichText=true, LayoutOrder=qOrd, ZIndex=3}, tabQuick)
rnd(monEvL, 5); stk(monEvL, C.brd, 1, 0.5); pd(monEvL, 5); qOrd = qOrd + 1

refreshMonUI = function()
    sp(function()
        if monStatB then
            if S.Monitor.on then monStatB.Text="👁 ON"; monStatB.TextColor3=C.gr
            else monStatB.Text="👁 OFF"; monStatB.TextColor3=C.dim end
        end
        if monStat then monStat.Text = ("Scans: %d · Add: %d · Rem: %d\nFilter: %s · Int: %ds"):format(
            S.Monitor.scans, S.Monitor.add, S.Monitor.rem, S.Monitor.filter, S.Monitor.int) end
        if monEvL then
            if #S.Monitor.ev == 0 then monEvL.Text = "Events..."
            else
                local a = {}
                for i = 1, math.min(6, #S.Monitor.ev) do
                    local e = S.Monitor.ev[i]
                    table.insert(a, ('<font color="#%s">%s</font>'):format(e.c:ToHex(), e.t))
                end
                monEvL.Text = table.concat(a, "\n")
            end
        end
    end)
end
refreshMonUI()

sec(tabQuick, "Quick Actions", "⚡", qOrd, C.gd); qOrd = qOrd + 1

btn(tabQuick, "🔥 TP to TOP priority", C.gr, function()
    local b, bp = nil, -math.huge
    for _, it in ipairs(S.Items) do
        if not S.Prog[it.key] and not S.Dead[it.key] and (it.priority or 0) > bp then b=it; bp=it.priority or 0 end
    end
    if b then task.spawn(function()
        sfx(SFX.tp); if tpTo(b.pos + Vector3.new(0,2,0)) then logIt(("🔥 → %s (p%d)"):format(b.name, bp), C.gr) end
    end) else notify("no items", C.gd) end
end, qOrd); qOrd = qOrd + 1

btn(tabQuick, "💎 TP to HOTSPOT", C.acc, function()
    if not S.Hot.loc or S.Hot.loc == "" then notify("no hotspot", C.gd); return end
    local b, bd = nil, math.huge
    for _, it in ipairs(S.Items) do
        if (it.location or "?") == S.Hot.loc and not S.Prog[it.key] and it.dist < bd then b=it; bd=it.dist end
    end
    if b then task.spawn(function()
        sfx(SFX.tp); if tpTo(b.pos + Vector3.new(0,2,0)) then logIt(("💎 → %s (%d)"):format(S.Hot.loc, S.Hot.cnt), C.acc) end
    end) else notify("empty", C.gd) end
end, qOrd); qOrd = qOrd + 1

btn(tabQuick, "🍎 Collect ALL fruits", C.gd, function()
    task.spawn(function()
        local c = 0
        for _, it in ipairs(S.Items) do
            if it.kind == "fruit" and not S.Prog[it.key] and not S.Dead[it.key]
                and it.obj and it.obj.Parent then
                local okG = steal(it, holdBar, holdFill)
                if okG then c = c + 1 end; task.wait(0.12)
            end
        end
        notify(("Fruits: %d"):format(c), c>0 and C.gr or C.gd)
        if updList then updList() end
    end)
end, qOrd); qOrd = qOrd + 1

btn(tabQuick, "🔘 Collect ALL prompts", C.cy, function()
    task.spawn(function()
        local c = 0
        for _, it in ipairs(S.Items) do
            if it.kind == "prompt" and not S.Prog[it.key] and not S.Dead[it.key]
                and it.obj and it.obj.Parent then
                local okG = steal(it, holdBar, holdFill)
                if okG then c = c + 1 end; task.wait(0.12)
            end
        end
        notify(("Prompts: %d"):format(c), c>0 and C.gr or C.gd)
        if updList then updList() end
    end)
end, qOrd); qOrd = qOrd + 1

btn(tabQuick, "⭐ High priority (p>15)", C.or, function()
    task.spawn(function()
        local c = 0
        for _, it in ipairs(S.Items) do
            if not S.Prog[it.key] and not S.Dead[it.key] and (it.priority or 0) > 15
                and it.obj and it.obj.Parent then
                local okG = steal(it, holdBar, holdFill)
                if okG then c = c + 1 end; task.wait(0.12)
            end
        end
        notify(("High: %d"):format(c), c>0 and C.gr or C.gd)
        if updList then updList() end
    end)
end, qOrd); qOrd = qOrd + 1

sec(tabQuick, "Success Stats", "📊", qOrd, C.gr); qOrd = qOrd + 1
local succL = mk("TextLabel", {Size=UDim2.new(1,0,0,60), BackgroundColor3=C.bgD, BorderSizePixel=0,
    Text="no data", TextColor3=C.txt, Font=Enum.Font.Code, TextSize=9,
    TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top,
    TextWrapped=true, RichText=true, LayoutOrder=qOrd, ZIndex=3}, tabQuick)
rnd(succL, 5); stk(succL, C.gr, 1, 0.5); pd(succL, 5); qOrd = qOrd + 1

task.spawn(function()
    while true do
        task.wait(1.5)
        if not gui or not gui.Parent then break end
        sp(function()
            local ls = {}; local ks = {}
            for k in pairs(S.Succ) do table.insert(ks, k) end
            table.sort(ks)
            if #ks == 0 then succL.Text = "no data" else
                for _, k in ipairs(ks) do
                    local s = S.Succ[k]; local t = 0
                    for _, c in pairs(s) do t = t + c end
                    local p = {}
                    for m, c in pairs(s) do table.insert(p, ("%s:%d%%"):format(m, math.floor(c/t*100))) end
                    table.insert(ls, ("%s — %d [%s]"):format(k, t, table.concat(p, " ")))
                end
                local d = 0; for _ in pairs(S.Dead) do d = d + 1 end
                if d > 0 then table.insert(ls, ("\n💀 Dead: %d"):format(d)) end
                succL.Text = table.concat(ls, "\n")
            end
        end)
    end
end)

-- ═══════════ ADMIN TAB ═══════════
local admOrd = 1

sec(tabAdmin, "Movement", "⚡", admOrd, C.gd); admOrd = admOrd + 1
local spS, jpS
tgl(tabAdmin, "Speedhack", S.Speed.on, function(on)
    setSpeed(on, (spS and spS.Value) or S.Speed.val); saveCfg()
end, admOrd); admOrd = admOrd + 1
spS = sld(tabAdmin, "WalkSpeed", 16, 1000, S.Speed.val, function(v)
    S.Speed.val = math.floor(v); if S.Speed.on then setSpeed(true, S.Speed.val) end; saveCfg()
end, admOrd); admOrd = admOrd + 1

tgl(tabAdmin, "Jumphack", S.Jump.on, function(on)
    setJump(on, (jpS and jpS.Value) or S.Jump.val); saveCfg()
end, admOrd); admOrd = admOrd + 1
jpS = sld(tabAdmin, "JumpPower", 50, 1000, S.Jump.val, function(v)
    S.Jump.val = math.floor(v); if S.Jump.on then setJump(true, S.Jump.val) end; saveCfg()
end, admOrd); admOrd = admOrd + 1

tgl(tabAdmin, "Fly [F6]", S.Fly.on, function(on)
    S.Fly.on = on; saveCfg(); if on then startFly() else stopFly() end
end, admOrd); admOrd = admOrd + 1
sld(tabAdmin, "Fly speed", 10, 500, S.Fly.speed, function(v) S.Fly.speed = math.floor(v); saveCfg() end, admOrd); admOrd = admOrd + 1

sec(tabAdmin, "Health", "❤", admOrd, C.rd); admOrd = admOrd + 1
tgl(tabAdmin, "Godmode", S.God, function(on)
    S.God = on; saveCfg(); if on then startGod() else stopGod() end
end, admOrd); admOrd = admOrd + 1

sec(tabAdmin, "Stealth", "👻", admOrd, C.cy); admOrd = admOrd + 1
local ncT = tgl(tabAdmin, "Noclip [F2]", S.Noclip, function(on)
    if on then startNoclip() else stopNoclip() end; logIt(on and "Noclip ON" or "Noclip OFF", on and C.gr or C.gd)
end, admOrd); admOrd = admOrd + 1
local ivT = tgl(tabAdmin, "Invisible [F7]", S.Invisible, function(on)
    if on then startInv() else stopInv() end
end, admOrd); admOrd = admOrd + 1
tgl(tabAdmin, "Anti-Void", S.AntiVoid, function(on) if on then startAV() else stopAV() end end, admOrd); admOrd = admOrd + 1
tgl(tabAdmin, "Anti-Ragdoll", S.AntiRagdoll, function(on) if on then startAR() else stopAR() end end, admOrd); admOrd = admOrd + 1

sec(tabAdmin, "Lighting", "💡", admOrd, C.gd); admOrd = admOrd + 1
local fbT = tgl(tabAdmin, "Fullbright [F10]", S.Fullbright, function(on) if on then startFB() else stopFB() end end, admOrd); admOrd = admOrd + 1

sec(tabAdmin, "Camera", "🎥", admOrd, C.acc); admOrd = admOrd + 1
local fcT = tgl(tabAdmin, "Freecam [F11]", S.Freecam.on, function(on) if on then startFreecam() else stopFreecam() end end, admOrd); admOrd = admOrd + 1
tgl(tabAdmin, "Click TP", S.ClickTP, function(on) if on then startCTP() else stopCTP() end end, admOrd); admOrd = admOrd + 1

sec(tabAdmin, "Players", "👥", admOrd, C.neon); admOrd = admOrd + 1
local peT = tgl(tabAdmin, "ESP Players [F8]", S.ESPP.on, function(on) if on then startPESP() else stopPESP() end end, admOrd); admOrd = admOrd + 1

local pScroll = mk("ScrollingFrame", {Size=UDim2.new(1,0,0,110), BackgroundColor3=C.bgD, BorderSizePixel=0,
    CanvasSize=UDim2.new(0,0,0,0), ScrollBarThickness=2, ScrollBarImageColor3=C.acc,
    LayoutOrder=admOrd, ZIndex=3}, tabAdmin)
rnd(pScroll, 6); stk(pScroll, C.brd, 1, 0.5); pd(pScroll, 4)
pcall(function() pScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, Padding=UDim.new(0,2)}, pScroll)
admOrd = admOrd + 1

local function refreshPlayers()
    for _, c in ipairs(pScroll:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    local ls = {}
    for _, p in ipairs(Players:GetPlayers()) do if p ~= LP then table.insert(ls, p) end end
    if #ls == 0 then
        local e = mk("Frame", {Size=UDim2.new(1,0,0,22), BackgroundColor3=C.cd2, BorderSizePixel=0, ZIndex=4}, pScroll)
        rnd(e, 4)
        mk("TextLabel", {Size=UDim2.new(1,-10,1,0), Position=UDim2.new(0,6,0,0), BackgroundTransparency=1,
            Text="no players", TextColor3=C.dim, Font=Enum.Font.GothamMedium, TextSize=10,
            TextXAlignment=Enum.TextXAlignment.Left, ZIndex=5}, e)
        return
    end
    for _, plr in ipairs(ls) do
        local row = mk("Frame", {Size=UDim2.new(1,0,0,22), BackgroundColor3=C.cd2, BorderSizePixel=0, ZIndex=4}, pScroll)
        rnd(row, 4)
        mk("TextLabel", {Size=UDim2.new(1,-90,0,12), Position=UDim2.new(0,6,0,1), BackgroundTransparency=1,
            Text=plr.DisplayName or plr.Name, TextColor3=C.txt, Font=Enum.Font.GothamBold, TextSize=10,
            TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd, ZIndex=5}, row)
        local dT = "?"
        if plr.Character then
            local pr = plr.Character:FindFirstChild("HumanoidRootPart")
            local mr = getRoot()
            if pr and mr then dT = ("%.0fm"):format((pr.Position - mr.Position).Magnitude) end
        end
        mk("TextLabel", {Size=UDim2.new(1,-90,0,10), Position=UDim2.new(0,6,0,11), BackgroundTransparency=1,
            Text="@"..plr.Name.." · "..dT, TextColor3=C.dim, Font=Enum.Font.GothamMedium, TextSize=8,
            TextXAlignment=Enum.TextXAlignment.Left, ZIndex=5}, row)
        local tpB = mk("TextButton", {Size=UDim2.new(0,36,0,16), Position=UDim2.new(1,-78,0.5,-8),
            BackgroundColor3=C.cy, BackgroundTransparency=0.8, BorderSizePixel=0, Text="TP",
            TextColor3=Color3.new(1,1,1), Font=Enum.Font.GothamBold, TextSize=9,
            AutoButtonColor=false, Active=true, ZIndex=5}, row)
        rnd(tpB, 4); stk(tpB, C.cy, 1, 0.3)
        tpB.MouseButton1Click:Connect(function() sp(function() tpToPlr(plr) end) end)
        local spB = mk("TextButton", {Size=UDim2.new(0,42,0,16), Position=UDim2.new(1,-40,0.5,-8),
            BackgroundColor3=C.acc, BackgroundTransparency=0.8, BorderSizePixel=0, Text="Spec",
            TextColor3=Color3.new(1,1,1), Font=Enum.Font.GothamBold, TextSize=8,
            AutoButtonColor=false, Active=true, ZIndex=5}, row)
        rnd(spB, 4); stk(spB, C.acc, 1, 0.3)
        spB.MouseButton1Click:Connect(function()
            sp(function()
                if S.Spectate.tgt == plr then stopSpec(); notify("Spec off", C.gd)
                else startSpec(plr); notify("Spec → "..plr.DisplayName, C.cy) end
            end)
        end)
    end
end
refreshPlayers()
task.spawn(function()
    while true do task.wait(3); if gui and gui.Parent then sp(refreshPlayers) else break end end
end)

btn(tabAdmin, "🔄 Fling nearby", C.or, function() local n = fling(); logIt(("fling %d"):format(n), C.or) end, admOrd); admOrd = admOrd + 1

sec(tabAdmin, "Char", "🧍", admOrd, C.gr); admOrd = admOrd + 1
sld(tabAdmin, "Size", 0.5, 5, S.CharScale.val, function(v)
    S.CharScale.val = v; if S.CharScale.on then applyCS() end
end, admOrd, 2); admOrd = admOrd + 1
tgl(tabAdmin, "Active Scale", S.CharScale.on, function(on) if on then startCS() else stopCS() end end, admOrd); admOrd = admOrd + 1

sec(tabAdmin, "Utils", "🛡", admOrd, C.acc); admOrd = admOrd + 1
tgl(tabAdmin, "AFK mode", S.AFK, function(on)
    S.AFK = on; saveCfg()
    if on then
        if S.afkThread then pcall(task.cancel, S.afkThread) end
        S.afkThread = task.spawn(function()
            while S.AFK do
                sp(function()
                    local vu = game:GetService("VirtualUser")
                    vu:CaptureController(); vu:ClickButton2(Vector2.new())
                end)
                sp(function() local h = getHum(); if h then h.Jump = true end end)
                task.wait(200)
            end
        end)
        _G.__K547._afk = S.afkThread
    else
        if S.afkThread then pcall(task.cancel, S.afkThread); S.afkThread = nil end
        _G.__K547._afk = nil
    end
end, admOrd); admOrd = admOrd + 1

btn(tabAdmin, "🧹 Reset ALL", C.rd, function()
    S.Prog = {}; S.Succ = {}; S.Fail = {}; S.Dead = {}
    saveProg(); if updList then updList() end; notify("Reset", C.rd)
end, admOrd); admOrd = admOrd + 1
bdg(tabAdmin, ("Ex: "..exName()):sub(1,30), C.dim, admOrd, 18); admOrd = admOrd + 1

sec(tabAdmin, "Keys", "⌨", admOrd, C.dim); admOrd = admOrd + 1
bdg(tabAdmin, "F2 NC · F6 Fly · F7 Inv · F8 ESP · F10 FB · F11 FC", C.dim, admOrd, 18); admOrd = admOrd + 1
bdg(tabAdmin, "F1 Min · F3 Scan · F4 Farm · F9 Quick · L Spawn", C.dim, admOrd, 18); admOrd = admOrd + 1

-- ═══════════ HOTKEYS ═══════════
track("hk", UIS.InputBegan:Connect(function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode.F1 then sp(function() setMin(not S.Min) end) end
    if i.KeyCode == Enum.KeyCode.F2 then sp(function()
        if S.Noclip then stopNoclip(); if ncT then ncT.Set(false, false) end
        else startNoclip(); if ncT then ncT.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F3 then sp(doScan) end
    if i.KeyCode == Enum.KeyCode.F4 then sp(function() swTab("farm") end) end
    if i.KeyCode == Enum.KeyCode.F6 then sp(function()
        S.Fly.on = not S.Fly.on; saveCfg()
        if S.Fly.on then startFly() else stopFly() end
    end) end
    if i.KeyCode == Enum.KeyCode.F7 then sp(function()
        if S.Invisible then stopInv(); if ivT then ivT.Set(false, false) end
        else startInv(); if ivT then ivT.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F8 then sp(function()
        if S.ESPP.on then stopPESP(); if peT then peT.Set(false, false) end
        else startPESP(); if peT then peT.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F9 then sp(function() swTab("quick") end) end
    if i.KeyCode == Enum.KeyCode.F10 then sp(function()
        if S.Fullbright then stopFB(); if fbT then fbT.Set(false, false) end
        else startFB(); if fbT then fbT.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F11 then sp(function()
        if S.Freecam.on then stopFreecam(); if fcT then fcT.Set(false, false) end
        else startFreecam(); if fcT then fcT.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.L then sp(function()
        if not S.Spawn then autoSpawn() end
        if not S.Spawn then notify("no spawn", C.gd); return end
        if forceSpawn(false, false, "L") then logIt("L → spawn", C.cy) end
    end) end
    if i.KeyCode == Enum.KeyCode.Escape then sp(closeLocDD); sp(closeSortDD) end
end))

-- ═══════════ SCAN BUTTON HOOKUP ═══════════
doScan = function()
    showLO()
    task.spawn(function()
        local n = scanAll(function(i, t, f) updLO(i, t, f) end)
        hideLO()
        if updList then updList() end
        if rebuildLoc then rebuildLoc() end
        if updLocTrig then updLocTrig() end
        if S.IESP.on then refreshIESP() end
        local newC = 0; for _ in pairs(S.New) do newC = newC + 1 end
        notify(("Found %d · 🆕%d · -%d · %d locs"):format(n, newC, S.Gone, S.Stats.locs), n>0 and C.gr or C.gd)
        logIt(("scan %.0fms · %d items · %d new"):format(S.Prof.scanMs, n, newC), C.cy)
    end)
end
scBtn.MouseButton1Click:Connect(function() sp(doScan) end)

-- ═══════════ LOAD OVERLAY (compact) ═══════════
local loadOv = mk("Frame", {Size=UDim2.new(1,0,1,0), Position=UDim2.new(0,0,0,0),
    BackgroundColor3=Color3.fromRGB(0,0,0), BackgroundTransparency=0.4,
    BorderSizePixel=0, ZIndex=200, Visible=false}, gui)
local loadCd = mk("Frame", {Size=UDim2.new(0,280,0,140), Position=UDim2.new(0.5,-140,0.5,-70),
    BackgroundColor3=C.bg, BorderSizePixel=0, ZIndex=201}, loadOv)
rnd(loadCd, 10); stk(loadCd, C.acc, 1.5, 0)
mk("TextLabel", {Size=UDim2.new(1,-20,0,20), Position=UDim2.new(0,10,0,10), BackgroundTransparency=1,
    Text="🔍 Scanning...", TextColor3=C.txt, Font=Enum.Font.GothamBlack, TextSize=14,
    TextXAlignment=Enum.TextXAlignment.Left, ZIndex=203}, loadCd)
local loadPB = mk("Frame", {Size=UDim2.new(1,-20,0,6), Position=UDim2.new(0,10,0,40),
    BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=203}, loadCd)
rnd(loadPB, 3)
local loadPF = mk("Frame", {Size=UDim2.new(0,0,1,0), BackgroundColor3=C.gr, BorderSizePixel=0, ZIndex=204}, loadPB)
rnd(loadPF, 3); gr(loadPF, C.gr, C.cy, 0)
local loadCnt = mk("TextLabel", {Size=UDim2.new(1,-20,0,14), Position=UDim2.new(0,10,0,56), BackgroundTransparency=1,
    Text="0 / 0", TextColor3=C.txt, Font=Enum.Font.GothamBold, TextSize=10,
    TextXAlignment=Enum.TextXAlignment.Left, ZIndex=203}, loadCd)
local loadFnd = mk("TextLabel", {Size=UDim2.new(1,-20,0,14), Position=UDim2.new(0,10,0,72), BackgroundTransparency=1,
    Text="Found: 0", TextColor3=C.gd, Font=Enum.Font.GothamBold, TextSize=10,
    TextXAlignment=Enum.TextXAlignment.Left, ZIndex=203}, loadCd)
local loadBrk = mk("TextLabel", {Size=UDim2.new(1,-20,0,12), Position=UDim2.new(0,10,0,90), BackgroundTransparency=1,
    Text="", TextColor3=C.cy, Font=Enum.Font.GothamMedium, TextSize=9,
    TextXAlignment=Enum.TextXAlignment.Left, ZIndex=203}, loadCd)

local function showLO()
    sp(function()
        loadOv.Visible = true; loadPF.Size = UDim2.new(0,0,1,0); loadCnt.Text="0 / 0"
        loadFnd.Text = "Found: 0"; loadBrk.Text = ""
    end)
end
local function updLO(i, t, f)
    sp(function()
        local p = t > 0 and i/t or 0
        loadPF.Size = UDim2.new(p,0,1,0)
        loadCnt.Text = ("%d/%d (%.0f%%)"):format(i, t, p*100)
        loadFnd.Text = "Found: "..f
        local bk = S.Stats.byK
        loadBrk.Text = ("🍎%d 🥚%d 🔘%d 👆%d 🛠%d 👋%d ✨%d"):format(
            bk.fruit or 0, bk.egg or 0, bk.prompt or 0, bk.click or 0, bk.tool or 0, bk.touch or 0, bk.moving or 0)
    end)
end
local function hideLO() sp(function() loadOv.Visible = false end) end

-- ═══════════ ITEM ESP ═══════════
local function adn(it)
    local o = it.obj; if not o or not o.Parent then return nil end
    if o:IsA("BasePart") then return o end
    if o:IsA("Model") then return o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart") end
    if o:IsA("Tool") then return o:FindFirstChild("Handle") or o:FindFirstChildWhichIsA("BasePart") end
    return nil
end

refreshIESP = function()
    for _, h in pairs(S.IESP.hls) do if h and h.Parent then pcall(function() h:Destroy() end) end end
    S.IESP.hls = {}
    for _, b in pairs(S.IESP.bbs) do if b and b.Parent then pcall(function() b:Destroy() end) end end
    S.IESP.bbs = {}
    if not S.IESP.on then return end
    for _, it in ipairs(S.Items) do
        if not it.obj or not it.obj.Parent then continue end
        local ki = KIND[it.kind] or KIND.prompt
        local taken = S.Prog[it.key] == true
        local h = Instance.new("Highlight")
        h.FillColor = taken and C.gr or (it.isNew and C.cy or ki.cl)
        h.OutlineColor = it.cont and C.rd or C.gd
        h.FillTransparency = 0.55; h.OutlineTransparency = 0
        h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        h.Adornee = it.obj
        local p = false; pcall(function() h.Parent = game:GetService("CoreGui"); p=true end)
        if not p then pcall(function() h.Parent = PG end) end
        S.IESP.hls[it.key] = h
        local ad = adn(it)
        if ad and ad:IsA("BasePart") then
            local bg = Instance.new("BillboardGui")
            bg.Adornee = ad; bg.Size = UDim2.new(0, 100, 0, 28)
            bg.AlwaysOnTop = true; bg.StudsOffset = Vector3.new(0, 2.5, 0)
            bg.MaxDistance = 400; bg.LightInfluence = 0
            local nl = Instance.new("TextLabel")
            nl.Size = UDim2.new(1,0,0.55,0); nl.BackgroundTransparency = 1
            nl.Text = (it.isNew and "🆕 " or "")..it.name
            nl.TextColor3 = taken and C.gr or (it.cont and C.rd or ki.cl)
            nl.TextStrokeTransparency = 0; nl.TextStrokeColor3 = Color3.new(0,0,0)
            nl.Font = Enum.Font.GothamBold; nl.TextSize = 9
            nl.TextTruncate = Enum.TextTruncate.AtEnd; nl.Parent = bg
            local dl = Instance.new("TextLabel")
            dl.Size = UDim2.new(1,0,0.45,0); dl.Position = UDim2.new(0,0,0.55,0)
            dl.BackgroundTransparency = 1
            dl.Text = fmtD(it.dist).."  p"..(it.priority or 0)
            dl.TextColor3 = C.cy
            dl.TextStrokeTransparency = 0; dl.TextStrokeColor3 = Color3.fromRGB(0,0,0)
            dl.Font = Enum.Font.GothamBold; dl.TextSize = 8; dl.Parent = bg
            bg.Parent = gui
            S.IESP.bbs[it.key] = bg
        end
    end
end

-- ═══════════ BOOT ═══════════
task.delay(0.3, function()
    if not S.Spawn then
        if autoSpawn() then sp(updSpawnB); logIt("📍 spawn auto-detected", C.gr)
        else logIt("📍 no spawn — Remember or L", C.gd) end
    else sp(updSpawnB) end
    if S.Speed.on then setSpeed(true, S.Speed.val) end
    if S.Jump.on then setJump(true, S.Jump.val) end
    if S.Fly.on then startFly() end
    if S.God then startGod() end
    if S.IESP.on then startIESP() end
    if S.Monitor.on then startMon() end
    if updSortTrig then updSortTrig() end
    if updLocTrig then updLocTrig() end
    if refreshMonUI then refreshMonUI() end
end)

win.Size = UDim2.new(0, 0, 0, 0)
tw(win, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
    {Size = UDim2.new(0, WW, 0, WH)})

logIt("Kaisar v54.7-mini ready — compact UI, safe XOR", C.cy)
logIt(("executor: %s · writefile: %s"):format(exName(), tostring(API.wf)), C.dim)
logIt("All features preserved. Compact layout.", C.gr)

end)

if not ok then
    warn("["..PREFIX.."] v54.7 boot err: "..tostring(err))
end
