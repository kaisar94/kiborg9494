-- Luau, Roblox executor, client-side
-- Цель: Grow a Space Garden — серверный дюп предметов через RemoteEvent
-- Зависимости: Rayfield, executor с FireServer / hookmetamethod
-- Ремоуты: ReplicatedStorage.GameEvents.{SeedPackGiverEvent, Sell_Item, Sell_Inventory, Plant_RE}
-- ВНИМАНИЕ: серверная валидация в Space Garden может быть строгой. Тестируй на твинке.

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

-- ============ КАРТА РЕМОУТОВ ============
local GameEvents = ReplicatedStorage:WaitForChild("GameEvents", 15)

local Remotes = {
    SeedGiver    = GameEvents and GameEvents:FindFirstChild("SeedPackGiverEvent"),
    SellItem     = GameEvents and GameEvents:FindFirstChild("Sell_Item"),
    SellInv      = GameEvents and GameEvents:FindFirstChild("Sell_Inventory"),
    Plant        = GameEvents and GameEvents:FindFirstChild("Plant_RE"),
    BuyEgg       = GameEvents and GameEvents:FindFirstChild("BuyPetEgg"),
}

-- ============ ЛОГ ============
local LogLines = {}
local LogBox

local function Log(msg)
    local stamp = os.date("%H:%M:%S")
    table.insert(LogLines, 1, ("[%s] %s"):format(stamp, msg))
    if #LogLines > 50 then table.remove(LogLines) end
    if LogBox then LogBox:Set(LogLines) end
    print("[Kaisar] " .. msg)
end

-- ============ УТИЛИТЫ ============
local function GetHeldTool()
    local char = LocalPlayer.Character
    if not char then return nil end
    for _, obj in ipairs(char:GetChildren()) do
        if obj:IsA("Tool") then return obj end
    end
    return nil
end

local function GetBackpack()
    return LocalPlayer:FindFirstChildOfClass("Backpack")
end

-- ============ СЕРВЕРНЫЙ ДЮП: SEEDPACKGIVER ============
-- Самый известный серверный метод для Grow a Garden-подобных игр:
-- многократный FireServer("SubmitHeldPlant") на SeedPackGiverEvent.
-- Сервер выдаёт награду за растение, а клиент продолжает «держать» его.
local function ServerDupeSeed(iterations, delay)
    if not Remotes.SeedGiver then
        Log("SeedPackGiverEvent не найден — серверный дюп через этот ремоут невозможен.")
        return
    end
    local held = GetHeldTool()
    if not held then
        Log("В руке пусто. Экипируй растение/предмет и повтори.")
        return
    end

    iterations = iterations or 50
    delay = delay or 0.1

    Log(("Серверный дюп '%s' через SeedPackGiverEvent x%d (зазор %.2f)"):format(held.Name, iterations, delay))

    for i = 1, iterations do
        local ok, err = pcall(function()
            Remotes.SeedGiver:FireServer("SubmitHeldPlant")
        end)
        if not ok then
            Log(("Итерация %d ошибка: %s"):format(i, tostring(err)))
        end
        task.wait(delay)
    end

    Log(("Серверный дюп завершён: %d вызовов SeedPackGiverEvent"):format(iterations))
end

-- ============ СЕРВЕРНЫЙ ДЮП: ДВОЙНОЙ SELL_ITEM ============
-- Эксперимент на race condition: продать предмет дважды с малым зазором.
local function ServerDupeDoubleSell(delay)
    if not Remotes.SellItem then Log("Sell_Item не найден"); return end
    local held = GetHeldTool()
    if not held then Log("В руке пусто"); return end

    delay = delay or 0.03

    Log(("Двойной Sell_Item '%s' (зазор %.3f)"):format(held.Name, delay))

    pcall(function() Remotes.SellItem:FireServer(held) end)
    task.wait(delay)
    pcall(function() Remotes.SellItem:FireServer(held) end)

    Log("Двойной Sell_Item отправлен. Проверь инвентарь.")
end

