local addonName = ...
local STA = CreateFrame("Frame", "SealTwistAssistantFrame")
_G.SealTwistAssistant = STA

local defaults = {
    point = "CENTER",
    x = 0,
    y = -180,
    width = 320,
    height = 30,
    iconSize = 34,
    twistWindow = 0.40,
    preGlowWindow = 0.75,
    showOnlyWithSeal = false,
    sound = true,
    alpha = 1,
    scale = 1,
    locked = true,
}

local state = {
    swingStart = 0,
    swingEnd = 0,
    swingDuration = 3.6,
    inTwistWindow = false,
    lastSoundAt = 0,
    activeSealName = nil,
    activeSealTexture = nil,
    activeSealDuration = 0,
    activeSealExpiration = 0,
    showTwistBannerUntil = 0,
    twistArmed = false,
    notFacing = false,
    lastFacingErrorAt = 0,
    hasShaman = false,
    hasCrusaderStrike = false,
    hasJudgement = false,
}

local ui = {}
local settingsCategory = nil

local spellNames = {
    command = "Seal of Command",
    martyr = "Seal of the Martyr",
    justice = "Seal of Justice",
    wisdom = "Seal of Wisdom",
    light = "Seal of Light",
    righteousness = "Seal of Righteousness",
    crusader = "Seal of the Crusader",
    vengeance = "Seal of Vengeance",
    judgement = "Judgement",
    crusaderStrike = "Crusader Strike",
}

local CLASSIC_SPELL_TEXTURES = {
    ["Seal of Command"] = "Interface\\Icons\\Ability_Warrior_InnerRage",
    ["Seal of the Martyr"] = "Interface\\Icons\\Ability_Paladin_SealOfBlood",
    ["Seal of Justice"] = "Interface\\Icons\\Ability_Paladin_SealOfJustice",
    ["Seal of Wisdom"] = "Interface\\Icons\\Spell_Holy_RighteousnessAura",
    ["Seal of Light"] = "Interface\\Icons\\Spell_Holy_HealingAura",
    ["Seal of Righteousness"] = "Interface\\Icons\\Ability_ThunderBolt",
    ["Seal of the Crusader"] = "Interface\\Icons\\Spell_Holy_HolySmite",
    ["Seal of Vengeance"] = "Interface\\Icons\\Ability_Paladin_SealOfVengeance",
}

local WF_TEXTURE = "Interface\\Icons\\Spell_Nature_Cyclone"

local sealTextures = {
    command = CLASSIC_SPELL_TEXTURES["Seal of Command"],
    martyr = CLASSIC_SPELL_TEXTURES["Seal of the Martyr"],
    justice = CLASSIC_SPELL_TEXTURES["Seal of Justice"],
    wisdom = CLASSIC_SPELL_TEXTURES["Seal of Wisdom"],
    light = CLASSIC_SPELL_TEXTURES["Seal of Light"],
    righteousness = CLASSIC_SPELL_TEXTURES["Seal of Righteousness"],
    crusader = CLASSIC_SPELL_TEXTURES["Seal of the Crusader"],
    vengeance = CLASSIC_SPELL_TEXTURES["Seal of Vengeance"],
}

local sealLookup = {
    [spellNames.command] = true,
    [spellNames.martyr] = true,
    [spellNames.justice] = true,
    [spellNames.wisdom] = true,
    [spellNames.light] = true,
    [spellNames.righteousness] = true,
    [spellNames.crusader] = true,
    [spellNames.vengeance] = true,
}

local function copyDefaults(src, dst)
    if type(dst) ~= "table" then dst = {} end
    for k, v in pairs(src) do
        if type(v) == "table" then
            dst[k] = copyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

local function clamp(v, minv, maxv)
    if v < minv then return minv end
    if v > maxv then return maxv end
    return v
end

local function getPlayerAttackSpeed()
    local mainhand = UnitAttackSpeed("player")
    if mainhand and mainhand > 0 then return mainhand end
    return 3.6
end

local function hasSpellInSpellbook(name)
    if not name then return false end
    local i = 1
    while true do
        local spellName = GetSpellBookItemName(i, BOOKTYPE_SPELL)
        if not spellName then break end
        if spellName == name then
            return true
        end
        i = i + 1
    end
    return false
end

