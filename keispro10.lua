-- Luau, Roblox executor, client-side (SOLARA-friendly)
-- Kaisar Lite v58.3 — full (one-shot v2 + 3 TP modes + cleaned UI + reconstructed tabs)
-- CHANGELOG over v58.2:
--   #1 One-shot переведён на оружие: maxToolDamage() максит Damage/Dmg/Power/Attack/Hit
--      в тулзе + hookmetamethod(__namecall) ловит Humanoid:TakeDamage из скриптов оружия
--   #2 Удалена диагностическая панель (diagPanel/diagText) — больше не мешает играть
--   #3 Добавлены кнопки "Запомнить спавн" и "ТП на спавн" прямо под сканером
--   #4 Живой прогресс-бар в шапке во время скана
--   #5 Три режима ТП: instant (мгновенный), run (бегом макс. скорость), fly (полётом макс. скорость)
--   #6 Селектор режима ТП в табе "Фарм"
--   #7 ClickTP использует выбранный режим ТП
--   #8 Дропдаун, tab content и refreshItemList доопределены (исходник был обрезан)
--   #9 Косметика: табы TextSize 11, градиент прогресс-бара мягче, статус при сворачивании живой
--
-- FIXES (reconstructed tail):
--   - refreshItemESP/progressBar объявлены заранее (раньше autoFarmLoop видел nil)
--   - после loadCfg() состояния реально запускаются (applyLoadedState), AFK стартует
--   - TP run/fly больше не телепортируют в конце, скорость адекватная, есть таймаут
--   - ClickTP игнорирует клики по своему GUI
--   - __namecall-хук снимается при cleanup, флаг ставится только после успеха
--   - prompt-ветка grabAndVerify реально проверяет, что промпт исчез
--   - TouchInterest убран (не репликуется на клиент), остался TouchTransmitter
--   - свёрнутая шапка не обрезается, заголовок не наезжает на статус
--   - HOTKEY: Q — мгновенный ТП на спавн (не срабатывает при вводе текста); других хоткеев нет
--   - Тумблеры «Возврат на спавн после сбора» и «Сначала добирать текущую локацию» (TSP-лайт)
--   - Точки (waypoints): сохранить текущую позицию, список, TP/удаление, хранятся в конфиге
--   - Инкрементальный скан: новые объекты подхватываются через DescendantAdded без полного скана
--   - Редизайн: тень окна, градиентная шапка, hover-подсветка, тосты, крупные радиусы и акценты
--   - 5 тем (Nebula / Aurora / Ember / Toxic / Mono), живое переключение в «Админ → Тема», хранится в конфиге
--   - Компактный UI: окно 480×660, шапка 52px, таб-бар 30px, примитивы 24–36px, строки списков 28–30px
--   - Приглушённые палитры без «кислотных» цветов: мягкий текст, тонированные кнопки (фон+цветной текст),
--     пересчёт производных цветов через themeHook при смене темы
--   - Сканер: обход дерева с пропуском поддеревьев (свой персонаж/рюкзак/чужие), дешёвый префильтр,
--     дедуп по ключу, стоп-скан по повторному нажатию, очередь новых объектов во время скана
--   - Сортировка списка: + «новые», + «невзятые», тип/локация с tie-break по дистанции, свежие дистанции
--   - Список предметов показывает ВЕСЬ найденный результат (без лимита 200), отрисовка партиями по 150
--   - Новая вкладка «Ресурсы» (💎): скан валют/энергии/скорости (leaderstats, значения игрока, числовые
--     атрибуты, WalkSpeed/JumpPower, значения с валютными именами в PlayerGui/ReplicatedStorage) и
--     автоматический ползунок на каждое найденное значение; живая синхронизация, фильтр, автопоиск при открытии
--   - «Ресурсы»: после скана показываются ВСЕ найденные значения, у каждого — ползунок И поле ручного ввода
--     любого числа («сколько хочешь»): 1500000 / 1.5m / 2b / 3k / 10к / 2млн; диапазон ползунка расширяется
--     под введённое число, значение применяется к игре сразу (IntValue — с округлением, строковые — строкой)
--   - Автофарм: порядок обхода «дальние сначала» (по умолчанию) / «ближние сначала», бейдж текущей цели
--   - ИСПРАВЛЕНА ОШИБКА СТАРТА «:1: attempt to call a nil value»: главный чанк превышал лимит Lua/Luau
--     в 200 локальных переменных (было ~243) и не компилировался. Самодостаточные секции обёрнуты в
--     do-блоки, наружу вынесены только реально используемые имена; теперь ~160 локалей (запас ~40)

-- ═══════════ RE-INJECT GUARD ═══════════
for _, key in ipairs({ "__KAISAR_V583", "__KAISAR_V582", "__KAISAR_V581", "__KAISAR_V580", "__KAISAR_V570" }) do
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
        _G[key] = nil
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
    Fly={on=false, speed=50, manual=false},
    Noclip={on=false, saved=setmetatable({}, {__mode="k"})},
    Invisible={on=false, saved=setmetatable({}, {__mode="k"})},
    Fullbright={on=false, saved=nil},
    ESPPlayers={on=false, highlights={}, drawings={}},
    ItemESP={on=false, highlights={}, billboards={}, drawings={}},
    Freecam={on=false, savedType=nil, savedCF=nil, pos=nil, rot=nil},
    AntiVoid={on=false}, ClickTP={on=false}, Spectate={on=false, target=nil},
    AntiRagdoll={on=false}, CharScale={on=false, val=1},
    DeepScan=false, SpawnPos=nil,
    TPMode="instant", -- "instant" | "run" | "fly"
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
    Minimized=false, CompactUI=false, ActiveTab="farm", Theme="nebula",
    WinX=0, WinY=0, WinXSaved=false, WinYSaved=false,
    Debug=false,
    AutoFarm={on=false, mode="all", delay=0.15, thread=nil, failed={},
        returnSpawn=true, locationQueue=true, order="far", current=nil},
    Incremental=true, Inc={queue={}, scheduled=false, dirty=false},
    _uidSeq=0, _objIndex=setmetatable({}, {__mode="k"}), _keyIndex={},
    Waypoints={},
    Vals={list={}, query="", rows={}, connIds={}, lastScan=0}, -- вкладка «Ресурсы»: валюты/энергия/скорость
    Hotkeys={spawn="Q"}, -- единственный хоткей: Q — ТП на спавн
    _itemRows = {},
}