-- ============ СЕРВЕРНЫЙ ДЮП: МАССОВЫЙ ПРОГОН ВСЕХ РЕМОУТОВ ============
-- Перебор найденных ремоутов с типичными аргументами.
-- Осторожно: может вызвать ошибки или сработать не там. Тестируй на мусоре.
local function ServerDupeAllRemotes(iterations, delay)
    local held = GetHeldTool()
    if not held then Log("В руке пусто"); return end

    iterations = iterations or 10
    delay = delay or 0.15

    local names = { "SeedGiver", "SellItem", "SellInv", "Plant" }
    local sent = 0

    for _, key in ipairs(names) do
        local remote = Remotes[key]
        if remote then
            Log(("Прогон по %s x%d"):format(key, iterations))
            for i = 1, iterations do
                pcall(function()
                    remote:FireServer(held)
                end)
                task.wait(delay)
                sent += 1
            end
        end
    end

    Log(("Массовый прогон завершён: %d вызовов"):format(sent))
end

-- ============ СКАНЕР ВСЕХ РЕМОУТОВ ============
local function ScanAllRemotes()
    local found = {}
    local root = GameEvents or ReplicatedStorage
    for _, obj in ipairs(root:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            table.insert(found, ("%s (%s)"):format(obj:GetFullName(), obj.ClassName))
        end
    end
    if #found == 0 then
        Log("Ремоуты не найдены.")
    else
        Log(("Найдено %d ремоутов:"):format(#found))
        for _, line in ipairs(found) do
            Log("  " .. line)
        end
    end
end

-- ============ GUI ============
local Window = Rayfield:CreateWindow({
    Name = "Kaisar | Space Garden — Server Dupe",
    LoadingTitle = "Загрузка...",
    LoadingSubtitle = "by Kaisar",
    ConfigurationSaving = { Enabled = false },
    KeySystem = false,
})

local TabServer = Window:CreateTab("Серверный дюп", nil)
local TabScan   = Window:CreateTab("Сканер", nil)
local TabLog    = Window:CreateTab("Лог", nil)

-- --- Вкладка Серверный дюп ---
TabServer:CreateSection("SeedPackGiverEvent (основной серверный метод)")

local SeedIterations = TabServer:CreateSlider({
    Name = "Количество вызовов",
    Range = {5, 200},
    Increment = 5,
    Suffix = "x",
    CurrentValue = 50,
    Flag = "SeedIter",
})

local SeedDelay = TabServer:CreateSlider({
    Name = "Задержка между вызовами",
    Range = {0.02, 0.5},
    Increment = 0.01,
    Suffix = "s",
    CurrentValue = 0.1,
    Flag = "SeedDelay",
})

TabServer:CreateButton({
    Name = "▶ Серверный дюп через SeedGiver",
    Callback = function()
        ServerDupeSeed(SeedIterations.Value, SeedDelay.Value)
    end,
})

TabServer:CreateSection("Sell_Item (race condition)")

local SellDelay = TabServer:CreateSlider({
    Name = "Задержка двойного Sell",
    Range = {0.01, 0.3},
    Increment = 0.01,
    Suffix = "s",
    CurrentValue = 0.03,
    Flag = "SellDelay",
})

TabServer:CreateButton({
    Name = "▶ Двойной Sell_Item",
    Callback = function()
        ServerDupeDoubleSell(SellDelay.Value)
    end,
})

TabServer:CreateSection("Массовый прогон всех ремоутов")

TabServer:CreateButton({
    Name = "▶ Прогнать все ремоуты (эксперимент)",
    Callback = function()
        ServerDupeAllRemotes(10, 0.15)
    end,
})

-- --- Вкладка Сканер ---
TabScan:CreateButton({
    Name = "Сканировать все RemoteEvent / RemoteFunction",
    Callback = ScanAllRemotes,
})

-- --- Вкладка Лог ---
LogBox = TabLog:CreateParagraph({
    Title = "Серверные события",
    Content = { "Ожидание..." },
})

-- ============ СТАРТ ============
Log("Панель загружена. GameEvents: " .. (GameEvents and "OK" or "НЕ НАЙДЕНЫ"))
if GameEvents then
    for name, remote in pairs(Remotes) do
        Log(("%s: %s"):format(name, remote and "OK" or "нет"))
    end
end