local function getSpellTextureByName(name)
    if not name then return nil end
    local i = 1
    while true do
        local spellName = GetSpellBookItemName(i, BOOKTYPE_SPELL)
        if not spellName then break end
        if spellName == name then
            return GetSpellBookItemTexture(i, BOOKTYPE_SPELL) or CLASSIC_SPELL_TEXTURES[name]
        end
        i = i + 1
    end
    return CLASSIC_SPELL_TEXTURES[name]
end

local function scanSpellbook()
    sealTextures.command = getSpellTextureByName(spellNames.command) or sealTextures.command
    sealTextures.martyr = getSpellTextureByName(spellNames.martyr) or sealTextures.martyr
    sealTextures.justice = getSpellTextureByName(spellNames.justice) or sealTextures.justice
    sealTextures.wisdom = getSpellTextureByName(spellNames.wisdom) or sealTextures.wisdom
    sealTextures.light = getSpellTextureByName(spellNames.light) or sealTextures.light
    sealTextures.righteousness = getSpellTextureByName(spellNames.righteousness) or sealTextures.righteousness
    sealTextures.crusader = getSpellTextureByName(spellNames.crusader) or sealTextures.crusader
    sealTextures.vengeance = getSpellTextureByName(spellNames.vengeance) or sealTextures.vengeance

    state.hasCrusaderStrike = hasSpellInSpellbook(spellNames.crusaderStrike)
    state.hasJudgement = hasSpellInSpellbook(spellNames.judgement)
end

local function updateGroupState()
    state.hasShaman = false

    if GetNumRaidMembers and GetNumRaidMembers() > 0 then
        for i = 1, GetNumRaidMembers() do
            local unit = "raid" .. i
            if UnitExists(unit) then
                local _, english = UnitClass(unit)
                if english == "SHAMAN" then
                    state.hasShaman = true
                    return
                end
            end
        end
    elseif GetNumPartyMembers and GetNumPartyMembers() > 0 then
        for i = 1, GetNumPartyMembers() do
            local unit = "party" .. i
            if UnitExists(unit) then
                local _, english = UnitClass(unit)
                if english == "SHAMAN" then
                    state.hasShaman = true
                    return
                end
            end
        end
    end
end

local function setSealIconByName(sealName)
    state.activeSealName = sealName

    if sealName == spellNames.command then
        state.activeSealTexture = sealTextures.command
    elseif sealName == spellNames.martyr then
        state.activeSealTexture = sealTextures.martyr
    elseif sealName == spellNames.justice then
        state.activeSealTexture = sealTextures.justice
    elseif sealName == spellNames.wisdom then
        state.activeSealTexture = sealTextures.wisdom
    elseif sealName == spellNames.light then
        state.activeSealTexture = sealTextures.light
    elseif sealName == spellNames.righteousness then
        state.activeSealTexture = sealTextures.righteousness
    elseif sealName == spellNames.crusader then
        state.activeSealTexture = sealTextures.crusader
    elseif sealName == spellNames.vengeance then
        state.activeSealTexture = sealTextures.vengeance
    else
        state.activeSealTexture = nil
    end
end

local function clearSealIcon()
    state.activeSealName = nil
    state.activeSealTexture = nil
    state.activeSealDuration = 0
    state.activeSealExpiration = 0
end

local function refreshSealFromBuffs()
    local found = false

    for i = 1, 40 do
        local name, icon, count, dispelType, duration, expirationTime = UnitBuff("player", i)
        if not name then break end

        if sealLookup[name] then
            state.activeSealName = name
            state.activeSealTexture = icon or getSpellTextureByName(name) or CLASSIC_SPELL_TEXTURES[name]
            state.activeSealDuration = duration or 0
            state.activeSealExpiration = expirationTime or 0
            found = true
            break
        end
    end

    if not found then
        clearSealIcon()
    end
end

local function isTargetAttackable()
    return UnitExists("target") and not UnitIsDead("target") and UnitCanAttack("player", "target")
end

local function isFacingTarget()
    if state.notFacing and (GetTime() - (state.lastFacingErrorAt or 0)) <= 1.2 then
        return false
    end
    return true
end

