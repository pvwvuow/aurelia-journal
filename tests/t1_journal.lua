-- Character Journal: start, levels, deaths, zones, quests, bosses, loot, guild, gold, notes, export.
local ns = W.ns
local db = AureliaJournalDB
local c = db.chars["Testchar-Testrealm"]
W.ok(c, "character saved")
W.ok(c.entries[1] and c.entries[1].s:find("Journal started", 1, true), "the journal starts itself")
local function last() return c.entries[#c.entries] end
local function count() return #c.entries end

W.fire("TIME_PLAYED_MSG", 720000, 3600)
W.fire("PLAYER_LEVEL_UP", 61)
W.eq(last().k, "level", "level entry")
W.ok(last().s:find("Reached level 61", 1, true), "level text")
W.clock = W.clock + 3600
W.fire("PLAYER_LEVEL_UP", 62)
W.ok(last().s:find("level took 1h 0m", 1, true), "how long the level took: " .. last().s)

if not W.retail then W.fire("COMBAT_LOG_EVENT_UNFILTERED") end
W.fire("PLAYER_DEAD")
W.eq(last().k, "death", "death entry")
W.ok(last().s:find("Died in Elwynn Forest (Goldshire)", 1, true), "where: " .. last().s)
if not W.retail then W.ok(last().s:find("Kobold Miner", 1, true), "the killer on Classic") end
W.eq(c.stats.deaths, 1, "death counted")

W.zone = "Westfall"
W.fire("ZONE_CHANGED_NEW_AREA")
W.flush()
W.eq(last().s, "Discovered Westfall", "new zone")
local n = count()
W.fire("ZONE_CHANGED_NEW_AREA")
W.flush()
W.eq(count(), n, "a zone is only discovered once")

W.fire("QUEST_COMPLETE")
W.fire("QUEST_TURNED_IN", 176, 1000, 500)
W.ok(last().s:find(W.retail and "Completed A Threat Within" or "Completed The Fargodeep Mine", 1, true), "quest: " .. last().s)
W.eq(c.stats.quests, 1, "quest counted")

W.fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
W.eq(last().s, "Defeated Lucifron", "boss")
n = count()
W.fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
W.fire("ENCOUNTER_END", 664, "Magmadar", 9, 40, 0)
W.eq(count(), n, "no double kill, no wipe")

W.fire("CHAT_MSG_LOOT", "You receive loot: " .. W.link(19019) .. ".", "Testchar")
W.eq(last().k, "loot", "epic loot")
n = count()
W.fire("CHAT_MSG_LOOT", "You receive loot: " .. W.link(2589) .. "x5.", "Testchar")
W.fire("CHAT_MSG_LOOT", "Bob receives loot: " .. W.link(19019) .. ".", "Bob")
W.eq(count(), n, "no common loot, no loot of others")

W.guild = "Aurelia Testers"
W.fire("PLAYER_GUILD_UPDATE", "player")
W.flush()
W.eq(last().s, "Joined the guild <Aurelia Testers>", "guild")

W.money = 1000 * 10000 + 5
W.fire("PLAYER_MONEY")
W.eq(last().s, "First time holding 1,000 gold", "gold milestone")

if W.retail then
  W.fire("ACHIEVEMENT_EARNED", 6)
  W.eq(last().s, "Achievement: Level 10", "achievement")
  W.fire("NEW_MOUNT_ADDED", 6)
  W.eq(last().s, "New mount: Swift White Steed", "mount")
end

W.ok(ns.AddNote("Met a nice guild today"), "note")
W.eq(last().k, "note", "note kind")
W.eq(ns.AddNote("  "), nil, "empty note refused")

local text = ns.Export(c)
W.ok(text:find("Reached level 61", 1, true), "export has the levels")
W.ok(text:find("Looted [Thunderfury", 1, true) and not text:find("|H", 1, true), "export is plain text")

W.slash("/ajournal")
W.ok(W.findText("Reached level 62"), "the window shows the journal")
W.ok(ns.Delete(c, last()), "delete a line")
