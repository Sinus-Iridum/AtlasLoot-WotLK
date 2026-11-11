--[[
File containing functions related to the wish list.

Functions:
AtlasLoot_ShowWishList()
AtlasLoot_AddToWishlist(itemID, itemTexture, itemName, lootPage, sourcePage)
AtlasLoot_DeleteFromWishList(itemID)
AtlasLoot_WishListSort()
AtlasLoot_WishListSortCheck(temp1, temp2)
local RecursiveSearchZoneName(dataTable, zoneID)
AtlasLoot_GetWishListSubheading(dataID)
AtlasLoot_CategorizeWishList(wlTable)
AtlasLoot_GetWishListPage(page)
AtlasLoot_WishListCheck(itemID, all)
AtlasLoot_GetWishLists([playerName])
AtlasLoot_CheckWishlistItem(itemID ,[playerName ,[wishlist] ])
AtlasLoot_InstallWishlistTooltipHook()

<local> ClearLines()
<local> AddWishListOptions(parrent,name,icon,xxx,tabname,tab2)
<local> AddTexture(par, num)
AtlasLoot_RefreshWishlists()
AtlasLoot_CreateWishlistOptions()
]]

local AL = LibStub("AceLocale-3.0"):GetLocale("AtlasLoot");
local BabbleFaction = AtlasLoot_GetLocaleLibBabble("LibBabble-Faction-3.0")

local ALModule = AtlasLoot:NewModule("WishList", "AceSerializer-3.0", "AceComm-3.0")

AtlasLoot_WishListDrop = AceLibrary("Dewdrop-2.0");

AtlasLoot_WishList = nil;
local currentPage = 1;
local playerUnitName = UnitName("player")
local playerRealmName = (GetRealmName and GetRealmName()) or ""
local function AtlasLoot_WishlistCharacterKey(name, realm)
	if not name or name == "" then return "" end
	if realm and realm ~= "" then return tostring(name).."-"..tostring(realm) end
	return tostring(name)
end
local playerName = AtlasLoot_WishlistCharacterKey(playerUnitName, playerRealmName)
local itemID, itemTexture, itemName, lootPage, sourcePage, lasttyp, xtyp, xarg2, xarg3
local lastWishListtyp, lastWishListarg2, lastWishListarg3
local OptionsLoadet = false

local ShareWishlistPref = "AtlasLootWishlist"

AtlasLootWishList = {}

-- Colours stored for code readability
local GREY = "|cff999999";
local RED = "|cffff0000";
local WHITE = "|cffFFFFFF";
local GREEN = "|cff1eff00";
local PURPLE = "|cff9F3FFF";
local BLUE = "|cff0070dd";
local ORANGE = "|cffFF8400";

--[[
AtlasLoot_ShowWishList()
Displays the WishList
]]
function AtlasLoot_ShowWishList()
	if lastWishListtyp == "addOwn" then
		AtlasLoot_ShowItemsFrame("WishList", "WishListPage"..currentPage, AtlasLootWishList["Own"][playerName][lastWishListarg2]["info"][1], pFrame);
	elseif lastWishListtyp == "addOther" then
		AtlasLoot_ShowItemsFrame("WishList", "WishListPage"..currentPage, AtlasLootWishList["Own"][lastWishListarg2][lastWishListarg3]["info"][1], pFrame);
	elseif lastWishListtyp == "addShared" then
		AtlasLoot_ShowItemsFrame("WishList", "WishListPage"..currentPage, AtlasLootWishList["Shared"][lastWishListarg2][lastWishListarg3]["info"][1], pFrame);
	end
end

--[[
CheckTable(tab)
Check tables for content
]]	
local function CheckTable(tab)
	for k,v in pairs(tab) do
		if k then
			return true
		end
	end
	return false
end


--[[
AtlasLoot Wishlist Reorder Patch
Keeps wishlist display deterministic and allows wishlist rows to be moved up/down.
]]
local function AtlasLoot_WishlistMessage(msg)
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage(RED..AL["AtlasLoot"]..": "..WHITE..msg)
	end
end

local function AtlasLoot_WishlistSortedKeys(tab)
	local numericKeys = {}
	local stringKeys = {}
	local out = {}
	if type(tab) ~= "table" then return out end
	for k,v in pairs(tab) do
		if type(v) == "table" and v["info"] then
			if tonumber(k) then
				table.insert(numericKeys, k)
			else
				table.insert(stringKeys, k)
			end
		end
	end
	table.sort(numericKeys, function(a,b) return tonumber(a) < tonumber(b) end)
	table.sort(stringKeys, function(a,b) return tostring(a) < tostring(b) end)
	for _,k in ipairs(numericKeys) do table.insert(out, k) end
	for _,k in ipairs(stringKeys) do table.insert(out, k) end
	return out
end

local function AtlasLoot_GetWishlistContainer(shared, owner)
	if shared then
		if AtlasLootWishList and AtlasLootWishList["Shared"] and AtlasLootWishList["Shared"][owner] then
			return AtlasLootWishList["Shared"][owner]
		end
	else
		if AtlasLootWishList and AtlasLootWishList["Own"] and AtlasLootWishList["Own"][owner] then
			return AtlasLootWishList["Own"][owner]
		end
	end
	return nil
end

local function AtlasLoot_MoveWishlist(container, key, direction)
	if type(container) ~= "table" or not container[key] then return false end
	local keys = AtlasLoot_WishlistSortedKeys(container)
	local pos = nil
	for i,k in ipairs(keys) do
		if k == key then
			pos = i
			break
		end
	end
	if not pos then return false end
	local target = pos + direction
	if target < 1 or target > #keys then return false end
	local otherKey = keys[target]
	container[key], container[otherKey] = container[otherKey], container[key]
	AtlasLoot_RefreshWishlists()
	return true
end


--[[
AtlasLoot Wishlist Transfer Panel Patch
Copies wishlist folders, or folders plus their items, between saved character wishlist profiles.
]]
local AtlasLoot_WishlistTransferSource = playerName
local AtlasLoot_WishlistTransferDest = playerName
local AtlasLoot_WishlistTransferScope = "all"
local AtlasLoot_WishlistTransferMode = "items"
local AtlasLoot_WishlistTransferConflict = "copy"
local AtlasLoot_WishlistTransferWishlist = nil

local function AtlasLoot_WishlistDeepCopy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for k,v in pairs(value) do
		copy[AtlasLoot_WishlistDeepCopy(k)] = AtlasLoot_WishlistDeepCopy(v)
	end
	return copy
end

local function AtlasLoot_WishlistOwn()
	if not AtlasLootWishList then AtlasLootWishList = {} end
	if not AtlasLootWishList["Own"] then AtlasLootWishList["Own"] = {} end
	return AtlasLootWishList["Own"]
end

local function AtlasLoot_WishlistGetCharacters()
	local names = {}
	local seen = {}
	local own = AtlasLoot_WishlistOwn()
	if playerName and not seen[playerName] then
		table.insert(names, playerName)
		seen[playerName] = true
	end
	for name,_ in pairs(own) do
		if type(name) == "string" and not seen[name] then
			table.insert(names, name)
			seen[name] = true
		end
	end
	table.sort(names, function(a,b)
		if a == playerName then return true end
		if b == playerName then return false end
		return tostring(a) < tostring(b)
	end)
	return names
end

local function AtlasLoot_WishlistGetFirstCharacter()
	local names = AtlasLoot_WishlistGetCharacters()
	return names[1] or playerName
end

local function AtlasLoot_WishlistListName(list)
	if type(list) == "table" and type(list["info"]) == "table" and list["info"][1] and list["info"][1] ~= "" then
		return tostring(list["info"][1])
	end
	return "Wishlist"
end

local function AtlasLoot_WishlistListIcon(list)
	if type(list) == "table" and type(list["info"]) == "table" and list["info"][3] and list["info"][3] ~= "" then
		return list["info"][3]
	end
	return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function AtlasLoot_WishlistFindByName(container, name)
	if type(container) ~= "table" then return nil end
	for _,key in ipairs(AtlasLoot_WishlistSortedKeys(container)) do
		if container[key] and AtlasLoot_WishlistListName(container[key]) == name then
			return key
		end
	end
	return nil
end

local function AtlasLoot_WishlistNextKey(container)
	local max = 0
	if type(container) == "table" then
		for k,_ in pairs(container) do
			local n = tonumber(k)
			if n and n > max then max = n end
		end
	end
	return max + 1
end

--[[
AtlasLoot Wishlist maintenance helpers
- Realm-aware current-character key migration (non-destructive and idempotent)
- Lazy itemID -> wishlist membership index used by tooltip/public lookup code
]]
local AtlasLoot_WishlistItemIndex = {}
local AtlasLoot_WishlistItemIndexDirty = true

local function AtlasLoot_WishlistMarkIndexDirty()
	AtlasLoot_WishlistItemIndexDirty = true
end

local function AtlasLoot_WishlistResolveOwnerKey(name)
	if not name then return nil end
	local own = AtlasLootWishList and AtlasLootWishList["Own"]
	if own and own[name] then return name end
	if name == playerUnitName and own and own[playerName] then return playerName end

	-- Legacy/public callers may still provide a short character name. Resolve it
	-- only when exactly one realm-aware owner matches; otherwise keep it
	-- unresolved rather than guessing between same-named characters.
	if own and type(name) == "string" and not string.find(name, "-", 1, true) then
		local prefix = name.."-"
		local match = nil
		for owner,_ in pairs(own) do
			if type(owner) == "string" and string.sub(owner, 1, string.len(prefix)) == prefix then
				if match then return name end
				match = owner
			end
		end
		if match then return match end
	end
	return name
end

local function AtlasLoot_WishlistDisplayOwner(owner)
	if owner == playerName and playerUnitName and playerUnitName ~= "" then
		return playerUnitName
	end
	return tostring(owner or "?")
end

local function AtlasLoot_WishlistIsSelfName(name)
	if not name then return false end
	local lowered = string.lower(tostring(name))
	return lowered == string.lower(tostring(playerUnitName or "")) or lowered == string.lower(tostring(playerName or ""))
end

local function AtlasLoot_WishlistRebuildIndex()
	local index = {}
	local own = AtlasLootWishList and AtlasLootWishList["Own"]
	if type(own) == "table" then
		for owner, lists in pairs(own) do
			if type(lists) == "table" then
				for _, listKey in ipairs(AtlasLoot_WishlistSortedKeys(lists)) do
					local list = lists[listKey]
					if type(list) == "table" and type(list["info"]) == "table" then
						local listName = AtlasLoot_WishlistListName(list)
						for _, item in ipairs(list) do
							if type(item) == "table" then
								local indexedID = tonumber(item[2]) or item[2]
								if indexedID then
									if not index[indexedID] then index[indexedID] = {} end
									table.insert(index[indexedID], { owner, listName })
								end
							end
						end
					end
				end
			end
		end
	end
	AtlasLoot_WishlistItemIndex = index
	AtlasLoot_WishlistItemIndexDirty = false
end

local function AtlasLoot_WishlistEnsureIndex()
	if AtlasLoot_WishlistItemIndexDirty then
		AtlasLoot_WishlistRebuildIndex()
	end
	return AtlasLoot_WishlistItemIndex
end

local function AtlasLoot_WishlistMergeLegacyContainer(destination, legacy)
	if type(destination) ~= "table" then destination = {} end
	if type(legacy) ~= "table" then return destination end
	for _, key in ipairs(AtlasLoot_WishlistSortedKeys(legacy)) do
		destination[AtlasLoot_WishlistNextKey(destination)] = legacy[key]
	end
	return destination
end

local function AtlasLoot_WishlistMigrateCurrentCharacter()
	if not AtlasLootWishList then AtlasLootWishList = {} end
	if not AtlasLootWishList["Own"] then AtlasLootWishList["Own"] = {} end
	if not AtlasLootWishList["Options"] then AtlasLootWishList["Options"] = {} end

	local legacyKey = playerUnitName
	local currentKey = playerName
	if legacyKey and legacyKey ~= "" and currentKey and currentKey ~= "" and legacyKey ~= currentKey then
		local own = AtlasLootWishList["Own"]
		if own[legacyKey] then
			if own[currentKey] then
				own[currentKey] = AtlasLoot_WishlistMergeLegacyContainer(own[currentKey], own[legacyKey])
			else
				own[currentKey] = own[legacyKey]
			end
			own[legacyKey] = nil
		end

		local options = AtlasLootWishList["Options"]
		if options[legacyKey] then
			if not options[currentKey] then options[currentKey] = {} end
			for k,v in pairs(options[legacyKey]) do
				if options[currentKey][k] == nil then options[currentKey][k] = v end
			end
			options[legacyKey] = nil
		end

		for _, lists in pairs(own) do
			if type(lists) == "table" then
				for _, listKey in ipairs(AtlasLoot_WishlistSortedKeys(lists)) do
					local info = lists[listKey] and lists[listKey]["info"]
					if type(info) == "table" then
						if type(info[2]) ~= "table" then info[2] = {} end
						if info[2][legacyKey] ~= nil and info[2][currentKey] == nil then
							info[2][currentKey] = info[2][legacyKey]
						end
						info[2][legacyKey] = nil
					end
				end
			end
		end
	end

	AtlasLootWishList["_ForkSchemaVersion"] = 2
	AtlasLoot_WishlistMarkIndexDirty()
end

local function AtlasLoot_WishlistKeyForCopy(container, preferred)
	-- Always append transferred lists. Reusing a numeric hole from the source can
	-- unexpectedly insert a copied list into the middle of the destination.
	return AtlasLoot_WishlistNextKey(container)
end

local function AtlasLoot_WishlistNameExists(container, name)
	return AtlasLoot_WishlistFindByName(container, name) ~= nil
end

local function AtlasLoot_WishlistUniqueCopyName(container, originalName)
	local base = originalName or "Wishlist"
	local candidate = base.." (Copy)"
	if not AtlasLoot_WishlistNameExists(container, candidate) then return candidate end
	local i = 2
	while AtlasLoot_WishlistNameExists(container, base.." (Copy "..i..")") do
		i = i + 1
	end
	return base.." (Copy "..i..")"
end

local function AtlasLoot_WishlistBuildCopy(srcList, destName, includeItems, overrideName)
	local dst = {}
	local name = overrideName or AtlasLoot_WishlistListName(srcList)
	local icon = AtlasLoot_WishlistListIcon(srcList)
	dst["info"] = { name, { [destName] = false }, icon }
	if includeItems and type(srcList) == "table" then
		for i,item in ipairs(srcList) do
			dst[i] = AtlasLoot_WishlistDeepCopy(item)
		end
	end
	return dst
end

local function AtlasLoot_WishlistTransferLabel(value, kind)
	if kind == "scope" then
		if value == "one" then return "Selected wishlist only" end
		return "All wishlists"
	elseif kind == "mode" then
		if value == "folders" then return "Folders only" end
		return "Folders + Items"
	elseif kind == "conflict" then
		if value == "replace" then return "Replace existing" end
		if value == "skip" then return "Skip existing" end
		return "Create copy"
	end
	return tostring(value or "")
end

local function AtlasLoot_WishlistTransferCountItems(list)
	local count = 0
	if type(list) == "table" then
		for _,_ in ipairs(list) do count = count + 1 end
	end
	return count
end

