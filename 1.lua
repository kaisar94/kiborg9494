-- Luau, Roblox executor, client-side
-- Цель: Grow a Space Garden — GUI-панель для быстрого дюпа экипированного Tool
-- Зависимости: Rayfield (loadstring), executor с hookfunction / getconnections
-- Ремоуты: ReplicatedStorage.GameEvents.{Sell_Item, Sell_Inventory, Plant_RE, BuyPetEgg}

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

-- ============ КАРТА РЕМОУТОВ ============
local GameEvents = ReplicatedStorage:WaitForChild("GameEvents", 10)

local Remotes = {
    SellItem     = GameEvents and GameEvents:FindFirstChild("Sell_Item"),
    SellInv      = GameEvents and GameEvents:FindFirstChild("Sell_Inventory"),
    Plant        = GameEvents and GameEvents:FindFirstChild("Plant_RE"),
    BuyEgg       = GameEvents and GameEvents:FindFirstChild("BuyPetEgg"),
    BuySeed      = GameEvents and GameEvents:FindFirstChild("BuySeedStock"),
    BuyGear      = GameEvents and GameEvents:FindFirstChild("BuyGearStock"),
}

-- ============ ЛОГ ============
local LogLines = {}
local function Log(msg)
    local stamp = os.date("%H:%M:%S")
    table.insert(LogLines, 1, ("[%s] %s"):format(stamp, msg))
    if #LogLines > 40 then table.remove(LogLines) end
    if LogBox then
        LogBox:Set(LogLines)
    end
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

local function CloneToBackpack(tool)
    local bp = GetBackpack()
    if not bp then return false, "Backpack не найден" end
    if bp:FindFirstChild(tool.Name) then
        return false, "Копия уже в рюкзаке"
    end
    local clone = tool:Clone()
    clone.Parent = bp
    return true, clone
end

-- ============ ДЮП: КЛОН + ХУК ============
local AutoHookConn = nil

local function InstallAutoHook()
    if AutoHookConn then AutoHookConn:Disconnect() end
    local char = LocalPlayer.Character
    if not char then Log("Персонаж не загружен"); return end

    AutoHookConn = char.ChildAdded:Connect(function(child)
        if child:IsA("Tool") then
            task.wait(0.05)
            local ok, res = CloneToBackpack(child)
            if ok then
                Log(("Авто-хук: клон '%s' -> Backpack"):format(child.Name))
            else
                Log(("Авто-хук: '%s' — %s"):format(child.Name, tostring(res)))
            end
        end
    end)
    Log("Авто-хук установлен")
end

local function RemoveAutoHook()
    if AutoHookConn then
        AutoHookConn:Disconnect()
        AutoHookConn = nil
        Log("Авто-хук снят")
    end
end

-- ============ ДЮП: ДВОЙНОЙ SELL_ITEM ============
-- Осторожно: Sell_Item продаёт предмет. Двойной вызов — эксперимент на race condition.
local function DoubleSell(tool, delay)
    if not Remotes.SellItem then Log("Sell_Item не найден"); return end
    delay = delay or 0.03

    -- Типичный аргумент: имя Tool или сам Tool. Пробуем оба варианта.
    local ok1 = pcall(function() Remotes.SellItem:FireServer(tool) end)
    task.wait(delay)
    local ok2 = pcall(function() Remotes.SellItem:FireServer(tool) end)

    if ok1 and ok2 then
        Log(("Двойной Sell_Item -> '%s' (зазор %.3f)"):format(tool.Name, delay))
    else
        Log(("Sell_Item ошибка: %s / %s"):format(tostring(ok1), tostring(ok2)))
    end
end

-- ============ ДЮП: МАССОВЫЙ КЛОН ИЗ BACKPACK ============
local function CloneAllBackpack()
    local bp = GetBackpack()
    if not bp then Log("Backpack не найден"); return end
    local count = 0
    for _, t in ipairs(bp:GetChildren()) do
        if t:IsA("Tool") then
            local c = t:Clone()
            c.Parent = bp
            count += 1
        end
    end
    Log(("Клонировано из Backpack: %d"):format(count))
end

-- ============ GUI ============
local Window = Rayfield:CreateWindow({
    Name = "Kaisar | Space Garden",
    LoadingTitle = "Загрузка панели...",
    LoadingSubtitle = "by Kaisar",
    ConfigurationSaving = { Enabled = false },
    KeySystem = false,
})

local TabDupe = Window:CreateTab("Дюп", nil)
local TabPets = Window:CreateTab("Питомцы", nil)
local TabLog  = Window:CreateTab("Лог", nil)

-- --- Вкладка Дюп ---
TabDupe:CreateSection("Экипированный Tool")

