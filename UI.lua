local _, NS = ...

-- =========================================================
-- Sprite Animations & Visual Theme Definitions
-- =========================================================

local ANIMATIONS = {
    IDLE = {
        suffixes = { "idle_1.tga", "idle_2.tga" },
        interval = 0.75,
        bgColor = { 0.08, 0.10, 0.15, 0.82 },
        borderColor = { 0.28, 0.36, 0.48, 0.95 },
        statusLabel = "|cff77ccffAlles ruhig|r",
    },
    ENEMY = {
        suffixes = { "enemy_1.tga", "enemy_2.tga", "enemy_3.tga", "enemy_2.tga" },
        interval = 0.14,
        bgColor = { 0.18, 0.11, 0.04, 0.88 },
        borderColor = { 1.00, 0.68, 0.15, 1.00 },
        statusLabel = "|cffffaa22Feindliche Fraktion in der Nähe!|r",
    },
    NEMESIS = {
        suffixes = { "nemesis_1.tga", "nemesis_2.tga" },
        interval = 0.18,
        bgColor = { 0.24, 0.04, 0.05, 0.92 },
        borderColor = { 1.00, 0.18, 0.18, 1.00 },
        statusLabel = "|cffff3333NEMESIS IN SICHTWEITE!|r",
    },
}

