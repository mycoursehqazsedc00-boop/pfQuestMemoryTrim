-- pfQuestMemoryTrim
-- Frees ~40-100 MB of Lua memory by trimming unused locale tables from
-- pfQuest and pfQuest-turtle after login without modifying upstream files.
-- Strict Lua 5.0 (Vanilla 1.12 safe, zero OnUpdate overhead).

local ADDON_NAME = "pfQuestMemoryTrim"
local ADDON_VERSION = "1.1.0"

local ALL_LOCALES = {
	{ code = "enUS", label = "English (enUS)", required = true },
	{ code = "zhCN", label = "Simplified Chinese (zhCN)" },
	{ code = "zhTW", label = "Traditional Chinese (zhTW)" },
	{ code = "deDE", label = "German (deDE)" },
	{ code = "esES", label = "Spanish (esES)" },
	{ code = "frFR", label = "French (frFR)" },
	{ code = "koKR", label = "Korean (koKR)" },
	{ code = "ptBR", label = "Portuguese (ptBR)" },
	{ code = "ruRU", label = "Russian (ruRU)" },
}

local LOCALE_LOOKUP = {}
for i = 1, table.getn(ALL_LOCALES) do
	LOCALE_LOOKUP[ALL_LOCALES[i].code] = ALL_LOCALES[i]
end

local PFDB_CATEGORIES = {
	"items",
	"units",
	"objects",
	"quests",
	"zones",
	"professions",
}

local state = {
	trimmedCount = 0,
	lastFreedKB = 0,
	needsReload = false,
	pendingGC = false,
	pfuiHooked = false,
	uiFrame = nil,
}

local function Say(msg)
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpfQuestMemoryTrim:|r " .. tostring(msg))
	end
end

local function ClientLocale()
	if type(GetLocale) == "function" then
		local loc = GetLocale()
		if loc and loc ~= "" then
			return loc
		end
	end
	return "enUS"
end

local function NeedsKoreanLocale()
	if TURTLE_KR_PATCH or TooltipKOR_Items_koKR or TooltipKOR_Objects_koKR then
		return true
	end
	if type(IsAddOnLoaded) == "function" and IsAddOnLoaded("TooltipKOR-TW") then
		return true
	end
	return false
end

local function IsLocaleRequired(code)
	if code == "enUS" or code == ClientLocale() then
		return true
	end
	if code == "koKR" and NeedsKoreanLocale() then
		return true
	end
	return false
end

local function EnsureDB()
	if type(pfQuestMemoryTrimDB) ~= "table" then
		pfQuestMemoryTrimDB = {}
	end
	if pfQuestMemoryTrimDB.autoTrim == nil then
		pfQuestMemoryTrimDB.autoTrim = true
	end
	if pfQuestMemoryTrimDB.silent == nil then
		pfQuestMemoryTrimDB.silent = false
	end
	if pfQuestMemoryTrimDB.hookPfUI == nil then
		pfQuestMemoryTrimDB.hookPfUI = true
	end
	if type(pfQuestMemoryTrimDB.keepLocales) ~= "table" then
		pfQuestMemoryTrimDB.keepLocales = {
			enUS = true,
			zhCN = true,
		}
	end
	pfQuestMemoryTrimDB.keepLocales["enUS"] = true
	pfQuestMemoryTrimDB.keepLocales[ClientLocale()] = true
	if NeedsKoreanLocale() then
		pfQuestMemoryTrimDB.keepLocales["koKR"] = true
	end
end

local function IsLocaleLoadedInDB(code)
	if type(pfDB) ~= "table" then
		return false
	end
	local turtleKey = code .. "-turtle"
	for i = 1, table.getn(PFDB_CATEGORIES) do
		local cat = pfDB[PFDB_CATEGORIES[i]]
		if type(cat) == "table" and (cat[code] ~= nil or cat[turtleKey] ~= nil) then
			return true
		end
	end
	return false
end

local function GetAddonMemMB(name)
	if type(GetAddOnMemoryUsage) ~= "function" then
		return nil
	end
	local ok, kb = pcall(GetAddOnMemoryUsage, name)
	if ok and type(kb) == "number" and kb > 0 then
		return kb / 1024
	end
	return nil
