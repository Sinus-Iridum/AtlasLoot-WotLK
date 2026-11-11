--[[
AtlasLoot standalone configuration hub
Fork feature for WotLK 3.3.5a.

This frame intentionally lives beside (not instead of) the original Blizzard
Interface Options panels.  It uses only stock 3.3.5a frame APIs and AtlasLoot's
existing settings/data; no external skin addon is required.
]]

local AL = LibStub("AceLocale-3.0"):GetLocale("AtlasLoot")
local WHITE8 = "Interface\\Buttons\\WHITE8X8"
local ARROW = "Interface\\Buttons\\UI-SliderBar-Button-Horizontal"

local CFG = {
    frame = nil,
    pages = {},
    nav = {},
    refreshers = {},
    selectedPage = nil,
    suppress = false,
    wishlistView = "all",
}

local COLORS = {
    bg = {0.035, 0.040, 0.048, 0.98},
    bgSoft = {0.055, 0.062, 0.074, 0.97},
    panel = {0.075, 0.083, 0.096, 0.96},
    panelHover = {0.105, 0.116, 0.132, 0.98},
    border = {0.20, 0.22, 0.25, 1},
    borderSoft = {0.14, 0.15, 0.18, 1},
    accent = {1.00, 0.52, 0.00, 1},
    accentSoft = {0.62, 0.32, 0.00, 1},
    text = {0.92, 0.92, 0.92, 1},
    muted = {0.60, 0.63, 0.68, 1},
    dim = {0.38, 0.40, 0.44, 1},
    green = {0.30, 0.82, 0.46, 1},
    red = {0.90, 0.30, 0.28, 1},
}

local BACKDROP = {
    bgFile = WHITE8,
    edgeFile = WHITE8,
    tile = false,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

local function unpackColor(c)
    return c[1], c[2], c[3], c[4]
end

local function SetBackdrop(frame, bg, border)
    frame:SetBackdrop(BACKDROP)
    frame:SetBackdropColor(unpackColor(bg or COLORS.panel))
    frame:SetBackdropBorderColor(unpackColor(border or COLORS.border))
end

local function SetTextColor(fs, c)
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
end

local function AddGradient(frame, topAlpha, bottomAlpha)
    local tex = frame:CreateTexture(nil, "BORDER")
    tex:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    tex:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
    tex:SetTexture(WHITE8)
    tex:SetGradientAlpha(
        "VERTICAL",
        0.16, 0.18, 0.22, bottomAlpha or 0.10,
        0.04, 0.045, 0.055, topAlpha or 0.80
    )
    return tex
end

local function AddTooltip(frame, title, body)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title or "AtlasLoot", COLORS.accent[1], COLORS.accent[2], COLORS.accent[3])
        if body and body ~= "" then
            GameTooltip:AddLine(body, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function SyncLegacyOptions()
    if AtlasLootOptions_Init then AtlasLootOptions_Init() end
    if AtlasLoot_OptionsOnShow then AtlasLoot_OptionsOnShow() end
end

local function RegisterRefresher(fn)
    table.insert(CFG.refreshers, fn)
end

local function RefreshAll()
    if not AtlasLoot or not AtlasLoot.db then return end
    CFG.suppress = true
    for _, fn in ipairs(CFG.refreshers) do
        pcall(fn)
    end
    CFG.suppress = false
end


local function CreateLabel(parent, text, template, x, y, width, color)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormal")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x or 0, y or 0)
    if width then
        fs:SetWidth(width)
        fs:SetJustifyH("LEFT")
        fs:SetJustifyV("TOP")
    end
    fs:SetText(text or "")
    if color then SetTextColor(fs, color) end
    return fs
end

local function CreateSection(parent, title, subtitle, y, height)
    local section = CreateFrame("Frame", nil, parent)
    section:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, y)
    section:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, y)
    section:SetHeight(height)
    SetBackdrop(section, COLORS.panel, COLORS.borderSoft)
    AddGradient(section, 0.18, 0.02)

    local stripe = section:CreateTexture(nil, "ARTWORK")
    stripe:SetTexture(WHITE8)
    stripe:SetVertexColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3], 0.90)
    stripe:SetPoint("TOPLEFT", section, "TOPLEFT", 0, 0)
    stripe:SetPoint("BOTTOMLEFT", section, "BOTTOMLEFT", 0, 0)
    stripe:SetWidth(3)

    local titleFS = CreateLabel(section, title, "GameFontNormal", 14, -12, 520, COLORS.text)
    titleFS:SetTextColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3])

    if subtitle and subtitle ~= "" then
        local sub = CreateLabel(section, subtitle, "GameFontHighlightSmall", 14, -31, 520, COLORS.muted)
        sub:SetJustifyH("LEFT")
    end

    return section
end

local function CreateActionButton(parent, text, x, y, width, height, onclick, tooltip, danger)
    local b = CreateFrame("Button", nil, parent)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    b:SetWidth(width or 140)
    b:SetHeight(height or 28)
    SetBackdrop(b, COLORS.bgSoft, danger and COLORS.red or COLORS.border)
    AddGradient(b, 0.22, 0.03)

    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.text:SetText(text or "Button")
    SetTextColor(b.text, danger and COLORS.red or COLORS.text)

    b:SetScript("OnEnter", function(self)
        self:SetBackdropColor(unpackColor(COLORS.panelHover))
        self:SetBackdropBorderColor(unpackColor(danger and COLORS.red or COLORS.accentSoft))
        if tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(text, COLORS.accent[1], COLORS.accent[2], COLORS.accent[3])
            GameTooltip:AddLine(tooltip, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpackColor(COLORS.bgSoft))
        self:SetBackdropBorderColor(unpackColor(danger and COLORS.red or COLORS.border))
        GameTooltip:Hide()
    end)
    b:SetScript("OnClick", function()
        if onclick then onclick() end
        RefreshAll()
    end)
    return b
end

