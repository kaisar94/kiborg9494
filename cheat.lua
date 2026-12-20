-- ═══════════ CE TAB — Cheat Engine analogs ═══════════
-- NOTE: raw memory scan / disasm / kernel debug невозможны в Roblox sandbox.
-- Аналоги: скан свойств инстансов, заморозка, хуки, спидхак, remote-spy.

local CE = {
    results = {},
    frozen = {},            -- [inst] = { [prop] = value }
    freezeConn = nil,
    hooks = {},
    watchConn = {},
    watched = {},           -- [inst] = { [prop] = conn }
    spyConn = nil,
    spyLog = {},
    spyActive = false,
    speedMult = 1,
    speedHooked = false,
    originalTick = nil,
    originalClock = nil,
    originalTime = nil,
    originalNamecall = nil,
    originalIndex = nil,
    hookCapable = type(hookmetamethod) == "function" or type(hookfunction) == "function",
    rawMetaCapable = type(getrawmetatable) == "function",
    classFilter = "Part",
    propFilter = "Health",
    operator = "==",
    valueInput = "",
}

-- ═══════════ CE: value matching ═══════════
local function ce_match(val, op, target)
    local vn = tonumber(val)
    local tn = tonumber(target)
    if vn and tn then
        if op == "==" then return vn == tn
        elseif op == "!=" then return vn ~= tn
        elseif op == ">" then return vn > tn
        elseif op == "<" then return vn < tn
        elseif op == ">=" then return vn >= tn
        elseif op == "<=" then return vn <= tn
        end
    end
    local vs, ts = tostring(val), tostring(target)
    if op == "==" then return vs == ts
    elseif op == "!=" then return vs ~= ts
    elseif op == "contains" then return string.find(vs, ts, 1, true) ~= nil
    end
    return false
end

-- ═══════════ CE: scanner ═══════════
local function ce_scan(isFirst)
    local sources = isFirst and WS:GetDescendants() or CE.results
    local results = {}
    local classF = CE.classFilter
    local propF = CE.propFilter
    local op = CE.operator
    local target = CE.valueInput

    local scanned = 0
    for i, inst in ipairs(sources) do
        if classF == "all" or inst.ClassName == classF then
            local ok, val = pcall(function() return inst[propF] end)
            if ok and ce_match(val, op, target) then
                table.insert(results, inst)
            end
        end
        scanned = scanned + 1
        if i % 200 == 0 then task.wait() end
    end
    CE.results = results
    return results, scanned
end

-- ═══════════ CE: freezer ═══════════
local function ce_startFreezeLoop()
    if CE.freezeConn then return end
    CE.freezeConn = RunService.Heartbeat:Connect(function()
        for inst, props in pairs(CE.frozen) do
            for prop, val in pairs(props) do
                pcall(function() inst[prop] = val end)
            end
        end
    end)
end

local function ce_freeze(inst, prop, val)
    if not inst or not prop then return false end
    if not CE.frozen[inst] then CE.frozen[inst] = {} end
    CE.frozen[inst][prop] = val
    ce_startFreezeLoop()
    return true
end

local function ce_unfreeze(inst, prop)
    if not CE.frozen[inst] then return false end
    if prop then
        CE.frozen[inst][prop] = nil
        if next(CE.frozen[inst]) == nil then CE.frozen[inst] = nil end
    else
        CE.frozen[inst] = nil
    end
    if next(CE.frozen) == nil and CE.freezeConn then
        CE.freezeConn:Disconnect()
        CE.freezeConn = nil
    end
    return true
end

-- ═══════════ CE: property watcher ═══════════
local ce_watchCallbacks = {}
local function ce_watch(inst, prop)
    if not inst or not prop then return false end
    local key = tostring(inst)..":"..prop
    if CE.watchConn[key] then return false end
    local conn = inst:GetPropertyChangedSignal(prop):Connect(function()
        local ok, val = pcall(function() return inst[prop] end)
        local tb = debug.traceback("", 2)
        local shortTb = tb:sub(1, 200):gsub("\n", " | ")
        local msg = ("[WATCH] %s.%s = %s  ⟵  %s"):format(
            inst:GetFullName(), prop, ok and tostring(val) or "?", shortTb)
        if ce_watchCallbacks[key] then ce_watchCallbacks[key](msg) end
        log(msg, C.orange)
    end)
    CE.watchConn[key] = conn
    CE.watched[key] = { inst = inst, prop = prop }
    return true