end

local function GetPfQuestMemorySummary()
	if type(UpdateAddOnMemoryUsage) == "function" then
		pcall(UpdateAddOnMemoryUsage)
	end
	local pq = GetAddonMemMB("pfQuest")
	local pqt = GetAddonMemMB("pfQuest-turtle")
	if pq and pqt then
		return string.format("pfQuest: %.2f MB | pfQuest-turtle: %.2f MB", pq, pqt)
	elseif pq then
		return string.format("pfQuest: %.2f MB", pq)
	end
	return nil
end

local function RunGC()
	if UnitAffectingCombat and UnitAffectingCombat("player") then
		state.pendingGC = true
		return 0
	end
	local before = gcinfo()
	collectgarbage()
	local after = gcinfo()
	state.pendingGC = false
	local freed = before - after
	if freed < 0 then
		freed = 0
	end
	return freed
end

local function TrimUnusedLocales(forcePrint)
	EnsureDB()
	if type(pfDB) ~= "table" then
		if forcePrint then
			Say("pfQuest (pfDB) is not loaded.")
		end
		return 0, 0
	end

	local removed = 0
	for i = 1, table.getn(ALL_LOCALES) do
		local code = ALL_LOCALES[i].code
		if not pfQuestMemoryTrimDB.keepLocales[code] and not IsLocaleRequired(code) then
			local turtleKey = code .. "-turtle"
			for j = 1, table.getn(PFDB_CATEGORIES) do
				local cat = pfDB[PFDB_CATEGORIES[j]]
				if type(cat) == "table" then
					if cat[code] ~= nil then
						cat[code] = nil
						removed = removed + 1
					end
					if cat[turtleKey] ~= nil then
						cat[turtleKey] = nil
						removed = removed + 1
					end
				end
			end
		end
	end

	local freedKB = 0
	if removed > 0 then
		state.trimmedCount = state.trimmedCount + removed
		freedKB = RunGC()
		state.lastFreedKB = state.lastFreedKB + freedKB
	end

	if forcePrint or (removed > 0 and not pfQuestMemoryTrimDB.silent) then
		if removed > 0 then
			Say(string.format("Trimmed %d unused locale table(s), freed %.2f MB (Lua mem: %.2f MB).",
				removed, freedKB / 1024, gcinfo() / 1024))
		else
			Say(string.format("No unused locale tables found to trim (Lua mem: %.2f MB).", gcinfo() / 1024))
		end
	end

	return removed, freedKB
end

local function FindLocaleCode(input)
	if not input or input == "" then
		return nil
	end
	local low = string.lower(input)
	for i = 1, table.getn(ALL_LOCALES) do
		if string.lower(ALL_LOCALES[i].code) == low then
			return ALL_LOCALES[i].code
		end
	end
	return nil
end

local RefreshUI

local function SetLocaleKept(code, keep)
	EnsureDB()
	if not LOCALE_LOOKUP[code] then
		return false, "Unknown locale: " .. tostring(code)
	end
	if not keep and IsLocaleRequired(code) then
		return false, code .. " is required and cannot be disabled."
	end

	pfQuestMemoryTrimDB.keepLocales[code] = keep and true or nil
	if keep then
		if IsLocaleLoadedInDB(code) then
			return true, code .. " enabled (already loaded in memory)."
		else
			state.needsReload = true
			return true, code .. " enabled. /reload UI to load its database."
		end
	else
		local removed = TrimUnusedLocales(false)
		if removed > 0 then
			return true, code .. " disabled and trimmed from memory."
		end
		return true, code .. " disabled."
	end
end

local function SetMinimalEnglishOnly()
	EnsureDB()
	for i = 1, table.getn(ALL_LOCALES) do
		local code = ALL_LOCALES[i].code
		if not IsLocaleRequired(code) then
			pfQuestMemoryTrimDB.keepLocales[code] = nil
		end
	end
	local removed, freedKB = TrimUnusedLocales(false)
	Say(string.format("English-only preset active (trimmed %d table(s), freed %.2f MB).", removed, freedKB / 1024))
