local ADDON_NAME, NS = ...
_G.NemesisWatch = NS

NS.VERSION = "1.3.0"
NS.MEDIA_PATH = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\"

-- =========================================================
-- Secret-Value & Safe API Helpers (WoW Forever 16001 / 12.0+)
-- =========================================================

local function IsSecret(val)
    return (issecretvalue ~= nil) and issecretvalue(val)
end
NS.IsSecret = IsSecret

local function SafeBool(val)
    if IsSecret(val) then
        return false
    end
    return val == true
end
NS.SafeBool = SafeBool

local function SafeString(val)
    if IsSecret(val) or type(val) ~= "string" then
        return nil
    end
    if val == "" or (UNKNOWNOBJECT and val == UNKNOWNOBJECT) then
        return nil
    end
    return val
end
NS.SafeString = SafeString

local function SafeNumber(val)
    if IsSecret(val) or type(val) ~= "number" then
        return nil
    end
    return val
end
NS.SafeNumber = SafeNumber

-- =========================================================
-- Defaults & Database Initialization
-- =========================================================

local DEFAULTS = {
    size = 64, -- Skill-window sized default (64x64), freely scalable 36..256
    locked = false,
    showMascot = true,
    mascotTheme = "auto", -- "auto" | "alliance" | "horde"
    point = "CENTER",
    relPoint = "CENTER",
    x = 220,
    y = -60,

    chatAlert = true,
    bannerAlert = true,
    enemySound = true,
    enemySoundChoice = "custom", -- "custom" | "ping" | "whisper" | "chime"
    nemesisSound = true,

    autoTrackDeaths = true,
    autoTrackKills = true,

    nemesisAlertCooldown = 45,
    enemySoundCooldown = 20,

    nemeses = {},
}

