-- Luau, Roblox executor, client-side
-- Цель: Grow a Space Garden — полный разведочный дамп игры для построения точного дюпера
-- Зависимости: Rayfield, executor с hookmetamethod, getscriptbytecode / decompile (опционально), writefile
-- Выход: kaisar_dump.txt в workspace executor'а

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RF = game:GetService("ReplicatedFirst")
local WS = game:GetService("Workspace")
local LP = Players.LocalPlayer

-- ============ ВЫВОД В ФАЙЛ ============
local Out = {}
local function W(s) table.insert(Out, tostring(s)) end
local function Wln(s) table.insert(Out, tostring(s or "")) end

local LogLines = {}
local LogBox
local function Log(msg)
    local stamp = os.date("%H:%M:%S")
    table.insert(LogLines, 1, ("[%s] %s"):format(stamp, msg))
    if #LogLines > 60 then table.remove(LogLines) end
    if LogBox then pcall(function() LogBox:Set(LogLines) end) end
    print("[Kaisar] " .. tostring(msg))
end

-- ============ СЕРИАЛИЗАТОР ============
local function serialize(v, depth)
    depth = depth or 0
    local t = type(v)
    if t == "string" then return string.format("%q", v) end
    if t == "number" or t == "boolean" then return tostring(v) end
    if v == nil then return "nil" end
    if typeof and typeof(v) == "Instance" then
        return "<Instance "..v:GetFullName().." ("..v.ClassName..")>"
    end
    if t == "table" then
        if depth > 4 then return "{...}" end
        local parts = {}
        for k, val in pairs(v) do
            table.insert(parts, ("[%s]=%s"):format(serialize(k, depth+1), serialize(val, depth+1)))
        end
        return "{"..table.concat(parts, ", ").."}"
    end
    if t == "function" then return "<function>" end
    if t == "userdata" then return "<userdata>" end
    if t == "thread" then return "<thread>" end
    return "<"..t..">"
end