local function AtlasLoot_WishlistTransferRefresh()
    local own = AtlasLoot_WishlistOwn()
    if not AtlasLoot_WishlistTransferSource or not own[AtlasLoot_WishlistTransferSource] then
        AtlasLoot_WishlistTransferSource = AtlasLoot_WishlistGetFirstCharacter()
        AtlasLoot_WishlistTransferWishlist = nil
    end
    if not AtlasLoot_WishlistTransferDest or not own[AtlasLoot_WishlistTransferDest] then
        AtlasLoot_WishlistTransferDest = AtlasLoot_WishlistGetFirstCharacter()
    end

    local src = own[AtlasLoot_WishlistTransferSource]
    if AtlasLoot_WishlistTransferScope == "one" then
        if not src or not AtlasLoot_WishlistTransferWishlist or not src[AtlasLoot_WishlistTransferWishlist] then
            local keys = AtlasLoot_WishlistSortedKeys(src)
            AtlasLoot_WishlistTransferWishlist = keys[1]
        end
    elseif src and AtlasLoot_WishlistTransferWishlist and not src[AtlasLoot_WishlistTransferWishlist] then
        AtlasLoot_WishlistTransferWishlist = nil
    end
end

local function AtlasLoot_WishlistTransferPlan()
    local own = AtlasLoot_WishlistOwn()
    local src = own[AtlasLoot_WishlistTransferSource]
    local dst = own[AtlasLoot_WishlistTransferDest]
    if type(src) ~= "table" then return nil, "Select a valid source character." end
    if type(dst) ~= "table" then return nil, "Select a valid destination character." end
    if AtlasLoot_WishlistTransferSource == AtlasLoot_WishlistTransferDest then return nil, "Source and destination must be different." end
    local keys = {}
    if AtlasLoot_WishlistTransferScope == "one" then
        if not AtlasLoot_WishlistTransferWishlist or not src[AtlasLoot_WishlistTransferWishlist] then return nil, "Select a source wishlist." end
        table.insert(keys, AtlasLoot_WishlistTransferWishlist)
    else
        keys = AtlasLoot_WishlistSortedKeys(src)
    end
    if #keys < 1 then return nil, "Source has no wishlists to copy." end
    local plan = { keys = keys, copied = 0, replaced = 0, skipped = 0, conflicts = 0, items = 0 }
    for _,key in ipairs(keys) do
        local list = src[key]
        if type(list) == "table" and list["info"] then
            local name = AtlasLoot_WishlistListName(list)
            local existing = AtlasLoot_WishlistFindByName(dst, name)
            if existing then
                plan.conflicts = plan.conflicts + 1
                if AtlasLoot_WishlistTransferConflict == "skip" then
                    plan.skipped = plan.skipped + 1
                elseif AtlasLoot_WishlistTransferConflict == "replace" then
                    plan.replaced = plan.replaced + 1
                    plan.copied = plan.copied + 1
                else
                    plan.copied = plan.copied + 1
                end
            else
                plan.copied = plan.copied + 1
            end
            if AtlasLoot_WishlistTransferMode == "items" and (not existing or AtlasLoot_WishlistTransferConflict ~= "skip") then
                plan.items = plan.items + AtlasLoot_WishlistTransferCountItems(list)
            end
        end
    end
    return plan, nil
end

local function AtlasLoot_WishlistTransferRun()
    AtlasLoot_WishlistTransferRefresh()
    local plan, err = AtlasLoot_WishlistTransferPlan()
    if err then return nil, err end
    local own = AtlasLoot_WishlistOwn()
    local src = own[AtlasLoot_WishlistTransferSource]
    local dst = own[AtlasLoot_WishlistTransferDest]
    local includeItems = (AtlasLoot_WishlistTransferMode == "items")
    local copied, replaced, skipped = 0, 0, 0
    for _,key in ipairs(plan.keys) do
        local list = src[key]
        if type(list) == "table" and list["info"] then
            local name = AtlasLoot_WishlistListName(list)
            local existing = AtlasLoot_WishlistFindByName(dst, name)
            if existing then
                if AtlasLoot_WishlistTransferConflict == "skip" then
                    skipped = skipped + 1
                elseif AtlasLoot_WishlistTransferConflict == "replace" then
                    dst[existing] = AtlasLoot_WishlistBuildCopy(list, AtlasLoot_WishlistTransferDest, includeItems, name)
                    copied = copied + 1
                    replaced = replaced + 1
                else
                    local copyName = AtlasLoot_WishlistUniqueCopyName(dst, name)
                    local newKey = AtlasLoot_WishlistNextKey(dst)
                    dst[newKey] = AtlasLoot_WishlistBuildCopy(list, AtlasLoot_WishlistTransferDest, includeItems, copyName)
                    copied = copied + 1
                end
            else
                local newKey = AtlasLoot_WishlistKeyForCopy(dst, key)
                dst[newKey] = AtlasLoot_WishlistBuildCopy(list, AtlasLoot_WishlistTransferDest, includeItems, name)
                copied = copied + 1
            end
        end
    end
    AtlasLoot_WishlistMarkIndexDirty()
    AtlasLoot_RefreshWishlists()
    AtlasLoot_WishlistTransferRefresh()
    return {
        copied = copied,
        replaced = replaced,
        skipped = skipped,
        items = plan.items,
        conflicts = plan.conflicts,
    }, nil
end

-- Public transfer-model API for the standalone Wishlist workspace.  The old
-- floating transfer panel and its popup/dropdown layers were intentionally
-- removed in fork v1.07.000.  Keeping the data engine here lets every caller
-- use the same realm-aware Wishlist state without duplicating SavedVariables.
function AtlasLoot_WishlistTransferGetState()
    AtlasLoot_WishlistTransferRefresh()
    local own = AtlasLoot_WishlistOwn()
    local characters = {}
    for _, owner in ipairs(AtlasLoot_WishlistGetCharacters()) do
        local lists = own[owner]
        local listCount = 0
        local itemCount = 0
        if type(lists) == "table" then
            listCount = #AtlasLoot_WishlistSortedKeys(lists)
            for _, key in ipairs(AtlasLoot_WishlistSortedKeys(lists)) do
                itemCount = itemCount + AtlasLoot_WishlistTransferCountItems(lists[key])
            end
        end
        table.insert(characters, {
            key = owner,
            label = AtlasLoot_WishlistDisplayOwner(owner),
            lists = listCount,
            items = itemCount,
        })
    end

    local sourceWishlists = {}
    local sourceLists = own[AtlasLoot_WishlistTransferSource]
    if type(sourceLists) == "table" then
        for _, key in ipairs(AtlasLoot_WishlistSortedKeys(sourceLists)) do
            local list = sourceLists[key]
            table.insert(sourceWishlists, {
                key = key,
                label = AtlasLoot_WishlistListName(list),
                icon = AtlasLoot_WishlistListIcon(list),
                items = AtlasLoot_WishlistTransferCountItems(list),
            })
        end
    end

    local destLists = own[AtlasLoot_WishlistTransferDest]
    local destListCount = type(destLists) == "table" and #AtlasLoot_WishlistSortedKeys(destLists) or 0
    local destItemCount = 0
    if type(destLists) == "table" then
        for _, key in ipairs(AtlasLoot_WishlistSortedKeys(destLists)) do
            destItemCount = destItemCount + AtlasLoot_WishlistTransferCountItems(destLists[key])
        end
    end

    return {
        source = AtlasLoot_WishlistTransferSource,
        dest = AtlasLoot_WishlistTransferDest,
        scope = AtlasLoot_WishlistTransferScope,
        mode = AtlasLoot_WishlistTransferMode,
        conflict = AtlasLoot_WishlistTransferConflict,
        wishlist = AtlasLoot_WishlistTransferWishlist,
        characters = characters,
        sourceWishlists = sourceWishlists,
        destLists = destListCount,
        destItems = destItemCount,
        scopeLabel = AtlasLoot_WishlistTransferLabel(AtlasLoot_WishlistTransferScope, "scope"),
        modeLabel = AtlasLoot_WishlistTransferLabel(AtlasLoot_WishlistTransferMode, "mode"),
        conflictLabel = AtlasLoot_WishlistTransferLabel(AtlasLoot_WishlistTransferConflict, "conflict"),
    }
end

function AtlasLoot_WishlistTransferSet(kind, value)
    local own = AtlasLoot_WishlistOwn()
    if kind == "source" then
        if not value or type(own[value]) ~= "table" then return false end
        AtlasLoot_WishlistTransferSource = value
        AtlasLoot_WishlistTransferWishlist = nil
    elseif kind == "dest" then
        if not value or type(own[value]) ~= "table" then return false end
        AtlasLoot_WishlistTransferDest = value
    elseif kind == "scope" then
        if value ~= "all" and value ~= "one" then return false end
        AtlasLoot_WishlistTransferScope = value
    elseif kind == "mode" then
        if value ~= "folders" and value ~= "items" then return false end
        AtlasLoot_WishlistTransferMode = value
    elseif kind == "conflict" then
        if value ~= "copy" and value ~= "replace" and value ~= "skip" then return false end
        AtlasLoot_WishlistTransferConflict = value
    elseif kind == "wishlist" then
        local src = own[AtlasLoot_WishlistTransferSource]
        if not src or not value or type(src[value]) ~= "table" then return false end
        AtlasLoot_WishlistTransferWishlist = value
    else
        return false
    end
    AtlasLoot_WishlistTransferRefresh()
    if AtlasLoot_StandaloneWishlist_RefreshTransfer then AtlasLoot_StandaloneWishlist_RefreshTransfer() end
    return true
end

function AtlasLoot_WishlistTransferGetPlan()
    AtlasLoot_WishlistTransferRefresh()
    return AtlasLoot_WishlistTransferPlan()
end

function AtlasLoot_WishlistTransferPreviewToChat()
    AtlasLoot_WishlistTransferRefresh()
    local plan, err = AtlasLoot_WishlistTransferPlan()
    if err then
        AtlasLoot_WishlistMessage(err)
        return false, err
    end
    local mode = AtlasLoot_WishlistTransferLabel(AtlasLoot_WishlistTransferMode, "mode")
    local scope = AtlasLoot_WishlistTransferLabel(AtlasLoot_WishlistTransferScope, "scope")
    AtlasLoot_WishlistMessage("Transfer preview: "..scope.." from "..AtlasLoot_WishlistDisplayOwner(AtlasLoot_WishlistTransferSource).." to "..AtlasLoot_WishlistDisplayOwner(AtlasLoot_WishlistTransferDest)..". Mode: "..mode..". Will copy "..plan.copied.." wishlist(s), replace "..plan.replaced..", skip "..plan.skipped..", conflicts "..plan.conflicts..", items "..plan.items..".")
    return true, plan
end

function AtlasLoot_WishlistTransferExecute()
    local result, err = AtlasLoot_WishlistTransferRun()
    if err then
        AtlasLoot_WishlistMessage(err)
        return nil, err
    end
    AtlasLoot_WishlistMessage("Transfer complete: copied "..result.copied.." wishlist(s), replaced "..result.replaced..", skipped "..result.skipped..".")
    if AtlasLoot_StandaloneWishlist_RefreshTransfer then AtlasLoot_StandaloneWishlist_RefreshTransfer() end
    return result, nil
end

--[[
AtlasLoot_WishListAddDropClick(typ, arg2, arg3, arg4)
Add a item too the wishlist or show the selectet wishlist
]]	
function AtlasLoot_WishListAddDropClick(typ, arg2, arg3, arg4)
	if arg4 == true then
		if typ == "addOwn" then
			lastWishListtyp = typ
			lastWishListarg2 = arg2
			AtlasLoot_ShowWishList()
			AtlasLoot_WishListDrop:Close(1)
		elseif typ == "addOther" then
			lastWishListtyp = typ
			lastWishListarg2 = arg2
			lastWishListarg3 = arg3
			AtlasLoot_ShowWishList()
			AtlasLoot_WishListDrop:Close(1)
		elseif typ == "addShared" then
			lastWishListtyp = typ
			lastWishListarg2 = arg2
			lastWishListarg3 = arg3
			AtlasLoot_ShowWishList()
			AtlasLoot_WishListDrop:Close(1)
		end
	else
		xtyp = typ
		xarg2 = arg2
		xarg3 = arg3
		if typ == "addOwn" then
			if AtlasLoot_WishListCheck(itemID) then
				DEFAULT_CHAT_FRAME:AddMessage(BLUE..AL["AtlasLoot"]..": "..AtlasLoot_FixText(itemName)..RED..AL[" already in the WishList!"]..WHITE.." ("..AtlasLootWishList["Own"][playerName][arg2]["info"][1]..")");
				return;
			end

			table.insert(AtlasLootWishList["Own"][playerName][arg2], { 0, itemID, itemTexture, itemName, lootPage, "", "", sourcePage });
			AtlasLoot_WishlistMarkIndexDirty()

			DEFAULT_CHAT_FRAME:AddMessage(RED..AL["AtlasLoot"]..": "..AtlasLoot_FixText(itemName)..GREY..AL[" added to the WishList."]..WHITE.." ("..AtlasLootWishList["Own"][playerName][arg2]["info"][1]..")");
			AtlasLoot_WishList = AtlasLoot_CategorizeWishList(AtlasLootWishList["Own"][playerName][arg2]);

			AtlasLoot_WishListDrop:Close(1)
		elseif typ == "addOther" then
			if AtlasLoot_WishListCheck(itemID) then
				DEFAULT_CHAT_FRAME:AddMessage(BLUE..AL["AtlasLoot"]..": "..AtlasLoot_FixText(itemName)..RED..AL[" already in the WishList!"]..WHITE.." ("..AtlasLootWishList["Own"][arg2][arg3]["info"][1].." - "..arg2..")");
				return;
			end

			table.insert(AtlasLootWishList["Own"][arg2][arg3], { 0, itemID, itemTexture, itemName, lootPage, "", "", sourcePage });
			AtlasLoot_WishlistMarkIndexDirty()

			DEFAULT_CHAT_FRAME:AddMessage(RED..AL["AtlasLoot"]..": "..AtlasLoot_FixText(itemName)..GREY..AL[" added to the WishList."]..WHITE.." ("..AtlasLootWishList["Own"][arg2][arg3]["info"][1].." - "..arg2..")");
			AtlasLoot_WishList = AtlasLoot_CategorizeWishList(AtlasLootWishList["Own"][arg2][arg3]);

			AtlasLoot_WishListDrop:Close(1)
		elseif typ == "addShared" then
			if AtlasLoot_WishListCheck(itemID) then
				DEFAULT_CHAT_FRAME:AddMessage(BLUE..AL["AtlasLoot"]..": "..AtlasLoot_FixText(itemName)..RED..AL[" already in the WishList!"]..WHITE.." ("..AtlasLootWishList["Shared"][arg2][arg3]["info"][1].." - "..arg2..")");
				return;
			end

			table.insert(AtlasLootWishList["Shared"][arg2][arg3], { 0, itemID, itemTexture, itemName, lootPage, "", "", sourcePage });

			DEFAULT_CHAT_FRAME:AddMessage(RED..AL["AtlasLoot"]..": "..AtlasLoot_FixText(itemName)..GREY..AL[" added to the WishList."]..WHITE.." ("..AtlasLootWishList["Shared"][arg2][arg3]["info"][1].." - "..arg2..")");
			AtlasLoot_WishList = AtlasLoot_CategorizeWishList(AtlasLootWishList["Shared"][arg2][arg3]);

			AtlasLoot_WishListDrop:Close(1)
		end
	end
end