end

-- -------------------------------------------------------------------------
-- Standalone UI Menu (auto-skins with pfUI if loaded)
-- -------------------------------------------------------------------------
local function SkinWithPfUI(frame, buttons)
	if type(pfUI) ~= "table" or type(pfUI.api) ~= "table" then
		return
	end
	if type(pfUI.api.CreateBackdrop) == "function" then
		pcall(pfUI.api.CreateBackdrop, frame, nil, true)
	end
	if type(pfUI.api.SkinButton) == "function" then
		for i = 1, table.getn(buttons) do
			pcall(pfUI.api.SkinButton, buttons[i])
		end
	end
end

local function CreateUI()
	if state.uiFrame then
		return state.uiFrame
	end

	local f = CreateFrame("Frame", "pfQuestMemoryTrimFrame", UIParent)
	f:SetWidth(368)
	f:SetHeight(452)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	f:SetFrameStrata("DIALOG")
	f:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true,
		tileSize = 32,
		edgeSize = 32,
		insets = { left = 11, right = 12, top = 12, bottom = 11 },
	})
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function() this:StartMoving() end)
	f:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
	f:Hide()

	table.insert(UISpecialFrames, "pfQuestMemoryTrimFrame")

	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOP", f, "TOP", 0, -16)
	title:SetText("|cff33ffccpfQuest|r Memory Trim v" .. ADDON_VERSION)

	local infoText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	infoText:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -42)
	infoText:SetWidth(328)
	infoText:SetJustifyH("LEFT")
	f.infoText = infoText

	local listHeader = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	listHeader:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -88)
	listHeader:SetText("Kept Languages (requires /reload to re-load trimmed):")

	f.localeChecks = {}
	local yOffset = -108
	for i = 1, table.getn(ALL_LOCALES) do
		local loc = ALL_LOCALES[i]
		local cb = CreateFrame("CheckButton", "pfQuestMemoryTrimLocaleCB" .. i, f, "UICheckButtonTemplate")
		cb:SetWidth(24)
		cb:SetHeight(24)
		cb:SetPoint("TOPLEFT", f, "TOPLEFT", 20, yOffset)
		cb.localeCode = loc.code

		local label = getglobal(cb:GetName() .. "Text")
		label:SetFontObject(GameFontHighlightSmall)
		label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
		cb.labelFS = label

		cb:SetScript("OnClick", function()
			local checked = this:GetChecked() and true or false
			local _, msg = SetLocaleKept(this.localeCode, checked)
			if msg then
				Say(msg)
			end
			RefreshUI()
		end)

		f.localeChecks[i] = cb
		yOffset = yOffset - 22
	end

	-- Options
	local autoCB = CreateFrame("CheckButton", "pfQuestMemoryTrimAutoCB", f, "UICheckButtonTemplate")
	autoCB:SetWidth(24)
	autoCB:SetHeight(24)
	autoCB:SetPoint("TOPLEFT", f, "TOPLEFT", 20, yOffset - 8)
	getglobal(autoCB:GetName() .. "Text"):SetText("Auto-trim unused locales on login")
	getglobal(autoCB:GetName() .. "Text"):SetFontObject(GameFontHighlightSmall)
	autoCB:SetScript("OnClick", function()
		EnsureDB()
		pfQuestMemoryTrimDB.autoTrim = this:GetChecked() and true or false
		RefreshUI()
	end)
	f.autoCB = autoCB

	local pfuiCB = CreateFrame("CheckButton", "pfQuestMemoryTrimPfUICB", f, "UICheckButtonTemplate")
	pfuiCB:SetWidth(24)
	pfuiCB:SetHeight(24)
	pfuiCB:SetPoint("TOPLEFT", f, "TOPLEFT", 20, yOffset - 30)
	getglobal(pfuiCB:GetName() .. "Text"):SetText("Add entry in pfUI Settings (Thirdparty)")
	getglobal(pfuiCB:GetName() .. "Text"):SetFontObject(GameFontHighlightSmall)
	pfuiCB:SetScript("OnClick", function()
		EnsureDB()
		pfQuestMemoryTrimDB.hookPfUI = this:GetChecked() and true or false
		Say("pfUI integration will apply on next /reload.")
		RefreshUI()
	end)
	f.pfuiCB = pfuiCB

	-- Bottom Buttons (2 rows for clean spacing)
	local trimBtn = CreateFrame("Button", "pfQuestMemoryTrimNowBtn", f, "UIPanelButtonTemplate")
	trimBtn:SetWidth(102)
	trimBtn:SetHeight(22)
	trimBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 20, 44)
	trimBtn:SetText("Trim Now")
	trimBtn:SetScript("OnClick", function()
		TrimUnusedLocales(true)
		RefreshUI()
	end)

	local enBtn = CreateFrame("Button", "pfQuestMemoryTrimEnOnlyBtn", f, "UIPanelButtonTemplate")
	enBtn:SetWidth(102)
	enBtn:SetHeight(22)
	enBtn:SetPoint("LEFT", trimBtn, "RIGHT", 10, 0)
	enBtn:SetText("enUS Only")
	enBtn:SetScript("OnClick", function()
		SetMinimalEnglishOnly()
		RefreshUI()
	end)

	local reloadBtn = CreateFrame("Button", "pfQuestMemoryTrimReloadBtn", f, "UIPanelButtonTemplate")
	reloadBtn:SetWidth(102)
	reloadBtn:SetHeight(22)
	reloadBtn:SetPoint("LEFT", enBtn, "RIGHT", 10, 0)
	reloadBtn:SetText("Reload UI")
	reloadBtn:SetScript("OnClick", function()
		ReloadUI()
	end)
	f.reloadBtn = reloadBtn

	local closeBtn = CreateFrame("Button", "pfQuestMemoryTrimCloseBtn", f, "UIPanelButtonTemplate")
	closeBtn:SetWidth(102)
	closeBtn:SetHeight(22)
	closeBtn:SetPoint("BOTTOM", f, "BOTTOM", 0, 14)
	closeBtn:SetText("Close")
	closeBtn:SetScript("OnClick", function()
		f:Hide()
	end)

	SkinWithPfUI(f, { trimBtn, enBtn, reloadBtn, closeBtn })

	state.uiFrame = f
	return f
