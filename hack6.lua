-- Luau, Roblox, executor
-- Kaisar v54.8 compact — all features, minimal size
print("[K548] START")
if _G.K548 then
    local p = _G.K548
    for _, c in pairs(p.c or {}) do pcall(function() c:Disconnect() end) end
    if p.g then pcall(function() p.g:Destroy() end) end
    if p.a then pcall(function() task.cancel(p.a) end) end
    if p.mt then pcall(function() task.cancel(p.mt) end) end
    if p.mc then for _, c in pairs(p.mc) do pcall(function() c:Disconnect() end) end end
end
local P = game:GetService("Players")
local LP = P.LocalPlayer
if not LP then local t = tick() repeat task.wait(0.1); LP = P.LocalPlayer until LP or tick() - t > 15 end
if not LP then warn("[K548] no LP"); return end
local R = game:GetService("RunService")
local U = game:GetService("UserInputService")
local T = game:GetService("TweenService")
local H = game:GetService("HttpService")
local L = game:GetService("Lighting")
local CS = game:GetService("CollectionService")
local W = workspace
local PG = LP:FindFirstChildOfClass("PlayerGui")
if not PG then local t = tick() repeat task.wait(0.1); PG = LP:FindFirstChildOfClass("PlayerGui") until PG or tick() - t > 10 end
if not PG then warn("[K548] no PG"); return end
print("[K548] Services OK")

local function X(s, k)
    k = k or 90
    local t = {}
    for i = 1, #s do
        local b, x, p = string.byte(s, i), 0, 1
        for _ = 0, 7 do
            if math.floor(b / p) % 2 ~= math.floor(k / p) % 2 then x = x + p end
            p = p * 2
        end
        t[i] = string.char(x)
    end
    return table.concat(t)
end
local GN = X("\3\9\1\19\9\10\8\1\11\13")
local PB = X("\3\9\1\19\9\10")
for _, o in ipairs(PG:GetChildren()) do
    if o:IsA("ScreenGui") and o.Name == GN then pcall(function() o:Destroy() end) end
end

local API = {
    click = type(fireclickdetector) == "function",
    touch = type(firetouchinterest) == "function",
    prompt = type(fireproximityprompt) == "function",
    wf = type(writefile) == "function",
    rf = type(readfile) == "function",
    id = type(identifyexecutor) == "function",
}

local S = {
    Sp={on=false, v=100}, Jp={on=false, v=300},
    Gd=false, AFK=false, Fl={on=false, v=50},
    NC=false, Iv=false, FB=false, FBs=nil,
    PESP={on=false, h={}},
    IESP={on=false, h={}, b={}},
    FC={on=false, st=nil, scf=nil, pos=nil, rot=nil},
    AV=false, CTP=false, Spec={on=false, tgt=nil},
    AR=false, CS={on=false, v=1},
    DS=false, LoS=true,
    F={MaxSize=0, MaxTrans=1, OnlyAnch=false},
    Mon={on=false, int=5, th=nil, filt="pickable", ev={}, sc=0, ad=0, rm=0, cA=nil, cR=nil},
    Spawn=nil,
    Items={}, Prev={}, New={}, Gone=0,
    Rng=5e8,
    Q="", Filt="all", Sort="priority", Loc="all",
    Tot=0, Tkn=0, TPC=0,
    Prog={}, Succ={}, Fail={}, Dead={},
    Hot={loc="", cnt=0},
    Det={lastP=0, cd=0.05},
    St={obj=0, fnd=0, back=0, bk={fruit=0,egg=0,prompt=0,click=0,tool=0,touch=0,moving=0}, locs=0},
    Pf={ms=0},
    c={}, _ev="", min=false, tab="farm",
    wx=0, wy=0, wxs=false, wys=false, dbg=true,
}
_G.K548 = {c=S.c, g=nil, a=nil, mt=nil, mc=nil}

local function trk(n, c)
    if S.c[n] then pcall(function() S.c[n]:Disconnect() end) end
    S.c[n] = c; return c
end
local function unt(n)
    if S.c[n] then pcall(function() S.c[n]:Disconnect() end); S.c[n] = nil end
end

local C = {
    bg=Color3.fromRGB(10,10,14), bgD=Color3.fromRGB(6,6,10), cd=Color3.fromRGB(20,20,28),
    cd2=Color3.fromRGB(28,28,40), ac=Color3.fromRGB(168,85,247), n=Color3.fromRGB(217,70,239),
    cy=Color3.fromRGB(34,211,238), gr=Color3.fromRGB(34,197,94), rd=Color3.fromRGB(239,68,68),
    gd=Color3.fromRGB(250,204,21), or=Color3.fromRGB(251,146,60), pk=Color3.fromRGB(236,72,153),
    t=Color3.fromRGB(240,240,248), t2=Color3.fromRGB(180,180,200), dm=Color3.fromRGB(120,120,140),
    br=Color3.fromRGB(48,48,68), br2=Color3.fromRGB(64,64,92),
}

local function mk(cls, p, par)
    local o = Instance.new(cls)
    for k, v in pairs(p) do pcall(function() o[k] = v end) end
    o.Parent = par; return o
end
local function rnd(o, r)
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 6); c.Parent = o; return c
end
local function stk(o, col, th, tp)
    local s = Instance.new("UIStroke"); s.Color = col or C.br; s.Thickness = th or 1
    s.Transparency = tp or 0; s.Parent = o; return s
end
local function pd(o, p)
    local x = Instance.new("UIPadding")
    x.PaddingLeft = UDim.new(0, p); x.PaddingRight = UDim.new(0, p)
    x.PaddingTop = UDim.new(0, p); x.PaddingBottom = UDim.new(0, p); x.Parent = o
end
local function gr(o, c1, c2, r)
    local g = Instance.new("UIGradient"); g.Color = ColorSequence.new(c1, c2); g.Rotation = r or 90; g.Parent = o; return g
end
local function tw(o, ti, p) local t = T:Create(o, ti, p); t:Play(); return t end
local function fd(d) return d >= 1000 and ("%.1fk"):format(d/1000) or ("%.0fm"):format(d) end

local function gH() local c = LP.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local function gR() local c = LP.Character; return c and c:FindFirstChild("HumanoidRootPart") end
local function gB() return LP:FindFirstChildOfClass("Backpack") end
local function alv() local h = gH(); return h and h.Health > 0 end
local function pos(o)
    local ok, p = pcall(function()
        if o:IsA("BasePart") then return o.Position end
        local pp = o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")
        return pp and pp.Position
    end)
    return ok and p or nil
end
local function sfx(id)
    pcall(function()
        local s = Instance.new("Sound"); s.SoundId = "rbxassetid://"..id; s.Volume = 0.2
        s.Parent = game:GetService("SoundService"); s:Play()
        task.delay(3, function() if s then s:Destroy() end end)
    end)
end
local SFX = {ok=12221967, tp=6895079853, sp=9118823103}

local function low(s)
    if type(s) ~= "string" then return "" end
    local r = string.lower(s)
    for a, b in pairs({["А"]="а",["Б"]="б",["В"]="в",["Г"]="г",["Д"]="д",["Е"]="е",["Ё"]="ё",
        ["Ж"]="ж",["З"]="з",["И"]="и",["Й"]="й",["К"]="к",["Л"]="л",["М"]="м",["Н"]="н",
        ["О"]="о",["П"]="п",["Р"]="р",["С"]="с",["Т"]="т",["У"]="у",["Ф"]="ф",["Х"]="х",
        ["Ц"]="ц",["Ч"]="ч",["Ш"]="ш",["Щ"]="щ",["Ъ"]="ъ",["Ы"]="ы",["Ь"]="ь",["Э"]="э",
        ["Ю"]="ю",["Я"]="я"}) do r = r:gsub(a, b) end
    return r
end

local FK = {"rocket","spin","chop","spring","bomb","smoke","spike","flame","falcon","ice-fruit",
    "sand","dark","diamond","light-fruit","rubber","barrier","ghost","magma","quake","buddha",
    "love","spider","sound","phoenix","portal","rumble","paw","gravity","dough","shadow","venom",
    "control","spirit","dragon","leopard","kitsune","gas-fruit","blizzard","pain","creation",
    "eagle","mammoth","trex","t-rex","yeti","biscuit","zushi","gomu","mero","suna","magu",
    "gura","jiki","ryu","uo","hie","yami","pika","ore","kage","kumo","nagi","tono","suke",
    "doku","mink"}
local KIND = {
    fruit={i="🍎", c=C.gd}, egg={i="🥚", c=C.gd}, prompt={i="🔘", c=C.cy},
    click={i="👆", c=C.n}, tool={i="🛠", c=C.gr}, touch={i="👋", c=C.or}, moving={i="✨", c=C.pk},
}
local PK = {fruit=1, egg=1, prompt=1, click=1, tool=1, touch=1, moving=1}

local function iE(s) if type(s) ~= "string" then return false end; return string.find(string.lower(s), "egg", 1, true) ~= nil end
local function iF(s)
    if type(s) ~= "string" then return false end
    local l = string.lower(s)
    if string.find(l, "fruit", 1, true) then return true end
    if string.find(l, "basket", 1, true) then return false end
    for _, kw in ipairs(FK) do if string.find(l, kw, 1, true) then return true end end
    return false
end
local function iFO(o)
    if iF(o.Name) then return true end
    local c, d = o.Parent, 0
    while c and c ~= W and d < 3 do if iF(c.Name) then return true end; c = c.Parent; d = d + 1 end
    return false
end
local function mt(o)
    local m = {tg={}}
    pcall(function()
        m.v = o:GetAttribute("Value"); m.fi = o:GetAttribute("FruitId")
        m.it = o:GetAttribute("ItemType"); m.ifr = o:GetAttribute("IsFruit")
        m.ie = o:GetAttribute("IsEgg"); m.ip = o:GetAttribute("IsPickup")
        m.ipi = o:GetAttribute("IsPickable"); m.ii = o:GetAttribute("IsItem")
        m.cp = o:GetAttribute("CanPickup")
        for _, t in ipairs(CS:GetTags(o)) do table.insert(m.tg, t) end
        for _, c in ipairs(o:GetChildren()) do
            if c:IsA("StringValue") and (c.Name == "FruitId" or c.Name == "ItemType") then m.fi = c.Value
            elseif c:IsA("NumberValue") and c.Name == "Value" then m.v = c.Value
            elseif c:IsA("BoolValue") and c.Name == "IsPickup" then m.ip = c.Value end
        end
    end)
    return m
end
local function hV(m)
    if not m:IsA("Model") then return false end
    local ok, r = pcall(function()
        for _, c in ipairs(m:GetChildren()) do
            if c:IsA("NumberValue") and c.Value > 0 then return true end
            if c:IsA("StringValue") and c.Value ~= "" and #c.Value >= 3 then return true end
        end
        return false
    end)
    return ok and r or false
end
local function isMv(o)
    if not o:IsA("BasePart") or o.Anchored then return false end
    local ok, v = pcall(function() return o.AssemblyLinearVelocity end)
    if not ok or not v or v.Magnitude < 5 then return false end
    for _, p in ipairs(P:GetPlayers()) do if p.Character and o:IsDescendantOf(p.Character) then return false end end
    local s = o.Size
    if math.max(s.X, s.Y, s.Z) > 8 then return false end
    return true
end

local KC = setmetatable({}, {__mode="k"})
local function KOF(o)
    local c = KC[o]
    if c ~= nil then if c == false then return nil end; return c[1], c[2] end
    local ok, k, a = pcall(function()
        if o == W then return nil end
        local mc = LP.Character; if mc and o:IsDescendantOf(mc) then return nil end
        local bp = gB(); if bp and o:IsDescendantOf(bp) then return nil end
        local m = mt(o)
        if m.ip or m.ipi or m.ii or m.cp then
            if m.ifr or (m.it and low(m.it):find("fruit", 1, true)) then return "fruit", "attr" end
            if m.ie or (m.it and low(m.it):find("egg", 1, true)) then return "egg", "attr" end
            return "prompt", "attr"
        end
        if m.ifr or m.it == "Fruit" then return "fruit", "attr" end
        if m.ie or m.it == "Egg" then return "egg", "attr" end
        for _, t in ipairs(m.tg) do
            local lt = low(t)
            if string.find(lt, "fruit", 1, true) then return "fruit", "tag" end
            if string.find(lt, "egg", 1, true) then return "egg", "tag" end
            if string.find(lt, "pickup", 1, true) then return "prompt", "tag" end
        end
        if o:IsA("Tool") then
            if iFO(o) then return "fruit", "tool" end
            return "tool", "tool"
        end
        if (o:IsA("Model") or o:IsA("BasePart")) and iFO(o) then return "fruit", "name" end
        if o:IsA("Model") and hV(o) and (m.v or 0) > 0 then return "fruit", "mv" end
        if iE(o.Name) then return "egg", "name" end
        if o:IsA("Model") or o:IsA("BasePart") then
            local p = o:FindFirstChildWhichIsA("ProximityPrompt", true)
            if p and (p.Enabled or S.DS) then return "prompt", (p.ActionText or "?") end
            local ck = o:FindFirstChildWhichIsA("ClickDetector", true)
            if ck and (ck.Enabled ~= false or S.DS) then return "click", "Click" end
            if o:IsA("BasePart") and (o:FindFirstChildWhichIsA("TouchTransmitter", true) or o:FindFirstChildWhichIsA("TouchInterest", true)) then
                return "touch", "Touch"
            end
        end
        if isMv(o) then return "moving", "vel" end
        return nil
    end)
    if ok and k then KC[o] = {k, a}; return k, a end
    KC[o] = false; return nil
end

local LC = setmetatable({}, {__mode="k"})
local function LOF(o)
    local c = LC[o]; if c then return c end
    local p, cur = {}, o.Parent
    while cur and cur ~= W and cur ~= game and #p < 2 do
        if cur:IsA("Folder") or cur:IsA("Model") then table.insert(p, 1, cur.Name) end
        cur = cur.Parent
    end
    local r
    if #p > 0 then r = table.concat(p, "/")
    else local pp = pos(o); if pp then r = ("Z%d,%d"):format(math.floor(pp.X/1000), math.floor(pp.Z/1000)) else r = "?" end end
    LC[o] = r; return r
end

local RP = RaycastParams.new(); RP.FilterType = Enum.RaycastFilterType.Exclude
local function blk(it)
    if not S.LoS then return false end
    local r = gR(); if not r or not it.pos then return false end
    local fl = {LP.Character}; if it.obj and it.obj.Parent then table.insert(fl, it.obj) end
    RP.FilterDescendantsInstances = fl
    local d = it.pos - r.Position
    if d.Magnitude < 3 then return false end
    return W:Raycast(r.Position, d.Unit * (d.Magnitude - 2), RP) ~= nil
end
local function cont(it)
    for _, p in ipairs(P:GetPlayers()) do
        if p ~= LP and p.Character then
            local r = p.Character:FindFirstChild("HumanoidRootPart")
            if r and (r.Position - it.pos).Magnitude < 12 then return true end
        end
    end
    return false