local function GetSpritePath(state, frameIdx)
    local anim = ANIMATIONS[state] or ANIMATIONS.IDLE
    local prefix = (NS.GetMascotPrefix and NS:GetMascotPrefix()) or "alliance_"
    local suffix = anim.suffixes[((frameIdx - 1) % #anim.suffixes) + 1]
    return NS.MEDIA_PATH .. prefix .. suffix
end

local function SetPixelTexture(tex, path)
    -- NEAREST filtering preserves crisp pixel-art edges at any scale
    local ok = pcall(tex.SetTexture, tex, path, "CLAMP", "CLAMP", "NEAREST")
    if not ok then
        tex:SetTexture(path)
    end
end
NS.SetPixelTexture = SetPixelTexture

-- =========================================================
-- Scalable Pixel-Mascot Frame
-- =========================================================

function NS:InitUI()
    if self.mascotFrame then
        return
    end

    local f = CreateFrame("Frame", "NemesisWatchMascotFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:RegisterForDrag("LeftButton")

    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 2,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
    end

    -- Inner glow frame for pulse effects
    local glow = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    glow:SetPoint("TOPLEFT", 2, -2)
    glow:SetPoint("BOTTOMRIGHT", -2, 2)
    glow:SetColorTexture(1, 0.2, 0.2, 0)
    f.glow = glow

    -- Main Pixel Character Sprite
    local sprite = f:CreateTexture(nil, "ARTWORK")
    sprite:SetPoint("TOPLEFT", 4, -4)
    sprite:SetPoint("BOTTOMRIGHT", -4, 4)
    SetPixelTexture(sprite, GetSpritePath("IDLE", 1))
    f.sprite = sprite

    -- Enemy count badge (top-right corner)
    local badgeBG = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    badgeBG:SetSize(18, 18)
    badgeBG:SetPoint("TOPRIGHT", 4, 4)
    if badgeBG.SetBackdrop then
        badgeBG:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        badgeBG:SetBackdropColor(0.12, 0.08, 0.04, 0.95)
        badgeBG:SetBackdropBorderColor(1.0, 0.7, 0.2, 1.0)
    end
    local countText = badgeBG:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    countText:SetPoint("CENTER", 0, 0)
    countText:SetText("1")
    badgeBG.text = countText
    badgeBG:Hide()
    f.badge = badgeBG

    -- Bottom-right subtle resize grip (hidden when locked)
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -1, 1)
    local gripTex = grip:CreateTexture(nil, "OVERLAY")
    gripTex:SetAllPoints()
    gripTex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip.tex = gripTex

    grip:SetScript("OnEnter", function()
        gripTex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    end)
    grip:SetScript("OnLeave", function()
        gripTex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    end)

    grip:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" or (NS.db and NS.db.locked) then
            return
        end
        local scale = UIParent:GetEffectiveScale()
        local startX, startY = GetCursorPosition()
        startX, startY = startX / scale, startY / scale
        local startSize = NS.db.size or 64

        grip:SetScript("OnUpdate", function()
            local curX, curY = GetCursorPosition()
            curX, curY = curX / scale, curY / scale
            local delta = math.max(curX - startX, startY - curY)
            local nextSize = math.floor(math.max(36, math.min(256, startSize + delta)) + 0.5)
            if nextSize ~= NS.db.size then
                NS.db.size = nextSize
                NS:ApplyMascotLayout(true)
                if NS.SyncScaleSlider then
                    NS:SyncScaleSlider()
                end
            end
        end)
    end)

    grip:SetScript("OnMouseUp", function()
        grip:SetScript("OnUpdate", nil)
    end)
    f.grip = grip

    -- Dragging to reposition
    f:SetScript("OnDragStart", function(self)
        if NS.db and not NS.db.locked then
            self:StartMoving()
        end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        if NS.db and point then
            NS.db.point = point
            NS.db.relPoint = relPoint
            NS.db.x = math.floor(x + 0.5)
            NS.db.y = math.floor(y + 0.5)
        end
    end)

    -- Shift + MouseWheel quick scaling
    f:SetScript("OnMouseWheel", function(_, delta)
        if not IsShiftKeyDown() or (NS.db and NS.db.locked) then
            return
        end
        local nextSize = math.max(36, math.min(256, (NS.db.size or 64) + (delta * 8)))
        NS.db.size = nextSize
        NS:ApplyMascotLayout(true)
        if NS.SyncScaleSlider then
            NS:SyncScaleSlider()
        end
    end)

    -- Right-click opens Config & Nemesis menu
    f:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" and NS.ToggleConfigUI then
            NS:ToggleConfigUI()
        end
    end)

    -- Rich Hover Tooltip
    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("NemesisWatch", 1.0, 0.32, 0.32)

        local anim = ANIMATIONS[NS.visualState or "IDLE"] or ANIMATIONS.IDLE
        GameTooltip:AddLine("Status: " .. anim.statusLabel, 1, 1, 1)

        if NS.lastNemesesFound and #NS.lastNemesesFound > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Erkannte Nemesis-Gegner:", 1, 0.35, 0.35)
            for _, item in ipairs(NS.lastNemesesFound) do
                local e = item.entry
                local col = NS:ColorizeByClass(e.name, (item.info and item.info.class) or e.class)
                GameTooltip:AddDoubleLine(col, string.format("%dS : %dN", e.wins or 0, e.losses or 0), 1, 1, 1, 0.9, 0.9, 0.9)
            end
        elseif NS.lastEnemiesByKey then
            local shown = 0
            for _, info in pairs(NS.lastEnemiesByKey) do
                if shown == 0 then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine("Feinde in Sichtweite:", 1, 0.75, 0.25)
                end
                shown = shown + 1
                if shown <= 6 then
                    local col = NS:ColorizeByClass(info.name, info.class)
                    local lvl = (info.level and info.level > 0) and ("St. " .. info.level) or ""
                    GameTooltip:AddDoubleLine(col, lvl, 1, 1, 1, 0.75, 0.75, 0.75)
                end
            end
        end

        GameTooltip:AddLine(" ")
        if NS.db and not NS.db.locked then
            GameTooltip:AddLine("Linksklick-Ziehen: Verschieben", 0.65, 0.65, 0.65)
            GameTooltip:AddLine("Ecke / Shift+Mausrad: Größe ändern", 0.65, 0.65, 0.65)
        end
        GameTooltip:AddLine("Rechtsklick: Einstellungen & Nemesis-Liste", 0.55, 0.85, 1.0)
        GameTooltip:Show()
    end)

    f:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- Frame-by-frame sprite animation + subtle pulse/shake on Nemesis
    f.animIndex = 1
    f.animTimer = 0
    f.pulseClock = 0

    f:SetScript("OnUpdate", function(self, elapsed)
        local state = NS.visualState or "IDLE"
        local anim = ANIMATIONS[state] or ANIMATIONS.IDLE

        self.animTimer = self.animTimer + elapsed
        if self.animTimer >= anim.interval then
            self.animTimer = self.animTimer % anim.interval
            self.animIndex = (self.animIndex % #anim.suffixes) + 1
            SetPixelTexture(self.sprite, GetSpritePath(state, self.animIndex))
        end

        self.pulseClock = self.pulseClock + elapsed
        if state == "NEMESIS" then
            local pulse = 0.16 + 0.14 * math.sin(self.pulseClock * 9.0)
            self.glow:SetColorTexture(1.0, 0.1, 0.1, pulse)
            local jitterX = math.sin(self.pulseClock * 38.0) * 1.2
            self.sprite:ClearAllPoints()
            self.sprite:SetPoint("TOPLEFT", 4 + jitterX, -4)
            self.sprite:SetPoint("BOTTOMRIGHT", -4 + jitterX, 4)
        elseif state == "ENEMY" then
            local pulse = 0.08 + 0.07 * math.sin(self.pulseClock * 5.0)
            self.glow:SetColorTexture(1.0, 0.65, 0.1, pulse)
            self.sprite:ClearAllPoints()
            self.sprite:SetPoint("TOPLEFT", 4, -4)
            self.sprite:SetPoint("BOTTOMRIGHT", -4, 4)
        else
            self.glow:SetColorTexture(0, 0, 0, 0)
            self.sprite:ClearAllPoints()
            self.sprite:SetPoint("TOPLEFT", 4, -4)
            self.sprite:SetPoint("BOTTOMRIGHT", -4, 4)
        end
    end)

    self.mascotFrame = f
    self:InitBannerFrame()
    self:ApplyMascotLayout()
    self:UpdateMascotVisualState("IDLE", 0, nil, nil)
end

function NS:RefreshMascotSprite()
    if not self.mascotFrame then
        return
    end
    local state = self.visualState or "IDLE"
    self.mascotFrame.animIndex = 1
    self.mascotFrame.animTimer = 0
    SetPixelTexture(self.mascotFrame.sprite, GetSpritePath(state, 1))
    if self.bannerFrame and self.bannerFrame.icon then
        SetPixelTexture(self.bannerFrame.icon, GetSpritePath("NEMESIS", 1))
    end
end

function NS:ApplyMascotLayout(keepPosition)
    local f = self.mascotFrame
    if not f or not self.db then
        return
    end

    local size = math.max(36, math.min(256, self.db.size or 64))
    f:SetSize(size, size)

    if not keepPosition then
        f:ClearAllPoints()
        f:SetPoint(
            self.db.point or "CENTER",
            UIParent,
            self.db.relPoint or "CENTER",
            self.db.x or 220,
            self.db.y or -60
        )
    end

    if self.db.locked then
        f.grip:Hide()
    else
        f.grip:Show()
    end

    local inDemo = (self.demoState ~= nil) and (GetTime() < (self.demoExpiresAt or 0))
    local pausedInBG = (not inDemo) and self.IsInBattlegroundOrInstance and self.IsInBattlegroundOrInstance()

    if self.db.showMascot == false or pausedInBG then
        f:Hide()
    else
        f:Show()
    end
end

function NS:UpdateMascotVisualState(state, enemyCount, enemiesByKey, nemesesFound)
    self.lastEnemiesByKey = enemiesByKey
    self.lastNemesesFound = nemesesFound

    local f = self.mascotFrame
    if not f then
        return
    end

    local anim = ANIMATIONS[state] or ANIMATIONS.IDLE
    local curPrefix = (self.GetMascotPrefix and self:GetMascotPrefix()) or "alliance_"
    if self.visualState ~= state or self.lastPrefix ~= curPrefix then
        self.visualState = state
        self.lastPrefix = curPrefix
        f.animIndex = 1
        f.animTimer = 0
        SetPixelTexture(f.sprite, GetSpritePath(state, 1))

        if f.SetBackdropColor then
            f:SetBackdropColor(unpack(anim.bgColor))
            f:SetBackdropBorderColor(unpack(anim.borderColor))
        end
    end

    if enemyCount and enemyCount > 0 then
        f.badge.text:SetText(tostring(enemyCount))
        if state == "NEMESIS" and f.badge.SetBackdropBorderColor then
            f.badge:SetBackdropBorderColor(1.0, 0.22, 0.22, 1.0)
        elseif f.badge.SetBackdropBorderColor then
            f.badge:SetBackdropBorderColor(1.0, 0.70, 0.20, 1.0)
        end
        f.badge:Show()
    else
        f.badge:Hide()
    end
end

-- =========================================================
-- Visual On-Screen Nemesis Alert Banner
-- =========================================================

function NS:InitBannerFrame()
    if self.bannerFrame then
        return
    end

    local b = CreateFrame("Frame", "NemesisWatchAlertBanner", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetSize(440, 68)
    b:SetPoint("TOP", UIParent, "TOP", 0, -135)
    b:SetFrameStrata("HIGH")
    b:EnableMouse(false)

    if b.SetBackdrop then
        b:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 2,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        b:SetBackdropColor(0.16, 0.02, 0.03, 0.92)
        b:SetBackdropBorderColor(1.0, 0.20, 0.20, 1.0)
    end

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(48, 48)
    icon:SetPoint("LEFT", 10, 0)
    SetPixelTexture(icon, GetSpritePath("NEMESIS", 1))
    b.icon = icon

    local title = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, -4)
    title:SetPoint("RIGHT", -12, 0)
    title:SetJustifyH("LEFT")
    title:SetText("|cffff3333NEMESIS ENTDECKT!|r")
    b.title = title

    local sub = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -5)
    sub:SetPoint("RIGHT", -12, 0)
    sub:SetJustifyH("LEFT")
    b.sub = sub

    b.timer = 0
    b.duration = 5.0
    b:SetScript("OnUpdate", function(self, elapsed)
        self.timer = self.timer + elapsed
        if self.timer >= self.duration then
            self:Hide()
            return
        end

        local frameIdx = (math.floor(self.timer / 0.2) % 2) + 1
        SetPixelTexture(self.icon, GetSpritePath("NEMESIS", frameIdx))

        if self.timer < 0.2 then
            self:SetAlpha(self.timer / 0.2)
        elseif self.timer > (self.duration - 0.8) then
            self:SetAlpha(math.max(0, (self.duration - self.timer) / 0.8))
        else
            self:SetAlpha(1.0)
        end
    end)

    b:Hide()
    self.bannerFrame = b
end

function NS:ShowNemesisBanner(entry, info)
    if not self.bannerFrame or not entry then
        return
    end
    local b = self.bannerFrame
    local classFile = (info and info.class) or entry.class
    local coloredName = self:ColorizeByClass(entry.name, classFile)
    local lvl = (info and info.level and info.level > 0) and (" (St. " .. info.level .. ")") or ""

    b.title:SetText("|cffff3333NEMESIS IN DER NÄHE:|r " .. coloredName .. lvl)

    local detail = string.format("Bilanz: |cff55ff55%d Siege|r  /  |cffff5555%d Niederlagen|r", entry.wins or 0, entry.losses or 0)
    if entry.note and entry.note ~= "" then
        detail = detail .. "  |cffcccccc— \"" .. entry.note .. "\"|r"
    end
    b.sub:SetText(detail)

    SetPixelTexture(b.icon, GetSpritePath("NEMESIS", 1))
    b.timer = 0
    b:SetAlpha(0)
    b:Show()
end