end

local function ce_unwatch(key)
    if CE.watchConn[key] then
        pcall(function() CE.watchConn[key]:Disconnect() end)
        CE.watchConn[key] = nil
    end
    CE.watched[key] = nil
end

-- ═══════════ CE: speedhack ═══════════
local function ce_applySpeed()
    local mult = CE.speedMult
    if CE.speedHooked then
        -- restore first
        if CE.originalTick and hookfunction then pcall(function() hookfunction(tick, CE.originalTick) end) end
        if CE.originalClock and hookfunction then pcall(function() hookfunction(os.clock, CE.originalClock) end) end
        if CE.originalTime and hookfunction then pcall(function() hookfunction(time, CE.originalTime) end) end
        CE.speedHooked = false
    end
    if mult == 1 then return end
    if not hookfunction then return end
    CE.originalTick = tick
    CE.originalClock = os.clock
    CE.originalTime = time
    pcall(function()
        hookfunction(tick, function() return CE.originalTick() * mult end)
        hookfunction(os.clock, function() return CE.originalClock() * mult end)
        hookfunction(time, function() return CE.originalTime() * mult end)
        CE.speedHooked = true
    end)
end

-- ═══════════ CE: remote spy ═══════════
local function ce_startSpy()
    if CE.spyActive then return end
    if not CE.rawMetaCapable then
        notify("getrawmetatable недоступен", C.red)
        return
    end
    local mt = getrawmetatable(game)
    if not mt then return end
    local oldNamecall = mt.__namecall
    CE.originalNamecall = oldNamecall
    setreadonly(mt, false)
    mt.__namecall = newcclosure(function(self, ...)
        local method = getnamecallmethod()
        if method == "FireServer" or method == "InvokeServer" then
            local args = { ... }
            local entry = {
                name = self.Name,
                class = self.ClassName,
                path = (pcall(function() return self:GetFullName() end) and self:GetFullName()) or "?",
                method = method,
                args = args,
                time = tick(),
            }
            table.insert(CE.spyLog, entry)
            if #CE.spyLog > 200 then table.remove(CE.spyLog, 1) end
            if CE.spyActive then
                local parts = {}
                for i, a in ipairs(args) do
                    local s = tostring(a)
                    if #s > 80 then s = s:sub(1, 80).."…" end
                    parts[i] = s
                end
                local msg = ("[SPY] %s:%s(%s)"):format(entry.name, method, table.concat(parts, ", "))
                log(msg, C.cyan)
            end
        end
        return oldNamecall(self, ...)
    end)
    setreadonly(mt, true)
    CE.spyActive = true
end

local function ce_stopSpy()
    if not CE.spyActive then return end
    local mt = getrawmetatable(game)
    if mt and CE.originalNamecall then
        setreadonly(mt, false)
        mt.__namecall = CE.originalNamecall
        setreadonly(mt, true)
    end
    CE.spyActive = false
end

-- ═══════════ CE: namecall hook (generic) ═══════════
local function ce_hookIndex(on)
    if not CE.rawMetaCapable then return end
    local mt = getrawmetatable(game)
    if not mt then return end
    if on then
        if CE.originalIndex then return end
        CE.originalIndex = mt.__index
        setreadonly(mt, false)
        mt.__index = newcclosure(function(self, key)
            if CE.watched and type(key) == "string" then
                local k = tostring(self)..":"..key
                -- just pass through, watcher uses signals
            end
            return CE.originalIndex(self, key)
        end)
        setreadonly(mt, true)
    else
        if CE.originalIndex then
            setreadonly(mt, false)
            mt.__index = CE.originalIndex
            setreadonly(mt, true)
            CE.originalIndex = nil
        end
    end
end