end
local function pF(o)
    local f = S.F
    if o:IsA("BasePart") then
        if f.MaxSize > 0 then local s = o.Size; if math.max(s.X, s.Y, s.Z) > f.MaxSize then return false end end
        if f.MaxTrans < 1 and o.Transparency >= f.MaxTrans then return false end
        if f.OnlyAnch and not o.Anchored then return false end
    end
    return true
end
local function PRI(it)
    local p = 0
    if it.hp then p = p + 10 end
    if it.k == "fruit" then p = p + 15
    elseif it.k == "egg" then p = p + 10
    elseif it.k == "prompt" then p = p + 5
    elseif it.k == "moving" then p = p + 8
    elseif it.k == "tool" then p = p + 3 end
    if S.Prog[it.key] then p = p - 20 end
    if S.Dead[it.key] then p = p - 50 end
    if it.blk then p = p - 15 end
    if it.cont then p = p - 10 end
    p = p - math.min((it.dist or 0) / 50, 20)
    if it.m and it.m.v then p = p + math.min(it.m.v, 10) end
    if it.nw then p = p + 5 end
    return math.floor(p)
end

local function setSp(on, v)
    S.Sp.on = on; if v then S.Sp.v = v end
    unt("sp")
    if not on then local h = gH(); if h then pcall(function() h.WalkSpeed = 16 end) end; return end
    trk("sp", R.Heartbeat:Connect(function()
        local h = gH(); if h then pcall(function() h.WalkSpeed = S.Sp.v end) end
    end))
end
local function setJp(on, v)
    S.Jp.on = on; if v then S.Jp.v = v end
    unt("jp")
    if not on then local h = gH(); if h then pcall(function() h.UseJumpPower=true; h.JumpPower=50 end) end; return end
    trk("jp", R.Heartbeat:Connect(function()
        local h = gH(); if h then pcall(function() h.UseJumpPower=true; h.JumpPower=S.Jp.v end) end
    end))
end
local function sGod()
    if S.c.gd then return end
    trk("gd", R.Heartbeat:Connect(function()
        if not S.Gd then return end
        local h = gH(); if h then pcall(function() h.MaxHealth=math.huge; h.Health=h.MaxHealth end) end
    end))
end
local function stGod() unt("gd") end

local BV = "FlyBV"; local BGR = "FlyBG"
local function sFly()
    S.Fl.on = true; unt("fl")
    trk("fl", R.Heartbeat:Connect(function()
        if not S.Fl.on then return end
        local c = LP.Character; if not c then return end
        local h = c:FindFirstChild("HumanoidRootPart"); if not h then return end
        local hm = c:FindFirstChildOfClass("Humanoid")
        if hm then pcall(function() hm.PlatformStand=true end) end
        local bv = h:FindFirstChild(BV)
        if not bv then bv = Instance.new("BodyVelocity"); bv.Name=BV; bv.MaxForce=Vector3.new(1e9,1e9,1e9); bv.P=12500; bv.Parent=h end
        local bg = h:FindFirstChild(BGR)
        if not bg then bg = Instance.new("BodyGyro"); bg.Name=BGR; bg.MaxTorque=Vector3.new(1e9,1e9,1e9); bg.P=12500; bg.D=100; bg.Parent=h end
        local cam = W.CurrentCamera
        if cam then
            bg.CFrame = cam.CFrame
            local mv = Vector3.zero
            if U:IsKeyDown(Enum.KeyCode.W) then mv = mv + cam.CFrame.LookVector end
            if U:IsKeyDown(Enum.KeyCode.S) then mv = mv - cam.CFrame.LookVector end
            if U:IsKeyDown(Enum.KeyCode.A) then mv = mv - cam.CFrame.RightVector end
            if U:IsKeyDown(Enum.KeyCode.D) then mv = mv + cam.CFrame.RightVector end
            if U:IsKeyDown(Enum.KeyCode.Space) then mv = mv + Vector3.new(0,1,0) end
            if U:IsKeyDown(Enum.KeyCode.LeftShift) then mv = mv - Vector3.new(0,1,0) end
            bv.Velocity = mv.Magnitude > 0 and (mv.Unit * S.Fl.v) or Vector3.zero
        end
    end))
end
local function stFly()
    S.Fl.on = false; unt("fl")
    local c = LP.Character
    if c then
        local h = c:FindFirstChild("HumanoidRootPart")
        if h then
            local bv = h:FindFirstChild(BV); if bv then bv:Destroy() end
            local bg = h:FindFirstChild(BGR); if bg then bg:Destroy() end
        end
        local hm = c:FindFirstChildOfClass("Humanoid")
        if hm then pcall(function() hm.PlatformStand=false end) end
    end
end

local function sNC()
    S.NC = true; unt("nc")
    trk("nc", R.Stepped:Connect(function()
        if not S.NC then return end
        local c = LP.Character; if not c then return end
        for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then pcall(function() p.CanCollide=false end) end end
    end))
end
local function stNC()
    S.NC = false; unt("nc")
    local c = LP.Character
    if c then for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then pcall(function() p.CanCollide=true end) end end end
end

local function aInv()
    local c = LP.Character; if not c then return end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") then pcall(function() p.LocalTransparencyModifier=1; p.Transparency=1 end)
        elseif p:IsA("Decal") then pcall(function() p.Transparency=1 end) end
    end
end
local function sInv()
    S.Iv = true; aInv(); unt("iv")
    trk("iv", R.Heartbeat:Connect(function() if S.Iv then aInv() end end))
end
local function stInv()
    S.Iv = false; unt("iv")
    local c = LP.Character
    if c then for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") then pcall(function() p.LocalTransparencyModifier=0; p.Transparency=0 end)
        elseif p:IsA("Decal") then pcall(function() p.Transparency=0 end) end
    end end
end

local function sFB()
    S.FB = true
    if not S.FBs then
        S.FBs = {a=L.Ambient, oa=L.OutdoorAmbient, b=L.Brightness, ct=L.ClockTime, fe=L.FogEnd, gs=L.GlobalShadows}
    end
    L.Ambient = Color3.new(1,1,1); L.OutdoorAmbient = Color3.new(1,1,1)
    L.Brightness = 2; L.ClockTime = 14; L.FogEnd = 100000; L.GlobalShadows = false
end
local function stFB()
    S.FB = false
    if S.FBs then
        local s = S.FBs
        L.Ambient=s.a; L.OutdoorAmbient=s.oa; L.Brightness=s.b; L.ClockTime=s.ct; L.FogEnd=s.fe; L.GlobalShadows=s.gs
        S.FBs = nil
    end
end

local function refPESP()
    for _, h in pairs(S.PESP.h) do if h and h.Parent then pcall(function() h:Destroy() end) end end
    S.PESP.h = {}
    if not S.PESP.on then return end
    for _, p in ipairs(P:GetPlayers()) do
        if p ~= LP and p.Character then
            local h = Instance.new("Highlight")
            h.FillColor=C.rd; h.OutlineColor=C.gd; h.FillTransparency=0.55; h.OutlineTransparency=0
            h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop; h.Adornee=p.Character
            local ok = false; pcall(function() h.Parent=game:GetService("CoreGui"); ok=true end)
            if not ok then pcall(function() h.Parent=PG end) end
            S.PESP.h[p] = h
        end
    end
end
local function sPESP() S.PESP.on = true; refPESP() end
local function stPESP() S.PESP.on = false; refPESP() end
trk("pa", P.PlayerAdded:Connect(function() if S.PESP.on then task.defer(refPESP) end end))
trk("pr", P.PlayerRemoving:Connect(function() if S.PESP.on then task.defer(refPESP) end end))

local refIESP
local function sIESP() S.IESP.on = true; if refIESP then refIESP() end end
local function stIESP() S.IESP.on = false; if refIESP then refIESP() end end

local function sFC()
    local cam = W.CurrentCamera; if not cam then return end
    S.FC.on = true; S.FC.st = cam.CameraType; S.FC.scf = cam.CFrame
    S.FC.pos = cam.CFrame.Position; S.FC.rot = cam.CFrame
    cam.CameraType = Enum.CameraType.Scriptable
    unt("fc"); unt("fcM")
    trk("fc", R.RenderStepped:Connect(function(dt)
        if not S.FC.on then return end
        local c = W.CurrentCamera; if not c then return end
        local mv = Vector3.zero
        if U:IsKeyDown(Enum.KeyCode.W) then mv=mv+S.FC.rot.LookVector end
        if U:IsKeyDown(Enum.KeyCode.S) then mv=mv-S.FC.rot.LookVector end
        if U:IsKeyDown(Enum.KeyCode.A) then mv=mv-S.FC.rot.RightVector end
        if U:IsKeyDown(Enum.KeyCode.D) then mv=mv+S.FC.rot.RightVector end
        if U:IsKeyDown(Enum.KeyCode.Space) then mv=mv+Vector3.new(0,1,0) end
        if U:IsKeyDown(Enum.KeyCode.LeftShift) then mv=mv-Vector3.new(0,1,0) end
        if mv.Magnitude > 0 then S.FC.pos = S.FC.pos + mv.Unit * 80 * dt end
        S.FC.rot = CFrame.new(S.FC.pos) * (S.FC.rot - S.FC.rot.Position)
        c.CFrame = S.FC.rot
    end))
    trk("fcM", U.InputChanged:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Delta
            S.FC.rot = S.FC.rot * CFrame.Angles(-d.Y*0.005, -d.X*0.005, 0)
        end
    end))
end
local function stFC()
    S.FC.on = false; unt("fc"); unt("fcM")
    local cam = W.CurrentCamera
    if cam and S.FC.st then cam.CameraType = S.FC.st; if S.FC.scf then cam.CFrame = S.FC.scf end end
end

local function sAV()
    S.AV = true; unt("av")
    trk("av", R.Heartbeat:Connect(function()
        if not S.AV then return end
        local r = gR()
        if r and r.Position.Y < -500 and S.Spawn then
            pcall(function() r.CFrame = CFrame.new(S.Spawn + Vector3.new(0,5,0)) end)
            pcall(function() r.AssemblyLinearVelocity = Vector3.zero end)
        end
    end))
end
local function stAV() S.AV = false; unt("av") end

local function sCTP()
    S.CTP = true
    local m = LP:GetMouse(); unt("ctp")
    trk("ctp", m.Button1Down:Connect(function()
        if not S.CTP then return end
        local ok, f = pcall(function() return U:GetFocusedTextBox() end); if ok and f then return end
        local t = m.Hit
        if t then local r = gR(); if r then
            pcall(function() r.CFrame = t + Vector3.new(0,3,0) end)
            pcall(function() r.AssemblyLinearVelocity = Vector3.zero end)
            sfx(SFX.tp)
        end end
    end))
end
local function stCTP() S.CTP = false; unt("ctp") end

local function sSpec(plr)
    if not plr or not plr.Character then return end
    local h = plr.Character:FindFirstChildOfClass("Humanoid"); if not h then return end
    S.Spec.on = true; S.Spec.tgt = plr
    local cam = W.CurrentCamera; if cam then cam.CameraSubject = h; cam.CameraType = Enum.CameraType.Custom end
end
local function stSpec()
    S.Spec.on = false; S.Spec.tgt = nil
    local cam = W.CurrentCamera; local h = gH()
    if cam and h then cam.CameraSubject = h; cam.CameraType = Enum.CameraType.Custom end
end

local function sAR()
    S.AR = true; unt("ar")
    trk("ar", R.Heartbeat:Connect(function()
        if not S.AR then return end
        local h = gH()
        if h then
            if h.PlatformStand then pcall(function() h.PlatformStand=false end) end
            pcall(function()
                local s = h:GetState()
                if s == Enum.HumanoidStateType.Physics or s == Enum.HumanoidStateType.Ragdoll then
                    h:ChangeState(Enum.HumanoidStateType.GettingUp)
                end
            end)
        end
    end))
end
local function stAR() S.AR = false; unt("ar") end

local function aCS()
    local c = LP.Character; if not c then return end
    local h = c:FindFirstChildOfClass("Humanoid"); if not h then return end
    local s = S.CS.v
    pcall(function() h.BodyHeightScale.Value=s end)
    pcall(function() h.BodyWidthScale.Value=s end)
    pcall(function() h.BodyDepthScale.Value=s end)
    pcall(function() h.HeadScale.Value=s end)
end
local function sCS()
    S.CS.on = true; aCS(); unt("cs")
    trk("cs", R.Heartbeat:Connect(function() if S.CS.on then aCS() end end))
end
local function stCS() S.CS.on = false; unt("cs"); S.CS.v = 1; aCS() end

local function tpP(plr)
    if not plr or not plr.Character then return end
    local r = plr.Character:FindFirstChild("HumanoidRootPart"); if not r then return end
    local mr = gR(); if not mr then return end
    pcall(function() mr.CFrame = r.CFrame + Vector3.new(0,0,3); mr.AssemblyLinearVelocity = Vector3.zero end)
    sfx(SFX.tp)
end
local function flng()
    local mc = LP.Character; if not mc then return 0 end
    local mr = mc:FindFirstChild("HumanoidRootPart"); if not mr then return 0 end
    local n = 0
    for _, p in ipairs(P:GetPlayers()) do
        if p ~= LP and p.Character then
            local r = p.Character:FindFirstChild("HumanoidRootPart")
            if r and (r.Position - mr.Position).Magnitude < 30 then
                pcall(function() r.AssemblyLinearVelocity = Vector3.new(math.random(-1500,1500), 1500, math.random(-1500,1500)) end)
                n = n + 1
            end
        end
    end
    return n
end

local function tp2(p)
    if not p or not gR() then return false end
    local r = gR(); S.Det.lastP = tick()
    pcall(function() r.CFrame = CFrame.new(p); r.AssemblyLinearVelocity = Vector3.zero; r.AssemblyAngularVelocity = Vector3.zero end)
    return true
end

local function findSP()
    local s = W:FindFirstChildOfClass("SpawnLocation")
    if s then return s.Position end
    for _, d in ipairs(W:GetDescendants()) do if d:IsA("SpawnLocation") then return d.Position end end
end
local function remSP()
    local r = gR(); if r then S.Spawn = r.Position; return true end
    return false
end
local function autoSP()
    local p = findSP()
    if not p then local r = gR(); if r then p = r.Position end end
    if p then S.Spawn = p; return true end
    return false
end

local gui, diagP, diagT
local function pulse(col, big)
    pcall(function()
        local ss, es = big and 100 or 70, big and 550 or 420
        local ring = mk("Frame", {Size=UDim2.new(0,ss,0,ss), Position=UDim2.new(0.5,-ss/2,0.5,-ss/2),
            BackgroundTransparency=1, BorderSizePixel=0, ZIndex=151}, gui)
        rnd(ring, ss/2); local s = stk(ring, col or C.cy, big and 5 or 3, 0)
        T:Create(ring, TweenInfo.new(0.55), {Size=UDim2.new(0,es,0,es), Position=UDim2.new(0.5,-es/2,0.5,-es/2)}):Play()
        if s then T:Create(s, TweenInfo.new(0.55), {Transparency=1}):Play() end
        task.delay(0.65, function() if ring then ring:Destroy() end end)
    end)