local function isInMeleeRange()
    if not isTargetAttackable() then
        return false
    end

    if state.hasCrusaderStrike then
        local csRange = IsSpellInRange(spellNames.crusaderStrike, "target")
        if csRange == 1 then
            return true
        elseif csRange == 0 then
            return false
        end
    end

    if state.hasJudgement then
        local jRange = IsSpellInRange(spellNames.judgement, "target")
        if jRange == 1 then
            return true
        elseif jRange == 0 then
            return false
        end
    end

    local attackRange = IsSpellInRange("Attack", "target")
    if attackRange == 1 then
        return true
    end

    local autoRange = IsSpellInRange("Auto Attack", "target")
    if autoRange == 1 then
        return true
    end

    return false
end

local function shouldShowFrame()
    if not SealTwistAssistantDB.showOnlyWithSeal then return true end
    return state.activeSealName ~= nil
end

local function playReadySound()
    if not SealTwistAssistantDB.sound then return end
    local now = GetTime()
    if now - state.lastSoundAt < 0.30 then return end
    state.lastSoundAt = now
    PlaySound(856)
end

local function triggerTwistBanner()
    state.showTwistBannerUntil = GetTime() + 2.5
    if ui.banner then
        ui.banner:SetAlpha(1)
        ui.banner:Show()
    end
end

local function updateSealIcon()
    if not ui.icon then return end

    refreshSealFromBuffs()

    if state.activeSealTexture then
        ui.icon:SetTexture(state.activeSealTexture)
        ui.icon:SetAlpha(1)
        ui.iconFrame:SetBackdropBorderColor(0.85, 0.66, 0.12, 0.95)
        ui.iconFrame:Show()
    else
        ui.icon:SetTexture(nil)
        ui.icon:SetAlpha(0)
        ui.iconFrame:SetBackdropBorderColor(0.20, 0.20, 0.20, 0.45)
        ui.iconFrame:Show()
    end
end

local function updateSealCooldown()
    if not ui.iconCooldown or not ui.iconTimeText then return end

    if state.activeSealName and state.activeSealDuration and state.activeSealDuration > 0 and state.activeSealExpiration and state.activeSealExpiration > 0 then
        local startTime = state.activeSealExpiration - state.activeSealDuration
        local remaining = state.activeSealExpiration - GetTime()

        if remaining < 0 then remaining = 0 end

        ui.iconCooldown:SetCooldown(startTime, state.activeSealDuration)
        ui.iconCooldown:Show()

        if remaining > 0 then
            if remaining >= 10 then
                ui.iconTimeText:SetText(string.format("%.0f", remaining))
            else
                ui.iconTimeText:SetText(string.format("%.1f", remaining))
            end

            if remaining <= 5 then
                ui.iconTimeText:SetTextColor(1.0, 0.2, 0.2)
            elseif remaining <= 10 then
                ui.iconTimeText:SetTextColor(1.0, 0.82, 0.15)
            else
                ui.iconTimeText:SetTextColor(1.0, 1.0, 1.0)
            end

            ui.iconTimeText:Show()
        else
            ui.iconTimeText:SetText("")
            ui.iconTimeText:Hide()
        end
    else
        ui.iconCooldown:SetCooldown(0, 0)
        ui.iconCooldown:Hide()
        ui.iconTimeText:SetText("")
        ui.iconTimeText:Hide()
    end
end

local function startSwingTimer()
    local now = GetTime()
    state.swingStart = now
    state.swingDuration = getPlayerAttackSpeed()
    state.swingEnd = now + state.swingDuration
    state.inTwistWindow = false
end

local function updateTickMarks()
    if not ui.ticks then return end
    local width = SealTwistAssistantDB.width
    for i = 1, #ui.ticks do
        local tick = ui.ticks[i]
        local pos = width * (i / 8)
        tick:ClearAllPoints()
        tick:SetPoint("LEFT", ui.bar, "LEFT", pos, 0)
    end
end

local function updateTwistZoneMarker()
    local width = SealTwistAssistantDB.width
    local duration = math.max(state.swingDuration, 0.1)
    local zoneWidth = clamp((SealTwistAssistantDB.twistWindow / duration) * width, 8, width)
    ui.twistZone:ClearAllPoints()
    ui.twistZone:SetPoint("RIGHT", ui.bar, "RIGHT", 0, 0)
    ui.twistZone:SetHeight(SealTwistAssistantDB.height)
    ui.twistZone:SetWidth(zoneWidth)
end