local function CreateToggle(parent, label, desc, x, y, width, getter, setter, disabled)
    local row = CreateFrame("Button", nil, parent)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    row:SetWidth(width or 250)
    row:SetHeight(desc and 42 or 28)
    row:RegisterForClicks("LeftButtonUp")

    row.box = CreateFrame("Frame", nil, row)
    row.box:SetWidth(18)
    row.box:SetHeight(18)
    row.box:SetPoint("TOPLEFT", row, "TOPLEFT", 1, -4)
    SetBackdrop(row.box, COLORS.bg, COLORS.border)

    row.fill = row.box:CreateTexture(nil, "ARTWORK")
    row.fill:SetTexture(WHITE8)
    row.fill:SetPoint("TOPLEFT", row.box, "TOPLEFT", 4, -4)
    row.fill:SetPoint("BOTTOMRIGHT", row.box, "BOTTOMRIGHT", -4, 4)
    row.fill:SetVertexColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3], 1)

    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 29, -4)
    row.label:SetWidth((width or 250) - 30)
    row.label:SetJustifyH("LEFT")
    row.label:SetText(label)
    SetTextColor(row.label, COLORS.text)

    if desc then
        row.desc = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.desc:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -2)
        row.desc:SetWidth((width or 250) - 30)
        row.desc:SetJustifyH("LEFT")
        row.desc:SetText(desc)
        SetTextColor(row.desc, COLORS.muted)
    end

    local function IsDisabled()
        return disabled and disabled() or false
    end

    local function Update()
        local off = IsDisabled()
        local val = getter and getter() and true or false
        if val then row.fill:Show() else row.fill:Hide() end
        row:SetAlpha(off and 0.38 or 1)
        row.box:SetBackdropBorderColor(unpackColor(val and COLORS.accentSoft or COLORS.border))
    end
    RegisterRefresher(Update)

    row:SetScript("OnClick", function()
        if IsDisabled() then return end
        local current = getter and getter() and true or false
        if setter then setter(not current) end
        Update()
        SyncLegacyOptions()
    end)
    row:SetScript("OnEnter", function(self)
        if IsDisabled() then return end
        self.label:SetTextColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3])
        if desc then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(label, COLORS.accent[1], COLORS.accent[2], COLORS.accent[3])
            GameTooltip:AddLine(desc, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(self)
        SetTextColor(self.label, COLORS.text)
        GameTooltip:Hide()
    end)
    Update()
    return row
end

local function CreateSegmented(parent, label, x, y, width, choices, getter, setter)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    holder:SetWidth(width or 300)
    holder:SetHeight(54)

    holder.label = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    holder.label:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    holder.label:SetText(label)
    SetTextColor(holder.label, COLORS.muted)

    holder.buttons = {}
    local gap = 4
    local bw = ((width or 300) - ((#choices - 1) * gap)) / #choices
    for i, choice in ipairs(choices) do
        local b = CreateFrame("Button", nil, holder)
        b:SetPoint("TOPLEFT", holder, "TOPLEFT", (i - 1) * (bw + gap), -19)
        b:SetWidth(bw)
        b:SetHeight(28)
        SetBackdrop(b, COLORS.bgSoft, COLORS.border)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b.text:SetPoint("CENTER")
        b.text:SetText(choice.text)
        SetTextColor(b.text, COLORS.text)
        b.choice = choice
        b:SetScript("OnClick", function(self)
            if self.choice.disabled and self.choice.disabled() then return end
            if setter then setter(self.choice.value) end
            RefreshAll()
            SyncLegacyOptions()
        end)
        holder.buttons[i] = b
    end

    local function Update()
        local current = getter and getter()
        for _, b in ipairs(holder.buttons) do
            local selected = current == b.choice.value
            local unavailable = b.choice.disabled and b.choice.disabled()
            b:SetBackdropColor(unpackColor(selected and COLORS.panelHover or COLORS.bgSoft))
            b:SetBackdropBorderColor(unpackColor(selected and COLORS.accent or COLORS.border))
            if unavailable then
                b.text:SetTextColor(unpackColor(COLORS.dim))
                b:SetAlpha(0.45)
            else
                b.text:SetTextColor(unpackColor(selected and COLORS.accent or COLORS.text))
                b:SetAlpha(1)
            end
        end
    end
    RegisterRefresher(Update)
    Update()
    return holder
end

local function CreateSlider(parent, label, x, y, width, minVal, maxVal, step, getter, setter, formatter)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    holder:SetWidth(width or 320)
    holder:SetHeight(58)

    holder.label = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    holder.label:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    holder.label:SetText(label)
    SetTextColor(holder.label, COLORS.muted)

    holder.value = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    holder.value:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)
    SetTextColor(holder.value, COLORS.accent)

    local slider = CreateFrame("Slider", nil, holder)
    slider:SetOrientation("HORIZONTAL")
    slider:SetPoint("TOPLEFT", holder, "TOPLEFT", 2, -30)
    slider:SetWidth((width or 320) - 4)
    slider:SetHeight(14)
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)

    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetTexture(WHITE8)
    track:SetVertexColor(0.16, 0.17, 0.20, 1)
    track:SetPoint("LEFT", slider, "LEFT", 0, 0)
    track:SetPoint("RIGHT", slider, "RIGHT", 0, 0)
    track:SetHeight(4)

    slider:SetThumbTexture(ARROW)
    local thumb = slider:GetThumbTexture()
    if thumb then
        thumb:SetWidth(18)
        thumb:SetHeight(18)
        thumb:SetVertexColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3], 1)
    end

    slider:SetScript("OnValueChanged", function(self, value)
        holder.value:SetText(formatter and formatter(value) or string.format("%.2f", value))
        if not CFG.suppress and setter then setter(value) end
    end)

    local function Update()
        local value = getter and getter() or minVal
        slider:SetValue(value)
        holder.value:SetText(formatter and formatter(value) or string.format("%.2f", value))
    end
    RegisterRefresher(Update)
    Update()
    return holder
end

local function CreateStatusRow(parent, label, x, y, width, statusFn)
    local row = CreateFrame("Frame", nil, parent)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    row:SetWidth(width or 500)
    row:SetHeight(30)

    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.label:SetText(label)
    SetTextColor(row.label, COLORS.text)

    row.status = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.status:SetPoint("RIGHT", row, "RIGHT", 0, 0)

    local function Update()
        local text, ok = statusFn()
        row.status:SetText(text or "")
        SetTextColor(row.status, ok and COLORS.green or COLORS.muted)
    end
    RegisterRefresher(Update)
    Update()
    return row
end

local function OpenLegacy(category)
    if AtlasLootLegacyOptions_Toggle then
        AtlasLootLegacyOptions_Toggle(category)
    elseif InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(category or AL["AtlasLoot"])
    end
end

local function EnsureWishlistOptions()
    if AtlasLoot_WishlistGetStandaloneOptions then
        return AtlasLoot_WishlistGetStandaloneOptions()
    end
    return nil