--[[
AtlasLoot_ShowWishListDropDown(xitemID, xitemTexture, xitemName, xlootPage, xsourcePage, button, show)
Show the dropdownlist with the wishlists
]]	
function AtlasLoot_ShowWishListDropDown(xitemID, xitemTexture, xitemName, xlootPage, xsourcePage, button, show)
	itemID, itemTexture, itemName, lootPage, sourcePage = xitemID, xitemTexture, xitemName, xlootPage, xsourcePage
	if AtlasLootWishList["Options"][playerName]["UseDefaultWishlist"] == false then
				if AtlasLoot_WishListDrop:IsOpen(button) then
					AtlasLoot_WishListDrop:Close(1);
				else
					local setOptions = function(level, value)
						if level == 1 then
							AtlasLoot_WishListDrop:AddLine(
								"text", AL["Own Wishlists"],
								"tooltipTitle", AL["Own Wishlists"],
								--"tooltipText", "",
								"value", "OwnWishlists",
								"arg1", "1",
								"hasArrow", true,
								"func", AtlasLoot_WishListAddDropClick,
								"notCheckable", true
							);
							AtlasLoot_WishListDrop:AddLine(
								"text", AL["Other Wishlists"],
								"tooltipTitle", AL["Other Wishlists"],
								--"tooltipText", "",
								"value", "OtherWishlists",
								"arg1", "1",
								"hasArrow", true,
								"func", AtlasLoot_WishListAddDropClick,
								"notCheckable", true
							);
							AtlasLoot_WishListDrop:AddLine(
								"text", AL["Shared Wishlists"],
								"tooltipTitle", AL["Shared Wishlists"],
								--"tooltipText", "",
								"value", "SharedWishlists",
								"arg1", "1",
								"hasArrow", true,
								"func", AtlasLoot_WishListAddDropClick,
								"notCheckable", true
							);
							AtlasLoot_WishListDrop:AddLine(
								"text", AL["Options"],
								"func", function() InterfaceOptionsFrame_OpenToCategory(AL["AtlasLoot"]); AtlasLoot_WishListDrop:Close(1) end,
								"notCheckable", true
							);
							AtlasLoot_WishListDrop:AddLine(
								"text", AL["Close"],
								"func", function() AtlasLoot_WishListDrop:Close(1) end,
								"notCheckable", true
							);
						elseif level == 2 then
							if value == "OwnWishlists" then
								for _,k in ipairs(AtlasLoot_WishlistSortedKeys(AtlasLootWishList["Own"][playerName])) do
									AtlasLoot_WishListDrop:AddLine(
										"text", AtlasLootWishList["Own"][playerName][k]["info"][1],
										"tooltipTitle", AtlasLootWishList["Own"][playerName][k]["info"][1],
										"tooltipText", "",
										"func", AtlasLoot_WishListAddDropClick,
										"arg1", "addOwn",
										"arg2", k,
										"arg3", "",
										"arg4", show,
										"notCheckable", true
									);
								end
							elseif value == "OtherWishlists" then
								for k,v in pairs(AtlasLootWishList["Own"]) do
									if k ~= playerName then
										if CheckTable(AtlasLootWishList["Own"][k]) then
											AtlasLoot_WishListDrop:AddLine(
												"text", k,
												"tooltipTitle", k,
												--"tooltipText", "",
												"func", AtlasLoot_WishListAddDropClick,
												"value", k,
												"arg1", "1",
												"hasArrow", true,
												"notCheckable", true
											);
										end
									end
								end
							elseif value == "SharedWishlists" then
								for k,v in pairs(AtlasLootWishList["Shared"]) do
									if k ~= playerName then
										if CheckTable(AtlasLootWishList["Shared"][k]) then
											AtlasLoot_WishListDrop:AddLine(
												"text", k,
												"tooltipTitle", k,
												--"tooltipText", "",
												"func", AtlasLoot_WishListAddDropClick,
												"value", k,
												"arg1", "1",
												"hasArrow", true,
												"notCheckable", true
											);
										end
									end
								end
							end
						elseif level == 3 then
								for k,v in pairs(AtlasLootWishList["Own"]) do
									if value == k then
										for _,i in ipairs(AtlasLoot_WishlistSortedKeys(AtlasLootWishList["Own"][k])) do
											AtlasLoot_WishListDrop:AddLine(
												"text", AtlasLootWishList["Own"][k][i]["info"][1],
												"tooltipTitle", AtlasLootWishList["Own"][k][i]["info"][1],
												"tooltipText", "",
												"func", AtlasLoot_WishListAddDropClick,
												"arg1", "addOther",
												"arg2", k,
												"arg3", i,
												"arg4", show,
												"value", 
												"notCheckable", true
											);
										end
									end
								end
								for k,v in pairs(AtlasLootWishList["Shared"]) do
									if value == k then
										for _,i in ipairs(AtlasLoot_WishlistSortedKeys(AtlasLootWishList["Shared"][k])) do
											AtlasLoot_WishListDrop:AddLine(
												"text", AtlasLootWishList["Shared"][k][i]["info"][1],
												"tooltipTitle", AtlasLootWishList["Shared"][k][i]["info"][1],
												"tooltipText", "",
												"func", AtlasLoot_WishListAddDropClick,
												"arg1", "addShared",
												"arg2", k,
												"arg3", i,
												"arg4", show,
												"value", 
												"notCheckable", true
											);
										end
									end
								end
						end
					end
					AtlasLoot_WishListDrop:Open(button,
						"point", function(parent)
							return "TOPLEFT", "TOPRIGHT";
						end,
						"children", setOptions
					);
				end
	else
		for k,v in pairs(AtlasLootWishList["Own"][playerName]) do
			if AtlasLootWishList["Own"][playerName][k]["info"] then
				if AtlasLootWishList["Own"][playerName][k]["info"][2][playerName] == true then
					AtlasLoot_WishListAddDropClick("addOwn", k, "", show)
					return
				end
			end
		end
		
		for k,v in pairs(AtlasLootWishList["Own"]) do
			if AtlasLootWishList["Own"][k] then
				for i,j in pairs(AtlasLootWishList["Own"][k]) do
					if AtlasLootWishList["Own"][k][i]["info"] then
						if AtlasLootWishList["Own"][k][i]["info"][2][playerName] == true then
							AtlasLoot_WishListAddDropClick("addOther", k, i, show)
							return
						end
					end
				end
			end
		end
		
		DEFAULT_CHAT_FRAME:AddMessage(RED..AL["AtlasLoot"]..": "..AL["Please set a default Wishlist."]);
	end
end

--[[
AtlasLoot_DeleteFromWishList(itemID)
Deletes the specified items from the wishlist
]]	
function AtlasLoot_DeleteFromWishList(itemID)
	if itemID and itemID == 0 then return end
	if lastWishListtyp == "addOwn" then
		for i, v in ipairs(AtlasLootWishList["Own"][playerName][lastWishListarg2]) do
			if v[2] == itemID then
				DEFAULT_CHAT_FRAME:AddMessage(RED..AL["AtlasLoot"]..": "..AtlasLoot_FixText(v[4])..GREY..AL[" deleted from the WishList."]..WHITE.." ("..AtlasLootWishList["Own"][playerName][lastWishListarg2]["info"][1]..")");
				table.remove(AtlasLootWishList["Own"][playerName][lastWishListarg2], i);
				AtlasLoot_WishlistMarkIndexDirty()
				break;
			end
		end
		AtlasLoot_WishList = AtlasLoot_CategorizeWishList(AtlasLootWishList["Own"][playerName][lastWishListarg2])
	elseif lastWishListtyp == "addOther" then
		for i, v in ipairs(AtlasLootWishList["Own"][lastWishListarg2][lastWishListarg3]) do
			if v[2] == itemID then
				DEFAULT_CHAT_FRAME:AddMessage(RED..AL["AtlasLoot"]..": "..AtlasLoot_FixText(v[4])..GREY..AL[" deleted from the WishList."]..WHITE.." ("..AtlasLootWishList["Own"][lastWishListarg2][lastWishListarg3]["info"][1].." - "..lastWishListarg2..")");
				table.remove(AtlasLootWishList["Own"][lastWishListarg2][lastWishListarg3], i);
				AtlasLoot_WishlistMarkIndexDirty()
				break;
			end
		end
		AtlasLoot_WishList = AtlasLoot_CategorizeWishList(AtlasLootWishList["Own"][lastWishListarg2][lastWishListarg3])	
	elseif lastWishListtyp == "addShared" then
		for i, v in ipairs(AtlasLootWishList["Shared"][lastWishListarg2][lastWishListarg3]) do
			if v[2] == itemID then
				DEFAULT_CHAT_FRAME:AddMessage(RED..AL["AtlasLoot"]..": "..AtlasLoot_FixText(v[4])..GREY..AL[" deleted from the WishList."]..WHITE.." ("..AtlasLootWishList["Shared"][lastWishListarg2][lastWishListarg3]["info"][1].." - "..lastWishListarg2..")");
				table.remove(AtlasLootWishList["Shared"][lastWishListarg2][lastWishListarg3], i);
				break;
			end
		end
		AtlasLoot_WishList = AtlasLoot_CategorizeWishList(AtlasLootWishList["Shared"][lastWishListarg2][lastWishListarg3])
	end
	AtlasLootItemsFrame:Hide();
	AtlasLoot_ShowWishList()
end

--[[
AtlasLoot_WishListSort()
Sorts the Wishlist
]]
function AtlasLoot_WishListSort()

	local j=0;
	local P=2;
	local temp={};
	local check=false;

	while(P<31) do
		temp=AtlasLootCharDB["WishList"][P];
		j=P;
		check=AtlasLoot_WishListSortCheck(AtlasLootCharDB["WishList"][j-1], temp);
		while((j>1) and check) do
			AtlasLootCharDB["WishList"][j] = AtlasLootCharDB["WishList"][j-1];
			j=j-1;
			check=AtlasLoot_WishListSortCheck(AtlasLootCharDB["WishList"][j-1], temp);
		end
		AtlasLootCharDB["WishList"][j]=temp;
		P=P+1;
	end

end

--[[
AtlasLoot_WishListSortCheck(temp1, temp2)
Checks if temp1 > temp2
Sorts by rarity, then alphabetically.
]]
function AtlasLoot_WishListSortCheck(temp1, temp2)
	if (temp1 == nil) then
		return false;
	elseif (temp2 == nil) then
		return false;
	end
	if temp2[2] == 0 then
		return false;
	elseif temp1[2] == 0 then
		return true;
	else
		local prefix1=string.lower(string.sub(temp1[4], 1, 10));
		local prefix2=string.lower(string.sub(temp2[4], 1, 10));
		if prefix1 ~= prefix2 then
			if prefix1 == "|cffff0000" then
				return false;
			elseif (prefix1 == "|cffff8000") and (prefix2 ~= "|cffff0000") then
				return false;
			elseif (prefix1 == "|cffa335ee") then
				if (prefix2 == "|cffff8000") or (prefix2 == "|cffff0000") then
					return true;
				else
					return false;
				end
			elseif (prefix1 == "|cff0070dd") then
				if (prefix2 == "|cffa335ee") or (prefix2 == "|cffff8000") or (prefix2 == "|cffff0000") then
					return true;
				else
					return false;
				end
			elseif (prefix1 == "|cff1eff00") then
				if (prefix2 == "|cffffffff") or (prefix2 == "|cff9d9d9d") then
					return false;
				else
					return true;
				end
			elseif (prefix1 == "|cff9d9d9d") then
				return true;
			elseif (prefix1 == "|cffffffff") and (prefix2~="|cff9d9d9d") then
				return true;
			else
				return false;
			end
		else
			if(temp1[4] > temp2[4]) then
				return true;
			else
				return false;
			end
		end
	end
end

--[[
local RecursiveSearchZoneName(dataTable, zoneID):
A recursive function iterate AtlasLoot_DewDropDown table for the zone name
]]
local function RecursiveSearchZoneName(dataTable, zoneID)
	if(dataTable[2] == zoneID) then
		if dataTable[1] == BabbleFaction["Alliance"] or dataTable[1] == BabbleFaction["Horde"] then
			return dataTable[4];
		else
			return dataTable[1];
		end
	end
	for _, v in pairs(dataTable) do
		if type(v) == "table" then
			local result = RecursiveSearchZoneName(v, zoneID);
			if result then return result end
		end
	end
end

--[[
AtlasLoot_GetWishListSubheading(dataID):
Iterating through dropdown data tables to search backward for zone name with specified dataID
]]
function AtlasLoot_GetWishListSubheading(dataID)
	if not AtlasLoot_DewDropDown or not AtlasLoot_DewDropDown_SubTables then return end
	local zoneID, ret
	for subKey, subTable in pairs(AtlasLoot_DewDropDown_SubTables) do
		for _, t in ipairs(subTable) do
			if t[2] == dataID then
				zoneID = subKey;
				break;
			end
		end
		if zoneID then break end
	end
	if zoneID then
		return RecursiveSearchZoneName(AtlasLoot_DewDropDown, zoneID or dataID);
	else
		if AtlasLoot_TableNames[dataID] then
			zoneID = AtlasLoot_TableNames[dataID][1]
		end
		return zoneID
	end
end

