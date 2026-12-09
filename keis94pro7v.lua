-- Luau, Roblox executor, client-side (SOLARA-friendly)
-- Kaisar Lite v38 — E-hold с прогресс-баром, TP-в-prompt.Parent, instant TP-on-tool, весь список

print("[Kaisar Lite v38] BOOT")
local ok, err = pcall(function()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenSvc = game:GetService("TweenService")
local HttpSvc = game:GetService("HttpService")
local SoundSvc = game:GetService("SoundService")
local WS = workspace
local LP = Players.LocalPlayer

local function getPG() return LP:FindFirstChildOfClass("PlayerGui") end
local PlayerGui = getPG()
if not PlayerGui then
    local t0 = tick()
    repeat task.wait(0.1); PlayerGui = getPG() until PlayerGui or tick() - t0 > 10
end
if not PlayerGui then warn("[Kaisar v38] нет PlayerGui"); return end
for _, o in ipairs(PlayerGui:GetChildren()) do
    if o:IsA("ScreenGui") and o.Name:match("^Kaisar") then pcall(function() o:Destroy() end) end
end

local CFG = "kaisar_v38.json"
local PROG = "kaisar_v38_progress.json"
local SEL = "kaisar_v38_selected.json"

local C = {
    bg       = Color3.fromRGB(10, 10, 14),
    bgDeep   = Color3.fromRGB(6, 6, 10),
    card     = Color3.fromRGB(20, 20, 28),
    card2    = Color3.fromRGB(28, 28, 40),
    hover    = Color3.fromRGB(46, 46, 66),
    accent   = Color3.fromRGB(168, 85, 247),
    accent2  = Color3.fromRGB(99, 102, 241),
    neon     = Color3.fromRGB(217, 70, 239),
    cyan     = Color3.fromRGB(34, 211, 238),
    green    = Color3.fromRGB(34, 197, 94),
    red      = Color3.fromRGB(239, 68, 68),
    gold     = Color3.fromRGB(250, 204, 21),
    text     = Color3.fromRGB(240, 240, 248),
    text2    = Color3.fromRGB(180, 180, 200),
    dim      = Color3.fromRGB(120, 120, 140),
    border   = Color3.fromRGB(48, 48, 68),
    border2  = Color3.fromRGB(64, 64, 92),
}

local function mk(cls, props, parent)
    local o = Instance.new(cls)
    for k, v in pairs(props) do pcall(function() o[k] = v end) end
    o.Parent = parent; return o
end
local function round(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 8); c.Parent = o; return c end
local function stroke(o, col, th, tr)
    local s = Instance.new("UIStroke"); s.Color = col or C.border; s.Thickness = th or 1
    s.Transparency = tr or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = o; return s
end
local function pad(o, p)
    local pd = Instance.new("UIPadding")
    pd.PaddingLeft = UDim.new(0, p); pd.PaddingRight = UDim.new(0, p)
    pd.PaddingTop = UDim.new(0, p); pd.PaddingBottom = UDim.new(0, p); pd.Parent = o
end
local function grad(o, c1, c2, rot)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new(c1, c2); g.Rotation = rot or 90; g.Parent = o; return g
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

local function getHum() local c = LP.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local function getRoot() local c = LP.Character; return c and c:FindFirstChild("HumanoidRootPart") end
local function getBP() return LP:FindFirstChildOfClass("Backpack") end
local function countBP() local n=0 local bp=getBP(); if bp then for _,c in ipairs(bp:GetChildren()) do if c:IsA("Tool") then n=n+1 end end end return n end
local function countHand() local n=0 local ch=LP.Character; if ch then for _,c in ipairs(ch:GetChildren()) do if c:IsA("Tool") then n=n+1 end end end return n end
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
    egg    = {icon="🥚", color=Color3.fromRGB(250, 204, 21), name="Яйца"},
    prompt = {icon="🔘", color=Color3.fromRGB(34, 211, 238), name="Prompt"},
    click  = {icon="👆", color=Color3.fromRGB(168, 85, 247), name="Click"},
    tool   = {icon="🛠", color=Color3.fromRGB(34, 197, 94), name="Tool"},
}

local function detectKind(o)
    local ok2, res = pcall(function()
        if o == WS then return nil end
        if LP.Character and o:IsDescendantOf(LP.Character) then return nil end
        local bp = getBP(); if bp and o:IsDescendantOf(bp) then return nil end
        if isEggStr(o.Name) then return "egg", "egg name" end
        if not (o:IsA("Model") or o:IsA("BasePart") or o:IsA("Tool")) then return nil end
        if o:IsA("Tool") then return "tool", "Tool" end
        local prompt = o:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt and prompt.Enabled then return "prompt", (prompt.ActionText or "?") end
        local click = o:FindFirstChildWhichIsA("ClickDetector", true)
        if click and click.Enabled ~= false then return "click", "Click" end
        return nil
    end)
    if ok2 then return res end
    return nil
end

local S = {
    Speed = {on=false, val=100, conn=nil},
    Jump = {on=false, val=300, conn=nil},
    God = false, godConn = nil,
    AFK = true, afkThread = nil,
    SpawnPos = nil,
    Items = {},
    Selected = {},
    ScanRange = 500000,
    Auto = false, AutoThread = nil,
    Total = 0, Fail = 0,
    GrabTimeout = 10,
    MaxHoldDuration = 15,
    PostReturnDelay = 0.1,
    Minimized = false, CompactUI = false,
    Progress = {},
    ActiveTab = "farm",
    SessionTaken = 0,
    InstantSpawn = true,
    Det = {MinTPInterval=0.05, TPJitter=0.0,
           lastTP=0, lastPrompt=0, PromptCooldown=0.05},
    ScanStats = { objects=0, found=0, time=0, tpAttempt=0, tpSuccess=0, tpFail=0, lastMethod="",
                  grabAttempt=0, grabHeld=0, grabBP=0, grabDestroyed=0, grabFail=0, grabWatcher=0,
                  grabHoldDuration=0, lastScanProgress=0, lastScanTotal=0, lastScanFound=0,
                  tpBackCount=0, tpWatcherCount=0, tpEndCount=0,
                  byKind = {egg=0, prompt=0, click=0, tool=0} },
}

local function detCanTP()
    local now = tick()
    if now - S.Det.lastTP < S.Det.MinTPInterval then
        task.wait(S.Det.MinTPInterval - (now - S.Det.lastTP))
    end
    S.Det.lastTP = tick()
end
local function detCanPrompt()
    local now = tick()
    if now - S.Det.lastPrompt < S.Det.PromptCooldown then
        task.wait(S.Det.PromptCooldown - (now - S.Det.lastPrompt))
    end
    S.Det.lastPrompt = tick()
end

-- SAVE/LOAD
local function sw(p,d) if API.writefile then pcall(function() writefile(p,d) end) end end
local function sr(p) if not API.readfile then return nil end local ok2,d; pcall(function() d=readfile(p) end); return d end
local function cfgSer()
    return HttpSvc:JSONEncode({
        Speed={on=S.Speed.on,val=S.Speed.val}, Jump={on=S.Jump.on,val=S.Jump.val},
        God=S.God, AFK=S.AFK,
        ScanRange=S.ScanRange, GrabTimeout=S.GrabTimeout, MaxHoldDuration=S.MaxHoldDuration,
        PostReturnDelay=S.PostReturnDelay, InstantSpawn=S.InstantSpawn,
        SpawnPos=S.SpawnPos and {X=S.SpawnPos.X,Y=S.SpawnPos.Y,Z=S.SpawnPos.Z} or nil,
        CompactUI=S.CompactUI,
    })
end
local function cfgApply(c)
    if type(c)~="table" then return end
    if type(c.Speed)=="table" then S.Speed.on=c.Speed.on==true; S.Speed.val=tonumber(c.Speed.val) or S.Speed.val end
    if type(c.Jump)=="table" then S.Jump.on=c.Jump.on==true; S.Jump.val=tonumber(c.Jump.val) or S.Jump.val end
    S.God = c.God == true
    S.AFK = c.AFK ~= false
    S.InstantSpawn = c.InstantSpawn ~= false
    local sr2 = tonumber(c.ScanRange)
    if not sr2 or sr2 < 1000 then sr2 = 500000 end
    S.ScanRange = sr2
    S.GrabTimeout = tonumber(c.GrabTimeout) or S.GrabTimeout
    S.MaxHoldDuration = tonumber(c.MaxHoldDuration) or S.MaxHoldDuration
    S.PostReturnDelay = tonumber(c.PostReturnDelay) or S.PostReturnDelay
    if c.SpawnPos then pcall(function() S.SpawnPos=Vector3.new(c.SpawnPos.X,c.SpawnPos.Y,c.SpawnPos.Z) end) end
    S.CompactUI=c.CompactUI==true
