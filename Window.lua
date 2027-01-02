if BetterCharacterStats_Classic then setfenv(1, BetterCharacterStats_Classic) end   -- 1.14.2, see Classic.lua

-- The panel with all stats on the side of the character window, the report and the
-- /bcs commands.

BCS = BCS or {}

local L = BCS.L
local Client = BCS.Client
local format, getn = string.format, table.getn
local _, playerClass = UnitClass("player")

local BACKDROP = {
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 16,
	insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local function Style(frame)
	frame:SetBackdrop(BACKDROP)
	frame:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
	frame:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
end

-- all stats ------------------------------------------------------------------------------------

-- What each class sees: "-" is closed until you click its title, a missing one is not shown
local ORDER = { "BASE_STATS", "MELEE_COMBAT", "RANGED_COMBAT", "SPELL_COMBAT", "SPELL_SCHOOLS", "DEFENSES",
	"BOSS_CAPS", "MELEE_BOSS", "DEFENSES_BOSS" }
local MELEE = { BASE_STATS = "+", MELEE_COMBAT = "+", RANGED_COMBAT = "-", DEFENSES = "+", BOSS_CAPS = "-", MELEE_BOSS = "-", DEFENSES_BOSS = "-" }
local HYBRID = { BASE_STATS = "+", MELEE_COMBAT = "+", SPELL_COMBAT = "+", SPELL_SCHOOLS = "-", DEFENSES = "-", BOSS_CAPS = "-", MELEE_BOSS = "-", DEFENSES_BOSS = "-" }
local CASTER = { BASE_STATS = "+", SPELL_COMBAT = "+", SPELL_SCHOOLS = "+", DEFENSES = "-", BOSS_CAPS = "-", DEFENSES_BOSS = "-" }
local SECTIONS = {
	WARRIOR = MELEE, ROGUE = MELEE, PALADIN = HYBRID, SHAMAN = HYBRID, DRUID = HYBRID,
	MAGE = CASTER, PRIEST = CASTER, WARLOCK = CASTER,
	HUNTER = { BASE_STATS = "+", RANGED_COMBAT = "+", DEFENSES = "+", MELEE_COMBAT = "-", SPELL_COMBAT = "-", BOSS_CAPS = "-", MELEE_BOSS = "-", DEFENSES_BOSS = "-" },
}

local WIDTH, TITLE, ROW, GAP = 172, 16, 13, 4
local BUTTONS = "Interface\\Buttons\\"
local panel, scroll, content, bar
local sections = {}

local function IsClosed(section)
	local saved = BCSConfig.closed[section.key]
	if saved == nil then return section.closed end
	return saved
end

-- put the sections below each other, and show the scroll bar only when they do not fit
local function Layout()
	local y = 0
	for _, section in ipairs(sections) do
		local closed = IsClosed(section)
		section.frame:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
		section.sign:SetTexture(BUTTONS .. (closed and "UI-PlusButton-Up" or "UI-MinusButton-Up"))
		if closed then section.rows:Hide() else section.rows:Show() end
		y = y + TITLE + GAP + (closed and 0 or 6 * ROW)
	end
	content:SetHeight(y)
	local hidden = math.max(0, y - GAP - scroll:GetHeight())
	bar:SetMinMaxValues(0, hidden)
	if bar:GetValue() > hidden then bar:SetValue(hidden) end
	if hidden > 0 then bar:Show() else bar:Hide() end
end

local function CreateSection(key, closed)
	local index = getn(sections) + 1
	local section = { key = key, closed = closed, option = "PLAYERSTAT_" .. key, prefix = "BCSWindow" .. index .. "Row" }
	local frame = CreateFrame("Button", "BCSWindow" .. index, content)
	frame:SetWidth(WIDTH - 24)
	frame:SetHeight(TITLE)
	section.frame = frame
	local line = frame:CreateTexture(nil, "BACKGROUND")
	line:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
	line:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	line:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	line:SetVertexColor(1, 0.82, 0, 0.35)
	section.sign = frame:CreateTexture(nil, "ARTWORK")
	section.sign:SetWidth(12)
	section.sign:SetHeight(12)
	section.sign:SetPoint("LEFT", frame, "LEFT", 1, 0)
	local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	title:SetPoint("LEFT", frame, "LEFT", 17, 0)
	title:SetText(L[section.option])
	frame:SetScript("OnClick", function()
		BCSConfig.closed[key] = not IsClosed(section)
		Layout()
		BCS:RunScans()
		BCS:UpdateWindow()
	end)
	section.rows = CreateFrame("Frame", nil, frame)
	section.rows:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, 0)
	section.rows:SetWidth(WIDTH - 24)
	section.rows:SetHeight(6 * ROW)
	BCS:CreateRows(section.rows, section.prefix, 4, -1, WIDTH - 32, BCS.FONT)
	table.insert(sections, section)