--[[
AtlasLoot_CategorizeWishList(wlTable):
Group items with zone/event name etc, and format them by adding subheadings and empty lines
This function returns a single table with all items, use AtlasLoot_GetWishListPage to split it
wlTable: is AtlasLootCharDB["WishList"], parameterized for flexible
]]
function AtlasLoot_CategorizeWishList(wlTable)
	local subheadings, categories, result = {}, {}, {};

	for _, v in pairs(wlTable) do
		if v[8] and v[8] ~= "" then
			local dataID = strsplit("|", v[8]);
			-- Build subheading table
			if not subheadings[dataID] then
				-- Heroic handling
				local HeroicCheck=string.sub(dataID, string.len(dataID)-10, string.len(dataID));
				local NonHeroicdataID=string.sub(dataID, 1, string.len(dataID)-6);
				local BigraidCheck=string.sub(dataID, string.len(dataID)-4, string.len(dataID));
				
				if BigraidCheck == "25Man" or HeroicCheck == "25ManHEROIC" then
					HeroicCheck=string.sub(dataID, string.len(dataID)-10, string.len(dataID));
					NonHeroicdataID=string.sub(dataID, 1, string.len(dataID)-11);
				else
					HeroicCheck=string.sub(dataID, string.len(dataID)-5, string.len(dataID));
					NonHeroicdataID=string.sub(dataID, 1, string.len(dataID)-6);
				end

				if HeroicCheck == "HEROIC" then
					subheadings[dataID] = AtlasLoot_GetWishListSubheading(NonHeroicdataID);
					if subheadings[dataID] then subheadings[dataID] = subheadings[dataID].." ("..AL["Heroic"]..")" end
				elseif HeroicCheck == "25ManHEROIC" then
					subheadings[dataID] = AtlasLoot_GetWishListSubheading(NonHeroicdataID);
					if subheadings[dataID] then subheadings[dataID] = subheadings[dataID].." ("..AL["25 Man"].."-"..AL["Heroic"]..")" end
				elseif strsub(dataID, strlen(dataID) - 4) == "25Man" then
					subheadings[dataID] = AtlasLoot_GetWishListSubheading(strsub(dataID, 1, strlen(dataID) - 5));
					if subheadings[dataID] then subheadings[dataID] = subheadings[dataID].." ("..AL["25 Man"]..")" end
                else
					subheadings[dataID] = AtlasLoot_GetWishListSubheading(dataID);
					-- If search failed, replace ID like "Aldor2" to "Aldor1" and try again
					if not subheadings[dataID] and string.find(dataID, "^%a+%d?$") then
						subheadings[dataID] = AtlasLoot_GetWishListSubheading(strsub(dataID, 1, strlen(dataID) - 1).."1");
					end
				end
				-- If still cant find it, mark it with Unknown
				if not subheadings[dataID] then subheadings[dataID] = AL["Unknown"] end
			end
			-- Build category tables
			if not categories[subheadings[dataID]] then categories[subheadings[dataID]] = {} end
			table.insert(categories[subheadings[dataID]], v);
		end
	end

	-- Sort and flatten categories
	for k, v in pairs(categories) do
		-- Add a empty line between categories when in a same column
		if #result > 1 and #result % 15 > 0 then table.insert(result, { 0, 0, "", "", "" }) end
		-- If a subheading is on the last row of a column, push it to next column
		if (#result + 1) % 15 == 0 then table.insert(result, { 0, 0, "", "", "" }) end
		-- Subheading
		table.insert(result, { 0, 0, "INV_Box_01", "=q6="..k, "" });
		-- Sort first then add items
		table.sort(v, AtlasLoot_WishListSortCheck); -- not works?
		for i = 1, #v do table.insert(result, v[i]) end
	end

	return result;
end

--[[
AtlasLoot_GetWishListPage(page):
Return partial data of WishList table
page: the page number needed
]]
	
function AtlasLoot_GetWishListPage(page)
	if lastWishListtyp == "addOwn" then
		AtlasLoot_WishList = AtlasLoot_CategorizeWishList(AtlasLootWishList["Own"][playerName][lastWishListarg2])
	elseif lastWishListtyp == "addOther" then
		AtlasLoot_WishList = AtlasLoot_CategorizeWishList(AtlasLootWishList["Own"][lastWishListarg2][lastWishListarg3])
	elseif lastWishListtyp == "addShared" then
		AtlasLoot_WishList = AtlasLoot_CategorizeWishList(AtlasLootWishList["Shared"][lastWishListarg2][lastWishListarg3])
	end
	-- Calc for maximal pages
	local pageMax = math.max(1, math.ceil(#AtlasLoot_WishList / 30));
	if page < 1 then page = 1 end
	if page > pageMax then page = pageMax end
	currentPage = page;

	-- Table copy
    local k=1;
	local result = {};
	local start = (page - 1) * 30 + 1;
	for i = start, start + 29 do
		if not AtlasLoot_WishList[i] then break end
        AtlasLoot_WishList[i][1] = k;
		table.insert(result, AtlasLoot_WishList[i]);
        k=k+1;
	end
	return result, pageMax;
end

--[[
AtlasLoot_WishListCheck(itemID, all):
Returns true if an item is already in the wishlist
]]
function AtlasLoot_WishListCheck(itemID, all)
	if all == true then
		local rettex = ""
		if not AtlasLootWishList["Options"][playerName]["markInTable"] then AtlasLootWishList["Options"][playerName]["markInTable"] = "own" end
		if AtlasLootWishList["Options"][playerName]["markInTable"] == "own" then
			for k,v in pairs(AtlasLootWishList["Own"][playerName]) do
				for i,j in pairs(AtlasLootWishList["Own"][playerName][k]) do
					if AtlasLootWishList["Own"][playerName][k][i][2] == itemID then
						if AtlasLootWishList["Own"][playerName][k]["info"][3] ~= "" then
							rettex = rettex.."|T"..AtlasLootWishList["Own"][playerName][k]["info"][3]..":0|t"
						else
							rettex = rettex.."|TInterface\\Icons\\INV_Misc_QuestionMark:0|t"
						end
						break
					end
				end
			end
		elseif AtlasLootWishList["Options"][playerName]["markInTable"] == "all" then
			for k,v in pairs(AtlasLootWishList["Own"]) do
				for i,j in pairs(AtlasLootWishList["Own"][k]) do
					for b,c in pairs(AtlasLootWishList["Own"][k][i]) do
						if AtlasLootWishList["Own"][k][i][b][2] == itemID then
							if AtlasLootWishList["Own"][k][i]["info"][3] ~= "" then
								rettex = rettex.."|T"..AtlasLootWishList["Own"][k][i]["info"][3]..":0|t"
							else
								rettex = rettex.."|TInterface\\Icons\\INV_Misc_QuestionMark:0|t"
							end
							break
						end
					end
				end
			end
            for k,v in pairs(AtlasLootWishList["Shared"]) do
				for i,j in pairs(AtlasLootWishList["Shared"][k]) do
					for b,c in pairs(AtlasLootWishList["Shared"][k][i]) do
						if AtlasLootWishList["Shared"][k][i][b][2] == itemID then
							if AtlasLootWishList["Shared"][k][i]["info"][3] ~= "" then
								rettex = rettex.."|T"..AtlasLootWishList["Shared"][k][i]["info"][3]..":0|t"
							else
								rettex = rettex.."|TInterface\\Icons\\INV_Misc_QuestionMark:0|t"
							end
							break
						end
					end
				end
			end
		end
		if rettex == "" then 
			return false
		else
			return true, rettex
		end
	else
		if xtyp == "addOwn" then
			for _, v in ipairs(AtlasLootWishList["Own"][playerName][xarg2]) do
				if v[2] == itemID then
					return true;
				end
			end
		elseif xtyp == "addOther" then
			for _, v in ipairs(AtlasLootWishList["Own"][xarg2][xarg3]) do
				if v[2] == itemID then
					return true;
				end
			end	
		elseif xtyp == "addShared" then
			for _, v in ipairs(AtlasLootWishList["Shared"][xarg2][xarg3]) do
				if v[2] == itemID then
					return true;
				end
			end	
		end
		return false;
	end
end

--[[
AtlasLoot_GetWishLists([playerName])
Returns a Table with wishlist infos, if name not exist in wishlisttable it returns nil.
[playerName]		-> Enter a PlayerName <string>

return:
table = {
	["playerName"] = {
		[WishListNumber] = {
			[1] = "WishlistName",
			[2] = "WishlistIcon",
		},
	},
}
]]
function AtlasLoot_GetWishLists(requestedPlayer)
	local returnTable = {}
	if requestedPlayer then
		local owner = AtlasLoot_WishlistResolveOwnerKey(requestedPlayer)
		if not AtlasLootWishList["Own"][owner] then return nil end
		returnTable[owner] = {}
		for _, listIndex in ipairs(AtlasLoot_WishlistSortedKeys(AtlasLootWishList["Own"][owner])) do
			local list = AtlasLootWishList["Own"][owner][listIndex]
			returnTable[owner][listIndex] = { list["info"][1], list["info"][2] }
		end
	else
		local owners = {}
		for name, lists in pairs(AtlasLootWishList["Own"]) do
			if type(lists) == "table" then table.insert(owners, name) end
		end
		table.sort(owners, function(a,b) return tostring(a) < tostring(b) end)
		for _, name in ipairs(owners) do
			returnTable[name] = {}
			for _, listIndex in ipairs(AtlasLoot_WishlistSortedKeys(AtlasLootWishList["Own"][name])) do
				local list = AtlasLootWishList["Own"][name][listIndex]
				returnTable[name][listIndex] = { list["info"][1], list["info"][2] }
			end
		end
	end
	return returnTable
end

--[[
AtlasLoot_CheckWishlistItem(itemID ,[playerName ,[wishlist] ])
Returns a Table with infos about the item.
itemID 			-> Enter a ItemID
[playerName]	-> Enter a PlayerName, needed if you want to check only wishlists from a particular player (if you need to check all players, enter nil)
[wishlist]		-> Checks only this wishlist (playerName can be nil)

return:
table = {
	[index] = {
		[1] = "playerName",
		[2] = "WishListName"
	}
}
]]
function AtlasLoot_CheckWishlistItem(itemID, requestedPlayer, wishList)
	if not itemID then return nil end
	local normalizedID = tonumber(itemID) or itemID
	local index = AtlasLoot_WishlistEnsureIndex()
	local matches = index[normalizedID]
	if not matches then return nil end

	local ownerFilter = AtlasLoot_WishlistResolveOwnerKey(requestedPlayer)
	local returnTable = {}
	for _, entry in ipairs(matches) do
		local owner = entry[1]
		local listName = entry[2]
		if (not ownerFilter or owner == ownerFilter) and (not wishList or listName == wishList) then
			table.insert(returnTable, { owner, listName })
		end
	end

	if #returnTable < 1 then return nil end
	return returnTable
end

--[[
AtlasLoot Wishlist Tooltip Notes Patch
Adds wishlist tracker lines to regular item tooltips.
]]
local AtlasLoot_WishlistTooltipHooksInstalled = false

local function AtlasLoot_GetItemIDFromTooltip(tooltip)
	if not tooltip or not tooltip.GetItem then return nil end
	local _, itemLink = tooltip:GetItem()
	if not itemLink then return nil end
	return tonumber(string.match(itemLink, "item:(%d+)"))
end

local function AtlasLoot_TooltipAlreadyHasWishlistLine(tooltip)
	if not tooltip or not tooltip.GetName or not tooltip.NumLines then return false end
	local tooltipName = tooltip:GetName()
	if not tooltipName then return false end
	for i = 1, tooltip:NumLines() do
		local line = getglobal(tooltipName.."TextLeft"..i)
		local text = line and line:GetText()
		if text and string.find(text, "AtlasLoot Wishlist:", 1, true) then
			return true
		end
	end
	return false
end

local function AtlasLoot_AddWishlistTooltipLines(tooltip)
	if not tooltip or not AtlasLootWishList or not AtlasLootWishList["Own"] then return end
	if not AtlasLootWishList["Options"] or not AtlasLootWishList["Options"][playerName] then return end
	if AtlasLootWishList["Options"][playerName]["TooltipWishlistNotes"] == false then return end
	if AtlasLoot_TooltipAlreadyHasWishlistLine(tooltip) then return end

	local tooltipItemID = AtlasLoot_GetItemIDFromTooltip(tooltip)
	if not tooltipItemID then return end

	local matches = AtlasLoot_CheckWishlistItem(tooltipItemID)
	if not matches then return end

	table.sort(matches, function(a, b)
		local left = tostring((a and a[1]) or "")..tostring((a and a[2]) or "")
		local right = tostring((b and b[1]) or "")..tostring((b and b[2]) or "")
		return left < right
	end)

	local maxLines = 12
	tooltip:AddLine(" ")
	tooltip:AddLine("AtlasLoot Wishlist:", 0.35, 0.85, 1)
	for i, entry in ipairs(matches) do
		if i > maxLines then break end
		local charName = AtlasLoot_WishlistDisplayOwner(entry[1])
		local wishName = tostring(entry[2] or "?")
		tooltip:AddLine("- |cffffffff"..charName.."|r - |cffffd200"..wishName.."|r", 1, 1, 1)
	end
	if #matches > maxLines then
		tooltip:AddLine("- ...and "..(#matches - maxLines).." more", 0.8, 0.8, 0.8)
	end
	tooltip:Show()
end

function AtlasLoot_InstallWishlistTooltipHook()
	if AtlasLoot_WishlistTooltipHooksInstalled then return end
	AtlasLoot_WishlistTooltipHooksInstalled = true
	if GameTooltip and GameTooltip.HookScript then
		GameTooltip:HookScript("OnTooltipSetItem", AtlasLoot_AddWishlistTooltipLines)
	end
	if ItemRefTooltip and ItemRefTooltip.HookScript then
		ItemRefTooltip:HookScript("OnTooltipSetItem", AtlasLoot_AddWishlistTooltipLines)
	end
end

-- **********************************************************************
-- Options:
--	<local> ClearLines()
--	<local> AddWishListOptions(parrent,name,icon,xxx,tabname,tab2)
--	<local> AddTexture(par, num)
--	<local> TableGetSet(tab)
-- 	<local> GenerateTabNum(strg,sender)
--	AtlasLoot_RefreshWishlists()
--	AtlasLoot_CreateWishlistOptions()

-- **********************************************************************
local AddWishlist = "new"
local curaddicon,curaddname,curtabname,curplayername = "","","",""
local cureditshared = false
local lastframewidht = 0

local showallwishlists,showsharedwishlists,firstload,moreIconsLoaded = false,false,true,false

local xpos = 0
local ypos = 0

local lines = {}
local numlines = 0
local yoffset = -5
local AtlasLoot_WishlistAcceptedSenders = {}

--[[
StaticPopupDialogs["ATLASLOOT_GET_WISHLIST"]
This is shown, if you want too delet a wishlist
]]
StaticPopupDialogs["ATLASLOOT_DELETE_WISHLIST"] = {
	text = AL["Delete Wishlist %s?"],
	button1 = AL["Delete"],
	button2 = AL["Cancel"],
	OnShow = function()
		this:SetFrameStrata("TOOLTIP");
	end,
	OnAccept = function()
		AtlasLootWishList["Own"][curplayername][curtabname] = nil;
		AtlasLoot_WishlistMarkIndexDirty()
		curtabname = ""
		curplayername = ""
		AtlasLoot_RefreshWishlists()
	end,
	OnCancel = function ()
		curtabname = ""
		curplayername = ""
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1
};

StaticPopupDialogs["ATLASLOOT_DELETE_SHARED_WISHLIST"] = {
	text = AL["Delete Wishlist %s?"],
	button1 = AL["Delete"],
	button2 = AL["Cancel"],
	OnShow = function()
		this:SetFrameStrata("TOOLTIP");
	end,
	OnAccept = function()
		AtlasLootWishList["Shared"][curplayername][curtabname] = nil;
		curtabname = ""
		curplayername = ""
		AtlasLoot_RefreshWishlists()
	end,
	OnCancel = function ()
		curtabname = ""
		curplayername = ""
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1
};

--[[
StaticPopupDialogs["ATLASLOOT_GET_WISHLIST"]
This is shown, if someone send you a wishlist
]]
StaticPopupDialogs["ATLASLOOT_GET_WISHLIST"] = {
	text = AL["%s sends you a Wishlist. Accept?"],
	button1 = ACCEPT,
	button2 = CANCEL,
	OnShow = function()
		this:SetFrameStrata("TOOLTIP");
	end,
	OnAccept = function(self,data)
		if data then AtlasLoot_WishlistAcceptedSenders[string.lower(tostring(data))] = GetTime() end
		ALModule:SendCommMessage(ShareWishlistPref, "AcceptWishlist", "WHISPER", data)
	end,
	OnCancel = function (self,data)
		if data then AtlasLoot_WishlistAcceptedSenders[string.lower(tostring(data))] = nil end
		ALModule:SendCommMessage(ShareWishlistPref, "CancelWishlist", "WHISPER", data)
	end,
	timeout = 15,
	whileDead = 1,
	hideOnEscape = 1
};

--[[
<local> ClearLines()
Delet all wishlists from the ScrollFrame
]]	
local function ClearLines()
	for i=1,numlines do
		lines[i]:Hide()
	end
	yoffset = -5
	numlines = 0
end

--[[
<local> AddWishListOptions(parrent,name,icon,xxx,tabname,tab2,shared)
Add a wishlist too the ScrollFrame
]]
local function AtlasLoot_WishlistGetRowList(row)
	if not row then return nil end
	local rootName = row.wishlistShared and "Shared" or "Own"
	local root = AtlasLootWishList and AtlasLootWishList[rootName]
	local owner = root and root[row.wishlistOwner]
	return owner and owner[row.wishlistKey]
end

local function AtlasLoot_WishlistCreateRow(parent)
	local frame = CreateFrame("FRAME", nil, parent)
	frame:SetHeight(30)
	frame:Hide()

	frame.icon = frame:CreateTexture(nil, "OVERLAY")
	frame.icon:SetHeight(25)
	frame.icon:SetWidth(25)

	frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	frame.text:SetHeight(30)
	frame.text:SetJustifyH("LEFT")

	frame.deleteIcon = frame:CreateTexture(nil, "OVERLAY")
	frame.deleteIcon:SetHeight(20)
	frame.deleteIcon:SetWidth(20)
	frame.deleteIcon:SetTexture("Interface\\AddOns\\AtlasLoot\\Images\\delete")

	frame.deleteButton = CreateFrame("BUTTON", nil, frame, "UIPanelButtonTemplate")
	frame.deleteButton:SetHeight(20)
	frame.deleteButton:SetWidth(20)
	frame.deleteButton:SetNormalTexture(nil)
	frame.deleteButton:SetPushedTexture(nil)
	frame.deleteButton:SetScript("OnClick", function(self)
		local row = self:GetParent()
		local list = AtlasLoot_WishlistGetRowList(row)
		if not list or not list["info"] then return end
		curtabname = row.wishlistKey
		curplayername = row.wishlistOwner
		if row.wishlistShared then
			StaticPopup_Show("ATLASLOOT_DELETE_SHARED_WISHLIST", list["info"][1])
		else
			StaticPopup_Show("ATLASLOOT_DELETE_WISHLIST", list["info"][1])
		end
	end)
	frame.deleteButton:SetScript("OnEnter", function(self)
		local row = self:GetParent()
		local list = AtlasLoot_WishlistGetRowList(row)
		if not list or not list["info"] then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(AL["Delete"]..": "..tostring(list["info"][1] or "Wishlist"))
		GameTooltip:Show()
	end)
	frame.deleteButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

	frame.editIcon = frame:CreateTexture(nil, "OVERLAY")
	frame.editIcon:SetHeight(20)
	frame.editIcon:SetWidth(20)
	frame.editIcon:SetTexture("Interface\\AddOns\\AtlasLoot\\Images\\edit")

	frame.editButton = CreateFrame("BUTTON", nil, frame, "UIPanelButtonTemplate")
	frame.editButton:SetHeight(20)
	frame.editButton:SetWidth(20)
	frame.editButton:SetNormalTexture(nil)
	frame.editButton:SetPushedTexture(nil)
	frame.editButton:SetScript("OnClick", function(self)
		local row = self:GetParent()
		local list = AtlasLoot_WishlistGetRowList(row)
		if not list or not list["info"] then return end
		AtlasLootWishList_AddFrame:Hide()
		curaddname = tostring(list["info"][1] or "")
		curaddicon = tostring(list["info"][3] or "Interface\\Icons\\INV_Misc_QuestionMark")
		curtabname = row.wishlistKey
		curplayername = row.wishlistOwner
		cureditshared = row.wishlistShared and true or false
		AtlasLootWishList_AddFrame:Show()
		AtlasLottAddEditWishList:SetText(AL["Edit Wishlist"])
	end)
	frame.editButton:SetScript("OnEnter", function(self)
		local row = self:GetParent()
		local list = AtlasLoot_WishlistGetRowList(row)
		if not list or not list["info"] then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(AL["Edit"]..": "..tostring(list["info"][1] or "Wishlist"))
		GameTooltip:Show()
	end)
	frame.editButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

	frame.shareIcon = frame:CreateTexture(nil, "OVERLAY")
	frame.shareIcon:SetHeight(20)
	frame.shareIcon:SetWidth(20)
	frame.shareIcon:SetTexture("Interface\\AddOns\\AtlasLoot\\Images\\share")

	frame.shareButton = CreateFrame("BUTTON", nil, frame, "UIPanelButtonTemplate")
	frame.shareButton:SetHeight(20)
	frame.shareButton:SetWidth(20)
	frame.shareButton:SetNormalTexture(nil)
	frame.shareButton:SetPushedTexture(nil)
	frame.shareButton:SetScript("OnClick", function(self)
		local row = self:GetParent()
		if row.wishlistShared then return end
		local list = AtlasLoot_WishlistGetRowList(row)
		if not list or not list["info"] then return end
		curtabname = row.wishlistKey
		curplayername = row.wishlistOwner
		StaticPopup_Show("ATLASLOOT_SEND_WISHLIST", list["info"][1])
	end)
	frame.shareButton:SetScript("OnEnter", function(self)
		local row = self:GetParent()
		local list = AtlasLoot_WishlistGetRowList(row)
		if not list or not list["info"] then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(AL["Share"]..": "..tostring(list["info"][1] or "Wishlist"))
		GameTooltip:Show()
	end)
	frame.shareButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

	frame.upButton = CreateFrame("BUTTON", nil, frame, "UIPanelButtonTemplate")
	frame.upButton:SetHeight(18)
	frame.upButton:SetWidth(22)
	frame.upButton:SetText("^")
	frame.upButton:SetScript("OnClick", function(self)
		local row = self:GetParent()
		local container = AtlasLoot_GetWishlistContainer(row.wishlistShared, row.wishlistOwner)
		if not AtlasLoot_MoveWishlist(container, row.wishlistKey, -1) then
			AtlasLoot_WishlistMessage("Wishlist is already at the top.")
		end
	end)
	frame.upButton:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Move wishlist up")
		GameTooltip:Show()
	end)
	frame.upButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

	frame.downButton = CreateFrame("BUTTON", nil, frame, "UIPanelButtonTemplate")
	frame.downButton:SetHeight(18)
	frame.downButton:SetWidth(22)
	frame.downButton:SetText("v")
	frame.downButton:SetScript("OnClick", function(self)
		local row = self:GetParent()
		local container = AtlasLoot_GetWishlistContainer(row.wishlistShared, row.wishlistOwner)
		if not AtlasLoot_MoveWishlist(container, row.wishlistKey, 1) then
			AtlasLoot_WishlistMessage("Wishlist is already at the bottom.")
		end
	end)
	frame.downButton:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Move wishlist down")
		GameTooltip:Show()
	end)
	frame.downButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

	frame.defaultCheck = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
	frame.defaultCheck:SetWidth(25)
	frame.defaultCheck:SetHeight(25)
	frame.defaultCheck:SetScript("OnClick", function(self)
		local row = self:GetParent()
		if row.wishlistShared then return end
		local selectedList = AtlasLoot_WishlistGetRowList(row)
		if not selectedList or not selectedList["info"] then return end
		if type(selectedList["info"][2]) ~= "table" then selectedList["info"][2] = {} end
		local selectedWasDefault = (selectedList["info"][2][playerName] == true)

		for _, lists in pairs(AtlasLootWishList["Own"]) do
			if type(lists) == "table" then
				for _, listKey in ipairs(AtlasLoot_WishlistSortedKeys(lists)) do
					local list = lists[listKey]
					if list and list["info"] then
						if type(list["info"][2]) ~= "table" then list["info"][2] = {} end
						list["info"][2][playerName] = (lists == AtlasLootWishList["Own"][row.wishlistOwner] and listKey == row.wishlistKey and not selectedWasDefault) or false
					end
				end
			end
		end
		AtlasLoot_RefreshWishlists()
	end)
	frame.defaultCheck:SetScript("OnEnter", function(self)
		local row = self:GetParent()
		local list = AtlasLoot_WishlistGetRowList(row)
		if not list or not list["info"] then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(AL["Set as default Wishlist"].." ("..tostring(list["info"][1] or "Wishlist")..")")
		GameTooltip:Show()
	end)
	frame.defaultCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

	return frame
end

local function AtlasLoot_WishlistLayoutRow(frame, width)
	frame:SetWidth(width)
	frame.icon:ClearAllPoints()
	frame.icon:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -2.5)
	frame.text:ClearAllPoints()
	frame.text:SetPoint("TOPLEFT", frame, "TOPLEFT", 30, 0)
	frame.text:SetWidth(math.max(40, width - 190))

	frame.deleteIcon:ClearAllPoints()
	frame.deleteIcon:SetPoint("TOPLEFT", frame, "TOPLEFT", width - 30, -5)
	frame.deleteButton:ClearAllPoints()
	frame.deleteButton:SetPoint("TOPLEFT", frame, "TOPLEFT", width - 30, -2.5)

	frame.editIcon:ClearAllPoints()
	frame.editIcon:SetPoint("TOPLEFT", frame, "TOPLEFT", width - 55, -5)
	frame.editButton:ClearAllPoints()
	frame.editButton:SetPoint("TOPLEFT", frame, "TOPLEFT", width - 55, -2.5)

	frame.shareIcon:ClearAllPoints()
	frame.shareIcon:SetPoint("TOPLEFT", frame, "TOPLEFT", width - 80, -5)
	frame.shareButton:ClearAllPoints()
	frame.shareButton:SetPoint("TOPLEFT", frame, "TOPLEFT", width - 80, -2.5)

	frame.defaultCheck:ClearAllPoints()
	frame.defaultCheck:SetPoint("TOPLEFT", frame, "TOPLEFT", width - 110, -2.5)

	frame.upButton:ClearAllPoints()
	frame.upButton:SetPoint("TOPLEFT", frame, "TOPLEFT", width - 155, -3.5)
	frame.downButton:ClearAllPoints()
	frame.downButton:SetPoint("TOPLEFT", frame, "TOPLEFT", width - 130, -3.5)
end

--[[
<local> AddWishListOptions(parrent,name,icon,xxx,tabname,tab2,shared)
Add or reuse a wishlist row in the ScrollFrame.
]]
local function AddWishListOptions(parrent,name,icon,xxx,tabname,tab2,shared)
	if not name or not icon then return end
	numlines = numlines + 1
	local frame = lines[numlines]
	if not frame then
		frame = AtlasLoot_WishlistCreateRow(parrent)
		lines[numlines] = frame
	elseif frame:GetParent() ~= parrent then
		frame:SetParent(parrent)
	end

	frame.wishlistKey = tabname
	frame.wishlistOwner = tab2
	frame.wishlistShared = shared and true or false
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", parrent, "TOPLEFT", 5, yoffset)
	AtlasLoot_WishlistLayoutRow(frame, xxx)
	frame.icon:SetTexture(icon)
	if tab2 ~= playerName then
		frame.text:SetText(name..WHITE.." ("..AtlasLoot_WishlistDisplayOwner(tab2)..")")
	else
		frame.text:SetText(name)
	end

	if frame.wishlistShared then
		frame.shareIcon:Hide()
		frame.shareButton:Hide()
		frame.defaultCheck:Hide()
	else
		frame.shareIcon:Show()
		frame.shareButton:Show()
		frame.defaultCheck:Show()
		local list = AtlasLoot_WishlistGetRowList(frame)
		local checked = list and list["info"] and type(list["info"][2]) == "table" and list["info"][2][playerName] == true
		frame.defaultCheck:SetChecked(checked and 1 or nil)
	end

	frame:Show()
	yoffset = yoffset - 30
end

--[[
<local> AddTexture(par, num)
Add a Icon too the AddFrame. 
]]
local function AddTexture(par, num)
	local iconTexture = GetMacroIconInfo(num)
	if not iconTexture then return end

	local Button = CreateFrame("BUTTON", nil, par, "UIPanelButtonTemplate")
	Button:SetHeight(20)
	Button:SetWidth(20)
	Button:SetPoint("TOPLEFT", par, "TOPLEFT", xpos, ypos)
	Button:SetText("")
	Button:SetScript("OnClick", function()
		AtlasLootPrevTexture:SetTexture(iconTexture)
		curaddicon = iconTexture
	end)

	local Textur = Button:CreateTexture(nil, "OVERLAY")
	Textur:SetPoint("TOPLEFT", Button, "TOPLEFT")
	Textur:SetTexture(iconTexture)
	Textur:SetHeight(20)
	Textur:SetWidth(20)

	if xpos == 280 then
		xpos = 0
		ypos = ypos - 20
	else
		xpos = xpos + 20
	end
	par:SetHeight(math.max(150, (-ypos) + 25))
end

--[[
TableGetSet(tab)
Sort and count number of wishlists
]]
local function TableGetSet(tab)
	local save = {}
	local num = 0
	if type(tab) ~= "table" then return save, num end

	-- Wishlist entries are persisted in explicit numeric order.  Never use
	-- pairs() to choose their new sequence: Lua table traversal order is not
	-- stable and used to scramble manually reordered lists during renumbering.
	for _, key in ipairs(AtlasLoot_WishlistSortedKeys(tab)) do
		num = num + 1
		save[num] = tab[key]
	end

	-- Preserve any non-table metadata that may have been added by older forks.
	for key, value in pairs(tab) do
		if type(value) ~= "table" then
			save[key] = value
		end
	end
	return save, num
end

--[[
function GenerateTabNum(strg,sender)
Sort and count number of wishlists, return number of next wishlist
]]
local function GenerateTabNum(strg,sender)
	local container
	if strg == "own" then
		if not AtlasLootWishList["Own"][curplayername] then AtlasLootWishList["Own"][curplayername] = {} end
		container = AtlasLootWishList["Own"][curplayername]
	elseif strg == "shared" then
		if not AtlasLootWishList["Shared"][sender] then AtlasLootWishList["Shared"][sender] = {} end
		container = AtlasLootWishList["Shared"][sender]
	else
		return 1
	end

	local normalized, num = TableGetSet(container)
	if strg == "own" then
		AtlasLootWishList["Own"][curplayername] = normalized
	else
		AtlasLootWishList["Shared"][sender] = normalized
	end
	return num + 1
end

--[[
AtlasLoot_RefreshWishlists()
Refresh all wishlists at the scrollframe
]]
local function AtlasLoot_WishlistSortedOwners(root)
	local owners = {}
	if type(root) ~= "table" then return owners end
	for owner, lists in pairs(root) do
		if type(lists) == "table" then table.insert(owners, owner) end
	end
	table.sort(owners, function(a,b) return tostring(a) < tostring(b) end)
	return owners
end

local function AtlasLoot_WishlistAddOwnerRows(parent, root, owner, width, shared)
	local lists = root and root[owner]
	if type(lists) ~= "table" then return end
	for _, key in ipairs(AtlasLoot_WishlistSortedKeys(lists)) do
		local list = lists[key]
		if list and list["info"] then
			AddWishListOptions(parent, list["info"][1], list["info"][3], width, key, owner, shared)
		end
	end
end

function AtlasLoot_RefreshWishlists()
	if not AtlasLootWishlistOwnOptionsScrollInhalt or not InterfaceOptionsFramePanelContainer then
		if AtlasLoot_StandaloneConfig_Refresh then AtlasLoot_StandaloneConfig_Refresh("wishlist") end
		if AtlasLoot_StandaloneWishlist_Refresh then AtlasLoot_StandaloneWishlist_Refresh() end
		return
	end
	ClearLines()
	local framewidht = InterfaceOptionsFramePanelContainer:GetWidth()
	local rowWidth = framewidht - 45
	local own = AtlasLootWishList["Own"] or {}
	local shared = AtlasLootWishList["Shared"] or {}

	if showallwishlists == false and showsharedwishlists == true then
		for _, owner in ipairs(AtlasLoot_WishlistSortedOwners(shared)) do
			AtlasLoot_WishlistAddOwnerRows(AtlasLootWishlistOwnOptionsScrollInhalt, shared, owner, rowWidth, true)
		end
	elseif showallwishlists == true and showsharedwishlists == true then
		for _, owner in ipairs(AtlasLoot_WishlistSortedOwners(own)) do
			AtlasLoot_WishlistAddOwnerRows(AtlasLootWishlistOwnOptionsScrollInhalt, own, owner, rowWidth, false)
		end
		for _, owner in ipairs(AtlasLoot_WishlistSortedOwners(shared)) do
			AtlasLoot_WishlistAddOwnerRows(AtlasLootWishlistOwnOptionsScrollInhalt, shared, owner, rowWidth, true)
		end
	elseif showallwishlists == true then
		for _, owner in ipairs(AtlasLoot_WishlistSortedOwners(own)) do
			AtlasLoot_WishlistAddOwnerRows(AtlasLootWishlistOwnOptionsScrollInhalt, own, owner, rowWidth, false)
		end
	else
		AtlasLoot_WishlistAddOwnerRows(AtlasLootWishlistOwnOptionsScrollInhalt, own, playerName, rowWidth, false)
	end

	AtlasLootWishlistOwnOptionsScrollInhalt:SetHeight(math.max(345, (numlines * 30) + 10))
	if AtlasLoot_StandaloneConfig_Refresh then AtlasLoot_StandaloneConfig_Refresh("wishlist") end
	if AtlasLoot_StandaloneWishlist_Refresh then AtlasLoot_StandaloneWishlist_Refresh() end
end

--[[
<local> AtlasLoot_WishlistAttachTooltip(frame, title, body)
Adds a small explanatory tooltip to wishlist menu controls.
]]
local function AtlasLoot_WishlistAttachTooltip(frame, title, body)
	if not frame then return end
	frame:SetScript("OnEnter", function()
		GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
		GameTooltip:SetText(title or "Wishlist option", 1, 0.82, 0)
		if body and body ~= "" then
			GameTooltip:AddLine(body, 1, 1, 1, true)
		end
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function AtlasLoot_WishlistAddMenuTitle(text)
	AtlasLoot_WishListDrop:AddLine("text", text, "isTitle", true, "notCheckable", true)
end

local function AtlasLoot_WishlistOpenOptionsMenu(button)
	local function closeMenu() AtlasLoot_WishListDrop:Close(1) end
	local function setOptions()
		AtlasLoot_WishlistAddMenuTitle("Display")
		AtlasLoot_WishListDrop:AddLine(
			"text", AL["Show all Wishlists"],
			"func", function() showallwishlists = true; showsharedwishlists = true; AtlasLoot_RefreshWishlists(); closeMenu(); end,
			"tooltipTitle", AL["Show all Wishlists"],
			"tooltipText", "Show both your own wishlists and shared wishlists in the list below.",
			"notCheckable", true
		)
		AtlasLoot_WishListDrop:AddLine(
			"text", AL["Show own Wishlists"],
			"func", function() showallwishlists = false; showsharedwishlists = false; AtlasLoot_RefreshWishlists(); closeMenu(); end,
			"tooltipTitle", AL["Show own Wishlists"],
			"tooltipText", "Show only wishlists stored under your own characters.",
			"notCheckable", true
		)
		AtlasLoot_WishListDrop:AddLine(
			"text", AL["Show shared Wishlists"],
			"func", function() showallwishlists = false; showsharedwishlists = true; AtlasLoot_RefreshWishlists(); closeMenu(); end,
			"tooltipTitle", AL["Show shared Wishlists"],
			"tooltipText", "Show only wishlists received through sharing.",
			"notCheckable", true
		)

		AtlasLoot_WishListDrop:AddSeparator()
		AtlasLoot_WishlistAddMenuTitle("Tools")
		AtlasLoot_WishListDrop:AddLine(
			"text", AL["Add Wishlist"],
			"func", function()
				curaddname = ""
				curaddicon = ""
				curtabname = ""
				curplayername = playerName
				cureditshared = false
				if AtlasLootWishList_AddFrame then AtlasLootWishList_AddFrame:Show() end
				if AtlasLottAddEditWishList then AtlasLottAddEditWishList:SetText(AL["Add Wishlist"]) end
				closeMenu()
			end,
			"tooltipTitle", AL["Add Wishlist"],
			"tooltipText", "Create a new wishlist folder for this character.",
			"notCheckable", true
		)
		AtlasLoot_WishListDrop:AddLine(
			"text", "Wishlist Transfer",
			"func", function() closeMenu(); if AtlasLoot_WishlistOpenTransferFrame then AtlasLoot_WishlistOpenTransferFrame() end end,
			"tooltipTitle", "Wishlist Transfer",
			"tooltipText", "Copy wishlist folders or full wishlist contents between characters.",
			"notCheckable", true
		)

		AtlasLoot_WishListDrop:AddSeparator()
		AtlasLoot_WishlistAddMenuTitle("Options")
		AtlasLoot_WishListDrop:AddLine(
			"text", AL["Mark items in loot tables"],
			"func", function()
				AtlasLootWishList["Options"][playerName]["Mark"] = not AtlasLootWishList["Options"][playerName]["Mark"]
			end,
			"checked", AtlasLootWishList["Options"][playerName]["Mark"],
			"tooltipTitle", AL["Mark items in loot tables"],
			"tooltipText", "Adds a visual mark to loot-table items that are present in a wishlist."
		)
		AtlasLoot_WishListDrop:AddLine(
			"text", AL["Mark items from own Wishlist"],
			"func", function() AtlasLootWishList["Options"][playerName]["markInTable"] = "own" end,
			"checked", AtlasLootWishList["Options"][playerName]["markInTable"] == "own",
			"disabled", not AtlasLootWishList["Options"][playerName]["Mark"],
			"tooltipTitle", AL["Mark items from own Wishlist"],
			"tooltipText", "Only mark items from your own wishlists in AtlasLoot tables."
		)
		AtlasLoot_WishListDrop:AddLine(
			"text", AL["Mark items from all Wishlists"],
			"func", function() AtlasLootWishList["Options"][playerName]["markInTable"] = "all" end,
			"checked", AtlasLootWishList["Options"][playerName]["markInTable"] == "all",
			"disabled", not AtlasLootWishList["Options"][playerName]["Mark"],
			"tooltipTitle", AL["Mark items from all Wishlists"],
			"tooltipText", "Mark items from all known wishlists, including other characters and shared lists."
		)
		AtlasLoot_WishListDrop:AddLine(
			"text", AL["Enable Wishlist Sharing"],
			"func", function() AtlasLootWishList["Options"][playerName]["AllowShareWishlist"] = not AtlasLootWishList["Options"][playerName]["AllowShareWishlist"] end,
			"checked", AtlasLootWishList["Options"][playerName]["AllowShareWishlist"],
			"tooltipTitle", AL["Enable Wishlist Sharing"],
			"tooltipText", "Allow AtlasLoot wishlist sharing features for sending or receiving wishlist data."
		)
		AtlasLoot_WishListDrop:AddLine(
			"text", AL["Auto reject in combat"],
			"func", function() AtlasLootWishList["Options"][playerName]["AllowShareWishlistInCombat"] = not AtlasLootWishList["Options"][playerName]["AllowShareWishlistInCombat"] end,
			"checked", AtlasLootWishList["Options"][playerName]["AllowShareWishlistInCombat"],
			"disabled", not AtlasLootWishList["Options"][playerName]["AllowShareWishlist"],
			"tooltipTitle", AL["Auto reject in combat"],
			"tooltipText", "Automatically reject incoming wishlist share requests while you are in combat."
		)
		AtlasLoot_WishListDrop:AddLine(
			"text", AL["Always use default Wishlist"],
			"func", function() AtlasLootWishList["Options"][playerName]["UseDefaultWishlist"] = not AtlasLootWishList["Options"][playerName]["UseDefaultWishlist"] end,
			"checked", AtlasLootWishList["Options"][playerName]["UseDefaultWishlist"],
			"tooltipTitle", AL["Always use default Wishlist"],
			"tooltipText", "When adding items, prefer the wishlist currently selected as your default list."
		)
		AtlasLoot_WishListDrop:AddLine(
			"text", "Show Wishlist notes on item tooltips",
			"func", function() AtlasLootWishList["Options"][playerName]["TooltipWishlistNotes"] = not AtlasLootWishList["Options"][playerName]["TooltipWishlistNotes"] end,
			"checked", AtlasLootWishList["Options"][playerName]["TooltipWishlistNotes"],
			"tooltipTitle", "Show Wishlist notes on item tooltips",
			"tooltipText", "Shows an AtlasLoot Wishlist line on normal item tooltips when the item appears in a wishlist."
		)

		AtlasLoot_WishListDrop:AddSeparator()
		AtlasLoot_WishListDrop:AddLine("text", AL["Close Menu"] or "Close", "func", closeMenu, "notCheckable", true)
	end

	if AtlasLoot_WishListDrop:IsOpen(button) then
		AtlasLoot_WishListDrop:Close(1)
	else
		AtlasLoot_WishListDrop:Open(button, "point", function(parent) return "TOPLEFT", "BOTTOMLEFT" end, "children", setOptions)
	end
end


--[[
AtlasLoot_CreateWishlistOptions()
Create the Options for the Wishlists(called on variables loadet)
]]
function AtlasLoot_CreateWishlistOptions()
	if OptionsLoadet then return end
	if not AtlasLootWishList["Own"] then AtlasLootWishList["Own"] = {} end
	if not AtlasLootWishList["Shared"] then AtlasLootWishList["Shared"] = {} end
	if not AtlasLootWishList["Options"] then AtlasLootWishList["Options"] = {} end
	AtlasLoot_WishlistMigrateCurrentCharacter()
	if not AtlasLootWishList["Own"][playerName] then AtlasLootWishList["Own"][playerName] = {} end
	if not AtlasLootWishList["Options"][playerName] then AtlasLootWishList["Options"][playerName] = {} end
	if AtlasLootCharDB["WishList"] and #AtlasLootCharDB["WishList"]~=0 then 
		if not AtlasLootWishList["Own"][playerName]["OldWishlist"] then AtlasLootWishList["Own"][playerName]["OldWishlist"] = {} end
		for k,v in pairs(AtlasLootCharDB["WishList"]) do
			AtlasLootWishList["Own"][playerName]["OldWishlist"][k] = v
		end
		AtlasLootWishList["Own"][playerName]["OldWishlist"]["info"] = {"OldWishlist",{[playerName] = false},"Interface\\Icons\\INV_Misc_QuestionMark"}
		AtlasLootCharDB["WishList"] = nil
	end
	for _, lists in pairs(AtlasLootWishList["Own"]) do
		if type(lists) == "table" then
			for _, listKey in ipairs(AtlasLoot_WishlistSortedKeys(lists)) do
				local list = lists[listKey]
				if list and list["info"] and type(list["info"][2]) ~= "table" then
					list["info"][2] = { [playerName] = false }
				end
			end
		end
	end

	-- Add wishlistframe --
	local WishListAddFrame = CreateFrame("FRAME","AtlasLootWishList_AddFrame",UIParent)
		WishListAddFrame:Hide()
		WishListAddFrame:SetFrameStrata("TOOLTIP")
		WishListAddFrame:SetWidth(350)
		WishListAddFrame:SetHeight(250)
		WishListAddFrame:SetPoint("CENTER",UIParent)
		WishListAddFrame:SetBackdrop({bgFile = "Interface/Tooltips/UI-Tooltip-Background", 
												edgeFile = "Interface/Tooltips/UI-Tooltip-Border", 
												tile = true, tileSize = 16, edgeSize = 16, 
												insets = { left = 4, right = 4, top = 4, bottom = 4 }});
		WishListAddFrame:SetMovable(true)
		WishListAddFrame:EnableMouse(true)
		WishListAddFrame:RegisterForDrag("LeftButton")
		WishListAddFrame:RegisterForDrag("LeftButton", "RightButton")
		WishListAddFrame:SetScript("OnMouseDown", function()
			this:StartMoving()
		end)
		WishListAddFrame:SetScript("OnMouseUp", WishListAddFrame.StopMovingOrSizing)

	local Textur = WishListAddFrame:CreateTexture("AtlasLootPrevTexture","OVERLAY")
		Textur:SetPoint("TOPRIGHT", WishListAddFrame, "TOPRIGHT", -40, -10)
		Textur:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
		Textur:SetHeight(40)
		Textur:SetWidth(40)

	local Text = WishListAddFrame:CreateFontString("AtlasLootAddWishListName","OVERLAY","GameFontNormal")
		Text:SetPoint("TOPLEFT", WishListAddFrame, "TOPLEFT", 10, -5)
		Text:SetText(AL["Wishlist name:"]);
		Text:SetHeight(20)

	local Edit1 = CreateFrame("EditBox", "AtlasLootWishListNewName", WishListAddFrame, "InputBoxTemplate")
		Edit1:SetPoint("LEFT", WishListAddFrame, "TOPLEFT", 15, -37)
		Edit1:SetWidth(250)
		Edit1:SetHeight(32)
		Edit1:SetAutoFocus(false)
		Edit1:SetTextInsets(0, 8, 0, 0)
		Edit1:SetScript("OnEnterPressed", function()
			this:ClearFocus();
			local text = this:GetText();
			curaddname = text
		end)
		Edit1:SetScript("OnShow", function()
			this:SetText(curaddname);
		end)

	local CloseButton = CreateFrame("BUTTON",nil, WishListAddFrame, "UIPanelCloseButton")
		CloseButton:SetPoint("TOPRIGHT", WishListAddFrame, "TOPRIGHT", -5, -5)	

	local WishListIconListSc = CreateFrame("ScrollFrame", "AtlasLootWishlistAddFrameIconList", WishListAddFrame, "UIPanelScrollFrameTemplate")
	local WishlistIconListIn = CreateFrame("Frame", "AtlasLootWishlistAddFrameIconListInhalt", WishListIconListSc)
		WishListIconListSc:SetScrollChild(WishlistIconListIn)
		WishListIconListSc:SetPoint("TOPLEFT", WishListAddFrame, "TOPLEFT", 10, -60)
		WishlistIconListIn:SetPoint("TOPLEFT", WishListIconListSc, "TOPLEFT", 0, 0)
		WishListIconListSc:SetWidth(310)  
		WishListIconListSc:SetHeight(150) 
		WishlistIconListIn:SetWidth(310)  
		WishlistIconListIn:SetHeight(150)  
		WishListIconListSc:SetHorizontalScroll(-50)
		WishListIconListSc:SetVerticalScroll(50)
		WishListIconListSc:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile="", tile = false, tileSize = 0, edgeSize = 0, insets = { left = 0, right = 0, top = 0, bottom = 0 }})
		WishListIconListSc:SetScript("OnVerticalScroll", function()  end)
		WishListIconListSc:EnableMouse(true)
		WishListIconListSc:SetVerticalScroll(0)
		WishListIconListSc:SetHorizontalScroll(0)

	local AddWishlistFr = CreateFrame("BUTTON", "AtlasLottAddEditWishList", WishListIconListSc, "UIPanelButtonTemplate")
		AddWishlistFr:SetHeight(20)
		AddWishlistFr:SetWidth(150)  
		AddWishlistFr:SetPoint("TOPLEFT", WishListIconListSc, "TOPLEFT",0,-1*(AtlasLootWishlistAddFrameIconList:GetHeight() + 5))
		AddWishlistFr:SetText(AL["Add Wishlist"])
		AddWishlistFr:SetScript("OnClick", function()
			if AddWishlistFr:GetText() == AL["Add Wishlist"] then
				cureditshared = false
				curplayername = playerName
				curtabname = GenerateTabNum("own")
			end

			curaddname = Edit1:GetText()
			if curaddicon == "" then
				curaddicon = "Interface\\Icons\\INV_Misc_QuestionMark"
			end
			if curaddicon ~= "" and curtabname ~= "" and curplayername ~= "" then
				if cureditshared then
					local owner = AtlasLootWishList["Shared"][curplayername]
					local list = owner and owner[curtabname]
					if list then
						list["info"] = { curaddname, {}, curaddicon }
					end
				else
					if not AtlasLootWishList["Own"][curplayername] then AtlasLootWishList["Own"][curplayername] = {} end
					local list = AtlasLootWishList["Own"][curplayername][curtabname]
					if not list then
						list = {}
						AtlasLootWishList["Own"][curplayername][curtabname] = list
					end
					local defaults = (type(list["info"]) == "table" and type(list["info"][2]) == "table") and list["info"][2] or { [playerName] = false }
					list["info"] = { curaddname, defaults, curaddicon }
					AtlasLoot_WishlistMarkIndexDirty()
				end
				WishListAddFrame:Hide()
				curaddname = ""
				curaddicon = ""
				curtabname = ""
				curplayername = ""
				cureditshared = false
				AtlasLoot_RefreshWishlists()
			end
		end)

	local AddWishlistIcons = CreateFrame("BUTTON", nil, WishListIconListSc, "UIPanelButtonTemplate")
		AddWishlistIcons:SetHeight(20)
		AddWishlistIcons:SetWidth(150)  
		AddWishlistIcons:SetPoint("TOPLEFT", WishListIconListSc, "TOPLEFT",160,-1*(AtlasLootWishlistAddFrameIconList:GetHeight() + 5))
		AddWishlistIcons:SetText(AL["Show More Icons"])
		AddWishlistIcons:SetScript("OnClick", function()
			if moreIconsLoaded then return end
			for i=211,GetNumMacroIcons() do
				AddTexture(WishlistIconListIn, i)
			end
			moreIconsLoaded = true
			AddWishlistIcons:Disable()
		end)

		WishListAddFrame:SetScript("OnShow", function()
			if firstload then
				for i=1,210 do
					AddTexture(WishlistIconListIn, i)
				end
				firstload = false
			end
			if curaddicon == "" then
				AtlasLootPrevTexture:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
			else
				AtlasLootPrevTexture:SetTexture(curaddicon)
			end
		end)

	-- Add wishlistframe --
	
	local framewidht = InterfaceOptionsFramePanelContainer:GetWidth()
	if AtlasLootWishList["Options"][playerName]["Mark"] ~= true and AtlasLootWishList["Options"][playerName]["Mark"] ~= false then AtlasLootWishList["Options"][playerName]["Mark"] = true end
	if not AtlasLootWishList["Options"][playerName]["markInTable"] then AtlasLootWishList["Options"][playerName]["markInTable"] = "own" end
	if AtlasLootWishList["Options"][playerName]["AllowShareWishlist"] ~= true and AtlasLootWishList["Options"][playerName]["AllowShareWishlist"] ~= false then AtlasLootWishList["Options"][playerName]["AllowShareWishlist"] = true end
	if AtlasLootWishList["Options"][playerName]["AllowShareWishlistInCombat"] ~= true and AtlasLootWishList["Options"][playerName]["AllowShareWishlistInCombat"] ~= false then AtlasLootWishList["Options"][playerName]["AllowShareWishlistInCombat"] = true end
	if AtlasLootWishList["Options"][playerName]["UseDefaultWishlist"] ~= true and AtlasLootWishList["Options"][playerName]["UseDefaultWishlist"] ~= false then AtlasLootWishList["Options"][playerName]["UseDefaultWishlist"] = false end
	if AtlasLootWishList["Options"][playerName]["TooltipWishlistNotes"] ~= true and AtlasLootWishList["Options"][playerName]["TooltipWishlistNotes"] ~= false then AtlasLootWishList["Options"][playerName]["TooltipWishlistNotes"] = true end
	AtlasLoot_InstallWishlistTooltipHook()

	local WishlistOptionsFrame = CreateFrame("FRAME", nil)
		WishlistOptionsFrame.name = AL["Wishlist"]
		WishlistOptionsFrame.parent = AL["AtlasLoot"]

	local WishlistMenuButton = CreateFrame("BUTTON", "AtlasLootWishlistMenuButton", WishlistOptionsFrame, "UIPanelButtonTemplate")
		WishlistMenuButton:SetHeight(22)
		WishlistMenuButton:SetWidth(150)
		WishlistMenuButton:SetPoint("TOPLEFT", WishlistOptionsFrame, "TOPLEFT", 10, -12)
		WishlistMenuButton:SetText("Wishlist Menu")
		WishlistMenuButton:SetScript("OnClick", function()
			AtlasLoot_WishlistOpenOptionsMenu(this)
		end)
		AtlasLoot_WishlistAttachTooltip(WishlistMenuButton, "Wishlist Menu", "Open a compact dropdown for wishlist filters, add/transfer tools, and wishlist behavior options.")

	local WishlistPanelButton = CreateFrame("BUTTON", "AtlasLootWishlistStandalonePanelButton", WishlistOptionsFrame, "UIPanelButtonTemplate")
		WishlistPanelButton:SetHeight(22)
		WishlistPanelButton:SetWidth(170)
		WishlistPanelButton:SetPoint("LEFT", WishlistMenuButton, "RIGHT", 10, 0)
		WishlistPanelButton:SetText("Open Wishlist Panel")
		WishlistPanelButton:SetScript("OnClick", function()
			if AtlasLoot_StandaloneWishlist_Show then AtlasLoot_StandaloneWishlist_Show() end
		end)
		AtlasLoot_WishlistAttachTooltip(WishlistPanelButton, "Wishlist Panel", "Open the large standalone Wishlist workspace.")

	local WishListOwnSc = CreateFrame("ScrollFrame", "AtlasLootWishlistOwnOptionsScrollFrame", WishlistOptionsFrame, "UIPanelScrollFrameTemplate")
	local WishlistOwnIn = CreateFrame("Frame", "AtlasLootWishlistOwnOptionsScrollInhalt", WishListOwnSc)
		WishListOwnSc:SetScrollChild(WishlistOwnIn)
		WishListOwnSc:SetPoint("TOPLEFT", WishlistOptionsFrame, "TOPLEFT", 10, -45)
		WishlistOwnIn:SetPoint("TOPLEFT", WishListOwnSc, "TOPLEFT", 0, 0)
		WishListOwnSc:SetWidth(framewidht-45)  
		WishListOwnSc:SetHeight(345) 
		WishlistOwnIn:SetWidth(framewidht-45)  
		WishlistOwnIn:SetHeight(345)  
		WishListOwnSc:SetHorizontalScroll(-50)
		WishListOwnSc:SetVerticalScroll(50)
		WishListOwnSc:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile="", tile = false, tileSize = 0, edgeSize = 0, insets = { left = 0, right = 0, top = 0, bottom = 0 }})
		WishListOwnSc:SetScript("OnVerticalScroll", function()  end)
		WishListOwnSc:EnableMouse(true)
		WishListOwnSc:SetVerticalScroll(0)
		WishListOwnSc:SetHorizontalScroll(0)
		WishListOwnSc:SetScript("OnUpdate", function()
			local xframewidht = InterfaceOptionsFramePanelContainer:GetWidth()

			if lastframewidht ~= xframewidht then
				WishListOwnSc:SetWidth(xframewidht-45)
				WishlistOwnIn:SetWidth(xframewidht-45)
				AtlasLoot_RefreshWishlists()
				lastframewidht = xframewidht
			end
		end)


	AtlasLoot_RefreshWishlists()

			
	InterfaceOptions_AddCategory(WishlistOptionsFrame)
	OptionsLoadet = true