end

local function BuildGeneral(page)
    local y = -4
    local sec = CreateSection(page, "General", "Core browsing, tooltip and display behavior.", y, 190)

    CreateToggle(sec, "Safe chat links", "Prefer server-safe item links when linking AtlasLoot items.", 16, -52, 260,
        function() return AtlasLoot.db.profile.SafeLinks end,
        function(v) AtlasLoot.db.profile.SafeLinks = v; AtlasLoot.db.profile.AllLinks = not v end)

    CreateToggle(sec, "Comparison tooltips", "Show equipped-item comparison tooltips where supported.", 290, -52, 260,
        function() return AtlasLoot.db.profile.EquipCompare end,
        function(v)
            AtlasLoot.db.profile.EquipCompare = v
            if v and EquipCompare_RegisterTooltip then EquipCompare_RegisterTooltip(AtlasLootTooltip) end
            if not v and EquipCompare_UnregisterTooltip then EquipCompare_UnregisterTooltip(AtlasLootTooltip) end
        end)

    CreateToggle(sec, "Show item IDs", "Keep item IDs visible in AtlasLoot item tooltips.", 16, -104, 260,
        function() return AtlasLoot.db.profile.ItemIDs end,
        function(v) AtlasLoot.db.profile.ItemIDs = v end)

    CreateToggle(sec, "Opaque loot tables", "Use a fully opaque background behind loot tables.", 290, -104, 260,
        function() return AtlasLoot.db.profile.Opaque end,
        function(v)
            AtlasLoot.db.profile.Opaque = v
            if AtlasLootItemsFrame_Back then
                AtlasLootItemsFrame_Back:SetTexture(0, 0, 0, v and 1 or 0.65)
            end
        end)

    y = y - 204
    sec = CreateSection(page, "Tooltip source", "Choose which tooltip provider AtlasLoot should prefer.", y, 132)
    CreateSegmented(sec, "Provider", 16, -50, 534, {
        { text = "Default", value = "default" },
        { text = "LootLink", value = "lootlink", disabled = function() return not LootLink_SetTooltip end },
        { text = "ItemSync", value = "itemsync", disabled = function() return not ItemSync end },
    }, function()
        if AtlasLoot.db.profile.LootlinkTT then return "lootlink" end
        if AtlasLoot.db.profile.ItemSyncTT then return "itemsync" end
        return "default"
    end, function(v)
        AtlasLoot.db.profile.DefaultTT = v == "default"
        AtlasLoot.db.profile.LootlinkTT = v == "lootlink"
        AtlasLoot.db.profile.ItemSyncTT = v == "itemsync"
    end)

    y = y - 146
    sec = CreateSection(page, "Browser", "Standalone loot browser behavior and appearance.", y, 270)
    CreateToggle(sec, "Load all loot modules at startup", "Load all AtlasLoot data modules when you log in.", 16, -52, 260,
        function() return AtlasLoot.db.profile.LoadAllLoDStartup end,
        function(v) AtlasLoot.db.profile.LoadAllLoDStartup = v end)

    CreateToggle(sec, "Suppress item query text", "Reduce chat text generated while AtlasLoot queries uncached items.", 290, -52, 260,
        function() return AtlasLoot.db.profile.ItemSpam end,
        function(v) AtlasLoot.db.profile.ItemSpam = v end)

    CreateToggle(sec, "Hide AtlasLoot panel in Atlas", "Hide the AtlasLoot panel when the Atlas map window is open.", 16, -104, 260,
        function() return AtlasLoot.db.profile.HidePanel end,
        function(v)
            AtlasLoot.db.profile.HidePanel = v
            if AtlasFrame and AtlasFrame:IsVisible() and AtlasLootPanel then
                if v then AtlasLootPanel:Hide() else AtlasLootPanel:Show() end
            end
        end)

    CreateSegmented(sec, "Loot browser style", 16, -160, 254, {
        { text = "New", value = 1 },
        { text = "Classic", value = 2 },
    }, function() return AtlasLoot.db.profile.LootBrowserStyle or 1 end,
    function(v)
        AtlasLoot.db.profile.LootBrowserStyle = v
        if AtlasLoot_SetNewStyle then AtlasLoot_SetNewStyle(v == 1 and "new" or "old") end
    end)

    CreateSegmented(sec, "Crafted items", 290, -160, 260, {
        { text = "Spells", value = 1 },
        { text = "Items", value = 2 },
    }, function() return AtlasLoot.db.profile.CraftingLink or 1 end,
    function(v)
        AtlasLoot.db.profile.CraftingLink = v
        if AtlasLootItemsFrame and AtlasLootItemsFrame:IsVisible() and AtlasLootItemsFrame.refresh then
            AtlasLoot_ShowItemsFrame(AtlasLootItemsFrame.refresh[1], AtlasLootItemsFrame.refresh[2], AtlasLootItemsFrame.refresh[3], AtlasLootItemsFrame.refresh[4])
        end
    end)

    CreateSlider(sec, "Loot browser scale", 16, -222, 534, 0.25, 1.50, 0.01,
        function() return AtlasLoot.db.profile.LootBrowserScale or 1 end,
        function(v)
            AtlasLoot.db.profile.LootBrowserScale = v
            if AtlasLoot_UpdateLootBrowserScale then AtlasLoot_UpdateLootBrowserScale() end
        end,
        function(v) return string.format("%.2f", v) end)

    page:SetHeight(800)
end

local function CreateWishlistMiniButton(parent, text, width, tooltip, onclick, danger)
    local b = CreateFrame("Button", nil, parent)
    b:SetWidth(width or 34)
    b:SetHeight(24)
    SetBackdrop(b, COLORS.bg, danger and COLORS.red or COLORS.borderSoft)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.text:SetText(text or "")
    SetTextColor(b.text, danger and COLORS.red or COLORS.muted)
    b:SetScript("OnEnter", function(self)
        if not self:IsEnabled() then return end
        self:SetBackdropColor(unpackColor(COLORS.panelHover))
        self:SetBackdropBorderColor(unpackColor(danger and COLORS.red or COLORS.accentSoft))
        SetTextColor(self.text, danger and COLORS.red or COLORS.text)
        if tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(tooltip, COLORS.accent[1], COLORS.accent[2], COLORS.accent[3])
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        if self.selectedStyle then
            self:SetBackdropColor(unpackColor(COLORS.panelHover))
            self:SetBackdropBorderColor(unpackColor(COLORS.accent))
            SetTextColor(self.text, COLORS.accent)
        else
            self:SetBackdropColor(unpackColor(COLORS.bg))
            self:SetBackdropBorderColor(unpackColor(danger and COLORS.red or COLORS.borderSoft))
            SetTextColor(self.text, danger and COLORS.red or COLORS.muted)
        end
        GameTooltip:Hide()
    end)
    b:SetScript("OnClick", function(self)
        if self.entry and onclick then onclick(self.entry) end
    end)
    return b