TabDupe:CreateButton({
    Name = "Дюпнуть то, что в руке (клон + хук)",
    Callback = function()
        local tool = GetHeldTool()
        if not tool then Log("В руке пусто"); return end
        local ok, res = CloneToBackpack(tool)
        if ok then
            Log(("Клон '%s' -> Backpack"):format(tool.Name))
            InstallAutoHook()
        else
            Log(("Не удалось: %s"):format(tostring(res)))
        end
    end,
})

TabDupe:CreateButton({
    Name = "Только клон в рюкзак",
    Callback = function()
        local tool = GetHeldTool()
        if not tool then Log("В руке пусто"); return end
        local ok, res = CloneToBackpack(tool)
        Log(ok and ("Клон '%s' в рюкзаке"):format(tool.Name) or ("Ошибка: %s"):format(res))
    end,
})

TabDupe:CreateButton({
    Name = "Двойной Sell_Item (эксперимент)",
    Callback = function()
        local tool = GetHeldTool()
        if not tool then Log("В руке пусто"); return end
        local delay = DelaySlider and DelaySlider.Value or 0.03
        DoubleSell(tool, delay)
    end,
})

TabDupe:CreateSection("Backpack")

TabDupe:CreateButton({
    Name = "Клонировать ВСЁ из Backpack",
    Callback = CloneAllBackpack,
})

TabDupe:CreateSection("Авто-хук")

local AutoHookToggle
AutoHookToggle = TabDupe:CreateToggle({
    Name = "Авто-хук на экипировку",
    CurrentValue = false,
    Flag = "AutoHook",
    Callback = function(state)
        if state then InstallAutoHook() else RemoveAutoHook() end
    end,
})

DelaySlider = TabDupe:CreateSlider({
    Name = "Задержка двойного вызова (сек)",
    Range = {0.01, 0.5},
    Increment = 0.01,
    Suffix = "s",
    CurrentValue = 0.03,
    Flag = "Delay",
})

-- --- Вкладка Питомцы ---
local PetList = {}
local PetDropdown

local function RefreshPets()
    PetList = {}
    local char = LocalPlayer.Character
    -- Ищем папки/контейнеры с питомцами в персонаже и ReplicatedStorage
    local roots = { char, ReplicatedStorage }
    for _, root in ipairs(roots) do
        if root then
            for _, obj in ipairs(root:GetDescendants()) do
                if obj:IsA("Folder") or obj:IsA("Model") then
                    local n = obj.Name:lower()
                    if n:find("pet") or n:find("inventory") then
                        for _, child in ipairs(obj:GetChildren()) do
                            table.insert(PetList, child.Name)
                        end
                    end
                end
            end
        end
    end
    -- Дедупликация
    local seen = {}
    local unique = {}
    for _, name in ipairs(PetList) do
        if not seen[name] then
            seen[name] = true
            table.insert(unique, name)
        end
    end
    PetList = unique
    if PetDropdown then
        PetDropdown:Refresh(PetList)
    end
    Log(("Питомцев найдено: %d"):format(#PetList))
end

PetDropdown = TabPets:CreateDropdown({
    Name = "Выбрать питомца",
    Options = {},
    Flag = "PetSelect",
    Callback = function(opt) end,
})

TabPets:CreateButton({
    Name = "Обновить список питомцев",
    Callback = RefreshPets,
})

TabPets:CreateButton({
    Name = "Дюпнуть выбранного (клон в Backpack)",
    Callback = function()
        local choice = PetDropdown.Value
        if not choice then Log("Питомец не выбран"); return end
        local bp = GetBackpack()
        if not bp then Log("Backpack нет"); return end
        -- Ищем оригинал в Character/ReplicatedStorage и клонируем в Backpack
        local found = false
        for _, root in ipairs({LocalPlayer.Character, ReplicatedStorage}) do
            if root then
                for _, obj in ipairs(root:GetDescendants()) do
                    if obj.Name == choice and (obj:IsA("Tool") or obj:IsA("Model") or obj:IsA("Accessory")) then
                        local c = obj:Clone()
                        c.Parent = bp
                        found = true
                        break
                    end
                end
            end
            if found then break end
        end
        Log(found and ("Клон питомца '%s' -> Backpack"):format(choice) or ("Оригинал '%s' не найден"):format(choice))
    end,
})

-- --- Вкладка Лог ---
LogBox = TabLog:CreateParagraph({
    Title = "События",
    Content = { "Ожидание действий..." },
})

-- ============ СТАРТ ============
Log("Панель загружена. Ремоуты: " .. (GameEvents and "OK" or "НЕ НАЙДЕНЫ"))
if GameEvents then
    for name, remote in pairs(Remotes) do
        Log(("%s: %s"):format(name, remote and "OK" or "нет"))
    end
end
RefreshPets()
