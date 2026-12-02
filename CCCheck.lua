-- CCCheck
-- Shows which crowd control works on an NPC: on its tooltip and as a little icon strip by your
-- target. Based on creature type (Polymorph on Humanoids/Beasts, Shackle on Undead...), flags
-- bosses, and learns per-mob immunities from your own casts: if your CC lands it's marked as
-- working on that mob; if the mob shrugs it off twice, it's marked immune.

local ADDON_NAME = ...
local db
local IsSecret = issecretvalue or function() return false end

local function Print(msg) print("|cffd98cffCCCheck|r: " .. msg) end

------------------------------------------------------------------------
-- Crowd control spells. types = creature types it works on ("*" = any type).
-- aura = the debuff name it puts on the target (for learning).
------------------------------------------------------------------------

local CC = {
	{ name = "Polymorph", id = 118, class = "MAGE", types = { Humanoid = 1, Beast = 1, Critter = 1 } },
	{ name = "Sap", id = 6770, class = "ROGUE", types = { Humanoid = 1 }, note = "out of combat only" },
	{ name = "Hibernate", id = 2637, class = "DRUID", types = { Beast = 1, Dragonkin = 1 } },
	{ name = "Shackle Undead", id = 9484, class = "PRIEST", types = { Undead = 1 } },
	{ name = "Banish", id = 710, class = "WARLOCK", types = { Demon = 1, Elemental = 1 } },
	{ name = "Fear", id = 5782, class = "WARLOCK", types = { ["*"] = 1 }, note = "runs around - can pull more" },
	{ name = "Seduction", id = 6358, class = "WARLOCK", types = { Humanoid = 1 }, note = "Succubus" },
	{ name = "Enslave Demon", id = 1098, class = "WARLOCK", types = { Demon = 1 } },
	{ name = "Freezing Trap", id = 1499, class = "HUNTER", types = { ["*"] = 1 }, aura = "Freezing Trap Effect" },
	{ name = "Scare Beast", id = 1513, class = "HUNTER", types = { Beast = 1 } },
	{ name = "Turn Undead", id = 2878, class = "PALADIN", types = { Undead = 1 } },
	{ name = "Repentance", id = 20066, class = "PALADIN", types = { Humanoid = 1, Demon = 1, Dragonkin = 1, Giant = 1, Undead = 1 } },
	{ name = "Hex", id = 51514, class = "SHAMAN", types = { Humanoid = 1, Beast = 1 } },
}
local CC_BY_NAME = {}
for _, c in ipairs(CC) do CC_BY_NAME[c.name] = c; c.aura = c.aura or c.name end


------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------