end

local function forceSP(silent, isG, ch)
    if not S.Spawn then if not autoSP() then return false end end
    local sp = S.Spawn + Vector3.new(0,3,0)
    local c = LP.Character
    if c then pcall(function() c:PivotTo(CFrame.new(sp)) end) end
    local r = gR()
    if r then pcall(function() r.CFrame = CFrame.new(sp); r.AssemblyLinearVelocity = Vector3.zero; r.AssemblyAngularVelocity = Vector3.zero end) end
    S.TPC = S.TPC + 1; S.St.back = S.St.back + 1
    S._ev = ("↩ spawn ("..(ch or "?")..")")
    if not silent then if isG then pulse(C.gr, true); sfx(SFX.ok) else pulse(C.cy, false); sfx(SFX.sp) end end
    return true
end

trk("ca", LP.CharacterAdded:Connect(function()
    task.wait(0.5)
    if S.Gd then sGod() end
    if not S.Spawn then autoSP() end
    if S.Iv then task.wait(0.2); aInv() end
    if S.CS.on then task.wait(0.2); aCS() end
end))
task.delay(1, function() if S.Gd then sGod() end end)

local function scan(onP)
    local t0 = tick()
    S.Items = {}
    S.St.bk = {fruit=0, egg=0, prompt=0, click=0, tool=0, touch=0, moving=0}
    local r = gR(); if not r then return 0 end
    local mp = r.Position
    local cd, sn = {}, {}
    pcall(function()
        for _, t in ipairs(CS:GetTags()) do
            for _, o in ipairs(CS:GetTagged(t)) do
                if o and o.Parent and not sn[o] then sn[o]=true; table.insert(cd, o) end
            end
        end
    end)
    local ok, ds = pcall(function() return W:GetDescendants() end)
    if ok and ds then for _, o in ipairs(ds) do if not sn[o] then sn[o]=true; table.insert(cd, o) end end end
    local tt = #cd; local fnd = 0
    local mc = LP.Character; local bp = gB()
    local skp = {}
    for _, p in ipairs(P:GetPlayers()) do if p ~= LP and p.Character then table.insert(skp, p.Character) end end
    local ls = {}
    for i = 1, tt do
        local o = cd[i]
        pcall(function()
            if o == W then return end
            if mc and o:IsDescendantOf(mc) then return end
            if bp and o:IsDescendantOf(bp) then return end
            for _, s0 in ipairs(skp) do if o:IsDescendantOf(s0) then return end end
            if not pF(o) then return end
            local k, a = KOF(o); if not k or not PK[k] then return end
            local p = pos(o); if not p then return end
            local d = (p - mp).Magnitude; if d > S.Rng then return end
            local lc = LOF(o); local m = mt(o)
            local ky = o.Name.."_"..math.floor(p.X).."_"..math.floor(p.Y).."_"..math.floor(p.Z)
            table.insert(S.Items, {obj=o, pos=p, dist=d, name=o.Name, key=ky, k=k, act=a,
                loc=lc, m=m, hp=o:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil})
            fnd = fnd + 1
            if S.St.bk[k] then S.St.bk[k] = S.St.bk[k] + 1 end
            ls[lc] = true
        end)
        if i % 200 == 0 then if onP then pcall(onP, i, tt, fnd) end; task.wait() end
    end
    local nMap = {}
    for _, it in ipairs(S.Items) do nMap[it.key] = it end
    local pM = S.Prev
    S.New = {}; S.Gone = 0
    for k in pairs(nMap) do if not pM[k] then S.New[k] = true end end
    for k in pairs(pM) do if not nMap[k] then S.Gone = S.Gone + 1 end end
    S.Prev = nMap
    table.sort(S.Items, function(a, b) return a.dist < b.dist end)
    for i, it in ipairs(S.Items) do
        it.nw = S.New[it.key] == true
        if i <= 50 then it.blk = blk(it); it.cont = cont(it) else it.blk = false; it.cont = false end
        it.pr = PRI(it)
    end
    local lc, hL, hC, lM = 0, "", 0, {}
    for loc in pairs(ls) do lc = lc + 1; lM[loc] = 0 end
    for _, it in ipairs(S.Items) do local l = it.loc or "?"; lM[l] = (lM[l] or 0) + 1 end
    for loc, c in pairs(lM) do if c > hC then hC = c; hL = loc end end
    S.Hot.loc = hL; S.Hot.cnt = hC
    S.St.locs = lc; S.St.obj = tt; S.St.fnd = fnd
    S.Pf.ms = (tick() - t0) * 1000
    if onP then pcall(onP, tt, tt, fnd) end
    return fnd
end

local function grabV(o, hb, hf)
    if not o or not o.Parent then return false, "gone" end
    if not alv() then return false, "dead" end
    local now = tick()
    if now - S.Det.lastP < S.Det.cd then task.wait(S.Det.cd - (now - S.Det.lastP)) end
    S.Det.lastP = tick()
    local done = false
    local function tpb(ch)
        if done or not S.Spawn then return end
        done = true; pcall(function() forceSP(false, true, ch or "grab") end)
    end
    local ps = {}
    pcall(function()
        for _, d in ipairs(o:GetDescendants()) do if d:IsA("ProximityPrompt") and d.Enabled then table.insert(ps, d) end end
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
                local rt = gR()
                if rt then
                    local y = (pr.MaxActivationDistance or 10) < 3 and 0.4 or 1.2
                    pcall(function() rt.CFrame = CFrame.new(tgt.Position + Vector3.new(0,y,0)); rt.AssemblyLinearVelocity = Vector3.zero end)
                    task.wait(0.06)
                end
            end
            local hd = math.clamp(pr.HoldDuration or 0.5, 0.1, 15)
            local act = false
            if API.prompt then
                pcall(function() fireproximityprompt(pr) end); task.wait(0.2)
                if not pr.Parent or not pr.Enabled then act = true; tpb("prompt") end
            end
            if not act and pr.Parent and pr.Enabled then
                pcall(function() pr:InputHoldBegin() end)
                if hb and hf then hb.Visible=true; hf.Size=UDim2.new(0,0,1,0) end
                local st = tick()
                while tick() - st < hd + 0.4 do
                    if not pr.Parent or not pr.Enabled then act = true; break end
                    if hf then pcall(function() hf.Size = UDim2.new(math.min(1,(tick()-st)/hd),0,1,0) end) end
                    task.wait(0.025)
                end
                pcall(function() pr:InputHoldEnd() end)
                if hb then hb.Visible = false end
                task.wait(0.12)
                if act then tpb("hold"); break end
            end
        end
        if #ps > 0 then return true, "prompt" end
    end
    local cds = {}
    pcall(function()
        for _, d in ipairs(o:GetDescendants()) do if d:IsA("ClickDetector") and d.Enabled ~= false then table.insert(cds, d) end end
    end)
    if #cds > 0 and API.click then
        for _, c2 in ipairs(cds) do pcall(function() fireclickdetector(c2, 10) end); task.wait(0.08) end
        task.wait(0.25); tpb("click"); return true, "click"
    end
    if API.touch then
        local mc = LP.Character
        if mc then
            local mp = mc:FindFirstChild("HumanoidRootPart") or mc:FindFirstChildWhichIsA("BasePart")
            if mp then
                pcall(function() firetouchinterest(o, mp, 0) end); task.wait(0.04)
                pcall(function() firetouchinterest(o, mp, 1) end); task.wait(0.12)
                tpb("touch"); return true, "touch"
            end
        end
    end
    return false, "no-path"
end

local function steal(it, hb, hf)
    if not it or not it.obj or not it.obj.Parent then return false, "gone" end
    if not gR() then return false, "no-root" end
    if not S.Spawn then autoSP() end
    if not S.Spawn then return false, "no-sp" end
    sfx(SFX.tp); tp2(it.pos + Vector3.new(0,2,0)); task.wait(0.04)
    local ok, why = grabV(it.obj, hb, hf)
    task.wait(0.2)
    if ok then
        S.Tot = S.Tot + 1; S.Tkn = S.Tkn + 1
        if not S.Prog[it.key] then S.Prog[it.key] = true end
        if not S.Succ[it.k] then S.Succ[it.k] = {} end
        S.Succ[it.k][why] = (S.Succ[it.k][why] or 0) + 1
        return true, KIND[it.k] or KIND.prompt
    else
        S.Fail[it.key] = (S.Fail[it.key] or 0) + 1
        if S.Fail[it.key] >= 3 then S.Dead[it.key] = true end
        return false, why
    end
end

gui = Instance.new("ScreenGui")
gui.Name = GN; gui.ResetOnSpawn = false; gui.DisplayOrder = 100
gui.ZIndexBehavior = Enum.ZIndexBehavior.Global; gui.Parent = PG; gui.IgnoreGuiInset = true
_G.K548.g = gui

diagP = mk("Frame", {Size=UDim2.new(0, 280, 0, 90), Position=UDim2.new(1,-290,1,-100),
    BackgroundColor3=C.bgD, BackgroundTransparency=0.15, BorderSizePixel=0, ZIndex=165, Visible=true}, gui)
rnd(diagP, 6); stk(diagP, C.gr, 1.5, 0)
diagT = mk("TextLabel", {Size=UDim2.new(1,-10,1,-10), Position=UDim2.new(0,5,0,5), BackgroundTransparency=1,
    Text="", TextColor3=C.gr, Font=Enum.Font.Code, TextSize=9,
    TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top,
    TextWrapped=true, RichText=true, ZIndex=166}, diagP)

task.spawn(function()
    while true do
        task.wait(0.4)
        if not diagP or not diagP.Parent then break end
        if not S.dbg then pcall(function() diagP.Visible=false end); continue end
        pcall(function() diagP.Visible=true end)
        local spT = S.Spawn and ("%.0f,%.0f"):format(S.Spawn.X, S.Spawn.Z) or "NIL"
        local fl = ""
        if S.NC then fl=fl.."NC " end
        if S.Iv then fl=fl.."IV " end
        if S.FB then fl=fl.."FB " end
        if S.FC.on then fl=fl.."FC " end
        if S.Fl.on then fl=fl.."FL " end
        if S.PESP.on then fl=fl.."ESP " end
        if S.IESP.on then fl=fl.."IE " end
        if S.DS then fl=fl.."DS " end
        if S.Mon.on then fl=fl.."MN " end
        if S.LoS then fl=fl.."LoS " end
        if fl == "" then fl = "—" end
        local bk = S.St.bk
        local nc = 0; for _ in pairs(S.New) do nc = nc + 1 end
        pcall(function()
            diagT.Text = ('TP:%d ↩%d 📍%s 📋%d 🆕%d -%d 🗺️%d\n<font color="#facc15">%s</font>\n<font color="#22d3ee">🍎%d 🥚%d 🔘%d 👆%d 🛠%d 👋%d ✨%d</font>\n<font color="#a0a0b8">%.0fms %s</font>'):format(
                S.TPC, S.St.back, spT, #S.Items, nc, S.Gone, S.St.locs, fl,
                bk.fruit or 0, bk.egg or 0, bk.prompt or 0, bk.click or 0, bk.tool or 0, bk.touch or 0, bk.moving or 0,
                S.Pf.ms, S._ev ~= "" and S._ev or "—")
        end)
    end
end)

local hbF = mk("Frame", {Size=UDim2.new(0, 240, 0, 10), Position=UDim2.new(0.5,-120,1,-60),
    BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=160, Visible=false}, gui)
rnd(hbF, 5); stk(hbF, C.cy, 1.5, 0)
local hbFi = mk("Frame", {Size=UDim2.new(0,0,1,0), BackgroundColor3=C.cy, BorderSizePixel=0, ZIndex=161}, hbF)
rnd(hbFi, 5); gr(hbFi, C.cy, C.gr, 0)

local WW, WH = 420, 640
local CW, CH = 200, 36
local wx = S.wxs and S.wx or 50
local wy = S.wys and S.wy or 50
local win = mk("Frame", {Size=UDim2.new(0,WW,0,WH), Position=UDim2.new(0,wx,0,wy),
    BackgroundColor3=C.bg, BorderSizePixel=0, Active=true, ClipsDescendants=true, ZIndex=1}, gui)
rnd(win, 10); stk(win, C.br, 1, 0.2)

local header = mk("Frame", {Size=UDim2.new(1,0,0,44), BackgroundColor3=C.cd, BorderSizePixel=0, ZIndex=2}, win)
rnd(header, 10)
local accB = mk("Frame", {Size=UDim2.new(1,-4,0,2), Position=UDim2.new(0,2,0,0), BackgroundColor3=C.ac, BorderSizePixel=0, ZIndex=5}, header)
rnd(accB, 1); gr(accB, C.ac, C.cy, 0)

local logo = mk("Frame", {Size=UDim2.new(0,28,0,28), Position=UDim2.new(0,8,0,8), BackgroundColor3=C.ac, BorderSizePixel=0, ZIndex=3}, header)
rnd(logo, 7); gr(logo, C.ac, Color3.fromRGB(99,102,241), 135)
mk("TextLabel", {Size=UDim2.new(1,0,1,0), BackgroundTransparency=1, Text="K", TextColor3=Color3.new(1,1,1),
    Font=Enum.Font.GothamBlack, TextSize=16, ZIndex=4}, logo)

mk("TextLabel", {Size=UDim2.new(0,200,0,16), Position=UDim2.new(0,44,0,6), BackgroundTransparency=1,
    Text="KAISAR", TextColor3=C.t, Font=Enum.Font.GothamBlack, TextSize=14,
    TextXAlignment=Enum.TextXAlignment.Left, ZIndex=3}, header)

local vB = mk("TextLabel", {Size=UDim2.new(0,40,0,12), Position=UDim2.new(0,100,0,9), BackgroundColor3=C.ac,
    BorderSizePixel=0, Text="v54.8", TextColor3=Color3.new(1,1,1), Font=Enum.Font.GothamBold,
    TextSize=8, TextXAlignment=Enum.TextXAlignment.Center, ZIndex=4}, header)
rnd(vB, 3)

local liveS = mk("TextLabel", {Size=UDim2.new(1,-70,0,12), Position=UDim2.new(0,44,0,24), BackgroundTransparency=1,
    Text="Ready", TextColor3=C.cy, Font=Enum.Font.GothamSemibold, TextSize=9,
    TextXAlignment=Enum.TextXAlignment.Left, ZIndex=3}, header)

local setMin
local function mkHB(t, x, cb)
    local b = mk("TextButton", {Size=UDim2.new(0,22,0,22), Position=UDim2.new(1,x,0.5,-11),
        BackgroundColor3=C.cd2, BorderSizePixel=0, Text=t, TextColor3=C.t,
        Font=Enum.Font.GothamBold, TextSize=11, AutoButtonColor=false, Active=true, ZIndex=4}, header)
    rnd(b, 5); stk(b, C.br, 1)
    b.MouseButton1Click:Connect(function() pcall(cb) end)
    return b
end
local minB = mkHB("−", -52, function() setMin(not S.min) end)
local clsB = mkHB("✕", -26, function()
    if S.Mon.cA then pcall(function() S.Mon.cA:Disconnect() end) end
    if S.Mon.cR then pcall(function() S.Mon.cR:Disconnect() end) end
    if S.Mon.th then pcall(function() task.cancel(S.Mon.th) end) end
    gui:Destroy()
    for k, c in pairs(S.c) do pcall(function() c:Disconnect() end); S.c[k] = nil end
end)
clsB.BackgroundColor3 = C.rd

local pBg = mk("Frame", {Size=UDim2.new(1,-16,0,3), Position=UDim2.new(0,8,0,41), BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=3}, header)
rnd(pBg, 1.5)

local TCNT = 3
local tabBar = mk("Frame", {Size=UDim2.new(1,-16,0,26), Position=UDim2.new(0,8,0,48),
    BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=2}, win)
rnd(tabBar, 8); stk(tabBar, C.br, 1, 0.4); pd(tabBar, 3)
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, FillDirection=Enum.FillDirection.Horizontal,
    Padding=UDim.new(0,3), VerticalAlignment=Enum.VerticalAlignment.Center}, tabBar)