end

-- pfUI has its own look for the character window
local styled
local function MatchLook()
	if styled then return end
	styled = true
	local around = CharacterFrame.backdrop
	if pfUI and pfUI.api and pfUI.api.CreateBackdrop and around then
		panel:SetBackdrop(nil)
		pfUI.api.CreateBackdrop(panel, nil, nil, 0.75)
		panel:ClearAllPoints()
		panel:SetPoint("TOPLEFT", around, "TOPRIGHT", 5, -2)
		panel:SetPoint("BOTTOMLEFT", around, "BOTTOMRIGHT", 5, 2)
	end
end

local function Build()
	-- from edge to edge of the character window, a little below its border
	panel = CreateFrame("Frame", "BCSWindow", BCSFrame)
	panel:SetPoint("TOPLEFT", PaperDollFrame, "TOPLEFT", 349, -13)
	panel:SetPoint("BOTTOMLEFT", PaperDollFrame, "BOTTOMLEFT", 349, 75)
	panel:SetWidth(WIDTH)
	panel:EnableMouse(true)
	panel:SetFrameLevel(math.max(0, PaperDollFrame:GetFrameLevel() - 1))
	Style(panel)

	scroll = CreateFrame("ScrollFrame", "BCSWindowScroll", panel)
	scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 11, -10)
	scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -13, 9)
	content = CreateFrame("Frame", "BCSWindowContent", scroll)
	content:SetWidth(WIDTH - 24)
	content:SetHeight(1)
	scroll:SetScrollChild(content)

	bar = CreateFrame("Slider", "BCSWindowBar", panel)
	bar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -5, -10)
	bar:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -5, 10)
	bar:SetWidth(5)
	bar:SetOrientation("VERTICAL")
	bar:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
	local thumb = bar:GetThumbTexture()
	thumb:SetWidth(5)
	thumb:SetHeight(50)
	thumb:SetVertexColor(0.6, 0.6, 0.6, 0.8)
	bar:SetMinMaxValues(0, 0)
	bar:SetValueStep(1)
	bar:SetScript("OnValueChanged", function() scroll:SetVerticalScroll(bar:GetValue()) end)
	bar:SetValue(0)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function()
		local _, last = bar:GetMinMaxValues()
		bar:SetValue(math.max(0, math.min(last, bar:GetValue() - arg1 * 3 * ROW)))
	end)

	local shown = SECTIONS[playerClass] or MELEE
	for _, key in ipairs(ORDER) do
		if shown[key] then CreateSection(key, shown[key] == "-") end
	end
	panel:SetScript("OnShow", function()
		MatchLook()
		Layout()
		-- the client knows the height of the panel a moment later
		panel:SetScript("OnUpdate", function()
			panel:SetScript("OnUpdate", nil)
			Layout()
		end)
	end)
end

function BCS:UpdateWindow()
	if not panel or not panel:IsShown() then return end
	for _, section in ipairs(sections) do
		if not IsClosed(section) then BCS:UpdatePaperdollStats(section.prefix, section.option) end
	end
end

function BCS:ShowWindow(show)
	BCSConfig.showPanel = show and true or nil
	if show and not panel then Build() end
	if not panel then return end
	if show then panel:Show() else panel:Hide() end
	if show and BCSFrame:IsVisible() then
		MatchLook()
		Layout()
		BCS:RunScans()
		BCS:UpdateWindow()
	end
end

-- the BCS button --------------------------------------------------------------------------------

local function CreateButton()
	-- on top of the right side, with the same right edge. Opens and closes the panel
	local button = CreateFrame("Button", "BCSButton", BCSFrame, "UIPanelButtonTemplate")
	button:SetWidth(36)
	button:SetHeight(18)
	button:SetPoint("BOTTOMRIGHT", BCSFrame, "TOPRIGHT", 0, 1)
	button:SetFrameLevel(CharacterModelFrame:GetFrameLevel() + 5)
	local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("CENTER", button, "CENTER", 0, 0)
	label:SetText("BCS")
	local function ShowTip()
		GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
		GameTooltip:SetText(BCSConfig.showPanel and L.HIDE_ALL or L.SHOW_ALL)
		GameTooltip:Show()
	end
	button:SetScript("OnClick", function()
		BCS:ShowWindow(not BCSConfig.showPanel)
		ShowTip()
	end)
	button:SetScript("OnEnter", ShowTip)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- after the scripts, because pfUI adds its own to them
	if pfUI and pfUI.api and pfUI.api.SkinButton then pfUI.api.SkinButton(button) end
