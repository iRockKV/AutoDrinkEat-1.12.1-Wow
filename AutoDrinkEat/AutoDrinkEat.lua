-- ============================================================================
-- Item Lists (1.12.1 English Client - Order: Mage -> BG -> Normal)
-- ============================================================================

local MAGE_WATER = {
	"Conjured Crystal Water",
	"Conjured Sparkling Water",
	"Conjured Mineral Water",
	"Conjured Spring Water",
	"Conjured Purified Water",
	"Conjured Fresh Water",
	"Conjured Water",
}

local MAGE_FOOD = {
	"Conjured Cinnamon Roll",
	"Conjured Sweet Roll",
	"Conjured Sourdough",
	"Conjured Pumpernickel",
	"Conjured Rye",
	"Conjured Bread",
	"Conjured Muffin",
}

local BG_WATER = {
	"Bottled Alterac Spring Water",
	"Alterac Manna Biscuit",
	"Enriched Manna Biscuit",
}

local BG_FOOD = {
	"Alterac Manna Biscuit",
	"Enriched Manna Biscuit",
	"Warsong Gulch Enriched Ration",
	"Warsong Gulch Field Ration",
	"Warsong Gulch Iron Ration",
	"Arathi Basin Enriched Ration",
	"Arathi Basin Field Ration",
	"Arathi Basin Iron Ration",
}

local NORMAL_WATER = {
	"Morning Glory Dew",
	"Blessed Sunfruit Juice",
	"Moonberry Juice",
	"Sweet Nectar",
	"Melon Juice",
	"Ice Cold Milk",
	"Refreshing Spring Water",
	"Bubbling Water",	
}

local NORMAL_FOOD = {
	"Alterac Swiss",
	"Spinefin Halibut",
	"Roasted Quail",
	"Cured Ham Steak",
	"Dried King Bolete",
	"Deep Fried Plantains",
	"Mutton Chop",
	"Wild Hog Shank",
	"Tough Hunk of Bread",
}

-- ============================================================================
-- Helpers
-- ============================================================================

local lastComboUse = 0
local drinkLockUntil = 0
local eatLockUntil = 0

local function BuildPriorityList(isWater)
	local list = {}

	for _, item in ipairs(isWater and MAGE_WATER or MAGE_FOOD) do
		table.insert(list, item)
	end

	for _, item in ipairs(isWater and BG_WATER or BG_FOOD) do
		table.insert(list, item)
	end

	for _, item in ipairs(isWater and NORMAL_WATER or NORMAL_FOOD) do
		table.insert(list, item)
	end

	return list
end

local function IsComboItem(name)
	if not name then return false end
	local low = string.lower(name)
	return string.find(low, "ration", 1, true) or string.find(low, "biscuit", 1, true)
end

local function HasBuffTexture(texturePart)
	local needle = string.lower(texturePart)
	local i = 0
	while GetPlayerBuff(i) >= 0 do
		local index = GetPlayerBuff(i)
		local tex = GetPlayerBuffTexture(index)
		if tex and string.find(string.lower(tex), needle, 1, true) then
			return true
		end
		i = i + 1
	end
	return false
end

local function IsAlreadyDrinking()
	return HasBuffTexture("inv_drink") or GetTime() < drinkLockUntil
end

local function IsAlreadyEating()
	return HasBuffTexture("inv_misc_fork&knife") or GetTime() < eatLockUntil
end

local function FindBestItem(itemList)
	for _, itemName in ipairs(itemList) do
		local searchPattern = string.lower(itemName)
		for bag = 0, 4 do
			local numSlots = GetContainerNumSlots(bag)
			if numSlots and numSlots > 0 then
				for slot = 1, numSlots do
					local link = GetContainerItemLink(bag, slot)
					if link then
						local _, _, nameInLink = string.find(link, "%[(.-)%]")
						if nameInLink and string.lower(nameInLink) == searchPattern then
							local _, itemCount = GetContainerItemInfo(bag, slot)
							return bag, slot, itemCount, nameInLink
						end
					end
				end
			end
		end
	end
	return nil, nil, 0, nil
end

-- ============================================================================
-- Core Actions
-- ============================================================================

function ADE_Drink()
	if UnitPowerType("player") ~= 0 then return end
	if UnitMana("player") >= UnitManaMax("player") then return end
	if IsAlreadyDrinking() then return end

	local bag, slot, _, foundName = FindBestItem(BuildPriorityList(true))
	if not bag or not slot then return end

	if IsComboItem(foundName) and (IsAlreadyEating() or (GetTime() - lastComboUse) < 0.5) then
		return
	end

	local _, duration = GetContainerItemCooldown(bag, slot)
	if not duration or duration == 0 then
		UseContainerItem(bag, slot)
		if IsComboItem(foundName) then
			lastComboUse = GetTime()
		end
	end
end

function ADE_Eat()
	if UnitHealth("player") >= UnitHealthMax("player") then return end
	if IsAlreadyEating() then return end

	local bag, slot, _, foundName = FindBestItem(BuildPriorityList(false))
	if not bag or not slot then return end

	if IsComboItem(foundName) and (IsAlreadyDrinking() or (GetTime() - lastComboUse) < 0.5) then
		return
	end

	local _, duration = GetContainerItemCooldown(bag, slot)
	if not duration or duration == 0 then
		UseContainerItem(bag, slot)
		if IsComboItem(foundName) then
			lastComboUse = GetTime()
		end
	end
end

function ADE_DrinkAndEat()
	ADE_Drink()
	ADE_Eat()
end

-- ============================================================================
-- Events (Lock nur bei echtem Trink-/Ess-Start)
-- ============================================================================

local f = CreateFrame("Frame")
f:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_BUFFS")
f:RegisterEvent("PLAYER_AURAS_CHANGED")
f:SetScript("OnEvent", function()
	if event == "CHAT_MSG_SPELL_PERIODIC_SELF_BUFFS" and arg1 then
		local msg = string.lower(arg1)
		if string.find(msg, "drink", 1, true) then
			drinkLockUntil = GetTime() + 1.0
		end
		if string.find(msg, "food", 1, true) then
			eatLockUntil = GetTime() + 1.0
		end
	elseif event == "PLAYER_AURAS_CHANGED" then
		if HasBuffTexture("inv_drink") then
			drinkLockUntil = GetTime() + 0.5
		end
		if HasBuffTexture("inv_misc_fork&knife") then
			eatLockUntil = GetTime() + 0.5
		end
	end
end)

-- ============================================================================
-- Slash Commands
-- ============================================================================

SLASH_ADEDRINK1 = "/autodrink"
SlashCmdList["ADEDRINK"] = ADE_Drink

SLASH_ADEEAT1 = "/autoeat"
SlashCmdList["ADEEAT"] = ADE_Eat

SLASH_ADEREST1 = "/autorest"
SlashCmdList["ADEREST"] = ADE_DrinkAndEat