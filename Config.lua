local _, NS = ...

-- =========================================================
-- Right-Click Settings & Nemesis List Window
-- =========================================================

local SOUND_ORDER = { "custom", "ping", "whisper", "chime" }
local THEME_ORDER = { "auto", "alliance", "horde" }

local function CreateCheckbox(parent, label, x, y, getVal, setVal)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", x, y)
    cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cb.text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    cb.text:SetText(label)

    cb:SetScript("OnShow", function(self)
        self:SetChecked(getVal())
    end)
    cb:SetScript("OnClick", function(self)
        setVal(self:GetChecked() and true or false)
    end)
    cb:SetChecked(getVal())
    return cb
end

local function CreateActionButton(parent, text, width, height, onClick)
    local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetSize(width, height)
    btn:SetText(text)
    btn:SetScript("OnClick", onClick)
    return btn
end

function NS:InitConfigUI()
    if self.configFrame then
        return
    end

    local panel = CreateFrame("Frame", "NemesisWatchConfigFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    panel:SetSize(370, 502)
    panel:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", panel.StopMovingOrSizing)

    if panel.SetBackdrop then
        panel:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 2,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        panel:SetBackdropColor(0.07, 0.08, 0.11, 0.96)
        panel:SetBackdropBorderColor(0.85, 0.25, 0.25, 1.0)
    end

    if UISpecialFrames then
        table.insert(UISpecialFrames, "NemesisWatchConfigFrame")
    end

    local header = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 14, -12)
    header:SetText("|cffff4444NemesisWatch|r — Einstellungen")

    local closeBtn = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -2, -2)

    -- Checkboxes
    CreateCheckbox(panel, "Visuelles Warn-Banner bei Nemesis", 12, -40,
        function() return NS.db.bannerAlert end,
        function(v) NS.db.bannerAlert = v end
    )
    CreateCheckbox(panel, "Chat-Warnung bei Nemesis", 12, -64,
        function() return NS.db.chatAlert end,
        function(v) NS.db.chatAlert = v end
    )
    CreateCheckbox(panel, "Warn-Ton bei Nemesis (Radar-Ping)", 12, -88,
        function() return NS.db.nemesisSound end,
        function(v) NS.db.nemesisSound = v end
    )
    CreateCheckbox(panel, "Ton bei gegnerischer Fraktion", 12, -112,
        function() return NS.db.enemySound end,
        function(v) NS.db.enemySound = v end
    )

    -- Sound selector cycle button + preview
    local soundLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    soundLabel:SetPoint("TOPLEFT", 18, -142)
    soundLabel:SetText("Fraktions-Ton:")

    local soundBtn = CreateActionButton(panel, "", 175, 22, function(self)
        local cur = NS.db.enemySoundChoice or "custom"
        local nextIdx = 1
        for i, key in ipairs(SOUND_ORDER) do
            if key == cur then
                nextIdx = (i % #SOUND_ORDER) + 1
                break
            end
        end
        local nextKey = SOUND_ORDER[nextIdx]
        NS.db.enemySoundChoice = nextKey
        self:SetText(NS.SOUND_CHOICES[nextKey].label)
        NS:PlayEnemySound()
    end)
    soundBtn:SetPoint("LEFT", soundLabel, "RIGHT", 8, 0)

    local previewBtn = CreateActionButton(panel, "Hören", 60, 22, function()
        NS:PlayEnemySound()
    end)
    previewBtn:SetPoint("LEFT", soundBtn, "RIGHT", 6, 0)
    panel.soundBtn = soundBtn

    -- Mascot Faction Style Selector (Auto / Alliance Footman / Horde Orc Grunt)
    local themeLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    themeLabel:SetPoint("TOPLEFT", 18, -172)
    themeLabel:SetText("Pixel-Figur:")

    local themeBtn = CreateActionButton(panel, "", 241, 22, function(self)
        local cur = NS.db.mascotTheme or "auto"
        local nextIdx = 1
        for i, key in ipairs(THEME_ORDER) do
            if key == cur then
                nextIdx = (i % #THEME_ORDER) + 1
                break
            end
        end
        local nextKey = THEME_ORDER[nextIdx]
        NS.db.mascotTheme = nextKey
        self:SetText(NS.THEME_CHOICES[nextKey])
        if NS.RefreshMascotSprite then
            NS:RefreshMascotSprite()
        end
    end)
    themeBtn:SetPoint("LEFT", themeLabel, "RIGHT", 18, 0)
    panel.themeBtn = themeBtn

    -- Mascot Size Controls
    local sizeTitle = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    sizeTitle:SetPoint("TOPLEFT", 18, -204)
    sizeTitle:SetText("Größe Pixel-Figur:")

    local minusBtn = CreateActionButton(panel, "-", 26, 22, function()
        NS.db.size = math.max(36, (NS.db.size or 64) - 8)
        NS:ApplyMascotLayout(true)
        NS:SyncScaleSlider()
    end)
    minusBtn:SetPoint("LEFT", sizeTitle, "RIGHT", 10, 0)

    local sizeValText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sizeValText:SetSize(72, 20)
    sizeValText:SetPoint("LEFT", minusBtn, "RIGHT", 4, 0)
    sizeValText:SetJustifyH("CENTER")
    panel.sizeValText = sizeValText

    local plusBtn = CreateActionButton(panel, "+", 26, 22, function()
        NS.db.size = math.min(256, (NS.db.size or 64) + 8)
        NS:ApplyMascotLayout(true)
        NS:SyncScaleSlider()
    end)
    plusBtn:SetPoint("LEFT", sizeValText, "RIGHT", 4, 0)

    local resetSizeBtn = CreateActionButton(panel, "64px (Skill)", 82, 22, function()
        NS.db.size = 64
        NS:ApplyMascotLayout(true)
        NS:SyncScaleSlider()
    end)
    resetSizeBtn:SetPoint("LEFT", plusBtn, "RIGHT", 8, 0)

    CreateCheckbox(panel, "Pixel-Figur Position & Größe sperren", 12, -230,
        function() return NS.db.locked end,
        function(v)
            NS.db.locked = v
            NS:ApplyMascotLayout(true)
        end
    )

    -- Demo / Preview Row
    local demoLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    demoLabel:SetPoint("TOPLEFT", 16, -262)
    demoLabel:SetText("Animationen & Warnung testen:")

    local demoIdle = CreateActionButton(panel, "Test: Ruhig", 105, 22, function()
        NS:RunDemo("IDLE")
    end)
    demoIdle:SetPoint("TOPLEFT", 14, -280)

    local demoEnemy = CreateActionButton(panel, "Test: Fraktion", 112, 22, function()
        NS:RunDemo("ENEMY")
    end)
    demoEnemy:SetPoint("LEFT", demoIdle, "RIGHT", 6, 0)

    local demoNemesis = CreateActionButton(panel, "Test: Nemesis!", 112, 22, function()
        NS:RunDemo("NEMESIS")
    end)
    demoNemesis:SetPoint("LEFT", demoEnemy, "RIGHT", 6, 0)

    -- Quick Add Target / Name Input
    local listHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    listHeader:SetPoint("TOPLEFT", 16, -314)
    listHeader:SetText("Gespeicherte Nemesis-Gegner:")

    local addTargetBtn = CreateActionButton(panel, "+ Ziel merken", 110, 22, function()
        NS:AddCurrentTargetOrName("")
    end)
    addTargetBtn:SetPoint("TOPRIGHT", -14, -310)

    local nameBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    nameBox:SetSize(235, 22)
    nameBox:SetPoint("TOPLEFT", 20, -338)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(64)

    local addNameBtn = CreateActionButton(panel, "Hinzufügen", 96, 22, function()
        local txt = strtrim(nameBox:GetText() or "")
        if txt ~= "" then
            NS:AddCurrentTargetOrName(txt)
            nameBox:SetText("")
            nameBox:ClearFocus()
        end
    end)
    addNameBtn:SetPoint("LEFT", nameBox, "RIGHT", 8, 0)
    nameBox:SetScript("OnEnterPressed", function()
        addNameBtn:Click()
    end)

    -- Nemesis List Container
    local listBox = CreateFrame("Frame", nil, panel, BackdropTemplateMixin and "BackdropTemplate" or nil)
    listBox:SetPoint("TOPLEFT", 14, -366)
    listBox:SetPoint("BOTTOMRIGHT", -14, 14)
    listBox:EnableMouseWheel(true)
    if listBox.SetBackdrop then
        listBox:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        listBox:SetBackdropColor(0.04, 0.05, 0.07, 0.9)
        listBox:SetBackdropBorderColor(0.25, 0.28, 0.35, 1.0)
    end

    panel.rows = {}
    panel.scrollOffset = 0
    local MAX_ROWS = 5

    for i = 1, MAX_ROWS do
        local row = CreateFrame("Frame", nil, listBox)
        row:SetHeight(22)
        row:SetPoint("TOPLEFT", 6, -4 - (i - 1) * 23)
        row:SetPoint("TOPRIGHT", -6, -4 - (i - 1) * 23)

        row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.nameText:SetPoint("LEFT", 2, 0)
        row.nameText:SetWidth(185)
        row.nameText:SetJustifyH("LEFT")

        row.scoreText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.scoreText:SetPoint("LEFT", row.nameText, "RIGHT", 4, 0)
        row.scoreText:SetWidth(95)
        row.scoreText:SetJustifyH("RIGHT")

        row.delBtn = CreateActionButton(row, "X", 22, 18, function(self)
            if self.nemKey then
                NS.db.nemeses[self.nemKey] = nil
                NS:RefreshConfigList()
                NS:EvaluateProximityState()
            end
        end)
        row.delBtn:SetPoint("RIGHT", -2, 0)

        panel.rows[i] = row
    end

    local emptyText = listBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    emptyText:SetPoint("CENTER", 0, 0)
    emptyText:SetText("Noch keine Nemesis gespeichert.\nWird bei PvP-Kämpfen automatisch erfasst!")
    panel.emptyText = emptyText

    listBox:SetScript("OnMouseWheel", function(_, delta)
        panel.scrollOffset = math.max(0, panel.scrollOffset - delta)
        NS:RefreshConfigList()
    end)

    panel:SetScript("OnShow", function()
        local choice = NS.SOUND_CHOICES[NS.db.enemySoundChoice or "custom"] or NS.SOUND_CHOICES.custom
        panel.soundBtn:SetText(choice.label)
        local thKey = NS.db.mascotTheme or "auto"
        panel.themeBtn:SetText(NS.THEME_CHOICES[thKey] or NS.THEME_CHOICES.auto)
        NS:SyncScaleSlider()
        NS:RefreshConfigList()
    end)

    panel:Hide()
    self.configFrame = panel
end

function NS:SyncScaleSlider()
    if not self.configFrame or not self.configFrame.sizeValText then
        return
    end
    local sz = NS.db.size or 64
    local pct = math.floor((sz / 64) * 100 + 0.5)
    self.configFrame.sizeValText:SetText(string.format("%dpx (%d%%)", sz, pct))
end

function NS:RefreshConfigList()
    local panel = self.configFrame
    if not panel or not self.db then
        return
    end

    local items = {}
    for k, entry in pairs(self.db.nemeses) do
        table.insert(items, { key = k, entry = entry })
    end
    table.sort(items, function(a, b)
        return (a.entry.lastSeen or 0) > (b.entry.lastSeen or 0)
    end)

    local maxOffset = math.max(0, #items - #panel.rows)
    if panel.scrollOffset > maxOffset then
        panel.scrollOffset = maxOffset
    end

    panel.emptyText:SetShown(#items == 0)

    for i, row in ipairs(panel.rows) do
        local item = items[i + panel.scrollOffset]
        if item then
            local e = item.entry
            local col = self:ColorizeByClass(e.name or item.key, e.class)
            local zone = (e.lastZone and e.lastZone ~= "") and (" |cff888888(" .. e.lastZone .. ")|r") or ""
            row.nameText:SetText(col .. zone)
            row.scoreText:SetText(string.format("|cff55ff55%dS|r : |cffff5555%dN|r", e.wins or 0, e.losses or 0))
            row.delBtn.nemKey = item.key
            row:Show()
        else
            row:Hide()
        end
    end
end

function NS:ToggleConfigUI()
    if not self.configFrame then
        self:InitConfigUI()
    end
    if self.configFrame:IsShown() then
        self.configFrame:Hide()
    else
        self.configFrame:Show()
    end
end