local function updateWindfury()
    if not ui.wfFrame or not ui.wfIcon or not ui.wfText then return end

    if not state.hasShaman then
        ui.wfFrame:Hide()
        return
    end

    ui.wfFrame:Show()
    ui.wfIcon:SetTexture(WF_TEXTURE)

    local hasMainHandEnchant, mainHandExpiration = GetWeaponEnchantInfo()

    if hasMainHandEnchant then
        local seconds = 0
        if mainHandExpiration and mainHandExpiration > 0 then
            seconds = math.ceil(mainHandExpiration / 1000)
        end

        ui.wfIcon:SetVertexColor(1, 1, 1, 1)
        ui.wfIcon:SetAlpha(1)
        ui.wfFrame:SetBackdropBorderColor(0.20, 0.70, 1.00, 0.95)
        ui.wfText:SetText(seconds > 0 and tostring(seconds) or "WF")

        if seconds > 0 and seconds <= 30 then
            ui.wfText:SetTextColor(1.0, 0.25, 0.20)
        elseif seconds > 0 and seconds <= 120 then
            ui.wfText:SetTextColor(1.0, 0.82, 0.15)
        else
            ui.wfText:SetTextColor(1.0, 1.0, 1.0)
        end
    else
        local t = GetTime()
        local pulse = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 6))
        ui.wfIcon:SetTexture(WF_TEXTURE)
        ui.wfIcon:SetVertexColor(1.0, 0.15, 0.15, 1.0)
        ui.wfIcon:SetAlpha(pulse)
        ui.wfFrame:SetBackdropBorderColor(1.0, 0.15, 0.15, 0.95)
        ui.wfText:SetText("WF")
        ui.wfText:SetTextColor(1.0, 0.25, 0.20)
    end
end

local function applyPosition()
    local db = SealTwistAssistantDB
    ui.main:ClearAllPoints()
    ui.main:SetPoint(db.point, UIParent, db.point, db.x, db.y)
    ui.main:SetScale(db.scale)
    ui.main:SetAlpha(db.alpha)
    ui.main:SetSize(db.width + db.iconSize * 2 + 34, db.height + 54)

    ui.bar:SetSize(db.width, db.height)
    ui.bar:ClearAllPoints()
    ui.bar:SetPoint("BOTTOMLEFT", ui.main, "BOTTOMLEFT", 0, 0)

    ui.spark:SetHeight(db.height + 8)

    ui.iconFrame:SetSize(db.iconSize, db.iconSize)
    ui.iconFrame:ClearAllPoints()
    ui.iconFrame:SetPoint("LEFT", ui.bar, "RIGHT", 8, 0)

    ui.icon:SetPoint("TOPLEFT", ui.iconFrame, "TOPLEFT", 5, -5)
    ui.icon:SetSize(db.iconSize - 10, db.iconSize - 10)

    ui.iconCooldown:SetAllPoints(ui.icon)

    ui.iconTimeText:ClearAllPoints()
    ui.iconTimeText:SetPoint("BOTTOM", ui.iconFrame, "BOTTOM", 0, 4)

    ui.wfFrame:SetSize(db.iconSize, db.iconSize)
    ui.wfFrame:ClearAllPoints()
    ui.wfFrame:SetPoint("LEFT", ui.iconFrame, "RIGHT", 4, 0)

    ui.wfIcon:SetPoint("TOPLEFT", ui.wfFrame, "TOPLEFT", 5, -5)
    ui.wfIcon:SetSize(db.iconSize - 10, db.iconSize - 10)

    ui.wfText:ClearAllPoints()
    ui.wfText:SetPoint("BOTTOMRIGHT", ui.wfFrame, "BOTTOMRIGHT", -3, 3)

    ui.banner:ClearAllPoints()
    ui.banner:SetPoint("BOTTOM", ui.bar, "TOP", 0, 18)
    ui.banner:SetWidth(db.width)

    updateTickMarks()
    updateTwistZoneMarker()
end

local function getBarColor(remaining)
    if not isTargetAttackable() then return 0.35, 0.35, 0.35 end
    if not isFacingTarget() then return 0.80, 0.15, 0.15 end
    if not isInMeleeRange() then return 0.80, 0.15, 0.15 end
    if state.activeSealName == spellNames.command and remaining <= SealTwistAssistantDB.twistWindow then
        return 0.10, 0.95, 0.20
    end
    if state.activeSealName == spellNames.command and remaining <= SealTwistAssistantDB.preGlowWindow then
        return 0.95, 0.75, 0.15
    end
    if state.activeSealName == spellNames.martyr then
        return 0.20, 0.55, 1.0
    end
    return 0.15, 0.75, 0.15