-- ═══════════ CE: instance dissector ═══════════
local function ce_dissect(inst)
    if not inst then return "нет инстанса" end
    local lines = {}
    table.insert(lines, ("▸ %s"):format(inst:GetFullName()))
    table.insert(lines, ("  Class: %s"):format(inst.ClassName))
    table.insert(lines, ("  Children: %d"):format(#inst:GetChildren()))
    table.insert(lines, "")
    local props = {}
    -- use reflection? pcall GetPropertyChangedSignal on common list
    local common = {
        "Name","ClassName","Parent","Archivable",
        "Position","CFrame","Size","Anchored","CanCollide","Transparency",
        "Health","MaxHealth","WalkSpeed","JumpPower","UseJumpPower",
        "Value","Text","Image","Color","BackgroundColor3",
        "SoundId","Volume","Looped","Playing",
        "Enabled","Visible","AbsoluteSize","AbsolutePosition",
    }
    for _, p in ipairs(common) do
        local ok, val = pcall(function() return inst[p] end)
        if ok then
            local s = tostring(val)
            if #s > 60 then s = s:sub(1, 60).."…" end
            table.insert(props, ("    %-18s = %s"):format(p, s))
        end
    end
    table.sort(props)
    for _, l in ipairs(props) do table.insert(lines, l) end
    return table.concat(lines, "\n")
end

-- ═══════════ CE: UI ═══════════
local ceOrd = 1
section(tabCE, "Property Scanner (First / Next Scan)", "🔍", ceOrd, C.accent); ceOrd = ceOrd + 1

badge(tabCE, "Аналог Cheat Engine First/Next Scan на свойствах инстансов. Не сырая память.", C.dim, ceOrd, 22); ceOrd = ceOrd + 1

-- class filter
local classLabel = mk("TextLabel", { Size = UDim2.new(1,0,0,14), BackgroundTransparency = 1,
    Text = "Класс (ClassName):", TextColor3 = C.dim, Font = Enum.Font.GothamBold,
    TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = ceOrd, ZIndex = 3 }, tabCE)
ceOrd = ceOrd + 1

local classInput = mk("TextBox", {
    Size = UDim2.new(1, 0, 0, 28),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0,
    Text = CE.classFilter,
    PlaceholderText = "Part · Model · Humanoid · Tool · all",
    PlaceholderColor3 = C.dim, TextColor3 = C.text,
    Font = Enum.Font.GothamMedium, TextSize = 11,
    ClearTextOnFocus = false, LayoutOrder = ceOrd, ZIndex = 3,
}, tabCE)
round(classInput, 7); stroke(classInput, C.accent, 1, 0.5); pad(classInput, 6)
ceOrd = ceOrd + 1
classInput:GetPropertyChangedSignal("Text"):Connect(function()
    CE.classFilter = classInput.Text ~= "" and classInput.Text or "all"
end)

-- property filter
local propLabel = mk("TextLabel", { Size = UDim2.new(1,0,0,14), BackgroundTransparency = 1,
    Text = "Свойство (Property):", TextColor3 = C.dim, Font = Enum.Font.GothamBold,
    TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = ceOrd, ZIndex = 3 }, tabCE)
ceOrd = ceOrd + 1

local propInput = mk("TextBox", {
    Size = UDim2.new(1, 0, 0, 28),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0,
    Text = CE.propFilter,
    PlaceholderText = "Health · WalkSpeed · Value · Transparency · Position",
    PlaceholderColor3 = C.dim, TextColor3 = C.text,
    Font = Enum.Font.GothamMedium, TextSize = 11,
    ClearTextOnFocus = false, LayoutOrder = ceOrd, ZIndex = 3,
}, tabCE)
round(propInput, 7); stroke(propInput, C.accent, 1, 0.5); pad(propInput, 6)
ceOrd = ceOrd + 1
propInput:GetPropertyChangedSignal("Text"):Connect(function()
    CE.propFilter = propInput.Text
end)

-- operator chips
local opLabel = mk("TextLabel", { Size = UDim2.new(1,0,0,14), BackgroundTransparency = 1,
    Text = "Оператор:", TextColor3 = C.dim, Font = Enum.Font.GothamBold,
    TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = ceOrd, ZIndex = 3 }, tabCE)
ceOrd = ceOrd + 1

local opRow = mk("Frame", { Size = UDim2.new(1,0,0,26), BackgroundTransparency = 1,
    LayoutOrder = ceOrd, ZIndex = 3 }, tabCE)
ceOrd = ceOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center }, opRow)