_G.__KAISAR_V583 = {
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

-- forward-декларации GUI (нужны раньше, чем создаётся окно)
local gui, tpFlash, tpBurst

-- ═══════════ THEMES ═══════════
local THEME_KEYS = {"bg","bgDeep","card","card2","hover","accent","accent2","neon",
    "cyan","green","red","gold","orange","text","text2","dim","border","border2"}
local THEME_ORDER = {"nebula", "aurora", "ember", "toxic", "mono"}
local THEME_LABELS = { nebula = "Nebula", aurora = "Aurora", ember = "Ember", toxic = "Toxic", mono = "Mono" }
local THEMES = {
    -- Nebula (по умолчанию): приглушённый сумеречный сланец + мягкий лавандово-сиреневый акцент
    nebula = {
        bg=Color3.fromRGB(16,17,24), bgDeep=Color3.fromRGB(11,12,18), card=Color3.fromRGB(23,25,35),
        card2=Color3.fromRGB(30,33,46), hover=Color3.fromRGB(40,44,62),
        accent=Color3.fromRGB(124,134,196), accent2=Color3.fromRGB(176,142,190), neon=Color3.fromRGB(170,178,214),
        cyan=Color3.fromRGB(128,170,190), green=Color3.fromRGB(106,176,144), red=Color3.fromRGB(198,112,120),
        gold=Color3.fromRGB(196,170,108), orange=Color3.fromRGB(196,146,110),
        text=Color3.fromRGB(214,218,230), text2=Color3.fromRGB(150,157,178),
        dim=Color3.fromRGB(110,116,138), border=Color3.fromRGB(40,44,60), border2=Color3.fromRGB(58,64,86),
    },
    aurora = {
        bg=Color3.fromRGB(14,20,26), bgDeep=Color3.fromRGB(9,14,19), card=Color3.fromRGB(20,28,36),
        card2=Color3.fromRGB(27,37,47), hover=Color3.fromRGB(36,48,62),
        accent=Color3.fromRGB(98,158,178), accent2=Color3.fromRGB(112,168,152), neon=Color3.fromRGB(150,200,212),
        cyan=Color3.fromRGB(120,180,196), green=Color3.fromRGB(104,174,142), red=Color3.fromRGB(196,112,118),
        gold=Color3.fromRGB(196,172,110), orange=Color3.fromRGB(196,148,112),
        text=Color3.fromRGB(210,220,228), text2=Color3.fromRGB(146,164,178),
        dim=Color3.fromRGB(108,124,140), border=Color3.fromRGB(36,48,60), border2=Color3.fromRGB(54,70,86),
    },
    ember = {
        bg=Color3.fromRGB(22,17,16), bgDeep=Color3.fromRGB(15,11,10), card=Color3.fromRGB(32,24,22),
        card2=Color3.fromRGB(42,31,28), hover=Color3.fromRGB(56,42,37),
        accent=Color3.fromRGB(196,124,96), accent2=Color3.fromRGB(186,108,122), neon=Color3.fromRGB(216,168,140),
        cyan=Color3.fromRGB(200,168,148), green=Color3.fromRGB(128,174,134), red=Color3.fromRGB(198,110,110),
        gold=Color3.fromRGB(200,172,110), orange=Color3.fromRGB(200,150,108),
        text=Color3.fromRGB(228,218,212), text2=Color3.fromRGB(176,158,148),
        dim=Color3.fromRGB(136,116,106), border=Color3.fromRGB(58,42,36), border2=Color3.fromRGB(82,60,50),
    },
    toxic = {
        bg=Color3.fromRGB(16,21,18), bgDeep=Color3.fromRGB(11,15,12), card=Color3.fromRGB(23,31,26),
        card2=Color3.fromRGB(30,41,34), hover=Color3.fromRGB(40,54,44),
        accent=Color3.fromRGB(112,176,144), accent2=Color3.fromRGB(158,184,104), neon=Color3.fromRGB(176,208,142),
        cyan=Color3.fromRGB(128,184,166), green=Color3.fromRGB(110,178,136), red=Color3.fromRGB(196,112,112),
        gold=Color3.fromRGB(196,172,104), orange=Color3.fromRGB(196,148,108),
        text=Color3.fromRGB(212,224,216), text2=Color3.fromRGB(148,166,154),
        dim=Color3.fromRGB(108,126,114), border=Color3.fromRGB(38,52,42), border2=Color3.fromRGB(56,76,62),
    },
    mono = {
        bg=Color3.fromRGB(17,17,19), bgDeep=Color3.fromRGB(12,12,14), card=Color3.fromRGB(24,24,27),
        card2=Color3.fromRGB(32,32,36), hover=Color3.fromRGB(44,44,49),
        accent=Color3.fromRGB(176,176,186), accent2=Color3.fromRGB(140,140,152), neon=Color3.fromRGB(206,206,214),
        cyan=Color3.fromRGB(180,180,190), green=Color3.fromRGB(134,176,150), red=Color3.fromRGB(196,120,124),
        gold=Color3.fromRGB(190,174,120), orange=Color3.fromRGB(190,152,124),
        text=Color3.fromRGB(216,216,222), text2=Color3.fromRGB(152,152,162),
        dim=Color3.fromRGB(112,112,122), border=Color3.fromRGB(42,42,48), border2=Color3.fromRGB(60,60,68),
    },
}

-- ═══════════ COLORS ═══════════
-- forward (нужно снаружи этого блока)
local C, copyTheme, themeHook, themeKeyOf, applyTheme
do
    C = {}
    copyTheme = function(name)
        local t = THEMES[name] or THEMES.nebula
        for _, k in ipairs(THEME_KEYS) do C[k] = t[k] end
    end
    copyTheme("nebula")

    -- Реестр «производных» цветов (тинты, смеси), которые не перекрашиваются по совпадению палитры:
    -- объект -> функция пересчёта от текущей C. Слабые ключи, чтобы удалённые строки не текли.
    local _themeHooks = setmetatable({}, {__mode = "k"})
    themeHook = function(obj, fn)
        _themeHooks[obj] = fn
        return obj
    end
    themeKeyOf = function(col)
        for _, k in ipairs(THEME_KEYS) do
            if C[k] == col then return k end
        end
        return nil
    end

    -- Живая смена темы: перекрашивает уже созданные элементы по совпадению палитры
    applyTheme = function(name)
        local nt = THEMES[name]
        if not nt then return false end
        local old = {}
        for _, k in ipairs(THEME_KEYS) do old[k] = C[k] end
        local function remap(col)
            if typeof(col) ~= "Color3" then return nil end
            for _, k in ipairs(THEME_KEYS) do
                if old[k] == col then return nt[k] end
            end
            return nil
        end
        for _, k in ipairs(THEME_KEYS) do C[k] = nt[k] end
        S.Theme = name
        if gui then
            for _, d in ipairs(gui:GetDescendants()) do
                spcall(function()
                    if d:IsA("GuiObject") then
                        local nc = remap(d.BackgroundColor3)
                        if nc then d.BackgroundColor3 = nc end
                        if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
                            local ntc = remap(d.TextColor3)
                            if ntc then d.TextColor3 = ntc end
                        end
                        if d:IsA("TextBox") then
                            local npc = remap(d.PlaceholderColor3)
                            if npc then d.PlaceholderColor3 = npc end
                        end
                    elseif d:IsA("UIStroke") then
                        local nsc = remap(d.Color)
                        if nsc then d.Color = nsc end
                    elseif d:IsA("UIGradient") then
                        local seq = d.Color
                        local kps = seq.Keypoints
                        local changed = false
                        local newKps = {}
                        for i = 1, #kps do
                            local kp = kps[i]
                            local nc = remap(kp.Value)
                            if nc then changed = true end
                            newKps[i] = ColorSequenceKeypoint.new(kp.Time, nc or kp.Value)
                        end
                        if changed then d.Color = ColorSequence.new(newKps) end
                    end
                end)
            end
        end
        -- пересчёт производных цветов (тинтованные кнопки и т.п.)
        for obj, fn in pairs(_themeHooks) do
            if obj and obj.Parent then spcall(fn) end
        end
        return true
    end
end

-- ═══════════ UI HELPERS ═══════════
-- forward (нужно снаружи этого блока)
local mk, round, stroke, pad, grad, gradTri, tween, addHover, toast, fmtDist, fmtNum
do
    mk = function(cls, props, parent)
        local o = Instance.new(cls)
        for k, v in pairs(props) do pcall(function() o[k] = v end) end
        o.Parent = parent; return o
    end
    round = function(o, r)
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 8); c.Parent = o; return c
    end
    stroke = function(o, col, th, tr)
        local s = Instance.new("UIStroke"); s.Color = col or C.border; s.Thickness = th or 1
        s.Transparency = tr or 0; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = o; return s
    end
    pad = function(o, p)
        local pd = Instance.new("UIPadding")
        pd.PaddingLeft = UDim.new(0, p); pd.PaddingRight = UDim.new(0, p)
        pd.PaddingTop = UDim.new(0, p); pd.PaddingBottom = UDim.new(0, p); pd.Parent = o
    end
    grad = function(o, c1, c2, rot)
        local g = Instance.new("UIGradient"); g.Color = ColorSequence.new(c1, c2); g.Rotation = rot or 90; g.Parent = o; return g
    end
    gradTri = function(o, c1, c2, c3, rot)
        local g = Instance.new("UIGradient")
        g.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, c1), ColorSequenceKeypoint.new(0.5, c2), ColorSequenceKeypoint.new(1, c3),
        })
        g.Rotation = rot or 90; g.Parent = o; return g
    end
    tween = function(o, ti, props)
        local t = TweenSvc:Create(o, ti, props); t:Play(); return t
    end

    -- hover-подсветка: btn — что слушает мышь, target — что перекрашиваем
    addHover = function(btn, target, baseFn, hoverFn)
        target = target or btn
        local base = nil
        btn.MouseEnter:Connect(function()
            if not target or not target.Parent then return end
            base = target.BackgroundColor3
            local tgt = hoverFn and hoverFn() or base:Lerp(Color3.new(1, 1, 1), 0.07)
            spcall(function() tween(target, TweenInfo.new(0.12), {BackgroundColor3 = tgt}) end)
        end)
        btn.MouseLeave:Connect(function()
            if not target or not target.Parent then return end
            local tgt = baseFn and baseFn() or base
            if tgt then spcall(function() tween(target, TweenInfo.new(0.12), {BackgroundColor3 = tgt}) end) end
        end)
    end

    -- всплывающее уведомление внизу экрана
    local toastFrame, toastLabel, toastStroke, toastToken = nil, nil, nil, 0
    toast = function(text, col)
        spcall(function()
            if not toastFrame or not toastFrame.Parent then
                toastFrame = mk("Frame", {
                    Size = UDim2.new(0, 320, 0, 28), Position = UDim2.new(0.5, -160, 1, -84),
                    BackgroundColor3 = C.card2, BackgroundTransparency = 1, BorderSizePixel = 0,
                    ZIndex = 300, Visible = true,
                }, gui)
                round(toastFrame, 10)
                toastStroke = stroke(toastFrame, C.accent, 1, 1)
                toastLabel = mk("TextLabel", { Size = UDim2.new(1, -24, 1, 0), Position = UDim2.new(0, 12, 0, 0),
                    BackgroundTransparency = 1, Text = "", TextColor3 = C.text,
                    Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center,
                    TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 301 }, toastFrame)
            end
            toastToken = toastToken + 1
            local my = toastToken
            toastLabel.Text = tostring(text)
            toastFrame.BackgroundColor3 = C.card2
            if toastStroke then toastStroke.Color = col or C.accent end
            tween(toastFrame, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
                {BackgroundTransparency = 0.05, Position = UDim2.new(0.5, -160, 1, -100)})
            if toastStroke then tween(toastStroke, TweenInfo.new(0.18), {Transparency = 0.25}) end
            task.delay(2.2, function()
                if toastToken == my and toastFrame and toastFrame.Parent then
                    tween(toastFrame, TweenInfo.new(0.25), {BackgroundTransparency = 1, Position = UDim2.new(0.5, -160, 1, -84)})
                    if toastStroke then tween(toastStroke, TweenInfo.new(0.25), {Transparency = 1}) end
                end
            end)
        end)
    end
    fmtDist = function(d)
        if d >= 1000 then return ("%.1fкм"):format(d/1000) end
        return ("%.0fм"):format(d)
    end
    fmtNum = function(n)
        if n >= 1e9 then return ("%.1fB"):format(n/1e9) end
        if n >= 1e6 then return ("%.1fM"):format(n/1e6) end
        if n >= 1e3 then return ("%.1fK"):format(n/1e3) end
        return tostring(n)
    end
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
-- forward (нужно снаружи этого блока)
local saveCfg, saveProg, clearProg
do
    local CFG = "kaisar_v583.json"
    local PROG = "kaisar_v583_progress.json"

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
            Theme=S.Theme, TPMode=S.TPMode,
            WinX=S.WinXSaved and S.WinX or nil, WinY=S.WinYSaved and S.WinY or nil,
            ListFilter=S.ListFilter, ListSort=S.ListSort, ListLocation=S.ListLocation,
            AutoFarm={on=S.AutoFarm.on, mode=S.AutoFarm.mode, delay=S.AutoFarm.delay,
                returnSpawn=S.AutoFarm.returnSpawn, locationQueue=S.AutoFarm.locationQueue,
                order=S.AutoFarm.order},
            Incremental=S.Incremental,
            Waypoints=(function()
                local l = {}
                for _, w in ipairs(S.Waypoints) do
                    table.insert(l, {n=w.name, x=w.pos.X, y=w.pos.Y, z=w.pos.Z})
                end
                return l
            end)(),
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
        S.Debug = c.Debug == true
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
        if type(c.Theme) == "string" and THEMES[c.Theme] then S.Theme = c.Theme end
        if c.TPMode == "instant" or c.TPMode == "run" or c.TPMode == "fly" then S.TPMode = c.TPMode end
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
            S.AutoFarm.returnSpawn = c.AutoFarm.returnSpawn ~= false
            S.AutoFarm.locationQueue = c.AutoFarm.locationQueue ~= false
            if c.AutoFarm.order == "far" or c.AutoFarm.order == "near" then
                S.AutoFarm.order = c.AutoFarm.order
            end
        end
        S.Incremental = c.Incremental ~= false
        S.Hotkeys.spawn = "Q" -- хоткей спавна всегда Q, старые конфиги игнорируем
        if type(c.Waypoints) == "table" then
            S.Waypoints = {}
            for _, w in ipairs(c.Waypoints) do
                if type(w) == "table" then
                    local px, py, pz = tonumber(w.x), tonumber(w.y), tonumber(w.z)
                    if px and py and pz then
                        table.insert(S.Waypoints, {
                            name = tostring(w.n or ("Точка " .. (#S.Waypoints + 1))),
                            pos = Vector3.new(px, py, pz),
                        })
                    end
                end
            end
        end
    end
    saveCfg = function() sw(CFG, cfgSer()) end
    local function loadCfg()
        local r = sr(CFG); if not r or r == "" then return end
        local ok2, c = pcall(function() return HttpSvc:JSONDecode(r) end)
        if ok2 then cfgApply(c) end
    end
    saveProg = function()
        local l = {}; for k in pairs(S.Progress) do table.insert(l, k) end
        sw(PROG, HttpSvc:JSONEncode(l))
    end
    local function loadProg()
        local r = sr(PROG); if not r or r == "" then return end
        local ok2, l = pcall(function() return HttpSvc:JSONDecode(r) end)
        if ok2 and type(l) == "table" then for _, n in ipairs(l) do S.Progress[n] = true end end
    end
    clearProg = function()
        S.Progress = {}; saveProg()
    end
    loadCfg(); loadProg()
    copyTheme(S.Theme)
    if S.ScanRange < 1000 then S.ScanRange = 5e8 end
end

-- ═══════════ KIND DETECT ═══════════
local KIND_INFO = {
    fruit={icon="🍎", color=Color3.fromRGB(251,191,36), name="Фрукты"},
    egg={icon="🥚", color=Color3.fromRGB(250,224,80), name="Яйца"},
    prompt={icon="🔘", color=Color3.fromRGB(56,189,248), name="Промпты"},
    click={icon="👆", color=Color3.fromRGB(125,211,252), name="Клики"},
    tool={icon="🛠", color=Color3.fromRGB(52,211,153), name="Инструменты"},
    touch={icon="👋", color=Color3.fromRGB(251,146,60), name="Касания"},
    npc={icon="👤", color=Color3.fromRGB(251,113,133), name="НПС"},
    location={icon="📍", color=Color3.fromRGB(34,211,238), name="Локации"},
}
local PICKABLE_KINDS = {fruit=true, egg=true, prompt=true, click=true, tool=true, touch=true}
local KIND_ORDER = {"all", "fruit", "egg", "prompt", "click", "tool", "touch", "npc", "location"}
local LIST_FILTER_ORDER = {"all", "not_taken", "taken", "fruit", "egg", "prompt", "click", "tool", "touch", "npc", "location"}
local LIST_SORT_ORDER = {"dist_asc", "dist_desc", "name_asc", "name_desc", "kind", "loc", "new", "untaken"}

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
            -- TouchInterest на клиент не репликуется, проверяем только TouchTransmitter
            if o:FindFirstChildWhichIsA("TouchTransmitter", true) then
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
    _G.__KAISAR_V583._afkThread = S.afkThread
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
        if S.Fly.manual then return end -- tpFly сам управляет скоростью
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
    S.Fly.on = false; S.Fly.manual = false; untrack("fly")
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
    S.Noclip.saved = setmetatable({}, {__mode="k"})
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
    S.Invisible.saved = setmetatable({}, {__mode="k"})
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
-- forward: нужны снаружи этого блока
local startPlayerESP, stopPlayerESP
do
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
    startPlayerESP = function()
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
    stopPlayerESP = function()
        S.ESPPlayers.on = false; untrack("espDrawLoop"); spcall(refreshPlayerESP)
    end
    track("espPlayerAdded", Players.PlayerAdded:Connect(function()
        if S.ESPPlayers.on then task.defer(refreshPlayerESP) end
    end))
    track("espPlayerRemoving", Players.PlayerRemoving:Connect(function()
        if S.ESPPlayers.on then task.defer(refreshPlayerESP) end
    end))
end

-- ═══════════ FREECAM / ANTIVOID / SPECTATE / ANTIRAGDOLL / CHARSCALE ═══════════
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
    if wasOn and not S.Freecam.on then
        local cam = WS.CurrentCamera
        if cam then cam.CameraType = Enum.CameraType.Custom end
    end
end

-- ═══════════ ONE SHOT v2 — оружие + хук + аура ═══════════
-- forward (нужно снаружи этого блока)
local uninstallOneShotHook, startOneShot, stopOneShot
do
    _G.__KAISAR_ONESHOT_ACTIVE = false
    local _oneShotOrigNamecall = nil

    local function installOneShotHook()
        if _oneShotOrigNamecall then return true end
        if not (API.hookmetamethod and API.getnamecallmethod) then
            S._lastEventText = "OneShot: hookmetamethod недоступен"
            return false
        end
        local old
        old = hookmetamethod(game, "__namecall", function(self, ...)
            if _G.__KAISAR_ONESHOT_ACTIVE and getnamecallmethod() == "TakeDamage" then
                local okA, isHum = pcall(function() return self:IsA("Humanoid") end)
                if okA and isHum then
                    local okB, player = pcall(function() return Players:GetPlayerFromCharacter(self.Parent) end)
                    if okB and not player then
                        local mh = self.MaxHealth or 100
                        local dmg = (type(mh) == "number" and mh < 1e15) and (mh * 1000 + 1e6) or 1e9
                        return old(self, dmg)
                    end
                end
            end
            return old(self, ...)
        end)
        _oneShotOrigNamecall = old
        _G.__KAISAR_ONESHOT_HOOK_INSTALLED = true
        return true
    end

    uninstallOneShotHook = function()
        if not _oneShotOrigNamecall then return end
        pcall(function() hookmetamethod(game, "__namecall", _oneShotOrigNamecall) end)
        _oneShotOrigNamecall = nil
        _G.__KAISAR_ONESHOT_HOOK_INSTALLED = false
    end

    local _oneShotLast = 0
    local _oneShotLastToolMax = 0
    local _oneShotHumanoids = {}
    local _oneShotLastScan = 0

    local function maxToolDamage(tool)
        if not tool or not tool.Parent then return end
        spcall(function()
            for _, d in ipairs(tool:GetDescendants()) do
                if d:IsA("ValueBase") then
                    local nm = string.lower(d.Name)
                    if nm:find("damage") or nm:find("dmg") or nm:find("power")
                       or nm:find("attack") or nm == "hit" then
                        pcall(function() d.Value = 1e9 end)
                    end
                end
            end
        end)
        spcall(function()
            for _, attr in ipairs(tool:GetAttributes()) do
                local low = string.lower(attr)
                if low:find("damage") or low:find("dmg") or low:find("power") or low:find("attack") then
                    local cur = tool:GetAttribute(attr)
                    if type(cur) == "number" then
                        pcall(function() tool:SetAttribute(attr, 1e9) end)
                    end
                end
            end
        end)
        spcall(function()
            for _, d in ipairs(tool:GetDescendants()) do
                if d:IsA("BasePart") or d:IsA("Model") then
                    for _, attr in ipairs(d:GetAttributes()) do
                        local low = string.lower(attr)
                        if low:find("damage") or low:find("dmg") or low:find("power") then
                            local cur = d:GetAttribute(attr)
                            if type(cur) == "number" then
                                pcall(function() d:SetAttribute(attr, 1e9) end)
                            end
                        end
                    end
                end
            end
        end)
    end

    local function oneShotAuraTick()
        local myChar = LP.Character; if not myChar then return end
        local hrp = myChar:FindFirstChild("HumanoidRootPart"); if not hrp then return end
        local myPos = hrp.Position

        -- тулзу максим не чаще раза в 0.5с (раньше было каждые 0.1с по всем потомкам)
        if tick() - _oneShotLastToolMax > 0.5 then
            _oneShotLastToolMax = tick()
            spcall(function()
                for _, c in ipairs(myChar:GetChildren()) do
                    if c:IsA("Tool") then maxToolDamage(c) end
                end
            end)
        end

        if tick() - _oneShotLastScan > 2.0 then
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
                    if root and (root.Position - myPos).Magnitude <= 50 then
                        spcall(function()
                            local mh = o.MaxHealth or 100
                            local dmg = (type(mh) == "number" and mh < 1e15) and (mh * 1000 + 1e6) or 1e9
                            if o.TakeDamage then pcall(function() o:TakeDamage(dmg) end) end
                            if o.Health > 0 then pcall(function() o.Health = 0 end) end
                            pcall(function() o:ChangeState(Enum.HumanoidStateType.Dead) end)
                        end)
                    end
                end
            end
        end
    end

    startOneShot = function()
        S.OneShot.on = true
        _G.__KAISAR_ONESHOT_ACTIVE = true
        installOneShotHook()
        untrack("oneshotAura")
        track("oneshotAura", RunService.Heartbeat:Connect(function()
            if not S.OneShot.on then return end
            if tick() - _oneShotLast < 0.1 then return end
            _oneShotLast = tick()
            spcall(oneShotAuraTick)
        end))
        untrack("oneshotEquip")
        track("oneshotEquip", LP.CharacterAdded:Connect(function()
            task.wait(0.5)
            if S.OneShot.on then
                local ch = LP.Character
                if ch then
                    for _, c in ipairs(ch:GetChildren()) do
                        if c:IsA("Tool") then maxToolDamage(c) end
                    end
                end
            end
        end))
    end

    stopOneShot = function()
        S.OneShot.on = false
        _G.__KAISAR_ONESHOT_ACTIVE = false
        untrack("oneshotAura")
        untrack("oneshotEquip")
    end
end

-- ═══════════ TELEPORT MODES ═══════════
-- instant: CFrame set
-- run:     BodyVelocity, бежим к цели (без финального снапа, если добежали)
-- fly:     на время движения включаем Fly-систему и сами ведём её к цели
-- forward (нужно снаружи этого блока)
local tpTo, startClickTP, stopClickTP
do
    local function tpRun(targetPos)
        local r = getRoot()
        if not r then return false end
        local from = r.Position
        local dist = (targetPos - from).Magnitude
        if dist < 1 then return true end
        local hum = getHum()
        local oldSpeed = hum and hum.WalkSpeed or 16
        if hum then spcall(function() hum.WalkSpeed = 200 end) end
        local bv = Instance.new("BodyVelocity")
        bv.Name = "KaisarTPRun"
        bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
        bv.P = 1e5
        bv.Parent = r
        local speed = 220
        local startT = tick()
        local timeout = math.clamp(dist / speed, 0.25, 4) + 1.5
        local arrived = false
        while tick() - startT < timeout do
            if not r.Parent then break end
            local d = targetPos - r.Position
            if d.Magnitude <= 4 then arrived = true; break end
            bv.Velocity = d.Unit * math.min(speed, d.Magnitude * 4)
            task.wait()
        end
        if bv and bv.Parent then bv:Destroy() end
        if hum then spcall(function() hum.WalkSpeed = oldSpeed end) end
        if r.Parent then
            if not arrived then r.CFrame = CFrame.new(targetPos) end
            spcall(function()
                r.AssemblyLinearVelocity = Vector3.zero
                r.AssemblyAngularVelocity = Vector3.zero
            end)
        end
        return arrived
    end

    local function tpFly(targetPos)
        local r = getRoot()
        if not r then return false end
        local wasFly = S.Fly.on
        local oldFlySpeed = S.Fly.speed
        if not wasFly then startFly() end
        S.Fly.manual = true
        S.Fly.speed = 300
        local dist = (targetPos - r.Position).Magnitude
        if dist < 1 then
            S.Fly.manual = false
            S.Fly.speed = oldFlySpeed
            if not wasFly then stopFly() end
            return true
        end
        local speed = 300
        local startT = tick()
        local timeout = math.clamp(dist / speed, 0.25, 4) + 1.5
        local arrived = false
        while tick() - startT < timeout do
            if not r.Parent then break end
            local d = targetPos - r.Position
            if d.Magnitude <= 4 then arrived = true; break end
            local bv = r:FindFirstChild(BV_NAME)
            if bv then bv.Velocity = d.Unit * math.min(speed, d.Magnitude * 4) end
            task.wait()
        end
        S.Fly.manual = false
        S.Fly.speed = oldFlySpeed
        if not wasFly then stopFly() end
        if r.Parent then
            if not arrived then r.CFrame = CFrame.new(targetPos) end
            spcall(function()
                r.AssemblyLinearVelocity = Vector3.zero
                r.AssemblyAngularVelocity = Vector3.zero
            end)
        end
        return arrived
    end

    tpTo = function(p)
        if not p or not getRoot() then return false end
        local t0 = tick(); S.Prof.tpCount = S.Prof.tpCount + 1
        local okTp = false
        if S.TPMode == "run" then
            okTp = tpRun(p)
        elseif S.TPMode == "fly" then
            okTp = tpFly(p)
        else
            local r = getRoot()
            if r then
                spcall(function()
                    r.CFrame = CFrame.new(p)
                    r.AssemblyLinearVelocity = Vector3.zero
                    r.AssemblyAngularVelocity = Vector3.zero
                end)
                okTp = true
            end
        end
        S.Prof.tpMs = S.Prof.tpMs * 0.9 + (tick() - t0) * 1000 * 0.1
        return okTp
    end

    startClickTP = function()
        S.ClickTP.on = true; local mouse = LP:GetMouse(); untrack("clicktp")
        track("clicktp", mouse.Button1Down:Connect(function()
            if not S.ClickTP.on then return end
            local ok2, focus = pcall(function() return UIS:GetFocusedTextBox() end)
            if ok2 and focus then return end
            -- не телепортимся, если клик пришёлся по нашей панели
            local ok3, objs = pcall(function() return UIS:GetGuiObjectsAtPosition(mouse.X, mouse.Y) end)
            if ok3 and type(objs) == "table" then
                for _, g in ipairs(objs) do
                    if g == gui or (g and g:IsDescendantOf(gui)) then return end
                end
            end
            local target = mouse.Hit
            if target then
                local r = getRoot()
                if r then
                    tpTo(target.Position + Vector3.new(0, 3, 0))
                    sound(SFX.tp)
                end
            end
        end))
    end
    stopClickTP = function() S.ClickTP.on = false; untrack("clicktp") end
end

-- ═══════════ TP SPAWN ═══════════
-- forward (нужно снаружи этого блока)
local rememberSpawn, autoSpawn
do
    local function detectSpawnLoc()
        local sp = WS:FindFirstChildOfClass("SpawnLocation")
        if sp then return sp.Position end
        for _, d in ipairs(WS:GetDescendants()) do
            if d:IsA("SpawnLocation") then return d.Position end
        end
    end
    rememberSpawn = function()
        local r = getRoot()
        if r then S.SpawnPos = r.Position; saveCfg(); return true end
        return false
    end
    autoSpawn = function(silent)
        local p = detectSpawnLoc()
        if not p then local r = getRoot(); if r then p = r.Position end end
        if p then S.SpawnPos = p; saveCfg(); return true end
        return false
    end
end

-- ═══════════ VISUAL FX ═══════════
-- forward (нужно снаружи этого блока); gui уже объявлен выше (строка ~192) — не переобъявляем
local refreshItemList, locDD, refreshItemESP, progressBar, forceTPSpawn
do
    refreshItemList, locDD, refreshItemESP, progressBar = refreshItemList, locDD, refreshItemESP, progressBar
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

    forceTPSpawn = function(silent, isGrab, channel)
        if not S.SpawnPos then if not autoSpawn(silent) then return false end end
        local spawnPos = S.SpawnPos + Vector3.new(0, 3, 0)
        local t0 = tick()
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

    local function onCharacterAdded()
        task.wait(0.6)
        if S.God then startGod() end
        if not S.SpawnPos then autoSpawn() end
        if S.Invisible.on then task.wait(0.3); applyInvisible() end
        if S.CharScale.on then task.wait(0.3); applyCharScale() end
    end
    track("charAdded", LP.CharacterAdded:Connect(onCharacterAdded))

    _G.__KAISAR_V583._charWatchdogRun = true
    _G.__KAISAR_V583._charWatchdog = task.spawn(function()
        while _G.__KAISAR_V583 and _G.__KAISAR_V583._charWatchdogRun do
            task.wait(5)
            if not _G.__KAISAR_V583 or not _G.__KAISAR_V583._charWatchdogRun then break end
            if not S._conns.charAdded then
                spcall(function()
                    track("charAdded", LP.CharacterAdded:Connect(onCharacterAdded))
                end)
            end
        end
    end)
end

-- (единственный хоткей Q вынесен в конец файла — там уже доступна forceTPSpawn)

-- ═══════════ SCAN ENGINE ═══════════
-- forward (нужно снаружи этого блока)
local scanAllProgressive
do
    local function rebuildItemIndex()
        local oi = setmetatable({}, {__mode = "k"})
        local ki = {}
        for _, it in ipairs(S.Items) do
            if it.obj then oi[it.obj] = it end
            if it.key then ki[it.key] = it end
        end
        S._objIndex = oi
        S._keyIndex = ki
    end

    -- Дешёвый префильтр: полный detectKind вызываем только для того, что вообще может быть целью
    local function scanPrefilter(o)
        local ok2, res = pcall(function()
            if o:IsA("Model") or o:IsA("BasePart") or o:IsA("Tool") then return true end
            local nm = o.Name
            if isEggStr(nm) or isFruitStr(nm) then return true end
            if S.DeepScan then
                if matchKeywords(nm, KEYWORDS.collectibles) or matchKeywords(nm, KEYWORDS.weapons)
                   or matchKeywords(nm, KEYWORDS.health) or matchKeywords(nm, KEYWORDS.locations) then
                    return true
                end
            end
            return false
        end)
        return ok2 and res == true
    end

    scanAllProgressive = function(onProgress)
        S.ScanAbort = false
        local t0 = tick()
        S.Items = {}
        S.ScanStats.byKind = {fruit=0, egg=0, prompt=0, click=0, tool=0, touch=0, npc=0, location=0}
        local r = getRoot()
        if not r then S._uidSeq = 0; rebuildItemIndex(); return 0 end
        local myPos = r.Position

        kindCache = setmetatable({}, {__mode = "k"})
        locationCache = setmetatable({}, {__mode = "k"})

        -- поддеревья, которые незачем обходить: свой персонаж, рюкзак и чужие персонажи
        local skipSet = {}
        do
            local myChar = LP.Character
            if myChar then skipSet[myChar] = true end
            local bp0 = getBP(); if bp0 then skipSet[bp0] = true end
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= LP and plr.Character then skipSet[plr.Character] = true end
            end
        end

        -- 1) обход дерева вручную: пропускаем целые поддеревья и режем кандидатов префильтром
        local candidates = {}
        local stack = {WS}
        local visited, lastYield = 0, 0
        while #stack > 0 and not S.ScanAbort do
            local node = table.remove(stack)
            local okC, kids = pcall(function() return node:GetChildren() end)
            if okC and kids then
                for i = 1, #kids do
                    local ch = kids[i]
                    if not skipSet[ch] then
                        stack[#stack + 1] = ch
                        visited = visited + 1
                        if scanPrefilter(ch) then candidates[#candidates + 1] = ch end
                    end
                end
            end
            if visited - lastYield >= 1500 then
                lastYield = visited
                task.wait()
            end
        end

        local total = #candidates
        S.ScanStats.lastScanTotal = total
        local found, dupes = 0, 0
        local uid = S._uidSeq or 0
        local keySet = {}

        local locationSet = {}
        for i = 1, total do
            if S.ScanAbort then break end
            if i % 250 == 0 then
                local r2 = getRoot()
                if r2 then myPos = r2.Position end
            end
            local o = candidates[i]
            spcall(function()
                local kind, action = detectKind(o)
                if not kind then return end
                if not PICKABLE_KINDS[kind] and kind ~= "npc" and kind ~= "location" then return end
                local p = objPos(o)
                if not p then return end
                local d = (p - myPos).Magnitude
                if d > S.ScanRange then return end
                local key
                if kind == "npc" then
                    key = o:GetFullName()
                else
                    key = o.Name.."_"..math.floor(p.X).."_"..math.floor(p.Y).."_"..math.floor(p.Z)
                end
                -- дедуп по ключу: два объекта в одной точке с одним именем не создают дублей
                if keySet[key] then dupes = dupes + 1; return end
                keySet[key] = true
                local loc = getLocation(o)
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
            if i % 250 == 0 then
                S.ScanStats.lastScanProgress = i
                S.ScanStats.lastScanFound = found
                if onProgress then spcall(onProgress, i, total, found) end
                task.wait()
            end
        end

        local locCount = 0
        for _ in pairs(locationSet) do locCount = locCount + 1 end
        S.ScanStats.locations = locCount

        table.sort(S.Items, function(a, b)
            if a.dist ~= b.dist then return a.dist < b.dist end
            return a.uid < b.uid
        end)
        S.ScanStats.objects = visited
        S.ScanStats.dupes = dupes
        S.ScanStats.found = found
        S.ScanStats.time = tick() - t0
        S.Prof.scanMs = S.ScanStats.time * 1000
        S.Prof.lastScanAt = tick()
        S.ScanStats.lastScanProgress = total
        S.ScanStats.lastScanFound = found
        S._uidSeq = uid
        rebuildItemIndex()
        if onProgress then spcall(onProgress, total, total, found) end
        return found
    end
end

-- ═══════════ INCREMENTAL SCAN ═══════════
-- Новые объекты в workspace попадают в очередь и добавляются в S.Items без полного скана
-- forward (нужно снаружи этого блока)
local processIncQueue
do
    local function tryAddItem(o)
        if not o or o == WS then return false end
        if S.ScanRunning then return false end
        if S._objIndex and S._objIndex[o] then return false end
        local myChar = LP.Character
        if myChar and o:IsDescendantOf(myChar) then return false end
        local bp = getBP(); if bp and o:IsDescendantOf(bp) then return false end
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LP and plr.Character and o:IsDescendantOf(plr.Character) then return false end
        end
        local kind, action = detectKind(o)
        if not kind then return false end
        if not PICKABLE_KINDS[kind] and kind ~= "npc" and kind ~= "location" then return false end
        local p = objPos(o); if not p then return false end
        local r = getRoot(); local myPos = r and r.Position or p
        local d = (p - myPos).Magnitude
        if d > S.ScanRange then return false end
        local key
        if kind == "npc" then
            key = o:GetFullName()
        else
            key = o.Name.."_"..math.floor(p.X).."_"..math.floor(p.Y).."_"..math.floor(p.Z)
        end
        if S._keyIndex and S._keyIndex[key] then return false end
        local loc = getLocation(o)
        S._uidSeq = (S._uidSeq or 0) + 1
        local item = { uid = S._uidSeq, obj = o, pos = p, dist = d, name = o.Name, key = key,
            kind = kind, action = action, location = loc }
        table.insert(S.Items, item)
        if S._objIndex then S._objIndex[o] = item end
        if S._keyIndex then S._keyIndex[key] = item end
        if S.ScanStats.byKind[kind] then S.ScanStats.byKind[kind] = S.ScanStats.byKind[kind] + 1 end
        S.Inc.dirty = true
        return true
    end

    processIncQueue = function()
        local q = S.Inc.queue
        S.Inc.scheduled = false
        if S.ScanRunning then return end -- копится в очереди, разберём после полного скана
        if #q == 0 then return end
        local n = 0
        while #q > 0 and n < 30 do
            local o = table.remove(q, 1)
            n = n + 1
            spcall(tryAddItem, o)
        end
        if #q > 0 then
            S.Inc.scheduled = true
            task.delay(0.15, function() spcall(processIncQueue) end)
        end
    end

    track("incScanAdded", WS.DescendantAdded:Connect(function(o)
        if not S.Incremental then return end
        local q = S.Inc.queue
        if #q >= 500 then return end
        -- во время полного скана тоже копим в очередь, разберём сразу после него
        table.insert(q, o)
        if not S.ScanRunning and not S.Inc.scheduled then
            S.Inc.scheduled = true
            task.delay(0.25, function() spcall(processIncQueue) end)
        end
    end))
end

-- ═══════════ GRAB + VERIFY ═══════════
-- forward (нужно снаружи этого блока)
local stealOne
do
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
            if not S.AutoFarm.returnSpawn then return end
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
                local usedHold = false

                -- 1) пробуем мгновенный промпт, но проверяем, что он реально исчез
                if API.fireproximityprompt then
                    local okFire = spcall(function() fireproximityprompt(prompt) end)
                    if okFire then
                        task.wait(0.3)
                        if not prompt.Parent or not prompt.Enabled or not o.Parent then
                            activated = true
                        end
                    end
                end

                -- 2) не сработало — держим E по-настоящему
                if not activated and prompt.Parent and prompt.Enabled then
                    usedHold = true
                    spcall(function() prompt:InputHoldBegin() end)
                    if holdBarFrame and holdBarFill then
                        holdBarFrame.Visible = true; holdBarFill.Size = UDim2.new(0, 0, 1, 0)
                    end
                    local startT = tick()
                    local maxWait = holdDur + 0.5
                    while tick() - startT < maxWait do
                        if not prompt.Parent or not prompt.Enabled or not o.Parent then activated = true; break end
                        local pct = math.min(1, (tick() - startT) / holdDur)
                        if holdBarFill then spcall(function() holdBarFill.Size = UDim2.new(pct, 0, 1, 0) end) end
                        task.wait(0.03)
                    end
                    spcall(function() prompt:InputHoldEnd() end)
                    if holdBarFrame then holdBarFrame.Visible = false end
                    task.wait(0.15)
                end

                if activated then
                    tpBackIfPossible(usedHold and "grab-hold" or "grab-prompt")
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

    stealOne = function(item, holdBarFrame, holdBarFill)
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
end

-- ═══════════ AUTOFARM v2 ═══════════
-- forward (нужно снаружи этого блока)
local AUTOFARM_MAX_RETRIES, startAutoFarm, stopAutoFarm
do
    AUTOFARM_MAX_RETRIES = 3
    local _afSaveTick = 0

    local function pickAutofarmTarget()
        local myChar = LP.Character; if not myChar then return nil end
        local hrp = myChar:FindFirstChild("HumanoidRootPart"); if not hrp then return nil end
        local myPos = hrp.Position
        local mode = S.AutoFarm.mode
        local farFirst = S.AutoFarm.order ~= "near" -- по умолчанию идём с самого дальнего
        local function eligible(item)
            if not (item.obj and item.obj.Parent) then return false end
            if S.Progress[item.key] or item.kind == "location" then return false end
            if (S.AutoFarm.failed[item.key] or 0) >= AUTOFARM_MAX_RETRIES then return false end
            return mode == "all" or mode == item.kind
        end
        -- дистанция всегда считается от текущей позиции, а не от момента скана
        local function scoreOf(item)
            return (item.pos - myPos).Magnitude
        end
        local function better(sc, bestSc)
            if farFirst then return sc > bestSc end
            return sc < bestSc
        end
        local best, bestScore = nil, nil
        for _, item in ipairs(S.Items) do
            if eligible(item) then
                local sc = scoreOf(item)
                if not best or better(sc, bestScore) then best = item; bestScore = sc end
            end
        end
        if not best then return nil end
        -- TSP-лайт: добравшись до локации главной цели, вычищаем её целиком в том же порядке
        if S.AutoFarm.locationQueue and best.location then
            local loc = best.location
            local bestInLoc, bestInLocScore = nil, nil
            for _, item in ipairs(S.Items) do
                if item.location == loc and eligible(item) then
                    local sc = scoreOf(item)
                    if not bestInLoc or better(sc, bestInLocScore) then bestInLoc = item; bestInLocScore = sc end
                end
            end
            if bestInLoc then return bestInLoc end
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

            do
                local hrp = getRoot()
                local curPos = hrp and hrp.Position
                S.AutoFarm.current = {
                    name = target.name,
                    dist = curPos and (target.pos - curPos).Magnitude or target.dist or 0,
                    location = target.location,
                }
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

            if tick() - _afSaveTick > 5 then
                saveProg()
                _afSaveTick = tick()
            end

            task.wait(S.AutoFarm.delay)
        end
    end

    startAutoFarm = function()
        if S.AutoFarm.thread then return end
        S.AutoFarm.on = true
        _afSaveTick = tick()
        S.AutoFarm.thread = task.spawn(function()
            spcall(autoFarmLoop)
            S.AutoFarm.thread = nil
            saveProg()
            S._lastEventText = "Автофарм: стоп"
        end)
        _G.__KAISAR_V583._autoFarmThread = S.AutoFarm.thread
    end

    stopAutoFarm = function()
        S.AutoFarm.on = false
        S.AutoFarm.current = nil
        if S.AutoFarm.thread then
            pcall(function() task.cancel(S.AutoFarm.thread) end)
            S.AutoFarm.thread = nil
        end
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
_G.__KAISAR_V583._gui = gui

tpFlash = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.cyan, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 150 }, gui)
tpBurst = mk("Frame", { Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
    BackgroundColor3 = C.green, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 152 }, gui)

-- ═══════════ ITEM ESP ═══════════
-- forward (нужно снаружи этого блока)
local startItemESP, stopItemESP
do
    local ESP_MAX_ITEMS = 150
    startItemESP = function() S.ItemESP.on = true; if refreshItemESP then spcall(refreshItemESP) end end
    stopItemESP = function() S.ItemESP.on = false; if refreshItemESP then spcall(refreshItemESP) end end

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
end

-- ═══════════ HOLD BAR / LOAD OVERLAY ═══════════
-- forward (нужно снаружи этого блока)
local holdBarFrame, holdBarFill, loadOverlay, showLoadOverlay, updateLoadProgress, hideLoadOverlay
do
    holdBarFrame = mk("Frame", {
        Size = UDim2.new(0, 300, 0, 14), Position = UDim2.new(0.5, -150, 1, -80),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 160, Visible = false,
    }, gui)
    round(holdBarFrame, 7); stroke(holdBarFrame, C.cyan, 2, 0)
    holdBarFill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.cyan,
        BorderSizePixel = 0, ZIndex = 161 }, holdBarFrame)
    round(holdBarFill, 7); grad(holdBarFill, C.cyan, C.green, 0)
    mk("TextLabel", { Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, -1, -6),
        BackgroundTransparency = 1, Text = "УДЕРЖИВАЙ E", TextColor3 = C.cyan,
        Font = Enum.Font.GothamBlack, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 161 }, holdBarFrame)

    loadOverlay = mk("Frame", {
        Size = UDim2.new(1,0,1,0), Position = UDim2.new(0,0,0,0),
        BackgroundColor3 = Color3.fromRGB(0,0,0), BackgroundTransparency = 0.4,
        BorderSizePixel = 0, ZIndex = 200, Visible = false,
    }, gui)
    local loadCard = mk("Frame", {
        Size = UDim2.new(0, 320, 0, 188), Position = UDim2.new(0.5, -160, 0.5, -94),
        BackgroundColor3 = C.bg, BorderSizePixel = 0, ZIndex = 201,
    }, loadOverlay)
    round(loadCard, 14); stroke(loadCard, C.accent, 1.5, 0.25); grad(loadCard, C.card, C.bg, 90)
    local loadIcon = mk("TextLabel", { Size = UDim2.new(0, 40, 0, 40), Position = UDim2.new(0, 16, 0, 18),
        BackgroundColor3 = C.accent, BorderSizePixel = 0, Text = "🔍", TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBlack, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 203 }, loadCard)
    round(loadIcon, 10); gradTri(loadIcon, C.accent, C.neon, C.accent2, 135)
    mk("TextLabel", { Size = UDim2.new(1, -80, 0, 22), Position = UDim2.new(0, 66, 0, 26),
        BackgroundTransparency = 1, Text = "Сканирование...", TextColor3 = C.text,
        Font = Enum.Font.GothamBlack, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)
    local loadProgBg = mk("Frame", { Size = UDim2.new(1, -32, 0, 8), Position = UDim2.new(0, 16, 0, 76),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 203 }, loadCard)
    round(loadProgBg, 4)
    local loadProgFill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.green,
        BorderSizePixel = 0, ZIndex = 204 }, loadProgBg)
    round(loadProgFill, 4); gradTri(loadProgFill, C.green, C.cyan, C.accent, 0)
    local loadCount = mk("TextLabel", { Size = UDim2.new(1, -32, 0, 16), Position = UDim2.new(0, 16, 0, 92),
        BackgroundTransparency = 1, Text = "0 / 0", TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)
    local loadFound = mk("TextLabel", { Size = UDim2.new(1, -32, 0, 16), Position = UDim2.new(0, 16, 0, 110),
        BackgroundTransparency = 1, Text = "Найдено: 0", TextColor3 = C.gold,
        Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)
    local loadKindBreakdown = mk("TextLabel", { Size = UDim2.new(1, -32, 0, 16), Position = UDim2.new(0, 16, 0, 132),
        BackgroundTransparency = 1, Text = "", TextColor3 = C.cyan,
        Font = Enum.Font.GothamMedium, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 203 }, loadCard)

    showLoadOverlay = function()
        spcall(function()
            loadOverlay.Visible = true; loadOverlay.BackgroundTransparency = 0.4
            loadProgFill.Size = UDim2.new(0, 0, 1, 0); loadCount.Text = "0 / 0"
            loadFound.Text = "Найдено: 0"; loadKindBreakdown.Text = ""
            if progressBar then progressBar.Size = UDim2.new(0, 0, 1, 0) end
        end)
        task.delay(90, function()
            if loadOverlay and loadOverlay.Visible and not S.ScanRunning then
                spcall(function() loadOverlay.Visible = false end)
            end
        end)
    end
    updateLoadProgress = function(i, total, found)
        spcall(function()
            local pct = total > 0 and (i/total) or 0
            loadProgFill.Size = UDim2.new(pct, 0, 1, 0)
            loadCount.Text = ("%d / %d  (%.0f%%)"):format(i, total, pct*100)
            loadFound.Text = ("Найдено: %d"):format(found)
            if progressBar then progressBar.Size = UDim2.new(pct, 0, 1, 0) end
            local bk = S.ScanStats.byKind
            loadKindBreakdown.Text = ("🍎%d 🥚%d 🔘%d 👆%d 🛠%d 👋%d 👤%d 📍%d"):format(
                bk.fruit or 0, bk.egg or 0, bk.prompt or 0, bk.click or 0,
                bk.tool or 0, bk.touch or 0, bk.npc or 0, bk.location or 0)
        end)
    end
    hideLoadOverlay = function()
        spcall(function() loadOverlay.Visible = false end)
    end
end

-- ═══════════ MAIN WINDOW ═══════════
-- forward (нужно снаружи этого блока)
local WIN_W, WIN_H, COLL_W, COLL_H, shadow, win, syncShadow, header, logoF, titleL, verBadge, statusL, setMinimized, mkHeaderBtn
do
    WIN_W, WIN_H = 480, 660
    COLL_W, COLL_H = 260, 50

    local winX = S.WinXSaved and S.WinX or 100
    local winY = S.WinYSaved and S.WinY or 100

    shadow = mk("Frame", {
        Size = UDim2.new(0, WIN_W, 0, WIN_H),
        Position = UDim2.new(0, winX, 0, winY + 6),
        BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 0,
    }, gui)
    round(shadow, 14)

    win = mk("Frame", {
        Size = UDim2.new(0, WIN_W, 0, WIN_H),
        Position = UDim2.new(0, winX, 0, winY),
        BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true, ClipsDescendants = true, ZIndex = 1,
    }, gui)
    round(win, 12); stroke(win, C.border, 1, 0.15)

    syncShadow = function(off)
        if not shadow then return end
        spcall(function()
            shadow.Position = UDim2.new(win.Position.X.Scale, win.Position.X.Offset,
                win.Position.Y.Scale, win.Position.Y.Offset + (off or 6))
            shadow.Size = win.Size
        end)
    end

    header = mk("Frame", { Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = C.card,
        BorderSizePixel = 0, ZIndex = 2 }, win)
    round(header, 12)
    grad(header, C.card, C.bg, 90)

    local accentBar = mk("Frame", { Size = UDim2.new(1, -4, 0, 2), Position = UDim2.new(0, 2, 0, 0),
        BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 5 }, header)
    round(accentBar, 1); gradTri(accentBar, C.accent, C.neon, C.accent2, 0)

    logoF = mk("Frame", { Size = UDim2.new(0, 30, 0, 30), Position = UDim2.new(0, 10, 0, 10),
        BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 3 }, header)
    round(logoF, 9); gradTri(logoF, C.accent, C.neon, C.accent2, 135)
    stroke(logoF, C.neon, 1, 0.55)
    mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "K",
        TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBlack, TextSize = 17, ZIndex = 4 }, logoF)

    titleL = mk("TextLabel", { Size = UDim2.new(0, 200, 0, 18), Position = UDim2.new(0, 48, 0, 7),
        BackgroundTransparency = 1, Text = "KAISAR", TextColor3 = C.text,
        Font = Enum.Font.GothamBlack, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)

    verBadge = mk("TextLabel", { Size = UDim2.new(0, 130, 0, 10), Position = UDim2.new(0, 49, 0, 26),
        BackgroundTransparency = 1, Text = "LITE  ·  v58.3", TextColor3 = C.accent,
        Font = Enum.Font.GothamBold, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, header)

    statusL = mk("TextLabel", { Size = UDim2.new(1, -74, 0, 18), Position = UDim2.new(0, 12, 0.5, -9),
        BackgroundTransparency = 1, Text = "ожидание", TextColor3 = C.accent,
        Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, Visible = false, ZIndex = 3 }, header)

    setMinimized = setMinimized
    mkHeaderBtn = function(text, x, cb)
        local b = mk("TextButton", { Size = UDim2.new(0, 24, 0, 24), Position = UDim2.new(1, x, 0.5, -12),
            BackgroundColor3 = C.card2, BorderSizePixel = 0, Text = text, TextColor3 = C.text,
            Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = false, Active = true, ZIndex = 4 }, header)
        round(b, 8); stroke(b, C.border, 1, 0.4)
        b.MouseButton1Click:Connect(function() spcall(cb) end)
        return b
    end
end

-- ═══════════ CLEANUP ═══════════
-- forward (нужно снаружи этого блока)
local minBtn, progBg
do
    local function cleanupAll()
        pcall(stopAutoFarm)
        if S.ScanThread then pcall(function() task.cancel(S.ScanThread) end); S.ScanThread = nil end
        if S.afkThread then pcall(function() task.cancel(S.afkThread) end); S.afkThread = nil end
        pcall(stopOneShot)
        pcall(uninstallOneShotHook)
        pcall(stopFly); pcall(stopFreecam); pcall(stopSpectate)
        pcall(stopNoclip); pcall(stopInvisible); pcall(stopFullbright)
        pcall(stopAntiVoid); pcall(stopClickTP); pcall(stopAntiRagdoll)
        pcall(stopCharScale); pcall(stopGod)
        pcall(setSpeed, false); pcall(setJump, false)
        pcall(stopItemESP); pcall(stopPlayerESP)
        S.God = false; S.AFK = false
        S.ScanRunning = false; S.ScanAbort = true; S.ScanComplete = false
        S.AutoFarm.on = false
        if _G.__KAISAR_V583 then _G.__KAISAR_V583._charWatchdogRun = false end
        if _G.__KAISAR_V583 and _G.__KAISAR_V583._charWatchdog then
            pcall(function() task.cancel(_G.__KAISAR_V583._charWatchdog) end)
        end
        spcall(function() loadOverlay.Visible = false end)
        spcall(function() holdBarFrame.Visible = false end)
        disconnectAll()
    end
    _G.__KAISAR_V583._cleanup = cleanupAll

    minBtn = mkHeaderBtn("−", -58, function() setMinimized(not S.Minimized) end)
    addHover(minBtn, minBtn, function() return C.card2 end, function() return C.hover end)
    local closeBtn = mkHeaderBtn("✕", -30, function()
        saveCfg(); saveProg(); cleanupAll(); gui:Destroy(); _G.__KAISAR_V583 = nil
    end)
    closeBtn.BackgroundColor3 = C.red
    closeBtn.TextColor3 = Color3.new(1, 1, 1)
    addHover(closeBtn, closeBtn, function() return C.red end, function() return C.red:Lerp(Color3.new(1,1,1), 0.18) end)

    progBg = mk("Frame", { Size = UDim2.new(1, -20, 0, 3), Position = UDim2.new(0, 10, 0, 47),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 3 }, header)
    round(progBg, 2)
    progressBar = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.green,
        BorderSizePixel = 0, ZIndex = 4 }, progBg)
    round(progressBar, 2); gradTri(progressBar, C.green, C.cyan, C.accent, 0)