end

local function getCenterText()
    if not isTargetAttackable() then return "" end
    if not isFacingTarget() then return "" end
    if not isInMeleeRange() then return "OUT OF RANGE" end
    return ""
end

local function updateBar()
    updateGroupState()
    updateSealIcon()
    updateSealCooldown()
    updateWindfury()

    if shouldShowFrame() then
        ui.main:Show()
    else
        ui.main:Hide()
        return
    end

    local now = GetTime()
    local duration = state.swingDuration > 0 and state.swingDuration or getPlayerAttackSpeed()
    local remaining = 0
    local progress = 0

    if state.swingEnd > now and state.swingEnd > state.swingStart then
        remaining = state.swingEnd - now
        progress = clamp((duration - remaining) / duration, 0, 1)
    else
        duration = getPlayerAttackSpeed()
        remaining = duration
        progress = 0
    end

    ui.bar:SetMinMaxValues(0, 1)
    ui.bar:SetValue(progress)
    ui.spark:ClearAllPoints()
    ui.spark:SetPoint("CENTER", ui.bar, "LEFT", ui.bar:GetWidth() * progress, 0)

    local r, g, b = getBarColor(remaining)
    ui.bar:SetStatusBarColor(r, g, b)
    ui.spark:SetVertexColor(r, g, b, 0.9)
    ui.twistZone:SetVertexColor(1.0, 0.90, 0.15, state.activeSealName == spellNames.command and 0.22 or 0.10)
    ui.glow:SetBackdropBorderColor(r, g, b, 0.95)

    local twistNow = state.activeSealName == spellNames.command and isFacingTarget() and isInMeleeRange() and remaining <= SealTwistAssistantDB.twistWindow
    if twistNow and not state.inTwistWindow then
        state.twistArmed = true
        playReadySound()
    end
    if not twistNow and remaining > SealTwistAssistantDB.twistWindow then
        state.twistArmed = false
    end
    state.inTwistWindow = twistNow

    ui.text:SetText(getCenterText())

    if state.showTwistBannerUntil > now then
        local alpha = clamp((state.showTwistBannerUntil - now) / 2.5, 0, 1)
        local pulse = 1 + math.sin(now * 14) * 0.06
        ui.banner:SetAlpha(alpha)
        ui.banner:SetScale(pulse)
        ui.banner:Show()
    else
        ui.banner:Hide()
    end
end

local function createSlider(panel, name, minVal, maxVal, step, label, anchor, x, y, onChanged)
    local slider = CreateFrame("Slider", name, panel, "OptionsSliderTemplate")
    slider:SetWidth(220)
    slider:SetHeight(20)
    slider:SetPoint(anchor, x, y)
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    _G[name .. "Low"]:SetText(tostring(minVal))
    _G[name .. "High"]:SetText(tostring(maxVal))
    _G[name .. "Text"]:SetText(label)
    slider:SetScript("OnValueChanged", onChanged)
    return slider
end

local function createCheckbox(panel, name, label, anchor, x, y, onClick)
    local check = CreateFrame("CheckButton", name, panel, "InterfaceOptionsCheckButtonTemplate")
    check:SetPoint(anchor, x, y)
    _G[name .. "Text"]:SetText(label)
    check:SetScript("OnClick", onClick)
    return check
end

local function updateConfigPanelValues()
    if not ui.panel then return end
    ui.panel.twistSlider:SetValue(SealTwistAssistantDB.twistWindow)
    ui.panel.preGlowSlider:SetValue(SealTwistAssistantDB.preGlowWindow)
    ui.panel.widthSlider:SetValue(SealTwistAssistantDB.width)
    ui.panel.scaleSlider:SetValue(SealTwistAssistantDB.scale)
    ui.panel.alphaSlider:SetValue(SealTwistAssistantDB.alpha)
    ui.panel.soundCheck:SetChecked(SealTwistAssistantDB.sound)
    ui.panel.lockCheck:SetChecked(SealTwistAssistantDB.locked)
    ui.panel.onlySealCheck:SetChecked(SealTwistAssistantDB.showOnlyWithSeal)
end

