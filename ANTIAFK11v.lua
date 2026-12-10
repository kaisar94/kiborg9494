-- Luau, Roblox executor, client-side
-- Kaisar AutoBuy Finder — поиск и вызов убранной функции автобая

print("[AutoBuy Finder] BOOT")
local ok, err = pcall(function()

local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local RS = game:GetService("ReplicatedStorage")

-- ═════════ Проверка API ═════════
local function has_fn(name)
    local ok2, f = pcall(function() return _G[name] or getfenv()[name] end)
    return ok2 and type(f) == "function"
end

local api = {
    getloadedmodules = has_fn("getloadedmodules"),
    getgc = has_fn("getgc"),
    getreg = has_fn("getreg"),
    getscripts = has_fn("getscripts"),
    getscriptbytecode = has_fn("getscriptbytecode"),
    getscriptclosure = has_fn("getscriptclosure"),
    decompile = has_fn("decompile"),
    getfenv = has_fn("getfenv"),
    setfenv = has_fn("setfenv"),
    hookfunction = has_fn("hookfunction"),
    getnamecallmethod = has_fn("getnamecallmethod"),
    identifyexecutor = has_fn("identifyexecutor"),
    writefile = type(writefile) == "function",
    readfile = type(readfile) == "function",
}

local execName = "?"
if api.identifyexecutor then
    local ok2, n = pcall(identifyexecutor)
    if ok2 then execName = tostring(n) end
end

print("[Finder] executor:", execName)
for k,v in pairs(api) do
    if type(v) == "boolean" then print(("[Finder] %s: %s"):format(k, tostring(v))) end
end

-- ═════════ Сбор всех клиентских скриптов ═════════
local function collectScripts()
    local list = {}
    local seen = {}

    -- 1. getscripts()
    if api.getscripts then
        local ok2, scripts = pcall(function() return getscripts() end)
        if ok2 and type(scripts) == "table" then
            for _,s in ipairs(scripts) do
                if not seen[s] then seen[s] = true; table.insert(list, s) end
            end
        end
    end

    -- 2. getloadedmodules()
    if api.getloadedmodules then
        local ok2, mods = pcall(function() return getloadedmodules() end)
        if ok2 and type(mods) == "table" then
            for _,m in ipairs(mods) do
                if not seen[m] then seen[m] = true; table.insert(list, m) end
            end
        end
    end

    -- 3. Обход PlayerGui (LocalScripts)
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    if pg then
        local ok2, desc = pcall(function() return pg:GetDescendants() end)
        if ok2 and desc then
            for _,o in ipairs(desc) do
                if (o:IsA("LocalScript") or o:IsA("ModuleScript")) and not seen[o] then
                    seen[o] = true; table.insert(list, o)
                end
            end
        end
    end

    -- 4. StarterPlayerScripts (клиентские)
    local sp = LP:FindFirstChild("PlayerScripts")
    if sp then
        local ok2, desc = pcall(function() return sp:GetDescendants() end)
        if ok2 and desc then
            for _,o in ipairs(desc) do
                if (o:IsA("LocalScript") or o:IsA("ModuleScript")) and not seen[o] then
                    seen[o] = true; table.insert(list, o)
                end
            end
        end
    end

    -- 5. ReplicatedStorage (модули)
    local ok2, desc = pcall(function() return RS:GetDescendants() end)
    if ok2 and desc then
        for _,o in ipairs(desc) do
            if (o:IsA("ModuleScript") or o:IsA("LocalScript")) and not seen[o] then
                seen[o] = true; table.insert(list, o)
            end
        end
    end

    return list
end

-- ═════════ Получить исходник скрипта ═════════
local function getSource(script)
    if not script then return nil end
    local src = nil

    -- 1. decompile()
    if api.decompile then
        local ok2, d = pcall(function() return decompile(script) end)
        if ok2 and type(d) == "string" and d ~= "" then return d end
    end

    -- 2. getscriptbytecode + деобфускация не делаем, но можно сохранить
    if api.getscriptbytecode then
        local ok2, bc = pcall(function() return getscriptbytecode(script) end)
        if ok2 and type(bc) == "string" and bc ~= "" then
            return "-- [BYTECODE ONLY, decompile unavailable]\n"..bc:sub(1, 500)
        end
    end

    -- 3. script.Source (если сервер не отключил)
    local ok3, s = pcall(function() return script.Source end)
    if ok3 and type(s) == "string" and s ~= "" then return s end

    return nil
end

-- ═════════ Ключевые слова для поиска автобая ═════════
local KEYWORDS = {
    "autobuy", "auto_buy", "auto buy", "autobuyitem",
    "buyitem", "buy_item", "purchase", "purchas",
    "buyproduct", "buyproduct", "buyasset",
    "purchaseitem", "purchaseproduct",
    "shopbuy", "shop_buy", "shoppurchase",
    "fireproximityprompt", "fireclickdetector",
    "invokeserver", "invokesserver",
}

local function containsAny(str, keywords)
    if not str then return false, nil end
    local low = string.lower(str)
    for _,kw in ipairs(keywords) do
        if string.find(low, kw, 1, true) then return true, kw end
    end
    return false, nil
end

-- ═════════ Поиск по исходникам ═════════
local function searchInScripts(scripts)
    local results = {}
    for _,s in ipairs(scripts) do
        local name = s:GetFullName()
        local src = getSource(s)
        if src then
            local found, kw = containsAny(src, KEYWORDS)
            local foundName = containsAny(name, KEYWORDS)
            if found or foundName then
                table.insert(results, {
                    script = s,
                    name = name,
                    keyword = kw or "(name)",
                    source = src,
                })
            end
        end
    end
    return results
end

-- ═════════ Поиск функций в getgc ═════════
local function searchInGC()
    if not api.getgc then return {} end
    local ok2, gc = pcall(function() return getgc(true) end)
    if not ok2 or type(gc) ~= "table" then return {} end

    local results = {}
    for _,obj in ipairs(gc) do
        if type(obj) == "function" then
            local info = nil
            -- debug.getinfo может работать
            local ok3, inf = pcall(function() return debug.getinfo(obj) end)
            if ok3 and type(inf) == "table" then info = inf end
            local fname = info and (info.name or "") or ""
            local found, kw = containsAny(fname, KEYWORDS)
            if found then
                table.insert(results, {fn = obj, name = fname, keyword = kw})
            end
        elseif type(obj) == "table" then
            -- Таблицы с полями autobuy
            for k,v in pairs(obj) do
                if type(k) == "string" and type(v) == "function" then
                    local found, kw = containsAny(k, KEYWORDS)
                    if found then
                        table.insert(results, {fn = v, name = k, parent = obj, keyword = kw})
                    end
                end
            end
        end
    end
    return results
end

-- ═════════ Дамп всего в файл ═════════
local function dumpAll(scripts, srcResults, gcResults)
    if not api.writefile then
        log("writefile недоступен, вывод только в консоль", "warn")
        return
    end
    local out = {}
    table.insert(out, "=== AUTO BUY FINDER DUMP ===")
    table.insert(out, "Executor: "..execName)
    table.insert(out, "Scripts: "..#scripts)
    table.insert(out, "")
    table.insert(out, "=== SCRIPTS FOUND WITH KEYWORDS ===")
    for i,r in ipairs(srcResults) do
        table.insert(out, ("--- [%d] %s | kw: %s ---"):format(i, r.name, tostring(r.keyword)))
        table.insert(out, r.source:sub(1, 3000))
        table.insert(out, "")
    end
    table.insert(out, "=== GC FUNCTIONS ===")
    for i,r in ipairs(gcResults) do
        table.insert(out, ("[%d] %s | kw: %s"):format(i, r.name, tostring(r.keyword)))
    end
    local dump = table.concat(out, "\n")
    pcall(function() writefile("autobuy_dump.txt", dump) end)
    print("[Finder] дамп сохранён в autobuy_dump.txt ("..#dump.." байт)")
end

-- ═════════ ЛОГ ═════════
local logLines = {}
local function log(msg, color)
    table.insert(logLines, {text = tostring(msg)})
    print("[Finder] "..tostring(msg))
end

-- ═════════ ГЛАВНОЕ ═════════
print("[Finder] сбор скриптов...")
local scripts = collectScripts()
print("[Finder] найдено скриптов: "..#scripts)

print("[Finder] поиск по ключевым словам в исходниках...")
local srcResults = searchInScripts(scripts)
print("[Finder] совпадений: "..#srcResults)

print("[Finder] поиск в getgc()...")
local gcResults = searchInGC()
print("[Finder] функций: "..#gcResults)

-- Вывод результатов
if #srcResults == 0 and #gcResults == 0 then
    print("[Finder] НЕ НАЙДЕНО ни в скриптах, ни в GC")
    print("[Finder] попробуй расширить KEYWORDS или проверь executor")
    return
end

print("")
print("════════ РЕЗУЛЬТАТЫ ════════")

if #srcResults > 0 then
    print("--- СКРИПТЫ С КЛЮЧЕВЫМИ СЛОВАМИ ---")
    for i, r in ipairs(srcResults) do
        print(("[%d] %s | kw: %s"):format(i, r.name, tostring(r.keyword)))
        -- Первые строки для контекста
        local lines = {}
        for line in r.source:gmatch("[^\n]+") do
            table.insert(lines, line)
            if #lines > 8 then break end
        end
        print("   "..table.concat(lines, "\n   "))
    end
end

if #gcResults > 0 then
    print("--- ФУНКЦИИ В GC ---")
    for i, r in ipairs(gcResults) do
        print(("[%d] %s | kw: %s"):format(i, r.name, tostring(r.keyword)))
    end
end

-- Дамп
dumpAll(scripts, srcResults, gcResults)

-- ═════════ Попытка вызвать найденную функцию ═════════
-- Если нашли функцию с именем "autobuy" или "BuyItem" — можно попробовать её вызвать
local function tryInvoke(fn, args)
    if not fn then return false, "no fn" end
    local ok2, result = pcall(fn, table.unpack(args or {}))
    if ok2 then
        print("[Finder] вызов успешен, результат:", tostring(result))
        return true, result
    else
        print("[Finder] вызов провалился:", tostring(result))
        return false, result
    end
end

-- Пример: если в gcResults есть что-то похожее на "autobuy" — пробуем вызвать с пустыми аргументами
for _, r in ipairs(gcResults) do
    if string.find(string.lower(r.name), "autobuy", 1, true) or string.find(string.lower(r.name), "buyitem", 1, true) then
        print(("[Finder] пробую вызвать: %s"):format(r.name))
        tryInvoke(r.fn, {})
        break
    end
end

print("════════ ГОТОВО ════════")
print("[Finder] Если функция найдена, но не вызывается — смотри autobuy_dump.txt")
print("[Finder] и адаптируй аргументы под найденную сигнатуру.")

end)

if ok then print("[AutoBuy Finder] OK")
else warn("[AutoBuy Finder] FATAL: "..tostring(err)) end