end

-- ═══════════ TABS ═══════════
-- forward (нужно снаружи этого блока)
local tabBar, contentHost, switchTab, addTab
do
    local TAB_COUNT = 4
    tabBar = mk("Frame", { Size = UDim2.new(1, -16, 0, 30), Position = UDim2.new(0, 8, 0, 60),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 2 }, win)
    round(tabBar, 9); stroke(tabBar, C.border, 1, 0.5); pad(tabBar, 4)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center }, tabBar)

    local tabFrames, tabButtons = {}, {}
    contentHost = mk("Frame", { Size = UDim2.new(1, -12, 1, -104), Position = UDim2.new(0, 6, 0, 96),
        BackgroundTransparency = 1, ZIndex = 2 }, win)

    local function makeScroll()
        local sf = mk("ScrollingFrame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
            BorderSizePixel = 0, CanvasSize = UDim2.new(0,0,0,0), ScrollBarThickness = 3,
            ScrollBarImageColor3 = C.accent, ZIndex = 2, Visible = false }, contentHost)
        pcall(function() sf.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
        mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, sf)
        return sf
    end

    switchTab = function(name)
        if not tabFrames[name] then name = "farm" end
        S.ActiveTab = name
        for k, f in pairs(tabFrames) do f.Visible = (k == name) end
        for k, b in pairs(tabButtons) do
            spcall(function()
                if k == name then
                    tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.accent, TextColor3 = Color3.new(1,1,1)})
                else
                    tween(b, TweenInfo.new(0.2), {BackgroundColor3 = C.bgDeep, TextColor3 = C.text2})
                end
            end)
        end
        if name == "vals" and S._scanVals then spcall(S._scanVals) end
        saveCfg()
    end
    addTab = function(name, label, icon)
        local btn = mk("TextButton", { Size = UDim2.new(1/TAB_COUNT, -4, 1, 0),
            BackgroundColor3 = C.bgDeep, BorderSizePixel = 0,
            Text = (icon or "").." "..label, TextColor3 = C.text2,
            Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = false, Active = true, ZIndex = 3 }, tabBar)
        round(btn, 7)
        btn.MouseButton1Click:Connect(function() switchTab(name) end)
        btn.MouseEnter:Connect(function()
            if S.ActiveTab ~= name then
                spcall(function() tween(btn, TweenInfo.new(0.12), {BackgroundColor3 = C.card, TextColor3 = C.text}) end)
            end
        end)
        btn.MouseLeave:Connect(function()
            if S.ActiveTab ~= name then
                spcall(function() tween(btn, TweenInfo.new(0.12), {BackgroundColor3 = C.bgDeep, TextColor3 = C.text2}) end)
            end
        end)
        tabButtons[name] = btn
        local sf = makeScroll(); tabFrames[name] = sf
        return sf
    end