local opChips = {}
local function mkOpChip(key, label, col)
    local b = mk("TextButton", { Size = UDim2.new(0, 44, 1, 0), BackgroundColor3 = C.card2,
        BorderSizePixel = 0, Text = label, TextColor3 = C.text2,
        Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = false, Active = true, ZIndex = 4 }, opRow)
    round(b, 6); stroke(b, col, 1, 0.4)
    b.MouseButton1Click:Connect(function()
        CE.operator = key
        for k, chip in pairs(opChips) do
            spcall(function()
                if k == key then
                    chip.BackgroundColor3 = col; chip.TextColor3 = Color3.new(1,1,1)
                else
                    chip.BackgroundColor3 = C.card2; chip.TextColor3 = C.text2
                end
            end)
        end
    end)
    opChips[key] = b
    if key == CE.operator then
        b.BackgroundColor3 = col; b.TextColor3 = Color3.new(1,1,1)
    end
end
mkOpChip("==", "==", C.cyan)
mkOpChip("!=", "!=", C.cyan)
mkOpChip(">", ">", C.green)
mkOpChip("<", "<", C.green)
mkOpChip(">=", ">=", C.green)
mkOpChip("<=", "<=", C.green)
mkOpChip("contains", "∋", C.gold)

-- value input
local valLabel = mk("TextLabel", { Size = UDim2.new(1,0,0,14), BackgroundTransparency = 1,
    Text = "Значение:", TextColor3 = C.dim, Font = Enum.Font.GothamBold,
    TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = ceOrd, ZIndex = 3 }, tabCE)
ceOrd = ceOrd + 1

local ceValueInput = mk("TextBox", {
    Size = UDim2.new(1, 0, 0, 28),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0,
    Text = CE.valueInput,
    PlaceholderText = "100 · 0 · true · hello",
    PlaceholderColor3 = C.dim, TextColor3 = C.text,
    Font = Enum.Font.GothamMedium, TextSize = 11,
    ClearTextOnFocus = false, LayoutOrder = ceOrd, ZIndex = 3,
}, tabCE)
round(ceValueInput, 7); stroke(ceValueInput, C.gold, 1, 0.5); pad(ceValueInput, 6)
ceOrd = ceOrd + 1
ceValueInput:GetPropertyChangedSignal("Text"):Connect(function()
    CE.valueInput = ceValueInput.Text
end)

-- scan buttons
local scanRow = mk("Frame", { Size = UDim2.new(1,0,0,34), BackgroundTransparency = 1,
    LayoutOrder = ceOrd, ZIndex = 3 }, tabCE)
ceOrd = ceOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 5), VerticalAlignment = Enum.VerticalAlignment.Center }, scanRow)

local ceResultsStatus = badge(tabCE, "0 результатов", C.dim, ceOrd, 22); ceOrd = ceOrd + 1

local ceResultsList = mk("ScrollingFrame", {
    Size = UDim2.new(1, 0, 0, 220),
    BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.cyan,
    LayoutOrder = ceOrd,
    ZIndex = 2,
}, tabCE)
ceOrd = ceOrd + 1
round(ceResultsList, 8); stroke(ceResultsList, C.border, 1, 0.5)
pcall(function() ceResultsList.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, ceResultsList)

local ceSelInstance = nil
local ceSelRow = nil