end
local function saveCfg() sw(CFG, cfgSer()) end
local function loadCfg()
    local r = sr(CFG); if not r or r=="" then return end
    local ok2,c = pcall(function() return HttpSvc:JSONDecode(r) end)
    if ok2 then cfgApply(c) end
end
local function saveProg()
    local l={}; for k in pairs(S.Progress) do table.insert(l,k) end
    sw(PROG, HttpSvc:JSONEncode(l))
end
local function loadProg()
    local r = sr(PROG); if not r or r=="" then return end
    local ok2,l = pcall(function() return HttpSvc:JSONDecode(r) end)
    if ok2 and type(l)=="table" then for _,n in ipairs(l) do S.Progress[n]=true end end
end
local function saveSelected()
    local l={}; for k in pairs(S.Selected) do table.insert(l,k) end
    sw(SEL, HttpSvc:JSONEncode(l))
end
local function loadSelected()
    local r = sr(SEL); if not r or r=="" then return end
    local ok2,l = pcall(function() return HttpSvc:JSONDecode(r) end)
    if ok2 and type(l)=="table" then for _,n in ipairs(l) do S.Selected[n]=true end end
end
loadCfg(); loadProg(); loadSelected()

if S.ScanRange < 1000 then S.ScanRange = 500000 end
if S.GrabTimeout < 5 then S.GrabTimeout = 10 end

-- MODULES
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

local function getVIM()
    local ok2, v = pcall(function() return game:GetService("VirtualInputManager") end)
    return ok2 and v or nil
end

local function tpInstant(p)
    local r = getRoot(); if not r then return false, "нет root" end
    pcall(function() r.CFrame = CFrame.new(p) end)
    task.wait(0.08)
    local r2 = getRoot(); if not r2 then return false, "root утерян" end
    if (r2.Position - p).Magnitude < 10 then
        pcall(function() r2.AssemblyLinearVelocity = Vector3.zero end)
        pcall(function() r2.AssemblyAngularVelocity = Vector3.zero end)
        return true, "cframe"
    end
    pcall(function()
        local dir = (p - r2.Position)
        local dist = dir.Magnitude
        if dist > 0.1 then r2.AssemblyLinearVelocity = dir.Unit * math.min(dist * 10, 500) end
    end)
    task.wait(0.12)
    local r3 = getRoot()
    if r3 and (r3.Position - p).Magnitude < 30 then
        pcall(function() r3.AssemblyLinearVelocity = Vector3.zero end)
        pcall(function() r3.AssemblyAngularVelocity = Vector3.zero end)
        return true, "velocity"
    end
    local h = getHum()
    if h then
        pcall(function() h:MoveTo(p) end)
        task.wait(0.3)
        local r4 = getRoot()
        if r4 and (r4.Position - p).Magnitude < 40 then
            pcall(function() r4.AssemblyLinearVelocity = Vector3.zero end)
            return true, "moveto"
        end
    end
    return false, "fail"
end
local function tpTo(p, noJitter)
    if not p or not getRoot() then return false end
    detCanTP()
    S.ScanStats.tpAttempt = S.ScanStats.tpAttempt + 1
    local ok2, method = tpInstant(p)
    if ok2 then
        S.ScanStats.tpSuccess = S.ScanStats.tpSuccess + 1
        S.ScanStats.lastMethod = method or "?"
    else
        S.ScanStats.tpFail = S.ScanStats.tpFail + 1
        S.ScanStats.lastMethod = tostring(method or "fail")
    end
    return ok2
end
local function detectSpawnLoc()
    local sp = WS:FindFirstChildOfClass("SpawnLocation")
    if sp then return sp.Position end
    for _,d in ipairs(WS:GetDescendants()) do
        if d:IsA("SpawnLocation") then return d.Position end
    end
end
local function rememberSpawn()
    local r=getRoot()
    if r then S.SpawnPos=r.Position; saveCfg(); return true end
    return false
end
local function autoSpawn()
    local p = detectSpawnLoc()
    if p then S.SpawnPos=p; saveCfg(); return true end
    return false
end

local tpFlash, tpBurst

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