end

-- **********************************************************************
-- WishListShare:
--	<local>SpamProtect(name)
-- 	ALModule:OnEnable()
--	AtlasLoot_SendWishList(wltab,sendname)
--	AtlasLoot_GetWishList(wlstrg,sendername)
--	ALModule:OnCommReceived(prefix, message, distribution, sender)
-- **********************************************************************

local SpamFilter = {}
local SpamFilterTime = 10
local xwltab = {}

--[[
<local> SpamProtect(name)
Check Spamfilter table
]]
local function SpamProtect(name)
	if not name then return true end
	if SpamFilter[string.lower(name)] then
		if GetTime() - SpamFilter[string.lower(name)] > SpamFilterTime then
			SpamFilter[string.lower(name)] = nil
			return true
		else
			return false
		end
	else
		return true
	end
end

--[[
ALModule:OnEnable()
Register the AceComm channel
]]
function ALModule:OnEnable()
    self:RegisterComm(ShareWishlistPref)
end

--[[
AtlasLoot_SendWishList(wltab,sendname)
Send wishlist request 
Seralize and send wishlist
]]
function AtlasLoot_SendWishList(wltab,sendname)
	if AtlasLoot_WishlistIsSelfName(sendname) then return end
	if not xwltab[sendname] then
		xwltab[sendname] = wltab
		ALModule:SendCommMessage(ShareWishlistPref, "WishlistRequest", "WHISPER", sendname)
	else
		local SplitTable = ALModule:Serialize(wltab)
		ALModule:SendCommMessage(ShareWishlistPref, SplitTable, "WHISPER", sendname)
	end