end

RefreshUI = function()
	if not state.uiFrame or not state.uiFrame:IsShown() then
		return
	end
	EnsureDB()
	local f = state.uiFrame
	local memMB = gcinfo() / 1024
	local statusLine = string.format("Lua Memory: |cff33ff99%.2f MB|r  |  Trimmed tables: |cffffff00%d|r", memMB, state.trimmedCount)
	local addonMem = GetPfQuestMemorySummary()
	if addonMem then
		statusLine = statusLine .. "\n|cffcccccc" .. addonMem .. "|r"
	end
	if state.needsReload then
		statusLine = statusLine .. "\n|cffff9900Reload UI required to load newly enabled language(s).|r"
		f.reloadBtn:Enable()
	else
		f.reloadBtn:Disable()
	end
	f.infoText:SetText(statusLine)

	for i = 1, table.getn(ALL_LOCALES) do
		local loc = ALL_LOCALES[i]
		local cb = f.localeChecks[i]
		local kept = pfQuestMemoryTrimDB.keepLocales[loc.code] and true or false
		local loaded = IsLocaleLoadedInDB(loc.code)
		local req = IsLocaleRequired(loc.code)

		cb:SetChecked(kept)
		if req then
			cb:Disable()
			cb.labelFS:SetText("|cff88ff88" .. loc.label .. " [Required]|r")
		else
			cb:Enable()
			local tag
			if loaded and kept then
				tag = "|cff33ff99[Loaded]|r"
			elseif kept and not loaded then
				tag = "|cffff9900[Reload to Load]|r"
			elseif loaded and not kept then
				tag = "|cffff6666[Loaded - Pending Trim]|r"
			else
				tag = "|cff888888[Trimmed]|r"
			end
			cb.labelFS:SetText(loc.label .. " " .. tag)
		end
	end

	f.autoCB:SetChecked(pfQuestMemoryTrimDB.autoTrim and true or false)
	f.pfuiCB:SetChecked(pfQuestMemoryTrimDB.hookPfUI and true or false)