local function visualTPFlash(col)
    col = col or C.cyan
    pcall(function()
        if not tpFlash then return end
        tpFlash.BackgroundColor3 = col
        tpFlash.BackgroundTransparency = 0.45
        TweenSvc:Create(tpFlash, TweenInfo.new(0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
            {BackgroundTransparency = 1}):Play()
    end)
    screenPulse(col, false)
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

local function instantSpawnTP(reason, isGrabSuccess)
    if not S.SpawnPos then return false end
    local r = getRoot(); if not r then return false end

    pcall(function()
        r.CFrame = CFrame.new(S.SpawnPos + Vector3.new(0,3,0))
        r.AssemblyLinearVelocity = Vector3.zero
        r.AssemblyAngularVelocity = Vector3.zero
    end)

    task.defer(function()
        local r2 = getRoot()
        if r2 then
            pcall(function()
                local dist = (r2.Position - (S.SpawnPos + Vector3.new(0,3,0))).Magnitude
                if dist > 5 then
                    r2.CFrame = CFrame.new(S.SpawnPos + Vector3.new(0,3,0))
                    r2.AssemblyLinearVelocity = Vector3.zero
                end
            end)
        end
    end)

    if isGrabSuccess then
        visualGrabBurst()
        sound(SFX.ok)
    else
        visualTPFlash(C.cyan)
        sound(SFX.spawn)
    end
    S.ScanStats.tpBackCount = S.ScanStats.tpBackCount + 1
    return true
end

LP.CharacterAdded:Connect(function()
    task.wait(0.6)
    if S.God then startGod() end
end)
task.delay(1, function()
    if S.God then startGod() end
    if S.AFK then startAFK() end
end)

-- SCAN
local function scanAllProgressive(onProgress)
    local t0 = tick()
    S.Items = {}
    S.ScanStats.byKind = {egg=0, prompt=0, click=0, tool=0}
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
            for _, sr0 in ipairs(skipRoots) do
                if o:IsDescendantOf(sr0) then return end
            end
            local kind, action = detectKind(o)
            if not kind then return end
            local p = objPos(o)
            if not p then return end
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
    table.sort(S.Items, function(a, b) return a.dist < b.dist end)
    S.ScanStats.objects = total
    S.ScanStats.found = found
    S.ScanStats.time = tick() - t0
    S.ScanStats.lastScanProgress = total
    S.ScanStats.lastScanFound = found
    if onProgress then pcall(onProgress, total, total, found) end
    return found
end

-- ═════════ GRAB v38 — TP в prompt.Parent, fireproximityprompt, потом E-hold с прогресс-баром ═════════
local function grabAndVerify(o, isWatcherDone, holdBarFrame, holdBarFill)
    if not o or not o.Parent then return false, "gone" end
    detCanPrompt()
    local beforeHand = countHand()
    local beforeBP = countBP()
    local beforeTotal = beforeHand + beforeBP

    local function toolArrived()
        return (countHand() + countBP()) > beforeTotal
    end
    local function success()
        return (isWatcherDone and isWatcherDone()) or toolArrived() or not o.Parent
    end

    -- Собрать все prompts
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

    -- Нет prompts — пробуем ClickDetector
    if #prompts == 0 then
        local firedAny = false
        pcall(function()
            for _, d in ipairs(o:GetDescendants()) do
                if d:IsA("ClickDetector") and d.Enabled ~= false and API.fireclickdetector then
                    local ok2 = pcall(function() fireclickdetector(d, 10) end)
                    if ok2 then firedAny = true end
                    task.wait(0.1)
                end
            end
            if o:IsA("BasePart") then
                local c = o:FindFirstChildOfClass("ClickDetector")
                if c and c.Enabled ~= false and API.fireclickdetector then
                    pcall(function() fireclickdetector(c, 10) end)
                    firedAny = true
                end
            end
        end)
        task.wait(0.5)
        return success(), firedAny and "click" or "no-target"
    end

    -- Перебрать prompts
    for idx, prompt in ipairs(prompts) do
        if success() then break end
        if not prompt.Parent or not prompt.Enabled then continue end

        -- Найти BasePart для TP (prompt.Parent — обычно BasePart)
        local target = prompt.Parent
        if not target:IsA("BasePart") then
            target = o:IsA("BasePart") and o or o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")
        end

        if target and target:IsA("BasePart") then
            local root = getRoot()
            if root then
                local maxAct = prompt.MaxActivationDistance or 10
                local yOffset = 1.5
                if maxAct < 3 then yOffset = 0.5 end
                pcall(function()
                    root.CFrame = CFrame.new(target.Position + Vector3.new(0, yOffset, 0))
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                end)
                task.wait(0.12)
                -- Проверка дистанции
                local r2 = getRoot()
                if r2 then
                    local dist = (r2.Position - target.Position).Magnitude
                    if dist > maxAct - 1 then
                        pcall(function() r2.CFrame = CFrame.new(target.Position) end)
                        task.wait(0.1)
                    end
                end
            end
        end

        local holdDur = math.clamp(prompt.HoldDuration or 0.5, 0.1, S.MaxHoldDuration)
        S.ScanStats.grabHoldDuration = holdDur
        log(("prompt#%d: hold=%.2fs"):format(idx, holdDur), C.dim)

        -- ═══ 1) fireproximityprompt (bypass, быстрый путь) ═══
        local fired = false
        if API.fireproximityprompt then
            pcall(function() fireproximityprompt(prompt) end)
            fired = true
            log(("  fired fireproximityprompt"):format(), C.dim)
            local t0 = tick()
            while tick() - t0 < 0.5 do
                if success() then break end
                task.wait(0.03)
            end
            if success() then
                if holdBarFrame then holdBarFrame.Visible = false end
                return true, "fireprompt"
            end
        end

        -- ═══ 2) E-hold с прогресс-баром ═══
        if not success() then
            pcall(function() prompt:InputHoldBegin() end)

            local vim = getVIM()
            local eDown = false
            if vim then
                eDown = pcall(function() vim:SendKeyEvent(true, Enum.KeyCode.E, false, game) end)
            end
            if not eDown then
                pcall(function()
                    local vu = game:GetService("VirtualUser")
                    if vu then vu:CaptureController(); vu:KeyPress(Enum.KeyCode.E) end
                end)
            end

            -- Показать прогресс-бар
            if holdBarFrame and holdBarFill then
                holdBarFrame.Visible = true
                holdBarFill.Size = UDim2.new(0, 0, 1, 0)
            end

            -- Держим полный HoldDuration + запас, с прерыванием на успех
            local startT = tick()
            local maxWait = holdDur + 0.5
            while tick() - startT < maxWait do
                if success() then break end
                if not prompt.Parent then break end
                local pct = math.min(1, (tick() - startT) / holdDur)
                if holdBarFill then pcall(function() holdBarFill.Size = UDim2.new(pct, 0, 1, 0) end) end
                task.wait(0.03)
            end

            if vim and eDown then
                pcall(function() vim:SendKeyEvent(false, Enum.KeyCode.E, false, game) end)
            end
            pcall(function() prompt:InputHoldEnd() end)

            if holdBarFrame then holdBarFrame.Visible = false end

            log(("  held E for %.2fs"):format(tick() - startT), C.dim)
            task.wait(0.25)

            if success() then return true, "e-hold" end
        end
    end

    -- ═══ Fallback: touch ═══
    local r = getRoot()
    if r and API.firetouchinterest then
        local part = o:IsA("BasePart") and o or (o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart"))
        if part then
            pcall(function()
                firetouchinterest(r, part, 0)
                task.wait(0.05)
                firetouchinterest(r, part, 1)
            end)
        end
    end

    -- ═══ Финальное ожидание ═══
    local t0 = tick()
    while tick() - t0 < S.GrabTimeout do
        if success() then
            S.ScanStats.grabWatcher = S.ScanStats.grabWatcher + 1
            return true, "watcher"
        end
        task.wait(0.06)
    end

    S.ScanStats.grabFail = S.ScanStats.grabFail + 1
    return false, "timeout"
end

-- ═════════ STEAL v38 ═════════
local function stealOne(item, holdBarFrame, holdBarFill)
    if not item or not item.obj or not item.obj.Parent then return false end
    if not getRoot() then return false end
    S.ScanStats.grabAttempt = S.ScanStats.grabAttempt + 1
    sound(SFX.tp)

    -- Первичный TP к объекту
    local grabPos = item.pos + Vector3.new(0, 2, 0)
    tpTo(grabPos, true)
    task.wait(0.08)

    local r0 = getRoot()
    if r0 then
        pcall(function()
            r0.AssemblyLinearVelocity = Vector3.zero
            r0.AssemblyAngularVelocity = Vector3.zero
        end)
    end

    -- Snapshot
    local knownTools = {}
    local ch0 = LP.Character
    local hum0 = getHum()
    local bp0 = getBP()
    if ch0 then for _, t in ipairs(ch0:GetChildren()) do if t:IsA("Tool") then knownTools[t] = true end end end
    if bp0 then for _, t in ipairs(bp0:GetChildren()) do if t:IsA("Tool") then knownTools[t] = true end end end

    local gotTool = false
    local tpAlreadyDone = false

    local function onToolArrived(tool, source)
        if gotTool then return end
        gotTool = true
        if not tpAlreadyDone then
            tpAlreadyDone = true
            instantSpawnTP(source, true)
            S.ScanStats.tpWatcherCount = S.ScanStats.tpWatcherCount + 1
            local kindInfo = KIND_INFO[item.kind] or KIND_INFO.egg
            log(("⚡ %s %s → СПАВН [%s]"):format(kindInfo.icon, tostring(tool and tool.Name or "?"), tostring(source or "?")), C.green)
            pcall(function() showTPToast(tool and tool.Name or item.name, source or "?") end)
        end
    end

    local conns = {}
    if ch0 then
        table.insert(conns, ch0.ChildAdded:Connect(function(c)
            if c:IsA("Tool") and not knownTools[c] then knownTools[c] = true; onToolArrived(c, "char") end
        end))
    end
    if bp0 then
        table.insert(conns, bp0.ChildAdded:Connect(function(c)
            if c:IsA("Tool") and not knownTools[c] then knownTools[c] = true; onToolArrived(c, "bp") end
        end))
    end
    if hum0 then
        table.insert(conns, hum0.EquippedTool:Connect(function(tool)
            if tool and tool:IsA("Tool") and not knownTools[tool] then knownTools[tool] = true; onToolArrived(tool, "equipped") end
        end))
    end
    table.insert(conns, RunService.Heartbeat:Connect(function()
        if gotTool then return end
        local chNow = LP.Character
        if chNow then
            for _, c in ipairs(chNow:GetChildren()) do
                if c:IsA("Tool") and not knownTools[c] then knownTools[c] = true; onToolArrived(c, "hb-char"); return end
            end
        end
        local bpNow = getBP()
        if bpNow then
            for _, c in ipairs(bpNow:GetChildren()) do
                if c:IsA("Tool") and not knownTools[c] then knownTools[c] = true; onToolArrived(c, "hb-bp"); return end
            end
        end
    end))

    local okG, why = grabAndVerify(item.obj, function() return gotTool end, holdBarFrame, holdBarFill)

    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end

    if okG and not tpAlreadyDone then
        tpAlreadyDone = true
        if S.SpawnPos then
            instantSpawnTP("end", true)
            S.ScanStats.tpEndCount = S.ScanStats.tpEndCount + 1
        end
    elseif not gotTool and not okG then
        if S.SpawnPos then instantSpawnTP("fail-return", false) end
    end

    local kindInfo = KIND_INFO[item.kind] or KIND_INFO.egg
    if okG then
        S.Total = S.Total + 1
        S.SessionTaken = S.SessionTaken + 1
        if not S.Progress[item.key] then S.Progress[item.key]=true; saveProg() end
        log(("%s ✓ %s (%.0fm) [%s]"):format(kindInfo.icon, item.name, item.dist, tostring(why)), C.green)
    else
        S.Fail = S.Fail + 1
        sound(SFX.fail)
        log(("%s ✗ %s (%.0fm) [%s · hold %.1fs]"):format(kindInfo.icon, item.name, item.dist, tostring(why),
            S.ScanStats.grabHoldDuration or 0), C.red)
    end

    if S.SpawnPos and S.PostReturnDelay > 0 then task.wait(S.PostReturnDelay) end
    return okG
end

local function stopSteal()
    S.Auto = false
    if S.AutoThread then pcall(task.cancel, S.AutoThread); S.AutoThread = nil end
    log("⏹ Остановлено", C.gold)
end

-- UI
local gui = Instance.new("ScreenGui")
gui.Name = "KaisarLite"; gui.ResetOnSpawn = false; gui.DisplayOrder = 100
gui.ZIndexBehavior = Enum.ZIndexBehavior.Global; gui.Parent = PlayerGui
gui.IgnoreGuiInset = true

tpFlash = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.cyan, BackgroundTransparency = 1,
    BorderSizePixel = 0, ZIndex = 150, Visible = true }, gui)