local tabF, tabB = {}, {}
local cHost = mk("Frame", {Size=UDim2.new(1,-12,1,-80), Position=UDim2.new(0,6,0,76),
    BackgroundTransparency=1, ZIndex=2}, win)

local function mkScroll()
    local sf = mk("ScrollingFrame", {Size=UDim2.new(1,0,1,0), BackgroundTransparency=1,
        BorderSizePixel=0, CanvasSize=UDim2.new(0,0,0,0), ScrollBarThickness=2,
        ScrollBarImageColor3=C.ac, ZIndex=2, Visible=false}, cHost)
    pcall(function() sf.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
    mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, Padding=UDim.new(0,4)}, sf)
    return sf
end

local closeLocDD, closeSortDD
local function swTab(name)
    S.tab = name
    for k, f in pairs(tabF) do f.Visible = (k == name) end
    for k, b in pairs(tabB) do
        pcall(function()
            if k == name then tw(b, TweenInfo.new(0.15), {BackgroundColor3=C.ac, TextColor3=Color3.new(1,1,1)})
            else tw(b, TweenInfo.new(0.15), {BackgroundColor3=C.cd2, TextColor3=C.t2}) end
        end)
    end
    if closeLocDD then pcall(closeLocDD) end
    if closeSortDD then pcall(closeSortDD) end
end
local function addTab(name, lbl, ic)
    local b = mk("TextButton", {Size=UDim2.new(1/TCNT,-2,1,0), BackgroundColor3=C.cd2, BorderSizePixel=0,
        Text=(ic or "").." "..lbl, TextColor3=C.t2, Font=Enum.Font.GothamBold, TextSize=9,
        AutoButtonColor=false, Active=true, ZIndex=3}, tabBar)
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
    S.min = v
    if v then
        tw(win, TweenInfo.new(0.2), {Size=UDim2.new(0,CW,0,CH)})
        cHost.Visible=false; tabBar.Visible=false; logo.Visible=false; vB.Visible=false; pBg.Visible=false
        minB.Text = "+"
        if closeLocDD then pcall(closeLocDD) end
        if closeSortDD then pcall(closeSortDD) end
    else
        tw(win, TweenInfo.new(0.2), {Size=UDim2.new(0,WW,0,WH)})
        cHost.Visible=true; tabBar.Visible=true; logo.Visible=true; vB.Visible=true; pBg.Visible=true
        minB.Text = "−"
    end
end

do
    local dg, ds, sp0 = false, nil, nil
    header.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dg=true; ds=i.Position; sp0=win.Position end end)
    U.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 and dg then
        dg=false; S.wx=win.Position.X.Offset; S.wy=win.Position.Y.Offset; S.wxs=true; S.wys=true
        if closeLocDD then pcall(closeLocDD) end
        if closeSortDD then pcall(closeSortDD) end
    end end)
    U.InputChanged:Connect(function(i) if dg and i.UserInputType == Enum.UserInputType.MouseMovement then
        local d = i.Position - ds
        win.Position = UDim2.new(sp0.X.Scale, sp0.X.Offset+d.X, sp0.Y.Scale, sp0.Y.Offset+d.Y)
    end end)
end

local function sec(par, txt, ic, ord, col)
    local f = mk("Frame", {Size=UDim2.new(1,0,0,22), BackgroundColor3=C.cd2, BorderSizePixel=0, LayoutOrder=ord or 0, ZIndex=3}, par)
    rnd(f, 6); stk(f, col or C.ac, 1, 0.4)
    local bar = mk("Frame", {Size=UDim2.new(0,3,0,12), Position=UDim2.new(0,7,0.5,-6), BackgroundColor3=col or C.ac, BorderSizePixel=0, ZIndex=4}, f)
    rnd(bar, 1.5); gr(bar, col or C.ac, C.cy, 90)
    mk("TextLabel", {Size=UDim2.new(1,-24,1,0), Position=UDim2.new(0,16,0,0), BackgroundTransparency=1,
        Text=(ic and ic.." " or "")..txt, TextColor3=C.t, Font=Enum.Font.GothamBlack, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left, ZIndex=4}, f)
end
local function tgl(par, lbl, init, cb, ord)
    local card = mk("Frame", {Size=UDim2.new(1,0,0,28), BackgroundColor3=C.cd, BorderSizePixel=0, LayoutOrder=ord or 0, ZIndex=3}, par)
    rnd(card, 6); stk(card, C.br, 1, 0.3)
    mk("TextLabel", {Size=UDim2.new(1,-56,1,0), Position=UDim2.new(0,10,0,0), BackgroundTransparency=1,
        Text=lbl, TextColor3=C.t, Font=Enum.Font.GothamSemibold, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left, ZIndex=4}, card)
    local trF = mk("Frame", {Size=UDim2.new(0,34,0,18), Position=UDim2.new(1,-42,0.5,-9), BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=4}, card)
    rnd(trF, 9); local trS = stk(trF, C.br2, 1, 0.4)
    local kn = mk("Frame", {Size=UDim2.new(0,12,0,12), Position=UDim2.new(0,3,0.5,-6), BackgroundColor3=C.dm, BorderSizePixel=0, ZIndex=5}, trF)
    rnd(kn, 6)
    local ck = mk("TextButton", {Size=UDim2.new(1,0,1,0), BackgroundTransparency=1, Text="", Active=true, ZIndex=6}, card)
    local st = {Value = init or false}
    local function rnd2()
        if st.Value then
            tw(trF, TweenInfo.new(0.15), {BackgroundColor3=C.gr})
            tw(kn, TweenInfo.new(0.15), {Position=UDim2.new(1,-15,0.5,-6), BackgroundColor3=Color3.new(1,1,1)})
            pcall(function() tw(trS, TweenInfo.new(0.15), {Color=C.gr}) end)
        else
            tw(trF, TweenInfo.new(0.15), {BackgroundColor3=C.bgD})
            tw(kn, TweenInfo.new(0.15), {Position=UDim2.new(0,3,0.5,-6), BackgroundColor3=C.dm})
            pcall(function() tw(trS, TweenInfo.new(0.15), {Color=C.br2}) end)
        end
    end
    st.Set = function(v, fire) st.Value=v and true or false; rnd2(); if fire~=false then pcall(cb, st.Value) end end
    rnd2(); ck.MouseButton1Click:Connect(function() st.Set(not st.Value) end)
    return st
end
local function sld(par, lbl, mn, mx, df, cb, ord, dec)
    dec = dec or 0
    local card = mk("Frame", {Size=UDim2.new(1,0,0,38), BackgroundColor3=C.cd, BorderSizePixel=0, LayoutOrder=ord or 0, ZIndex=3}, par)
    rnd(card, 6); stk(card, C.br, 1, 0.3)
    mk("TextLabel", {Size=UDim2.new(1,-70,0,12), Position=UDim2.new(0,10,0,2), BackgroundTransparency=1,
        Text=lbl, TextColor3=C.t2, Font=Enum.Font.GothamSemibold, TextSize=9,
        TextXAlignment=Enum.TextXAlignment.Left, ZIndex=4}, card)
    local vl = mk("TextLabel", {Size=UDim2.new(0,60,0,12), Position=UDim2.new(1,-70,0,2), BackgroundTransparency=1,
        Text="", TextColor3=C.cy, Font=Enum.Font.GothamBlack, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Right, ZIndex=4}, card)
    local trF = mk("Frame", {Size=UDim2.new(1,-20,0,5), Position=UDim2.new(0,10,0,22), BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=4}, card)
    rnd(trF, 2.5); stk(trF, C.br, 1, 0.6)
    local fl = mk("Frame", {Size=UDim2.new(0,0,1,0), BackgroundColor3=C.ac, BorderSizePixel=0, ZIndex=5}, trF)
    rnd(fl, 2.5); gr(fl, C.ac, C.cy, 0)
    local kn = mk("Frame", {Size=UDim2.new(0,11,0,11), Position=UDim2.new(0,-5.5,0.5,-5.5), BackgroundColor3=Color3.new(1,1,1), BorderSizePixel=0, ZIndex=6}, trF)
    rnd(kn, 5.5); stk(kn, C.ac, 1, 0)
    local db = mk("TextButton", {Size=UDim2.new(1,16,1,20), Position=UDim2.new(0,-8,0,-7), BackgroundTransparency=1, Text="", Active=true, ZIndex=7}, trF)
    local st = {Value = df}
    local function fmt(v) return dec==0 and tostring(math.floor(v)) or string.format("%."..dec.."f", v) end
    local function sx(x, fire)
        local p = math.clamp((x - trF.AbsolutePosition.X)/math.max(trF.AbsoluteSize.X,1), 0, 1)
        local v = mn + (mx-mn)*p
        st.Value = v; fl.Size = UDim2.new(p,0,1,0); kn.Position = UDim2.new(p,-5.5,0.5,-5.5)
        vl.Text = fmt(v); if fire~=false then pcall(cb, v) end
    end
    local function sv(v, fire)
        v = math.clamp(v or df, mn, mx)
        local p = (v-mn)/(mx-mn)
        st.Value = v; fl.Size = UDim2.new(p,0,1,0); kn.Position = UDim2.new(p,-5.5,0.5,-5.5)
        vl.Text = fmt(v); if fire~=false then pcall(cb, v) end
    end
    st.Set = sv; sv(df, false)
    local dg = false
    db.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dg=true; sx(i.Position.X) end end)
    U.InputChanged:Connect(function(i) if dg and i.UserInputType == Enum.UserInputType.MouseMovement then sx(i.Position.X) end end)
    U.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dg=false end end)
    return st
end
local function btn(par, lbl, col, cb, ord, h)
    local b = mk("TextButton", {Size=UDim2.new(1,0,0,h or 26), BackgroundColor3=C.cd2, BorderSizePixel=0,
        Text=lbl, TextColor3=C.t, Font=Enum.Font.GothamBlack, TextSize=10,
        AutoButtonColor=false, Active=true, LayoutOrder=ord or 0, ZIndex=3}, par)
    rnd(b, 6); stk(b, col or C.br, 1, 0.3)
    if col then
        b.BackgroundColor3=col; b.BackgroundTransparency=0.85; b.TextColor3=Color3.new(1,1,1)
        local g = mk("Frame", {Size=UDim2.new(1,0,1,0), BackgroundColor3=col, BackgroundTransparency=0.7, BorderSizePixel=0, ZIndex=2}, b)
        rnd(g, 6); gr(g, col, Color3.fromRGB(99,102,241), 0)
    end
    b.MouseButton1Click:Connect(function() pcall(cb) end)
    return b
end
local function bdg(par, txt, col, ord, h)
    local l = mk("TextLabel", {Size=UDim2.new(1,0,0,h or 18), BackgroundColor3=C.bgD, BorderSizePixel=0,
        Text=txt, TextColor3=col or C.cy, Font=Enum.Font.GothamBold, TextSize=9,
        TextXAlignment=Enum.TextXAlignment.Center, LayoutOrder=ord or 0, ZIndex=3}, par)
    rnd(l, 5); stk(l, col or C.cy, 1, 0.5); pd(l, 3)
    return l
end

local nH = mk("Frame", {Size=UDim2.new(0,200,0,60), Position=UDim2.new(1,-210,0,50), BackgroundTransparency=1, ZIndex=20}, gui)
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, Padding=UDim.new(0,4)}, nH)
local function ntfy(t, col)
    local c = mk("Frame", {Size=UDim2.new(1,0,0,24), Position=UDim2.new(1,220,0,0), BackgroundColor3=C.cd, BorderSizePixel=0, ZIndex=21}, nH)
    rnd(c, 5); stk(c, col or C.ac, 1, 0.2)
    local b = mk("Frame", {Size=UDim2.new(0,3,0,16), Position=UDim2.new(0,5,0.5,-8), BackgroundColor3=col or C.ac, BorderSizePixel=0, ZIndex=22}, c)
    rnd(b, 1.5)
    mk("TextLabel", {Size=UDim2.new(1,-18,1,0), Position=UDim2.new(0,14,0,0), BackgroundTransparency=1,
        Text=t, TextColor3=C.t, Font=Enum.Font.GothamSemibold, TextSize=9,
        TextXAlignment=Enum.TextXAlignment.Left, ZIndex=22}, c)
    tw(c, TweenInfo.new(0.2), {Position=UDim2.new(0,0,0,0)})
    task.delay(2.5, function()
        if c and c.Parent then tw(c, TweenInfo.new(0.2), {Position=UDim2.new(1,220,0,0), BackgroundTransparency=1}); task.wait(0.2); if c then c:Destroy() end end
    end)
end

local logL, logLines = nil, {}
local function logIt(t, col)
    table.insert(logLines, 1, {t=tostring(t), c=col or C.t2})
    if #logLines > 30 then table.remove(logLines) end
    if logL then pcall(function()
        local a = {}
        for i = 1, math.min(5, #logLines) do
            local l = logLines[i]; table.insert(a, ('<font color="#%s">%s</font>'):format(l.c:ToHex(), l.t))
        end
        logL.Text = table.concat(a, "\n")
    end) end
    print("["..PB.."] "..tostring(t))
end

local updSpawnB, rebuildLoc, updLocTrig, updList, doScan
local ord = 1

sec(tabFarm, "Spawn", "🏠", ord, C.ac); ord = ord + 1
local spB = bdg(tabFarm, "📍 spawn: not set", C.dm, ord); ord = ord + 1
updSpawnB = function()
    if S.Spawn then spB.Text = ("📍 %.0f,%.0f,%.0f"):format(S.Spawn.X, S.Spawn.Y, S.Spawn.Z); spB.TextColor3 = C.gr
    else spB.Text = "📍 not set"; spB.TextColor3 = C.dm end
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
    b.MouseButton1Click:Connect(function() pcall(cb) end)
    return b
end
mkSB("📍 Save", Color3.fromRGB(99,102,241), function() if remSP() then updSpawnB(); ntfy("Spawn saved", C.gr) end end)
mkSB("🎯 Find", C.ac, function() if autoSP() then updSpawnB(); ntfy("Found", C.gr) else ntfy("No spawn", C.gd) end end)
mkSB("↩ [L]", C.cy, function() if forceSP(false, false, "m") then ntfy("At spawn", C.cy) else ntfy("No spawn", C.gd) end end)

sec(tabFarm, "Scanner", "🔍", ord, C.n); ord = ord + 1

local scRow = mk("Frame", {Size=UDim2.new(1,0,0,28), BackgroundTransparency=1, LayoutOrder=ord, ZIndex=3}, tabFarm)
ord = ord + 1
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, FillDirection=Enum.FillDirection.Horizontal,
    Padding=UDim.new(0,4), VerticalAlignment=Enum.VerticalAlignment.Center}, scRow)