end

function pfQuestMemoryTrim_ToggleUI()
	local f = CreateUI()
	if f:IsShown() then
		f:Hide()
	else
		f:Show()
		RefreshUI()
	end
end

-- -------------------------------------------------------------------------
-- Optional pfUI Integration
-- -------------------------------------------------------------------------
local function TryHookPfUI()
	if state.pfuiHooked then
		return
	end
	EnsureDB()
	if not pfQuestMemoryTrimDB.hookPfUI then
		return
	end
	if type(pfUI) ~= "table" or type(pfUI.gui) ~= "table" then
		return
	end
	if type(pfUI.gui.CreateGUIEntry) ~= "function" or type(pfUI.gui.CreateConfig) ~= "function" then
		return
	end

	local ok = pcall(pfUI.gui.CreateGUIEntry, "Thirdparty", "pfQuest Memory Trim", function()
		pfUI.gui.CreateConfig(nil, "pfQuest Memory Trim v" .. ADDON_VERSION, nil, nil, "header")
		pfUI.gui.CreateConfig(nil, "Open Menu", nil, nil, "button", function()
			pfQuestMemoryTrim_ToggleUI()
		end)
		pfUI.gui.CreateConfig(nil, "Trim Now", nil, nil, "button", function()
			TrimUnusedLocales(true)
			RefreshUI()
		end)
	end)

	if ok then
		state.pfuiHooked = true
	end
end

-- -------------------------------------------------------------------------
-- Slash Commands
-- -------------------------------------------------------------------------
local function PrintHelp()
	Say("Commands:")
	DEFAULT_CHAT_FRAME:AddMessage("  /pfqtrim (or /pfqt) - Toggle language & memory UI")
	DEFAULT_CHAT_FRAME:AddMessage("  /pfqtrim list - Show all supported languages and memory status")
	DEFAULT_CHAT_FRAME:AddMessage("  /pfqtrim add <locale> - Keep/load a language (e.g. deDE, ruRU, zhTW)")
	DEFAULT_CHAT_FRAME:AddMessage("  /pfqtrim remove <locale> - Trim and disable a language")
	DEFAULT_CHAT_FRAME:AddMessage("  /pfqtrim enonly - Keep only enUS (+ client locale) and trim everything else")
	DEFAULT_CHAT_FRAME:AddMessage("  /pfqtrim trim - Trim all disabled languages now")
	DEFAULT_CHAT_FRAME:AddMessage("  /pfqtrim auto [on|off] - Toggle auto-trim on login")
	DEFAULT_CHAT_FRAME:AddMessage("  /pfqtrim pfui [on|off] - Toggle pfUI Settings entry")
	DEFAULT_CHAT_FRAME:AddMessage("  /pfqtrim status - Show current Lua memory and stats")
end

local function PrintLocaleList()
	EnsureDB()
	Say("Available pfQuest languages:")
	for i = 1, table.getn(ALL_LOCALES) do
		local loc = ALL_LOCALES[i]
		local kept = pfQuestMemoryTrimDB.keepLocales[loc.code] and true or false
		local loaded = IsLocaleLoadedInDB(loc.code)
		local status
		if IsLocaleRequired(loc.code) then
			status = "|cff88ff88Required (Loaded)|r"
		elseif kept and loaded then
			status = "|cff33ff99Kept & Loaded|r"
		elseif kept and not loaded then
			status = "|cffff9900Kept (type /reload to load)|r"
		elseif loaded then
			status = "|cffff6666Disabled (still in RAM until /pfqtrim trim)|r"
		else
			status = "|cff888888Trimmed|r"
		end
		DEFAULT_CHAT_FRAME:AddMessage("  " .. loc.code .. " - " .. loc.label .. " : " .. status)
	end
end