NS.SOUND_CHOICES = {
    custom = {
        label = "Custom Alarm (Eigen)",
        file = NS.MEDIA_PATH .. "enemy_custom.ogg",
    },
    ping = {
        label = "Sanfter Radar-Ping",
        id = (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175,
    },
    whisper = {
        label = "Dezenter Tropfen-Ton",
        id = (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081,
    },
    chime = {
        label = "Warmer Kristall-Klang",
        id = (SOUNDKIT and SOUNDKIT.IG_PLAYER_INVITE) or 880,
    },
}

NS.NEMESIS_SOUND_ID = (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175

local function ApplyDefaults(target, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(target[k]) ~= "table" then
                target[k] = {}
            end
            ApplyDefaults(target[k], v)
        elseif target[k] == nil then
            target[k] = v
        end
    end
end

-- =========================================================
-- Utility Formatting & Key Normalization
-- =========================================================

local function NormalizeNameKey(name)
    if not name or name == "" then
        return nil
    end
    return string.lower((string.gsub(name, "%s+", "")))
end
NS.NormalizeNameKey = NormalizeNameKey

local function SplitBaseName(name)
    if not name then
        return nil
    end
    local dash = string.find(name, "-", 1, true)
    if dash then
        return string.sub(name, 1, dash - 1)
    end
    return name
end

function NS:ColorizeByClass(text, classFile)
    if classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile] then
        local c = RAID_CLASS_COLORS[classFile]
        if c.colorStr then
            return "|c" .. c.colorStr .. text .. "|r"
        end
    end
    return "|cffff6666" .. text .. "|r"
end

function NS:Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff4444[NemesisWatch]|r " .. tostring(msg))
    end
end

function NS:PlaySafeSound(soundID)
    if not soundID then
        return
    end
    pcall(PlaySound, soundID, "Master")
end

function NS:PlayEnemySound()
    local choice = self.db and self.SOUND_CHOICES[self.db.enemySoundChoice] or self.SOUND_CHOICES.custom
    if choice and choice.file and PlaySoundFile then
        local ok, willPlay = pcall(PlaySoundFile, choice.file, "Master")
        if ok and willPlay then
            return
        end
    end
    self:PlaySafeSound((choice and choice.id) or 3175)
end

function NS:PlayNemesisSound()
    self:PlaySafeSound(self.NEMESIS_SOUND_ID)
end

NS.THEME_CHOICES = {
    auto = "Automatisch (Fraktion)",
    alliance = "Allianz (Footman)",
    horde = "Horde (Ork-Grunzer)",
}

function NS:GetMascotPrefix()
    local pref = self.db and self.db.mascotTheme or "auto"
    if pref == "alliance" then
        return "alliance_"
    elseif pref == "horde" then
        return "horde_"
    end
    local ok, fac = pcall(UnitFactionGroup, "player")
    fac = ok and SafeString(fac) or nil
    if fac == "Horde" then
        return "horde_"
    end
    return "alliance_"
end

-- =========================================================
-- Nemesis Registry Management
-- =========================================================

function NS:FindNemesis(fullKey, rawName)
    if not self.db or not self.db.nemeses then
        return nil, nil
    end
    local normFull = NormalizeNameKey(fullKey)
    if normFull and self.db.nemeses[normFull] then
        return self.db.nemeses[normFull], normFull
    end

    local normShort = NormalizeNameKey(rawName or SplitBaseName(fullKey))
    if not normShort then
        return nil, nil
    end
    if self.db.nemeses[normShort] then
        return self.db.nemeses[normShort], normShort
    end

    for k, entry in pairs(self.db.nemeses) do
        local entryShort = NormalizeNameKey(entry.rawName or SplitBaseName(entry.name or k))
        if entryShort and entryShort == normShort then
            return entry, k
        end
    end
    return nil, nil
end

function NS:UpsertNemesis(info, deltaWins, deltaLosses, note)
    if not self.db or not info then
        return nil
    end
    local displayName = info.name or info.rawName
    if not displayName or displayName == "" then
        return nil
    end

    local entry, key = self:FindNemesis(info.fullKey or displayName, info.rawName or SplitBaseName(displayName))
    if not entry then
        key = NormalizeNameKey(info.fullKey or displayName)
        if not key then
            return nil
        end
        entry = {
            name = displayName,
            fullKey = info.fullKey or displayName,
            rawName = info.rawName or SplitBaseName(displayName),
            class = info.class,
            level = info.level,
            wins = 0,
            losses = 0,
            note = nil,
            addedAt = time(),
            lastSeen = time(),
            lastZone = SafeString(GetRealZoneText and GetRealZoneText()) or "",
        }
        self.db.nemeses[key] = entry
    end

    if info.fullKey and string.find(info.fullKey, "-", 1, true) then
        entry.fullKey = info.fullKey
    end
    if info.class then
        entry.class = info.class
    end
    if info.level and info.level > 0 then
        entry.level = info.level
    end
    if deltaWins and deltaWins ~= 0 then
        entry.wins = math.max(0, (entry.wins or 0) + deltaWins)
    end
    if deltaLosses and deltaLosses ~= 0 then
        entry.losses = math.max(0, (entry.losses or 0) + deltaLosses)
    end
    if note and note ~= "" then
        entry.note = note
    end
    entry.lastSeen = time()
    local zone = SafeString(GetRealZoneText and GetRealZoneText())
    if zone then
        entry.lastZone = zone
    end

    if self.RefreshConfigList then
        self:RefreshConfigList()
    end
    self:EvaluateProximityState()
    return entry
end

function NS:RemoveNemesisByKeyOrName(query)
    if not self.db or not query or query == "" then
        return false
    end
    local entry, key = self:FindNemesis(query, SplitBaseName(query))
    if entry and key then
        local removedName = entry.name or query
        self.db.nemeses[key] = nil
        if self.RefreshConfigList then
            self:RefreshConfigList()
        end
        self:EvaluateProximityState()
        return true, removedName
    end
    return false
end

-- =========================================================
-- Unit Inspection & Proximity Tracking
-- =========================================================

NS.activePlates = {}      -- [unitToken] = playerInfo
NS.recentSightings = {}   -- [normKey] = { info = playerInfo, expiresAt = number }
NS.recentCombatants = {}  -- [normKey] = { info = playerInfo, time = number, targetedMe = bool, wasMyTarget = bool, wasDead = bool }
NS.lastNemesisAlert = {}  -- [normKey] = timestamp
NS.lastRecordStamp = {}   -- [normKey] = timestamp (dedupe kills/deaths)
NS.lastEnemyChimeAt = 0
NS.currentState = "IDLE"  -- "IDLE" | "ENEMY" | "NEMESIS"
NS.demoState = nil
NS.demoExpiresAt = 0

local SIGHTING_TTL = 8.0
local COMBATANT_TTL = 15.0

local IS_RETAIL_MAINLINE = (WOW_PROJECT_ID ~= nil and WOW_PROJECT_MAINLINE ~= nil and WOW_PROJECT_ID == WOW_PROJECT_MAINLINE)

local function IsInBattlegroundOrInstance()
    if IsInInstance then
        local ok, inInst, instType = pcall(IsInInstance)
        if ok then
            instType = SafeString(instType)
            if instType == "pvp" or instType == "arena" or instType == "party" or instType == "raid" or instType == "scenario" then
                return true
            end
            if SafeBool(inInst) then
                return true
            end
        end
    end
    if C_PvP and C_PvP.IsBattleground then
        local ok, isBG = pcall(C_PvP.IsBattleground)
        if ok and SafeBool(isBG) then
            return true
        end
    end
    if UnitInBattleground then
        local ok, bgIndex = pcall(UnitInBattleground, "player")
        if ok and bgIndex ~= nil and not IsSecret(bgIndex) then
            return true
        end
    end
    -- Auto-pause inside Sanctuary hubs (e.g. Dornogal, Dalaran, Valdrakken, Shattrath) so cities never spam alerts!
    if GetZonePVPInfo then
        local okZ, pvpType = pcall(GetZonePVPInfo)
        if okZ and SafeString(pvpType) == "sanctuary" then
            return true
        end
    end
    return false
end
NS.IsInBattlegroundOrInstance = IsInBattlegroundOrInstance

local function IsRestrictedContext(unit)
    if IsInBattlegroundOrInstance() then
        return true
    end
    if C_Secrets then
        if C_Secrets.ShouldUnitIdentityBeSecret then
            local ok, res = pcall(C_Secrets.ShouldUnitIdentityBeSecret, unit)
            if ok and SafeBool(res) then
                return true
            end
        end
    end
    return false
end

function NS:InspectOpposingPlayer(unit)
    if not unit or IsSecret(unit) or IsRestrictedContext(unit) then
        return nil
    end

    local okExists, exists = pcall(UnitExists, unit)
    if not okExists or not SafeBool(exists) then
        return nil
    end

    local okPlayer, isPlayer = pcall(UnitIsPlayer, unit)
    if not okPlayer or not SafeBool(isPlayer) then
        return nil
    end

    local okSelf, isSelf = pcall(UnitIsUnit, unit, "player")
    if okSelf and SafeBool(isSelf) then
        return nil
    end

    local isOpposing = false
    local okMyFac, myFaction = pcall(UnitFactionGroup, "player")
    local okTheirFac, theirFaction = pcall(UnitFactionGroup, unit)
    myFaction = okMyFac and SafeString(myFaction) or nil
    theirFaction = okTheirFac and SafeString(theirFaction) or nil

    if myFaction and theirFaction then
        if myFaction == "Neutral" or theirFaction == "Neutral" then
            isOpposing = false
        else
            isOpposing = (myFaction ~= theirFaction)
        end
    else
        local okEnemy, isEnemy = pcall(UnitIsEnemy, "player", unit)
        isOpposing = okEnemy and SafeBool(isEnemy)
    end

    if not isOpposing then
        return nil
    end

    -- On Retail Mainline, ignore peaceful unflagged opposite-faction players when War Mode is off
    -- (only alert on actually attackable War-Mode / PvP-flagged enemies!)
    if IS_RETAIL_MAINLINE then
        local okAtk, canAtk = pcall(UnitCanAttack, "player", unit)
        if not (okAtk and SafeBool(canAtk)) then
            return nil
        end
    end

    local okName, rawName, rawRealm = pcall(UnitName, unit)
    if not okName then
        return nil
    end
    rawName = SafeString(rawName)
    rawRealm = SafeString(rawRealm)
    if not rawName then
        return nil
    end

    local fullKey = (rawRealm and rawRealm ~= "") and (rawName .. "-" .. rawRealm) or rawName
    local shortName = rawName
    if Ambiguate then
        local okAmb, amb = pcall(Ambiguate, fullKey, "short")
        if okAmb and SafeString(amb) then
            shortName = SafeString(amb)
        end
    end

    local okClass, _, classFile = pcall(UnitClass, unit)
    classFile = okClass and SafeString(classFile) or nil

    local okLvl, level = pcall(UnitLevel, unit)
    level = okLvl and SafeNumber(level) or nil

    local okDead, isDead = pcall(UnitIsDeadOrGhost, unit)
    isDead = okDead and SafeBool(isDead) or false

    local normKey = NormalizeNameKey(fullKey) or NormalizeNameKey(rawName)

    return {
        normKey = normKey,
        name = shortName,
        rawName = rawName,
        fullKey = fullKey,
        class = classFile,
        level = level,
        isDead = isDead,
    }
end

function NS:TrackCombatant(unit, info, wasMyTarget)
    if not info or not info.normKey then
        return
    end
    local now = GetTime()
    local rec = self.recentCombatants[info.normKey]
    if not rec then
        rec = {
            info = info,
            time = now,
            targetedMe = false,
            wasMyTarget = false,
            wasDead = info.isDead,
        }
        self.recentCombatants[info.normKey] = rec
    end

    rec.info = info
    rec.time = now
    if wasMyTarget then
        rec.wasMyTarget = true
    end

    local okTarget, targetsMe = pcall(UnitIsUnit, unit .. "target", "player")
    if okTarget and SafeBool(targetsMe) then
        rec.targetedMe = true
    end

    -- Detect transition from alive -> dead for PvP kill credit
    if not rec.wasDead and info.isDead and rec.wasMyTarget and self.db and self.db.autoTrackKills then
        self:RecordPvPKill(info)
    end
    rec.wasDead = info.isDead
end

function NS:RecordPvPKill(info)
    if IsInBattlegroundOrInstance() then
        return
    end
    if not info or not info.normKey then
        return
    end
    local now = GetTime()
    if self.lastRecordStamp[info.normKey] and (now - self.lastRecordStamp[info.normKey]) < 10 then
        return
    end
    self.lastRecordStamp[info.normKey] = now

    local entry = self:UpsertNemesis(info, 1, 0)
    if entry then
        local colored = self:ColorizeByClass(entry.name, entry.class)
        self:Print(string.format("Sieg gegen %s verbucht! Bilanz: |cff55ff55%d|r:|cffff5555%d|r", colored, entry.wins or 0, entry.losses or 0))
    end
end

function NS:HandlePlayerDead()
    if IsInBattlegroundOrInstance() then
        wipe(self.recentCombatants)
        return
    end
    if not self.db or not self.db.autoTrackDeaths then
        return
    end
    local now = GetTime()
    local bestRec = nil
    local bestScore = -1

    for key, rec in pairs(self.recentCombatants) do
        local age = now - (rec.time or 0)
        if age <= COMBATANT_TTL and rec.info and not rec.info.isDead then
            local score = (COMBATANT_TTL - age)
            if rec.targetedMe then
                score = score + 50
            end
            if rec.wasMyTarget then
                score = score + 30
            end
            if score > bestScore then
                bestScore = score
                bestRec = rec
            end
        else
            self.recentCombatants[key] = nil
        end
    end

    if bestRec and bestRec.info then
        local info = bestRec.info
        if self.lastRecordStamp[info.normKey] and (now - self.lastRecordStamp[info.normKey]) < 8 then
            return
        end
        self.lastRecordStamp[info.normKey] = now

        local entry = self:UpsertNemesis(info, 0, 1)
        if entry then
            local colored = self:ColorizeByClass(entry.name, entry.class)
            self:Print(string.format("Von %s besiegt — als Nemesis gespeichert! Bilanz: |cff55ff55%d|r:|cffff5555%d|r", colored, entry.wins or 0, entry.losses or 0))
        end
    end
end

function NS:TriggerNemesisAlert(entry, info)
    if not self.db or not entry then
        return
    end
    local key = NormalizeNameKey(entry.fullKey or entry.name) or "unknown"
    local now = GetTime()
    local cooldown = self.db.nemesisAlertCooldown or 45

    if self.lastNemesisAlert[key] and (now - self.lastNemesisAlert[key]) < cooldown then
        return
    end
    self.lastNemesisAlert[key] = now

    local classFile = (info and info.class) or entry.class
    local coloredName = self:ColorizeByClass(entry.name, classFile)
    local wins = entry.wins or 0
    local losses = entry.losses or 0
    local lvlText = (info and info.level and info.level > 0) and (" (Stufe " .. info.level .. ")") or ""
    local noteText = (entry.note and entry.note ~= "") and (" — \"" .. entry.note .. "\"") or ""

    if self.db.chatAlert then
        self:Print(string.format(
            "|cffff3333WARNUNG! Nemesis in Sichtweite:|r %s%s — Bilanz: |cff55ff55%d|r:|cffff5555%d|r%s",
            coloredName, lvlText, wins, losses, noteText
        ))
    end

    if self.db.bannerAlert and self.ShowNemesisBanner then
        self:ShowNemesisBanner(entry, info)
    end

    if self.db.nemesisSound then
        self:PlayNemesisSound()
    end
end

function NS:TriggerEnemyFactionChime()
    if not self.db or not self.db.enemySound then
        return
    end
    local now = GetTime()
    local cooldown = self.db.enemySoundCooldown or 20
    if (now - self.lastEnemyChimeAt) < cooldown then
        return
    end
    self.lastEnemyChimeAt = now
    self:PlayEnemySound()
end

function NS:CollectNearbyEnemies()
    local now = GetTime()
    local enemiesByKey = {}
    local nemesesFound = {}
    local enemyCount = 0

    for token, cached in pairs(self.activePlates) do
        local refreshed = self:InspectOpposingPlayer(token)
        local info = refreshed or cached
        if info and not info.isDead and info.normKey then
            if refreshed then
                self.activePlates[token] = refreshed
                self:TrackCombatant(token, refreshed, false)
            end
            if not enemiesByKey[info.normKey] then
                enemiesByKey[info.normKey] = info
                enemyCount = enemyCount + 1
                local nemEntry = self:FindNemesis(info.fullKey, info.rawName)
                if nemEntry then
                    nemEntry.lastSeen = time()
                    table.insert(nemesesFound, { entry = nemEntry, info = info })
                end
            end
        end
    end

    for key, sighting in pairs(self.recentSightings) do
        if sighting.expiresAt <= now then
            self.recentSightings[key] = nil
        elseif sighting.info and not sighting.info.isDead and not enemiesByKey[key] then
            enemiesByKey[key] = sighting.info
            enemyCount = enemyCount + 1
            local nemEntry = self:FindNemesis(sighting.info.fullKey, sighting.info.rawName)
            if nemEntry then
                nemEntry.lastSeen = time()
                table.insert(nemesesFound, { entry = nemEntry, info = sighting.info })
            end
        end
    end

    return enemiesByKey, enemyCount, nemesesFound
end

function NS:EvaluateProximityState()
    local now = GetTime()

    if self.demoState and now < self.demoExpiresAt then
        if self.ApplyMascotLayout then
            self:ApplyMascotLayout(true)
        end
        if self.UpdateMascotVisualState then
            local demoCount = (self.demoState == "IDLE") and 0 or 1
            self:UpdateMascotVisualState(self.demoState, demoCount, nil, nil)
        end
        return
    else
        self.demoState = nil
    end

    -- Completely pause & auto-hide inside Battlegrounds (WSG, AB, AV, Darkspear Islands) & Instances
    if IsInBattlegroundOrInstance() then
        if next(self.activePlates) ~= nil then
            wipe(self.activePlates)
        end
        if next(self.recentSightings) ~= nil then
            wipe(self.recentSightings)
        end
        if next(self.recentCombatants) ~= nil then
            wipe(self.recentCombatants)
        end
        self.currentState = "IDLE"
        if self.bannerFrame and self.bannerFrame:IsShown() then
            self.bannerFrame:Hide()
        end
        if self.ApplyMascotLayout then
            self:ApplyMascotLayout(true)
        end
        return
    end

    if self.ApplyMascotLayout then
        self:ApplyMascotLayout(true)
    end

    local enemiesByKey, enemyCount, nemesesFound = self:CollectNearbyEnemies()
    local prevState = self.currentState
    local nextState = "IDLE"

    if #nemesesFound > 0 then
        nextState = "NEMESIS"
        for _, pair in ipairs(nemesesFound) do
            self:TriggerNemesisAlert(pair.entry, pair.info)
        end
    elseif enemyCount > 0 then
        nextState = "ENEMY"
        if prevState == "IDLE" then
            self:TriggerEnemyFactionChime()
        end
    end

    self.currentState = nextState
    if self.UpdateMascotVisualState then
        self:UpdateMascotVisualState(nextState, enemyCount, enemiesByKey, nemesesFound)
    end
end

function NS:ScanTransientUnit(unit, isTarget)
    local info = self:InspectOpposingPlayer(unit)
    if not info then
        return
    end

    self:TrackCombatant(unit, info, isTarget)

    if not info.isDead and info.normKey then
        local isNewSighting = (self.recentSightings[info.normKey] == nil)
        self.recentSightings[info.normKey] = {
            info = info,
            expiresAt = GetTime() + SIGHTING_TTL,
        }
        if isNewSighting and self.currentState == "IDLE" then
            local nemEntry = self:FindNemesis(info.fullKey, info.rawName)
            if not nemEntry then
                self:TriggerEnemyFactionChime()
            end
        end
    end

    self:EvaluateProximityState()
end

function NS:RunDemo(mode)
    self.demoState = mode
    self.demoExpiresAt = GetTime() + 6.0

    if mode == "NEMESIS" then
        local fakeEntry = {
            name = "Grimjaw",
            class = "ROGUE",
            wins = 1,
            losses = 3,
            note = "Gankt am Flugpunkt!",
        }
        local fakeInfo = {
            name = "Grimjaw",
            class = "ROGUE",
            level = 60,
        }
        if self.db.chatAlert then
            self:Print("|cffff3333[TEST] WARNUNG! Nemesis in Sichtweite:|r |cfffff569Grimjaw|r (Stufe 60) — Bilanz: |cff55ff551|r:|cffff55553|r — \"Gankt am Flugpunkt!\"")
        end
        if self.db.bannerAlert and self.ShowNemesisBanner then
            self:ShowNemesisBanner(fakeEntry, fakeInfo)
        end
        if self.db.nemesisSound then
            self:PlayNemesisSound()
        end
    elseif mode == "ENEMY" then
        self:Print("|cffffaa33[TEST]|r Gegnerische Fraktion in der Nähe gespottet (Waffen-Wedel-Animation).")
        if self.db.enemySound then
            self:PlayEnemySound()
        end
    else
        self:Print("|cff66ccff[TEST]|r Status: Ruhig (Wach-Animation).")
    end

    self:EvaluateProximityState()
end

-- =========================================================
-- Event Dispatcher & Periodic Cleanup
-- =========================================================

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("ZONE_CHANGED")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("UPDATE_BATTLEFIELD_STATUS")
eventFrame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
eventFrame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
eventFrame:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
eventFrame:RegisterEvent("UNIT_HEALTH")
eventFrame:RegisterEvent("UNIT_FACTION")
eventFrame:RegisterEvent("PLAYER_DEAD")
eventFrame:RegisterEvent("PLAYER_PVP_KILLS_CHANGED")

eventFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON_NAME then
            if type(_G.NemesisWatchDB) ~= "table" then
                _G.NemesisWatchDB = {}
            end
            ApplyDefaults(_G.NemesisWatchDB, DEFAULTS)
            NS.db = _G.NemesisWatchDB

            if not NS.db.migratedCustomSound120 then
                NS.db.enemySoundChoice = "custom"
                NS.db.migratedCustomSound120 = true
            end

            if NS.InitUI then
                NS:InitUI()
            end
            if NS.InitConfigUI then
                NS:InitConfigUI()
            end

            NS:Print("geladen! Rechtsklick auf die Pixel-Figur oder |cffffd100/nw|r für Einstellungen & Tests.")
        end
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED" or event == "ZONE_CHANGED_NEW_AREA" or event == "UPDATE_BATTLEFIELD_STATUS" then
        if event ~= "UPDATE_BATTLEFIELD_STATUS" or IsInBattlegroundOrInstance() then
            wipe(NS.activePlates)
            wipe(NS.recentSightings)
            wipe(NS.recentCombatants)
        end
        NS:EvaluateProximityState()
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        if arg1 and not IsSecret(arg1) then
            local info = NS:InspectOpposingPlayer(arg1)
            if info then
                NS.activePlates[arg1] = info
                NS:TrackCombatant(arg1, info, false)
                NS:EvaluateProximityState()
            end
        end
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        if arg1 and not IsSecret(arg1) and NS.activePlates[arg1] then
            NS.activePlates[arg1] = nil
            NS:EvaluateProximityState()
        end
    elseif event == "PLAYER_TARGET_CHANGED" then
        NS:ScanTransientUnit("target", true)
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        NS:ScanTransientUnit("mouseover", false)
    elseif event == "UNIT_FACTION" then
        if arg1 and not IsSecret(arg1) then
            if NS.activePlates[arg1] or string.find(arg1, "^nameplate") then
                NS.activePlates[arg1] = NS:InspectOpposingPlayer(arg1)
                NS:EvaluateProximityState()
            end
        end
    elseif event == "UNIT_HEALTH" then
        if arg1 and not IsSecret(arg1) then
            if arg1 == "target" then
                NS:ScanTransientUnit("target", true)
            elseif NS.activePlates[arg1] then
                local info = NS:InspectOpposingPlayer(arg1)
                if info then
                    NS.activePlates[arg1] = info
                    NS:TrackCombatant(arg1, info, false)
                    if info.isDead then
                        NS:EvaluateProximityState()
                    end
                end
            end
        end
    elseif event == "PLAYER_PVP_KILLS_CHANGED" then
        if IsInBattlegroundOrInstance() then
            return
        end
        if NS.db and NS.db.autoTrackKills then
            local targetInfo = NS:InspectOpposingPlayer("target")
            if targetInfo and targetInfo.isDead then
                NS:RecordPvPKill(targetInfo)
            else
                -- Fallback: check most recent combatant within 5s
                local now = GetTime()
                local latest = nil
                local latestTime = 0
                for _, rec in pairs(NS.recentCombatants) do
                    if rec.wasMyTarget and (now - rec.time) <= 5 and rec.time > latestTime then
                        latest = rec.info
                        latestTime = rec.time
                    end
                end
                if latest then
                    NS:RecordPvPKill(latest)
                end
            end
        end
    elseif event == "PLAYER_DEAD" then
        NS:HandlePlayerDead()
    end
end)

local pollElapsed = 0
eventFrame:SetScript("OnUpdate", function(_, elapsed)
    pollElapsed = pollElapsed + elapsed
    if pollElapsed >= 0.5 then
        pollElapsed = 0
        if NS.db then
            NS:EvaluateProximityState()
        end
    end
end)

-- =========================================================
-- Slash Commands (/nw & /nemesis)
-- =========================================================

function NS:AddCurrentTargetOrName(rest)
    local trimmed = strtrim(rest or "")
    if trimmed == "" then
        -- Try current target (works for opposing players or any player in open world for testing)
        if not IsRestrictedContext("target") then
            local okEx, exists = pcall(UnitExists, "target")
            local okPl, isPl = pcall(UnitIsPlayer, "target")
            if okEx and SafeBool(exists) and okPl and SafeBool(isPl) then
                local okN, rawName, rawRealm = pcall(UnitName, "target")
                rawName = okN and SafeString(rawName) or nil
                rawRealm = okN and SafeString(rawRealm) or nil
                if rawName then
                    local fullKey = (rawRealm and rawRealm ~= "") and (rawName .. "-" .. rawRealm) or rawName
                    local _, classFile = UnitClass("target")
                    local level = SafeNumber(UnitLevel("target"))
                    local entry = self:UpsertNemesis({
                        name = rawName,
                        rawName = rawName,
                        fullKey = fullKey,
                        class = SafeString(classFile),
                        level = level,
                    }, 0, 0)
                    if entry then
                        self:Print("Ziel als Nemesis gespeichert: " .. self:ColorizeByClass(entry.name, entry.class))
                        return
                    end
                end
            end
        end
        self:Print("Bitte wähle einen Spieler ins Ziel oder nutze: |cffffd100/nw add <Name> [Notiz]|r")
        return
    end

    local targetName, note = string.match(trimmed, "^(%S+)%s*(.*)$")
    if targetName then
        local entry = self:UpsertNemesis({
            name = targetName,
            rawName = SplitBaseName(targetName),
            fullKey = targetName,
        }, 0, 0, note)
        if entry then
            self:Print("Als Nemesis gespeichert: |cffff6666" .. entry.name .. "|r" .. ((note and note ~= "") and (" (\"" .. note .. "\")") or ""))
        end
    end
end

SLASH_NEMESISWATCH1 = "/nw"
SLASH_NEMESISWATCH2 = "/nemesis"
SlashCmdList["NEMESISWATCH"] = function(msg)
    local cmd, rest = string.match(strtrim(msg or ""), "^(%S*)%s*(.-)$")
    cmd = string.lower(cmd or "")

    if cmd == "" or cmd == "config" or cmd == "options" then
        if NS.ToggleConfigUI then
            NS:ToggleConfigUI()
        end
    elseif cmd == "add" then
        NS:AddCurrentTargetOrName(rest)
    elseif cmd == "remove" or cmd == "del" or cmd == "rm" then
        local ok, removedName = NS:RemoveNemesisByKeyOrName(strtrim(rest or ""))
        if ok then
            NS:Print("Nemesis entfernt: " .. tostring(removedName))
        else
            NS:Print("Kein Eintrag gefunden für: " .. tostring(rest))
        end
    elseif cmd == "list" then
        local count = 0
        NS:Print("--- Deine Nemesis-Liste ---")
        for _, entry in pairs(NS.db.nemeses) do
            count = count + 1
            local col = NS:ColorizeByClass(entry.name, entry.class)
            local zone = (entry.lastZone and entry.lastZone ~= "") and (" [" .. entry.lastZone .. "]") or ""
            local note = (entry.note and entry.note ~= "") and (" — " .. entry.note) or ""
            NS:Print(string.format("• %s: |cff55ff55%dS|r / |cffff5555%dN|r%s%s", col, entry.wins or 0, entry.losses or 0, zone, note))
        end
        if count == 0 then
            NS:Print("Noch keine Nemesis-Einträge vorhanden. Nutze |cffffd100/nw add <Name>|r oder kämpfe im Open-World-PvP!")
        end
    elseif cmd == "scale" or cmd == "size" then
        local val = tonumber(rest)
        if val then
            -- Accept either multiplier (0.5 - 4.0) or pixel size (36 - 256)
            local px = (val <= 5) and math.floor(64 * val + 0.5) or math.floor(val + 0.5)
            px = math.max(36, math.min(256, px))
            NS.db.size = px
            if NS.ApplyMascotLayout then
                NS:ApplyMascotLayout()
            end
            NS:Print(string.format("Pixel-Figur Größe gesetzt auf %dx%d px.", px, px))
        else
            NS:Print("Nutzung: |cffffd100/nw scale 1.0|r (0.6 bis 4.0) oder Pixelgröße (36 bis 256).")
        end
    elseif cmd == "sound" then
        NS.db.enemySound = not NS.db.enemySound
        NS:Print("Ton bei gegnerischer Fraktion: " .. (NS.db.enemySound and "|cff55ff55AN|r" or "|cffff5555AUS|r"))
    elseif cmd == "lock" then
        NS.db.locked = not NS.db.locked
        if NS.ApplyMascotLayout then
            NS:ApplyMascotLayout()
        end
        NS:Print("Pixel-Figur Position: " .. (NS.db.locked and "|cffffaa33GESPERRT|r" or "|cff55ff55ENTSPERRT|r"))
    elseif cmd == "reset" then
        NS.db.point = "CENTER"
        NS.db.relPoint = "CENTER"
        NS.db.x = 220
        NS.db.y = -60
        NS.db.size = 64
        NS.db.locked = false
        if NS.ApplyMascotLayout then
            NS:ApplyMascotLayout()
        end
        NS:Print("Position und Größe der Pixel-Figur zurückgesetzt.")
    elseif cmd == "test" then
        local mode = string.upper(strtrim(rest or ""))
        if mode == "IDLE" or mode == "RUHIG" then
            NS:RunDemo("IDLE")
        elseif mode == "ENEMY" or mode == "FRAKTION" then
            NS:RunDemo("ENEMY")
        else
            NS:RunDemo("NEMESIS")
        end
    else
        NS:Print("Befehle: |cffffd100/nw|r (Menü), |cffffd100/nw add [Name]|r, |cffffd100/nw remove <Name>|r, |cffffd100/nw list|r, |cffffd100/nw scale <0.6-4.0>|r, |cffffd100/nw sound|r, |cffffd100/nw lock|r, |cffffd100/nw test [idle|enemy|nemesis]|r")
    end
end
