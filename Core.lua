local ADDON, ns = ...
local K = ns.K
ns.title = "Character Journal"

local MAX_ENTRIES = 5000
local GOLD = { 100, 1000, 10000, 100000, 1000000 }

local DEFAULTS = {
  v = 1,
  chars = {},
  ui = { pos = {} },
  opt = {
    screens = false, played = true, lootQuality = 4, minimap = { angle = 330, hide = false },
    show = { level = true, death = true, zone = true, quest = false, boss = true, loot = true, ach = true, note = true, other = true },
  },
}

ns.KINDS = {
  { key = "level", label = "Level", hex = "ffe6c77a" },
  { key = "death", label = "Death", hex = "fff26659" },
  { key = "zone", label = "Zone", hex = "ff7fb2e6" },
  { key = "quest", label = "Quest", hex = "fff2d24a" },
  { key = "boss", label = "Boss", hex = "ffd080ff" },
  { key = "loot", label = "Loot", hex = "ffb070f0" },
  { key = "ach", label = "Achv", hex = "ffffd24a" },
  { key = "note", label = "Note", hex = "ffd0d0d0" },
  { key = "other", label = "Other", hex = "ff80d080" },
}
ns.KIND = {}
for _, k in ipairs(ns.KINDS) do ns.KIND[k.key] = k end

local db, cur
local lastHit, lastQuestTitle, lastBoss, guildReady
local selfLoot = {}

local function Str(v)
  if type(v) ~= "string" or K.Secret(v) or v == "" then return nil end
  return v
end

function ns.PlayedNow(c)
  c = c or cur
  if c and c == cur and c.playedTotal and c.playedClock then return c.playedTotal + (GetTime() - c.playedClock) end
  return c and c.playedTotal
end