SLASH_PFQUESTMEMORYTRIM1 = "/pfqtrim"
SLASH_PFQUESTMEMORYTRIM2 = "/pfqt"
SlashCmdList["PFQUESTMEMORYTRIM"] = function(msg)
	local _, _, cmd, arg = string.find(msg or "", "^%s*(%S*)%s*(.-)%s*$")
	cmd = string.lower(cmd or "")

	if cmd == "" then
		pfQuestMemoryTrim_ToggleUI()
		return
	elseif cmd == "list" or cmd == "langs" then
		PrintLocaleList()
		return
	elseif cmd == "add" or cmd == "load" or cmd == "enable" then
		local code = FindLocaleCode(arg)
		if not code then
			Say("Unknown locale '" .. tostring(arg) .. "'. Use /pfqtrim list to see valid codes.")
			return
		end
		local _, reply = SetLocaleKept(code, true)
		Say(reply)
		RefreshUI()
		return
	elseif cmd == "remove" or cmd == "del" or cmd == "disable" then
		local code = FindLocaleCode(arg)
		if not code then
			Say("Unknown locale '" .. tostring(arg) .. "'. Use /pfqtrim list to see valid codes.")
			return
		end
		local _, reply = SetLocaleKept(code, false)
		Say(reply)
		RefreshUI()
		return
	elseif cmd == "enonly" then
		SetMinimalEnglishOnly()
		RefreshUI()
		return
	elseif cmd == "trim" then
		TrimUnusedLocales(true)
		RefreshUI()
		return
	elseif cmd == "auto" then
		EnsureDB()
		local sub = string.lower(arg or "")
		if sub == "on" then
			pfQuestMemoryTrimDB.autoTrim = true
		elseif sub == "off" then
			pfQuestMemoryTrimDB.autoTrim = false
		else
			pfQuestMemoryTrimDB.autoTrim = not pfQuestMemoryTrimDB.autoTrim
		end
		Say("Auto-trim on login: " .. (pfQuestMemoryTrimDB.autoTrim and "|cff33ff99ON|r" or "|cffff6666OFF|r"))
		RefreshUI()
		return
	elseif cmd == "pfui" then
		EnsureDB()
		local sub = string.lower(arg or "")
		if sub == "on" then
			pfQuestMemoryTrimDB.hookPfUI = true
		elseif sub == "off" then
			pfQuestMemoryTrimDB.hookPfUI = false
		else
			pfQuestMemoryTrimDB.hookPfUI = not pfQuestMemoryTrimDB.hookPfUI
		end
		Say("pfUI Settings hook: " .. (pfQuestMemoryTrimDB.hookPfUI and "|cff33ff99ON|r" or "|cffff6666OFF|r") .. " (/reload to apply)")
		RefreshUI()
		return
	elseif cmd == "status" then
		EnsureDB()
		Say(string.format("Lua Memory: %.2f MB | AutoTrim=%s | HookPfUI=%s | TrimmedTables=%d",
			gcinfo() / 1024,
			tostring(pfQuestMemoryTrimDB.autoTrim),
			tostring(pfQuestMemoryTrimDB.hookPfUI),
			state.trimmedCount))
		local addonMem = GetPfQuestMemorySummary()
		if addonMem then
			DEFAULT_CHAT_FRAME:AddMessage("  " .. addonMem)
		end
		return
	end

	PrintHelp()
end

-- -------------------------------------------------------------------------
-- Event Lifecycle
-- -------------------------------------------------------------------------
local evtFrame = CreateFrame("Frame")
evtFrame:RegisterEvent("PLAYER_LOGIN")
evtFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
evtFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
evtFrame:SetScript("OnEvent", function()
	if event == "PLAYER_LOGIN" then
		EnsureDB()
		if pfQuestMemoryTrimDB.autoTrim then
			TrimUnusedLocales(false)
		end
		TryHookPfUI()
	elseif event == "PLAYER_ENTERING_WORLD" then
		TryHookPfUI()
	elseif event == "PLAYER_REGEN_ENABLED" then
		if state.pendingGC then
			local freed = RunGC()
			if freed > 0 and not pfQuestMemoryTrimDB.silent then
				Say(string.format("Post-combat GC freed %.2f MB.", freed / 1024))
			end
		end
	end
end)