end

--[[
AtlasLoot_WishlistValidateSharedPayload(wltab)
Validate and sanitize a received wishlist before it reaches SavedVariables.
]]
local function AtlasLoot_WishlistValidateSharedPayload(wltab)
	if type(wltab) ~= "table" or type(wltab["info"]) ~= "table" then
		return nil
	end

	local name = wltab["info"][1]
	local icon = wltab["info"][3]
	if type(name) ~= "string" or name == "" or string.len(name) > 80 or string.find(name, "[%c]") then
		return nil
	end
	if icon == nil or icon == "" then icon = "Interface\\Icons\\INV_Misc_QuestionMark" end
	if type(icon) ~= "string" or string.len(icon) > 256 or string.find(icon, "[%c]") then
		return nil
	end

	local numericKeys = {}
	for key, value in pairs(wltab) do
		if key ~= "info" then
			if type(key) ~= "number" or key < 1 or key ~= math.floor(key) or type(value) ~= "table" then
				return nil
			end
			table.insert(numericKeys, key)
		end
	end
	if #numericKeys > 500 then return nil end
	table.sort(numericKeys)

	local clean = { ["info"] = { name, {}, icon } }
	for _, key in ipairs(numericKeys) do
		local sourceItem = wltab[key]
		local sourceID = tonumber(sourceItem[2])
		if not sourceID or sourceID <= 0 then return nil end

		local item = {}
		for i = 1, 8 do
			local value = sourceItem[i]
			if value ~= nil then
				local valueType = type(value)
				if valueType ~= "string" and valueType ~= "number" and valueType ~= "boolean" then
					return nil
				end
				if valueType == "string" and string.len(value) > 512 then return nil end
				item[i] = value
			end
		end
		item[1] = tonumber(item[1]) or 0
		item[2] = sourceID
		table.insert(clean, item)
	end
	return clean