function ns.Add(kind, text, c, level)
  c = c or cur
  if not c or type(text) ~= "string" or text == "" then return nil end
  local e = { t = time(), k = kind, s = text, lvl = level or (c == cur and UnitLevel("player")) or c.level }
  if c == cur then
    e.z = GetRealZoneText and Str(GetRealZoneText()) or nil
    e.p = ns.PlayedNow(c)
  end
  c.entries[#c.entries + 1] = e
  while #c.entries > MAX_ENTRIES do table.remove(c.entries, 1) end
  if ns.Refresh then ns.Refresh() end
  return e
end

function ns.AddNote(text, key)
  local c = key and db.chars[key] or cur
  text = strtrim(text or "")
  if text == "" then return nil end
  return ns.Add("note", text, c)
end

function ns.Delete(c, e)
  for i = #c.entries, 1, -1 do
    if c.entries[i] == e then
      table.remove(c.entries, i)
      return true
    end
  end
  return false
end

-- happenings ---------------------------------------------------------------------------------
local function Zone()
  return (GetRealZoneText and Str(GetRealZoneText())) or "?"
end

local function OnLevel(level)
  if type(level) ~= "number" then return end
  cur.level = level
  local took = ""
  local now = ns.PlayedNow()
  for i = #cur.entries, 1, -1 do
    local e = cur.entries[i]
    if (e.k == "level" or e.start) and e.p then
      if now and now > e.p then took = "  (level took " .. K.Duration(now - e.p) .. ")" end
      break
    end
  end
  ns.Add("level", format("Reached level %d in %s%s", level, Zone(), took), cur, level)
  if db.opt.screens and Screenshot then C_Timer.After(1.2, Screenshot) end
end

local function OnDeath()
  cur.stats.deaths = (cur.stats.deaths or 0) + 1
  local where = Zone()
  local sub = GetSubZoneText and Str(GetSubZoneText())
  if sub and sub ~= where then where = where .. " (" .. sub .. ")" end
  local text = "Died in " .. where
  if lastHit and GetTime() - lastHit.t < 10 and lastHit.who then
    text = text .. ", killed by " .. lastHit.who .. (lastHit.what and (" (" .. lastHit.what .. ")") or "")
  end
  ns.Add("death", text .. format("  - death #%d", cur.stats.deaths))
  lastHit = nil
end

local function OnZone(silent)
  local z = GetRealZoneText and Str(GetRealZoneText())
  if not z or cur.stats.zones[z] then return end
  cur.stats.zones[z] = time()
  if silent then return end
  local inInstance = IsInInstance and IsInInstance()
  ns.Add("zone", (inInstance and "First time in " or "Discovered ") .. z)
end

local function QuestTitle(questID)
  if questID and C_QuestLog then
    if C_QuestLog.GetTitleForQuestID then
      local ok, t = pcall(C_QuestLog.GetTitleForQuestID, questID)
      if ok and Str(t) then return t end
    end
    if C_QuestLog.GetQuestInfo then
      local ok, t = pcall(C_QuestLog.GetQuestInfo, questID)
      if ok and Str(t) then return t end
    end
  end
  return lastQuestTitle
end

local function OnQuest(questID)
  local title = QuestTitle(questID) or ("quest " .. tostring(questID or "?"))
  lastQuestTitle = nil
  cur.stats.quests = (cur.stats.quests or 0) + 1
  ns.Add("quest", "Completed " .. title)
  if cur.stats.quests % 100 == 0 then ns.Add("other", format("%d quests completed", cur.stats.quests)) end
end

-- ENCOUNTER_END and BOSS_KILL can both come for one kill: the second one is dropped.
local function OnBoss(name, success)
  if success ~= 1 and success ~= true then return end
  name = Str(name)
  if not name then return end
  if lastBoss and lastBoss.name == name and GetTime() - lastBoss.t < 120 then return end
  lastBoss = { name = name, t = GetTime() }
  cur.stats.bosses = (cur.stats.bosses or 0) + 1
  ns.Add("boss", "Defeated " .. name)
end

local QHEX = { ffa335ee = 4, ffff8000 = 5, ffe6cc80 = 6, ff00ccff = 7, ff0070dd = 3, ff1eff00 = 2, ffffffff = 1, ff9d9d9d = 0 }
function ns.Quality(link)
  local q = tonumber(link:match("|cnIQ(%d+):"))
  if q then return q end
  local hex = link:match("|c(%x%x%x%x%x%x%x%x)")
  if hex and QHEX[hex:lower()] then return QHEX[hex:lower()] end
  local ok, _, _, iq = pcall(K.ItemInfo, link)
  if ok and type(iq) == "number" then return iq end
  return nil
end

local function OnLoot(msg)
  msg = Str(msg)
  if not msg then return end
  local mine = false
  for _, p in ipairs(selfLoot) do
    if msg:match(p) then
      mine = true
      break
    end
  end
  if not mine then return end
  local link = msg:match("(|c.-|Hitem:.-|h.-|h|r)")
  if not link then return end
  local q = ns.Quality(link)
  if q and q >= (db.opt.lootQuality or 4) then ns.Add("loot", "Looted " .. link) end
end

local function CheckGuild()
  if not guildReady or not GetGuildInfo then return end
  local g = GetGuildInfo("player")
  if g == nil and IsInGuild and IsInGuild() then return end
  if g ~= cur.guild then
    if g then
      ns.Add("other", "Joined the guild <" .. g .. ">")
    elseif cur.guild then
      ns.Add("other", "Left the guild <" .. cur.guild .. ">")
    end
    cur.guild = g
  end
end

local function Thousands(n)
  local s = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse()
  s = s:gsub("^,", "")
  return s
end

local function CheckGold(silent)
  local m = GetMoney() or 0
  for _, g in ipairs(GOLD) do
    local k = tostring(g)
    if m >= g * 10000 and not cur.stats.gold[k] then
      cur.stats.gold[k] = time()
      if not silent then ns.Add("other", "First time holding " .. Thousands(g) .. " gold") end
    end
  end
end

-- Who hit us last (Classic clients; Retail does not let addons read the combat log). Every
-- value can be secret on newer clients and is skipped then.
local function OnCombatLog()
  local _, sub, _, _, srcName, _, _, dstGUID, _, _, _, a12, a13 = CombatLogGetCurrentEventInfo()
  if K.Secret(dstGUID) or dstGUID ~= ns.guid then return end
  sub = Str(sub)
  if not sub then return end
  if sub == "SWING_DAMAGE" then
    lastHit = { who = Str(srcName), what = nil, t = GetTime() }
  elseif sub == "SPELL_DAMAGE" or sub == "SPELL_PERIODIC_DAMAGE" or sub == "RANGE_DAMAGE" then
    lastHit = { who = Str(srcName), what = Str(a13), t = GetTime() }
  elseif sub == "ENVIRONMENTAL_DAMAGE" then
    local kind = Str(a12)
    lastHit = { who = kind and kind:lower() or "the world", what = nil, t = GetTime() }
  end
end

function ns.Stats(c)
  local zones = 0
  for _ in pairs(c.stats and c.stats.zones or {}) do zones = zones + 1 end
  return {
    level = c.level, deaths = c.stats and c.stats.deaths or 0, quests = c.stats and c.stats.quests or 0,
    bosses = c.stats and c.stats.bosses or 0, zones = zones, played = ns.PlayedNow(c),
  }
end

function ns.Export(c)
  local out = { "Character Journal: " .. tostring(c.name) .. "-" .. tostring(c.realm) }
  for _, e in ipairs(c.entries) do
    local kd = ns.KIND[e.k]
    out[#out + 1] = format("%s  [%s]  %s", date("%Y-%m-%d %H:%M", e.t), kd and kd.label or e.k, K.Plain(e.s))
  end
  return table.concat(out, "\n")
end

-- events -------------------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(self, ev, a1, a2, a3, a4, a5)
  if ev == "ADDON_LOADED" then
    if a1 ~= ADDON then return end
    AureliaJournalDB = K.Defaults(AureliaJournalDB, DEFAULTS)
    db = AureliaJournalDB
    ns.db = db
    self:UnregisterEvent("ADDON_LOADED")
    return
  end
  if ev == "PLAYER_LOGIN" then
    ns.me = K.CharKey()
    ns.guid = UnitGUID("player")
    local fresh = db.chars[ns.me] == nil
    db.chars[ns.me] = K.Defaults(db.chars[ns.me], { entries = {}, stats = { deaths = 0, quests = 0, bosses = 0, zones = {}, gold = {} } })
    cur = db.chars[ns.me]
    ns.cur = cur
    cur.name = UnitName("player")
    cur.realm = GetRealmName()
    local _, class = UnitClass("player")
    cur.class = class
    cur.race = UnitRace("player")
    cur.level = UnitLevel("player")
    for _, g in ipairs({ "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF",
      "LOOT_ITEM_CREATED_SELF_MULTIPLE", "LOOT_ITEM_CREATED_SELF" }) do
      local p = K.Pattern(_G[g])
      if p then selfLoot[#selfLoot + 1] = p end
    end
    if fresh then
      OnZone(true)
      local e = ns.Add("other", format("Journal started at level %d in %s", cur.level or 0, Zone()))
      if e then e.start = true end
    end
    CheckGold(true)
    K.On(self, "PLAYER_LEVEL_UP", "PLAYER_DEAD", "ZONE_CHANGED_NEW_AREA", "QUEST_TURNED_IN", "QUEST_COMPLETE", "ENCOUNTER_END",
      "BOSS_KILL", "CHAT_MSG_LOOT", "ACHIEVEMENT_EARNED", "NEW_MOUNT_ADDED", "NEW_PET_ADDED", "PLAYER_GUILD_UPDATE", "PLAYER_MONEY",
      "TIME_PLAYED_MSG")
    if not K.retail and CombatLogGetCurrentEventInfo then K.On(self, "COMBAT_LOG_EVENT_UNFILTERED") end
    if ns.CreateMinimap then ns.CreateMinimap() end
    if db.opt.played then C_Timer.After(5, K.RequestPlayed) end
    C_Timer.After(2, function() OnZone(false) end)
    C_Timer.After(15, function()
      guildReady = true
      if not cur.guildKnown then
        local g = GetGuildInfo and GetGuildInfo("player")
        if g ~= nil or not (IsInGuild and IsInGuild()) then
          cur.guild = g
          cur.guildKnown = true
        end
      else
        CheckGuild()
      end
    end)
    return
  end
  if not cur then return end
  if ev == "COMBAT_LOG_EVENT_UNFILTERED" then
    OnCombatLog()
  elseif ev == "PLAYER_LEVEL_UP" then
    OnLevel(a1)
  elseif ev == "PLAYER_DEAD" then
    OnDeath()
  elseif ev == "ZONE_CHANGED_NEW_AREA" then
    C_Timer.After(1, function() OnZone(false) end)
  elseif ev == "QUEST_COMPLETE" then
    lastQuestTitle = GetTitleText and Str(GetTitleText()) or nil
  elseif ev == "QUEST_TURNED_IN" then
    OnQuest(a1)
  elseif ev == "ENCOUNTER_END" then
    OnBoss(a2, a5)
  elseif ev == "BOSS_KILL" then
    OnBoss(a2, true)
  elseif ev == "CHAT_MSG_LOOT" then
    OnLoot(a1)
  elseif ev == "ACHIEVEMENT_EARNED" then
    if GetAchievementInfo then
      local _, name = GetAchievementInfo(a1)
      if Str(name) then ns.Add("ach", "Achievement: " .. name) end
    end
  elseif ev == "NEW_MOUNT_ADDED" then
    if C_MountJournal and C_MountJournal.GetMountInfoByID then
      local name = C_MountJournal.GetMountInfoByID(a1)
      if Str(name) then ns.Add("other", "New mount: " .. name) end
    end
  elseif ev == "NEW_PET_ADDED" then
    if C_PetJournal and C_PetJournal.GetPetInfoByPetID then
      local name = select(8, C_PetJournal.GetPetInfoByPetID(a1))
      if Str(name) then ns.Add("other", "New pet: " .. name) end
    end
  elseif ev == "PLAYER_GUILD_UPDATE" then
    C_Timer.After(1, CheckGuild)
  elseif ev == "PLAYER_MONEY" then
    CheckGold(false)
  elseif ev == "TIME_PLAYED_MSG" then
    if type(a1) == "number" then cur.playedTotal, cur.playedClock = a1, GetTime() end
  end
end)
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")

SLASH_AURELIAJOURNAL1 = "/ajournal"
SLASH_AURELIAJOURNAL2 = "/charjournal"
SlashCmdList.AURELIAJOURNAL = function(msg)
  if not db then return end
  msg = strtrim(msg or "")
  local cmd, rest = msg:match("^(%S*)%s*(.-)$")
  cmd = (cmd or ""):lower()
  if cmd == "" then
    ns.Toggle()
  elseif cmd == "note" then
    if ns.AddNote(rest) then K.Print("note added") else K.Print("/ajournal note <text>") end
  elseif cmd == "export" then
    K.CopyBox("Character Journal", ns.Export(cur))
  elseif cmd == "minimap" then
    db.opt.minimap.hide = not db.opt.minimap.hide
    if ns.UpdateMinimap then ns.UpdateMinimap() end
  else
    K.Print("/ajournal  open the journal")
    K.Print("/ajournal note <text>  write a note")
    K.Print("/ajournal export  the whole journal as text")
    K.Print("/ajournal minimap  minimap button on/off")
  end
end

function AureliaJournal_OnAddonCompartmentClick()
  if ns.Toggle then ns.Toggle() end
end
