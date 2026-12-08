-- Kaisar Ville Recon
-- Собирает RemoteEvents, структуру и инвентарь для Grow a Ville

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local WS = workspace
local LP = Players.LocalPlayer
local HttpService = game:GetService("HttpService")

local log = {}

local function add(msg)
    table.insert(log, msg)
    print("[Kaisar Ville] " .. msg)
end

-- 1. Дерево ReplicatedStorage
add("=== REPLICATED STORAGE TREE ===")
for _, obj in ipairs(RS:GetDescendants()) do
    if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
        add(("[REMOTE] %s | %s"):format(obj.ClassName, obj:GetFullName()))
    end
end

-- 2. Все папки в Workspace (ищем грядки, фрукты, питомцев)
add("\n=== WORKSPACE FOLDERS (top level) ===")
for _, obj in ipairs(WS:GetChildren()) do
    add(("%s [%s]"):format(obj.Name, obj.ClassName))
end

-- 3. Инвентарь игрока (Backpack)
add("\n=== PLAYER BACKPACK ===")
local bp = LP:FindFirstChildOfClass("Backpack")
if bp then
    for _, item in ipairs(bp:GetChildren()) do
        add(("[TOOL] %s"):format(item.Name))
    end
end

-- 4. Папки в Player (возможно, там питомцы или данные)
add("\n=== PLAYER FOLDERS ===")
for _, obj in ipairs(LP:GetChildren()) do
    if not obj:IsA("Tool") and not obj:IsA("Humanoid") and obj.ClassName ~= "PlayerScripts" then
        add(("%s [%s]"):format(obj.Name, obj.ClassName))
    end
end

-- 5. Перехват вызовов Remote (на 30 секунд, чтобы понять, что шлет игра)
add("\n=== CAPTURING REMOTE CALLS (30s) ===")
local capturing = true
local captured = {}

local mt = getrawmetatable and getrawmetatable(game)
if mt and setreadonly then
    local oldNameCall = mt.__namecall
    setreadonly(mt, false)
    mt.__namecall = newcclosure(function(self, ...)
        local method = getnamecallmethod()
        if capturing and (method == "FireServer" or method == "InvokeServer") then
            local args = {...}
            local argStr = ""
            for i = 1, #args do
                local v = args[i]
                if type(v) == "string" then argStr = argStr .. ("%q"):format(v) .. ", "
                elseif typeof(v) == "Instance" then argStr = argStr .. v:GetFullName() .. ", "
                else argStr = argStr .. tostring(v) .. ", " end
            end
            table.insert(captured, ("%s :: %s(%s)"):format(self:GetFullName(), method, argStr))
        end
        return oldNameCall(self, ...)
    end)
    setreadonly(mt, true)

    task.delay(30, function()
        capturing = false
        add("\n=== CAPTURED CALLS ===")
        for _, c in ipairs(captured) do add(c) end

        -- Сохранение в файл
        local text = table.concat(log, "\n")
        local ok, err = pcall(function()
            if writefile then
                writefile("kaisar_ville_dump.txt", text)
                add("\n[SAVED] kaisar_ville_dump.txt (" .. #text .. " bytes)")
            else
                add("\n[ERROR] writefile недоступен. Скопируй лог из консоли.")
            end
        end)
        if not ok then add("[ERROR] " .. tostring(err)) end
        print("=== DUMP COMPLETE ===")
    end)
else
    add("[WARN] getrawmetatable или setreadonly недоступны — перехват вызовов не работает.")
    local text = table.concat(log, "\n")
    if writefile then writefile("kaisar_ville_dump.txt", text) end
end