end

local tabFarm = addTab("farm", "Фарм", "🔍")
local tabAdmin = addTab("admin", "Админ", "👑")
local tabAuto = addTab("auto", "Автофарм", "🤖")
local tabVals = addTab("vals", "Ресурсы", "💎")

setMinimized = function(v)
    S.Minimized = v; saveCfg()
    if v then
        tween(win, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, COLL_W, 0, COLL_H)})
        if shadow then tween(shadow, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, COLL_W, 0, COLL_H)}) end
        contentHost.Visible = false; tabBar.Visible = false
        logoF.Visible = false; titleL.Visible = false; verBadge.Visible = false; progBg.Visible = false
        statusL.Visible = true; minBtn.Text = "+"
        statusL.Text = ("Kaisar · %d поз."):format(#S.Items)
    else
        tween(win, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, WIN_W, 0, WIN_H)})
        if shadow then tween(shadow, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {Size = UDim2.new(0, WIN_W, 0, WIN_H)}) end
        contentHost.Visible = true; tabBar.Visible = true
        logoF.Visible = true; titleL.Visible = true; verBadge.Visible = true; progBg.Visible = true
        statusL.Visible = false; minBtn.Text = "−"
    end
end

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
            syncShadow(6)
        end
    end))
end

-- ═══════════ UI PRIMITIVES ═══════════
local function section(parent, txt, icon, order, col)
    local f = mk("Frame", { Size = UDim2.new(1,0,0,24), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(f, 7); stroke(f, C.border2, 1, 0.6)
    grad(f, C.card2, C.card, 0)
    local bar = mk("Frame", { Size = UDim2.new(0, 3, 0, 12), Position = UDim2.new(0, 8, 0.5, -6),
        BackgroundColor3 = col or C.accent, BorderSizePixel = 0, ZIndex = 4 }, f)
    round(bar, 2); grad(bar, col or C.accent, C.neon, 90)
    mk("TextLabel", { Size = UDim2.new(1, -50, 1, 0), Position = UDim2.new(0, 17, 0, 0),
        BackgroundTransparency = 1, Text = txt, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, f)
    if icon then
        mk("TextLabel", { Size = UDim2.new(0, 20, 1, 0), Position = UDim2.new(1, -24, 0, 0),
            BackgroundTransparency = 1, Text = icon, TextColor3 = col or C.accent,
            Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, f)
    end
end
local function toggle(parent, label, init, cb, order)
    local card = mk("Frame", { Size = UDim2.new(1,0,0,30), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(card, 8); stroke(card, C.border, 1, 0.35)
    mk("TextLabel", { Size = UDim2.new(1,-62,1,0), Position = UDim2.new(0, 12, 0, 0),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 }, card)
    local trackF = mk("Frame", { Size = UDim2.new(0, 38, 0, 20), Position = UDim2.new(1,-48,0.5,-10),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, card)
    round(trackF, 10); local trSt = stroke(trackF, C.border2, 1, 0.5)
    local knob = mk("Frame", { Size = UDim2.new(0, 15, 0, 15), Position = UDim2.new(0, 2, 0.5, -7),
        BackgroundColor3 = C.dim, BorderSizePixel = 0, ZIndex = 5 }, trackF)
    round(knob, 8)
    local click = mk("TextButton", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1,
        Text = "", Active = true, ZIndex = 6 }, card)
    addHover(click, card, function() return C.card end, function() return C.card2 end)
    local st = { Value = init or false }
    local function render()
        if st.Value then
            tween(trackF, TweenInfo.new(0.18), {BackgroundColor3 = C.green})
            tween(knob, TweenInfo.new(0.18), {Position = UDim2.new(1,-17,0.5,-7), BackgroundColor3 = Color3.new(1,1,1)})
            spcall(function() tween(trSt, TweenInfo.new(0.18), {Color = C.green, Transparency = 0.2}) end)
        else
            tween(trackF, TweenInfo.new(0.18), {BackgroundColor3 = C.bgDeep})
            tween(knob, TweenInfo.new(0.18), {Position = UDim2.new(0,2,0.5,-7), BackgroundColor3 = C.dim})
            spcall(function() tween(trSt, TweenInfo.new(0.18), {Color = C.border2, Transparency = 0.5}) end)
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
    local card = mk("Frame", { Size = UDim2.new(1,0,0,36), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(card, 8); stroke(card, C.border, 1, 0.35)
    mk("TextLabel", { Size = UDim2.new(1,-88,0,12), Position = UDim2.new(0, 12, 0, 3),
        BackgroundTransparency = 1, Text = label, TextColor3 = C.text2,
        Font = Enum.Font.GothamSemibold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 }, card)
    local vlbl = mk("TextLabel", { Size = UDim2.new(0, 70, 0, 12), Position = UDim2.new(1,-82,0,3),
        BackgroundTransparency = 1, Text = "", TextColor3 = C.accent,
        Font = Enum.Font.GothamBlack, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4 }, card)
    local trackF = mk("Frame", { Size = UDim2.new(1,-24,0,5), Position = UDim2.new(0, 12, 0, 22),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, card)
    round(trackF, 3); stroke(trackF, C.border, 1, 0.6)
    local fill = mk("Frame", { Size = UDim2.new(0,0,1,0), BackgroundColor3 = C.accent,
        BorderSizePixel = 0, ZIndex = 5 }, trackF)
    round(fill, 3); grad(fill, C.accent, C.cyan, 0)
    local knob = mk("Frame", { Size = UDim2.new(0, 12, 0, 12), Position = UDim2.new(0,-6,0.5,-6),
        BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, ZIndex = 6 }, trackF)
    round(knob, 6)
    local db = mk("TextButton", { Size = UDim2.new(1,18,1,22), Position = UDim2.new(0,-9,0,-9),
        BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 7 }, trackF)
    local st = { Value = def }
    local function fmt(v)
        if decimals == -1 then return fmtNum(math.floor(v)) end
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
    st._cid = cid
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
    -- цветная кнопка: мягкий тонированный фон + цветной текст и обводка (не бьёт по глазам)
    local ckey = color and themeKeyOf(color) or nil
    local function colNow() return ckey and C[ckey] or color end
    local function tintBase() return colNow():Lerp(C.bg, 0.80) end
    local function tintHover() return colNow():Lerp(C.bg, 0.66) end
    local function tintText() return colNow():Lerp(C.text, 0.35) end
    local b = mk("TextButton", { Size = UDim2.new(1,0,0,height or 30),
        BackgroundColor3 = color and tintBase() or C.card2,
        BorderSizePixel = 0, Text = label, TextColor3 = color and tintText() or C.text,
        Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = false, Active = true,
        LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(b, 8)
    if color then
        local bst = stroke(b, colNow(), 1, 0.55)
        local function applyTint()
            b.BackgroundColor3 = tintBase()
            b.TextColor3 = tintText()
            bst.Color = colNow()
        end
        themeHook(b, applyTint)
        addHover(b, b, tintBase, tintHover)
    else
        stroke(b, C.border, 1, 0.35)
        addHover(b, b, function() return C.card2 end, function() return C.hover end)
    end
    b.MouseButton1Click:Connect(function() spcall(cb) end)
    return b
end
local function badge(parent, text, color, order, height)
    local l = mk("TextLabel", { Size = UDim2.new(1,0,0,height or 22), BackgroundColor3 = C.bgDeep,
        BorderSizePixel = 0, Text = text, TextColor3 = color or C.cyan,
        Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(l, 7); stroke(l, color or C.cyan, 1, 0.6); pad(l, 2)
    return l
end
local function mkInput(parent, placeholder, init, cb, order, height)
    local wrap = mk("Frame", { Size = UDim2.new(1,0,0,height or 30), BackgroundColor3 = C.card,
        BorderSizePixel = 0, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(wrap, 8); local wst = stroke(wrap, C.border, 1, 0.35)
    mk("TextLabel", { Size = UDim2.new(0, 18, 1, 0), Position = UDim2.new(0, 8, 0, 0),
        BackgroundTransparency = 1, Text = "🔍", TextColor3 = C.dim,
        Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 }, wrap)
    local tb = mk("TextBox", { Size = UDim2.new(1,-36,1,0), Position = UDim2.new(0, 26, 0, 0),
        BackgroundTransparency = 1, Text = init or "", PlaceholderText = placeholder or "",
        PlaceholderColor3 = C.dim, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false, ZIndex = 4 }, wrap)
    tb.Focused:Connect(function()
        spcall(function() tween(wst, TweenInfo.new(0.12), {Color = C.accent, Transparency = 0.1}) end)
    end)
    tb.FocusLost:Connect(function()
        spcall(function() tween(wst, TweenInfo.new(0.12), {Color = C.border, Transparency = 0.3}) end)
    end)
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
    local b = mk("TextButton", { Size = UDim2.new(1,0,0,height or 28), BackgroundColor3 = C.card,
        BorderSizePixel = 0, Text = "", TextColor3 = C.text, Font = Enum.Font.GothamBold,
        TextSize = 10, AutoButtonColor = false, Active = true, LayoutOrder = order or 0, ZIndex = 3 }, parent)
    round(b, 8); stroke(b, C.border, 1, 0.35)
    addHover(b, b, function() return C.card end, function() return C.card2 end)
    local lbl = mk("TextLabel", { Size = UDim2.new(1,-36,1,0), Position = UDim2.new(0, 12, 0, 0),
        BackgroundTransparency = 1, Text = "", TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 }, b)
    local chev = mk("Frame", { Size = UDim2.new(0, 18, 0, 18), Position = UDim2.new(1, -24, 0.5, -9),
        BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, b)
    round(chev, 6)
    mk("TextLabel", { Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "▾", TextColor3 = C.accent,
        Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5 }, chev)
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

-- ═══════════ ITEM LIST + LOCATION FILTER ═══════════
-- forward (нужно снаружи этого блока)
local itemListSF, itemListStats, SORTERS, _listRenderSeq
do
    itemListSF, itemListStats = itemListSF, itemListStats

    -- Компараторы списка: единая таблица, чтобы сортировка была предсказуемой и с tie-break по дистанции
    local KIND_RANK = {fruit=1, egg=2, prompt=3, click=4, tool=5, touch=6, npc=7, location=8}
    SORTERS = {
        dist_asc  = function(a, b) if a.dist ~= b.dist then return a.dist < b.dist end return a.uid < b.uid end,
        dist_desc = function(a, b) if a.dist ~= b.dist then return a.dist > b.dist end return a.uid < b.uid end,
        name_asc  = function(a, b)
            local an, bn = string.lower(a.name), string.lower(b.name)
            if an ~= bn then return an < bn end
            return a.dist < b.dist
        end,
        name_desc = function(a, b)
            local an, bn = string.lower(a.name), string.lower(b.name)
            if an ~= bn then return an > bn end
            return a.dist < b.dist
        end,
        kind = function(a, b)
            local ar, br = KIND_RANK[a.kind] or 99, KIND_RANK[b.kind] or 99
            if ar ~= br then return ar < br end
            return a.dist < b.dist
        end,
        loc = function(a, b)
            local al, bl = a.location or "", b.location or ""
            if al ~= bl then return al < bl end
            return a.dist < b.dist
        end,
        new = function(a, b) return a.uid > b.uid end,
        untaken = function(a, b)
            local at, bt = S.Progress[a.key] == true, S.Progress[b.key] == true
            if at ~= bt then return not at end
            return a.dist < b.dist
        end,
    }

    _listRenderSeq = 0
end
refreshItemList = function()
    if not itemListSF then return end
    S._lastListRefresh = tick()
    _listRenderSeq = _listRenderSeq + 1
    local mySeq = _listRenderSeq
    for _, c in ipairs(itemListSF:GetChildren()) do
        if c:IsA("Frame") then c:Destroy() end
    end
    S._itemRows = {}
    local q = string.lower(S.ListQuery or "")
    local filter = S.ListFilter or "all"
    local sort = S.ListSort or "dist_asc"
    local loc = S.ListLocation or "all"
    local r0 = getRoot()
    local myPos = r0 and r0.Position or nil
    local list = {}
    for _, item in ipairs(S.Items) do
        if item.obj and item.obj.Parent then
            -- дистанция всегда свежая относительно текущей позиции игрока
            if myPos then item.dist = (item.pos - myPos).Magnitude end
            local taken = S.Progress[item.key] == true
            local keep = true
            if filter == "not_taken" and taken then keep = false end
            if filter == "taken" and not taken then keep = false end
            if filter ~= "all" and filter ~= "not_taken" and filter ~= "taken" then
                if item.kind ~= filter then keep = false end
            end
            if loc ~= "all" and item.location ~= loc then keep = false end
            if q ~= "" and not string.lower(item.name):find(q, 1, true) then keep = false end
            if keep then table.insert(list, item) end
        end
    end
    table.sort(list, SORTERS[sort] or SORTERS.dist_asc)
    local totalShown = #list
    if itemListStats then
        itemListStats.Text = ("%d / %d"):format(totalShown, #S.Items)
    end
    pcall(function() itemListSF.AutomaticSize = Enum.AutomaticSize.None end)
    itemListSF.Size = UDim2.new(1, 0, 0, 0)
    if totalShown == 0 then return end

    local ROW_H, GAP = 30, 3
    local function buildRow(item, order)
        local row = mk("Frame", { Size = UDim2.new(1, 0, 0, ROW_H), BackgroundColor3 = C.card,
            BorderSizePixel = 0, LayoutOrder = order, ZIndex = 3 }, itemListSF)
        round(row, 7); stroke(row, C.border, 1, 0.4)
        addHover(row, row, function() return C.card end, function() return C.card2 end)
        local kInfo = KIND_INFO[item.kind] or KIND_INFO.prompt
        local taken = S.Progress[item.key] == true
        mk("TextLabel", { Size = UDim2.new(0, 20, 1, 0), Position = UDim2.new(0, 4, 0, 0),
            BackgroundTransparency = 1, Text = kInfo.icon, TextColor3 = kInfo.color,
            Font = Enum.Font.GothamBold, TextSize = 12, ZIndex = 4 }, row)
        local nm = mk("TextLabel", { Size = UDim2.new(1, -118, 0, 13), Position = UDim2.new(0, 26, 0, 2),
            BackgroundTransparency = 1, Text = item.name, TextColor3 = taken and C.green or C.text,
            Font = Enum.Font.GothamSemibold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 }, row)
        mk("TextLabel", { Size = UDim2.new(1, -118, 0, 10), Position = UDim2.new(0, 26, 0, 16),
            BackgroundTransparency = 1, Text = (item.location or "?") .. " · " .. fmtDist(item.dist),
            TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 }, row)
        local tpBtn = mk("TextButton", { Size = UDim2.new(0, 28, 0, 22), Position = UDim2.new(1, -60, 0.5, -11),
            BackgroundColor3 = C.accent:Lerp(C.bg, 0.74), BorderSizePixel = 0, Text = "TP",
            TextColor3 = C.accent:Lerp(C.text, 0.35),
            Font = Enum.Font.GothamBold, TextSize = 9, AutoButtonColor = false, ZIndex = 5 }, row)
        round(tpBtn, 5)
        themeHook(tpBtn, function()
            tpBtn.BackgroundColor3 = C.accent:Lerp(C.bg, 0.74)
            tpBtn.TextColor3 = C.accent:Lerp(C.text, 0.35)
        end)
        tpBtn.MouseButton1Click:Connect(function()
            spcall(function() tpTo(item.pos + Vector3.new(0, 3, 0)) end)
        end)
        local markBtn = mk("TextButton", { Size = UDim2.new(0, 22, 0, 22), Position = UDim2.new(1, -28, 0.5, -11),
            BackgroundColor3 = taken and C.green or C.card2, BorderSizePixel = 0,
            Text = taken and "✓" or "", TextColor3 = taken and C.bgDeep or C.text2,
            Font = Enum.Font.GothamBlack, TextSize = 10, AutoButtonColor = false, ZIndex = 5 }, row)
        round(markBtn, 5)
        markBtn.MouseButton1Click:Connect(function()
            if S.Progress[item.key] then S.Progress[item.key] = nil else S.Progress[item.key] = true end
            spcall(refreshItemList)
        end)
        S._itemRows[item.uid] = { nm = nm, markBtn = markBtn, row = row }
    end

    -- Полный список: рисуем ВСЕ найденные строки партиями, чтобы не подвешивать кадр
    local BATCH = 150
    task.spawn(function()
        local order = 0
        for idx = 1, totalShown do
            if mySeq ~= _listRenderSeq then return end
            local item = list[idx]
            if item.obj and item.obj.Parent then
                order = order + 1
                spcall(buildRow, item, order)
            end
            if idx % BATCH == 0 then
                if itemListSF then
                    itemListSF.Size = UDim2.new(1, 0, 0, math.max(0, order * (ROW_H + GAP) - GAP))
                end
                task.wait()
            end
        end
        if mySeq == _listRenderSeq and itemListSF then
            itemListSF.Size = UDim2.new(1, 0, 0, math.max(0, order * (ROW_H + GAP) - GAP))
        end
    end)
end

-- ═══════════ TAB FARM ═══════════
-- forward (нужно снаружи этого блока)
local wpHost, refreshWaypointList, addWaypoint
do
    local scanBtn
    local function startScan()
        if S.ScanRunning then return end
        S.ScanRunning = true
        S.ScanAbort = false
        if scanBtn then scanBtn.Text = "⏹ Остановить скан" end
        showLoadOverlay()
        S.ScanThread = task.spawn(function()
            spcall(function()
                scanAllProgressive(updateLoadProgress)
            end)
            S.ScanRunning = false; S.ScanComplete = true
            if scanBtn then scanBtn.Text = "🔍 Сканировать" end
            hideLoadOverlay()
            -- добираем объекты, появившиеся в workspace во время скана
            if #S.Inc.queue > 0 and not S.Inc.scheduled then
                S.Inc.scheduled = true
                spcall(processIncQueue)
            end
            if S.ItemESP.on and refreshItemESP then spcall(refreshItemESP) end
            spcall(refreshItemList)
            if locDD then spcall(locDD.Refresh) end
            spcall(function() progressBar.Size = UDim2.new(1, 0, 1, 0) end)
            S._lastEventText = ("Скан: найдено %d за %.1fс"):format(#S.Items, S.ScanStats.time or 0)
            sound(SFX.ok)
        end)
    end

    section(tabFarm, "Сканер", "🔍", 0, C.accent)
    scanBtn = button(tabFarm, "🔍 Сканировать", C.accent, function()
        if S.ScanRunning then
            S.ScanAbort = true
            S._lastEventText = "Скан: остановка..."
            return
        end
        startScan()
    end, 1)

    button(tabFarm, "💾 Запомнить спавн", C.green, function()
        if rememberSpawn() then
            sound(SFX.ok)
            S._lastEventText = "Спавн сохранён"
        else
            sound(SFX.fail)
            S._lastEventText = "Спавн: нет персонажа"
        end
    end, 2)

    local tpSpawnBtn = button(tabFarm, ("🏠 ТП на спавн (%s)"):format(S.Hotkeys.spawn), C.cyan, function()
        if forceTPSpawn(false, false, "кнопка") then
            sound(SFX.spawn)
        else
            sound(SFX.fail)
            S._lastEventText = "Спавн не задан"
        end
    end, 3)

    section(tabFarm, "Телепорт", "🌀", 4, C.neon)
    do
        local tpOptions = {"мгновенный", "бег", "полёт"}
        local tpValues = {"instant", "run", "fly"}
        local tpInit = 1
        for i, v in ipairs(tpValues) do if v == S.TPMode then tpInit = i end end
        cycleBtn(tabFarm, "Режим ТП", tpOptions, tpInit, function(_, idx)
            S.TPMode = tpValues[idx] or "instant"
            S._lastEventText = "Режим ТП: " .. S.TPMode
            saveCfg()
        end, 5)
    end

    -- Точки (waypoints)
    wpHost = wpHost
    refreshWaypointList = function()
        if not wpHost then return end
        for _, c in ipairs(wpHost:GetChildren()) do
            if c:IsA("Frame") then c:Destroy() end
        end
        if #S.Waypoints == 0 then
            local empty = mk("Frame", { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1,
                LayoutOrder = 1, ZIndex = 3 }, wpHost)
            mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "точек пока нет",
                TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 9,
                TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, empty)
            return
        end
        for i, w in ipairs(S.Waypoints) do
            local wi = i
            local row = mk("Frame", { Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = C.card,
                BorderSizePixel = 0, LayoutOrder = wi, ZIndex = 3 }, wpHost)
            round(row, 7); stroke(row, C.border, 1, 0.35)
            addHover(row, row, function() return C.card end, function() return C.card2 end)
            mk("TextLabel", { Size = UDim2.new(1, -92, 0, 12), Position = UDim2.new(0, 8, 0, 2),
                BackgroundTransparency = 1, Text = w.name, TextColor3 = C.text,
                Font = Enum.Font.GothamSemibold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 }, row)
            mk("TextLabel", { Size = UDim2.new(1, -92, 0, 10), Position = UDim2.new(0, 8, 0, 15),
                BackgroundTransparency = 1,
                Text = ("%d, %d, %d"):format(math.floor(w.pos.X), math.floor(w.pos.Y), math.floor(w.pos.Z)),
                TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 8,
                TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, row)
            local tpBtn = mk("TextButton", { Size = UDim2.new(0, 28, 0, 20), Position = UDim2.new(1, -60, 0.5, -10),
                BackgroundColor3 = C.accent:Lerp(C.bg, 0.74), BorderSizePixel = 0, Text = "TP",
                TextColor3 = C.accent:Lerp(C.text, 0.35),
                Font = Enum.Font.GothamBold, TextSize = 9, AutoButtonColor = false, ZIndex = 5 }, row)
            round(tpBtn, 5)
            themeHook(tpBtn, function()
                tpBtn.BackgroundColor3 = C.accent:Lerp(C.bg, 0.74)
                tpBtn.TextColor3 = C.accent:Lerp(C.text, 0.35)
            end)
            tpBtn.MouseButton1Click:Connect(function()
                spcall(function()
                    tpTo(w.pos + Vector3.new(0, 3, 0))
                    sound(SFX.tp)
                    S._lastEventText = ("ТП → %s"):format(w.name)
                end)
            end)
            local delBtn = mk("TextButton", { Size = UDim2.new(0, 22, 0, 20), Position = UDim2.new(1, -28, 0.5, -10),
                BackgroundColor3 = C.red:Lerp(C.bg, 0.76), BorderSizePixel = 0, Text = "✕",
                TextColor3 = C.red:Lerp(C.text, 0.3),
                Font = Enum.Font.GothamBold, TextSize = 9, AutoButtonColor = false, ZIndex = 5 }, row)
            round(delBtn, 5)
            themeHook(delBtn, function()
                delBtn.BackgroundColor3 = C.red:Lerp(C.bg, 0.76)
                delBtn.TextColor3 = C.red:Lerp(C.text, 0.3)
            end)
            delBtn.MouseButton1Click:Connect(function()
                spcall(function()
                    table.remove(S.Waypoints, wi)
                    saveCfg()
                    refreshWaypointList()
                end)
            end)
        end
    end

    addWaypoint = function()
        local r = getRoot()
        if not r then
            sound(SFX.fail)
            S._lastEventText = "Точка: нет персонажа"
            return
        end
        table.insert(S.Waypoints, { name = ("Точка %d"):format(#S.Waypoints + 1), pos = r.Position })
        saveCfg()
        refreshWaypointList()
        sound(SFX.ok)
        S._lastEventText = ("Точка сохранена (%d)"):format(#S.Waypoints)
    end
end

section(tabFarm, "Точки", "📍", 6, C.cyan)
button(tabFarm, "📍 Сохранить текущую позицию", C.green, addWaypoint, 7)
wpHost = mk("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1,
    BorderSizePixel = 0, LayoutOrder = 8, ZIndex = 2 }, tabFarm)
pcall(function() wpHost.AutomaticSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, wpHost)
refreshWaypointList()

section(tabFarm, "Настройки скана", "⚙", 9, C.accent2)
toggle(tabFarm, "Глубокий скан (по ключевым словам)", S.DeepScan, function(v)
    S.DeepScan = v; saveCfg()
end, 10)
slider(tabFarm, "Радиус скана (студы)", 500, 1000000, math.clamp(S.ScanRange, 500, 1000000), function(v)
    S.ScanRange = v; saveCfg()
end, 11)
toggle(tabFarm, "ESP предметов", S.ItemESP.on, function(v)
    if v then startItemESP() else stopItemESP() end
    saveCfg()
end, 12)
toggle(tabFarm, "Инкрементальный скан (новые объекты)", S.Incremental, function(v)
    S.Incremental = v
    if v then S.Inc.dirty = true end
    saveCfg()
end, 13)

section(tabFarm, "Найденные объекты", "📦", 14, C.gold)
mkInput(tabFarm, "Поиск по названию...", S.ListQuery, function(t)
    S.ListQuery = t
    spcall(refreshItemList)
end, 15)
do
    local filterOptions = {"все", "не взято", "взято", "🍎 фрукты", "🥚 яйца", "🔘 промпты", "👆 клики", "🛠 тулзы", "👋 касания", "👤 нпс", "📍 локации"}
    local filterValues  = {"all", "not_taken", "taken", "fruit", "egg", "prompt", "click", "tool", "touch", "npc", "location"}
    local filterInit = 1
    for i, v in ipairs(filterValues) do if v == S.ListFilter then filterInit = i end end
    cycleBtn(tabFarm, "Фильтр", filterOptions, filterInit, function(_, idx)
        S.ListFilter = filterValues[idx] or "all"
        saveCfg(); spcall(refreshItemList)
    end, 16)

    local sortOptions = {"ближе сначала", "дальше сначала", "имя А-Я", "имя Я-А", "тип", "локация", "новые", "невзятые"}
    local sortValues  = {"dist_asc", "dist_desc", "name_asc", "name_desc", "kind", "loc", "new", "untaken"}
    local sortInit = 1
    for i, v in ipairs(sortValues) do if v == S.ListSort then sortInit = i end end
    cycleBtn(tabFarm, "Сортировка", sortOptions, sortInit, function(_, idx)
        S.ListSort = sortValues[idx] or "dist_asc"
        saveCfg(); spcall(refreshItemList)
    end, 17)
end

do
    local locOptions = {"все локации"}
    local locValues = {"all"}
    local _, _, locSet = cycleBtn(tabFarm, "Локация", locOptions, 1, function(_, idx)
        S.ListLocation = locValues[idx] or "all"
        saveCfg(); spcall(refreshItemList)
    end, 18)
    locDD = { Refresh = function()
        local seen, list, vals = {}, {"все локации"}, {"all"}
        for _, it in ipairs(S.Items) do
            local l = it.location
            if l and not seen[l] then seen[l] = true; table.insert(list, l); table.insert(vals, l) end
        end
        for i = #locOptions, 1, -1 do locOptions[i] = nil end
        for i = #locValues, 1, -1 do locValues[i] = nil end
        for i, v in ipairs(list) do locOptions[i] = v end
        for i, v in ipairs(vals) do locValues[i] = v end
        local idx = 1
        for i, v in ipairs(locValues) do if v == S.ListLocation then idx = i; break end end
        if S.ListLocation ~= locValues[idx] then S.ListLocation = locValues[idx] end
        locSet(idx)
    end }
end

itemListStats = badge(tabFarm, "0 / 0", C.cyan, 19, 20)
itemListSF = mk("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1,
    BorderSizePixel = 0, LayoutOrder = 20, ZIndex = 2 }, tabFarm)
pcall(function() itemListSF.AutomaticSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, itemListSF)

-- ═══════════ TAB ADMIN ═══════════
section(tabAdmin, "Движение", "🏃", 0, C.green)
toggle(tabAdmin, "Speed", S.Speed.on, function(v) setSpeed(v, S.Speed.val); saveCfg() end, 1)
slider(tabAdmin, "Скорость ходьбы", 16, 500, math.clamp(S.Speed.val, 16, 500), function(v)
    S.Speed.val = v; if S.Speed.on then setSpeed(true, v) end; saveCfg()
end, 2)
toggle(tabAdmin, "JumpPower", S.Jump.on, function(v) setJump(v, S.Jump.val); saveCfg() end, 3)
slider(tabAdmin, "Сила прыжка", 50, 1000, math.clamp(S.Jump.val, 50, 1000), function(v)
    S.Jump.val = v; if S.Jump.on then setJump(true, v) end; saveCfg()
end, 4)
toggle(tabAdmin, "Fly", S.Fly.on, function(v)
    if v then startFly() else stopFly() end
    saveCfg()
end, 5)
slider(tabAdmin, "Скорость полёта", 20, 500, math.clamp(S.Fly.speed, 20, 500), function(v)
    S.Fly.speed = v; saveCfg()
end, 6)
toggle(tabAdmin, "Noclip", S.Noclip.on, function(v)
    if v then startNoclip() else stopNoclip() end
    saveCfg()
end, 7)
toggle(tabAdmin, "AntiVoid", S.AntiVoid.on, function(v)
    if v then startAntiVoid() else stopAntiVoid() end
    saveCfg()
end, 8)
toggle(tabAdmin, "AntiRagdoll", S.AntiRagdoll.on, function(v)
    if v then startAntiRagdoll() else stopAntiRagdoll() end
    saveCfg()
end, 9)
toggle(tabAdmin, "ClickTP (по выбранному режиму ТП)", S.ClickTP.on, function(v)
    if v then startClickTP() else stopClickTP() end
    saveCfg()
end, 10)
toggle(tabAdmin, "Размер персонажа", S.CharScale.on, function(v)
    if v then startCharScale() else stopCharScale() end
    saveCfg()
end, 11)
slider(tabAdmin, "Масштаб персонажа", 0.5, 3, math.clamp(S.CharScale.val, 0.5, 3), function(v)
    S.CharScale.val = v; if S.CharScale.on then applyCharScale() end; saveCfg()
end, 12, 2)

section(tabAdmin, "Бой", "⚔", 13, C.red)
toggle(tabAdmin, "OneShot (оружие + аура)", S.OneShot.on, function(v)
    if v then startOneShot() else stopOneShot() end
    saveCfg()
end, 14)
toggle(tabAdmin, "God mode", S.God, function(v)
    S.God = v
    if v then startGod() else stopGod() end
    saveCfg()
end, 15)

section(tabAdmin, "Визуал", "👁", 16, C.neon)
toggle(tabAdmin, "Fullbright", S.Fullbright.on, function(v)
    if v then startFullbright() else stopFullbright() end
    saveCfg()
end, 17)
toggle(tabAdmin, "Invisible", S.Invisible.on, function(v)
    if v then startInvisible() else stopInvisible() end
    saveCfg()
end, 18)
toggle(tabAdmin, "ESP игроков", S.ESPPlayers.on, function(v)
    if v then startPlayerESP() else stopPlayerESP() end
    saveCfg()
end, 19)
toggle(tabAdmin, "Freecam", S.Freecam.on, function(v)
    if v then startFreecam() else stopFreecam() end
end, 20)

do
    local specOptions = {"выкл"}
    local specValues = {nil}
    local _, _, specSet = cycleBtn(tabAdmin, "Наблюдение", specOptions, 1, function(_, idx)
        local plr = specValues[idx]
        if plr and plr.Character then
            if startSpectate(plr) then S._lastEventText = "Спектатим: " .. plr.Name else stopSpectate() end
        else
            stopSpectate()
        end
    end, 21)

    local function refreshSpectateOptions()
        local list, vals = {"выкл"}, {nil}
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then table.insert(list, p.Name); table.insert(vals, p) end
        end
        local changed = (#list ~= #specOptions)
        if not changed then
            for i = 1, #list do
                if list[i] ~= specOptions[i] then changed = true; break end
            end
        end
        if not changed then return end
        for i = #specOptions, 1, -1 do specOptions[i] = nil end
        for i = #specValues, 1, -1 do specValues[i] = nil end
        for i, v in ipairs(list) do specOptions[i] = v; specValues[i] = vals[i] end
        local sel = 1
        if S.Spectate.target then
            for i, v in ipairs(specValues) do if v == S.Spectate.target then sel = i; break end end
        end
        specSet(sel)
    end
    local _specTick = 0
    track("spectateRefresh", RunService.Heartbeat:Connect(function()
        -- обновляем список игроков раз в секунду
        local now = tick()
        if now - _specTick > 1 then
            _specTick = now
            spcall(refreshSpectateOptions)
        end
    end))
end

section(tabAdmin, "Прочее", "🧩", 22, C.gold)
toggle(tabAdmin, "Anti-AFK", S.AFK, function(v)
    if v then startAFK() else stopAFK() end
    saveCfg()
end, 23)
button(tabAdmin, "🧹 Сбросить прогресс", C.red, function()
    clearProg()
    spcall(refreshItemList)
    S._lastEventText = "Прогресс сброшен"
end, 24)

section(tabAdmin, "Тема", "🎨", 25, C.accent2)
do
    local themeOptions, themeValues = {}, {}
    for _, id in ipairs(THEME_ORDER) do
        table.insert(themeOptions, THEME_LABELS[id])
        table.insert(themeValues, id)
    end
    local init = 1
    for i, v in ipairs(themeValues) do if v == S.Theme then init = i end end
    cycleBtn(tabAdmin, "Тема оформления", themeOptions, init, function(_, idx)
        local id = themeValues[idx]
        if applyTheme(id) then
            saveCfg()
            S._lastEventText = "Тема: " .. tostring(THEME_LABELS[id])
            toast("Тема: " .. tostring(THEME_LABELS[id]), C.accent)
        end
    end, 26)
end

section(tabAdmin, "Хоткей", "⌨", 27, C.neon)
badge(tabAdmin, "Q — мгновенный ТП на спавн", C.text2, 28)

-- ═══════════ TAB AUTOFARM ═══════════
section(tabAuto, "Автофарм", "🤖", 0, C.green)
toggle(tabAuto, "Автофарм", S.AutoFarm.on, function(v)
    if v then startAutoFarm() else stopAutoFarm() end
    saveCfg()
end, 1)

do
    local modeOptions = {"всё", "🍎 фрукты", "🥚 яйца", "🔘 промпты", "👆 клики", "🛠 тулзы", "👋 касания", "👤 нпс"}
    local modeValues  = {"all", "fruit", "egg", "prompt", "click", "tool", "touch", "npc"}
    local modeInit = 1
    for i, v in ipairs(modeValues) do if v == S.AutoFarm.mode then modeInit = i end end
    cycleBtn(tabAuto, "Режим", modeOptions, modeInit, function(_, idx)
        S.AutoFarm.mode = modeValues[idx] or "all"
        saveCfg()
    end, 2)
end
slider(tabAuto, "Задержка между целями (сек)", 0.05, 1.5, math.clamp(S.AutoFarm.delay, 0.05, 1.5), function(v)
    S.AutoFarm.delay = v; saveCfg()
end, 3, 2)
toggle(tabAuto, "Возврат на спавн после сбора", S.AutoFarm.returnSpawn, function(v)
    S.AutoFarm.returnSpawn = v; saveCfg()
end, 4)
toggle(tabAuto, "Сначала добирать текущую локацию", S.AutoFarm.locationQueue, function(v)
    S.AutoFarm.locationQueue = v; saveCfg()
end, 5)
do
    local orderOptions = {"дальние сначала", "ближние сначала"}
    local orderValues  = {"far", "near"}
    local orderInit = (S.AutoFarm.order == "near") and 2 or 1
    cycleBtn(tabAuto, "Порядок обхода", orderOptions, orderInit, function(_, idx)
        S.AutoFarm.order = orderValues[idx] or "far"
        S._lastEventText = "Автофарм: " .. (S.AutoFarm.order == "far" and "с самого дальнего" or "с ближайшего")
        saveCfg()
    end, 6)
end

local afTotalBadge = badge(tabAuto, "цели: 0", C.text2, 7)
local afTakenBadge = badge(tabAuto, "взято: 0", C.green, 8)
local afFailBadge  = badge(tabAuto, "провалено: 0", C.red, 9)
local afStatusBadge = badge(tabAuto, "—", C.cyan, 10)
button(tabAuto, "🧹 Сбросить прогресс", C.red, function()
    clearProg()
    spcall(refreshItemList)
end, 11)

-- ═══════════ TAB VALUES: валюты / энергия / скорость ═══════════
-- Сканирует числовые значения игры (leaderstats, статы игрока, атрибуты, Humanoid,
-- значения с «валютными» именами в PlayerGui/ReplicatedStorage) и на каждое
-- найденное значение автоматически создаёт ползунок для изменения.
-- forward (нужно снаружи этого блока)
local readVal, valHost, valBadge, renderValList, scanValsAndRender
do
    local VAL_HINTS = {"coin","cash","gem","gold","money","token","credit","crystal","diamond","ruby","shard","soul",
        "energy","stamina","mana","power","speed","xp","exp","level","point","ticket","key","fuel","health","hp",
        "shield","strength","luck","rebirth","buck","bux","silver","bronze","star","dust","essence","candy","charge",
        "battery","oxygen","hunger","thirst","currency","wallet","balance","stat"}
    local VAL_SPEED_WORDS = {"speed","jump","walk"}
    local VAL_ENERGY_WORDS = {"energy","stamina","mana","fuel","charge","battery","oxygen","hunger","thirst","power"}
    local VAL_GEM_WORDS = {"gem","diamond","crystal","ruby","shard"}
    local VAL_COIN_WORDS = {"coin","gold","cash","money","silver","bronze","buck","bux","token","credit"}

    local function valHas(low, words)
        for _, w in ipairs(words) do
            if string.find(low, w, 1, true) then return true end
        end
        return false
    end
    local function valIcon(name, key)
        local low = string.lower(tostring(name or ""))
        if key == "WalkSpeed" or key == "JumpPower" or key == "JumpHeight" or valHas(low, VAL_SPEED_WORDS) then return "🏃" end
        if valHas(low, VAL_ENERGY_WORDS) then return "⚡" end
        if low == "hp" or string.find(low, "health", 1, true) or string.find(low, "shield", 1, true) then return "❤" end
        if valHas(low, VAL_GEM_WORDS) then return "💎" end
        if valHas(low, VAL_COIN_WORDS) then return "💰" end
        return "🔢"
    end
    local function valNiceMax(v)
        v = tonumber(v) or 0
        if v <= 1000 then return 1000 end
        local okL, e = pcall(function() return math.ceil(math.log10(v * 2)) end)
        local m = (okL and e) and (10 ^ e) or (v * 2)
        if m < v then m = v * 2 end
        return math.min(m, 1e15)
    end
    local function valRange(name, key, v)
        if key == "WalkSpeed" then return 0, 500, 1 end
        if key == "JumpPower" then return 0, 1000, 1 end
        if key == "JumpHeight" then return 0, 500, 1 end
        local low = string.lower(tostring(name or ""))
        if valHas(low, VAL_SPEED_WORDS) then return 0, 500, 1 end
        return 0, math.max(1000, valNiceMax(v)), -1
    end
    readVal = function(e)
        if e.kind == "value" or e.kind == "strvalue" then
            if e.obj and e.obj.Parent then
                local ok, v = pcall(function() return e.obj.Value end)
                if not ok then return nil end
                if type(v) == "number" then return v end
                if type(v) == "string" then return tonumber((v:gsub("%s", ""))) end
            end
        elseif e.kind == "attr" then
            local target = e.obj or LP
            local ok, v = pcall(function() return target:GetAttribute(e.key) end)
            if ok and type(v) == "number" then return v end
        elseif e.kind == "prop" then
            local h = getHum()
            if h then
                local ok, v = pcall(function() return h[e.key] end)
                if ok and type(v) == "number" then return v end
            end
        end
        return nil
    end
    local function applyVal(e, v)
        if type(v) ~= "number" or v ~= v then return end
        if e.kind == "value" then
            local o = e.obj
            if not (o and o.Parent) then return end
            if o:IsA("IntValue") or o:IsA("IntConstrainedValue") then v = math.floor(v + 0.5) end
            if o:IsA("IntConstrainedValue") then
                local lo, hi = o.MinValue, o.MaxValue
                if type(lo) == "number" and type(hi) == "number" and hi >= lo then v = math.clamp(v, lo, hi) end
            end
            spcall(function() o.Value = v end)
        elseif e.kind == "strvalue" then
            local o = e.obj
            if not (o and o.Parent) then return end
            local s = (math.abs(v - math.floor(v + 0.5)) < 0.05) and tostring(math.floor(v + 0.5)) or tostring(v)
            spcall(function() o.Value = s end)
        elseif e.kind == "attr" then
            local target = e.obj or LP
            spcall(function() target:SetAttribute(e.key, v) end)
        elseif e.kind == "prop" then
            local h = getHum()
            if h then spcall(function() h[e.key] = v end) end
        end
        e.value = v
    end

    local function scanVals()
        local list, seen = {}, {}
        local function push(e)
            if seen[e.id] then return end
            seen[e.id] = true
            table.insert(list, e)
        end
        local function pushValueObj(o, source)
            local okV, v = pcall(function() return o.Value end)
            if not okV then return end
            local isStr = false
            if type(v) == "string" then
                local n = tonumber((v:gsub("%s", "")))
                if not n then return end
                v = n; isStr = true
            elseif type(v) ~= "number" then
                return
            end
            local min, max, dec = valRange(o.Name, nil, v)
            push({ id = "v:" .. o:GetFullName(), kind = isStr and "strvalue" or "value", obj = o, name = o.Name, source = source,
                value = v, min = min, max = max, decimals = dec, icon = valIcon(o.Name) })
        end
        -- 1) значения самого игрока: leaderstats, статы, скрытые Value-объекты (PlayerGui — отдельно ниже)
        local okD, lpDesc = pcall(function() return LP:GetDescendants() end)
        if okD and lpDesc then
            for _, o in ipairs(lpDesc) do
                if o:IsA("ValueBase") and not (PlayerGui and o:IsDescendantOf(PlayerGui)) then
                    local src, inLS = "Player", false
                    local cur = o.Parent
                    while cur and cur ~= LP do
                        if cur.Name == "leaderstats" then inLS = true; break end
                        cur = cur.Parent
                    end
                    if inLS then src = "leaderstats"
                    elseif o.Parent and o.Parent ~= LP then src = o.Parent.Name end
                    pushValueObj(o, src)
                end
            end
        end
        -- 2) числовые атрибуты: игрок, персонаж, Humanoid
        local function pushAttrsOf(obj, source, prefix)
            if not obj then return end
            local okA, attrs = pcall(function() return obj:GetAttributes() end)
            if not okA or type(attrs) ~= "table" then return end
            for k, v in pairs(attrs) do
                if type(v) == "number" then
                    local min, max, dec = valRange(k, nil, v)
                    push({ id = prefix .. ":" .. tostring(k), kind = "attr", obj = obj, key = k, name = tostring(k),
                        source = source, value = v, min = min, max = max, decimals = dec, icon = valIcon(k) })
                end
            end
        end
        local char = LP.Character
        local hum = getHum()
        pushAttrsOf(LP, "атрибут", "a")
        pushAttrsOf(char, "персонаж", "ca")
        pushAttrsOf(hum, "Humanoid", "ha")
        -- 3) скорость и прыжок персонажа
        local h = hum
        if h then
            local function pushProp(key, label)
                local okP, v = pcall(function() return h[key] end)
                if okP and type(v) == "number" then
                    local min, max, dec = valRange(label, key, v)
                    push({ id = "p:" .. key, kind = "prop", key = key, name = label, source = "Humanoid",
                        value = v, min = min, max = max, decimals = dec, icon = valIcon(label, key) })
                end
            end
            pushProp("WalkSpeed", "WalkSpeed")
            if h.UseJumpPower then pushProp("JumpPower", "JumpPower") else pushProp("JumpHeight", "JumpHeight") end
        end
        -- 4) все числовые значения в PlayerGui и ReplicatedStorage (сначала «валютные» имена, потом остальные)
        local function pushContainer(container, source, limit)
            if not container then return end
            local okC, desc = pcall(function() return container:GetDescendants() end)
            if not okC or not desc then return end
            local hinted, other = {}, {}
            for _, o in ipairs(desc) do
                if o:IsA("ValueBase") then
                    if matchKeywords(o.Name, VAL_HINTS) then table.insert(hinted, o) else table.insert(other, o) end
                end
            end
            local n = 0
            for _, o in ipairs(hinted) do
                if n >= limit then break end
                n = n + 1; pushValueObj(o, source)
            end
            for _, o in ipairs(other) do
                if n >= limit then break end
                n = n + 1; pushValueObj(o, source)
            end
        end
        pushContainer(PlayerGui, "PlayerGui", 120)
        pushContainer(ReplicatedStorage, "ReplicatedStorage", 120)

        local rank = { leaderstats = 1, Player = 2, ["атрибут"] = 3, ["персонаж"] = 4, Humanoid = 5, PlayerGui = 6, ReplicatedStorage = 7 }
        table.sort(list, function(a, b)
            local ra, rb = rank[a.source] or 9, rank[b.source] or 9
            if ra ~= rb then return ra < rb end
            local an, bn = string.lower(a.name), string.lower(b.name)
            if an ~= bn then return an < bn end
            return tostring(a.id) < tostring(b.id)
        end)
        S.Vals.list = list
        S.Vals.lastScan = tick()
        return #list
    end

    valHost, valBadge = valHost, valBadge
    local valRenderSeq = 0

    local function fmtRaw(v)
        v = tonumber(v) or 0
        if math.abs(v - math.floor(v + 0.5)) < 0.05 then return tostring(math.floor(v + 0.5)) end
        return string.format("%.2f", v)
    end
    local VAL_SUFFIX = {
        {"млрд", 1e9}, {"тыс", 1e3}, {"млн", 1e6},
        {"к", 1e3}, {"м", 1e6}, {"k", 1e3}, {"m", 1e6}, {"b", 1e9}, {"t", 1e12},
    }
    -- «сколько хочешь»: 1500000 / 1.5m / 2b / 3k / 10к / 2млн
    local function parseNum(s)
        if type(s) ~= "string" then return nil end
        local t = s:gsub("%s", ""):gsub(",", "."):lower()
        if t == "" then return nil end
        local mult = 1
        for _, pair in ipairs(VAL_SUFFIX) do
            local suf = pair[1]
            if #t > #suf and t:sub(-#suf) == suf then
                mult = pair[2]
                t = t:sub(1, -#suf - 1)
                break
            end
        end
        local n = tonumber(t)
        if not n then return nil end
        n = n * mult
        if n ~= n or n == math.huge or n == -math.huge then return nil end
        return n
    end

    -- Строка ресурса: название+источник, поле ручного ввода любого числа и ползунок под ним
    local function buildValRow(parent, e, order)
        local row = { entry = e, lastSet = e.value, focused = false }
        local card = mk("Frame", { Size = UDim2.new(1, 0, 0, 54), BackgroundColor3 = C.card,
            BorderSizePixel = 0, LayoutOrder = order, ZIndex = 3 }, parent)
        round(card, 8); stroke(card, C.border, 1, 0.4)
        mk("TextLabel", { Size = UDim2.new(1, -122, 0, 14), Position = UDim2.new(0, 12, 0, 6),
            BackgroundTransparency = 1, Text = e.icon .. " " .. tostring(e.name), TextColor3 = C.text,
            Font = Enum.Font.GothamSemibold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 }, card)
        mk("TextLabel", { Size = UDim2.new(1, -122, 0, 10), Position = UDim2.new(0, 12, 0, 20),
            BackgroundTransparency = 1, Text = tostring(e.source), TextColor3 = C.dim,
            Font = Enum.Font.GothamMedium, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 }, card)
        local box = mk("TextBox", { Size = UDim2.new(0, 96, 0, 20), Position = UDim2.new(1, -104, 0, 6),
            BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, Text = fmtRaw(e.value),
            TextColor3 = C.accent, PlaceholderText = "сколько хочешь",
            PlaceholderColor3 = C.dim, Font = Enum.Font.GothamBold, TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Center, ClearTextOnFocus = false, ZIndex = 5 }, card)
        round(box, 6); local bst = stroke(box, C.border2, 1, 0.5)
        row.box = box
        local trackF = mk("Frame", { Size = UDim2.new(1, -24, 0, 5), Position = UDim2.new(0, 12, 0, 40),
            BackgroundColor3 = C.bgDeep, BorderSizePixel = 0, ZIndex = 4 }, card)
        round(trackF, 3); stroke(trackF, C.border, 1, 0.6)
        local fill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.accent,
            BorderSizePixel = 0, ZIndex = 5 }, trackF)
        round(fill, 3); grad(fill, C.accent, C.cyan, 0)
        local knob = mk("Frame", { Size = UDim2.new(0, 12, 0, 12), Position = UDim2.new(0, -6, 0.5, -6),
            BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, ZIndex = 6 }, trackF)
        round(knob, 6)
        local hit = mk("TextButton", { Size = UDim2.new(1, 18, 1, 22), Position = UDim2.new(0, -9, 0, -8),
            BackgroundTransparency = 1, Text = "", Active = true, ZIndex = 7 }, trackF)
        local rmin, rmax = e.min, e.max
        local function draw(pct)
            pct = math.clamp(pct, 0, 1)
            fill.Size = UDim2.new(pct, 0, 1, 0)
            knob.Position = UDim2.new(pct, -6, 0.5, -6)
        end
        local function setVal(v, fire)
            if not fire and v > rmax then rmax = math.max(valNiceMax(v), 1000) end
            v = math.clamp(v, rmin, rmax)
            draw((v - rmin) / math.max(rmax - rmin, 1e-9))
            if not row.focused then box.Text = fmtRaw(v) end
            if fire then applyVal(e, v); row.lastSet = v end
        end
        row.setVal = setVal
        local function setX(x)
            local pct = math.clamp((x - trackF.AbsolutePosition.X) / math.max(trackF.AbsoluteSize.X, 1), 0, 1)
            setVal(rmin + (rmax - rmin) * pct, true)
        end
        slider_conn_seq = slider_conn_seq + 1
        local cid = slider_conn_seq
        table.insert(S.Vals.connIds, cid)
        local dg = false
        track("sliderBegin_" .. cid, hit.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 then dg = true; setX(i.Position.X) end
        end))
        track("sliderMove_" .. cid, UIS.InputChanged:Connect(function(i)
            if dg and i.UserInputType == Enum.UserInputType.MouseMovement then setX(i.Position.X) end
        end))
        track("sliderEnd_" .. cid, UIS.InputEnded:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 then dg = false end
        end))
        box.Focused:Connect(function()
            row.focused = true
            spcall(function() tween(bst, TweenInfo.new(0.12), {Color = C.accent, Transparency = 0.1}) end)
        end)
        box.FocusLost:Connect(function()
            row.focused = false
            spcall(function() tween(bst, TweenInfo.new(0.12), {Color = C.border2, Transparency = 0.5}) end)
            spcall(function()
                local n = parseNum(box.Text)
                if n == nil then
                    box.Text = fmtRaw(row.lastSet or e.value)
                    return
                end
                n = math.clamp(n, 0, 1e15)
                applyVal(e, n)
                local actual = readVal(e)
                if actual ~= nil then n = actual end
                if n > rmax then rmax = math.max(valNiceMax(n), 1000) end
                row.lastSet = n
                setVal(n, false)
                box.Text = fmtRaw(n)
            end)
        end)
        setVal(e.value, false)
        return row
    end

    renderValList = function()
        if not valHost then return end
        valRenderSeq = valRenderSeq + 1
        -- отключаем коннекты прошлых слайдеров и чистим строки
        for _, cid in ipairs(S.Vals.connIds) do
            untrack("sliderBegin_" .. cid); untrack("sliderMove_" .. cid); untrack("sliderEnd_" .. cid)
        end
        S.Vals.connIds = {}
        S.Vals.rows = {}
        for _, c in ipairs(valHost:GetChildren()) do
            if not c:IsA("UIListLayout") then c:Destroy() end
        end
        local q = string.lower(S.Vals.query or "")
        local shown = 0
        for _, e in ipairs(S.Vals.list) do
            local hay = string.lower(e.name .. " " .. tostring(e.source))
            if q == "" or string.find(hay, q, 1, true) then
                shown = shown + 1
                local row = buildValRow(valHost, e, shown)
                table.insert(S.Vals.rows, row)
            end
        end
        if shown == 0 then
            local empty = mk("Frame", { Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1,
                LayoutOrder = 1, ZIndex = 3 }, valHost)
            mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
                Text = (#S.Vals.list == 0 and "Ничего не найдено — нажми «Сканировать ресурсы»" or "Нет совпадений по фильтру"),
                TextColor3 = C.dim, Font = Enum.Font.GothamMedium, TextSize = 9,
                TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }, empty)
        end
        if valBadge then
            valBadge.Text = ("ползунков: %d  ·  найдено: %d"):format(shown, #S.Vals.list)
        end
    end

    scanValsAndRender = function()
        local n = scanVals()
        renderValList()
        if n > 0 then
            S._lastEventText = ("Ресурсы: найдено %d значений"):format(n)
            sound(SFX.ok)
        else
            S._lastEventText = "Ресурсы: значения не найдены"
            sound(SFX.fail)
        end
    end
end

section(tabVals, "Валюты · энергия · скорость", "💎", 0, C.accent2)
button(tabVals, "🔍 Сканировать ресурсы", C.accent, function() spcall(scanValsAndRender) end, 1)
badge(tabVals, "в поле введи любое число: 1500000 · 1.5m · 2b · 3k · 10к", C.text2, 2, 22)
valBadge = badge(tabVals, "ползунков: 0  ·  найдено: 0", C.text2, 3, 22)
mkInput(tabVals, "Фильтр по названию...", S.Vals.query, function(t)
    S.Vals.query = t
    spcall(renderValList)
end, 4)
valHost = mk("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1,
    BorderSizePixel = 0, LayoutOrder = 5, ZIndex = 2 }, tabVals)
pcall(function() valHost.AutomaticSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, valHost)
-- автопоиск при первом открытии вкладки
S._scanVals = function()
    if #S.Vals.list == 0 then spcall(scanValsAndRender) end
end

-- ═══════════ ЖИВОЙ СТАТУС / UI TICK ═══════════
do
    local _uiTick = 0
    local _lastToastText = ""
    track("uiTick", RunService.Heartbeat:Connect(function()
        if tick() - _uiTick < 0.5 then return end
        _uiTick = tick()
        spcall(function()
            local total, taken, failed = 0, 0, 0
            for _, it in ipairs(S.Items) do
                if it.kind ~= "location" then
                    total = total + 1
                    if S.Progress[it.key] then taken = taken + 1
                    elseif (S.AutoFarm.failed[it.key] or 0) >= AUTOFARM_MAX_RETRIES then
                        failed = failed + 1
                    end
                end
            end
            if afTotalBadge then afTotalBadge.Text = ("цели: %d"):format(total) end
            if afTakenBadge then afTakenBadge.Text = ("взято: %d"):format(taken) end
            if afFailBadge then afFailBadge.Text = ("провалено: %d"):format(failed) end
            if afStatusBadge then
                local cur = S.AutoFarm.current
                if S.AutoFarm.on and cur then
                    afStatusBadge.Text = ("→ %s · %s"):format(tostring(cur.name), fmtDist(cur.dist or 0))
                else
                    afStatusBadge.Text = (S._lastEventText ~= "" and S._lastEventText or "—")
                end
            end
            -- тост при смене события (кроме спама автофарма)
            if S._lastEventText ~= _lastToastText then
                _lastToastText = S._lastEventText
                if _lastToastText ~= ""
                   and not string.find(_lastToastText, "Автофарм ✓", 1, true)
                   and not string.find(_lastToastText, "Автофарм ✗", 1, true) then
                    toast(_lastToastText, C.accent)
                end
            end
            if S.Inc.dirty and not S.ScanRunning and tick() - (S._lastListRefresh or 0) > 1.2 then
                S.Inc.dirty = false
                S._lastListRefresh = tick()
                spcall(refreshItemList)
                if locDD then spcall(locDD.Refresh) end
                if S.ItemESP.on and refreshItemESP then spcall(refreshItemESP) end
            end
            -- живая синхронизация ползунков вкладки «Ресурсы», если игра сама меняет значения
            if S.ActiveTab == "vals" and #S.Vals.rows > 0 then
                for _, row in ipairs(S.Vals.rows) do
                    local e = row.entry
                    local cur = readVal(e)
                    if cur ~= nil and math.abs(cur - (row.lastSet or cur)) > 0.001 then
                        row.lastSet = cur
                        if row.setVal then spcall(row.setVal, cur, false) end
                    end
                end
            end
            if S.Minimized then
                local state = S.AutoFarm.on and "АФ" or (S.ScanRunning and "скан" or "ожидание")
                statusL.Text = ("Kaisar · %d поз. · %s"):format(#S.Items, state)
            end
        end)
    end))
end

-- ═══════════ HOTKEY: только Q — ТП на спавн ═══════════
track("hotkeys", UIS.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    local kc = input.KeyCode
    if kc == Enum.KeyCode.Unknown then return end
    local okF, focus = pcall(function() return UIS:GetFocusedTextBox() end)
    if okF and focus then return end
    if kc == Enum.KeyCode.Q then
        spcall(function() forceTPSpawn(false, false, "хоткей") end)
    end
end))

-- ═══════════ APPLY LOADED STATE ═══════════
do
    if S.God then startGod() end
    if S.Speed.on then setSpeed(true, S.Speed.val) end
    if S.Jump.on then setJump(true, S.Jump.val) end
    if S.Fly.on then startFly() end
    if S.Noclip.on then startNoclip() end
    if S.Invisible.on then startInvisible() end
    if S.Fullbright.on then startFullbright() end
    if S.ESPPlayers.on then startPlayerESP() end
    if S.ItemESP.on then startItemESP() end
    if S.ClickTP.on then startClickTP() end
    if S.AntiVoid.on then startAntiVoid() end
    if S.AntiRagdoll.on then startAntiRagdoll() end
    if S.CharScale.on then startCharScale() end
    if S.OneShot.on then startOneShot() end
    if S.AFK then startAFK() end
    if not S.SpawnPos then spcall(autoSpawn) end
    spcall(refreshItemList)
    switchTab(S.ActiveTab)
    if S.AutoFarm.on then startAutoFarm() end
    if S.Minimized then setMinimized(true) end
end

print(PRINT_PREFIX .. " v58.3 loaded")

end)
if not ok then
    warn(PRINT_PREFIX .. " FATAL: " .. tostring(err))
end
