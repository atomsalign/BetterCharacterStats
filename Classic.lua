-- Classic client layer. Loaded only by the _Vanilla.toc, never on 1.12.1.
--
-- The shared files are written for 1.12.1, where scripts read the globals
-- this, event and arg1. This file gives them a private environment that
-- provides those names and the old functions on newer clients. Nothing here
-- changes the game's own globals. It checks which functions exist, not which
-- client is running, so later Classic clients work through the same file.

-- The only line to change: names of the addon messages this addon receives,
-- exactly as they arrive, spaces included. For example { "TWT ", "TWT" }.
local MESSAGES = { "bcs" }

local addonName = ...
local _G = _G
local env = {}
_G[addonName .. "_Classic"] = env

setmetatable(env, {
  __index = _G,
  __newindex = function(_, key, value) _G[key] = value end,
})
local function Define(key, value) rawset(env, key, value) end
local function Fallback(key, value) if _G[key] == nil then Define(key, value) end end

Define("CLASSIC_CLIENT", true)

-- Scripts --------------------------------------------------------------------

-- run a script with the old names set, then put back what was there before
local function Call(fn, this, event, a1, a2, a3, a4, a5, a6, a7, a8, a9)
  local o0, oe = rawget(env, "this"), rawget(env, "event")
  local o1, o2, o3, o4, o5 = rawget(env, "arg1"), rawget(env, "arg2"), rawget(env, "arg3"), rawget(env, "arg4"), rawget(env, "arg5")
  local o6, o7, o8, o9 = rawget(env, "arg6"), rawget(env, "arg7"), rawget(env, "arg8"), rawget(env, "arg9")
  Define("this", this) Define("event", event)
  Define("arg1", a1) Define("arg2", a2) Define("arg3", a3) Define("arg4", a4) Define("arg5", a5)
  Define("arg6", a6) Define("arg7", a7) Define("arg8", a8) Define("arg9", a9)
  if event then
    fn(this, event, a1, a2, a3, a4, a5, a6, a7, a8, a9)
  else
    fn(this, a1, a2, a3, a4, a5, a6, a7, a8, a9)
  end
  Define("this", o0) Define("event", oe)
  Define("arg1", o1) Define("arg2", o2) Define("arg3", o3) Define("arg4", o4) Define("arg5", o5)
  Define("arg6", o6) Define("arg7", o7) Define("arg8", o8) Define("arg9", o9)
end

-- The combat log can send hundreds of events a second. It arrives without
-- values here, so read them, as arg1 to arg21: the same order as ClassicAPI.
local function CallCombatLog(fn, frame, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10,
    a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21)
  Define("this", frame) Define("event", "COMBAT_LOG_EVENT_UNFILTERED")
  Define("arg1", a1) Define("arg2", a2) Define("arg3", a3) Define("arg4", a4) Define("arg5", a5)
  Define("arg6", a6) Define("arg7", a7) Define("arg8", a8) Define("arg9", a9) Define("arg10", a10)
  Define("arg11", a11) Define("arg12", a12) Define("arg13", a13) Define("arg14", a14) Define("arg15", a15)
  Define("arg16", a16) Define("arg17", a17) Define("arg18", a18) Define("arg19", a19) Define("arg20", a20)
  Define("arg21", a21)
  fn()
end

-- Events that were renamed. PLAYER_LOGIN replaces VARIABLES_LOADED: newer
-- clients fire VARIABLES_LOADED at an unreliable moment.
local EVENTS = {
  VARIABLES_LOADED = { "PLAYER_LOGIN" },
  PARTY_MEMBERS_CHANGED = { "GROUP_ROSTER_UPDATE" },
  RAID_ROSTER_UPDATE = { "GROUP_ROSTER_UPDATE" },
  PLAYER_AURAS_CHANGED = { "UNIT_AURA", "PLAYER_MOUNT_DISPLAY_CHANGED" },
  UPDATE_INVENTORY_ALERTS = { "UPDATE_INVENTORY_ALERTS", "UPDATE_INVENTORY_DURABILITY" },
}

local function RegisterEvent(self, name)
  local register = getmetatable(self).__index.RegisterEvent
  for _, real in ipairs(EVENTS[name] or { name }) do
    -- an event this client does not have raises an error: skip it
    if pcall(register, self, real) and real ~= name then
      self.classicEvents = self.classicEvents or {}
      self.classicEvents[real] = name
    end
  end