end

--[[
AtlasLoot_GetWishList(wlstrg,sendername)
Get the Wishlist, Deserialize it and save it in the savedvariables table
]]
function AtlasLoot_GetWishList(wlstrg,sendername)
	if not wlstrg or not sendername then return false end
	if AtlasLoot_WishlistIsSelfName(sendername) then return false end
	if type(wlstrg) ~= "string" or string.len(wlstrg) > 120000 then
		AtlasLoot_WishlistMessage("Rejected an oversized wishlist from "..tostring(sendername)..".")
		return false
	end

	local success, wltab = ALModule:Deserialize(wlstrg)
	if not success then
		AtlasLoot_WishlistMessage("Rejected an unreadable wishlist from "..tostring(sendername)..".")
		return false
	end
	local clean = AtlasLoot_WishlistValidateSharedPayload(wltab)
	if not clean then
		AtlasLoot_WishlistMessage("Rejected malformed wishlist data from "..tostring(sendername)..".")
		return false
	end

	local num = GenerateTabNum("shared", sendername)
	if not AtlasLootWishList["Shared"][sendername] then AtlasLootWishList["Shared"][sendername] = {} end
	AtlasLootWishList["Shared"][sendername][num] = clean
	AtlasLoot_RefreshWishlists()
	return true
end

--[[
ALModule:OnCommReceived(prefix, message, distribution, sender)
Incomming messages from AceComm
]]
function ALModule:OnCommReceived(prefix, message, distribution, sender)
	if prefix ~= ShareWishlistPref then return end
	if message == "SpamProtect" then
		--local _,_,timeleft = string.find( 10-(GetTime() - SpamFilter[string.lower(sender)]), "(%d+)%.")
		--DEFAULT_CHAT_FRAME:AddMessage(BLUE..AL["AtlasLoot"]..": "..RED..AL["You must wait "]..WHITE..timeleft..RED..AL[" seconds before you can send a new Wishlist too "]..WHITE..sender..RED..".");
	elseif message == "FinishSend" then
		SpamFilter[string.lower(sender)] = GetTime()
	elseif message == "AcceptWishlist" then
		AtlasLoot_SendWishList(xwltab[sender],sender)
		xwltab[sender] = nil
	elseif message == "WishlistRequest" then

		if AtlasLootWishList["Options"][playerName]["AllowShareWishlist"] == true then
			if AtlasLootWishList["Options"][playerName]["AllowShareWishlistInCombat"] == true then
				if UnitAffectingCombat("player") then
					ALModule:SendCommMessage(ShareWishlistPref, "CancelWishlist", "WHISPER", sender)
					DEFAULT_CHAT_FRAME:AddMessage(BLUE..AL["AtlasLoot"]..": "..WHITE..sender..RED..AL[" tried to send you a Wishlist. Rejected because you are in combat."]);
				else
					local dialog = StaticPopup_Show("ATLASLOOT_GET_WISHLIST", sender); 
					if ( dialog ) then 
						dialog.data = sender; 
					end
				end
			else
				local dialog = StaticPopup_Show("ATLASLOOT_GET_WISHLIST", sender); 
				if ( dialog ) then 
					dialog.data = sender; 
				end
			end
		else
			ALModule:SendCommMessage(ShareWishlistPref, "CancelWishlist", "WHISPER", sender)
		end
		
	elseif message == "CancelWishlist" then
		DEFAULT_CHAT_FRAME:AddMessage(BLUE..AL["AtlasLoot"]..": "..WHITE..sender..RED..AL[" rejects your Wishlist."]);
		xwltab[sender] = nil
	else
		local senderKey = string.lower(tostring(sender or ""))
		local acceptedAt = AtlasLoot_WishlistAcceptedSenders[senderKey]
		if not acceptedAt or (GetTime() - acceptedAt) > 30 then
			AtlasLoot_WishlistAcceptedSenders[senderKey] = nil
			ALModule:SendCommMessage(ShareWishlistPref, "CancelWishlist", "WHISPER", sender)
			return
		end
		AtlasLoot_WishlistAcceptedSenders[senderKey] = nil

		if SpamProtect(sender) then
			SpamFilter[senderKey] = GetTime()
			AtlasLoot_GetWishList(message,sender)
			ALModule:SendCommMessage(ShareWishlistPref, "FinishSend", "WHISPER", sender)
		else
			ALModule:SendCommMessage(ShareWishlistPref, "SpamProtect", "WHISPER", sender)
		end
	end
