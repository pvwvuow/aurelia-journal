# Changelog

## 1.0.3

- The minimap button and the addon list now show the new Aurelia icon: the A with a big sun inside our own
  gold ring (1.0.2 still carried the old picture).

## 1.0.2

- Bosses are recorded on clients that only announce BOSS_KILL, too.
- Quest names on older Classic clients instead of "quest 12345".
- Combat log and chat values the game keeps secret are skipped instead of raising an error.
- More of your own loot messages are recognised (created items in stacks).
- The Aurelia minimap button has its own gold ring and no longer raises an error while you drag it.

## 1.0.1

- One round Aurelia button on the minimap (the A with the sun) for all your Aurelia addons. Hover it to see
  every addon at a glance, click to open one, drag to move it. Showing, hiding and moving it is shared.
- `/aurelia test` checks every installed Aurelia addon in your own game and gives a report to copy.
- `/aurelia minimap` shows or hides the button. The addon list shows the Aurelia icon.

## 1.0.0

- First release: an automatic journal for every character.
- Level ups with zone and how long the level took, deaths with place (and the killer on Classic clients),
  first visits to zones and dungeons, completed quests, bosses, epic loot, achievements, mounts and pets,
  guild changes and gold milestones.
- Your own notes, filters per kind, a stats line (deaths, quests, zones, bosses, played) and a plain-text export.
- Optional screenshot at every level up. Works on Retail, Classic and WoW Forever.