local scBtn = mk("TextButton", {Size=UDim2.new(0.55,-2,1,0), BackgroundColor3=C.ac, BorderSizePixel=0,
    Text="🔍 Scan [F3]", TextColor3=Color3.new(1,1,1), Font=Enum.Font.GothamBlack, TextSize=10,
    AutoButtonColor=false, Active=true, ZIndex=4}, scRow)
rnd(scBtn, 6); stk(scBtn, C.n, 1, 0.3)

local mnBtn = mk("TextButton", {Size=UDim2.new(0.45,-2,1,0), BackgroundColor3=C.cd2, BorderSizePixel=0,
    Text="👁 Mon: OFF", TextColor3=C.t2, Font=Enum.Font.GothamBlack, TextSize=10,
    AutoButtonColor=false, Active=true, ZIndex=4}, scRow)
rnd(mnBtn, 6); stk(mnBtn, C.br, 1, 0.3)

local refMonUI

local function mP(o, k)
    if S.Mon.filt == "all" then return true end
    if S.Mon.filt == "fruit" then return k == "fruit" end
    return PK[k] ~= nil
end
local function mEv(t, col)
    table.insert(S.Mon.ev, 1, {t=t, c=col or C.cy})
    if #S.Mon.ev > 20 then table.remove(S.Mon.ev) end
    if refMonUI then task.defer(refMonUI) end
end
local function mNew(o)
    if not S.Mon.on then return end
    if not o or not o.Parent or not pF(o) then return end
    local k, a = KOF(o); if not k or not mP(o, k) then return end
    local p = pos(o); if not p then return end
    local r = gR(); if not r then return end
    if (p - r.Position).Magnitude > S.Rng then return end
    local ky = o.Name.."_"..math.floor(p.X).."_"..math.floor(p.Y).."_"..math.floor(p.Z)
    for _, it in ipairs(S.Items) do if it.key == ky then return end end
    local lc = LOF(o); local m = mt(o)
    local it2 = {obj=o, pos=p, dist=(p-r.Position).Magnitude, name=o.Name, key=ky, k=k, act=a,
        loc=lc, m=m, hp=o:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil, nw=true, blk=false, cont=false}
    it2.pr = PRI(it2)
    table.insert(S.Items, it2); S.New[ky] = true
    if S.St.bk[k] then S.St.bk[k] = S.St.bk[k] + 1 end
    S.Mon.ad = S.Mon.ad + 1
    mEv("+ "..it2.name.." ("..k..")", C.gr)
    if updList then task.defer(updList) end
    if S.IESP.on and refIESP then task.defer(refIESP) end
end
local function mRem(o)
    if not S.Mon.on or not o then return end
    for i = #S.Items, 1, -1 do
        if S.Items[i].obj == o then
            local rm = table.remove(S.Items, i)
            S.Mon.rm = S.Mon.rm + 1
            mEv("- "..rm.name, C.rd)
            if updList then task.defer(updList) end
            return
        end
    end
end
local function startMon()
    if S.Mon.on then return end
    S.Mon.on = true
    local _c = {}
    local c1 = W.DescendantAdded:Connect(function(o) task.defer(function() pcall(mNew, o) end) end)
    table.insert(_c, c1); S.Mon.cA = c1
    local c2 = W.DescendantRemoving:Connect(function(o) task.defer(function() pcall(mRem, o) end) end)
    table.insert(_c, c2); S.Mon.cR = c2
    _G.K548.mc = _c
    S.Mon.th = task.spawn(function()
        while S.Mon.on do
            task.wait(math.max(1, S.Mon.int))
            if not S.Mon.on then break end
            S.Mon.sc = S.Mon.sc + 1
            pcall(function()
                local ok, ds = pcall(function() return W:GetDescendants() end)
                if not ok or not ds then return end
                local seen = {}
                for _, it in ipairs(S.Items) do if it.obj then seen[it.obj] = true end end
                for _, o in ipairs(ds) do if not seen[o] and o.Parent then mNew(o) end end
            end)
            if refMonUI then task.defer(refMonUI) end
        end
    end)
    _G.K548.mt = S.Mon.th
end
local function stopMon()
    S.Mon.on = false
    if S.Mon.cA then pcall(function() S.Mon.cA:Disconnect() end); S.Mon.cA = nil end
    if S.Mon.cR then pcall(function() S.Mon.cR:Disconnect() end); S.Mon.cR = nil end
    if S.Mon.th then pcall(function() task.cancel(S.Mon.th) end); S.Mon.th = nil end
    _G.K548.mt = nil; _G.K548.mc = nil
end

mnBtn.MouseButton1Click:Connect(function() pcall(function()
    if S.Mon.on then
        stopMon(); mnBtn.Text="👁 Mon: OFF"; mnBtn.BackgroundColor3=C.cd2; mnBtn.TextColor3=C.t2
        logIt("Monitor OFF", C.gd)
    else
        startMon(); mnBtn.Text="👁 Mon: ON"; mnBtn.BackgroundColor3=C.gr; mnBtn.TextColor3=Color3.new(1,1,1)
        logIt("Monitor ON", C.gr)
    end
    if refMonUI then task.defer(refMonUI) end
end) end)
if S.Mon.on then mnBtn.Text="👁 Mon: ON"; mnBtn.BackgroundColor3=C.gr; mnBtn.TextColor3=Color3.new(1,1,1) end

local fRow = mk("Frame", {Size=UDim2.new(1,0,0,22), BackgroundTransparency=1, LayoutOrder=ord, ZIndex=3}, tabFarm)
ord = ord + 1
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, FillDirection=Enum.FillDirection.Horizontal,
    Padding=UDim.new(0,3), VerticalAlignment=Enum.VerticalAlignment.Center}, fRow)
local fChips = {}
local function mkFC(key, lbl, col, w)
    local b = mk("TextButton", {Size=UDim2.new(0, w or 38, 1, 0), BackgroundColor3=C.cd2, BorderSizePixel=0,
        Text=lbl, TextColor3=C.t2, Font=Enum.Font.GothamBold, TextSize=9,
        AutoButtonColor=false, Active=true, ZIndex=4}, fRow)
    rnd(b, 5); stk(b, col, 1, 0.4)
    b.MouseButton1Click:Connect(function()
        S.Filt = key
        for k, c in pairs(fChips) do pcall(function()
            if k == key then c.BackgroundColor3=col; c.TextColor3=Color3.new(1,1,1)
            else c.BackgroundColor3=C.cd2; c.TextColor3=C.t2 end
        end) end
        if updList then updList() end
    end)
    fChips[key] = b
    if key == S.Filt then b.BackgroundColor3=col; b.TextColor3=Color3.new(1,1,1) end
    return b
end
mkFC("all", "All", C.ac, 34)
mkFC("untaken", "Open", C.cy, 40)
mkFC("fruit", "🍎", C.gd, 34)
mkFC("egg", "🥚", C.gd, 34)
mkFC("prompt", "🔘", C.cy, 34)
mkFC("click", "👆", C.n, 34)
mkFC("tool", "🛠", C.gr, 34)
mkFC("touch", "👋", C.or, 34)
mkFC("moving", "✨", C.pk, 34)
mkFC("new", "🆕", C.gr, 34)

local fRow2 = mk("Frame", {Size=UDim2.new(1,0,0,22), BackgroundTransparency=1, LayoutOrder=ord, ZIndex=3}, tabFarm)
ord = ord + 1
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, FillDirection=Enum.FillDirection.Horizontal,
    Padding=UDim.new(0,3), VerticalAlignment=Enum.VerticalAlignment.Center}, fRow2)
local fEx = {}
local function mkFEx(key, lbl, col, w)
    local b = mk("TextButton", {Size=UDim2.new(0, w or 58, 1, 0), BackgroundColor3=C.cd2, BorderSizePixel=0,
        Text=lbl, TextColor3=C.t2, Font=Enum.Font.GothamBold, TextSize=9,
        AutoButtonColor=false, Active=true, ZIndex=4}, fRow2)
    rnd(b, 5); stk(b, col, 1, 0.4)
    local act = false
    b.MouseButton1Click:Connect(function()
        act = not act
        pcall(function()
            if key == "Deep" then S.DS = act
            elseif key == "LoS" then S.LoS = act
            elseif key == "Anch" then S.F.OnlyAnch = act end
            if act then b.BackgroundColor3=col; b.TextColor3=Color3.new(1,1,1)
            else b.BackgroundColor3=C.cd2; b.TextColor3=C.t2 end
        end)
    end)
    fEx[key] = {btn=b, set=function(v) act = v; if v then b.BackgroundColor3=col; b.TextColor3=Color3.new(1,1,1)
        else b.BackgroundColor3=C.cd2; b.TextColor3=C.t2 end end}
    return b
end
mkFEx("Deep", "🔽 Deep", C.n, 54)
mkFEx("LoS", "🎯 LoS", C.cy, 48)
mkFEx("Anch", "⚓ Anch", C.gd, 48)
if S.DS then fEx.Deep.set(true) end
if S.LoS then fEx.LoS.set(true) end
if S.F.OnlyAnch then fEx.Anch.set(true) end

tgl(tabFarm, "🎯 ESP items", S.IESP.on, function(on)
    if on then sIESP() else stIESP() end
    logIt(on and "ESP ON" or "ESP OFF", on and C.gr or C.gd)
end, ord); ord = ord + 1

sec(tabFarm, "Adv", "⚙", ord, C.dm); ord = ord + 1
sld(tabFarm, "Radius", 5000, 1e9, S.Rng, function(v) S.Rng = math.floor(v) end, ord); ord = ord + 1
sld(tabFarm, "MaxSize", 0, 200, S.F.MaxSize, function(v) S.F.MaxSize = math.floor(v) end, ord); ord = ord + 1
sld(tabFarm, "MaxTrans", 0.1, 1, S.F.MaxTrans, function(v) S.F.MaxTrans = v end, ord, 2); ord = ord + 1
tgl(tabFarm, "Show diag", S.dbg, function(on) S.dbg = on end, ord); ord = ord + 1

sec(tabFarm, "Search & Sort", "📋", ord, C.gd); ord = ord + 1

local sBox = mk("TextBox", {Size=UDim2.new(1,0,0,24), BackgroundColor3=C.bgD, BorderSizePixel=0,
    Text="", PlaceholderText="🔎 search...", PlaceholderColor3=C.dm,
    TextColor3=C.t, Font=Enum.Font.GothamMedium, TextSize=10, ClearTextOnFocus=false,
    LayoutOrder=ord, ZIndex=3}, tabFarm)
rnd(sBox, 6); stk(sBox, C.br, 1, 0.5); pd(sBox, 5)
ord = ord + 1
sBox:GetPropertyChangedSignal("Text"):Connect(function() S.Q = sBox.Text; if updList then updList() end end)
sBox.FocusLost:Connect(function() S.Q = sBox.Text; if updList then updList() end end)

local ddRow = mk("Frame", {Size=UDim2.new(1,0,0,26), BackgroundTransparency=1, LayoutOrder=ord, ZIndex=3}, tabFarm)
ord = ord + 1
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, FillDirection=Enum.FillDirection.Horizontal,
    Padding=UDim.new(0,3), VerticalAlignment=Enum.VerticalAlignment.Center}, ddRow)

local locTrig = mk("TextButton", {Size=UDim2.new(0.65,-2,1,0), BackgroundColor3=C.cd, BorderSizePixel=0,
    Text="🗺️ All ▾", TextColor3=C.cy, Font=Enum.Font.GothamBold, TextSize=10,
    TextXAlignment=Enum.TextXAlignment.Left, AutoButtonColor=false, Active=true, ZIndex=3}, ddRow)
rnd(locTrig, 6); stk(locTrig, C.cy, 1, 0.5); pd(locTrig, 6)

local srtTrig = mk("TextButton", {Size=UDim2.new(0.35,-2,1,0), BackgroundColor3=C.cd, BorderSizePixel=0,
    Text="🔥 Prio ▾", TextColor3=C.gd, Font=Enum.Font.GothamBold, TextSize=10,
    TextXAlignment=Enum.TextXAlignment.Left, AutoButtonColor=false, Active=true, ZIndex=3}, ddRow)
rnd(srtTrig, 6); stk(srtTrig, C.gd, 1, 0.5); pd(srtTrig, 6)

local ddOv = mk("TextButton", {Size=UDim2.new(1,0,1,0), Position=UDim2.new(0,0,0,0),
    BackgroundTransparency=1, Text="", Active=true, ZIndex=249, Visible=false}, gui)

local locDD = mk("Frame", {Size=UDim2.new(0,240,0,260), BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=250, Visible=false}, gui)
rnd(locDD, 8); stk(locDD, C.cy, 1.5, 0)
local locSr = mk("TextBox", {Size=UDim2.new(1,-12,0,22), Position=UDim2.new(0,6,0,6),
    BackgroundColor3=C.cd, BorderSizePixel=0, Text="", PlaceholderText="search...",
    PlaceholderColor3=C.dm, TextColor3=C.t, Font=Enum.Font.GothamMedium, TextSize=10,
    ClearTextOnFocus=false, ZIndex=251}, locDD)
rnd(locSr, 6); stk(locSr, C.br, 1, 0.5); pd(locSr, 5)
local locLs = mk("ScrollingFrame", {Size=UDim2.new(1,-12,1,-34), Position=UDim2.new(0,6,0,30),
    BackgroundColor3=C.bgD, BorderSizePixel=0, CanvasSize=UDim2.new(0,0,0,0),
    ScrollBarThickness=2, ScrollBarImageColor3=C.cy, ZIndex=251}, locDD)
rnd(locLs, 4)
pcall(function() locLs.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, Padding=UDim.new(0,3)}, locLs)

local srtDD = mk("Frame", {Size=UDim2.new(0,180,0,220), BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=250, Visible=false}, gui)
rnd(srtDD, 8); stk(srtDD, C.gd, 1.5, 0)
local srtLs = mk("ScrollingFrame", {Size=UDim2.new(1,-12,1,-12), Position=UDim2.new(0,6,0,6),
    BackgroundColor3=C.bgD, BorderSizePixel=0, CanvasSize=UDim2.new(0,0,0,0),
    ScrollBarThickness=2, ScrollBarImageColor3=C.gd, ZIndex=251}, srtDD)