end

local function SetScript(self, script, fn)
  local set = getmetatable(self).__index.SetScript
  if not fn then return set(self, script, nil) end
  if script == "OnEvent" then
    set(self, script, function(frame, event, a1, a2, a3, a4, ...)
      if event == "COMBAT_LOG_EVENT_UNFILTERED" then
        return CallCombatLog(fn, frame, CombatLogGetCurrentEventInfo())
      end
      local old = frame.classicEvents and frame.classicEvents[event]
      if event == "UNIT_AURA" and old and a1 ~= "player" then return end
      -- senders can arrive as Name-Realm
      if event == "CHAT_MSG_ADDON" and a4 then a4 = string.gsub(a4, "%-.*$", "") end
      Call(fn, frame, old or event, a1, a2, a3, a4, ...)
    end)
  else
    set(self, script, function(frame, ...) Call(fn, frame, nil, ...) end)
  end
end

-- Frames and textures ----------------------------------------------------------

local function SetTexture(self, a, b, c, d)
  if type(a) == "number" and b then return self:SetColorTexture(a, b, c, d or 1) end
  return getmetatable(self).__index.SetTexture(self, a)
end

local function CreateTexture(self, name, layer, ...)
  if layer == "NORMAL" then layer = "ARTWORK" end   -- no such layer here
  local texture = getmetatable(self).__index.CreateTexture(self, name, layer, ...)
  texture.SetTexture = SetTexture
  return texture
end

local BACKDROP = { Frame = true, Button = true, CheckButton = true, Slider = true }

Define("CreateFrame", function(kind, name, parent, template)
  if not template and BACKDROP[kind] and _G.BackdropTemplateMixin then
    template = "BackdropTemplate"
  elseif template == "OptionsCheckButtonTemplate" then
    template = "UICheckButtonTemplate"   -- exists in every version of this client
  end
  local frame = _G.CreateFrame(kind, name, parent, template)
  frame.SetScript, frame.RegisterEvent = SetScript, RegisterEvent
  frame.CreateTexture = CreateTexture
  if kind == "Slider" and frame.SetObeyStepOnDrag then frame:SetObeyStepOnDrag(true) end
  return frame
end)
Fallback("GameFontWhite", GameFontHighlight)

-- Lua 5.0 names ----------------------------------------------------------------

Define("table", setmetatable({ getn = function(t) return #t end }, { __index = table }))
Define("math", setmetatable({ mod = math.fmod }, { __index = math }))
Define("string", setmetatable({ gfind = string.gmatch }, { __index = string }))
Fallback("mod", math.fmod)
Fallback("getglobal", function(name) return _G[name] end)
Fallback("setglobal", function(name, value) _G[name] = value end)

-- Game functions that changed --------------------------------------------------

local SOUNDS = { RaidWarning = 8959 }
Define("PlaySound", function(sound, ...) return _G.PlaySound(SOUNDS[sound] or sound, ...) end)

Fallback("IsRightMouseButtonDown", function() return IsMouseButtonDown("RightButton") end)
Fallback("GetNumRaidMembers", function() return IsInRaid() and GetNumGroupMembers() or 0 end)
Fallback("GetNumPartyMembers", function() return GetNumSubgroupMembers() end)
if C_AddOns then
  Fallback("IsAddOnLoaded", C_AddOns.IsAddOnLoaded)
  Fallback("GetAddOnMetadata", C_AddOns.GetAddOnMetadata)
end

if C_ChatInfo and C_ChatInfo.SendAddonMessage then
  -- 1.12.1 ignores a message to a group you are not in. Newer clients can complain.
  local ALLOWED = { PARTY = IsInGroup, RAID = IsInRaid, GUILD = IsInGuild }
  Define("SendAddonMessage", function(prefix, text, channel, target)
    if ALLOWED[channel] and not ALLOWED[channel]() then return end
    return C_ChatInfo.SendAddonMessage(prefix, text, channel, target)
  end)
  -- this client only delivers messages with a registered name
  for _, name in ipairs(MESSAGES) do C_ChatInfo.RegisterAddonMessagePrefix(name) end
end