end

function BCS:CreateWindow()
	if type(BCSConfig.closed) ~= "table" then BCSConfig.closed = {} end
	BCSConfig.group = nil   -- a menu that is gone again
	CreateButton()
	if BCSConfig.showPanel then BCS:ShowWindow(true) end
end

-- report ------------------------------------------------------------------------------------------

-- Everything the addon knows, as text to copy. Texts with a number that no
-- rule used come first: that is where a missing stat is.
local WORDS = { "hit", "crit", "haste", "speed", "power", "damage", "heal", "mana", "block", "armor", "resist", "penetrat" }

local function Interesting(text)
	if not string.find(text, "%d") then return false end
	text = string.lower(text)
	for _, word in ipairs(WORDS) do
		if string.find(text, word) then return true end
	end
	return false
end

local function Report()
	local out = {}
	local function Say(text) table.insert(out, (string.gsub(text, "|", "||"))) end
	BCS.needScanGear, BCS.needScanTalents, BCS.needScanAuras = true, true, true
	BCS:RunScans()

	local version, build = GetBuildInfo()
	Say("BetterCharacterStats " .. tostring(GetAddOnMetadata("BetterCharacterStats", "Version")))
	Say("Client " .. tostring(version) .. " build " .. tostring(build) .. ", " .. (CLASSIC_CLIENT and "1.14.2 files" or "1.12.1 files"))
	Say("TURTLE_WOW_VERSION " .. tostring(TURTLE_WOW_VERSION) .. ", rules " .. (BCS:UseTurtleRules() and "turtle" or "classic"))
	Say("Role " .. BCS:GetRole())
	Say(playerClass .. " " .. tostring((UnitRace("player"))) .. " level " .. UnitLevel("player"))

	local texts, unknown = {}, {}
	BCS:ForEachText(function(kind, name, line, text, known)
		table.insert(texts, (known and "[x] " or "[ ] ") .. kind .. " | " .. name .. " | " .. text)
		if not known and Interesting(text) then
			table.insert(unknown, kind .. " | " .. name .. " | " .. text)
		end
	end)
	Say("") Say("== Not used, " .. getn(unknown) .. " texts. Many are fine, look for a missing stat ==")
	for _, text in ipairs(unknown) do Say(text) end

	Say("") Say("== Where it comes from ==")
	for _, stat in ipairs({ "hit", "spell_hit", "damage_and_healing", "only_damage", "arcane", "fire", "frost", "holy", "nature", "shadow",
		"healing", "spell_crit", "ranged_crit", "mp5", "casting", "haste", "spell_haste", "attack_haste", "block", "armor_pen", "spell_pen",
		"spell_haste_arcane", "spell_haste_shadow", "mage_arcane_spells", "spell_hit_arcane", "spell_hit_fire", "spell_hit_shadow", "spell_hit_holy" }) do
		BCS:ForEachSource({ stat }, function(name, value) Say(stat .. " " .. value .. " " .. name) end)
	end

	Say("") Say("== Stats ==")
	for _, option in ipairs(BCS.PLAYERSTAT_DROPDOWN_OPTIONS) do
		BCS:UpdatePaperdollStats("BCSReportRow", option)
		local row = L[option] .. ": "
		for i = 1, 6 do
			row = row .. (getglobal("BCSReportRow" .. i .. "Label"):GetText() or "") .. " "
				.. (getglobal("BCSReportRow" .. i .. "StatText"):GetText() or "") .. "; "
		end
		row = string.gsub(row, "|c%x%x%x%x%x%x%x%x", "")
		row = string.gsub(row, "|r", "")
		Say(row)
	end

	-- 1.14.2 can also answer directly. Compare these with the stats above
	Say("") Say("== Answers of the game, spell damage " .. (BCS.gameTrusted and "is" or "is not") .. " used ==")
	local CALLS = {
		{ "GetHitModifier" }, { "GetSpellHitModifier" }, { "GetCritChance" }, { "GetRangedCritChance" },
		{ "GetSpellCritChance", 3 }, { "GetSpellBonusDamage", 3 }, { "GetSpellBonusHealing" }, { "GetManaRegen" },
		{ "GetShieldBlock" }, { "GetSpellPenetration" }, { "GetHaste" }, { "UnitSpellHaste", "player" }, { "UnitDefense", "player" },
	}
	for _, call in ipairs(CALLS) do
		local fn = getglobal(call[1])
		if fn then
			local ok, first, second = pcall(fn, call[2])
			Say(call[1] .. " " .. (ok and tostring(first) .. " " .. tostring(second) or "error"))
		else
			Say(call[1] .. " does not exist")
		end
	end

	Say("") Say("== All texts, [x] is used ==")
	for _, text in ipairs(texts) do Say(text) end
	return table.concat(out, "\n")