rnd(srtLs, 4)
pcall(function() srtLs.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, Padding=UDim.new(0,3)}, srtLs)

local locChips = {}
closeLocDD = function()
    if locDD then locDD.Visible = false end
    if ddOv and not (srtDD and srtDD.Visible) then ddOv.Visible = false end
end
closeSortDD = function()
    if srtDD then srtDD.Visible = false end
    if ddOv and not (locDD and locDD.Visible) then ddOv.Visible = false end
end
ddOv.MouseButton1Click:Connect(function() pcall(closeLocDD); pcall(closeSortDD) end)

updLocTrig = function()
    local t
    if S.Loc == "all" then t = ("🗺️ All (%d) ▾"):format(#S.Items)
    elseif S.Loc == "untaken" then
        local c = 0; for _, it in ipairs(S.Items) do if S.Prog[it.key] ~= true then c = c + 1 end end
        t = ("🗺️ Open (%d) ▾"):format(c)
    else
        local c = 0; for _, it in ipairs(S.Items) do if (it.loc or "?") == S.Loc then c = c + 1 end end
        t = ("🗺️ %s (%d) ▾"):format(S.Loc, c)
    end
    if locTrig then locTrig.Text = t end
end

local SL = {priority="🔥 Prio", dist_asc="↑ Dist", dist_desc="↓ Dist", name_asc="A→Z",
    name_desc="Z→A", loc_asc="🗺️A→Z", loc_desc="🗺️Z→A", taken_first="✓T", taken_last="✗T"}
local updSortTrig = function() if srtTrig then srtTrig.Text = (SL[S.Sort] or S.Sort) .. " ▾" end end

local function selLoc(k)
    S.Loc = k; updLocTrig(); if updList then updList() end; pcall(closeLocDD)
end
local function mkLocRow(k, lbl, cnt, col)
    local b = mk("TextButton", {Size=UDim2.new(1,0,0,24), BackgroundColor3=C.cd2, BorderSizePixel=0,
        Text="", AutoButtonColor=false, Active=true, ZIndex=252}, locLs)
    rnd(b, 5); stk(b, C.br, 1, 0.4)
    local nl = mk("TextLabel", {Size=UDim2.new(1,-40,1,0), Position=UDim2.new(0,8,0,0), BackgroundTransparency=1,
        Text=lbl, TextColor3=col or C.t, Font=Enum.Font.GothamBold, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd, ZIndex=253}, b)
    local cl = mk("TextLabel", {Size=UDim2.new(0,32,1,0), Position=UDim2.new(1,-36,0,0), BackgroundTransparency=1,
        Text="("..tostring(cnt or 0)..")", TextColor3=C.dm, Font=Enum.Font.GothamBold, TextSize=9,
        TextXAlignment=Enum.TextXAlignment.Right, ZIndex=253}, b)
    if k == S.Loc then b.BackgroundColor3=C.cy; nl.TextColor3=Color3.new(0,0,0); cl.TextColor3=Color3.new(0,0,0) end
    b.MouseButton1Click:Connect(function() pcall(function() selLoc(k) end) end)
    locChips[k] = b
    return b
end

rebuildLoc = function()
    for _, c in ipairs(locLs:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    locChips = {}
    local cnts = {}
    for _, it in ipairs(S.Items) do
        local l = it.loc or "?"; cnts[l] = (cnts[l] or 0) + 1
    end
    local sq = low(locSr.Text or "")
    local function m(label) if sq == "" then return true end; return string.find(low(label), sq, 1, true) ~= nil end
    if m("all") then mkLocRow("all", "All", #S.Items, C.ac) end
    if m("open") then
        local u = 0; for _, it in ipairs(S.Items) do if S.Prog[it.key] ~= true then u = u + 1 end end
        mkLocRow("untaken", "Open", u, C.cy)
    end
    local ll = {}
    for loc, c in pairs(cnts) do if m(loc) then table.insert(ll, {l=loc, c=c}) end end
    table.sort(ll, function(a, b) if a.c ~= b.c then return a.c > b.c end; return low(a.l) < low(b.l) end)
    if #ll == 0 then
        mk("TextLabel", {Size=UDim2.new(1,-12,0,24), BackgroundTransparency=1,
            Text=sq == "" and "No locations" or "No matches", TextColor3=C.dm,
            Font=Enum.Font.GothamMedium, TextSize=10, ZIndex=252}, locLs)
    else
        for _, x in ipairs(ll) do mkLocRow(x.l, x.l, x.c, C.t) end
    end
    if S.Loc ~= "all" and S.Loc ~= "untaken" and not cnts[S.Loc] then S.Loc = "all"; updLocTrig() end
end
locSr:GetPropertyChangedSignal("Text"):Connect(function() if rebuildLoc then pcall(rebuildLoc) end end)

local function openLoc()
    if not locDD or not locTrig then return end
    local ap, asz = locTrig.AbsolutePosition, locTrig.AbsoluteSize
    local pw, ph = 240, 260
    local vs = W.CurrentCamera and W.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
    local x, y = ap.X, ap.Y + asz.Y + 4
    if x + pw > vs.X then x = vs.X - pw - 6 end; if x < 6 then x = 6 end
    if y + ph > vs.Y then y = ap.Y - ph - 4 end; if y < 6 then y = 6 end
    locDD.Position = UDim2.new(0, x, 0, y)
    locSr.Text = ""
    rebuildLoc()
    locDD.Visible = true; ddOv.Visible = true
    pcall(closeSortDD)
end
locTrig.MouseButton1Click:Connect(function() if locDD.Visible then pcall(closeLocDD) else pcall(openLoc) end end)

local SORT_OPTS = {
    {k="priority", l="🔥 Priority"}, {k="dist_asc", l="↑ Distance"},
    {k="dist_desc", l="↓ Distance"}, {k="name_asc", l="A→Z"}, {k="name_desc", l="Z→A"},
    {k="loc_asc", l="🗺️ A→Z"}, {k="loc_desc", l="🗺️ Z→A"},
    {k="taken_first", l="✓ Taken"}, {k="taken_last", l="✗ Untaken"},
}
local function buildSrt()
    for _, c in ipairs(srtLs:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    for _, opt in ipairs(SORT_OPTS) do
        local b = mk("TextButton", {Size=UDim2.new(1,0,0,22), BackgroundColor3=C.cd2, BorderSizePixel=0,
            Text=opt.l, TextColor3=C.t, Font=Enum.Font.GothamBold, TextSize=10,
            AutoButtonColor=false, TextXAlignment=Enum.TextXAlignment.Left, Active=true, ZIndex=252}, srtLs)
        rnd(b, 5); stk(b, C.br, 1, 0.3); pd(b, 6)
        if opt.k == S.Sort then b.BackgroundColor3=C.gd; b.TextColor3=Color3.new(0,0,0) end
        b.MouseButton1Click:Connect(function() pcall(function()
            S.Sort = opt.k; updSortTrig()
            if updList then updList() end; closeSortDD()
        end) end)
    end
end
local function openSrt()
    if not srtDD or not srtTrig then return end
    local ap, asz = srtTrig.AbsolutePosition, srtTrig.AbsoluteSize
    local pw, ph = 180, 220
    local vs = W.CurrentCamera and W.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
    local x, y = ap.X, ap.Y + asz.Y + 4
    if x + pw > vs.X then x = vs.X - pw - 6 end; if x < 6 then x = 6 end
    if y + ph > vs.Y then y = ap.Y - ph - 4 end; if y < 6 then y = 6 end
    srtDD.Position = UDim2.new(0, x, 0, y)
    buildSrt()
    srtDD.Visible = true; ddOv.Visible = true
    pcall(closeLocDD)
end
srtTrig.MouseButton1Click:Connect(function() if srtDD.Visible then pcall(closeSortDD) else pcall(openSrt) end end)
updSortTrig()

local lScroll = mk("ScrollingFrame", {Size=UDim2.new(1,0,0,220), BackgroundColor3=C.bgD, BorderSizePixel=0,
    CanvasSize=UDim2.new(0,0,0,0), ScrollBarThickness=2, ScrollBarImageColor3=C.ac,
    LayoutOrder=ord, ZIndex=3}, tabFarm)
rnd(lScroll, 6); stk(lScroll, C.br, 1, 0.5); pd(lScroll, 4)
pcall(function() lScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, Padding=UDim.new(0,2)}, lScroll)
ord = ord + 1

local function mQ(it, q)
    if not q or q == "" then return true end
    local h = low(it.name or "")
    if it.act and type(it.act) == "string" then h = h .. " " .. low(it.act) end
    if it.k then h = h .. " " .. low(it.k) end
    if it.loc then h = h .. " " .. low(it.loc) end
    if it.m and it.m.fi then h = h .. " " .. low(it.m.fi) end
    if S.Prog[it.key] then h = h .. " taken grabbed" else h = h .. " untaken available" end
    if it.nw then h = h .. " new" end
    if it.cont then h = h .. " contested" end
    if it.blk then h = h .. " blocked" end
    for tk in string.gmatch(q, "%S+") do if string.find(h, tk, 1, true) == nil then return false end end
    return true
end

local SORT_F = {
    priority = function(a, b) return (a.pr or 0) > (b.pr or 0) end,
    dist_desc = function(a, b) return a.dist > b.dist end,
    dist_asc = function(a, b) return a.dist < b.dist end,
    name_asc = function(a, b) return low(a.name) < low(b.name) end,
    name_desc = function(a, b) return low(a.name) > low(b.name) end,
    loc_asc = function(a, b) local la, lb = low(a.loc or ""), low(b.loc or "")
        if la ~= lb then return la < lb end; return a.dist < b.dist end,
    loc_desc = function(a, b) local la, lb = low(a.loc or ""), low(b.loc or "")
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
    local q = low(S.Q or "")
    local flt = S.Filt or "all"; local lf = S.Loc or "all"
    local vis = {}
    for _, it in ipairs(S.Items) do
        local okQ = mQ(it, q)
        local okF = flt == "all" or (flt == "untaken" and S.Prog[it.key] ~= true) or
            (flt == "new" and it.nw) or it.k == flt
        local okL = lf == "all" or (lf == "untaken" and S.Prog[it.key] ~= true) or (it.loc or "?") == lf
        if okQ and okF and okL then table.insert(vis, it) end
    end
    local cmp = SORT_F[S.Sort] or SORT_F.priority
    table.sort(vis, cmp)

    if #vis == 0 then
        local e = mk("Frame", {Size=UDim2.new(1,0,0,34), BackgroundColor3=C.cd2, BorderSizePixel=0, ZIndex=4}, lScroll)
        rnd(e, 5)
        mk("TextLabel", {Size=UDim2.new(1,-12,1,0), Position=UDim2.new(0,8,0,0), BackgroundTransparency=1,
            Text=#S.Items == 0 and "📭 Empty — Scan [F3]" or "Nothing", TextColor3=C.dm,
            Font=Enum.Font.GothamMedium, TextSize=10, TextXAlignment=Enum.TextXAlignment.Center, ZIndex=5}, e)
        return
    end
    for i, it in ipairs(vis) do
        local tk = S.Prog[it.key] == true
        local dd = S.Dead[it.key] == true
        local ki = KIND[it.k] or KIND.prompt
        local row = mk("Frame", {Size=UDim2.new(1,0,0,28), BackgroundColor3=C.cd2, BorderSizePixel=0, ZIndex=4}, lScroll)
        rnd(row, 5); stk(row, tk and C.gr or (it.cont and C.rd or C.br), 1, 0.5)

        local pp = math.clamp((it.pr or 0)/40 + 0.5, 0, 1)
        local bb = mk("Frame", {Size=UDim2.new(0,3,1,-4), Position=UDim2.new(0,1,0,2), BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=5}, row)
        rnd(bb, 1.5)
        local bf = mk("Frame", {Size=UDim2.new(1,0,pp,0), Position=UDim2.new(0,0,1-pp,0),
            BackgroundColor3=(it.pr or 0) > 10 and C.gr or ((it.pr or 0) > 0 and C.gd or C.dm), BorderSizePixel=0, ZIndex=6}, bb)
        rnd(bf, 1.5)

        local ib = mk("Frame", {Size=UDim2.new(0,20,0,20), Position=UDim2.new(0,8,0.5,-10),
            BackgroundColor3=ki.c, BackgroundTransparency=0.75, BorderSizePixel=0, ZIndex=5}, row)
        rnd(ib, 5)
        mk("TextLabel", {Size=UDim2.new(1,0,1,0), BackgroundTransparency=1, Text=ki.i, TextColor3=Color3.new(1,1,1),
            Font=Enum.Font.GothamBlack, TextSize=11, TextXAlignment=Enum.TextXAlignment.Center, ZIndex=6}, ib)

        local nx = 32
        if it.nw then
            local nb = mk("Frame", {Size=UDim2.new(0,26,0,10), Position=UDim2.new(0,32,0,3),
                BackgroundColor3=C.gr, BorderSizePixel=0, ZIndex=5}, row)
            rnd(nb, 2)
            mk("TextLabel", {Size=UDim2.new(1,0,1,0), BackgroundTransparency=1, Text="NEW",
                TextColor3=Color3.new(0,0,0), Font=Enum.Font.GothamBlack, TextSize=6,
                TextXAlignment=Enum.TextXAlignment.Center, ZIndex=6}, nb)
            nx = 62
        end

        mk("TextLabel", {Size=UDim2.new(1,-nx-170,0,12), Position=UDim2.new(0,nx,0,1), BackgroundTransparency=1,
            Text=it.name, TextColor3=tk and C.gr or (dd and C.dm or C.t),
            Font=Enum.Font.GothamBold, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left,
            TextTruncate=Enum.TextTruncate.AtEnd, ZIndex=5}, row)

        local sub = {"🗺️ "..(it.loc or "?")}
        table.insert(sub, it.k)
        if it.act and it.act ~= "" then table.insert(sub, it.act) end
        if it.cont then table.insert(sub, "⚔") end
        if it.blk then table.insert(sub, "🧱") end
        mk("TextLabel", {Size=UDim2.new(1,-nx-170,0,10), Position=UDim2.new(0,nx,0,14), BackgroundTransparency=1,
            Text=table.concat(sub, " · "),
            TextColor3=it.cont and C.or or (it.blk and C.dm or ki.c),
            Font=Enum.Font.GothamMedium, TextSize=8, TextXAlignment=Enum.TextXAlignment.Left,
            TextTruncate=Enum.TextTruncate.AtEnd, ZIndex=5}, row)

        mk("TextLabel", {Size=UDim2.new(0,22,0,12), Position=UDim2.new(1,-164,0,2), BackgroundTransparency=1,
            Text="p"..(it.pr or 0), TextColor3=(it.pr or 0) > 10 and C.gr or ((it.pr or 0) > 0 and C.gd or C.dm),
            Font=Enum.Font.GothamBold, TextSize=8, TextXAlignment=Enum.TextXAlignment.Right, ZIndex=5}, row)

        mk("TextLabel", {Size=UDim2.new(0,44,0,12), Position=UDim2.new(1,-164,0,14), BackgroundTransparency=1,
            Text=fd(it.dist), TextColor3=it.dist >= 1000 and C.gd or C.cy,
            Font=Enum.Font.GothamBold, TextSize=9, TextXAlignment=Enum.TextXAlignment.Right, ZIndex=5}, row)

        local tpBtn = mk("TextButton", {Size=UDim2.new(0,26,0,20), Position=UDim2.new(1,-116,0.5,-10),
            BackgroundColor3=C.cy, BackgroundTransparency=0.85, BorderSizePixel=0, Text="📡",
            TextColor3=Color3.new(1,1,1), Font=Enum.Font.GothamBold, TextSize=10,
            AutoButtonColor=false, Active=true, ZIndex=5}, row)
        rnd(tpBtn, 4); stk(tpBtn, C.cy, 1, 0.3)
        tpBtn.MouseButton1Click:Connect(function()
            if not it.obj or not it.obj.Parent then ntfy("gone", C.gd); return end
            task.spawn(function()
                sfx(SFX.tp)
                if tp2(it.pos + Vector3.new(0,2,0)) then logIt("📡 TP → "..it.name, C.cy) end
            end)
        end)

        local gBtn = mk("TextButton", {Size=UDim2.new(0,46,0,20), Position=UDim2.new(1,-86,0.5,-10),
            BackgroundColor3=C.ac, BorderSizePixel=0, Text="Grab", TextColor3=Color3.new(1,1,1),
            Font=Enum.Font.GothamBlack, TextSize=9, AutoButtonColor=false, Active=true, ZIndex=5}, row)
        rnd(gBtn, 4)
        gBtn.MouseButton1Click:Connect(function()
            if not it.obj or not it.obj.Parent then ntfy("taken", C.gd); return end
            task.spawn(function()
                if not S.Spawn then autoSP() end
                if not S.Spawn then ntfy("no spawn", C.gd); return end
                local okG, info = steal(it, hbF, hbFi)
                if okG then logIt(("✓ %s → %s"):format(info.i, it.name), C.gr); ntfy(("✓ %s"):format(it.name), C.gr)
                else logIt(("✗ %s (%s)"):format(it.name, tostring(info)), C.rd) end
                if updList then updList() end
                if S.IESP.on then refIESP() end
            end)
        end)
    end
end

sec(tabFarm, "Log", "📜", ord, C.cy); ord = ord + 1
logL = mk("TextLabel", {Size=UDim2.new(1,0,0,50), BackgroundColor3=C.bgD, BorderSizePixel=0,
    Text="idle", TextColor3=C.t, Font=Enum.Font.Code, TextSize=9,
    TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top,
    TextWrapped=true, RichText=true, LayoutOrder=ord, ZIndex=3}, tabFarm)
rnd(logL, 6); stk(logL, C.br, 1, 0.5); pd(logL, 5)

local qOrd = 1
sec(tabQuick, "Hidden Monitor", "👁", qOrd, C.cy); qOrd = qOrd + 1
local mStatB = bdg(tabQuick, "Monitor: OFF", C.dm, qOrd, 20); qOrd = qOrd + 1

tgl(tabQuick, "Background monitor", S.Mon.on, function(on)
    if on then startMon(); logIt("Monitor ON", C.gr)
    else stopMon(); logIt("Monitor OFF", C.gd) end
    if mnBtn then
        if on then mnBtn.Text="👁 Mon: ON"; mnBtn.BackgroundColor3=C.gr; mnBtn.TextColor3=Color3.new(1,1,1)
        else mnBtn.Text="👁 Mon: OFF"; mnBtn.BackgroundColor3=C.cd2; mnBtn.TextColor3=C.t2 end
    end
end, qOrd); qOrd = qOrd + 1

sld(tabQuick, "Interval", 1, 30, S.Mon.int, function(v) S.Mon.int = math.floor(v) end, qOrd); qOrd = qOrd + 1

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
    if k == S.Mon.filt then b.BackgroundColor3=c; b.TextColor3=Color3.new(1,1,1) end
    b.MouseButton1Click:Connect(function()
        S.Mon.filt = k
        for kk, ch in pairs(mfChips) do pcall(function()
            if kk == k then ch.BackgroundColor3=c; ch.TextColor3=Color3.new(1,1,1)
            else ch.BackgroundColor3=C.cd2; ch.TextColor3=C.t2 end
        end) end
    end)
    mfChips[k] = b
    return b
end
mkMF("pickable", "Pick", C.gr); mkMF("fruit", "🍎", C.gd); mkMF("all", "All", C.cy)

local mStat = mk("TextLabel", {Size=UDim2.new(1,0,0,26), BackgroundColor3=C.bgD, BorderSizePixel=0,
    Text="Scans: 0 · Add: 0 · Rem: 0", TextColor3=C.t, Font=Enum.Font.Code, TextSize=9,
    TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top,
    TextWrapped=true, RichText=true, LayoutOrder=qOrd, ZIndex=3}, tabQuick)
rnd(mStat, 5); stk(mStat, C.cy, 1, 0.5); pd(mStat, 5); qOrd = qOrd + 1

local mEvL = mk("TextLabel", {Size=UDim2.new(1,0,0,60), BackgroundColor3=C.bgD, BorderSizePixel=0,
    Text="events...", TextColor3=C.t, Font=Enum.Font.Code, TextSize=9,
    TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top,
    TextWrapped=true, RichText=true, LayoutOrder=qOrd, ZIndex=3}, tabQuick)
rnd(mEvL, 5); stk(mEvL, C.br, 1, 0.5); pd(mEvL, 5); qOrd = qOrd + 1

refMonUI = function()
    pcall(function()
        if mStatB then
            if S.Mon.on then mStatB.Text="👁 ON"; mStatB.TextColor3=C.gr
            else mStatB.Text="👁 OFF"; mStatB.TextColor3=C.dm end
        end
        if mStat then mStat.Text = ("Sc: %d · +%d · -%d · %s/%ds"):format(
            S.Mon.sc, S.Mon.ad, S.Mon.rm, S.Mon.filt, S.Mon.int) end
        if mEvL then
            if #S.Mon.ev == 0 then mEvL.Text = "events..."
            else
                local a = {}
                for i = 1, math.min(6, #S.Mon.ev) do
                    local e = S.Mon.ev[i]
                    table.insert(a, ('<font color="#%s">%s</font>'):format(e.c:ToHex(), e.t))
                end
                mEvL.Text = table.concat(a, "\n")
            end
        end
    end)
end
refMonUI()

sec(tabQuick, "Quick Actions", "⚡", qOrd, C.gd); qOrd = qOrd + 1

btn(tabQuick, "🔥 TP to TOP", C.gr, function()
    local b, bp = nil, -math.huge
    for _, it in ipairs(S.Items) do
        if not S.Prog[it.key] and not S.Dead[it.key] and (it.pr or 0) > bp then b=it; bp=it.pr or 0 end
    end
    if b then task.spawn(function()
        sfx(SFX.tp); if tp2(b.pos + Vector3.new(0,2,0)) then logIt("🔥 → "..b.name, C.gr) end
    end) else ntfy("no items", C.gd) end
end, qOrd); qOrd = qOrd + 1

btn(tabQuick, "💎 TP to HOTSPOT", C.ac, function()
    if not S.Hot.loc or S.Hot.loc == "" then ntfy("no hotspot", C.gd); return end
    local b, bd = nil, math.huge
    for _, it in ipairs(S.Items) do
        if (it.loc or "?") == S.Hot.loc and not S.Prog[it.key] and it.dist < bd then b=it; bd=it.dist end
    end
    if b then task.spawn(function()
        sfx(SFX.tp); if tp2(b.pos + Vector3.new(0,2,0)) then logIt("💎 → "..S.Hot.loc, C.ac) end
    end) else ntfy("empty", C.gd) end
end, qOrd); qOrd = qOrd + 1

btn(tabQuick, "🍎 All fruits", C.gd, function()
    task.spawn(function()
        local c = 0
        for _, it in ipairs(S.Items) do
            if it.k == "fruit" and not S.Prog[it.key] and not S.Dead[it.key] and it.obj and it.obj.Parent then
                if steal(it, hbF, hbFi) then c = c + 1 end; task.wait(0.12)
            end
        end
        ntfy(("Fruits: %d"):format(c), c>0 and C.gr or C.gd)
        if updList then updList() end
    end)
end, qOrd); qOrd = qOrd + 1

btn(tabQuick, "🔘 All prompts", C.cy, function()
    task.spawn(function()
        local c = 0
        for _, it in ipairs(S.Items) do
            if it.k == "prompt" and not S.Prog[it.key] and not S.Dead[it.key] and it.obj and it.obj.Parent then
                if steal(it, hbF, hbFi) then c = c + 1 end; task.wait(0.12)
            end
        end
        ntfy(("Prompts: %d"):format(c), c>0 and C.gr or C.gd)
        if updList then updList() end
    end)
end, qOrd); qOrd = qOrd + 1

btn(tabQuick, "⭐ High prio (p>15)", C.or, function()
    task.spawn(function()
        local c = 0
        for _, it in ipairs(S.Items) do
            if not S.Prog[it.key] and not S.Dead[it.key] and (it.pr or 0) > 15 and it.obj and it.obj.Parent then
                if steal(it, hbF, hbFi) then c = c + 1 end; task.wait(0.12)
            end
        end
        ntfy(("High: %d"):format(c), c>0 and C.gr or C.gd)
        if updList then updList() end
    end)
end, qOrd); qOrd = qOrd + 1

sec(tabQuick, "Success Stats", "📊", qOrd, C.gr); qOrd = qOrd + 1
local succL = mk("TextLabel", {Size=UDim2.new(1,0,0,50), BackgroundColor3=C.bgD, BorderSizePixel=0,
    Text="no data", TextColor3=C.t, Font=Enum.Font.Code, TextSize=9,
    TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top,
    TextWrapped=true, RichText=true, LayoutOrder=qOrd, ZIndex=3}, tabQuick)
rnd(succL, 5); stk(succL, C.gr, 1, 0.5); pd(succL, 5); qOrd = qOrd + 1

task.spawn(function()
    while true do
        task.wait(1.5)
        if not gui or not gui.Parent then break end
        pcall(function()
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
                if d > 0 then table.insert(ls, ("💀 Dead: %d"):format(d)) end
                succL.Text = table.concat(ls, "\n")
            end
        end)
    end
end)

local admOrd = 1
sec(tabAdmin, "Movement", "⚡", admOrd, C.gd); admOrd = admOrd + 1
local spS, jpS
tgl(tabAdmin, "Speedhack", S.Sp.on, function(on) setSp(on, (spS and spS.Value) or S.Sp.v) end, admOrd); admOrd = admOrd + 1
spS = sld(tabAdmin, "WalkSpeed", 16, 1000, S.Sp.v, function(v)
    S.Sp.v = math.floor(v); if S.Sp.on then setSp(true, S.Sp.v) end
end, admOrd); admOrd = admOrd + 1
tgl(tabAdmin, "Jumphack", S.Jp.on, function(on) setJp(on, (jpS and jpS.Value) or S.Jp.v) end, admOrd); admOrd = admOrd + 1
jpS = sld(tabAdmin, "JumpPower", 50, 1000, S.Jp.v, function(v)
    S.Jp.v = math.floor(v); if S.Jp.on then setJp(true, S.Jp.v) end
end, admOrd); admOrd = admOrd + 1
tgl(tabAdmin, "Fly [F6]", S.Fl.on, function(on) S.Fl.on=on; if on then sFly() else stFly() end end, admOrd); admOrd = admOrd + 1
sld(tabAdmin, "Fly speed", 10, 500, S.Fl.v, function(v) S.Fl.v = math.floor(v) end, admOrd); admOrd = admOrd + 1

sec(tabAdmin, "Health", "❤", admOrd, C.rd); admOrd = admOrd + 1
tgl(tabAdmin, "Godmode", S.Gd, function(on) S.Gd=on; if on then sGod() else stGod() end end, admOrd); admOrd = admOrd + 1

sec(tabAdmin, "Stealth", "👻", admOrd, C.cy); admOrd = admOrd + 1
local ncT = tgl(tabAdmin, "Noclip [F2]", S.NC, function(on) if on then sNC() else stNC() end end, admOrd); admOrd = admOrd + 1
local ivT = tgl(tabAdmin, "Invisible [F7]", S.Iv, function(on) if on then sInv() else stInv() end end, admOrd); admOrd = admOrd + 1
tgl(tabAdmin, "Anti-Void", S.AV, function(on) if on then sAV() else stAV() end end, admOrd); admOrd = admOrd + 1
tgl(tabAdmin, "Anti-Ragdoll", S.AR, function(on) if on then sAR() else stAR() end end, admOrd); admOrd = admOrd + 1

sec(tabAdmin, "Light", "💡", admOrd, C.gd); admOrd = admOrd + 1
local fbT = tgl(tabAdmin, "Fullbright [F10]", S.FB, function(on) if on then sFB() else stFB() end end, admOrd); admOrd = admOrd + 1

sec(tabAdmin, "Camera", "🎥", admOrd, C.ac); admOrd = admOrd + 1
local fcT = tgl(tabAdmin, "Freecam [F11]", S.FC.on, function(on) if on then sFC() else stFC() end end, admOrd); admOrd = admOrd + 1
tgl(tabAdmin, "Click TP", S.CTP, function(on) if on then sCTP() else stCTP() end end, admOrd); admOrd = admOrd + 1

sec(tabAdmin, "Players", "👥", admOrd, C.n); admOrd = admOrd + 1
local peT = tgl(tabAdmin, "ESP Players [F8]", S.PESP.on, function(on) if on then sPESP() else stPESP() end end, admOrd); admOrd = admOrd + 1

local pSc = mk("ScrollingFrame", {Size=UDim2.new(1,0,0,100), BackgroundColor3=C.bgD, BorderSizePixel=0,
    CanvasSize=UDim2.new(0,0,0,0), ScrollBarThickness=2, ScrollBarImageColor3=C.ac,
    LayoutOrder=admOrd, ZIndex=3}, tabAdmin)
rnd(pSc, 6); stk(pSc, C.br, 1, 0.5); pd(pSc, 4)
pcall(function() pSc.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, Padding=UDim.new(0,2)}, pSc)
admOrd = admOrd + 1

local function refPlayers()
    for _, c in ipairs(pSc:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    local ls = {}
    for _, p in ipairs(P:GetPlayers()) do if p ~= LP then table.insert(ls, p) end end
    if #ls == 0 then
        local e = mk("Frame", {Size=UDim2.new(1,0,0,22), BackgroundColor3=C.cd2, BorderSizePixel=0, ZIndex=4}, pSc)
        rnd(e, 4)
        mk("TextLabel", {Size=UDim2.new(1,-10,1,0), Position=UDim2.new(0,6,0,0), BackgroundTransparency=1,
            Text="no players", TextColor3=C.dm, Font=Enum.Font.GothamMedium, TextSize=10,
            TextXAlignment=Enum.TextXAlignment.Left, ZIndex=5}, e)
        return
    end
    for _, plr in ipairs(ls) do
        local row = mk("Frame", {Size=UDim2.new(1,0,0,22), BackgroundColor3=C.cd2, BorderSizePixel=0, ZIndex=4}, pSc)
        rnd(row, 4)
        mk("TextLabel", {Size=UDim2.new(1,-90,0,12), Position=UDim2.new(0,6,0,1), BackgroundTransparency=1,
            Text=plr.DisplayName or plr.Name, TextColor3=C.t, Font=Enum.Font.GothamBold, TextSize=10,
            TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd, ZIndex=5}, row)
        local dT = "?"
        if plr.Character then
            local pr = plr.Character:FindFirstChild("HumanoidRootPart")
            local mr = gR()
            if pr and mr then dT = ("%.0fm"):format((pr.Position - mr.Position).Magnitude) end
        end
        mk("TextLabel", {Size=UDim2.new(1,-90,0,10), Position=UDim2.new(0,6,0,11), BackgroundTransparency=1,
            Text="@"..plr.Name.." · "..dT, TextColor3=C.dm, Font=Enum.Font.GothamMedium, TextSize=8,
            TextXAlignment=Enum.TextXAlignment.Left, ZIndex=5}, row)
        local tpB = mk("TextButton", {Size=UDim2.new(0,36,0,16), Position=UDim2.new(1,-78,0.5,-8),
            BackgroundColor3=C.cy, BackgroundTransparency=0.8, BorderSizePixel=0, Text="TP",
            TextColor3=Color3.new(1,1,1), Font=Enum.Font.GothamBold, TextSize=9,
            AutoButtonColor=false, Active=true, ZIndex=5}, row)
        rnd(tpB, 4); stk(tpB, C.cy, 1, 0.3)
        tpB.MouseButton1Click:Connect(function() pcall(function() tpP(plr) end) end)
        local spB = mk("TextButton", {Size=UDim2.new(0,42,0,16), Position=UDim2.new(1,-40,0.5,-8),
            BackgroundColor3=C.ac, BackgroundTransparency=0.8, BorderSizePixel=0, Text="Spec",
            TextColor3=Color3.new(1,1,1), Font=Enum.Font.GothamBold, TextSize=8,
            AutoButtonColor=false, Active=true, ZIndex=5}, row)
        rnd(spB, 4); stk(spB, C.ac, 1, 0.3)
        spB.MouseButton1Click:Connect(function()
            pcall(function()
                if S.Spec.tgt == plr then stSpec(); ntfy("Spec off", C.gd)
                else sSpec(plr); ntfy("Spec → "..plr.DisplayName, C.cy) end
            end)
        end)
    end
end
refPlayers()
task.spawn(function()
    while true do task.wait(3); if gui and gui.Parent then pcall(refPlayers) else break end end
end)

btn(tabAdmin, "🔄 Fling nearby", C.or, function() local n = flng(); logIt(("fling %d"):format(n), C.or) end, admOrd); admOrd = admOrd + 1

sec(tabAdmin, "Char", "🧍", admOrd, C.gr); admOrd = admOrd + 1
sld(tabAdmin, "Size", 0.5, 5, S.CS.v, function(v)
    S.CS.v = v; if S.CS.on then aCS() end
end, admOrd, 2); admOrd = admOrd + 1
tgl(tabAdmin, "Active Scale", S.CS.on, function(on) if on then sCS() else stCS() end end, admOrd); admOrd = admOrd + 1

sec(tabAdmin, "Utils", "🛡", C.ac); admOrd = admOrd + 1
tgl(tabAdmin, "AFK mode", S.AFK, function(on)
    S.AFK = on
    if on then
        if S.afkThread then pcall(function() task.cancel(S.afkThread) end) end
        S.afkThread = task.spawn(function()
            while S.AFK do
                pcall(function()
                    local vu = game:GetService("VirtualUser")
                    vu:CaptureController(); vu:ClickButton2(Vector2.new())
                end)
                pcall(function() local h = gH(); if h then h.Jump = true end end)
                task.wait(200)
            end
        end)
        _G.K548.a = S.afkThread
    else
        if S.afkThread then pcall(function() task.cancel(S.afkThread) end); S.afkThread = nil end
        _G.K548.a = nil
    end
end, admOrd); admOrd = admOrd + 1

btn(tabAdmin, "🧹 Reset ALL", C.rd, function()
    S.Prog = {}; S.Succ = {}; S.Fail = {}; S.Dead = {}
    if updList then updList() end; ntfy("Reset", C.rd)
end, admOrd); admOrd = admOrd + 1

sec(tabAdmin, "Keys", "⌨", admOrd, C.dm); admOrd = admOrd + 1
bdg(tabAdmin, "F2 NC · F6 Fly · F7 Inv · F8 ESP · F10 FB · F11 FC", C.dm, admOrd, 16); admOrd = admOrd + 1
bdg(tabAdmin, "F1 Min · F3 Scan · F4 Farm · F9 Quick · L Spawn", C.dm, admOrd, 16); admOrd = admOrd + 1

trk("hk", U.InputBegan:Connect(function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode.F1 then pcall(function() setMin(not S.min) end) end
    if i.KeyCode == Enum.KeyCode.F2 then pcall(function()
        if S.NC then stNC(); if ncT then ncT.Set(false, false) end
        else sNC(); if ncT then ncT.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F3 then pcall(doScan) end
    if i.KeyCode == Enum.KeyCode.F4 then pcall(function() swTab("farm") end) end
    if i.KeyCode == Enum.KeyCode.F6 then pcall(function()
        S.Fl.on = not S.Fl.on; if S.Fl.on then sFly() else stFly() end
    end) end
    if i.KeyCode == Enum.KeyCode.F7 then pcall(function()
        if S.Iv then stInv(); if ivT then ivT.Set(false, false) end
        else sInv(); if ivT then ivT.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F8 then pcall(function()
        if S.PESP.on then stPESP(); if peT then peT.Set(false, false) end
        else sPESP(); if peT then peT.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F9 then pcall(function() swTab("quick") end) end
    if i.KeyCode == Enum.KeyCode.F10 then pcall(function()
        if S.FB then stFB(); if fbT then fbT.Set(false, false) end
        else sFB(); if fbT then fbT.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.F11 then pcall(function()
        if S.FC.on then stFC(); if fcT then fcT.Set(false, false) end
        else sFC(); if fcT then fcT.Set(true, false) end end
    end) end
    if i.KeyCode == Enum.KeyCode.L then pcall(function()
        if not S.Spawn then autoSP() end
        if not S.Spawn then ntfy("no spawn", C.gd); return end
        if forceSP(false, false, "L") then logIt("L → spawn", C.cy) end
    end) end
    if i.KeyCode == Enum.KeyCode.Escape then pcall(closeLocDD); pcall(closeSortDD) end
end))

local loadOv = mk("Frame", {Size=UDim2.new(1,0,1,0), Position=UDim2.new(0,0,0,0),
    BackgroundColor3=Color3.fromRGB(0,0,0), BackgroundTransparency=0.4,
    BorderSizePixel=0, ZIndex=200, Visible=false}, gui)
local loadCd = mk("Frame", {Size=UDim2.new(0,260,0,120), Position=UDim2.new(0.5,-130,0.5,-60),
    BackgroundColor3=C.bg, BorderSizePixel=0, ZIndex=201}, loadOv)
rnd(loadCd, 10); stk(loadCd, C.ac, 1.5, 0)
mk("TextLabel", {Size=UDim2.new(1,-20,0,18), Position=UDim2.new(0,10,0,10), BackgroundTransparency=1,
    Text="🔍 Scanning...", TextColor3=C.t, Font=Enum.Font.GothamBlack, TextSize=13,
    TextXAlignment=Enum.TextXAlignment.Left, ZIndex=203}, loadCd)
local loadPB = mk("Frame", {Size=UDim2.new(1,-20,0,6), Position=UDim2.new(0,10,0,36),
    BackgroundColor3=C.bgD, BorderSizePixel=0, ZIndex=203}, loadCd)
rnd(loadPB, 3)
local loadPF = mk("Frame", {Size=UDim2.new(0,0,1,0), BackgroundColor3=C.gr, BorderSizePixel=0, ZIndex=204}, loadPB)
rnd(loadPF, 3); gr(loadPF, C.gr, C.cy, 0)
local loadCnt = mk("TextLabel", {Size=UDim2.new(1,-20,0,12), Position=UDim2.new(0,10,0,50), BackgroundTransparency=1,
    Text="0 / 0", TextColor3=C.t, Font=Enum.Font.GothamBold, TextSize=10,
    TextXAlignment=Enum.TextXAlignment.Left, ZIndex=203}, loadCd)
local loadFnd = mk("TextLabel", {Size=UDim2.new(1,-20,0,12), Position=UDim2.new(0,10,0,64), BackgroundTransparency=1,
    Text="Found: 0", TextColor3=C.gd, Font=Enum.Font.GothamBold, TextSize=10,
    TextXAlignment=Enum.TextXAlignment.Left, ZIndex=203}, loadCd)
local loadBrk = mk("TextLabel", {Size=UDim2.new(1,-20,0,12), Position=UDim2.new(0,10,0,80), BackgroundTransparency=1,
    Text="", TextColor3=C.cy, Font=Enum.Font.GothamMedium, TextSize=9,
    TextXAlignment=Enum.TextXAlignment.Left, ZIndex=203}, loadCd)

local function showLO()
    pcall(function()
        loadOv.Visible = true; loadPF.Size = UDim2.new(0,0,1,0); loadCnt.Text="0 / 0"
        loadFnd.Text = "Found: 0"; loadBrk.Text = ""
    end)
end
local function updLO(i, t, f)
    pcall(function()
        local p = t > 0 and i/t or 0
        loadPF.Size = UDim2.new(p,0,1,0)
        loadCnt.Text = ("%d/%d (%.0f%%)"):format(i, t, p*100)
        loadFnd.Text = "Found: "..f
        local bk = S.St.bk
        loadBrk.Text = ("🍎%d 🥚%d 🔘%d 👆%d 🛠%d 👋%d ✨%d"):format(
            bk.fruit or 0, bk.egg or 0, bk.prompt or 0, bk.click or 0, bk.tool or 0, bk.touch or 0, bk.moving or 0)
    end)
end
local function hideLO() pcall(function() loadOv.Visible = false end) end

local function adn(it)
    local o = it.obj; if not o or not o.Parent then return nil end
    if o:IsA("BasePart") then return o end
    if o:IsA("Model") then return o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart") end
    if o:IsA("Tool") then return o:FindFirstChild("Handle") or o:FindFirstChildWhichIsA("BasePart") end
    return nil
end

refIESP = function()
    for _, h in pairs(S.IESP.h) do if h and h.Parent then pcall(function() h:Destroy() end) end end
    S.IESP.h = {}
    for _, b in pairs(S.IESP.b) do if b and b.Parent then pcall(function() b:Destroy() end) end end
    S.IESP.b = {}
    if not S.IESP.on then return end
    for _, it in ipairs(S.Items) do
        if not it.obj or not it.obj.Parent then continue end
        local ki = KIND[it.k] or KIND.prompt
        local tk = S.Prog[it.key] == true
        local h = Instance.new("Highlight")
        h.FillColor = tk and C.gr or (it.nw and C.cy or ki.c)
        h.OutlineColor = it.cont and C.rd or C.gd
        h.FillTransparency = 0.55; h.OutlineTransparency = 0
        h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        h.Adornee = it.obj
        local p = false; pcall(function() h.Parent = game:GetService("CoreGui"); p=true end)
        if not p then pcall(function() h.Parent = PG end) end
        S.IESP.h[it.key] = h
        local ad = adn(it)
        if ad and ad:IsA("BasePart") then
            local bg = Instance.new("BillboardGui")
            bg.Adornee = ad; bg.Size = UDim2.new(0, 90, 0, 24)
            bg.AlwaysOnTop = true; bg.StudsOffset = Vector3.new(0, 2.5, 0)
            bg.MaxDistance = 400; bg.LightInfluence = 0
            local nl = Instance.new("TextLabel")
            nl.Size = UDim2.new(1,0,0.55,0); nl.BackgroundTransparency = 1
            nl.Text = (it.nw and "🆕 " or "")..it.name
            nl.TextColor3 = tk and C.gr or (it.cont and C.rd or ki.c)
            nl.TextStrokeTransparency = 0; nl.TextStrokeColor3 = Color3.new(0,0,0)
            nl.Font = Enum.Font.GothamBold; nl.TextSize = 9
            nl.TextTruncate = Enum.TextTruncate.AtEnd; nl.Parent = bg
            local dl = Instance.new("TextLabel")
            dl.Size = UDim2.new(1,0,0.45,0); dl.Position = UDim2.new(0,0,0.55,0)
            dl.BackgroundTransparency = 1
            dl.Text = fd(it.dist).."  p"..(it.pr or 0)
            dl.TextColor3 = C.cy
            dl.TextStrokeTransparency = 0; dl.TextStrokeColor3 = Color3.fromRGB(0,0,0)
            dl.Font = Enum.Font.GothamBold; dl.TextSize = 8; dl.Parent = bg
            bg.Parent = gui
            S.IESP.b[it.key] = bg
        end
    end
end

doScan = function()
    showLO()
    task.spawn(function()
        local n = scan(function(i, t, f) updLO(i, t, f) end)
        hideLO()
        if updList then updList() end
        if rebuildLoc then rebuildLoc() end
        if updLocTrig then updLocTrig() end
        if S.IESP.on then refIESP() end
        local nc = 0; for _ in pairs(S.New) do nc = nc + 1 end
        ntfy(("Found %d · 🆕%d · -%d · %d locs"):format(n, nc, S.Gone, S.St.locs), n>0 and C.gr or C.gd)
        logIt(("scan %.0fms · %d items · %d new"):format(S.Pf.ms, n, nc), C.cy)
    end)
end
scBtn.MouseButton1Click:Connect(function() pcall(doScan) end)

task.delay(0.3, function()
    if not S.Spawn then
        if autoSP() then pcall(updSpawnB); logIt("📍 spawn auto", C.gr)
        else logIt("📍 no spawn", C.gd) end
    else pcall(updSpawnB) end
    if S.Sp.on then setSp(true, S.Sp.v) end
    if S.Jp.on then setJp(true, S.Jp.v) end
    if S.Fl.on then sFly() end
    if S.Gd then sGod() end
    if S.IESP.on then sIESP() end
    if S.Mon.on then startMon() end
    if updSortTrig then updSortTrig() end
    if updLocTrig then updLocTrig() end
    if refMonUI then refMonUI() end
end)

win.Size = UDim2.new(0, 0, 0, 0)
tw(win, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
    {Size = UDim2.new(0, WW, 0, WH)})

logIt("Kaisar v54.8 compact ready", C.cy)
logIt("All features preserved", C.gr)
print("[K548] DONE")
