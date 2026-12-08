-- Kaisar Ville Recon v2 — с fallback хуков и диагностикой
print("═══════════════════════════════════════════════")
print("[Kaisar Ville] BOOT")

local ok, err = pcall(function()

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local WS = workspace
local LP = Players.LocalPlayer
local HttpService = game:GetService("HttpService")

print("[Kaisar Ville] Executor: " .. tostring(identifyexecutor and identifyexecutor() or "?"))
print("[Kaisar Ville] hookmetamethod: " .. tostring(type(hookmetamethod) == "function"))
print("[Kaisar Ville] getrawmetatable: " .. tostring(type(getrawmetatable) == "function"))
print("[Kaisar Ville] setreadonly: " .. tostring(type(setreadonly) == "function"))
print("[Kaisar Ville] getnamecallmethod: " .. tostring(type(getnamecallmethod) == "function"))
print("[Kaisar Ville] newcclosure: " .. tostring(type(newcclosure) == "function"))
print("[Kaisar Ville] writefile: " .. tostring(type(writefile) == "function"))

local log = {}
local function add(msg)
    table.insert(log, msg)
    print("[Kaisar Ville] " .. tostring(msg))
end

-- ═══════════════════════════════════════════════════════
-- ШАГ 1: REMOTES
-- ═══════════════════════════════════════════════════════
add("=== [1/6] REMOTES ===")
local remoteCount = 0
local ok1, err1 = pcall(function()
    for _, obj in ipairs(RS:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            remoteCount = remoteCount + 1
            add(("[REMOTE] %s | %s"):format(obj.ClassName, obj:GetFullName()))
        end
    end
end)
if not ok1 then add("[ERR 1] " .. tostring(err1)) end
add("[STAT] Найдено ремоутов в RS: " .. remoteCount)

-- ═══════════════════════════════════════════════════════
-- ШАГ 2: WORKSPACE
-- ═══════════════════════════════════════════════════════
add("\n=== [2/6] WORKSPACE TOP-LEVEL ===")
pcall(function()
    for _, obj in ipairs(WS:GetChildren()) do
        add(("%s [%s]"):format(obj.Name, obj.ClassName))
    end
end)

-- ═══════════════════════════════════════════════════════
-- ШАГ 3: BACKPACK
-- ═══════════════════════════════════════════════════════
add("\n=== [3/6] PLAYER BACKPACK ===")
local bpCount = 0
pcall(function()
    local bp = LP:FindFirstChildOfClass("Backpack")
    if bp then
        for _, item in ipairs(bp:GetChildren()) do
            bpCount = bpCount + 1
            add(("[TOOL] %s"):format(item.Name))
        end
    else
        add("[WARN] Backpack не найден")
    end
end)
add("[STAT] В Backpack: " .. bpCount)

-- ═══════════════════════════════════════════════════════
-- ШАГ 4: PLAYER FOLDERS
-- ═══════════════════════════════════════════════════════
add("\n=== [4/6] PLAYER FOLDERS ===")
pcall(function()
    for _, obj in ipairs(LP:GetChildren()) do
        if not obj:IsA("Tool") and not obj:IsA("Humanoid") and obj.ClassName ~= "PlayerScripts" and obj.ClassName ~= "PlayerGui" then
            add(("%s [%s]"):format(obj.Name, obj.ClassName))
            for _, c in ipairs(obj:GetChildren()) do
                add("  └ " .. c.Name .. " [" .. c.ClassName .. "]")
            end
        end
    end
end)

-- ═══════════════════════════════════════════════════════
-- ШАГ 5: ДИАГНОСТИКА ИНВЕНТАРЯ (ищем питомцев/фрукты)
-- ═══════════════════════════════════════════════════════
add("\n=== [5/6] SEARCH FOR FRUITS/PETS IN WS ===")
local fruitHits, petHits = 0, 0
pcall(function()
    for _, obj in ipairs(WS:GetDescendants()) do
        if obj:IsA("Model") or obj:IsA("BasePart") or obj:IsA("Tool") then
            local ln = string.lower(obj.Name)
            for _, kw in ipairs({"fruit","apple","orange","carrot","seed","plant","harvest","crop"}) do
                if string.find(ln, kw, 1, true) then
                    fruitHits = fruitHits + 1
                    if fruitHits <= 15 then add("[FRUIT?] " .. obj:GetFullName()) end
                    break
                end
            end
            for _, kw in ipairs({"pet","egg","monster","dragon","chick","animal","beast"}) do
                if string.find(ln, kw, 1, true) then
                    petHits = petHits + 1
                    if petHits <= 15 then add("[PET?] " .. obj:GetFullName()) end
                    break
                end
            end
        end
    end
end)
add(("[STAT] Возможных фруктов: %d | питомцев: %d"):format(fruitHits, petHits))

-- ═══════════════════════════════════════════════════════
-- ШАГ 6: ХУК REMOTE-ВЫЗОВОВ (с fallback)
-- ═══════════════════════════════════════════════════════
add("\n=== [6/6] HOOK REMOTE CALLS (30s) ===")

local capturing = true
local captured = {}

local function captureCall(self, method, args)
    local argStr = ""
    for i = 1, #args do
        local v = args[i]
        local t = type(v)
        if t == "string" then argStr = argStr .. ("%q"):format(v) .. ", "
        elseif t == "number" or t == "boolean" or t == "nil" then argStr = argStr .. tostring(v) .. ", "
        elseif typeof and typeof(v) == "Instance" then argStr = argStr .. v:GetFullName() .. ", "
        else argStr = argStr .. "<" .. t .. ">" .. ", " end
    end
    local ok2, fullName = pcall(function() return self:GetFullName() end)
    table.insert(captured, ("%s :: %s(%s)"):format(ok2 and fullName or "?", method, argStr))
end

local hooked = false
local hookMethod = "none"

-- Попытка 1: hookmetamethod (самый распространённый)
if not hooked and type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
    local ok2, err2 = pcall(function()
        local oldNameCall
        oldNameCall = hookmetamethod(game, "__namecall", function(self, ...)
            local m = getnamecallmethod()
            if capturing and (m == "FireServer" or m == "InvokeServer") then
                pcall(captureCall, self, m, {...})
            end
            return oldNameCall(self, ...)
        end)
    end)
    if ok2 then hooked = true; hookMethod = "hookmetamethod"; add("[HOOK] Установлен через hookmetamethod ✓")
    else add("[HOOK] hookmetamethod FAIL: " .. tostring(err2)) end
end

-- Попытка 2: getrawmetatable + setreadonly
if not hooked and type(getrawmetatable) == "function" and type(setreadonly) == "function" then
    local ok2, err2 = pcall(function()
        local mt = getrawmetatable(game)
        setreadonly(mt, false)
        local oldNameCall = mt.__namecall
        mt.__namecall = function(self, ...)
            local m = type(getnamecallmethod) == "function" and getnamecallmethod() or "?"
            if capturing and (m == "FireServer" or m == "InvokeServer") then
                pcall(captureCall, self, m, {...})
            end
            return oldNameCall(self, ...)
        end
        setreadonly(mt, true)
    end)
    if ok2 then hooked = true; hookMethod = "getrawmetatable"; add("[HOOK] Установлен через getrawmetatable ✓")
    else add("[HOOK] getrawmetatable FAIL: " .. tostring(err2)) end
end

-- Попытка 3: hookfunction на mt.__namecall
if not hooked and type(hookfunction) == "function" and type(getrawmetatable) == "function" then
    local ok2, err2 = pcall(function()
        local mt = getrawmetatable(game)
        local oldNameCall = mt.__namecall
        hookfunction(oldNameCall, function(self, ...)
            local m = type(getnamecallmethod) == "function" and getnamecallmethod() or "?"
            if capturing and (m == "FireServer" or m == "InvokeServer") then
                pcall(captureCall, self, m, {...})
            end
            return oldNameCall(self, ...)
        end)
    end)
    if ok2 then hooked = true; hookMethod = "hookfunction"; add("[HOOK] Установлен через hookfunction ✓")
    else add("[HOOK] hookfunction FAIL: " .. tostring(err2)) end
end

if not hooked then
    add("[HOOK] ⚠ НИ ОДИН МЕТОД ХУКА НЕ СРАБОТАЛ")
    add("[HOOK] Executor урезанный — перехват вызовов недоступен")
    add("[HOOK] Но дамп структуры всё равно сохранится")
    capturing = false
end

-- ═══════════════════════════════════════════════════════
-- СОХРАНЕНИЕ ЧЕРЕЗ 30 СЕК
-- ═══════════════════════════════════════════════════════
local function saveDump()
    add("\n=== [CAPTURED CALLS] ===")
    if #captured == 0 then
        add("(нет захваченных вызовов)")
        if hooked then
            add("[NOTE] Хук стоял, но вызовов не было. Поиграй активно 30 сек — купи, продай, открой магазин.")
        end
    else
        for _, c in ipairs(captured) do add(c) end
    end

    add("\n=== [SUMMARY] ===")
    add("Hook method: " .. hookMethod)
    add("Remotes found: " .. remoteCount)
    add("Backpack items: " .. bpCount)
    add("Captured calls: " .. #captured)
    add("Fruit-ish objects: " .. fruitHits)
    add("Pet-ish objects: " .. petHits)
    add("Time: " .. os.date("%Y-%m-%d %H:%M:%S"))

    local text = table.concat(log, "\n")
    if type(writefile) == "function" then
        local okS, errS = pcall(function() writefile("kaisar_ville_dump.txt", text) end)
        if okS then
            print("═══════════════════════════════════════════════")
            print("[Kaisar Ville] ✓ СОХРАНЕНО: kaisar_ville_dump.txt (" .. #text .. " байт)")
            print("[Kaisar Ville] Открой файл в папке executor'а")
            print("═══════════════════════════════════════════════")
        else
            print("[Kaisar Ville] ✗ writefile ошибка: " .. tostring(errS))
            print(text)
        end
    else
        print("[Kaisar Ville] writefile недоступен. Полный лог:")
        print(text)
    end
end

if hooked then
    print("[Kaisar Ville] ▶ Играй активно 30 секунд — купи, продай, открой магазин")
    task.delay(30, function()
        capturing = false
        saveDump()
    end)
else
    print("[Kaisar Ville] ▶ Хук не установлен — сохраняю дамп структуры сейчас")
    task.delay(2, saveDump)
end

end)  -- pcall

if not ok then
    print("═══════════════════════════════════════════════")
    print("[Kaisar Ville] ✗ FATAL: " .. tostring(err))
    if debug and debug.traceback then print(debug.traceback()) end
    print("═══════════════════════════════════════════════")
end