local function createConfigPanel()
    local panel = CreateFrame("Frame", "SealTwistAssistantOptionsPanel", InterfaceOptionsFramePanelContainer)
    panel.name = "SealTwistAssistant"
    ui.panel = panel

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("SealTwistAssistant")

    local info = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    info:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    info:SetWidth(560)
    info:SetJustifyH("LEFT")
    info:SetText("Swing bar for seal twisting, seal timer, WF reminder, active seal icon, range/facing checks, and success banner.")

    panel.twistSlider = createSlider(panel, "SealTwistAssistantTwistSlider", 0.10, 0.80, 0.01, "Twist window (sec)", "TOPLEFT", 20, -90, function(self, value)
        value = tonumber(string.format("%.2f", value))
        SealTwistAssistantDB.twistWindow = value
        _G[self:GetName() .. "Text"]:SetText("Twist window (sec): " .. value)
        updateTwistZoneMarker()
    end)

    panel.preGlowSlider = createSlider(panel, "SealTwistAssistantPreGlowSlider", 0.20, 1.50, 0.01, "Pre-warning (sec)", "TOPLEFT", 20, -150, function(self, value)
        value = tonumber(string.format("%.2f", value))
        SealTwistAssistantDB.preGlowWindow = value
        _G[self:GetName() .. "Text"]:SetText("Pre-warning (sec): " .. value)
    end)

    panel.widthSlider = createSlider(panel, "SealTwistAssistantWidthSlider", 180, 560, 1, "Bar width", "TOPLEFT", 20, -210, function(self, value)
        SealTwistAssistantDB.width = math.floor(value + 0.5)
        _G[self:GetName() .. "Text"]:SetText("Bar width: " .. SealTwistAssistantDB.width)
        applyPosition()
    end)

    panel.scaleSlider = createSlider(panel, "SealTwistAssistantScaleSlider", 0.7, 1.6, 0.01, "Scale", "TOPLEFT", 20, -270, function(self, value)
        value = tonumber(string.format("%.2f", value))
        SealTwistAssistantDB.scale = value
        _G[self:GetName() .. "Text"]:SetText("Scale: " .. value)
        applyPosition()
    end)

    panel.alphaSlider = createSlider(panel, "SealTwistAssistantAlphaSlider", 0.3, 1.0, 0.01, "Alpha", "TOPLEFT", 20, -330, function(self, value)
        value = tonumber(string.format("%.2f", value))
        SealTwistAssistantDB.alpha = value
        _G[self:GetName() .. "Text"]:SetText("Alpha: " .. value)
        applyPosition()
    end)

    panel.soundCheck = createCheckbox(panel, "SealTwistAssistantSoundCheck", "Play sound when twist window opens", "TOPLEFT", 300, -96, function(self)
        SealTwistAssistantDB.sound = self:GetChecked() and true or false
    end)

    panel.lockCheck = createCheckbox(panel, "SealTwistAssistantLockCheck", "Lock bar", "TOPLEFT", 300, -126, function(self)
        SealTwistAssistantDB.locked = self:GetChecked() and true or false
    end)

    panel.onlySealCheck = createCheckbox(panel, "SealTwistAssistantOnlySealCheck", "Show only with active seal", "TOPLEFT", 300, -156, function(self)
        SealTwistAssistantDB.showOnlyWithSeal = self:GetChecked() and true or false
    end)

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name, panel.name)
        if category then
            category.ID = panel.name
            Settings.RegisterAddOnCategory(category)
            settingsCategory = category
        end
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

local function slashCommand(msg)
    msg = string.lower((msg or ""):match("^%s*(.-)%s*$"))
    if msg == "" then
        if Settings and Settings.OpenToCategory and settingsCategory and settingsCategory.ID then
            Settings.OpenToCategory(settingsCategory.ID)
        elseif InterfaceOptionsFrame_OpenToCategory then
            InterfaceOptionsFrame_OpenToCategory(ui.panel)
            InterfaceOptionsFrame_OpenToCategory(ui.panel)
        end
        print("|cff00ff98SealTwistAssistant|r: /sta lock, /sta unlock, /sta reset")
    elseif msg == "lock" then
        SealTwistAssistantDB.locked = true
    elseif msg == "unlock" then
        SealTwistAssistantDB.locked = false
    elseif msg == "reset" then
        SealTwistAssistantDB = copyDefaults(defaults, {})
        clearSealIcon()
        applyPosition()
        updateConfigPanelValues()
        updateSealIcon()
        updateSealCooldown()
        ui.main:Show()
    end