local function ce_renderResults()
    for _, c in ipairs(ceResultsList:GetChildren()) do
        if not c:IsA("UIListLayout") then pcall(function() c:Destroy() end) end
    end
    if #CE.results == 0 then
        ceResultsStatus.Text = "0 результатов"
        ceResultsStatus.TextColor3 = C.dim
        return
    end
    ceResultsStatus.Text = ("%d результатов"):format(#CE.results)
    ceResultsStatus.TextColor3 = C.green
    local limit = math.min(#CE.results, 500)
    for i = 1, limit do
        local inst = CE.results[i]
        local ok, name = pcall(function() return inst:GetFullName() end)
        local label = ok and name or "?"
        local btn = mk("TextButton", {
            Size = UDim2.new(1, -6, 0, 26),
            BackgroundColor3 = C.card,
            BorderSizePixel = 0,
            Text = label,
            TextColor3 = C.text,
            Font = Enum.Font.GothamMedium,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            AutoButtonColor = false,
            Active = true,
            LayoutOrder = i,
            ZIndex = 3,
        }, ceResultsList)
        round(btn, 4)
        pad(btn, 5)
        btn.MouseButton1Click:Connect(function()
            ceSelInstance = inst
            if ceSelRow then
                spcall(function()
                    ceSelRow.BackgroundColor3 = C.card
                    ceSelRow.TextColor3 = C.text
                end)
            end
            ceSelRow = btn
            spcall(function()
                btn.BackgroundColor3 = C.accent
                btn.TextColor3 = Color3.new(1,1,1)
            end)
            local propVal = "?"
            local ok2, v = pcall(function() return inst[CE.propFilter] end)
            if ok2 then propVal = tostring(v) end
            notify(("%s.%s = %s"):format(inst.Name, CE.propFilter, propVal), C.cyan)
            if ceDumpOut then
                ceDumpOut.Text = ce_dissect(inst)
            end
        end)
    end
    ceResultsList.CanvasSize = UDim2.new(0, 0, 0, limit * 28)
end

local function ce_doFirstScan()
    local t0 = tick()
    local results, scanned = ce_scan(true)
    ce_renderResults()
    notify(("First Scan: %d из %d за %.0fмс"):format(#results, scanned, (tick()-t0)*1000),
        #results > 0 and C.green or C.gold)
    log(("CE scan: %d/%d"):format(#results, scanned), C.cyan)
end

local function ce_doNextScan()
    if #CE.results == 0 then
        notify("Сначала First Scan", C.gold); return
    end
    local t0 = tick()
    local results, scanned = ce_scan(false)
    ce_renderResults()
    notify(("Next Scan: %d из %d за %.0fмс"):format(#results, scanned, (tick()-t0)*1000),
        #results > 0 and C.green or C.gold)
end

local function ce_clearScan()
    CE.results = {}
    ce_renderResults()
    ceSelInstance = nil
    notify("Скан сброшен", C.cyan)
end

local function ce_scanBtn(text, col, cb)
    local b = mk("TextButton", { Size = UDim2.new(1/3, -4, 1, 0), BackgroundColor3 = col,
        BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = text, TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = false, Active = true, ZIndex = 4 }, scanRow)
    round(b, 7); stroke(b, col, 1, 0.3)
    b.MouseButton1Click:Connect(function() spcall(cb) end)
    return b
end
ce_scanBtn("🔍 First Scan", C.accent, ce_doFirstScan)
ce_scanBtn("🔎 Next Scan", C.cyan, ce_doNextScan)
ce_scanBtn("✕ Clear", C.red, ce_clearScan)

-- ═══════════ CE: freeze ═══════════
section(tabCE, "Freeze / Lock Value", "❄", ceOrd, C.cyan); ceOrd = ceOrd + 1

badge(tabCE, "Перезапись свойства каждый Heartbeat. Выбери результат → нажми Freeze.", C.dim, ceOrd, 22); ceOrd = ceOrd + 1

local freezeValueInput = mk("TextBox", {
    Size = UDim2.new(1, 0, 0, 28),
    BackgroundColor3 = C.bgDeep, BorderSizePixel = 0,
    Text = "",
    PlaceholderText = "значение для заморозки (число / строка)",
    PlaceholderColor3 = C.dim, TextColor3 = C.text,
    Font = Enum.Font.GothamMedium, TextSize = 11,
    ClearTextOnFocus = false, LayoutOrder = ceOrd, ZIndex = 3,
}, tabCE)
round(freezeValueInput, 7); stroke(freezeValueInput, C.cyan, 1, 0.5); pad(freezeValueInput, 6)
ceOrd = ceOrd + 1

local freezeRow = mk("Frame", { Size = UDim2.new(1,0,0,34), BackgroundTransparency = 1,
    LayoutOrder = ceOrd, ZIndex = 3 }, tabCE)
ceOrd = ceOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 5), VerticalAlignment = Enum.VerticalAlignment.Center }, freezeRow)

local ceFreezeListLabel = badge(tabCE, "заморожено: 0", C.dim, ceOrd, 20); ceOrd = ceOrd + 1

local ceFreezeListHost = mk("Frame", {
    Size = UDim2.new(1, 0, 0, 80),
    BackgroundTransparency = 1,
    LayoutOrder = ceOrd,
    ZIndex = 2,
}, tabCE)
ceOrd = ceOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, ceFreezeListHost)

local function ce_renderFreezeList()
    for _, c in ipairs(ceFreezeListHost:GetChildren()) do
        if not c:IsA("UIListLayout") then pcall(function() c:Destroy() end) end
    end
    local count = 0
    for inst, props in pairs(CE.frozen) do
        for prop, val in pairs(props) do
            count = count + 1
            local ok, name = pcall(function() return inst:GetFullName() end)
            local label = ok and name or "?"
            local row = mk("Frame", {
                Size = UDim2.new(1, 0, 0, 24),
                BackgroundColor3 = C.card,
                BorderSizePixel = 0,
                LayoutOrder = count,
                ZIndex = 3,
            }, ceFreezeListHost)
            round(row, 5); stroke(row, C.cyan, 1, 0.5)

            mk("TextLabel", {
                Size = UDim2.new(1, -70, 1, 0),
                Position = UDim2.new(0, 8, 0, 0),
                BackgroundTransparency = 1,
                Text = ("%s.%s = %s"):format(label, prop, tostring(val)),
                TextColor3 = C.text,
                Font = Enum.Font.GothamMedium,
                TextSize = 9,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 4,
            }, row)

            local unfreezeBtn = mk("TextButton", {
                Size = UDim2.new(0, 56, 0, 20),
                Position = UDim2.new(1, -64, 0.5, -10),
                BackgroundColor3 = C.red,
                BackgroundTransparency = 0.5,
                BorderSizePixel = 0,
                Text = "✕",
                TextColor3 = Color3.new(1,1,1),
                Font = Enum.Font.GothamBlack,
                TextSize = 11,
                AutoButtonColor = false,
                Active = true,
                ZIndex = 5,
            }, row)
            round(unfreezeBtn, 4); stroke(unfreezeBtn, C.red, 1, 0.3)
            unfreezeBtn.MouseButton1Click:Connect(function()
                ce_unfreeze(inst, prop)
                ce_renderFreezeList()
            end)
        end
    end
    ceFreezeListLabel.Text = ("заморожено: %d"):format(count)
    ceFreezeListLabel.TextColor3 = count > 0 and C.green or C.dim
end

local function ce_freezeBtn(text, col, cb)
    local b = mk("TextButton", { Size = UDim2.new(1/2, -4, 1, 0), BackgroundColor3 = col,
        BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = text, TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = false, Active = true, ZIndex = 4 }, freezeRow)
    round(b, 7); stroke(b, col, 1, 0.3)
    b.MouseButton1Click:Connect(function() spcall(cb) end)
    return b
end
ce_freezeBtn("❄ Freeze выбранного", C.cyan, function()
    if not ceSelInstance then notify("Выбери объект из результатов", C.gold); return end
    local raw = freezeValueInput.Text
    local v = tonumber(raw)
    if not v then
        if raw == "true" then v = true
        elseif raw == "false" then v = false
        else v = raw end
    end
    if ce_freeze(ceSelInstance, CE.propFilter, v) then
        notify(("%s.%s = %s"):format(ceSelInstance.Name, CE.propFilter, tostring(v)), C.green)
        ce_renderFreezeList()
    end
end)
ce_freezeBtn("🧹 Очистить всё", C.red, function()
    for inst in pairs(CE.frozen) do
        ce_unfreeze(inst, nil)
    end
    ce_renderFreezeList()
    notify("Заморозки сняты", C.cyan)
end)

-- ═══════════ CE: dissect ═══════════
section(tabCE, "Dissect Data (дамп свойств)", "🔬", ceOrd, C.neon); ceOrd = ceOrd + 1

button(tabCE, "🔬 Дамп выбранного объекта", C.accent, function()
    if not ceSelInstance then notify("Выбери объект из результатов", C.gold); return end
    if ceDumpOut then ceDumpOut.Text = ce_dissect(ceSelInstance) end
    notify("Дамп готов", C.cyan)
end, ceOrd); ceOrd = ceOrd + 1

local ceDumpOut = mk("TextLabel", {
    Size = UDim2.new(1, 0, 0, 140),
    BackgroundColor3 = C.bgDeep,
    BorderSizePixel = 0,
    Text = "—",
    TextColor3 = C.cyan,
    Font = Enum.Font.Code,
    TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true,
    LayoutOrder = ceOrd,
    ZIndex = 3,
}, tabCE)
round(ceDumpOut, 8); stroke(ceDumpOut, C.border, 1, 0.5); pad(ceDumpOut, 6)
ceOrd = ceOrd + 1

-- ═══════════ CE: property watcher ═══════════
section(tabCE, "Property Watcher (Find what writes)", "👁", ceOrd, C.orange); ceOrd = ceOrd + 1

badge(tabCE, "Аналог Find what writes/accesses — сигнал на изменение свойства + traceback.", C.dim, ceOrd, 22); ceOrd = ceOrd + 1

local watchRow = mk("Frame", { Size = UDim2.new(1,0,0,34), BackgroundTransparency = 1,
    LayoutOrder = ceOrd, ZIndex = 3 }, tabCE)
ceOrd = ceOrd + 1
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 5), VerticalAlignment = Enum.VerticalAlignment.Center }, watchRow)

local ceWatchStatus = badge(tabCE, "наблюдений: 0", C.dim, ceOrd, 20); ceOrd = ceOrd + 1

local function ce_watchBtn(text, col, cb)
    local b = mk("TextButton", { Size = UDim2.new(1/2, -4, 1, 0), BackgroundColor3 = col,
        BackgroundTransparency = 0.85, BorderSizePixel = 0, Text = text, TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = false, Active = true, ZIndex = 4 }, watchRow)
    round(b, 7); stroke(b, col, 1, 0.3)
    b.MouseButton1Click:Connect(function() spcall(cb) end)
    return b
end
ce_watchBtn("👁 Начать наблюдение", C.orange, function()
    if not ceSelInstance then notify("Выбери объект", C.gold); return end
    if ce_watch(ceSelInstance, CE.propFilter) then
        notify("Наблюдение: "..ceSelInstance.Name.."."..CE.propFilter, C.orange)
        ceWatchStatus.Text = ("наблюдений: %d"):format(#CE.watched)
        ceWatchStatus.TextColor3 = C.green
    else
        notify("Уже наблюдается", C.gold)
    end
end)
ce_watchBtn("🧹 Снять все", C.red, function()
    for key in pairs(CE.watched) do ce_unwatch(key) end
    ceWatchStatus.Text = "наблюдений: 0"
    ceWatchStatus.TextColor3 = C.dim
    notify("Наблюдения сняты", C.cyan)
end)

-- ═══════════ CE: speedhack ═══════════
section(tabCE, "Speedhack", "⏩", ceOrd, C.green); ceOrd = ceOrd + 1

if not hookfunction then
    badge(tabCE, "hookfunction недоступен — спидхак выключен", C.red, ceOrd, 22); ceOrd = ceOrd + 1
else
    badge(tabCE, "Хук tick/os.clock/time. 1 = норма, 2 = x2, 0.5 = x0.5.", C.dim, ceOrd, 22); ceOrd = ceOrd + 1
end

slider(tabCE, "Speedhack множитель", 0.25, 4, CE.speedMult, function(v)
    CE.speedMult = v
    if CE.speedHooked or v ~= 1 then ce_applySpeed() end
end, ceOrd, 2); ceOrd = ceOrd + 1

button(tabCE, "⏩ Применить Speedhack", C.green, function()
    ce_applySpeed()
    notify("Speedhack: x"..CE.speedMult, C.green)
end, ceOrd); ceOrd = ceOrd + 1

button(tabCE, "⏹ Сбросить (x1)", C.red, function()
    CE.speedMult = 1
    ce_applySpeed()
    notify("Speedhack сброшен", C.cyan)
end, ceOrd); ceOrd = ceOrd + 1

-- ═══════════ CE: remote spy ═══════════
section(tabCE, "Remote Spy (Network)", "📡", ceOrd, C.gold); ceOrd = ceOrd + 1

if not CE.rawMetaCapable then
    badge(tabCE, "getrawmetatable недоступен — spy выключен", C.red, ceOrd, 22); ceOrd = ceOrd + 1
else
    badge(tabCE, "Хук __namecall → лог FireServer / InvokeServer. Аналог packet capture.", C.dim, ceOrd, 22); ceOrd = ceOrd + 1
end

toggle(tabCE, "Активен Remote Spy", false, function(on)
    if on then ce_startSpy() else ce_stopSpy() end
    notify(on and "Remote Spy ON" or "Remote Spy OFF", on and C.green or C.red)
end, ceOrd); ceOrd = ceOrd + 1

button(tabCE, "📋 Показать лог (консоль)", C.cyan, function()
    if #CE.spyLog == 0 then
        notify("Лог пуст", C.gold); return
    end
    for i, e in ipairs(CE.spyLog) do
        local args = {}
        for j, a in ipairs(e.args) do
            local s = tostring(a)
            if #s > 100 then s = s:sub(1, 100).."…" end
            args[j] = s
        end
        print(("[%d] %s:%s(%s)"):format(i, e.name, e.method, table.concat(args, ", ")))
    end
    notify(("Лог: %d записей (F9)"):format(#CE.spyLog), C.cyan)
end, ceOrd); ceOrd = ceOrd + 1

button(tabCE, "🧹 Очистить лог", C.red, function()
    CE.spyLog = {}
    notify("Лог очищен", C.cyan)
end, ceOrd); ceOrd = ceOrd + 1

-- ═══════════ CE: quick tools ═══════════
section(tabCE, "Quick Tools", "🚀", ceOrd, C.accent2); ceOrd = ceOrd + 1

button(tabCE, "🔍 Найти всех Humanoid в Workspace", C.accent2, function()
    local found = {}
    for _, d in ipairs(WS:GetDescendants()) do
        if d:IsA("Humanoid") then
            local ok, hp = pcall(function() return d.Health end)
            if ok then
                table.insert(found, ("%s [%.0f/%.0f]"):format(
                    d:GetFullName(), hp, d.MaxHealth))
            end
        end
    end
    for i, line in ipairs(found) do print(i, line) end
    notify(("Humanoid: %d (F9)"):format(#found), C.cyan)
end, ceOrd); ceOrd = ceOrd + 1

button(tabCE, "🔍 Найти все RemoteEvent", C.accent2, function()
    local found = {}
    for _, src in ipairs({ReplicatedStorage, WS, LP, LP:FindFirstChildOfClass("Backpack")}) do
        if src then
            for _, d in ipairs(src:GetDescendants()) do
                if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
                    table.insert(found, d.ClassName..": "..d:GetFullName())
                end
            end
        end
    end
    for i, line in ipairs(found) do print(i, line) end
    notify(("Remote: %d (F9)"):format(#found), C.cyan)
end, ceOrd); ceOrd = ceOrd + 1

button(tabCE, "🔍 Все anchored части в Workspace", C.accent2, function()
    local found = {}
    for _, d in ipairs(WS:GetDescendants()) do
        if d:IsA("BasePart") and d.Anchored then
            table.insert(found, d:GetFullName())
        end
    end
    for i, line in ipairs(found) do print(i, line) end
    notify(("Anchored: %d (F9)"):format(#found), C.cyan)
end, ceOrd); ceOrd = ceOrd + 1

badge(tabCE, "CE-аналоги — уровень инстансов. Сырая память, дизасм, kernel debug — недоступны в Roblox sandbox.", C.dim, ceOrd, 26)