end

local function CreateWishlistLibraryRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetWidth(500)
    row:SetHeight(48)
    SetBackdrop(row, COLORS.bgSoft, COLORS.borderSoft)

    row.accent = row:CreateTexture(nil, "ARTWORK")
    row.accent:SetTexture(WHITE8)
    row.accent:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.accent:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    row.accent:SetWidth(2)
    row.accent:SetVertexColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3], 0.72)

    row.iconFrame = CreateFrame("Frame", nil, row)
    row.iconFrame:SetWidth(34)
    row.iconFrame:SetHeight(34)
    row.iconFrame:SetPoint("LEFT", row, "LEFT", 9, 0)
    SetBackdrop(row.iconFrame, COLORS.bg, COLORS.border)

    row.icon = row.iconFrame:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("TOPLEFT", row.iconFrame, "TOPLEFT", 2, -2)
    row.icon:SetPoint("BOTTOMRIGHT", row.iconFrame, "BOTTOMRIGHT", -2, 2)
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 52, -8)
    row.name:SetWidth(164)
    row.name:SetJustifyH("LEFT")
    row.name:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])

    row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.meta:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
    row.meta:SetWidth(164)
    row.meta:SetJustifyH("LEFT")
    SetTextColor(row.meta, COLORS.muted)

    row.default = CreateWishlistMiniButton(row, "DEF", 34, "Toggle this list as your default wishlist.", function(entry)
        if AtlasLoot_WishlistStandaloneSetDefault then
            AtlasLoot_WishlistStandaloneSetDefault(entry.owner, entry.key)
        end
    end)
    row.default:SetPoint("LEFT", row, "LEFT", 222, 0)

    row.open = CreateWishlistMiniButton(row, "Open", 44, "Open this wishlist in the dedicated full-size Wishlist panel.", function(entry)
        if AtlasLoot_StandaloneWishlist_Show then
            AtlasLoot_StandaloneWishlist_Show(entry.owner, entry.key, entry.shared)
        elseif AtlasLoot_WishlistStandaloneOpen then
            AtlasLoot_WishlistStandaloneOpen(entry.owner, entry.key, entry.shared)
        end
    end)
    row.open:SetPoint("LEFT", row.default, "RIGHT", 5, 0)

    row.up = CreateWishlistMiniButton(row, "^", 26, "Move this wishlist up.", function(entry)
        if AtlasLoot_WishlistStandaloneMove then AtlasLoot_WishlistStandaloneMove(entry.owner, entry.key, entry.shared, -1) end
    end)
    row.up:SetPoint("LEFT", row.open, "RIGHT", 5, 0)

    row.down = CreateWishlistMiniButton(row, "v", 26, "Move this wishlist down.", function(entry)
        if AtlasLoot_WishlistStandaloneMove then AtlasLoot_WishlistStandaloneMove(entry.owner, entry.key, entry.shared, 1) end
    end)
    row.down:SetPoint("LEFT", row.up, "RIGHT", 4, 0)

    row.edit = CreateWishlistMiniButton(row, "Edit", 42, "Rename this wishlist or change its icon.", function(entry)
        if AtlasLoot_WishlistStandaloneEdit then AtlasLoot_WishlistStandaloneEdit(entry.owner, entry.key, entry.shared) end
    end)
    row.edit:SetPoint("LEFT", row.down, "RIGHT", 5, 0)

    row.send = CreateWishlistMiniButton(row, "Send", 44, "Send this wishlist to another player.", function(entry)
        if AtlasLoot_WishlistStandaloneShare then AtlasLoot_WishlistStandaloneShare(entry.owner, entry.key) end
    end)
    row.send:SetPoint("LEFT", row.edit, "RIGHT", 5, 0)

    row.delete = CreateWishlistMiniButton(row, "X", 26, "Delete this wishlist.", function(entry)
        if AtlasLoot_WishlistStandaloneDelete then AtlasLoot_WishlistStandaloneDelete(entry.owner, entry.key, entry.shared) end
    end, true)
    row.delete:SetPoint("LEFT", row.send, "RIGHT", 5, 0)

    function row:SetEntry(entry)
        self.entry = entry
        self.icon:SetTexture(entry.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        self.name:SetText(entry.name or "Wishlist")
        local source = entry.shared and ("Shared by "..tostring(entry.ownerLabel or entry.owner or "?")) or tostring(entry.ownerLabel or entry.owner or "?")
        self.meta:SetText(source.."  -  "..tostring(entry.items or 0).." items")

        self.default.entry = entry
        self.open.entry = entry
        self.up.entry = entry
        self.down.entry = entry
        self.edit.entry = entry
        self.send.entry = entry
        self.delete.entry = entry

        if entry.shared then
            self.default:Disable()
            self.default:SetAlpha(0.28)
            self.send:Hide()
            self.delete:ClearAllPoints()
            self.delete:SetPoint("LEFT", self.edit, "RIGHT", 54, 0)
        else
            self.default:Enable()
            self.default:SetAlpha(1)
            self.send:Show()
            self.delete:ClearAllPoints()
            self.delete:SetPoint("LEFT", self.send, "RIGHT", 5, 0)
        end

        self.default.selectedStyle = entry.isDefault and true or false
        if entry.isDefault then
            self.default:SetBackdropColor(unpackColor(COLORS.panelHover))
            self.default:SetBackdropBorderColor(unpackColor(COLORS.accent))
            self.default.text:SetTextColor(unpackColor(COLORS.accent))
        else
            self.default:SetBackdropColor(unpackColor(COLORS.bg))
            self.default:SetBackdropBorderColor(unpackColor(COLORS.borderSoft))
            SetTextColor(self.default.text, COLORS.muted)
        end
        self:Show()
    end

    return row
end

local function BuildWishlist(page)
    local y = -4
    local sec = CreateSection(page, "Wishlist Library", "Quick management here; use the dedicated panel for a full-size Wishlist workspace.", y, 432)

    CreateActionButton(sec, "Open Wishlist Panel", 16, -50, 164, 28, function()
        if AtlasLoot_StandaloneWishlist_Show then AtlasLoot_StandaloneWishlist_Show() end
    end, "Open the large dedicated Wishlist workspace with list switching and item controls.")
    CreateActionButton(sec, "Add Wishlist", 190, -50, 108, 28, function()
        if AtlasLoot_WishlistOpenAddFrame then AtlasLoot_WishlistOpenAddFrame() end
    end, "Create a new wishlist for the current character.")
    CreateActionButton(sec, "Transfer", 308, -50, 94, 28, function()
        if AtlasLoot_WishlistOpenTransferFrame then AtlasLoot_WishlistOpenTransferFrame() end
    end, "Copy wishlist folders or items between saved characters.")
    CreateActionButton(sec, "Legacy", 412, -50, 100, 28, function()
        CFG.frame:Hide()
        OpenLegacy(AL["Wishlist"])
    end, "Open the original Wishlist options page.")

    local summary = CreateLabel(sec, "", "GameFontHighlightSmall", 382, -90, 168, COLORS.muted)
    summary:SetJustifyH("RIGHT")

    local view = CreateSegmented(sec, "Library view", 16, -116, 534, {
        { text = "Current character", value = "current" },
        { text = "All own lists", value = "all" },
        { text = "Shared lists", value = "shared" },
    }, function() return CFG.wishlistView or "all" end, function(v)
        CFG.wishlistView = v
        if AtlasLoot.db and AtlasLoot.db.profile then
            AtlasLoot.db.profile.StandaloneConfig = AtlasLoot.db.profile.StandaloneConfig or {}
            AtlasLoot.db.profile.StandaloneConfig.wishlistView = v
        end
    end)

    local listFrame = CreateFrame("Frame", nil, sec)
    listFrame:SetPoint("TOPLEFT", sec, "TOPLEFT", 16, -177)
    listFrame:SetWidth(534)
    listFrame:SetHeight(232)
    SetBackdrop(listFrame, COLORS.bg, COLORS.borderSoft)

    local scroll = CreateFrame("ScrollFrame", "AtlasLootStandaloneWishlistScrollFrame", listFrame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", listFrame, "TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", listFrame, "BOTTOMRIGHT", -28, 6)

    local child = CreateFrame("Frame", nil, scroll)
    child:SetWidth(500)
    child:SetHeight(220)
    scroll:SetScrollChild(child)

    local empty = child:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    empty:SetPoint("TOP", child, "TOP", 0, -82)
    empty:SetWidth(470)
    empty:SetJustifyH("CENTER")
    empty:SetText("No wishlists in this view.\nUse Add Wishlist above or switch the library view.")
    SetTextColor(empty, COLORS.dim)

    local rows = {}
    local function UpdateLibrary()
        local entries = {}
        if AtlasLoot_WishlistGetStandaloneLibrary then
            entries = AtlasLoot_WishlistGetStandaloneLibrary(CFG.wishlistView or "all") or {}
        end
        for i, entry in ipairs(entries) do
            local row = rows[i]
            if not row then
                row = CreateWishlistLibraryRow(child)
                rows[i] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -((i - 1) * 52))
            row:SetEntry(entry)
        end
        for i = #entries + 1, #rows do rows[i]:Hide() end
        child:SetHeight(math.max(220, (#entries * 52) + 2))
        if #entries == 0 then empty:Show() else empty:Hide() end

        if AtlasLoot_WishlistGetStandaloneSummary then
            local ownLists, ownChars, sharedLists = AtlasLoot_WishlistGetStandaloneSummary()
            summary:SetText(string.format("%d own / %d chars\n%d shared", ownLists or 0, ownChars or 0, sharedLists or 0))
        else
            summary:SetText("Wishlist data unavailable")
        end
    end
    RegisterRefresher(UpdateLibrary)
    UpdateLibrary()

    y = y - 448
    sec = CreateSection(page, "Wishlist Behavior", "Current-character wishlist display and sharing preferences.", y, 202)

    CreateToggle(sec, "Mark items in loot tables", "Show wishlist markers beside matching AtlasLoot items.", 16, -52, 260,
        function() local o = EnsureWishlistOptions(); return o and o.Mark end,
        function(v) local o = EnsureWishlistOptions(); if o then o.Mark = v end end)

    CreateToggle(sec, "Enable wishlist sharing", "Allow sending and receiving AtlasLoot wishlist data.", 290, -52, 260,
        function() local o = EnsureWishlistOptions(); return o and o.AllowShareWishlist end,
        function(v) local o = EnsureWishlistOptions(); if o then o.AllowShareWishlist = v end end)

    CreateToggle(sec, "Auto reject while in combat", "Reject incoming wishlist share requests while you are in combat.", 290, -104, 260,
        function() local o = EnsureWishlistOptions(); return o and o.AllowShareWishlistInCombat end,
        function(v) local o = EnsureWishlistOptions(); if o then o.AllowShareWishlistInCombat = v end end,
        function() local o = EnsureWishlistOptions(); return not (o and o.AllowShareWishlist) end)

    CreateToggle(sec, "Always use default wishlist", "Prefer the selected default wishlist when adding items.", 16, -104, 260,
        function() local o = EnsureWishlistOptions(); return o and o.UseDefaultWishlist end,
        function(v) local o = EnsureWishlistOptions(); if o then o.UseDefaultWishlist = v end end)

    CreateToggle(sec, "Wishlist notes on item tooltips", "Show which character/list contains an item on normal item tooltips.", 16, -156, 534,
        function() local o = EnsureWishlistOptions(); return o and o.TooltipWishlistNotes end,
        function(v) local o = EnsureWishlistOptions(); if o then o.TooltipWishlistNotes = v end end)

    y = y - 216
    sec = CreateSection(page, "Loot-table marker scope", "Choose which wishlist collections are used for table markers.", y, 124)
    CreateSegmented(sec, "Marker source", 16, -49, 534, {
        { text = "Own wishlists", value = "own", disabled = function() local o = EnsureWishlistOptions(); return not (o and o.Mark) end },
        { text = "All known wishlists", value = "all", disabled = function() local o = EnsureWishlistOptions(); return not (o and o.Mark) end },
    }, function()
        local o = EnsureWishlistOptions()
        return o and o.markInTable or "own"
    end, function(v)
        local o = EnsureWishlistOptions()
        if o then o.markInTable = v end
    end)

    page:SetHeight(808)
end

local function BuildFilters(page)
    local y = -4
    local sec = CreateSection(page, "Loot filters", "Control which armor, weapon and accessory types remain visible when filtering is enabled.", y, 150)

    CreateToggle(sec, "Enable loot filtering", "Apply the configured equipment filters to the currently displayed loot table.", 16, -52, 260,
        function() return ATLASLOOT_FILTER_ENABLE end,
        function(v)
            if ATLASLOOT_FILTER_ENABLE == v then return end
            if AtlasLootItemsFrame and AtlasLootItemsFrame:IsVisible() and AtlasLootItemsFrame.refreshOri then
                AtlasLoot_FilterEnableButton()
            else
                ATLASLOOT_FILTER_ENABLE = v
            end
        end)

    CreateActionButton(sec, "Select All Loot", 290, -52, 122, 30, function()
        if AtlasLoot_FilterStandaloneSelectAll then AtlasLoot_FilterStandaloneSelectAll() end
    end, "Enable every filter entry.")

    local className = UnitClass("player") or "Class"
    CreateActionButton(sec, "Apply: "..className, 422, -52, 128, 30, function()
        if AtlasLoot_FilterStandaloneApplyClass then AtlasLoot_FilterStandaloneApplyClass() end
    end, "Apply AtlasLoot's class-appropriate equipment filter preset.")

    y = y - 164
    local sort, filterTable, names, _, babble
    if AtlasLoot_FilterGetStandaloneData then
        sort, filterTable, names, _, babble = AtlasLoot_FilterGetStandaloneData()
    end
    if not sort or not filterTable then
        sec = CreateSection(page, "Filter data unavailable", "The legacy filter definitions have not initialized yet.", y, 90)
        page:SetHeight(280)
        return
    end

    for _, category in ipairs(sort) do
        local entries = filterTable[category] or {}
        local rows = math.ceil(#entries / 2)
        local height = 52 + (rows * 35)
        sec = CreateSection(page, names[category] or category, nil, y, height)
        for idx, key in ipairs(entries) do
            local catKey = category
            local itemKey = key
            local column = (idx - 1) % 2
            local row = math.floor((idx - 1) / 2)
            local x = column == 0 and 16 or 290
            local label = babble and babble[itemKey] or itemKey
            if itemKey == "Sigils" then label = AL["Sigil"] or itemKey end
            CreateToggle(sec, label or itemKey, nil, x, -42 - (row * 35), 260,
                function()
                    return AtlasLootFilterDB[catKey] and AtlasLootFilterDB[catKey][itemKey]
                end,
                function(v)
                    if not AtlasLootFilterDB[catKey] then AtlasLootFilterDB[catKey] = {} end
                    AtlasLootFilterDB[catKey][itemKey] = v
                    if ATLASLOOT_FILTER_ENABLE and AtlasLootItemsFrame and AtlasLootItemsFrame:IsVisible() then
                        AtlasLoot_HideNoUsableItems()
                    end
                end)
        end
        y = y - height - 14
    end
    page:SetHeight(math.max(560, -y + 20))
end

local MODULES = {
    { "AtlasLoot_WrathoftheLichKing", "Wrath of the Lich King" },
    { "AtlasLoot_BurningCrusade", "The Burning Crusade" },
    { "AtlasLoot_OriginalWoW", "Classic / Original WoW" },
    { "AtlasLoot_Crafting", "Crafting" },
    { "AtlasLoot_WorldEvents", "World Events" },
}

local function BuildModules(page)
    local y = -4
    local sec = CreateSection(page, "Data modules", "AtlasLoot keeps its large loot databases load-on-demand.  This page shows their current state.", y, 266)
    local rowY = -50
    for _, info in ipairs(MODULES) do
        local addon, label = info[1], info[2]
        CreateStatusRow(sec, label, 16, rowY, 534, function()
            local loaded = IsAddOnLoaded(addon)
            local name = GetAddOnInfo(addon)
            if loaded then return "LOADED", true end
            if name then return "AVAILABLE", false end
            return "MISSING", false
        end)
        rowY = rowY - 36
    end

    y = y - 280
    sec = CreateSection(page, "Module loading", "Choose whether modules load automatically or only when AtlasLoot needs them.", y, 142)
    CreateToggle(sec, "Load all modules at startup", "Useful if you search across all expansions frequently; otherwise load-on-demand saves memory.", 16, -52, 534,
        function() return AtlasLoot.db.profile.LoadAllLoDStartup end,
        function(v) AtlasLoot.db.profile.LoadAllLoDStartup = v end)
    CreateActionButton(sec, "Load All Now", 16, -100, 160, 30, function()
        if AtlasLoot_LoadAllModules then AtlasLoot_LoadAllModules() end
    end, "Load every installed AtlasLoot data module for this session.")

    page:SetHeight(470)
end

local function BuildMaintenance(page)
    local y = -4
    local sec = CreateSection(page, "Quick actions", "Useful maintenance and navigation shortcuts.", y, 144)
    CreateActionButton(sec, "Open Loot Browser", 16, -52, 166, 30, function()
        CFG.frame:Hide()
        if AtlasLootDefaultFrame then AtlasLootDefaultFrame:Show() end
    end, "Open AtlasLoot's standalone loot browser.")
    CreateActionButton(sec, "Legacy Interface Options", 192, -52, 190, 30, function()
        CFG.frame:Hide()
        OpenLegacy(AL["AtlasLoot"])
    end, "Open the original AtlasLoot page in Blizzard Interface Options.")
    CreateActionButton(sec, "Reset Config Position", 392, -52, 158, 30, function()
        if AtlasLoot.db and AtlasLoot.db.profile then
            AtlasLoot.db.profile.StandaloneConfig = AtlasLoot.db.profile.StandaloneConfig or {}
            local s = AtlasLoot.db.profile.StandaloneConfig
            s.point, s.relativePoint, s.x, s.y = "CENTER", "CENTER", 0, 0
        end
        CFG.frame:ClearAllPoints()
        CFG.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end, "Move this configuration window back to the center of the screen.")

    y = y - 158
    sec = CreateSection(page, "Resets", "These are the same reset operations exposed by the original AtlasLoot options panel.", y, 154)
    CreateActionButton(sec, "Reset Frames", 16, -56, 160, 32, function() AtlasLoot_Reset("frames") end,
        "Reset AtlasLoot frame positions and browser scale.", true)
    CreateActionButton(sec, "Reset Wishlist", 186, -56, 170, 32, function() AtlasLoot_Reset("wishlist") end,
        "Reset wishlist data. This is destructive.", true)
    CreateActionButton(sec, "Reset QuickLooks", 366, -56, 184, 32, function() AtlasLoot_Reset("quicklooks") end,
        "Clear saved QuickLook shortcuts.", true)

    y = y - 168
    sec = CreateSection(page, "Compatibility", "The original Blizzard Interface Options pages remain registered and usable.", y, 132)
    local note = CreateLabel(sec,
        "This standalone window does not replace or unregister AtlasLoot's original options, Wishlist, Filter, Help, or About panels. You can keep using either interface.",
        "GameFontHighlightSmall", 16, -50, 534, COLORS.muted)
    note:SetJustifyH("LEFT")

    page:SetHeight(500)
end

local function BuildAbout(page)
    local y = -4
    local sec = CreateSection(page, "AtlasLoot", "Standalone configuration hub and wishlist manager for the WotLK 3.3.5a fork.", y, 220)

    local original = GetAddOnMetadata("AtlasLoot", "Version") or "v5.11.04"
    local fork = GetAddOnMetadata("AtlasLoot", "X-Fork-Version") or "1.04.001"
    local author = GetAddOnMetadata("AtlasLoot", "Author") or "Hegarol"
    local maintainer = GetAddOnMetadata("AtlasLoot", "X-Maintainer") or "Sinus_Iridum"

    local lines = {
        { "Original version", original },
        { "Fork version", fork },
        { "Original author", author },
        { "Fork maintainer", maintainer },
        { "Client", "Wrath of the Lich King 3.3.5a" },
    }
    local rowY = -52
    for _, pair in ipairs(lines) do
        local left = CreateLabel(sec, pair[1], "GameFontHighlightSmall", 16, rowY, 190, COLORS.muted)
        left:SetJustifyH("LEFT")
        local right = CreateLabel(sec, pair[2], "GameFontNormal", 220, rowY, 330, COLORS.text)
        right:SetJustifyH("LEFT")
        rowY = rowY - 29
    end

    y = y - 234
    sec = CreateSection(page, "Design", "A lightweight, self-contained visual layer built with stock 3.3.5a UI primitives.", y, 186)
    local body = CreateLabel(sec,
        "The layout uses a dark framed shell, accent borders, compact navigation, grouped cards and subtle gradients. It deliberately avoids importing the heavy feature systems of the reference addons; only their UI organization and visual treatment informed this configuration window.",
        "GameFontHighlightSmall", 16, -52, 534, COLORS.muted)
    body:SetJustifyH("LEFT")
    body:SetHeight(90)

    page:SetHeight(470)
end

local PAGE_DEFS = {
    { key = "general", label = "General", subtitle = "Core behavior", builder = BuildGeneral },
    { key = "wishlist", label = "Wishlist", subtitle = "Lists and sharing", builder = BuildWishlist },
    { key = "filters", label = "Filters", subtitle = "Loot visibility", builder = BuildFilters },
    { key = "modules", label = "Modules", subtitle = "Data loading", builder = BuildModules },
    { key = "maintenance", label = "Maintenance", subtitle = "Tools and resets", builder = BuildMaintenance },
    { key = "about", label = "About", subtitle = "Build information", builder = BuildAbout },
}

local function CreatePage(frame, def)
    local viewport = CreateFrame("Frame", nil, frame.content)
    viewport:SetPoint("TOPLEFT", frame.content, "TOPLEFT", 0, 0)
    viewport:SetPoint("BOTTOMRIGHT", frame.content, "BOTTOMRIGHT", 0, 0)
    viewport:Hide()

    local scrollName = "AtlasLootStandaloneScroll_"..def.key
    local scroll = CreateFrame("ScrollFrame", scrollName, viewport, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", viewport, "TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", viewport, "BOTTOMRIGHT", -25, 0)

    local child = CreateFrame("Frame", nil, scroll)
    child:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, 0)
    child:SetWidth(570)
    child:SetHeight(520)
    scroll:SetScrollChild(child)

    local scrollBar = getglobal(scrollName.."ScrollBar")
    if scrollBar then
        scrollBar:ClearAllPoints()
        scrollBar:SetPoint("TOPRIGHT", viewport, "TOPRIGHT", -2, -18)
        scrollBar:SetPoint("BOTTOMRIGHT", viewport, "BOTTOMRIGHT", -2, 18)
        scrollBar:SetWidth(14)
        scrollBar:SetAlpha(0.65)
    end

    viewport.scroll = scroll
    viewport.child = child
    viewport.def = def
    def.builder(child)
    CFG.pages[def.key] = viewport
    return viewport
end

local function SavePosition(frame)
    if not AtlasLoot or not AtlasLoot.db or not AtlasLoot.db.profile then return end
    AtlasLoot.db.profile.StandaloneConfig = AtlasLoot.db.profile.StandaloneConfig or {}
    local store = AtlasLoot.db.profile.StandaloneConfig
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    store.point = point or "CENTER"
    store.relativePoint = relativePoint or "CENTER"
    store.x = x or 0
    store.y = y or 0
end

local function RestorePosition(frame)
    local store = AtlasLoot and AtlasLoot.db and AtlasLoot.db.profile and AtlasLoot.db.profile.StandaloneConfig
    frame:ClearAllPoints()
    if store and store.point then
        frame:SetPoint(store.point, UIParent, store.relativePoint or store.point, store.x or 0, store.y or 0)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

local function SelectPage(key)
    if not CFG.frame then return end
    if not CFG.pages[key] then key = "general" end
    for pageKey, page in pairs(CFG.pages) do
        if pageKey == key then page:Show() else page:Hide() end
    end
    for pageKey, nav in pairs(CFG.nav) do
        local selected = pageKey == key
        nav:SetBackdropColor(unpackColor(selected and COLORS.panelHover or COLORS.bgSoft))
        nav:SetBackdropBorderColor(unpackColor(selected and COLORS.accentSoft or COLORS.borderSoft))
        nav.accent:SetAlpha(selected and 1 or 0)
        nav.title:SetTextColor(unpackColor(selected and COLORS.accent or COLORS.text))
    end
    CFG.selectedPage = key
    if AtlasLoot and AtlasLoot.db and AtlasLoot.db.profile then
        AtlasLoot.db.profile.StandaloneConfig = AtlasLoot.db.profile.StandaloneConfig or {}
        AtlasLoot.db.profile.StandaloneConfig.lastPage = key
    end
    RefreshAll()
end

local function CreateNavButton(parent, def, index)
    local b = CreateFrame("Button", nil, parent)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -12 - ((index - 1) * 58))
    b:SetWidth(154)
    b:SetHeight(48)
    SetBackdrop(b, COLORS.bgSoft, COLORS.borderSoft)

    b.accent = b:CreateTexture(nil, "ARTWORK")
    b.accent:SetTexture(WHITE8)
    b.accent:SetVertexColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3], 1)
    b.accent:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    b.accent:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
    b.accent:SetWidth(3)
    b.accent:SetAlpha(0)

    b.title = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.title:SetPoint("TOPLEFT", b, "TOPLEFT", 13, -9)
    b.title:SetText(def.label)
    SetTextColor(b.title, COLORS.text)

    b.sub = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.sub:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -2)
    b.sub:SetText(def.subtitle)
    SetTextColor(b.sub, COLORS.muted)

    b:SetScript("OnClick", function() SelectPage(def.key) end)
    b:SetScript("OnEnter", function(self)
        if CFG.selectedPage ~= def.key then
            self:SetBackdropColor(unpackColor(COLORS.panelHover))
            self:SetBackdropBorderColor(unpackColor(COLORS.border))
        end
    end)
    b:SetScript("OnLeave", function(self)
        if CFG.selectedPage ~= def.key then
            self:SetBackdropColor(unpackColor(COLORS.bgSoft))
            self:SetBackdropBorderColor(unpackColor(COLORS.borderSoft))
        end
    end)
    CFG.nav[def.key] = b
    return b
end

function AtlasLoot_StandaloneConfig_Initialize()
    if CFG.frame then return CFG.frame end
    if not AtlasLoot or not AtlasLoot.db then return nil end

    local frame = CreateFrame("Frame", "AtlasLootStandaloneConfigFrame", UIParent)
    frame:SetWidth(820)
    frame:SetHeight(560)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    SetBackdrop(frame, COLORS.bg, COLORS.border)
    AddGradient(frame, 0.13, 0.01)
    frame:Hide()

    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePosition(self) end)
    frame:SetScript("OnShow", function(self)
        RestorePosition(self)
        RefreshAll()
    end)

    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
    header:SetHeight(58)
    SetBackdrop(header, COLORS.bgSoft, COLORS.borderSoft)
    AddGradient(header, 0.32, 0.04)

    local headerAccent = header:CreateTexture(nil, "ARTWORK")
    headerAccent:SetTexture(WHITE8)
    headerAccent:SetVertexColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3], 1)
    headerAccent:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, 0)
    headerAccent:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
    headerAccent:SetHeight(2)

    local icon = header:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\INV_Box_01")
    icon:SetWidth(38)
    icon:SetHeight(38)
    icon:SetPoint("LEFT", header, "LEFT", 14, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", header, "TOPLEFT", 62, -10)
    title:SetText("AtlasLoot Configuration")
    title:SetTextColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3])

    local version = GetAddOnMetadata("AtlasLoot", "X-Fork-Version") or "1.07.001"
    local subtitle = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
    subtitle:SetText("WotLK 3.3.5a   |   Fork v"..version.."   |   Original v5.11.04")
    SetTextColor(subtitle, COLORS.muted)

    local close = CreateFrame("Button", nil, header)
    close:SetWidth(28)
    close:SetHeight(28)
    close:SetPoint("TOPRIGHT", header, "TOPRIGHT", -10, -10)
    SetBackdrop(close, COLORS.bg, COLORS.border)
    close.text = close:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    close.text:SetPoint("CENTER")
    close.text:SetText("X")
    SetTextColor(close.text, COLORS.muted)
    close:SetScript("OnClick", function() frame:Hide() end)
    close:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(unpackColor(COLORS.red))
        SetTextColor(self.text, COLORS.red)
    end)
    close:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(unpackColor(COLORS.border))
        SetTextColor(self.text, COLORS.muted)
    end)

    local legacy = CreateActionButton(header, "Legacy", 650, -15, 100, 28, function()
        frame:Hide()
        OpenLegacy(AL["AtlasLoot"])
    end, "Open AtlasLoot's original Blizzard Interface Options page.")
    legacy:ClearAllPoints()
    legacy:SetPoint("RIGHT", close, "LEFT", -8, 0)

    local sidebar = CreateFrame("Frame", nil, frame)
    sidebar:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -69)
    sidebar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 10)
    sidebar:SetWidth(174)
    SetBackdrop(sidebar, COLORS.bgSoft, COLORS.borderSoft)
    AddGradient(sidebar, 0.15, 0.01)
    frame.sidebar = sidebar

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 10, 0)
    content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 10)
    SetBackdrop(content, COLORS.bgSoft, COLORS.borderSoft)
    frame.content = content

    for i, def in ipairs(PAGE_DEFS) do
        CreateNavButton(sidebar, def, i)
        CreatePage(frame, def)
    end

    local foot = sidebar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    foot:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", 12, 12)
    foot:SetWidth(150)
    foot:SetJustifyH("LEFT")
    foot:SetText("Standalone UI\nOriginal options preserved")
    SetTextColor(foot, COLORS.dim)

    CFG.frame = frame
    table.insert(UISpecialFrames, "AtlasLootStandaloneConfigFrame")

    local store = AtlasLoot.db.profile.StandaloneConfig or {}
    CFG.wishlistView = store.wishlistView or CFG.wishlistView or "all"
    SelectPage(store.lastPage or "general")
    return frame
end

function AtlasLoot_StandaloneConfig_Show(page)
    local frame = AtlasLoot_StandaloneConfig_Initialize()
    if not frame then return end
    if page then SelectPage(page) end
    frame:Show()
    frame:Raise()
    RefreshAll()
end

function AtlasLoot_StandaloneConfig_Toggle(page)
    local frame = AtlasLoot_StandaloneConfig_Initialize()
    if not frame then return end
    if frame:IsShown() then
        frame:Hide()
    else
        if page then SelectPage(page) end
        frame:Show()
        frame:Raise()
        RefreshAll()
    end
end

function AtlasLoot_StandaloneConfig_Refresh()
    RefreshAll()
end