end

SLASH_SEALTWISTASSISTANT1 = "/sta"
SlashCmdList["SEALTWISTASSISTANT"] = slashCommand

local function createMainUI()
    local f = CreateFrame("Frame", "SealTwistAssistantMainFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate")
    ui.main = f
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    f:SetFrameStrata("MEDIUM")
    f:SetScript("OnDragStart", function(self)
        if not SealTwistAssistantDB.locked then
            self:StartMoving()
        end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, _, x, y = self:GetPoint(1)
        SealTwistAssistantDB.point = point or "CENTER"
        SealTwistAssistantDB.x = x or 0
        SealTwistAssistantDB.y = y or -180
    end)

    local bar = CreateFrame("StatusBar", nil, f)
    ui.bar = bar
    bar:SetStatusBarTexture("Interface\\TARGETINGFRAME\\UI-StatusBar")
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)

    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(bar)
    bg:SetTexture("Interface\\Buttons\\WHITE8x8")
    bg:SetVertexColor(0.06, 0.10, 0.06, 0.82)

    local gloss = bar:CreateTexture(nil, "OVERLAY")
    gloss:SetTexture("Interface\\Buttons\\WHITE8x8")
    gloss:SetPoint("TOPLEFT", bar, "TOPLEFT", 1, -1)
    gloss:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -1, -1)
    gloss:SetHeight(12)
    gloss:SetVertexColor(1, 1, 1, 0.08)

    local twistZone = bar:CreateTexture(nil, "ARTWORK")
    ui.twistZone = twistZone
    twistZone:SetTexture("Interface\\Buttons\\WHITE8x8")

    local text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    ui.text = text
    text:SetPoint("CENTER", bar, "CENTER", 0, 0)
    text:SetShadowOffset(1, -1)
    text:SetShadowColor(0, 0, 0, 1)
    text:SetText("")

    ui.ticks = {}
    for i = 1, 7 do
        local tick = bar:CreateTexture(nil, "BORDER")
        tick:SetTexture("Interface\\Buttons\\WHITE8x8")
        tick:SetSize(1, 16)
        tick:SetVertexColor(1, 1, 1, 0.14)
        ui.ticks[i] = tick
    end

    local spark = bar:CreateTexture(nil, "OVERLAY")
    ui.spark = spark
    spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
    spark:SetBlendMode("ADD")
    spark:SetWidth(24)

    local border = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate")
    ui.glow = border
    border:SetPoint("TOPLEFT", bar, "TOPLEFT", -3, 3)
    border:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 3, -3)
    border:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 2, right = 2, top = 2, bottom = 2 }
    })
    border:SetBackdropBorderColor(0.12, 0.42, 0.12, 0.95)

    local iconFrame = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate")
    ui.iconFrame = iconFrame
    iconFrame:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        bgFile = "Interface\\Buttons\\WHITE8x8",
        insets = { left = 2, right = 2, top = 2, bottom = 2 }
    })
    iconFrame:SetBackdropColor(0.06, 0.06, 0.06, 0.9)

    local icon = iconFrame:CreateTexture(nil, "ARTWORK")
    ui.icon = icon
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local iconCooldown = CreateFrame("Cooldown", nil, iconFrame, "CooldownFrameTemplate")
    ui.iconCooldown = iconCooldown
    iconCooldown:SetReverse(true)
    iconCooldown:SetHideCountdownNumbers(true)
    iconCooldown:Hide()

    local iconTimeText = iconFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.iconTimeText = iconTimeText
    iconTimeText:SetShadowOffset(1, -1)
    iconTimeText:SetShadowColor(0, 0, 0, 1)
    iconTimeText:SetText("")
    iconTimeText:Hide()

    local wfFrame = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate")
    ui.wfFrame = wfFrame
    wfFrame:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        bgFile = "Interface\\Buttons\\WHITE8x8",
        insets = { left = 2, right = 2, top = 2, bottom = 2 }
    })
    wfFrame:SetBackdropColor(0.06, 0.06, 0.06, 0.9)

    local wfIcon = wfFrame:CreateTexture(nil, "ARTWORK")
    ui.wfIcon = wfIcon
    wfIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    wfIcon:SetTexture(WF_TEXTURE)

    local wfText = wfFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.wfText = wfText
    wfText:SetShadowOffset(1, -1)
    wfText:SetShadowColor(0, 0, 0, 1)
    wfText:SetJustifyH("RIGHT")
    wfText:SetText("")

    local banner = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    ui.banner = banner
    banner:SetText("NICE TWIST TONY!")
    banner:SetTextColor(1.0, 0.92, 0.35)
    banner:SetShadowOffset(2, -2)
    banner:SetShadowColor(0.45, 0.0, 0.0, 1)
    banner:Hide()

    f:SetScript("OnUpdate", updateBar)
