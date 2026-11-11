--[[
AtlasLoot standalone Wishlist panel
Fork feature for WotLK 3.3.5a.

This is a dedicated large Wishlist workspace.  It deliberately does not reuse
AtlasLoot's compact configuration-page library so that browsing and managing
Wishlist contents has enough room to be comfortable.
]]

local AL = LibStub("AceLocale-3.0"):GetLocale("AtlasLoot")
local WHITE8 = "Interface\\Buttons\\WHITE8X8"

local MIN_WIDTH = 760
local MIN_HEIGHT = 480
local DEFAULT_WIDTH = 960
local DEFAULT_HEIGHT = 640
local DEFAULT_LEFT_WIDTH = 264
local MIN_LEFT_WIDTH = 250
local MIN_RIGHT_WIDTH = 430
local SPLITTER_WIDTH = 10
local LIVE_LAYOUT_INTERVAL = 0.04
local SPLITTER_LAYOUT_INTERVAL = 0.03

local WL = {
    frame = nil,
    listRows = {},
    itemRows = {},
    mode = "current",
    selectedOwner = nil,
    selectedKey = nil,
    selectedShared = false,
    leftWidth = DEFAULT_LEFT_WIDTH,
    workspace = "wishlist",
}

local COLORS = {
    bg = {0.028, 0.032, 0.039, 0.985},
    bgSoft = {0.045, 0.051, 0.061, 0.98},
    panel = {0.063, 0.070, 0.081, 0.98},
    panelHover = {0.095, 0.105, 0.119, 0.99},
    border = {0.19, 0.21, 0.24, 1},
    borderSoft = {0.12, 0.135, 0.16, 1},
    accent = {1.00, 0.52, 0.00, 1},
    accentSoft = {0.60, 0.31, 0.00, 1},
    text = {0.93, 0.93, 0.93, 1},
    muted = {0.58, 0.61, 0.66, 1},
    dim = {0.37, 0.39, 0.43, 1},
    green = {0.31, 0.82, 0.47, 1},
    red = {0.90, 0.30, 0.28, 1},
}

local RefreshTransfer
local LayoutTransfer
local SetWorkspaceMode
local ApplyLayout

local BACKDROP = {
    bgFile = WHITE8,
    edgeFile = WHITE8,
    tile = false,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

local function Clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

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
        0.16, 0.18, 0.22, bottomAlpha or 0.08,
        0.035, 0.040, 0.050, topAlpha or 0.78
    )
    return tex
end

local function MakeLabel(parent, text, template, x, y, width, color)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormal")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x or 0, y or 0)
    if width then
        fs:SetWidth(width)
        fs:SetJustifyH("LEFT")
    end
    fs:SetText(text or "")
    if color then SetTextColor(fs, color) end
    return fs
end

local function AddTooltip(frame, title, body)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title or "AtlasLoot", COLORS.accent[1], COLORS.accent[2], COLORS.accent[3])
        if body and body ~= "" then GameTooltip:AddLine(body, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function MakeButton(parent, text, width, height, onclick, danger)
    local b = CreateFrame("Button", nil, parent)
    b:SetWidth(width or 100)
    b:SetHeight(height or 26)
    SetBackdrop(b, COLORS.bgSoft, danger and COLORS.red or COLORS.border)
    AddGradient(b, 0.22, 0.02)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.text:SetText(text or "Button")
    SetTextColor(b.text, danger and COLORS.red or COLORS.text)
    b:SetScript("OnEnter", function(self)
        self:SetBackdropColor(unpackColor(COLORS.panelHover))
        self:SetBackdropBorderColor(unpackColor(danger and COLORS.red or COLORS.accentSoft))
    end)
    b:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpackColor(COLORS.bgSoft))
        self:SetBackdropBorderColor(unpackColor(danger and COLORS.red or COLORS.border))
    end)
    b:SetScript("OnClick", function(self)
        if onclick then onclick(self) end
    end)
    return b
end

local function SetModeButtonState(button, selected)
    if not button then return end
    if selected then
        button:SetBackdropColor(unpackColor(COLORS.panelHover))
        button:SetBackdropBorderColor(unpackColor(COLORS.accent))
        button.text:SetTextColor(unpackColor(COLORS.accent))
    else
        button:SetBackdropColor(unpackColor(COLORS.bgSoft))
        button:SetBackdropBorderColor(unpackColor(COLORS.border))
        SetTextColor(button.text, COLORS.muted)
    end
end

local function SelectionEquals(entry)
    return entry and entry.owner == WL.selectedOwner and entry.key == WL.selectedKey and (entry.shared and true or false) == WL.selectedShared
end

local function GetLibrary()
    if not AtlasLoot_WishlistGetStandaloneLibrary then return {} end
    return AtlasLoot_WishlistGetStandaloneLibrary(WL.mode or "current") or {}
end

local function GetSelectedDetail()
    if not WL.selectedOwner or not WL.selectedKey or not AtlasLoot_WishlistStandaloneGetDetail then return nil end
    return AtlasLoot_WishlistStandaloneGetDetail(WL.selectedOwner, WL.selectedKey, WL.selectedShared)
end

local function FindSelectedEntry(entries)
    for _, entry in ipairs(entries or {}) do
        if SelectionEquals(entry) then return entry end
    end
    return nil
end

local function EnsureSelection(entries)
    local selected = FindSelectedEntry(entries)
    if selected then return selected end
    local first = entries and entries[1]
    if first then
        WL.selectedOwner = first.owner
        WL.selectedKey = first.key
        WL.selectedShared = first.shared and true or false
    else
        WL.selectedOwner = nil
        WL.selectedKey = nil
        WL.selectedShared = false
    end
    return first
end

local function SavePosition(frame)
    if not AtlasLoot or not AtlasLoot.db or not AtlasLoot.db.profile then return end
    AtlasLoot.db.profile.StandaloneWishlist = AtlasLoot.db.profile.StandaloneWishlist or {}
    local store = AtlasLoot.db.profile.StandaloneWishlist
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    store.point = point or "CENTER"
    store.relativePoint = relativePoint or "CENTER"
    store.x = x or 0
    store.y = y or 0
    store.mode = WL.mode or "current"
    store.width = math.floor((frame:GetWidth() or DEFAULT_WIDTH) + 0.5)
    store.height = math.floor((frame:GetHeight() or DEFAULT_HEIGHT) + 0.5)
    store.leftWidth = math.floor((WL.leftWidth or DEFAULT_LEFT_WIDTH) + 0.5)
end

local function RestorePosition(frame)
    local store = AtlasLoot and AtlasLoot.db and AtlasLoot.db.profile and AtlasLoot.db.profile.StandaloneWishlist
    local screenWidth = UIParent:GetWidth() or DEFAULT_WIDTH
    local screenHeight = UIParent:GetHeight() or DEFAULT_HEIGHT
    local maxWidth = math.max(MIN_WIDTH, screenWidth - 20)
    local maxHeight = math.max(MIN_HEIGHT, screenHeight - 20)
    local width = store and tonumber(store.width) or DEFAULT_WIDTH
    local height = store and tonumber(store.height) or DEFAULT_HEIGHT
    width = Clamp(width, MIN_WIDTH, maxWidth)
    height = Clamp(height, MIN_HEIGHT, maxHeight)
    frame:SetWidth(width)
    frame:SetHeight(height)

    WL.leftWidth = store and tonumber(store.leftWidth) or DEFAULT_LEFT_WIDTH
    WL.leftWidth = Clamp(WL.leftWidth, MIN_LEFT_WIDTH, math.max(MIN_LEFT_WIDTH, width - MIN_RIGHT_WIDTH - 30))

    frame:ClearAllPoints()
    if store and store.point then
        frame:SetPoint(store.point, UIParent, store.relativePoint or store.point, store.x or 0, store.y or 0)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 8)
    end
    if store and store.mode then WL.mode = store.mode end
end