end

--[[
StaticPopupDialogs["ATLASLOOT_GET_WISHLIST"]
This is shown, if you want too share a wishlist
]]
StaticPopupDialogs["ATLASLOOT_SEND_WISHLIST"] = {
	text = AL["Send Wishlist (%s) to"],
	button1 = AL["Send"],
	button2 = AL["Cancel"],
	OnShow = function()
		this:SetFrameStrata("TOOLTIP");
	end,
	OnAccept = function()
		local name = getglobal(this:GetParent():GetName().."EditBox"):GetText()
		if AtlasLoot_WishlistIsSelfName(name) then
			DEFAULT_CHAT_FRAME:AddMessage(BLUE..AL["AtlasLoot"]..": "..RED..AL["You can't send Wishlists to yourself."]);
			curtabname = ""
			curplayername = ""
		elseif name == "" then

		else
			if SpamProtect(string.lower(name)) then
				AtlasLoot_SendWishList(AtlasLootWishList["Own"][curplayername][curtabname],name)
				curtabname = ""
				curplayername = ""
			else
				local _,_,timeleft = string.find( 10-(GetTime() - SpamFilter[string.lower(name)]), "(%d+)%.")
				DEFAULT_CHAT_FRAME:AddMessage(BLUE..AL["AtlasLoot"]..": "..RED..AL["You must wait "]..WHITE..timeleft..RED..AL[" seconds before you can send a new Wishlist to "]..WHITE..name..RED..".");
			end
		end
	end,
	OnCancel = function ()
		curtabname = ""
		curplayername = ""
	end,
	hasEditBox = 1,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1
};

-- Standalone configuration helpers.  Keep the realm-aware character key and
-- wishlist-local state encapsulated in this file so the new GUI does not need
-- to reproduce migration logic.
local function AtlasLoot_WishlistEnsureStandaloneOptions()
    if not AtlasLootWishList then AtlasLootWishList = {} end
    if not AtlasLootWishList["Own"] then AtlasLootWishList["Own"] = {} end
    if not AtlasLootWishList["Shared"] then AtlasLootWishList["Shared"] = {} end
    if not AtlasLootWishList["Options"] then AtlasLootWishList["Options"] = {} end
    if not AtlasLootWishList["Own"][playerName] then AtlasLootWishList["Own"][playerName] = {} end
    if not AtlasLootWishList["Options"][playerName] then AtlasLootWishList["Options"][playerName] = {} end

    local options = AtlasLootWishList["Options"][playerName]
    if options["Mark"] ~= true and options["Mark"] ~= false then options["Mark"] = true end
    if not options["markInTable"] then options["markInTable"] = "own" end
    if options["AllowShareWishlist"] ~= true and options["AllowShareWishlist"] ~= false then options["AllowShareWishlist"] = true end
    if options["AllowShareWishlistInCombat"] ~= true and options["AllowShareWishlistInCombat"] ~= false then options["AllowShareWishlistInCombat"] = true end
    if options["UseDefaultWishlist"] ~= true and options["UseDefaultWishlist"] ~= false then options["UseDefaultWishlist"] = false end
    if options["TooltipWishlistNotes"] ~= true and options["TooltipWishlistNotes"] ~= false then options["TooltipWishlistNotes"] = true end
    return options
end

function AtlasLoot_WishlistGetStandaloneOptions()
    return AtlasLoot_WishlistEnsureStandaloneOptions()
end

function AtlasLoot_WishlistOpenAddFrame()
    AtlasLoot_WishlistEnsureStandaloneOptions()
    curaddname = ""
    curaddicon = ""
    curtabname = ""
    curplayername = playerName
    cureditshared = false
    if AtlasLootWishList_AddFrame then AtlasLootWishList_AddFrame:Show() end
    if AtlasLottAddEditWishList then AtlasLottAddEditWishList:SetText(AL["Add Wishlist"]) end
end

function AtlasLoot_WishlistGetStandaloneCounts()
    AtlasLoot_WishlistEnsureStandaloneOptions()
    local ownCount = 0
    local sharedCount = 0
    local own = AtlasLootWishList["Own"][playerName]
    if type(own) == "table" then
        ownCount = #AtlasLoot_WishlistSortedKeys(own)
    end
    for _, lists in pairs(AtlasLootWishList["Shared"] or {}) do
        if type(lists) == "table" then
            sharedCount = sharedCount + #AtlasLoot_WishlistSortedKeys(lists)
        end
    end
    return ownCount, sharedCount, playerName
end


-- Standalone wishlist library API. These helpers expose the existing wishlist
-- model to the custom configuration frame without duplicating realm migration.
local function AtlasLoot_WishlistStandaloneEntry(owner, key, list, shared)
    if type(list) ~= "table" or type(list["info"]) ~= "table" then return nil end
    local itemCount = 0
    for _, item in ipairs(list) do
        if type(item) == "table" then itemCount = itemCount + 1 end
    end
    local defaults = list["info"][2]
    return {
        owner = owner,
        ownerLabel = AtlasLoot_WishlistDisplayOwner(owner),
        key = key,
        name = AtlasLoot_WishlistListName(list),
        icon = AtlasLoot_WishlistListIcon(list),
        items = itemCount,
        shared = shared and true or false,
        current = (owner == playerName),
        isDefault = type(defaults) == "table" and defaults[playerName] == true or false,
    }
end

function AtlasLoot_WishlistGetStandaloneLibrary(mode)
    AtlasLoot_WishlistEnsureStandaloneOptions()
    local out = {}
    mode = mode or "all"

    local function AddOwner(root, owner, shared)
        local lists = root and root[owner]
        if type(lists) ~= "table" then return end
        for _, key in ipairs(AtlasLoot_WishlistSortedKeys(lists)) do
            local entry = AtlasLoot_WishlistStandaloneEntry(owner, key, lists[key], shared)
            if entry then table.insert(out, entry) end
        end
    end

    if mode == "current" then
        AddOwner(AtlasLootWishList["Own"], playerName, false)
    elseif mode == "shared" then
        for _, owner in ipairs(AtlasLoot_WishlistSortedOwners(AtlasLootWishList["Shared"])) do
            AddOwner(AtlasLootWishList["Shared"], owner, true)
        end
    else
        AddOwner(AtlasLootWishList["Own"], playerName, false)
        for _, owner in ipairs(AtlasLoot_WishlistSortedOwners(AtlasLootWishList["Own"])) do
            if owner ~= playerName then AddOwner(AtlasLootWishList["Own"], owner, false) end
        end
    end
    return out, playerName
end

function AtlasLoot_WishlistGetStandaloneSummary()
    AtlasLoot_WishlistEnsureStandaloneOptions()
    local ownLists, ownCharacters, sharedLists = 0, 0, 0
    for _, lists in pairs(AtlasLootWishList["Own"] or {}) do
        if type(lists) == "table" then
            ownCharacters = ownCharacters + 1
            ownLists = ownLists + #AtlasLoot_WishlistSortedKeys(lists)
        end
    end
    for _, lists in pairs(AtlasLootWishList["Shared"] or {}) do
        if type(lists) == "table" then
            sharedLists = sharedLists + #AtlasLoot_WishlistSortedKeys(lists)
        end
    end
    return ownLists, ownCharacters, sharedLists, playerName
end

function AtlasLoot_WishlistStandaloneMove(owner, key, shared, direction)
    local container = AtlasLoot_GetWishlistContainer(shared and true or false, owner)
    local moved = AtlasLoot_MoveWishlist(container, key, tonumber(direction) or 0)
    if not moved then
        AtlasLoot_WishlistMessage((tonumber(direction) or 0) < 0 and "Wishlist is already at the top." or "Wishlist is already at the bottom.")
    end
    return moved
end

function AtlasLoot_WishlistStandaloneSetDefault(owner, key)
    local root = AtlasLootWishList and AtlasLootWishList["Own"]
    local selectedList = root and root[owner] and root[owner][key]
    if not selectedList or type(selectedList["info"]) ~= "table" then return false end
    if type(selectedList["info"][2]) ~= "table" then selectedList["info"][2] = {} end
    local selectedWasDefault = selectedList["info"][2][playerName] == true

    for ownOwner, lists in pairs(root or {}) do
        if type(lists) == "table" then
            for _, listKey in ipairs(AtlasLoot_WishlistSortedKeys(lists)) do
                local list = lists[listKey]
                if list and type(list["info"]) == "table" then
                    if type(list["info"][2]) ~= "table" then list["info"][2] = {} end
                    list["info"][2][playerName] = (ownOwner == owner and listKey == key and not selectedWasDefault) or false
                end
            end
        end
    end
    AtlasLoot_RefreshWishlists()
    return true
end

function AtlasLoot_WishlistStandaloneOpen(owner, key, shared)
    local container = AtlasLoot_GetWishlistContainer(shared and true or false, owner)
    local list = container and container[key]
    if not list or type(list["info"]) ~= "table" then return false end
    currentPage = 1
    if shared then
        lastWishListtyp = "addShared"
        lastWishListarg2 = owner
        lastWishListarg3 = key
    elseif owner == playerName then
        lastWishListtyp = "addOwn"
        lastWishListarg2 = key
        lastWishListarg3 = nil
    else
        lastWishListtyp = "addOther"
        lastWishListarg2 = owner
        lastWishListarg3 = key
    end
    AtlasLoot_ShowWishList()
    return true
end

function AtlasLoot_WishlistStandaloneEdit(owner, key, shared)
    local container = AtlasLoot_GetWishlistContainer(shared and true or false, owner)
    local list = container and container[key]
    if not list or type(list["info"]) ~= "table" then return false end
    curaddname = tostring(list["info"][1] or "")
    curaddicon = tostring(list["info"][3] or "Interface\\Icons\\INV_Misc_QuestionMark")
    curtabname = key
    curplayername = owner
    cureditshared = shared and true or false
    if AtlasLootWishList_AddFrame then AtlasLootWishList_AddFrame:Show() end
    if AtlasLottAddEditWishList then AtlasLottAddEditWishList:SetText(AL["Edit Wishlist"]) end
    return true
end

function AtlasLoot_WishlistStandaloneDelete(owner, key, shared)
    local container = AtlasLoot_GetWishlistContainer(shared and true or false, owner)
    local list = container and container[key]
    if not list or type(list["info"]) ~= "table" then return false end
    curtabname = key
    curplayername = owner
    cureditshared = shared and true or false
    StaticPopup_Show(shared and "ATLASLOOT_DELETE_SHARED_WISHLIST" or "ATLASLOOT_DELETE_WISHLIST", AtlasLoot_WishlistListName(list))
    return true
end

function AtlasLoot_WishlistStandaloneShare(owner, key)
    local container = AtlasLoot_GetWishlistContainer(false, owner)
    local list = container and container[key]
    if not list or type(list["info"]) ~= "table" then return false end
    curtabname = key
    curplayername = owner
    StaticPopup_Show("ATLASLOOT_SEND_WISHLIST", AtlasLoot_WishlistListName(list))
    return true
end

-- Large standalone Wishlist panel API.  The panel reads from the same SavedVariables
-- tables as the classic manager; no duplicate Wishlist database is introduced.
function AtlasLoot_WishlistStandaloneGetDetail(owner, key, shared)
    local container = AtlasLoot_GetWishlistContainer(shared and true or false, owner)
    local list = container and container[key]
    if not list or type(list["info"]) ~= "table" then return nil end
    local defaults = list["info"][2]
    local detail = {
        owner = owner,
        ownerLabel = AtlasLoot_WishlistDisplayOwner(owner),
        key = key,
        name = AtlasLoot_WishlistListName(list),
        icon = AtlasLoot_WishlistListIcon(list),
        shared = shared and true or false,
        isDefault = type(defaults) == "table" and defaults[playerName] == true or false,
        itemCount = 0,
        items = {},
    }
    for index, item in ipairs(list) do
        if type(item) == "table" then
            local id = item[2]
            local cleanName = tostring(item[4] or "")
            if AtlasLoot_FixText then cleanName = AtlasLoot_FixText(cleanName) end
            local link, texture = nil, nil
            local numericID = tonumber(id)
            if numericID then
                local _, itemLink, _, _, _, _, _, _, _, itemTexture = GetItemInfo(numericID)
                link = itemLink
                texture = itemTexture
            elseif tonumber(item[3]) and GetItemIcon then
                texture = GetItemIcon(tonumber(item[3]))
            end
            table.insert(detail.items, {
                rawIndex = index,
                id = id,
                icon = texture or item[3] or "Interface\\Icons\\INV_Misc_QuestionMark",
                name = item[4],
                cleanName = cleanName,
                displayName = link or cleanName,
                lootPage = AtlasLoot_FixText and AtlasLoot_FixText(tostring(item[5] or "")) or tostring(item[5] or ""),
                sourcePage = item[8],
            })
            detail.itemCount = detail.itemCount + 1
        end
    end
    return detail
end

function AtlasLoot_WishlistStandaloneRemoveItem(owner, key, shared, rawIndex)
    local container = AtlasLoot_GetWishlistContainer(shared and true or false, owner)
    local list = container and container[key]
    rawIndex = tonumber(rawIndex)
    if not list or not rawIndex or type(list[rawIndex]) ~= "table" then return false end
    local item = list[rawIndex]
    local itemName = AtlasLoot_FixText and AtlasLoot_FixText(tostring(item[4] or "Item")) or tostring(item[4] or "Item")
    local listName = AtlasLoot_WishlistListName(list)
    local displayItem = itemName
    local itemID = tonumber(item[2])
    if itemID then
        local _, itemLink = GetItemInfo(itemID)
        if itemLink then displayItem = itemLink end
    end
    table.remove(list, rawIndex)
    if not shared then AtlasLoot_WishlistMarkIndexDirty() end
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffFF9900AtlasLoot Wishlist:|r |cff55ff55Removed|r "..displayItem.." from |cffffffff"..listName.."|r.")
    end
    AtlasLoot_RefreshWishlists()
    return true
end

function AtlasLoot_WishlistStandaloneOpenSource(owner, key, shared, rawIndex)
    local container = AtlasLoot_GetWishlistContainer(shared and true or false, owner)
    local list = container and container[key]
    rawIndex = tonumber(rawIndex)
    local item = list and rawIndex and list[rawIndex]
    if type(item) ~= "table" or not item[8] then return false end
    local dataID, dataSource = strsplit("|", item[8])
    if not dataID or not dataSource or not AtlasLoot_IsLootTableAvailable(dataID) then return false end
    if AtlasLootDefaultFrame then AtlasLootDefaultFrame:Show() end
    local title = (AtlasLoot_TableNames[dataID] and AtlasLoot_TableNames[dataID][1]) or (AtlasLoot_FixText and AtlasLoot_FixText(tostring(item[5] or dataID)) or tostring(item[5] or dataID))
    local anchor = pFrame or { "TOPLEFT", "AtlasLootDefaultFrame_LootBackground", "TOPLEFT", "2", "-2" }
    AtlasLoot_ShowItemsFrame(dataID, dataSource, title, anchor)
    return true
end

function AtlasLoot_WishlistOpenTransferFrame()
    AtlasLoot_WishlistEnsureStandaloneOptions()
    if AtlasLoot_StandaloneWishlist_ShowTransfer then
        return AtlasLoot_StandaloneWishlist_ShowTransfer()
    end
    if AtlasLoot_StandaloneWishlist_Show then
        AtlasLoot_StandaloneWishlist_Show()
    end
    return nil
end