-- Do you (or your pet - Seduction is the Succubus's) know this spell? IDs are rank 1, which
-- you learn first, so knowing any rank counts.
local function Known(c)
	if IsPlayerSpell then
		local ok, v = pcall(IsPlayerSpell, c.id)
		if ok and v then return true end
	end
	if IsSpellKnown then
		local ok, v = pcall(IsSpellKnown, c.id, true) -- pet spellbook
		if ok and v then return true end
	end
	return false
end

local function Icon(c)
	if C_Spell and C_Spell.GetSpellTexture then
		local t = C_Spell.GetSpellTexture(c.id)
		if t then return t end
	end
	return GetSpellTexture and GetSpellTexture(c.id) or 134400
end

local function NpcID(unit)
	local ok, guid = pcall(UnitGUID, unit)
	if not ok or not guid or IsSecret(guid) then return nil end
	local kind, _, _, _, _, id = strsplit("-", guid)
	if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end

local function Safe(f, ...)
	local ok, v = pcall(f, ...)
	if ok and not IsSecret(v) then return v end
end

-- Info about a unit: nil if it's not an NPC we can say anything about.
local function Assess(unit)
	if not UnitExists(unit) or UnitIsPlayer(unit) then return nil end
	if Safe(UnitIsFriend, "player", unit) then return nil end
	local ctype = Safe(UnitCreatureType, unit) or "Not specified"
	local class = Safe(UnitClassification, unit)
	local level = Safe(UnitLevel, unit)
	local id = NpcID(unit)
	local boss = class == "worldboss" or ((class == "elite" or class == "rareelite") and level == -1)
	local learnedImmune = id and db.immune[id] or {}
	local learnedWorks = id and db.works[id] or {}

	local results = {}
	for _, c in ipairs(CC) do
		local byType = c.types["*"] or c.types[ctype]
		local status
		if learnedWorks[c.name] then status = "works-seen"
		elseif (learnedImmune[c.name] or 0) >= 2 then status = "immune-seen"
		elseif boss then status = byType and "boss" or nil
		elseif byType then status = "works"
		end
		if status then results[#results + 1] = { cc = c, status = status, known = Known(c) } end
	end
	return { ctype = ctype, boss = boss, id = id, results = results }
end

------------------------------------------------------------------------
-- Tooltip
------------------------------------------------------------------------

local function Line(r)
	local mine = r.known and "|cffffffff" or "|cff9d9d9d"
	if r.status == "works-seen" then return mine .. r.cc.name .. "|r |cff66ccff(seen working)|r" end
	if r.status == "immune-seen" then return "|cffff5050" .. r.cc.name .. " - immune (seen)|r" end
	if r.status == "boss" then return "|cffff9944" .. r.cc.name .. " - probably immune (boss)|r" end
	return mine .. r.cc.name .. "|r" .. (r.cc.note and (" |cff888888(" .. r.cc.note .. ")|r") or "")
end

local function AddTooltip(tt, unit)
	if not db or db.noTooltip then return end
	local a = Assess(unit)
	if not a then return end
	-- Bosses: one short line instead of listing every spell as "probably immune"
	local seen = false
	for _, r in ipairs(a.results) do if r.status == "works-seen" then seen = true end end
	if a.boss and not seen then
		tt:AddLine("CC: boss - immune to most crowd control", 1, 0.55, 0.25)
		tt:Show()
		return
	end
	local works, mineWorks = {}, {}
	for _, r in ipairs(a.results) do
		if db.allClasses or r.known or r.status == "immune-seen" then
			works[#works + 1] = r
			if r.known and (r.status == "works" or r.status == "works-seen") then mineWorks[#mineWorks + 1] = r end
		end
	end
	if #works == 0 then
		if #a.results == 0 then
			tt:AddLine("CC: nothing works on this (" .. a.ctype .. ")", 1, 0.4, 0.4)
		else
			tt:AddLine("CC: none of yours work on this (" .. a.ctype .. ")", 0.7, 0.7, 0.7)
		end
		tt:Show()
		return
	end
	local parts = {}
	for _, r in ipairs(works) do parts[#parts + 1] = Line(r) end
	tt:AddLine("CC: " .. table.concat(parts, ", "), 0.85, 0.55, 1, true)
	tt:Show()
end

local function HookTooltip()
	if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt)
			if tt ~= GameTooltip then return end
			local ok, _, unit = pcall(tt.GetUnit, tt)
			if ok and unit and not IsSecret(unit) then AddTooltip(tt, unit) end
		end)
	elseif GameTooltip.HookScript then
		GameTooltip:HookScript("OnTooltipSetUnit", function(tt)
			local _, unit = tt:GetUnit()
			if unit then AddTooltip(tt, unit) end
		end)
	end
end

------------------------------------------------------------------------
-- Target icon strip
------------------------------------------------------------------------

local strip
local function CreateStrip()
	strip = CreateFrame("Frame", "CCCheckStrip", UIParent)
	strip:SetSize(200, 24)
	strip:SetClampedToScreen(true)
	strip:SetMovable(true)
	strip:EnableMouse(true)
	strip:RegisterForDrag("LeftButton")
	strip:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then self:StartMoving() end end)
	strip:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p, _, rp, x, y = self:GetPoint()
		db.stripPos = { p, rp, x, y }
	end)
	local p = db.stripPos
	if p then strip:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	elseif TargetFrame then strip:SetPoint("BOTTOMLEFT", TargetFrame, "TOPLEFT", 8, -4)
	else strip:SetPoint("CENTER", 0, 200) end
	strip.label = strip:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	strip.label:SetPoint("LEFT", 0, 0)
	strip.label:SetText("CC:")
	strip.icons = {}
	strip:Hide()
end

local function StripIcon(i)
	local b = strip.icons[i]
	if b then return b end
	b = CreateFrame("Frame", nil, strip)
	b:SetSize(22, 22)
	b:SetPoint("LEFT", strip.label, "RIGHT", 4 + (i - 1) * 25, 0)
	b.tex = b:CreateTexture(nil, "ARTWORK")
	b.tex:SetAllPoints()
	b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b.border = b:CreateTexture(nil, "BACKGROUND")
	b.border:SetPoint("TOPLEFT", -2, 2)
	b.border:SetPoint("BOTTOMRIGHT", 2, -2)
	b.x = b:CreateFontString(nil, "OVERLAY", "GameFontRedLarge")
	b.x:SetPoint("CENTER")
	b.x:SetText("X")
	b:EnableMouse(true)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(self.r.cc.name)
		GameTooltip:AddLine(Line(self.r), 1, 1, 1)
		GameTooltip:AddLine("Shift-drag the strip to move it", 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	strip.icons[i] = b
	return b
end

local function UpdateStrip()
	if not strip then return end
	if db.noStrip then strip:Hide() return end
	local a = Assess("target")
	if not a then strip:Hide() return end
	local shown = {}
	for _, r in ipairs(a.results) do
		if r.known or db.allClasses then shown[#shown + 1] = r end
	end
	if #shown == 0 then strip:Hide() return end
	for i, r in ipairs(shown) do
		local b = StripIcon(i)
		b.r = r
		b.tex:SetTexture(Icon(r.cc))
		local bad = r.status == "immune-seen" or r.status == "boss"
		b.tex:SetDesaturated(bad or not r.known)
		b.x:SetShown(r.status == "immune-seen")
		if r.status == "works-seen" then b.border:SetColorTexture(0.3, 0.7, 1, 1)
		elseif bad then b.border:SetColorTexture(0.8, 0.2, 0.2, 1)
		else b.border:SetColorTexture(0.2, 0.8, 0.3, 1) end
		b:Show()
	end
	for i = #shown + 1, #strip.icons do strip.icons[i]:Hide() end
	strip:Show()
end

------------------------------------------------------------------------
-- Learning from your casts
------------------------------------------------------------------------

local function TargetHasAura(name)
	local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
	if not get then return nil end
	for i = 1, 40 do
		local ok, a = pcall(get, "target", i, "HARMFUL")
		if not ok then return nil end
		if not a then return false end
		if IsSecret(a.name) then return nil end
		if a.name == name then return true end
	end
	return false
end

local function Learn(cc, guid, id)
	C_Timer.After(0.5, function()
		local ok, now = pcall(UnitGUID, "target")
		if not ok or IsSecret(now) or now ~= guid or UnitIsDead("target") then return end
		local has = TargetHasAura(cc.aura)
		if has == nil then return end -- can't read auras right now
		if has then
			db.works[id] = db.works[id] or {}
			if not db.works[id][cc.name] then
				db.works[id][cc.name] = true
				if db.immune[id] then db.immune[id][cc.name] = nil end
			end
		else
			db.immune[id] = db.immune[id] or {}
			db.immune[id][cc.name] = (db.immune[id][cc.name] or 0) + 1
			if db.immune[id][cc.name] == 2 then
				Print(("%s seems immune to %s - noted."):format(UnitName("target") or "That mob", cc.name))
			end
		end
		UpdateStrip()
	end)
end

------------------------------------------------------------------------
-- Events & slash
------------------------------------------------------------------------

local ev = CreateFrame("Frame")
local function Listen(e, unit)
	if unit then
		if not pcall(ev.RegisterUnitEvent, ev, e, unit) then pcall(ev.RegisterEvent, ev, e) end
	else
		pcall(ev.RegisterEvent, ev, e)
	end
end
Listen("ADDON_LOADED")
Listen("PLAYER_LOGIN")
Listen("PLAYER_TARGET_CHANGED")
Listen("SPELLS_CHANGED")
Listen("UNIT_SPELLCAST_SUCCEEDED", "player")
ev:SetScript("OnEvent", function(self, event, arg1, arg2, arg3)
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON_NAME then return end
		CCCheckDB = CCCheckDB or {}
		db = CCCheckDB
		db.immune = db.immune or {}
		db.works = db.works or {}
		HookTooltip()
		return
	end
	if not db then return end
	if event == "PLAYER_LOGIN" then
		CreateStrip()
		UpdateStrip()
	elseif event == "PLAYER_TARGET_CHANGED" or event == "SPELLS_CHANGED" then
		UpdateStrip()
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if arg1 ~= "player" or IsSecret(arg3) then return end
		local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(arg3) or (GetSpellInfo and GetSpellInfo(arg3))
		local cc = name and CC_BY_NAME[name]
		if not cc or cc.name == "Freezing Trap" then return end -- traps aren't cast on the target
		local ok, guid = pcall(UnitGUID, "target")
		local id = NpcID("target")
		if ok and guid and id and not IsSecret(guid) then Learn(cc, guid, id) end
	end
end)

SLASH_CCCHECK1 = "/cccheck"
SLASH_CCCHECK2 = "/ccinfo"
SlashCmdList.CCCHECK = function(msg)
	msg = strtrim(msg or ""):lower()
	if msg == "all" then
		db.allClasses = not db.allClasses
		Print(db.allClasses and "showing every class's crowd control (yours in white, others grey)." or "showing only crowd control you know.")
		UpdateStrip()
	elseif msg == "strip" then
		db.noStrip = not db.noStrip
		Print("target icon strip " .. (db.noStrip and "off." or "on. Shift-drag it to move it."))
		UpdateStrip()
	elseif msg == "tooltip" then
		db.noTooltip = not db.noTooltip
		Print("tooltip line " .. (db.noTooltip and "off." or "on."))
	elseif msg == "reset" then
		db.stripPos = nil
		strip:ClearAllPoints()
		if TargetFrame then strip:SetPoint("BOTTOMLEFT", TargetFrame, "TOPLEFT", 8, -4) else strip:SetPoint("CENTER", 0, 200) end
	elseif msg == "forget" then
		db.immune, db.works = {}, {}
		Print("forgot every learned immunity.")
		UpdateStrip()
	elseif msg == "" or msg == "target" then
		local a = Assess("target")
		if not a then Print("target an enemy NPC first.") return end
		Print(("%s - %s%s"):format(UnitName("target") or "?", a.ctype, a.boss and " (boss)" or ""))
		if #a.results == 0 then Print("no crowd control works on it.") end
		for _, r in ipairs(a.results) do Print("  " .. Line(r) .. (r.known and "" or " |cff888888(" .. r.cc.class:lower() .. ")|r")) end
	else
		Print("/cccheck - check your target   /cccheck all - show every class's CC   /cccheck strip   /cccheck tooltip   /cccheck reset   /cccheck forget")
	end
end