tpBurst = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.green, BackgroundTransparency = 1,
    BorderSizePixel = 0, ZIndex = 152, Visible = true }, gui)

-- Hold progress bar (низ экрана)
local holdBarFrame = mk("Frame", {
    Size = UDim2.new(0, 300, 0, 14),
    Position = UDim2.new(0.5, -150, 1, -80),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 160, Visible = false,
}, gui)
round(holdBarFrame, 7); stroke(holdBarFrame, C.cyan, 2, 0)
local holdBarFill = mk("Frame", {
    Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.cyan,
    BorderSizePixel = 0, ZIndex = 161
}, holdBarFrame)
round(holdBarFill, 7); grad(holdBarFill, C.cyan, C.green, 0)
local holdBarLabel = mk("TextLabel", {
    Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, -1, -6),
    BackgroundTransparency = 1, Text = "HOLD E",
    TextColor3 = C.cyan, Font = Enum.Font.GothamBlack, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 161,
}, holdBarFrame)

-- TOAST
local tpToast = mk("Frame", { Size = UDim2.new(0, 220, 0, 48), Position = UDim2.new(0.5, -110, 0, 20),
    BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 200,
    BackgroundTransparency = 1, Visible = false }, gui)
round(tpToast, 12); stroke(tpToast, C.green, 2, 0)
mk("TextLabel", { Size = UDim2.new(0, 48, 1, 0), Position = UDim2.new(0, 0, 0, 0),
    BackgroundTransparency = 1, Text = "⚡", TextColor3 = C.green,
    Font = Enum.Font.GothamBlack, TextSize = 24,
    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 201 }, tpToast)
mk("TextLabel", { Size = UDim2.new(1, -48, 0, 20), Position = UDim2.new(0, 48, 0, 8),
    BackgroundTransparency = 1, Text = "ВЗЯТО → SPAWN",
    TextColor3 = C.green, Font = Enum.Font.GothamBlack, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 201 }, tpToast)
local tpToastSub = mk("TextLabel", { Size = UDim2.new(1, -48, 0, 14), Position = UDim2.new(0, 48, 0, 26),
    BackgroundTransparency = 1, Text = "",
    TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 201 }, tpToast)

local function showTPToast(itemName, method)
    pcall(function()
        tpToast.Visible = true
        tpToast.BackgroundTransparency = 0.05
        tpToast.Position = UDim2.new(0.5, -110, 0, -80)
        tpToastSub.Text = tostring(itemName or "?").." ["..tostring(method or "?").."]"
        TweenSvc:Create(tpToast, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
            {Position = UDim2.new(0.5, -110, 0, 24)}):Play()
        task.delay(1.6, function()
            pcall(function()
                TweenSvc:Create(tpToast, TweenInfo.new(0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.In),
                    {Position = UDim2.new(0.5, -110, 0, -80), BackgroundTransparency = 1}):Play()
                task.wait(0.35)
                tpToast.Visible = false
            end)
        end)
    end)
end

-- LOADING overlay
local loadOverlay = mk("Frame", {
    Size = UDim2.new(1, 0, 1, 0), Position = UDim2.new(0, 0, 0, 0),
    BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.4,
    BorderSizePixel = 0, ZIndex = 200, Visible = false,
}, gui)
local loadCard = mk("Frame", {
    Size = UDim2.new(0, 380, 0, 230), Position = UDim2.new(0.5, -190, 0.5, -115),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, ZIndex = 201,
}, loadOverlay)
round(loadCard, 16); stroke(loadCard, C.accent, 2, 0)
local loadAccent = mk("Frame", { Size = UDim2.new(1, -8, 0, 4), Position = UDim2.new(0, 4, 0, 4),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 202 }, loadCard)
round(loadAccent, 2); gradTri(loadAccent, C.accent, C.neon, C.cyan, 0)
local loadIcon = mk("TextLabel", { Size = UDim2.new(0, 50, 0, 50), Position = UDim2.new(0, 20, 0, 24),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "🔍",
    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 26,
    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 203 }, loadCard)
round(loadIcon, 12); gradTri(loadIcon, C.accent, C.neon, C.accent2, 135)
local loadTitle = mk("TextLabel", { Size = UDim2.new(1, -90, 0, 26), Position = UDim2.new(0, 82, 0, 26),
    BackgroundTransparency = 1, Text = "Сканирую...",
    TextColor3 = C.text, Font = Enum.Font.GothamBlack, TextSize = 18,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)
mk("TextLabel", { Size = UDim2.new(1, -90, 0, 16), Position = UDim2.new(0, 82, 0, 52),
    BackgroundTransparency = 1, Text = "весь workspace",
    TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)
local loadProgBg = mk("Frame", { Size = UDim2.new(1, -40, 0, 10), Position = UDim2.new(0, 20, 0, 100),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 203 }, loadCard)
round(loadProgBg, 5)
local loadProgFill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.green,
    BorderSizePixel = 0, ZIndex = 204 }, loadProgBg)
round(loadProgFill, 5); gradTri(loadProgFill, C.green, C.cyan, C.accent, 0)
local loadCount = mk("TextLabel", { Size = UDim2.new(1, -40, 0, 20), Position = UDim2.new(0, 20, 0, 120),
    BackgroundTransparency = 1, Text = "0 / 0",
    TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)
local loadFound = mk("TextLabel", { Size = UDim2.new(1, -40, 0, 20), Position = UDim2.new(0, 20, 0, 140),
    BackgroundTransparency = 1, Text = "Найдено: 0",
    TextColor3 = C.gold, Font = Enum.Font.GothamBold, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)
local loadKindBreakdown = mk("TextLabel", { Size = UDim2.new(1, -40, 0, 18), Position = UDim2.new(0, 20, 0, 162),
    BackgroundTransparency = 1, Text = "",
    TextColor3 = C.cyan, Font = Enum.Font.GothamMedium, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)
local loadSpeed = mk("TextLabel", { Size = UDim2.new(1, -40, 0, 16), Position = UDim2.new(0, 20, 0, 182),
    BackgroundTransparency = 1, Text = "",
    TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)

local function showLoadOverlay()
    pcall(function()
        loadOverlay.Visible = true
        loadOverlay.BackgroundTransparency = 0.4
        loadProgFill.Size = UDim2.new(0, 0, 1, 0)
        loadCount.Text = "0 / 0"
        loadFound.Text = "Найдено: 0"
        loadKindBreakdown.Text = ""
        loadSpeed.Text = ""
        loadTitle.Text = "Сканирую..."
    end)
end

local function updateLoadProgress(i, total, found)
    pcall(function()
        local pct = total > 0 and (i/total) or 0
        loadProgFill.Size = UDim2.new(pct, 0, 1, 0)
        loadCount.Text = ("%d / %d  (%.0f%%)"):format(i, total, pct*100)
        loadFound.Text = ("Найдено: %d"):format(found)
        local bk = S.ScanStats.byKind
        loadKindBreakdown.Text = ("🥚 %d · 🔘 %d · 👆 %d · 🛠 %d"):format(
            bk.egg or 0, bk.prompt or 0, bk.click or 0, bk.tool or 0)
        if i > 0 and S.ScanStats._scanStart then
            local elapsed = math.max(0.1, tick() - S.ScanStats._scanStart)
            loadSpeed.Text = ("%d/сек"):format(math.floor(i/elapsed))
        end
    end)
end

local function hideLoadOverlay()
    pcall(function()
        loadTitle.Text = "Готово!"
        loadIcon.Text = "✓"
        loadIcon.BackgroundColor3 = C.green
        task.wait(0.4)
        tween(loadOverlay, TweenInfo.new(0.25), {BackgroundTransparency = 1})
        task.wait(0.3)
        loadOverlay.Visible = false
        loadTitle.Text = "Сканирую..."
        loadIcon.Text = "🔍"
        loadIcon.BackgroundColor3 = C.accent
    end)
end

local WIN_W, WIN_H = 480, 740
local COMP_W, COMP_H = 420, 640
local COLL_W, COLL_H = 280, 54

local win = mk("Frame", { Size = UDim2.new(0, WIN_W, 0, WIN_H),
    Position = UDim2.new(0.5, -WIN_W/2, 0.5, -WIN_H/2),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true, ClipsDescendants = true, ZIndex = 1 }, gui)
round(win, 16); stroke(win, C.border, 1, 0.2)
local glow1 = mk("Frame", { Size = UDim2.new(1, 24, 1, 24), Position = UDim2.new(0, -12, 0, -12),
    BackgroundColor3 = C.accent, BackgroundTransparency = 0.92, BorderSizePixel = 0, ZIndex = 0 }, gui)
round(glow1, 20)

local header = mk("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = C.card,
    BorderSizePixel = 0, ZIndex = 2 }, win)
round(header, 16)
mk("Frame", { Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 1, -26),
    BackgroundColor3 = C.card, BorderSizePixel = 0, ZIndex = 2 }, header)
local accentBar = mk("Frame", { Size = UDim2.new(1, -4, 0, 3), Position = UDim2.new(0, 2, 0, 0),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 5 }, header)
round(accentBar, 2); gradTri(accentBar, C.accent, C.neon, C.cyan, 0)

local logoF = mk("Frame", { Size = UDim2.new(0, 36, 0, 36), Position = UDim2.new(0, 12, 0, 10),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 3 }, header)
round(logoF, 10); gradTri(logoF, C.accent, C.neon, C.accent2, 135)
task.spawn(function()
    while win.Parent do
        pcall(function()
            tween(logoF, TweenInfo.new(1.5, Enum.EasingStyle.Sine), {BackgroundColor3 = C.neon})
            task.wait(1.5)
            tween(logoF, TweenInfo.new(1.5, Enum.EasingStyle.Sine), {BackgroundColor3 = C.accent2})
            task.wait(1.5)
        end)
    end
end)
mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "K",
    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 20, ZIndex = 4 }, logoF)

