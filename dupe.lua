-- Luau, Roblox executor, client-side
-- Цель: Grow a Space Garden (Nova Games Studio) — найти Tool в руке и дюпнуть через RemoteEvent
-- Требуется: executor с getrenv, hookfunction, getconnections
-- Допущение: игра использует ReplicatedStorage.GameEvents с ремоутами вроде Sell_Item / Plant_RE

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

-- 1. Что в руке
local function get_held_tool()
    local char = LocalPlayer.Character
    if not char then return nil end
    for _, obj in ipairs(char:GetChildren()) do
        if obj:IsA("Tool") then return obj end
    end
    return nil
end

-- 2. Сканер ремоутов: ищем всё, что связано с предметами/инвентарём/дюпом
local function scan_item_remotes()
    local found = {}
    local gameEvents = ReplicatedStorage:FindFirstChild("GameEvents")
    local searchRoot = gameEvents or ReplicatedStorage

    for _, obj in ipairs(searchRoot:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            local n = obj.Name:lower()
            if n:find("item") or n:find("tool") or n:find("inventory")
               or n:find("sell") or n:find("drop") or n:find("trade")
               or n:find("plant") or n:find("place") or n:find("use") then
                table.insert(found, obj)
            end
        end
    end
    return found
end

-- 3. Дюп через двойной вызов RemoteEvent (race condition)
local function dupe_via_double_fire(remote, tool, arg_template)
    local args = {}
    for i, v in ipairs(arg_template) do
        if v == "__TOOL__" then args[i] = tool else args[i] = v end
    end

    remote:FireServer(table.unpack(args))
    task.wait(0.03)
    remote:FireServer(table.unpack(args))

    print(("[Kaisar] Двойной FireServer -> %s с '%s'"):format(remote.Name, tool.Name))
end

-- 4. Локальный клон + хук на экипировку (визуальный дюп)
local function install_clone_hook()
    local char = LocalPlayer.Character
    if not char then return end

    char.ChildAdded:Connect(function(child)
        if child:IsA("Tool") then
            task.wait(0.05)
            local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
            if bp and not bp:FindFirstChild(child.Name) then
                local c = child:Clone()
                c.Parent = bp
                print(("[Kaisar] Hook: клон '%s' возвращён в Backpack"):format(child.Name))
            end
        end
    end)
    print("[Kaisar] Hook на экипировку установлен")
end

-- 5. Запуск
local tool = get_held_tool()
if not tool then
    warn("[Kaisar] В руке пусто. Экипируй предмет и перезапусти.")
    return
end

print(("[Kaisar] В руке: %s (%s)"):format(tool.Name, tool.ClassName))

local remotes = scan_item_remotes()
print(("[Kaisar] Найдено %d ремоутов-кандидатов:"):format(#remotes))
for _, r in ipairs(remotes) do
    print(("  -> %s (%s)"):format(r:GetFullName(), r.ClassName))
end

-- ВАРИАНТ A: двойной вызов по конкретному ремоуту (подставь имя из списка выше)
-- dupe_via_double_fire(ReplicatedStorage.GameEvents.Sell_Item, tool, { "__TOOL__", 1 })

-- ВАРИАНТ B: визуальный клон + хук (сервер может принять при следующей экипировке)
-- install_clone_hook()
-- local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
-- if bp then tool:Clone().Parent = bp end

-- ВАРИАНТ C: перебор всех найденных ремоутов с двойным вызовом
-- for _, r in ipairs(remotes) do
--     pcall(function()
--         dupe_via_double_fire(r, tool, { "__TOOL__" })
--     end)
-- end