end

STA:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local name = ...
        if name ~= addonName then return end

        SealTwistAssistantDB = copyDefaults(defaults, SealTwistAssistantDB)
        scanSpellbook()
        createMainUI()
        createConfigPanel()
        applyPosition()
        updateConfigPanelValues()
        updateGroupState()
        updateSealIcon()
        updateSealCooldown()
        ui.main:Show()

    elseif event == "PLAYER_ENTERING_WORLD" then
        state.swingDuration = getPlayerAttackSpeed()
        scanSpellbook()
        updateGroupState()
        updateSealIcon()
        updateSealCooldown()

    elseif event == "SPELLS_CHANGED" then
        scanSpellbook()

    elseif event == "UNIT_AURA" then
        local unit = ...
        if unit == "player" then
            updateSealIcon()
            updateSealCooldown()
        end

    elseif event == "PLAYER_TARGET_CHANGED" then
        state.notFacing = false
        updateSealIcon()

    elseif event == "UNIT_ATTACK_SPEED" then
        local unit = ...
        if unit == "player" then
            state.swingDuration = getPlayerAttackSpeed()
            updateTwistZoneMarker()
        end

    elseif event == "GROUP_ROSTER_UPDATE" or event == "RAID_ROSTER_UPDATE" then
        updateGroupState()

    elseif event == "PLAYER_REGEN_ENABLED" then
        state.twistArmed = false
        state.inTwistWindow = false

    elseif event == "UI_ERROR_MESSAGE" then
        local _, message = ...
        if message == SPELL_FAILED_UNIT_NOT_INFRONT or message == ERR_BADATTACKFACING then
            state.notFacing = true
            state.lastFacingErrorAt = GetTime()
        end

    elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
        local _, subevent, _, sourceGUID, _, _, _, _, _, _, _, _, spellName = CombatLogGetCurrentEventInfo()
        if sourceGUID ~= UnitGUID("player") then return end

        if subevent == "SWING_DAMAGE" or subevent == "SWING_MISSED" then
            startSwingTimer()
            state.notFacing = false

        elseif subevent == "SPELL_CAST_SUCCESS" then
            if spellName == spellNames.command then
                setSealIconByName(spellNames.command)
            elseif spellName == spellNames.martyr then
                if state.twistArmed then
                    triggerTwistBanner()
                    state.twistArmed = false
                end
                setSealIconByName(spellNames.martyr)
            elseif spellName == spellNames.justice then
                setSealIconByName(spellNames.justice)
            elseif spellName == spellNames.wisdom then
                setSealIconByName(spellNames.wisdom)
            elseif spellName == spellNames.light then
                setSealIconByName(spellNames.light)
            elseif spellName == spellNames.righteousness then
                setSealIconByName(spellNames.righteousness)
            elseif spellName == spellNames.crusader then
                setSealIconByName(spellNames.crusader)
            elseif spellName == spellNames.vengeance then
                setSealIconByName(spellNames.vengeance)
            elseif spellName == spellNames.judgement then
                clearSealIcon()
            end

            updateSealIcon()
            updateSealCooldown()
        end
    end
end)

STA:RegisterEvent("ADDON_LOADED")
STA:RegisterEvent("PLAYER_ENTERING_WORLD")
STA:RegisterEvent("SPELLS_CHANGED")
STA:RegisterEvent("UNIT_AURA")
STA:RegisterEvent("PLAYER_TARGET_CHANGED")
STA:RegisterEvent("UNIT_ATTACK_SPEED")
STA:RegisterEvent("GROUP_ROSTER_UPDATE")
STA:RegisterEvent("RAID_ROSTER_UPDATE")
STA:RegisterEvent("PLAYER_REGEN_ENABLED")
STA:RegisterEvent("UI_ERROR_MESSAGE")
STA:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")