local titleL = mk("TextLabel", { Size = UDim2.new(0, 260, 0, 20), Position = UDim2.new(0, 58, 0, 8),
    BackgroundTransparency = 1, Text = "KAISAR",
    TextColor3 = C.text, Font = Enum.Font.GothamBlack, TextSize = 17,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)
local tg = Instance.new("UIGradient")
tg.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, C.text),
    ColorSequenceKeypoint.new(0.5, C.neon),
    ColorSequenceKeypoint.new(1, C.cyan),
})
tg.Parent = titleL

local verBadge = mk("TextLabel", { Size = UDim2.new(0, 40, 0, 14), Position = UDim2.new(0, 118, 0, 12),
    BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "v38",
    TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, header)
round(verBadge, 4)

local headerSub = mk("TextLabel", { Size = UDim2.new(0, 340, 0, 12), Position = UDim2.new(0, 58, 0, 30),
    BackgroundTransparency = 1, Text = "E-hold · TP-on-tool · весь список",
    TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)

local statusL = mk("TextLabel", { Size = UDim2.new(0, 220, 0, 16), Position = UDim2.new(0, 12, 0.5, -8),
    BackgroundTransparency = 1, Text = "idle",
    TextColor3 = C.cyan, Font = Enum.Font.GothamBold, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left, Visible = false, ZIndex = 3 }, header)

local setMinimized

local function mkHeaderBtn(text, x, col, cb)
    local b = mk("TextButton", { Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(1, x, 0.5, -13),
        BackgroundColor3 = C.card2, BorderSizePixel = 0, Text = text,
        TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 12,
        AutoButtonColor = false, Active = true, ZIndex = 4 }, header)
    round(b, 7); stroke(b, C.border, 1)
    b.MouseEnter:Connect(function() pcall(function()
        tween(b, TweenInfo.new(0.15), {BackgroundColor3 = C.hover}); stroke(b, col, 1)
    end) end)
    b.MouseLeave:Connect(function() pcall(function()
        tween(b, TweenInfo.new(0.15), {BackgroundColor3 = C.card2})
    end) end)
    b.MouseButton1Click:Connect(function() pcall(cb) end)
    return b
end
mkHeaderBtn("◇", -92, C.accent, function()
    S.CompactUI = not S.CompactUI; saveCfg()
    if not S.Minimized then
        win.Size = S.CompactUI and UDim2.new(0, COMP_W, 0, COMP_H) or UDim2.new(0, WIN_W, 0, WIN_H)
    end
end)
local minBtn = mkHeaderBtn("−", -60, C.cyan, function() setMinimized(not S.Minimized) end)
local closeBtn = mkHeaderBtn("✕", -30, C.red, function() saveCfg(); saveSelected(); gui:Destroy() end)
closeBtn.BackgroundColor3 = C.red

local progBg = mk("Frame", { Size = UDim2.new(1, -20, 0, 4), Position = UDim2.new(0, 10, 0, 52),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 3 }, header)
round(progBg, 2)
local progressBar = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.green,
    BorderSizePixel = 0, ZIndex = 4 }, progBg)
round(progressBar, 2); gradTri(progressBar, C.green, C.cyan, C.accent, 0)

local TAB_COUNT = 2
local tabBar = mk("Frame", { Size = UDim2.new(1, -20, 0, 36), Position = UDim2.new(0, 10, 0, 64),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 2 }, win)
round(tabBar, 10); stroke(tabBar, C.border, 1, 0.4)
pad(tabBar, 4)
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
            if k==name then
                tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.accent, TextColor3 = Color3.new(1,1,1)})
            else
                tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.card2, TextColor3 = C.text2})
            end
        end)
    end
end

local function addTab(name, label, icon)
    local btn = mk("TextButton", { Size = UDim2.new(1/TAB_COUNT, -2, 1, 0),
        BackgroundColor3 = C.card2, BorderSizePixel = 0,
        Text = (icon or "").." "..label, TextColor3 = C.text2,
        Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false,
        Active = true, ZIndex = 3 }, tabBar)
    round(btn, 7)
    btn.MouseEnter:Connect(function() pcall(function()
        if S.ActiveTab ~= name then tween(btn, TweenInfo.new(0.15), {BackgroundColor3 = C.hover}) end
    end) end)
    btn.MouseLeave:Connect(function() pcall(function()
        if S.ActiveTab ~= name then tween(btn, TweenInfo.new(0.15), {BackgroundColor3 = C.card2}) end
    end) end)
    btn.MouseButton1Click:Connect(function() switchTab(name) end)
    tabButtons[name] = btn
    local sf = makeScroll(); tabFrames[name] = sf
    return sf
end

local tabFarm = addTab("farm", "Фарм", "🔍")
local tabSettings = addTab("settings", "Настройки", "⚙")

setMinimized = function(v)
    S.Minimized = v
    if v then
        tween(win, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, COLL_W, 0, COLL_H)})
        contentHost.Visible = false; tabBar.Visible = false
        logoF.Visible = false; titleL.Visible = false; verBadge.Visible = false
        headerSub.Visible = false; progBg.Visible = false
        statusL.Visible = true; minBtn.Text = "+"
    else
        tween(win, TweenInfo.new(0.25, Enum.EasingStyle.Quart),
            {Size = S.CompactUI and UDim2.new(0, COMP_W, 0, COMP_H) or UDim2.new(0, WIN_W, 0, WIN_H)})
        contentHost.Visible = true; tabBar.Visible = true
        logoF.Visible = true; titleL.Visible = true; verBadge.Visible = true
        headerSub.Visible = true; progBg.Visible = true
        statusL.Visible = false; minBtn.Text = "−"
    end
end

do
    local drag, ds, sp = false, nil, nil
    header.InputBegan:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.MouseButton1 then drag=true; ds=i.Position; sp=win.Position end
    end)
    UIS.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then drag=false end end)
    UIS.InputChanged:Connect(function(i)
        if drag and i.UserInputType==Enum.UserInputType.MouseMovement then
            local d = i.Position - ds
            win.Position = UDim2.new(sp.X.Scale, sp.X.Offset+d.X, sp.Y.Scale, sp.Y.Offset+d.Y)
        end
    end)
end

local SEC_H, TOG_H, SLD_H, BTN_H = 26, 38, 46, 34