local function CreateWishlistRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(46)
    row:SetWidth(236)
    SetBackdrop(row, COLORS.bgSoft, COLORS.borderSoft)

    row.accent = row:CreateTexture(nil, "ARTWORK")
    row.accent:SetTexture(WHITE8)
    row.accent:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.accent:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    row.accent:SetWidth(3)
    row.accent:SetVertexColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3], 1)
    row.accent:SetAlpha(0)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetWidth(30)
    row.icon:SetHeight(30)
    row.icon:SetPoint("LEFT", row, "LEFT", 9, 0)
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    row.title = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 48, -8)
    row.title:SetWidth(176)
    row.title:SetJustifyH("LEFT")

    row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.meta:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -2)
    row.meta:SetWidth(176)
    row.meta:SetJustifyH("LEFT")
    SetTextColor(row.meta, COLORS.muted)

    row:SetScript("OnClick", function(self)
        if not self.entry then return end
        WL.selectedOwner = self.entry.owner
        WL.selectedKey = self.entry.key
        WL.selectedShared = self.entry.shared and true or false
        AtlasLoot_StandaloneWishlist_Refresh()
    end)
    row:SetScript("OnEnter", function(self)
        if not SelectionEquals(self.entry) then
            self:SetBackdropColor(unpackColor(COLORS.panelHover))
            self:SetBackdropBorderColor(unpackColor(COLORS.border))
        end
    end)
    row:SetScript("OnLeave", function(self)
        if not SelectionEquals(self.entry) then
            self:SetBackdropColor(unpackColor(COLORS.bgSoft))
            self:SetBackdropBorderColor(unpackColor(COLORS.borderSoft))
        end
    end)

    function row:Layout(width)
        width = math.max(180, width or 236)
        self:SetWidth(width)
        self.title:SetWidth(math.max(110, width - 60))
        self.meta:SetWidth(math.max(110, width - 60))
    end

    function row:SetEntry(entry)
        self.entry = entry
        self.icon:SetTexture(entry.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        self.title:SetText(entry.name or "Wishlist")
        local owner = tostring(entry.ownerLabel or entry.owner or "?")
        local status = entry.shared and ("Shared - "..owner) or owner
        if entry.isDefault then status = status.."  |  Default" end
        self.meta:SetText(status.."  |  "..tostring(entry.items or 0).." items")
        local selected = SelectionEquals(entry)
        self.accent:SetAlpha(selected and 1 or 0)
        self:SetBackdropColor(unpackColor(selected and COLORS.panelHover or COLORS.bgSoft))
        self:SetBackdropBorderColor(unpackColor(selected and COLORS.accentSoft or COLORS.borderSoft))
        self.title:SetTextColor(unpackColor(selected and COLORS.accent or COLORS.text))
        self:Show()
    end

    return row
end

local function CreateItemRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(52)
    row:SetWidth(586)
    SetBackdrop(row, COLORS.bgSoft, COLORS.borderSoft)

    row.iconFrame = CreateFrame("Frame", nil, row)
    row.iconFrame:SetWidth(38)
    row.iconFrame:SetHeight(38)
    row.iconFrame:SetPoint("LEFT", row, "LEFT", 8, 0)
    SetBackdrop(row.iconFrame, COLORS.bg, COLORS.border)

    row.icon = row.iconFrame:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("TOPLEFT", row.iconFrame, "TOPLEFT", 2, -2)
    row.icon:SetPoint("BOTTOMRIGHT", row.iconFrame, "BOTTOMRIGHT", -2, 2)
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    row.title = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 56, -9)
    row.title:SetWidth(300)
    row.title:SetJustifyH("LEFT")

    row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.meta:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -3)
    row.meta:SetWidth(300)
    row.meta:SetJustifyH("LEFT")
    SetTextColor(row.meta, COLORS.muted)

    row.source = MakeButton(row, "Source", 74, 26, function(self)
        local item = self:GetParent().entry
        if not item then return end
        if AtlasLoot_WishlistStandaloneOpenSource then
            WL.frame:Hide()
            AtlasLoot_WishlistStandaloneOpenSource(WL.selectedOwner, WL.selectedKey, WL.selectedShared, item.rawIndex)
        end
    end)
    row.source:SetPoint("RIGHT", row, "RIGHT", -62, 0)
    AddTooltip(row.source, "Open source", "Jump to the AtlasLoot table this item came from.")

    row.remove = MakeButton(row, "X", 28, 26, function(self)
        local item = self:GetParent().entry
        if not item then return end
        if AtlasLoot_WishlistStandaloneRemoveItem then
            AtlasLoot_WishlistStandaloneRemoveItem(WL.selectedOwner, WL.selectedKey, WL.selectedShared, item.rawIndex)
        end
    end, true)
    row.remove:SetPoint("RIGHT", row, "RIGHT", -18, 0)
    AddTooltip(row.remove, "Remove item", "Remove this item from the selected wishlist.")

    local function ShowItemTooltip(self)
        local item = self.entry
        if not item then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if item.id and tonumber(item.id) then
            GameTooltip:SetHyperlink("item:"..tostring(item.id)..":0:0:0:0:0:0:0")
        else
            GameTooltip:SetText(item.cleanName or item.name or "Wishlist item")
        end
        GameTooltip:Show()
    end
    row:SetScript("OnEnter", function(self)
        self:SetBackdropColor(unpackColor(COLORS.panelHover))
        self:SetBackdropBorderColor(unpackColor(COLORS.border))
        ShowItemTooltip(self)
    end)
    row:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpackColor(COLORS.bgSoft))
        self:SetBackdropBorderColor(unpackColor(COLORS.borderSoft))
        GameTooltip:Hide()
    end)
    row:SetScript("OnClick", function(self)
        local item = self.entry
        if not item or not item.id then return end
        local _, link = GetItemInfo(item.id)
        if IsShiftKeyDown() and link then
            ChatEdit_InsertLink(link)
        elseif IsControlKeyDown() and link then
            DressUpItemLink(link)
        end
    end)

    function row:Layout(width)
        width = math.max(360, width or 586)
        self:SetWidth(width)
        local textWidth = math.max(120, width - 245)
        self.title:SetWidth(textWidth)
        self.meta:SetWidth(textWidth)
    end

    function row:SetEntry(entry)
        self.entry = entry
        self.icon:SetTexture(entry.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        self.title:SetText(entry.displayName or entry.cleanName or entry.name or ("Item "..tostring(entry.id or "?")))
        local source = entry.lootPage and entry.lootPage ~= "" and entry.lootPage or "Unknown source"
        self.meta:SetText(source.."  |  Item "..tostring(entry.id or "?"))
        if entry.sourcePage and entry.sourcePage ~= "" then
            self.source:Enable()
            self.source:SetAlpha(1)
        else
            self.source:Disable()
            self.source:SetAlpha(0.35)
        end
        self:Show()
    end

    return row
end


local function CreateTransferList(parent, onSelect)
    local list = CreateFrame("Frame", nil, parent)
    list.entries = {}
    list.rows = {}
    list.offset = 1
    list.visibleRows = 1
    list.selectedKey = nil
    list.enabled = true
    SetBackdrop(list, COLORS.bg, COLORS.borderSoft)
    list:EnableMouse(true)
    list:EnableMouseWheel(true)

    for i = 1, 10 do
        local row = CreateFrame("Button", nil, list)
        row:SetHeight(28)
        SetBackdrop(row, COLORS.bgSoft, COLORS.borderSoft)

        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetWidth(20)
        row.icon:SetHeight(20)
        row.icon:SetPoint("LEFT", row, "LEFT", 5, 0)
        row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        row.icon:Hide()

        row.title = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.title:SetPoint("LEFT", row, "LEFT", 7, 0)
        row.title:SetJustifyH("LEFT")
        SetTextColor(row.title, COLORS.text)

        row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.meta:SetPoint("RIGHT", row, "RIGHT", -7, 0)
        row.meta:SetJustifyH("RIGHT")
        SetTextColor(row.meta, COLORS.muted)

        row:SetScript("OnEnter", function(self)
            if not list.enabled or not self.entry then return end
            if self.entry.key ~= list.selectedKey then
                self:SetBackdropColor(unpackColor(COLORS.panelHover))
                self:SetBackdropBorderColor(unpackColor(COLORS.border))
            end
        end)
        row:SetScript("OnLeave", function(self)
            if not self.entry then return end
            local selected = self.entry.key == list.selectedKey
            self:SetBackdropColor(unpackColor(selected and COLORS.panelHover or COLORS.bgSoft))
            self:SetBackdropBorderColor(unpackColor(selected and COLORS.accentSoft or COLORS.borderSoft))
        end)
        row:SetScript("OnClick", function(self)
            if not list.enabled or not self.entry then return end
            if onSelect then onSelect(self.entry) end
        end)
        list.rows[i] = row
    end

    list.up = MakeButton(list, "^", 20, 20, function()
        list.offset = math.max(1, (list.offset or 1) - 1)
        list:Refresh()
    end)
    list.down = MakeButton(list, "v", 20, 20, function()
        local maxOffset = math.max(1, #list.entries - list.visibleRows + 1)
        list.offset = math.min(maxOffset, (list.offset or 1) + 1)
        list:Refresh()
    end)

    function list:Refresh()
        local maxOffset = math.max(1, #self.entries - self.visibleRows + 1)
        self.offset = Clamp(self.offset or 1, 1, maxOffset)
        for i, row in ipairs(self.rows) do
            if i <= self.visibleRows then
                local entry = self.entries[self.offset + i - 1]
                row.entry = entry
                if entry then
                    row.title:ClearAllPoints()
                    if entry.icon then
                        row.icon:SetTexture(entry.icon)
                        row.icon:Show()
                        row.title:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
                    else
                        row.icon:Hide()
                        row.title:SetPoint("LEFT", row, "LEFT", 7, 0)
                    end
                    row.title:SetText(entry.label or tostring(entry.key or ""))
                    row.meta:SetText(entry.meta or "")
                    local selected = entry.key == self.selectedKey
                    row:SetBackdropColor(unpackColor(selected and COLORS.panelHover or COLORS.bgSoft))
                    row:SetBackdropBorderColor(unpackColor(selected and COLORS.accent or COLORS.borderSoft))
                    row.title:SetTextColor(unpackColor(selected and COLORS.accent or COLORS.text))
                    row:SetAlpha(self.enabled and 1 or 0.45)
                    row:Show()
                else
                    row:Hide()
                end
            else
                row:Hide()
            end
        end
        local needsScroll = #self.entries > self.visibleRows
        if needsScroll then
            self.up:Show(); self.down:Show()
            if not self.enabled then
                self.up:Disable(); self.down:Disable()
                self.up:SetAlpha(0.25); self.down:SetAlpha(0.25)
                return
            end
            if self.offset <= 1 then self.up:Disable(); self.up:SetAlpha(0.35) else self.up:Enable(); self.up:SetAlpha(1) end
            if self.offset >= maxOffset then self.down:Disable(); self.down:SetAlpha(0.35) else self.down:Enable(); self.down:SetAlpha(1) end
        else
            self.up:Hide(); self.down:Hide()
        end
    end

    function list:SetEntries(entries, selectedKey)
        self.entries = entries or {}
        self.selectedKey = selectedKey
        local selectedIndex = nil
        for i, entry in ipairs(self.entries) do
            if entry.key == selectedKey then selectedIndex = i; break end
        end
        if selectedIndex and (selectedIndex < self.offset or selectedIndex >= self.offset + self.visibleRows) then
            self.offset = math.max(1, selectedIndex - math.floor(self.visibleRows / 2))
        end
        self:Refresh()
    end

    function list:SetEnabledState(enabled)
        self.enabled = enabled and true or false
        self:SetAlpha(self.enabled and 1 or 0.62)
        self:Refresh()
    end

    function list:Layout(width, height)
        width = math.max(150, width or 200)
        height = math.max(36, height or 90)
        self:SetWidth(width)
        self:SetHeight(height)
        self.visibleRows = Clamp(math.floor((height - 8) / 30), 1, #self.rows)
        local rowWidth = math.max(110, width - 32)
        for i, row in ipairs(self.rows) do
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", self, "TOPLEFT", 4, -4 - ((i - 1) * 30))
            row:SetWidth(rowWidth)
            row.title:SetWidth(math.max(50, rowWidth - 78))
            row.meta:SetWidth(68)
        end
        self.up:ClearAllPoints()
        self.up:SetPoint("TOPRIGHT", self, "TOPRIGHT", -4, -4)
        self.down:ClearAllPoints()
        self.down:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -4, 4)
        self:Refresh()
    end

    list:SetScript("OnMouseWheel", function(self, delta)
        if not self.enabled or #self.entries <= self.visibleRows then return end
        local maxOffset = math.max(1, #self.entries - self.visibleRows + 1)
        if delta > 0 then
            self.offset = math.max(1, self.offset - 1)
        else
            self.offset = math.min(maxOffset, self.offset + 1)
        end
        self:Refresh()
    end)

    return list
end

local function CreateTransferSegmentGroup(parent, label, options, onSelect)
    local group = CreateFrame("Frame", nil, parent)
    group.options = options or {}
    group.buttons = {}
    group.value = nil

    group.label = group:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    group.label:SetPoint("TOPLEFT", group, "TOPLEFT", 0, 0)
    group.label:SetText(label or "")
    group.label:SetTextColor(unpackColor(COLORS.accent))

    for i, option in ipairs(group.options) do
        local b = MakeButton(group, option.text, 80, 27, function()
            if onSelect then onSelect(option.value) end
        end)
        b.optionValue = option.value
        group.buttons[i] = b
        b:SetScript("OnEnter", function(self)
            self:SetBackdropColor(unpackColor(COLORS.panelHover))
            self:SetBackdropBorderColor(unpackColor(self.optionValue == group.value and COLORS.accent or COLORS.accentSoft))
        end)
        b:SetScript("OnLeave", function(self)
            local selected = self.optionValue == group.value
            self:SetBackdropColor(unpackColor(selected and COLORS.panelHover or COLORS.bgSoft))
            self:SetBackdropBorderColor(unpackColor(selected and COLORS.accent or COLORS.border))
            self.text:SetTextColor(unpackColor(selected and COLORS.accent or COLORS.muted))
        end)
    end

    function group:SetValue(value)
        self.value = value
        for _, b in ipairs(self.buttons) do
            local selected = b.optionValue == value
            b:SetBackdropColor(unpackColor(selected and COLORS.panelHover or COLORS.bgSoft))
            b:SetBackdropBorderColor(unpackColor(selected and COLORS.accent or COLORS.border))
            b.text:SetTextColor(unpackColor(selected and COLORS.accent or COLORS.muted))
        end
    end

    function group:Layout(width)
        width = math.max(140, width or 200)
        self:SetWidth(width)
        self:SetHeight(54)
        local gap = 5
        local buttonWidth = math.max(48, (width - (gap * (#self.buttons - 1))) / math.max(1, #self.buttons))
        for i, b in ipairs(self.buttons) do
            b:ClearAllPoints()
            b:SetWidth(buttonWidth)
            b:SetPoint("TOPLEFT", self, "TOPLEFT", (i - 1) * (buttonWidth + gap), -20)
        end
    end

    return group
end

LayoutTransfer = function(frame)
    local page = frame and frame.transferPage
    if not page then return end
    local bodyWidth = math.max(620, (frame:GetWidth() or DEFAULT_WIDTH) - 20)
    local bodyHeight = math.max(360, (frame:GetHeight() or DEFAULT_HEIGHT) - 83)
    local gap = 10
    local headerH = 46
    local controlsH = 78
    local previewH = 72
    local cardsH = math.max(150, bodyHeight - headerH - controlsH - previewH - (gap * 3))
    local cardW = math.floor((bodyWidth - gap) / 2)

    page:SetWidth(bodyWidth)
    page:SetHeight(bodyHeight)

    page.topbar:ClearAllPoints()
    page.topbar:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    page.topbar:SetWidth(bodyWidth)
    page.topbar:SetHeight(headerH)
    page.topbar.subtitle:SetWidth(math.max(220, bodyWidth - 310))

    page.sourceCard:ClearAllPoints()
    page.sourceCard:SetPoint("TOPLEFT", page.topbar, "BOTTOMLEFT", 0, -gap)
    page.sourceCard:SetWidth(cardW)
    page.sourceCard:SetHeight(cardsH)

    page.destCard:ClearAllPoints()
    page.destCard:SetPoint("TOPRIGHT", page.topbar, "BOTTOMRIGHT", 0, -gap)
    page.destCard:SetWidth(bodyWidth - cardW - gap)
    page.destCard:SetHeight(cardsH)

    local sourceInnerW = math.max(180, cardW - 24)
    local availableSource = math.max(72, cardsH - 88)
    local charH = math.max(36, math.floor(availableSource * 0.42))
    local wishH = math.max(36, availableSource - charH - 24)
    page.sourceList:ClearAllPoints()
    page.sourceList:SetPoint("TOPLEFT", page.sourceCard, "TOPLEFT", 12, -50)
    page.sourceList:Layout(sourceInnerW, charH)
    page.sourceWishlistLabel:ClearAllPoints()
    page.sourceWishlistLabel:SetPoint("TOPLEFT", page.sourceList, "BOTTOMLEFT", 0, -8)
    page.sourceWishlistList:ClearAllPoints()
    page.sourceWishlistList:SetPoint("TOPLEFT", page.sourceWishlistLabel, "BOTTOMLEFT", 0, -5)
    page.sourceWishlistList:Layout(sourceInnerW, wishH)
    if cardsH < 190 then page.sourceWishlistHint:Hide() else page.sourceWishlistHint:Show() end

    local destInnerW = math.max(180, (bodyWidth - cardW - gap) - 24)
    page.destList:ClearAllPoints()
    page.destList:SetPoint("TOPLEFT", page.destCard, "TOPLEFT", 12, -50)
    page.destList:Layout(destInnerW, math.max(58, cardsH - 92))
    page.destSummary:SetWidth(destInnerW)
    if cardsH < 175 then page.destSummary:Hide() else page.destSummary:Show() end

    page.controlsCard:ClearAllPoints()
    page.controlsCard:SetPoint("TOPLEFT", page.sourceCard, "BOTTOMLEFT", 0, -gap)
    page.controlsCard:SetWidth(bodyWidth)
    page.controlsCard:SetHeight(controlsH)
    local controlInner = bodyWidth - 24
    local groupGap = 12
    local groupW = math.floor((controlInner - (groupGap * 2)) / 3)
    for i, group in ipairs({page.scopeGroup, page.modeGroup, page.conflictGroup}) do
        group:ClearAllPoints()
        group:SetPoint("TOPLEFT", page.controlsCard, "TOPLEFT", 12 + ((i - 1) * (groupW + groupGap)), -10)
        group:Layout(groupW)
    end

    page.previewCard:ClearAllPoints()
    page.previewCard:SetPoint("TOPLEFT", page.controlsCard, "BOTTOMLEFT", 0, -gap)
    page.previewCard:SetWidth(bodyWidth)
    page.previewCard:SetHeight(previewH)
    page.previewText:SetWidth(math.max(260, bodyWidth - 300))
end

SetWorkspaceMode = function(mode)
    local frame = WL.frame
    if not frame then return end
    WL.workspace = mode == "transfer" and "transfer" or "wishlist"
    local transfer = WL.workspace == "transfer"
    if transfer then
        frame.left:Hide()
        frame.splitter:Hide()
        frame.right:Hide()
        frame.transferPage:Show()
        frame.headerTitle:SetText("AtlasLoot Wishlist Transfer")
        frame.headerSubtitle:SetText("Standalone transfer workspace   |   no popup dropdowns")
    else
        frame.transferPage:Hide()
        frame.left:Show()
        frame.splitter:Show()
        frame.right:Show()
        frame.headerTitle:SetText("AtlasLoot Wishlist")
        local version = GetAddOnMetadata("AtlasLoot", "X-Fork-Version") or "1.07.001"
        frame.headerSubtitle:SetText("Dedicated Wishlist workspace   |   Fork v"..version)
    end
    ApplyLayout(frame)
end

RefreshTransfer = function()
    local frame = WL.frame
    local page = frame and frame.transferPage
    if not page or not AtlasLoot_WishlistTransferGetState then return end
    local state = AtlasLoot_WishlistTransferGetState()
    if not state then return end

    local characters = {}
    for _, entry in ipairs(state.characters or {}) do
        table.insert(characters, {
            key = entry.key,
            label = entry.label,
            meta = tostring(entry.lists or 0).." lists",
        })
    end
    page.sourceList:SetEntries(characters, state.source)
    page.destList:SetEntries(characters, state.dest)

    local wishlists = {}
    for _, entry in ipairs(state.sourceWishlists or {}) do
        table.insert(wishlists, {
            key = entry.key,
            label = entry.label,
            icon = entry.icon,
            meta = tostring(entry.items or 0).." items",
        })
    end
    page.sourceWishlistList:SetEntries(wishlists, state.wishlist)
    page.sourceWishlistList:SetEnabledState(state.scope == "one")
    page.sourceWishlistHint:SetText(state.scope == "one" and "Choose the one wishlist to transfer." or "All source wishlists will be transferred.")

    page.scopeGroup:SetValue(state.scope)
    page.modeGroup:SetValue(state.mode)
    page.conflictGroup:SetValue(state.conflict)
    page.destSummary:SetText("Destination currently contains "..tostring(state.destLists or 0).." wishlist(s) and "..tostring(state.destItems or 0).." item entries.")

    local plan, err = nil, "Transfer preview unavailable."
    if AtlasLoot_WishlistTransferGetPlan then
        plan, err = AtlasLoot_WishlistTransferGetPlan()
    end
    if err or not plan then
        page.previewText:SetText(err or "Transfer preview unavailable.")
        page.previewText:SetTextColor(unpackColor(COLORS.red))
        page.transferButton:Disable()
        page.transferButton:SetAlpha(0.38)
        page.previewButton:Disable()
        page.previewButton:SetAlpha(0.38)
    else
        local summary = "Ready: "..tostring(plan.copied or 0).." wishlist(s) copied"
        if (plan.replaced or 0) > 0 then summary = summary..", "..plan.replaced.." replaced" end
        if (plan.skipped or 0) > 0 then summary = summary..", "..plan.skipped.." skipped" end
        if (plan.conflicts or 0) > 0 then summary = summary..", "..plan.conflicts.." name conflict(s)" end
        summary = summary..", "..tostring(plan.items or 0).." item entries."
        page.previewText:SetText(summary)
        page.previewText:SetTextColor(unpackColor(COLORS.text))
        page.transferButton:Enable()
        page.transferButton:SetAlpha(1)
        page.previewButton:Enable()
        page.previewButton:SetAlpha(1)
    end
end

function AtlasLoot_StandaloneWishlist_RefreshTransfer()
    if WL.workspace == "transfer" then RefreshTransfer() end
end

ApplyLayout = function(frame)
    if not frame or not frame.left or not frame.right then return end
    local frameWidth = frame:GetWidth() or DEFAULT_WIDTH
    local frameHeight = frame:GetHeight() or DEFAULT_HEIGHT
    local maxLeft = math.max(MIN_LEFT_WIDTH, frameWidth - MIN_RIGHT_WIDTH - 30)
    WL.leftWidth = Clamp(WL.leftWidth or DEFAULT_LEFT_WIDTH, MIN_LEFT_WIDTH, maxLeft)

    frame.left:SetWidth(WL.leftWidth)

    local navGap = 7
    local navWidth = math.max(58, (WL.leftWidth - 24 - (navGap * 2)) / 3)
    frame.modeCurrent:SetWidth(navWidth)
    frame.modeAll:SetWidth(navWidth)
    frame.modeShared:SetWidth(navWidth)

    local actionWidth = math.max(58, (WL.leftWidth - 24 - (navGap * 2)) / 3)
    frame.addButton:SetWidth(actionWidth)
    frame.transferButton:SetWidth(actionWidth)
    frame.legacyButton:SetWidth(actionWidth)

    frame.libraryCount:ClearAllPoints()
    frame.libraryCount:SetPoint("TOPRIGHT", frame.left, "TOPRIGHT", -12, -14)
    frame.libraryCount:SetWidth(math.max(70, WL.leftWidth - 160))

    local listWidth = math.max(180, WL.leftWidth - 40)
    frame.listChild:SetWidth(listWidth)
    for _, row in ipairs(WL.listRows) do
        if row:IsShown() then row:Layout(listWidth) end
    end

    local rightWidth = math.max(MIN_RIGHT_WIDTH, frameWidth - WL.leftWidth - 30)
    local itemWidth = math.max(360, rightWidth - 54)
    frame.itemsChild:SetWidth(itemWidth)
    frame.itemEmpty:SetWidth(math.max(300, itemWidth - 40))
    for _, row in ipairs(WL.itemRows) do
        if row:IsShown() then row:Layout(itemWidth) end
    end

    if frame.selectedHeader then
        local headerWidth = math.max(400, rightWidth - 20)
        frame.listTitle:SetWidth(math.max(150, headerWidth - 330))
        frame.listSubtitle:SetWidth(math.max(150, headerWidth - 330))
    end
    if frame.itemsHint then
        frame.itemsHint:SetWidth(math.max(190, rightWidth - 245))
    end

    if LayoutTransfer then LayoutTransfer(frame) end

    if frame.resizeGrip then
        frame.resizeGrip:ClearAllPoints()
        frame.resizeGrip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
    end
end

local function CancelPendingLayout(frame)
    if not frame then return end
    frame._layoutPending = nil
    frame._layoutElapsed = 0
    frame:SetScript("OnUpdate", nil)
end

local function RequestLayout(frame)
    if not frame then return end
    if frame._layoutPending then return end
    frame._layoutPending = true
    frame._layoutElapsed = 0
    frame:SetScript("OnUpdate", function(self, elapsed)
        self._layoutElapsed = (self._layoutElapsed or 0) + (elapsed or 0)
        if self._layoutElapsed >= LIVE_LAYOUT_INTERVAL then
            self._layoutPending = nil
            self._layoutElapsed = 0
            self:SetScript("OnUpdate", nil)
            ApplyLayout(self)
        end
    end)
end

local function SetMovePerformanceMode(frame, moving)
    if not frame then return end
    if moving then
        CancelPendingLayout(frame)
        -- The scroll children can contain dozens of textured rows. Hiding just
        -- these two heavy regions while the whole window moves prevents WoW
        -- 3.3.5a from recompositing every row on every mouse frame.
        if frame.listScroll then frame.listScroll:Hide() end
        if frame.itemsScroll then frame.itemsScroll:Hide() end
        if frame.itemsHint then frame.itemsHint:Hide() end
        if frame.transferPage and frame.transferPage:IsShown() then
            frame._transferMoveHidden = true
            frame.transferPage:Hide()
        end
    else
        if frame.listScroll then frame.listScroll:Show() end
        if frame.itemsScroll then frame.itemsScroll:Show() end
        if frame.itemsHint then frame.itemsHint:Show() end
        if frame._transferMoveHidden and frame.transferPage then
            frame.transferPage:Show()
            frame._transferMoveHidden = nil
        end
        ApplyLayout(frame)
    end
end

local function StopSplitterDrag(splitter)
    if not splitter or not splitter.dragging then return end
    splitter.dragging = false
    splitter.dragElapsed = 0
    splitter:SetScript("OnUpdate", nil)
    if WL.frame then SavePosition(WL.frame) end
end

local function UpdateSplitterDrag(splitter, elapsed)
    if not splitter.dragging or not WL.frame or not WL.frame.left then return end
    splitter.dragElapsed = (splitter.dragElapsed or 0) + (elapsed or 0)
    if splitter.dragElapsed < SPLITTER_LAYOUT_INTERVAL then return end
    splitter.dragElapsed = 0
    if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
        StopSplitterDrag(splitter)
        return
    end
    local cursorX = GetCursorPosition()
    local scale = WL.frame:GetEffectiveScale() or 1
    cursorX = cursorX / scale
    local leftEdge = WL.frame.left:GetLeft()
    if not leftEdge then return end
    local frameWidth = WL.frame:GetWidth() or DEFAULT_WIDTH
    local maxLeft = math.max(MIN_LEFT_WIDTH, frameWidth - MIN_RIGHT_WIDTH - 30)
    WL.leftWidth = Clamp(cursorX - leftEdge, MIN_LEFT_WIDTH, maxLeft)
    ApplyLayout(WL.frame)
end

local function RefreshModeButtons()
    if not WL.frame then return end
    SetModeButtonState(WL.frame.modeCurrent, WL.mode == "current")
    SetModeButtonState(WL.frame.modeAll, WL.mode == "all")
    SetModeButtonState(WL.frame.modeShared, WL.mode == "shared")
end

local function SetMode(mode)
    WL.mode = mode or "current"
    WL.selectedOwner = nil
    WL.selectedKey = nil
    WL.selectedShared = false
    if AtlasLoot and AtlasLoot.db and AtlasLoot.db.profile then
        AtlasLoot.db.profile.StandaloneWishlist = AtlasLoot.db.profile.StandaloneWishlist or {}
        AtlasLoot.db.profile.StandaloneWishlist.mode = WL.mode
    end
    AtlasLoot_StandaloneWishlist_Refresh()
end

local function RefreshLibrary(entries)
    local frame = WL.frame
    if not frame then return end
    for _, row in ipairs(WL.listRows) do row:Hide() end
    local y = 0
    for i, entry in ipairs(entries or {}) do
        local row = WL.listRows[i]
        if not row then
            row = CreateWishlistRow(frame.listChild)
            WL.listRows[i] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", frame.listChild, "TOPLEFT", 0, -y)
        row:Layout(frame.listChild:GetWidth())
        row:SetEntry(entry)
        y = y + 50
    end
    frame.listChild:SetHeight(math.max(430, y + 2))
end

local function RefreshItems(detail)
    local frame = WL.frame
    if not frame then return end
    for _, row in ipairs(WL.itemRows) do row:Hide() end

    if not detail then
        frame.listTitle:SetText("No wishlist selected")
        frame.listSubtitle:SetText("Choose a wishlist on the left, or create a new one.")
        frame.listIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        frame.itemEmpty:SetText("No wishlist selected")
        frame.itemEmpty:Show()
        frame.defaultButton:Disable(); frame.defaultButton:SetAlpha(0.35)
        frame.editButton:Disable(); frame.editButton:SetAlpha(0.35)
        frame.sendButton:Disable(); frame.sendButton:SetAlpha(0.35)
        frame.deleteButton:Disable(); frame.deleteButton:SetAlpha(0.35)
        frame.itemsChild:SetHeight(430)
        return
    end

    frame.listIcon:SetTexture(detail.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    frame.listTitle:SetText(detail.name or "Wishlist")
    local ownerText = detail.shared and ("Shared by "..tostring(detail.ownerLabel or detail.owner or "?")) or tostring(detail.ownerLabel or detail.owner or "?")
    local defaultText = detail.isDefault and "  |  DEFAULT" or ""
    frame.listSubtitle:SetText(ownerText.."  |  "..tostring(detail.itemCount or 0).." items"..defaultText)

    frame.editButton:Enable(); frame.editButton:SetAlpha(1)
    frame.deleteButton:Enable(); frame.deleteButton:SetAlpha(1)
    if detail.shared then
        frame.defaultButton:Disable(); frame.defaultButton:SetAlpha(0.35)
        frame.sendButton:Disable(); frame.sendButton:SetAlpha(0.35)
    else
        frame.defaultButton:Enable(); frame.defaultButton:SetAlpha(1)
        frame.sendButton:Enable(); frame.sendButton:SetAlpha(1)
    end
    frame.defaultButton.text:SetText(detail.isDefault and "Clear Default" or "Set Default")

    local items = detail.items or {}
    if #items == 0 then
        frame.itemEmpty:SetText("This wishlist is empty.")
        frame.itemEmpty:Show()
    else
        frame.itemEmpty:Hide()
    end

    local y = 0
    for i, entry in ipairs(items) do
        local row = WL.itemRows[i]
        if not row then
            row = CreateItemRow(frame.itemsChild)
            WL.itemRows[i] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", frame.itemsChild, "TOPLEFT", 0, -y)
        row:Layout(frame.itemsChild:GetWidth())
        row:SetEntry(entry)
        y = y + 56
    end
    frame.itemsChild:SetHeight(math.max(430, y + 2))
end

function AtlasLoot_StandaloneWishlist_Refresh()
    local frame = WL.frame
    if not frame then return end
    if WL.workspace == "transfer" then
        RefreshTransfer()
        return
    end
    local entries = GetLibrary()
    EnsureSelection(entries)
    RefreshModeButtons()
    RefreshLibrary(entries)
    RefreshItems(GetSelectedDetail())
    frame.libraryCount:SetText(tostring(#entries).." lists")
end

local function Initialize()
    if WL.frame then return WL.frame end
    if not AtlasLoot or not AtlasLoot.db then return nil end

    local frame = CreateFrame("Frame", "AtlasLootStandaloneWishlistFrame", UIParent)
    frame:SetWidth(DEFAULT_WIDTH)
    frame:SetHeight(DEFAULT_HEIGHT)
    frame:SetResizable(true)
    frame:SetMinResize(MIN_WIDTH, MIN_HEIGHT)
    if frame.SetMaxResize then
        frame:SetMaxResize(math.max(MIN_WIDTH, (UIParent:GetWidth() or DEFAULT_WIDTH) - 20), math.max(MIN_HEIGHT, (UIParent:GetHeight() or DEFAULT_HEIGHT) - 20))
    end
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    SetBackdrop(frame, COLORS.bg, COLORS.border)
    AddGradient(frame, 0.12, 0.01)
    frame:Hide()
    WL.frame = frame

    frame:SetScript("OnDragStart", function(self)
        if self.splitter then StopSplitterDrag(self.splitter) end
        GameTooltip:Hide()
        SetMovePerformanceMode(self, true)
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SetMovePerformanceMode(self, false)
        SavePosition(self)
    end)
    frame:SetScript("OnShow", function(self)
        RestorePosition(self)
        SetWorkspaceMode(WL.workspace or "wishlist")
        ApplyLayout(self)
        AtlasLoot_StandaloneWishlist_Refresh()
    end)
    frame:SetScript("OnSizeChanged", function(self)
        RequestLayout(self)
    end)
    frame:SetScript("OnHide", function(self)
        if self.splitter then StopSplitterDrag(self.splitter) end
        CancelPendingLayout(self)
        SavePosition(self)
    end)

    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
    header:SetHeight(62)
    SetBackdrop(header, COLORS.bgSoft, COLORS.borderSoft)
    AddGradient(header, 0.34, 0.04)

    local headerAccent = header:CreateTexture(nil, "ARTWORK")
    headerAccent:SetTexture(WHITE8)
    headerAccent:SetVertexColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3], 1)
    headerAccent:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, 0)
    headerAccent:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
    headerAccent:SetHeight(2)

    local icon = header:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
    icon:SetWidth(40); icon:SetHeight(40)
    icon:SetPoint("LEFT", header, "LEFT", 14, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", header, "TOPLEFT", 64, -11)
    title:SetText("AtlasLoot Wishlist")
    title:SetTextColor(unpackColor(COLORS.accent))
    frame.headerTitle = title

    local version = GetAddOnMetadata("AtlasLoot", "X-Fork-Version") or "1.07.001"
    local subtitle = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    subtitle:SetText("Dedicated Wishlist workspace   |   Fork v"..version)
    SetTextColor(subtitle, COLORS.muted)
    frame.headerSubtitle = subtitle

    local close = MakeButton(header, "X", 30, 28, function() frame:Hide() end)
    close:SetPoint("TOPRIGHT", header, "TOPRIGHT", -10, -10)
    AddTooltip(close, "Close", "Close the Wishlist workspace.")

    local config = MakeButton(header, "Config", 84, 28, function()
        frame:Hide()
        if AtlasLoot_StandaloneConfig_Show then AtlasLoot_StandaloneConfig_Show("wishlist") end
    end)
    config:SetPoint("RIGHT", close, "LEFT", -8, 0)
    AddTooltip(config, "Wishlist settings", "Open the Wishlist page in AtlasLoot Configuration.")

    local left = CreateFrame("Frame", nil, frame)
    left:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -73)
    left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 10)
    left:SetWidth(DEFAULT_LEFT_WIDTH)
    frame.left = left
    SetBackdrop(left, COLORS.panel, COLORS.borderSoft)
    AddGradient(left, 0.14, 0.01)

    local leftTitle = MakeLabel(left, "Wishlists", "GameFontNormal", 12, -12, 130, COLORS.text)
    leftTitle:SetTextColor(unpackColor(COLORS.accent))
    frame.libraryCount = MakeLabel(left, "0 lists", "GameFontHighlightSmall", 174, -14, 76, COLORS.muted)
    frame.libraryCount:SetJustifyH("RIGHT")

    frame.modeCurrent = MakeButton(left, "Current", 72, 25, function() SetMode("current") end)
    frame.modeCurrent:SetPoint("TOPLEFT", left, "TOPLEFT", 12, -36)
    frame.modeAll = MakeButton(left, "All Own", 72, 25, function() SetMode("all") end)
    frame.modeAll:SetPoint("LEFT", frame.modeCurrent, "RIGHT", 7, 0)
    frame.modeShared = MakeButton(left, "Shared", 72, 25, function() SetMode("shared") end)
    frame.modeShared:SetPoint("LEFT", frame.modeAll, "RIGHT", 7, 0)

    local listScroll = CreateFrame("ScrollFrame", "AtlasLootStandaloneWishlistLibraryScroll", left, "UIPanelScrollFrameTemplate")
    listScroll:SetPoint("TOPLEFT", left, "TOPLEFT", 12, -72)
    listScroll:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -28, 72)
    local listChild = CreateFrame("Frame", nil, listScroll)
    listChild:SetWidth(236)
    listChild:SetHeight(430)
    listChild:SetPoint("TOPLEFT", listScroll, "TOPLEFT", 0, 0)
    listScroll:SetScrollChild(listChild)
    frame.listScroll = listScroll
    frame.listChild = listChild
    local listBar = getglobal("AtlasLootStandaloneWishlistLibraryScrollScrollBar")
    if listBar then
        listBar:ClearAllPoints()
        listBar:SetPoint("TOPRIGHT", left, "TOPRIGHT", -7, -86)
        listBar:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -7, 82)
        listBar:SetWidth(14)
        listBar:SetAlpha(0.68)
    end

    local add = MakeButton(left, "Add", 72, 28, function()
        if AtlasLoot_WishlistOpenAddFrame then AtlasLoot_WishlistOpenAddFrame() end
    end)
    frame.addButton = add
    add:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT", 12, 14)
    AddTooltip(add, "Add Wishlist", "Create a new wishlist for the current character.")
    local transfer = MakeButton(left, "Transfer", 82, 28, function()
        if AtlasLoot_StandaloneWishlist_ShowTransfer then AtlasLoot_StandaloneWishlist_ShowTransfer() end
    end)
    frame.transferButton = transfer
    transfer:SetPoint("LEFT", add, "RIGHT", 7, 0)
    AddTooltip(transfer, "Wishlist Transfer", "Copy folders or items between saved characters.")
    local legacy = MakeButton(left, "Legacy", 72, 28, function()
        frame:Hide()
        if AtlasLootLegacyOptions_Toggle then AtlasLootLegacyOptions_Toggle(AL["Wishlist"]) end
    end)
    frame.legacyButton = legacy
    legacy:SetPoint("LEFT", transfer, "RIGHT", 7, 0)
    AddTooltip(legacy, "Legacy manager", "Open the original Wishlist Interface Options page.")

    local splitter = CreateFrame("Button", nil, frame)
    splitter:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
    splitter:SetPoint("BOTTOMLEFT", left, "BOTTOMRIGHT", 0, 0)
    splitter:SetWidth(SPLITTER_WIDTH)
    splitter:EnableMouse(true)
    frame.splitter = splitter

    splitter.line = splitter:CreateTexture(nil, "ARTWORK")
    splitter.line:SetTexture(WHITE8)
    splitter.line:SetVertexColor(COLORS.border[1], COLORS.border[2], COLORS.border[3], 1)
    splitter.line:SetPoint("TOP", splitter, "TOP", 0, -2)
    splitter.line:SetPoint("BOTTOM", splitter, "BOTTOM", 0, 2)
    splitter.line:SetWidth(2)

    splitter:SetScript("OnEnter", function(self)
        self.line:SetVertexColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3], 1)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Resize Wishlist panes", COLORS.accent[1], COLORS.accent[2], COLORS.accent[3])
        GameTooltip:AddLine("Drag left or right to change the Wishlist/sidebar width.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    splitter:SetScript("OnLeave", function(self)
        if not self.dragging then
            self.line:SetVertexColor(COLORS.border[1], COLORS.border[2], COLORS.border[3], 1)
        end
        GameTooltip:Hide()
    end)
    splitter:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        self.dragging = true
        self.dragElapsed = 0
        self.line:SetVertexColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3], 1)
        self:SetScript("OnUpdate", UpdateSplitterDrag)
    end)
    splitter:SetScript("OnMouseUp", function(self)
        StopSplitterDrag(self)
        self.line:SetVertexColor(COLORS.border[1], COLORS.border[2], COLORS.border[3], 1)
    end)

    local right = CreateFrame("Frame", nil, frame)
    right:SetPoint("TOPLEFT", splitter, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 10)
    frame.right = right
    SetBackdrop(right, COLORS.panel, COLORS.borderSoft)
    AddGradient(right, 0.13, 0.01)

    local selectedHeader = CreateFrame("Frame", nil, right)
    selectedHeader:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -10)
    selectedHeader:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -10)
    selectedHeader:SetHeight(82)
    frame.selectedHeader = selectedHeader
    SetBackdrop(selectedHeader, COLORS.bgSoft, COLORS.borderSoft)

    frame.listIcon = selectedHeader:CreateTexture(nil, "ARTWORK")
    frame.listIcon:SetWidth(48); frame.listIcon:SetHeight(48)
    frame.listIcon:SetPoint("LEFT", selectedHeader, "LEFT", 12, 0)
    frame.listIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    frame.listTitle = selectedHeader:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.listTitle:SetPoint("TOPLEFT", selectedHeader, "TOPLEFT", 72, -14)
    frame.listTitle:SetWidth(300)
    frame.listTitle:SetJustifyH("LEFT")
    frame.listTitle:SetTextColor(unpackColor(COLORS.text))

    frame.listSubtitle = selectedHeader:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.listSubtitle:SetPoint("TOPLEFT", frame.listTitle, "BOTTOMLEFT", 0, -4)
    frame.listSubtitle:SetWidth(300)
    frame.listSubtitle:SetJustifyH("LEFT")
    SetTextColor(frame.listSubtitle, COLORS.muted)

    frame.defaultButton = MakeButton(selectedHeader, "Set Default", 90, 27, function()
        if WL.selectedShared then return end
        if AtlasLoot_WishlistStandaloneSetDefault then AtlasLoot_WishlistStandaloneSetDefault(WL.selectedOwner, WL.selectedKey) end
    end)
    frame.defaultButton:SetPoint("TOPRIGHT", selectedHeader, "TOPRIGHT", -10, -10)
    AddTooltip(frame.defaultButton, "Default wishlist", "Toggle the selected own wishlist as your default list.")

    frame.editButton = MakeButton(selectedHeader, "Edit", 62, 27, function()
        if AtlasLoot_WishlistStandaloneEdit then AtlasLoot_WishlistStandaloneEdit(WL.selectedOwner, WL.selectedKey, WL.selectedShared) end
    end)
    frame.editButton:SetPoint("RIGHT", frame.defaultButton, "LEFT", -7, 0)
    AddTooltip(frame.editButton, "Edit Wishlist", "Rename this wishlist or change its icon.")

    frame.sendButton = MakeButton(selectedHeader, "Send", 62, 27, function()
        if AtlasLoot_WishlistStandaloneShare then AtlasLoot_WishlistStandaloneShare(WL.selectedOwner, WL.selectedKey) end
    end)
    frame.sendButton:SetPoint("TOPRIGHT", selectedHeader, "TOPRIGHT", -10, -45)
    AddTooltip(frame.sendButton, "Send Wishlist", "Send this own wishlist to another player.")

    frame.deleteButton = MakeButton(selectedHeader, "Delete", 70, 27, function()
        if AtlasLoot_WishlistStandaloneDelete then AtlasLoot_WishlistStandaloneDelete(WL.selectedOwner, WL.selectedKey, WL.selectedShared) end
    end, true)
    frame.deleteButton:SetPoint("RIGHT", frame.sendButton, "LEFT", -7, 0)
    AddTooltip(frame.deleteButton, "Delete Wishlist", "Delete the selected wishlist.")

    local itemsTitle = MakeLabel(right, "Wishlist items", "GameFontNormal", 14, -106, 200, COLORS.text)
    itemsTitle:SetTextColor(unpackColor(COLORS.accent))
    local hint = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPRIGHT", right, "TOPRIGHT", -14, -108)
    hint:SetWidth(366)
    hint:SetJustifyH("RIGHT")
    hint:SetText("Shift-click links items. Ctrl-click previews wearable items.")
    SetTextColor(hint, COLORS.muted)
    frame.itemsHint = hint

    local itemScroll = CreateFrame("ScrollFrame", "AtlasLootStandaloneWishlistItemsScroll", right, "UIPanelScrollFrameTemplate")
    itemScroll:SetPoint("TOPLEFT", right, "TOPLEFT", 14, -132)
    itemScroll:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -30, 14)
    local itemsChild = CreateFrame("Frame", nil, itemScroll)
    itemsChild:SetWidth(586)
    itemsChild:SetHeight(430)
    itemsChild:SetPoint("TOPLEFT", itemScroll, "TOPLEFT", 0, 0)
    itemScroll:SetScrollChild(itemsChild)
    frame.itemsScroll = itemScroll
    frame.itemsChild = itemsChild
    local itemBar = getglobal("AtlasLootStandaloneWishlistItemsScrollScrollBar")
    if itemBar then
        itemBar:ClearAllPoints()
        itemBar:SetPoint("TOPRIGHT", right, "TOPRIGHT", -7, -146)
        itemBar:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -7, 24)
        itemBar:SetWidth(14)
        itemBar:SetAlpha(0.68)
    end

    frame.itemEmpty = itemsChild:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.itemEmpty:SetPoint("TOP", itemsChild, "TOP", 0, -70)
    frame.itemEmpty:SetWidth(540)
    frame.itemEmpty:SetJustifyH("CENTER")
    SetTextColor(frame.itemEmpty, COLORS.dim)


    -- Transfer is a full workspace inside this frame, not a floating modal.
    -- This deliberately avoids Dewdrop, UIDropDownMenu, popup catchers and
    -- cross-strata click interception on the 3.3.5 client.
    local transferPage = CreateFrame("Frame", nil, frame)
    transferPage:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -73)
    transferPage:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 10)
    transferPage:Hide()
    frame.transferPage = transferPage

    transferPage.topbar = CreateFrame("Frame", nil, transferPage)
    SetBackdrop(transferPage.topbar, COLORS.panel, COLORS.borderSoft)
    AddGradient(transferPage.topbar, 0.18, 0.02)
    transferPage.topbar.title = MakeLabel(transferPage.topbar, "Wishlist Transfer", "GameFontNormal", 12, -10, 260, COLORS.accent)
    transferPage.topbar.subtitle = MakeLabel(transferPage.topbar, "Choose source, destination and copy behavior without leaving the Wishlist workspace.", "GameFontHighlightSmall", 12, -28, 560, COLORS.muted)
    transferPage.backButton = MakeButton(transferPage.topbar, "Back to Wishlists", 128, 27, function()
        SetWorkspaceMode("wishlist")
        AtlasLoot_StandaloneWishlist_Refresh()
    end)
    transferPage.backButton:SetPoint("RIGHT", transferPage.topbar, "RIGHT", -10, 0)

    transferPage.sourceCard = CreateFrame("Frame", nil, transferPage)
    SetBackdrop(transferPage.sourceCard, COLORS.panel, COLORS.borderSoft)
    AddGradient(transferPage.sourceCard, 0.12, 0.01)
    MakeLabel(transferPage.sourceCard, "Source", "GameFontNormal", 12, -10, 160, COLORS.accent)
    MakeLabel(transferPage.sourceCard, "Character", "GameFontHighlightSmall", 12, -32, 140, COLORS.muted)
    transferPage.sourceWishlistLabel = MakeLabel(transferPage.sourceCard, "Source wishlist", "GameFontHighlightSmall", 12, -104, 180, COLORS.muted)
    transferPage.sourceWishlistHint = transferPage.sourceCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    transferPage.sourceWishlistHint:SetPoint("BOTTOMLEFT", transferPage.sourceCard, "BOTTOMLEFT", 12, 8)
    transferPage.sourceWishlistHint:SetPoint("BOTTOMRIGHT", transferPage.sourceCard, "BOTTOMRIGHT", -12, 8)
    transferPage.sourceWishlistHint:SetJustifyH("LEFT")
    SetTextColor(transferPage.sourceWishlistHint, COLORS.dim)

    transferPage.destCard = CreateFrame("Frame", nil, transferPage)
    SetBackdrop(transferPage.destCard, COLORS.panel, COLORS.borderSoft)
    AddGradient(transferPage.destCard, 0.12, 0.01)
    MakeLabel(transferPage.destCard, "Destination", "GameFontNormal", 12, -10, 180, COLORS.accent)
    MakeLabel(transferPage.destCard, "Character", "GameFontHighlightSmall", 12, -32, 140, COLORS.muted)
    transferPage.destSummary = transferPage.destCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    transferPage.destSummary:SetPoint("BOTTOMLEFT", transferPage.destCard, "BOTTOMLEFT", 12, 10)
    transferPage.destSummary:SetJustifyH("LEFT")
    SetTextColor(transferPage.destSummary, COLORS.dim)

    transferPage.sourceList = CreateTransferList(transferPage.sourceCard, function(entry)
        AtlasLoot_WishlistTransferSet("source", entry.key)
    end)
    transferPage.destList = CreateTransferList(transferPage.destCard, function(entry)
        AtlasLoot_WishlistTransferSet("dest", entry.key)
    end)
    transferPage.sourceWishlistList = CreateTransferList(transferPage.sourceCard, function(entry)
        AtlasLoot_WishlistTransferSet("wishlist", entry.key)
    end)

    transferPage.controlsCard = CreateFrame("Frame", nil, transferPage)
    SetBackdrop(transferPage.controlsCard, COLORS.panel, COLORS.borderSoft)
    AddGradient(transferPage.controlsCard, 0.10, 0.01)
    transferPage.scopeGroup = CreateTransferSegmentGroup(transferPage.controlsCard, "Transfer scope", {
        { text = "All wishlists", value = "all" },
        { text = "Selected only", value = "one" },
    }, function(value) AtlasLoot_WishlistTransferSet("scope", value) end)
    transferPage.modeGroup = CreateTransferSegmentGroup(transferPage.controlsCard, "Copy contents", {
        { text = "Folders only", value = "folders" },
        { text = "Folders + Items", value = "items" },
    }, function(value) AtlasLoot_WishlistTransferSet("mode", value) end)
    transferPage.conflictGroup = CreateTransferSegmentGroup(transferPage.controlsCard, "If name exists", {
        { text = "Create copy", value = "copy" },
        { text = "Replace", value = "replace" },
        { text = "Skip", value = "skip" },
    }, function(value) AtlasLoot_WishlistTransferSet("conflict", value) end)

    transferPage.previewCard = CreateFrame("Frame", nil, transferPage)
    SetBackdrop(transferPage.previewCard, COLORS.bgSoft, COLORS.borderSoft)
    transferPage.previewTitle = MakeLabel(transferPage.previewCard, "Transfer preview", "GameFontNormalSmall", 12, -10, 160, COLORS.accent)
    transferPage.previewText = transferPage.previewCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    transferPage.previewText:SetPoint("TOPLEFT", transferPage.previewCard, "TOPLEFT", 12, -30)
    transferPage.previewText:SetHeight(32)
    transferPage.previewText:SetJustifyH("LEFT")
    transferPage.previewText:SetJustifyV("TOP")
    transferPage.previewButton = MakeButton(transferPage.previewCard, "Preview in Chat", 118, 28, function()
        if AtlasLoot_WishlistTransferPreviewToChat then AtlasLoot_WishlistTransferPreviewToChat() end
    end)
    transferPage.previewButton:SetPoint("RIGHT", transferPage.previewCard, "RIGHT", -126, 0)
    transferPage.transferButton = MakeButton(transferPage.previewCard, "Transfer", 106, 28, function()
        if not AtlasLoot_WishlistTransferExecute then return end
        local result, err = AtlasLoot_WishlistTransferExecute()
        if result then
            transferPage.previewText:SetText("Transfer complete: "..tostring(result.copied or 0).." copied, "..tostring(result.replaced or 0).." replaced, "..tostring(result.skipped or 0).." skipped.")
            transferPage.previewText:SetTextColor(unpackColor(COLORS.green))
        elseif err then
            transferPage.previewText:SetText(err)
            transferPage.previewText:SetTextColor(unpackColor(COLORS.red))
        end
    end)
    transferPage.transferButton:SetPoint("RIGHT", transferPage.previewCard, "RIGHT", -10, 0)
    AddTooltip(transferPage.previewButton, "Preview", "Print the current transfer plan to chat without changing any Wishlist data.")
    AddTooltip(transferPage.transferButton, "Transfer", "Execute the transfer using the selections above.")

    local resizeGrip = CreateFrame("Button", nil, frame)
    resizeGrip:SetWidth(20)
    resizeGrip:SetHeight(20)
    resizeGrip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resizeGrip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resizeGrip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    resizeGrip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
    frame.resizeGrip = resizeGrip
    resizeGrip:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            CancelPendingLayout(frame)
            frame:StartSizing("BOTTOMRIGHT")
        end
    end)
    resizeGrip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        CancelPendingLayout(frame)
        ApplyLayout(frame)
        SavePosition(frame)
    end)
    AddTooltip(resizeGrip, "Resize Wishlist", "Drag this corner to resize the Wishlist workspace.")

    table.insert(UISpecialFrames, "AtlasLootStandaloneWishlistFrame")
    RestorePosition(frame)
    ApplyLayout(frame)
    return frame