-- ============ ДЕРЕВО ============
local function dumpTree(root, label, maxDepth, maxChildren)
    W("")
    W("=== TREE: "..label.." ===")
    if not root then W("(nil)"); return end
    local function rec(obj, depth)
        if not obj then return end
        local indent = string.rep("  ", depth)
        W(indent .. obj.ClassName .. " [" .. obj.Name .. "]")
        if depth >= maxDepth then return end
        local ok, kids = pcall(function() return obj:GetChildren() end)
        if not ok or not kids then return end
        for i = 1, math.min(#kids, maxChildren) do
            rec(kids[i], depth + 1)
        end
        if #kids > maxChildren then
            W(indent .. "  ... (" .. (#kids - maxChildren) .. " ещё)")
        end
    end
    rec(root, 0)
end

-- ============ РЕМОУТЫ ============
local function dumpRemotes()
    W("")
    W("=== REMOTES ===")
    local roots = { RS, RF, WS, LP }
    for _, root in ipairs(roots) do
        if root then
            local ok, descendants = pcall(function() return root:GetDescendants() end)
            if ok then
                for _, obj in ipairs(descendants) do
                    if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
                        W(("%s | %s"):format(obj.ClassName, obj:GetFullName()))
                    end
                end
            end
        end
    end
end

-- ============ ПЕРЕХВАТ ВЫЗОВОВ ============
local Capturing = false
local Captured = {}

local function installCapture()
    if getgenv().KaisarCaptureInstalled then return end
    getgenv().KaisarCaptureInstalled = true

    local oldNameCall
    oldNameCall = hookmetamethod(game, "__namecall", function(self, ...)
        local method = getnamecallmethod()
        if Capturing and (method == "FireServer" or method == "InvokeServer") then
            local ok, name = pcall(function() return self:GetFullName() end)
            local args = { ... }
            local parts = {}
            for i = 1, #args do
                table.insert(parts, serialize(args[i]))
            end
            local line = ("[%s] %s :: %s(%s)"):format(
                os.date("%H:%M:%S"),
                method,
                ok and name or "?",
                table.concat(parts, ", ")
            )
            table.insert(Captured, line)
            if LogBox then
                local shown = {}
                for i = math.max(1, #Captured - 20), #Captured do
                    table.insert(shown, Captured[i])
                end
                pcall(function() LogBox:Set(shown) end)
            end
        end
        return oldNameCall(self, ...)
    end)
    Log("Перехватчик __namecall установлен")
end

-- ============ ДЕКОМПИЛ (опционально) ============
local function dumpLocalScripts()
    W("")
    W("=== LOCAL SCRIPTS (source attempt) ===")
    local seen = {}
    local function tryScript(script)
        if seen[script] then return end
        seen[script] = true
        local path = script:GetFullName()
        W("")
        W("--- "..path.." ("..script.ClassName..") ---")
        local srcOk, src = pcall(function() return decompile and decompile(script) or nil end)
        if srcOk and src then
            W(src)
        else
            local bcOk, bc = pcall(function() return getscriptbytecode and getscriptbytecode(script) or nil end)
            if bcOk and bc then
                W(("<bytecode %d bytes>"):format(#bc))
            else
                W("(нет доступа к исходнику)")
            end
        end
    end

    for _, root in ipairs({ LP:FindFirstChild("PlayerScripts"), LP:FindFirstChild("PlayerGui"), RS, RF }) do
        if root then
            local ok, descendants = pcall(function() return root:GetDescendants() end)
            if ok then
                for _, obj in ipairs(descendants) do
                    if obj:IsA("LocalScript") or obj:IsA("ModuleScript") then
                        tryScript(obj)
                    end
                end
            end
        end
    end
end

-- ============ СОХРАНЕНИЕ ============
local function saveDump()
    local text = table.concat(Out, "\n")
    local fname = "kaisar_dump.txt"
    local ok = pcall(function() writefile(fname, text) end)
    if ok then
        Log("Файл сохранён: "..fname.." ("..#text.." байт)")
    else
        Log("writefile недоступен — вывод в консоль")
        print(text)
    end
end

-- ============ ГЛАВНЫЙ ДАМП ============
local function fullDump()
    Out = {}
    W("=== KAISAR DUMP — Grow a Space Garden ===")
    W("Time: " .. os.date("%Y-%m-%d %H:%M:%S"))
    W("Game: " .. tostring(game.PlaceId) .. " / " .. tostring(game.JobId))
    W("Player: " .. LP.Name .. " (" .. tostring(LP.UserId) .. ")")
    W("Executor: " .. tostring(identifyexecutor and identifyexecutor() or "?"))

    dumpRemotes()
    dumpTree(RS, "ReplicatedStorage", 4, 50)
    dumpTree(RF, "ReplicatedFirst", 2, 20)
    dumpTree(LP, "LocalPlayer (backpack/pets)", 3, 50)
    if LP.Character then
        dumpTree(LP.Character, "Character (held tools)", 3, 50)
    end
    dumpTree(WS, "Workspace (top-level)", 1, 30)

    W("")
    W("=== CAPTURED REMOTE CALLS ===")
    if #Captured == 0 then
        W("(нет захваченных вызовов)")
    else
        for _, line in ipairs(Captured) do W(line) end
    end

    dumpLocalScripts()

    saveDump()
    Log(("Дамп готов: %d строк, %d захваченных вызовов"):format(#Out, #Captured))
end

-- ============ GUI ============
local Window = Rayfield:CreateWindow({
    Name = "Kaisar | Recon — Space Garden",
    LoadingTitle = "Загрузка разведчика...",
    LoadingSubtitle = "by Kaisar",
    ConfigurationSaving = { Enabled = false },
    KeySystem = false,
})

local TabMain = Window:CreateTab("Разведка", nil)
local TabCap  = Window:CreateTab("Перехват", nil)
local TabLog  = Window:CreateTab("Лог", nil)

TabMain:CreateButton({
    Name = "▶ Полный дамп (структура + ремоуты + скрипты)",
    Callback = fullDump,
})

TabMain:CreateButton({
    Name = "▶ Только ремоуты",
    Callback = function()
        Out = {}
        W("=== REMOTES ONLY ===")
        W("Time: " .. os.date("%Y-%m-%d %H:%M:%S"))
        dumpRemotes()
        saveDump()
    end,
})

TabMain:CreateButton({
    Name = "▶ Сохранить накопленный дамп",
    Callback = saveDump,
})

TabCap:CreateSection("Запись вызовов Remote")

TabCap:CreateParagraph({
    Title = "Как пользоваться",
    Content = {
        "1. Жми «Начать запись».",
        "2. Зайди в игру, экипируй предмет, продай, посади, открой питомцев.",
        "3. Жми «Остановить запись».",
        "4. Жми «Полный дамп» на вкладке Разведка.",
        "5. Файл kaisar_dump.txt — мне.",
    },
})

TabCap:CreateButton({
    Name = "🔴 Начать запись вызовов",
    Callback = function()
        installCapture()
        Captured = {}
        Capturing = true
        Log("Запись вызовов включена — живи в игре 1-2 минуты")
    end,
})

TabCap:CreateButton({
    Name = "⏹ Остановить запись",
    Callback = function()
        Capturing = false
        Log(("Запись остановлена. Захвачено: %d"):format(#Captured))
    end,
})

TabCap:CreateButton({
    Name = "🗑 Очистить захваченное",
    Callback = function()
        Captured = {}
        Log("Захваченное очищено")
    end,
})

LogBox = TabLog:CreateParagraph({
    Title = "События",
    Content = { "Ожидание..." },
})

Log("Разведчик загружен. Рекомендую: Начать запись → играть → Стоп → Полный дамп")