local function section(parent, txt, icon, order, col)
    local f = mk("Frame", { Size = UDim2.new(1,0,0,SEC_H), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(f, 8); stroke(f, C.border2, 1, 0.5)
    local bar = mk("Frame", { Size = UDim2.new(0, 4, 0, 14), Position = UDim2.new(0, 10, 0.5, -7),
        BackgroundColor3 = col or C.accent, BorderSizePixel = 0, ZIndex = 4 }, f)
    round(bar, 2); grad(bar, col or C.accent, C.cyan, 90)
    mk("TextLabel", { Size = UDim2.new(1, -28, 1, 0), Position = UDim2.new(0, 22, 0, 0),
        BackgroundTransparency = 1, Text = (icon and icon.."  " or "")..txt,
        TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, f)
end

local function toggle(parent, label, init, cb, order)
    local card = mk("Frame", { Size = UDim2.new(1,0,0,TOG_H), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(card, 8); stroke(card, C.border, 1, 0.3)
    mk("TextLabel", { Size = UDim2.new(1,-72,1,0), Position = UDim2.new(0, 14, 0, 0),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, card)
    local track = mk("Frame", { Size = UDim2.new(0, 42, 0, 22), Position = UDim2.new(1,-52,0.5,-11),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, card)
    round(track, 11); local trSt = stroke(track, C.border2, 1, 0.4)
    local knob = mk("Frame", { Size = UDim2.new(0, 16, 0, 16), Position = UDim2.new(0, 3, 0.5, -8),
        BackgroundColor3 = C.dim, BorderSizePixel = 0, ZIndex = 5 }, track)
    round(knob, 8)
    local click = mk("TextButton", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1,
        Text = "", Active = true, ZIndex = 6 }, card)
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
    render()
    click.MouseButton1Click:Connect(function() st.Set(not st.Value) end)
    return st
end

local function slider(parent, label, minv, maxv, def, cb, order, decimals)
    decimals = decimals or 0
    local card = mk("Frame", { Size = UDim2.new(1,0,0,SLD_H), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(card, 8); stroke(card, C.border, 1, 0.3)
    mk("TextLabel", { Size = UDim2.new(1,-90,0,14), Position = UDim2.new(0, 14, 0, 4),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text2,
        Font = Enum.Font.GothamSemibold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, card)
    local vlbl = mk("TextLabel", { Size = UDim2.new(0, 76, 0, 14), Position = UDim2.new(1,-90,0,4),
        BackgroundTransparency = 1, Text = "", TextColor3 = C.cyan,
        Font = Enum.Font.GothamBlack, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4 }, card)
    local track = mk("Frame", { Size = UDim2.new(1,-28,0,5), Position = UDim2.new(0, 14, 0, 28),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, card)
    round(track, 3)
    local fill = mk("Frame", { Size = UDim2.new(0,0,1,0), BackgroundColor3 = C.accent,
        BorderSizePixel = 0, ZIndex = 5 }, track)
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
        st.Value = val
        fill.Size = UDim2.new(pct,0,1,0); knob.Position = UDim2.new(pct,-6,0.5,-6)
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
    local b = mk("TextButton", { Size = UDim2.new(1,0,0,height or BTN_H), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, Text = label, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false,
        Active = true, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(b, 8); stroke(b, C.border, 1, 0.3)
    if color then
        b.BackgroundColor3 = color
        b.BackgroundTransparency = 0.85
        b.TextColor3 = Color3.new(1,1,1)
        local g = mk("Frame", { Size = UDim2.new(1,0,1,0), BackgroundColor3 = color,
            BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 2 }, b)
        round(g, 8); grad(g, color, C.accent2, 0)
    end
    b.MouseEnter:Connect(function() pcall(function()
        tween(b, TweenInfo.new(0.15), {BackgroundTransparency = color and 0.7 or 0})
    end) end)
    b.MouseLeave:Connect(function() pcall(function()
        tween(b, TweenInfo.new(0.15), {BackgroundTransparency = color and 0.85 or 0})
    end) end)
    b.MouseButton1Click:Connect(function() pcall(cb) end)
    return b
end

local function badge(parent, text, color, order, height)
    local l = mk("TextLabel", { Size = UDim2.new(1,0,0,height or 24), BackgroundColor3 = C.bgDeep,
        BorderSizePixel = 0, Text = text, TextColor3 = color or C.cyan,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center,
        LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(l, 7)
    stroke(l, color or C.cyan, 1, 0.5)
    pad(l, 4)
    return l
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
        Font = Enum.Font.GothamSemibold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, ZIndex = 22 }, c)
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
end

local updItemList, updateStatusBadge, updSpawnBadge, updateSelectedCount

-- FARM TAB
local ord = 1
section(tabFarm, "Спавн", "🏠", ord, C.accent); ord = ord + 1
local spawnBadge = badge(tabFarm, "📍 не задан", C.dim, ord); ord = ord + 1
updSpawnBadge = function()
    if S.SpawnPos then
        spawnBadge.Text = ("📍 %.0f, %.0f, %.0f"):format(S.SpawnPos.X, S.SpawnPos.Y, S.SpawnPos.Z)
        spawnBadge.TextColor3 = C.green
        local s = spawnBadge:FindFirstChildOfClass("UIStroke")
        if s then pcall(function() s.Color = C.green end) end
    else
        spawnBadge.Text = "📍 не задан — нажми Запомнить"
        spawnBadge.TextColor3 = C.dim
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
        BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = text,
        TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 10,
        AutoButtonColor = false, Active = true, ZIndex = 4 }, spawnRow)
    round(b, 7); stroke(b, col, 1, 0.3)
    b.MouseButton1Click:Connect(function() pcall(cb) end)
    return b
end
mkSpawnBtn("📍 Запомнить", C.accent2, function()
    if rememberSpawn() then updSpawnBadge(); notify("Спавн сохранён", C.green) end
end)
mkSpawnBtn("🎯 Найти", C.accent, function()
    if autoSpawn() then updSpawnBadge(); notify("SpawnLocation найден", C.green) else notify("SpawnLocation нет", C.gold) end
end)
mkSpawnBtn("↩ На спавн [L]", C.cyan, function()
    if instantSpawnTP("manual") then notify("На спавне", C.cyan) else notify("Спавн не задан", C.gold) end
end)

section(tabFarm, "Сканер", "🔍", ord, C.neon); ord = ord + 1
slider(tabFarm, "Радиус (м)", 1000, 500000, S.ScanRange, function(v)
    S.ScanRange = math.floor(v); saveCfg()
end, ord); ord = ord + 1

local doScan
doScan = function()
    if S.ScanStats.lastScanProgress > 0 and S.ScanStats.lastScanProgress < S.ScanStats.lastScanTotal then
        notify("Скан уже идёт", C.gold); return
    end
    showLoadOverlay()
    S.ScanStats._scanStart = tick()
    task.spawn(function()
        local n = scanAllProgressive(function(i, total, found)
            updateLoadProgress(i, total, found)
        end)
        hideLoadOverlay()
        updItemList()
        updateStatusBadge()
        updateSelectedCount()
        local bk = S.ScanStats.byKind
        notify(("Найдено %d: 🥚%d 🔘%d 👆%d 🛠%d"):format(n, bk.egg, bk.prompt, bk.click, bk.tool),
            n > 0 and C.green or C.gold)
    end)
end

button(tabFarm, "🔍  Сканировать всё [F3]", C.accent, doScan, ord); ord = ord + 1

local statusBadge = badge(tabFarm, "Нажми Сканировать", C.dim, ord, 22); ord = ord + 1

updateStatusBadge = function()
    if S.Auto then
        statusBadge.Text = ("⚙ Идёт: %d ✓ / %d ✗"):format(S.Total, S.Fail)
        statusBadge.TextColor3 = C.cyan
    elseif #S.Items > 0 then
        local bk = S.ScanStats.byKind
        statusBadge.Text = ("Всего %d · 🥚%d 🔘%d 👆%d 🛠%d"):format(#S.Items, bk.egg, bk.prompt, bk.click, bk.tool)
        statusBadge.TextColor3 = C.green
    else
        statusBadge.Text = "Нажми Сканировать"
        statusBadge.TextColor3 = C.dim
    end
end

-- ВЫБОР
section(tabFarm, "Выбор", "✓", ord, C.green); ord = ord + 1
local selCountBadge = badge(tabFarm, "Выбрано: 0", C.cyan, ord, 22); ord = ord + 1
updateSelectedCount = function()
    local total = #S.Items
    local count = 0
    for _, item in ipairs(S.Items) do
        if S.Selected[item.key] then count = count + 1 end
    end
    if total == 0 then
        selCountBadge.Text = "Выбрано: 0 / 0"
        selCountBadge.TextColor3 = C.dim
    else
        selCountBadge.Text = ("Выбрано: %d / %d"):format(count, total)
        selCountBadge.TextColor3 = count > 0 and C.green or C.gold
    end
end

local selRow1 = mk("Frame", { Size = UDim2.new(1,0,0,30), BackgroundTransparency = 1,
    LayoutOrder = ord, ZIndex = 3 }, tabFarm)
ord = ord + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center }, selRow1)

local selRow2 = mk("Frame", { Size = UDim2.new(1,0,0,30), BackgroundTransparency = 1,
    LayoutOrder = ord, ZIndex = 3 }, tabFarm)
ord = ord + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center }, selRow2)

local function mkSelBtn(parent, text, col, cb, width)
    local b = mk("TextButton", { Size = UDim2.new(width or 1/2, -3, 1, 0), BackgroundColor3 = col,
        BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = text,
        TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 10,
        AutoButtonColor = false, Active = true, ZIndex = 4 }, parent)
    round(b, 7); stroke(b, col, 1, 0.3)
    b.MouseButton1Click:Connect(function() pcall(cb) end)
    return b
end

mkSelBtn(selRow1, "✓ Всё", C.green, function()
    for _, item in ipairs(S.Items) do S.Selected[item.key] = true end
    saveSelected(); updItemList(); updateSelectedCount()
    notify("Выбрано всё", C.green)
end)
mkSelBtn(selRow1, "✗ Ничего", C.red, function()
    for _, item in ipairs(S.Items) do S.Selected[item.key] = nil end
    saveSelected(); updItemList(); updateSelectedCount()
    notify("Снято всё", C.red)
end)

mkSelBtn(selRow2, "🥚", KIND_INFO.egg.color, function()
    S.Selected = {}
    for _, item in ipairs(S.Items) do
        if item.kind == "egg" then S.Selected[item.key] = true end
    end
    saveSelected(); updItemList(); updateSelectedCount()
    notify("Только яйца", C.gold)
end, 1/4)
mkSelBtn(selRow2, "🔘", KIND_INFO.prompt.color, function()
    S.Selected = {}
    for _, item in ipairs(S.Items) do
        if item.kind == "prompt" then S.Selected[item.key] = true end
    end
    saveSelected(); updItemList(); updateSelectedCount()
    notify("Только prompts", C.cyan)
end, 1/4)
mkSelBtn(selRow2, "👆", KIND_INFO.click.color, function()
    S.Selected = {}
    for _, item in ipairs(S.Items) do
        if item.kind == "click" then S.Selected[item.key] = true end
    end
    saveSelected(); updItemList(); updateSelectedCount()
    notify("Только clicks", C.accent)
end, 1/4)
mkSelBtn(selRow2, "🛠", KIND_INFO.tool.color, function()
    S.Selected = {}
    for _, item in ipairs(S.Items) do
        if item.kind == "tool" then S.Selected[item.key] = true end
    end
    saveSelected(); updItemList(); updateSelectedCount()
    notify("Только tools", C.green)
end, 1/4)

section(tabFarm, "Список (клик = выбрать)", "📋", ord, C.gold); ord = ord + 1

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
        local e = mk("Frame", { Size = UDim2.new(1,0,0,40), BackgroundColor3 = C.card2,
            BorderSizePixel = 0, ZIndex = 4 }, listScroll)
        round(e, 6)
        mk("TextLabel", { Size = UDim2.new(1,-16,1,0), Position = UDim2.new(0,10,0,0),
            BackgroundTransparency = 1, Text = "Пусто — нажми Сканировать",
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, e)
        return
    end
    -- БЕЗ лимита: показываем ВСЁ
    for i, item in ipairs(S.Items) do
        local taken = S.Progress[item.key] == true
        local selected = S.Selected[item.key] == true
        local kInfo = KIND_INFO[item.kind] or KIND_INFO.egg

        local row = mk("Frame", { Size = UDim2.new(1,0,0,34), BackgroundColor3 = C.card2,
            BorderSizePixel = 0, ZIndex = 4 }, listScroll)
        round(row, 6)
        local rowStroke = stroke(row, selected and kInfo.color or C.border, 1, selected and 0 or 0.5)

        local cbox = mk("Frame", { Size = UDim2.new(0, 22, 0, 22), Position = UDim2.new(0, 6, 0.5, -11),
            BackgroundColor3 = selected and C.green or C.bgDeep,
            BackgroundTransparency = selected and 0 or 0.3,
            BorderSizePixel = 0, ZIndex = 5 }, row)
        round(cbox, 5); stroke(cbox, selected and C.green or C.border2, 1, 0.3)
        if selected then
            mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "✓",
                TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 14,
                TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, cbox)
        end

        local iconBg = mk("Frame", { Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(0, 32, 0.5, -13),
            BackgroundColor3 = kInfo.color, BackgroundTransparency = 0.8,
            BorderSizePixel = 0, ZIndex = 5 }, row)
        round(iconBg, 6)
        mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = kInfo.icon,
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, iconBg)

        if taken then
            mk("TextLabel", { Size = UDim2.new(0, 14, 1, 0), Position = UDim2.new(0, 60, 0, 0),
                BackgroundTransparency = 1, Text = "✓",
                TextColor3 = C.green, Font = Enum.Font.GothamBlack, TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5 }, row)
        end

        local nameX = taken and 76 or 60
        mk("TextLabel", { Size = UDim2.new(1, -320, 0, 16), Position = UDim2.new(0, nameX, 0, 2),
            BackgroundTransparency = 1, Text = item.name,
            TextColor3 = taken and C.green or (selected and C.text or C.text2),
            Font = Enum.Font.GothamSemibold, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)

        local subtitle = item.kind
        if item.action and item.action ~= "" then subtitle = subtitle.." · "..item.action end
        mk("TextLabel", { Size = UDim2.new(1, -320, 0, 12), Position = UDim2.new(0, nameX, 0, 18),
            BackgroundTransparency = 1, Text = subtitle,
            TextColor3 = kInfo.color, Font = Enum.Font.GothamMedium, TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, row)

        mk("TextLabel", { Size = UDim2.new(0, 44, 1, 0), Position = UDim2.new(1, -176, 0, 0),
            BackgroundTransparency = 1, Text = ("%.0fm"):format(item.dist),
            TextColor3 = C.cyan, Font = Enum.Font.GothamBold, TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 }, row)

        local btnTP = mk("TextButton", { Size = UDim2.new(0, 34, 0, 22), Position = UDim2.new(1, -128, 0.5, -11),
            BackgroundColor3 = C.cyan, BackgroundTransparency = 0.85,
            BorderSizePixel = 0, Text = "📡",
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 12,
            AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
        round(btnTP, 5); stroke(btnTP, C.cyan, 1, 0.3)
        btnTP.MouseEnter:Connect(function() pcall(function()
            tween(btnTP, TweenInfo.new(0.15), {BackgroundTransparency = 0.6})
        end) end)
        btnTP.MouseLeave:Connect(function() pcall(function()
            tween(btnTP, TweenInfo.new(0.15), {BackgroundTransparency = 0.85})
        end) end)
        btnTP.MouseButton1Click:Connect(function()
            if not item.obj or not item.obj.Parent then notify("Объект исчез", C.gold); return end
            task.spawn(function()
                sound(SFX.tp)
                local okTP = tpTo(item.pos + Vector3.new(0, 2, 0), true)
                if okTP then
                    log(("📡 TP → %s"):format(item.name), C.cyan)
                    notify(("TP: %s"):format(item.name), C.cyan)
                else
                    log(("📡 TP fail: %s"):format(item.name), C.red)
                    notify("TP fail", C.red)
                end
            end)
        end)

        local btn = mk("TextButton", { Size = UDim2.new(0, 54, 0, 22), Position = UDim2.new(1, -90, 0.5, -11),
            BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "Взять",
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9,
            AutoButtonColor = false, Active = true, ZIndex = 5 }, row)
        round(btn, 5)
        btn.MouseButton1Click:Connect(function()
            if S.Auto then notify("Уже идёт", C.gold); return end
            if not item.obj or not item.obj.Parent then notify("Уже взято", C.gold); return end
            task.spawn(function()
                if not S.SpawnPos then notify("Спавн не задан — жми 📍", C.gold); return end
                log(("Вручную → %s"):format(item.name), C.cyan)
                pcall(function()
                    local oldColor = row.BackgroundColor3
                    row.BackgroundColor3 = C.accent2
                    tween(row, TweenInfo.new(0.3), {BackgroundColor3 = oldColor})
                end)
                stealOne(item, holdBarFrame, holdBarFill)
                updItemList(); updateStatusBadge(); updateSelectedCount()
            end)
        end)

        local rowClick = mk("TextButton", { Size = UDim2.new(1, -180, 1, 0), Position = UDim2.new(0, 0, 0, 0),
            BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 4 }, row)
        rowClick.MouseButton1Click:Connect(function()
            local cur = S.Selected[item.key] == true
            S.Selected[item.key] = (not cur) or nil
            saveSelected()
            pcall(function()
                cbox.BackgroundColor3 = (not cur) and C.green or C.bgDeep
                cbox.BackgroundTransparency = (not cur) and 0 or 0.3
                if not cur then
                    local check = cbox:FindFirstChildWhichIsA("TextLabel")
                    if not check then
                        mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "✓",
                            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 14,
                            TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }, cbox)
                    end
                else
                    local check = cbox:FindFirstChildWhichIsA("TextLabel")
                    if check then check:Destroy() end
                end
                rowStroke.Color = (not cur) and kInfo.color or C.border
                rowStroke.Transparency = (not cur) and 0 or 0.5
            end)
            updateSelectedCount()
        end)
    end
end

section(tabFarm, "Сбор", "🚀", ord, C.green); ord = ord + 1

button(tabFarm, "✅  СОБРАТЬ ВЫБРАННОЕ", C.green, function()
    if S.Auto then notify("Уже идёт", C.gold); return end
    if not S.SpawnPos then notify("Спавн не задан — нажми 📍", C.gold); return end

    local queue = {}
    for _, item in ipairs(S.Items) do
        if S.Selected[item.key] and item.obj and item.obj.Parent and not S.Progress[item.key] then
            table.insert(queue, item)
        end
    end
    if #queue == 0 then
        notify("Ничего не выбрано — отметь галочками", C.gold)
        return
    end

    S.Auto = true; S.Total = 0; S.Fail = 0
    S.ScanStats.tpBackCount = 0
    S.ScanStats.tpWatcherCount = 0
    S.ScanStats.tpEndCount = 0
    if updateStatusBadge then updateStatusBadge() end
    local total = #queue
    log(("═══ Собираю %d · E-hold → TP ═══"):format(total), C.accent)

    S.AutoThread = task.spawn(function()
        for i, e in ipairs(queue) do
            if not S.Auto then break end
            if not e.obj or not e.obj.Parent then
                log(("skip %s (gone)"):format(e.name), C.dim)
            else
                pcall(function()
                    progressBar.Size = UDim2.new(i/total, 0, 1, 0)
                    if statusBadge then
                        statusBadge.Text = ("⚙ %d/%d · %s"):format(i, total, e.name)
                    end
                end)
                local kInfo = KIND_INFO[e.kind] or KIND_INFO.egg
                log(("%d/%d %s %s (%.0fm)"):format(i, total, kInfo.icon, e.name, e.dist), C.cyan)
                stealOne(e, holdBarFrame, holdBarFill)
            end
        end
        log(("═══ Готово: %d ✓ / %d ✗ ═══"):format(S.Total, S.Fail), C.accent)
        log(("   TP: watcher=%d · end=%d"):format(S.ScanStats.tpWatcherCount, S.ScanStats.tpEndCount), C.cyan)
        S.Auto = false; S.AutoThread = nil
        if updateStatusBadge then updateStatusBadge() end
        pcall(function()
            notify(("Готово: %d ✓ / %d ✗"):format(S.Total, S.Fail),
                S.Fail == 0 and C.green or C.gold)
        end)
    end)
end, ord, 50); ord = ord + 1

button(tabFarm, "⏹  СТОП [F2]", C.red, function()
    stopSteal()
    if updateStatusBadge then updateStatusBadge() end
end, ord, 36); ord = ord + 1

section(tabFarm, "Лог", "📜", ord, C.cyan); ord = ord + 1
logLbl = mk("TextLabel", { Size = UDim2.new(1,0,0,80), BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0, Text = "Жду...", TextColor3 = C.text,
    Font = Enum.Font.Code, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, RichText = true,
    LayoutOrder = ord, ZIndex = 3 }, tabFarm)
round(logLbl, 8); stroke(logLbl, C.border, 1, 0.5); pad(logLbl, 6)
ord = ord + 1

-- SETTINGS
ord = 1
section(tabSettings, "Скорость", "⚡", ord, C.gold); ord = ord + 1
toggle(tabSettings, "Speedhack", S.Speed.on, function(on)
    setSpeed(on, (speedSlider and speedSlider.Value) or S.Speed.val); saveCfg()
end, ord); ord = ord + 1
local speedSlider = slider(tabSettings, "WalkSpeed", 16, 1000, S.Speed.val, function(v)
    S.Speed.val = math.floor(v)
    if S.Speed.on then setSpeed(true, S.Speed.val) end
    saveCfg()
end, ord); ord = ord + 1

section(tabSettings, "Прыжок", "🦘", ord, C.cyan); ord = ord + 1
toggle(tabSettings, "Jumphack", S.Jump.on, function(on)
    setJump(on, (jumpSlider and jumpSlider.Value) or S.Jump.val); saveCfg()
end, ord); ord = ord + 1
local jumpSlider = slider(tabSettings, "JumpPower", 50, 1000, S.Jump.val, function(v)
    S.Jump.val = math.floor(v)
    if S.Jump.on then setJump(true, S.Jump.val) end
    saveCfg()
end, ord); ord = ord + 1

section(tabSettings, "Здоровье", "❤", ord, C.red); ord = ord + 1
toggle(tabSettings, "Godmode", S.God, function(on)
    S.God = on; saveCfg()
    if on then startGod() else stopGod() end
end, ord); ord = ord + 1

section(tabSettings, "Утилиты", "🛡", ord, C.accent); ord = ord + 1
toggle(tabSettings, "AFK-мод", S.AFK, function(on)
    S.AFK = on; saveCfg()
    if on then startAFK() else stopAFK() end
end, ord); ord = ord + 1

section(tabSettings, "Grab тюнинг", "🎯", ord, C.neon); ord = ord + 1
slider(tabSettings, "Grab timeout (с)", 3, 20, S.GrabTimeout, function(v)
    S.GrabTimeout = math.floor(v); saveCfg()
end, ord); ord = ord + 1
slider(tabSettings, "Макс HoldDuration (с)", 1, 30, S.MaxHoldDuration, function(v)
    S.MaxHoldDuration = math.floor(v); saveCfg()
end, ord); ord = ord + 1
slider(tabSettings, "Пауза на спавне (с)", 0, 2, S.PostReturnDelay, function(v)
    S.PostReturnDelay = v; saveCfg()
end, ord, 2); ord = ord + 1

button(tabSettings, "🧹 Сброс прогресса", C.red, function()
    S.Progress = {}
    saveProg(); updItemList(); updateStatusBadge(); updateSelectedCount()
    notify("Прогресс сброшен", C.red)
end, ord); ord = ord + 1

badge(tabSettings, ("Executor: "..executorName()):sub(1, 40), C.dim, ord, 22)
ord = ord + 1

-- HOTKEYS
UIS.InputBegan:Connect(function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode.F1 then pcall(function() setMinimized(not S.Minimized) end) end
    if i.KeyCode == Enum.KeyCode.F2 then pcall(function() stopSteal(); updateStatusBadge() end) end
    if i.KeyCode == Enum.KeyCode.F3 then pcall(doScan) end
    if i.KeyCode == Enum.KeyCode.F4 then pcall(function() switchTab("farm") end) end
    if i.KeyCode == Enum.KeyCode.F5 then pcall(function() switchTab("settings") end) end
    if i.KeyCode == Enum.KeyCode.L then pcall(function()
        if not S.SpawnPos then notify("Спавн не задан — жми 📍", C.gold); return end
        if instantSpawnTP("L") then log("⌨ L → спавн", C.cyan) end
    end) end
end)

if S.Speed.on then task.delay(0.3, function() setSpeed(true, S.Speed.val) end) end
if S.Jump.on then task.delay(0.3, function() setJump(true, S.Jump.val) end) end

win.Size = UDim2.new(0, 0, 0, 0)
tween(win, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
    {Size = S.CompactUI and UDim2.new(0, COMP_W, 0, COMP_H) or UDim2.new(0, WIN_W, 0, WIN_H)})

switchTab("farm")
updItemList()
updateStatusBadge()
updateSelectedCount()
notify("Kaisar v38 · E-hold с прогресс-баром", C.green)
log("⌨ F1 свернуть · F2 стоп · F3 скан · F4/F5 табы · L → спавн", C.cyan)

task.delay(1.2, function()
    pcall(function()
        showLoadOverlay()
        S.ScanStats._scanStart = tick()
        local n = scanAllProgressive(function(i, total, found)
            updateLoadProgress(i, total, found)
        end)
        if not S.SpawnPos then
            if autoSpawn() then pcall(updSpawnBadge) end
        end
        hideLoadOverlay()
        updItemList()
        updateStatusBadge()
        updateSelectedCount()
        if n > 0 then
            local bk = S.ScanStats.byKind
            notify(("Найдено %d: 🥚%d 🔘%d 👆%d 🛠%d"):format(n, bk.egg, bk.prompt, bk.click, bk.tool), C.green)
            notify("Отметь галочками → СОБРАТЬ", C.cyan)
        else
            notify(("0. Радиус %dм"):format(S.ScanRange), C.gold)
        end
        if not S.SpawnPos then notify("Спавн не найден — жми 📍", C.gold) end
    end)
end)

end)

if ok then
    print("[Kaisar Lite v38] ✓ OK")
else
    warn("[Kaisar Lite v38] FATAL: " .. tostring(err))
    if debug and debug.traceback then warn(debug.traceback()) end
end