end

function AtlasLoot_StandaloneWishlist_Show(owner, key, shared)
    WL.workspace = "wishlist"
    local frame = Initialize()
    if not frame then return end
    if owner and key then
        WL.selectedOwner = owner
        WL.selectedKey = key
        WL.selectedShared = shared and true or false
    end
    SetWorkspaceMode("wishlist")
    frame:Show()
    frame:Raise()
    AtlasLoot_StandaloneWishlist_Refresh()
    return frame
end

function AtlasLoot_StandaloneWishlist_ShowTransfer()
    WL.workspace = "transfer"
    local frame = Initialize()
    if not frame then return nil end
    SetWorkspaceMode("transfer")
    frame:Show()
    frame:Raise()
    RefreshTransfer()
    return frame
end

function AtlasLoot_StandaloneWishlist_Toggle(owner, key, shared)
    local frame = Initialize()
    if not frame then return end
    if frame:IsShown() and WL.workspace == "wishlist" then
        frame:Hide()
    else
        WL.workspace = "wishlist"
        if owner and key then
            WL.selectedOwner = owner
            WL.selectedKey = key
            WL.selectedShared = shared and true or false
        end
        SetWorkspaceMode("wishlist")
        frame:Show()
        frame:Raise()
        AtlasLoot_StandaloneWishlist_Refresh()
    end
end