end
BCS.Report = Report

local reportFrame
local function ShowReport()
	if not reportFrame then
		reportFrame = CreateFrame("Frame", "BCSReport", UIParent)
		reportFrame:SetWidth(560)
		reportFrame:SetHeight(420)
		reportFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		reportFrame:SetFrameStrata("DIALOG")
		reportFrame:EnableMouse(true)
		Style(reportFrame)
		local title = reportFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		title:SetPoint("TOPLEFT", reportFrame, "TOPLEFT", 14, -12)
		title:SetText("Ctrl+A, Ctrl+C to copy. Escape to close.")
		local close = CreateFrame("Button", "BCSReportClose", reportFrame, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", reportFrame, "TOPRIGHT", 0, 0)
		close:SetScript("OnClick", function() reportFrame:Hide() end)
		local scroll = CreateFrame("ScrollFrame", "BCSReportScroll", reportFrame, "UIPanelScrollFrameTemplate")
		scroll:SetPoint("TOPLEFT", reportFrame, "TOPLEFT", 12, -34)
		scroll:SetPoint("BOTTOMRIGHT", reportFrame, "BOTTOMRIGHT", -32, 12)
		local edit = CreateFrame("EditBox", "BCSReportText", scroll)
		edit:SetWidth(510)
		edit:SetHeight(370)
		edit:SetMultiLine(true)
		edit:SetAutoFocus(false)
		edit:SetFontObject(ChatFontNormal)
		edit:SetScript("OnEscapePressed", function() reportFrame:Hide() end)
		scroll:SetScrollChild(edit)
		-- hidden rows, so the report uses the same functions as the panels
		local rows = CreateFrame("Frame", "BCSReportRows", reportFrame)
		rows:Hide()
		BCS:CreateRows(rows, "BCSReportRow", 0, 0)
	end
	reportFrame:Show()
	BCSReportText:SetText(Report())
	BCSReportText:SetFocus()
	BCSReportText:HighlightText()
end

-- commands ------------------------------------------------------------------------------------------

SLASH_BCS1 = "/bcs"
SlashCmdList["BCS"] = function(message)
	message = string.lower(message or "")
	local _, _, command, value = string.find(message, "^(%S*)%s*(%S*)")
	if command == "report" then
		ShowReport()
	elseif command == "all" then
		BCS:ShowWindow(not BCSConfig.showPanel)
		BCS:Print("panel with all stats " .. (BCSConfig.showPanel and "on" or "off"))
	elseif command == "score" then
		local score, unknown = BCS:GetGearScore()
		if score then
			BCS:Print(format("%s %.1f", L.GEAR_SCORE, score))
			if unknown > 0 then BCS:Print(format(L.UNKNOWN_ITEMS, unknown)) end
		elseif Client.ITEM_LEVELS() then
			BCS:Print("no items found")
		else
			BCS:Print("the gear score needs ClassicAPI or Nampower on this client")
		end
	elseif command == "role" then
		if BCS:IsRole(value) then
			BCSConfig.role = value
		elseif value == "auto" then
			BCSConfig.role = nil
		end
		if BCSFrame:IsVisible() then BCS:UpdateStats() end
		local role, automatic = BCS:GetRole()
		BCS:Print("role: " .. role .. (automatic and " (automatic)" or ""))
		if value == "" then BCS:Print("/bcs role " .. table.concat(BCS.ROLE_NAMES, ", ") .. " or auto") end
	elseif command == "rules" then
		if value == "turtle" or value == "classic" then BCSConfig.rules = value end
		if value == "auto" then BCSConfig.rules = nil end
		if BCSFrame:IsVisible() then BCS:UpdateStats() else BCS.needUpdate = true end
		BCS:Print("boss formulas: " .. (BCS:UseTurtleRules() and "turtle" or "classic") .. (BCSConfig.rules and "" or " (automatic)"))
	else
		BCS:Print("/bcs role: the stats on the right, " .. table.concat(BCS.ROLE_NAMES, ", ") .. " or auto")
		BCS:Print("/bcs score: your gear score")
		BCS:Print("/bcs all: a panel with all stats next to the character window")
		BCS:Print("/bcs report: a text you can copy when a stat is wrong")
		BCS:Print("/bcs rules turtle, classic or auto: formulas for bosses")
	end
end
