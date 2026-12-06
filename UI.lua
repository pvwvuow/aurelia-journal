local ADDON, ns = ...
local K = ns.K
local C = K.C

local win, list, stats, charSel, note, empty
local view

local function Viewed()
  return ns.db.chars[view or ns.me] or ns.cur
end

local function MakeRow(parent)
  local r = K.Row(parent)
  r.date = K.Text(r, 11, C.dim)
  r.date:SetPoint("LEFT", r, "LEFT", 6, 0)
  r.date:SetWidth(112)
  r.kind = K.Text(r, 11)
  r.kind:SetPoint("LEFT", r, "LEFT", 122, 0)
  r.kind:SetWidth(50)
  r.text = K.Text(r, 12)
  r.text:SetPoint("LEFT", r, "LEFT", 176, 0)
  r.text:SetPoint("RIGHT", r, "RIGHT", -4, 0)
  r:SetScript("OnEnter", function(self)
    local e = self.e
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(date("%A %Y-%m-%d %H:%M", e.t))
    GameTooltip:AddLine(e.s, 1, 1, 1, true)
    if e.lvl then GameTooltip:AddLine("Level " .. e.lvl, 0.7, 0.7, 0.7) end
    if e.z then GameTooltip:AddLine(e.z, 0.7, 0.7, 0.7) end
    if e.p then GameTooltip:AddLine("Played " .. K.Duration(e.p), 0.7, 0.7, 0.7) end
    GameTooltip:AddLine("Right-click to delete this line", 0.5, 0.5, 0.5)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", function(self, btn)
    local e = self.e
    if btn ~= "RightButton" or not e then return end
    local c = Viewed()
    K.Confirm("Delete this line from the journal?", function()
      ns.Delete(c, e)
      ns.Refresh()
    end)
  end)
  return r
end

local function UpdateRow(r, e)
  r.e = e
  r.date:SetText(date("%Y-%m-%d %H:%M", e.t))
  local kd = ns.KIND[e.k] or ns.KIND.other
  r.kind:SetText(K.Colored(kd.label, kd.hex))
  r.text:SetText(e.s)
end

function ns.Refresh()
  if not win or not win:IsShown() then return end
  local c = Viewed()
  if not c then return end
  charSel.Refresh()
  local s = ns.Stats(c)
  stats:SetText(format("Level %s   |cfff26659%d deaths|r   %d quests   %d zones   %d bosses%s", tostring(s.level or "?"),
    s.deaths, s.quests, s.zones, s.bosses, s.played and ("   played " .. K.Duration(s.played)) or ""))
  local rows, show = {}, ns.db.opt.show
  for i = #c.entries, 1, -1 do
    local e = c.entries[i]
    local k = ns.KIND[e.k] and e.k or "other"
    if show[k] then rows[#rows + 1] = e end
  end
  list.SetData(rows)
  empty:SetShown(#rows == 0)
end

local function Build()
  local o = ns.db.opt
  win = K.Window("AureliaJournalWindow", "Aurelia  |cff999999Character Journal|r", 640, 480, ns.db.ui.pos)
  charSel = K.Select(win, 200, function()
    local t = {}
    for key, c in pairs(ns.db.chars) do
      t[#t + 1] = { value = key, text = K.Colored(c.name or key, K.ClassHex(c.class)) .. " |cff888888" .. tostring(c.level or "") .. "|r" }
    end
    table.sort(t, function(a, b) return a.value < b.value end)
    return t
  end, function() return view or ns.me end, function(v)
    view = v
    ns.Refresh()
  end)
  charSel:SetPoint("TOPLEFT", win, "TOPLEFT", 16, -44)
  stats = K.Text(win, 12)
  stats:SetPoint("LEFT", charSel, "RIGHT", 14, 0)
  stats:SetPoint("RIGHT", win, "RIGHT", -16, 0)

  local prev
  for _, kd in ipairs(ns.KINDS) do
    local key = kd.key
    local chk = K.Check(win, kd.label, function() return o.show[key] end, function(v)
      o.show[key] = v
      ns.Refresh()
    end)
    if prev then chk:SetPoint("LEFT", prev.label, "RIGHT", 12, 0) else chk:SetPoint("TOPLEFT", win, "TOPLEFT", 16, -78) end
    prev = chk
  end

  list = K.List(win, 20, MakeRow, UpdateRow)
  list:SetPoint("TOPLEFT", win, "TOPLEFT", 12, -98)
  list:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -12, 44)
  empty = K.Text(win, 12, C.dim, "CENTER")
  empty:SetPoint("CENTER", win, "CENTER", 0, 0)
  empty:SetText("Nothing here yet. Your story starts now.")

  note = K.Input(win, 270, "Write a note for this character", nil)
  note:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 16, 14)
  local add = K.Button(win, "Add note", 76, 22, function()
    if ns.AddNote(note:GetText(), view or ns.me) then
      note:SetText("")
      note:ClearFocus()
      ns.Refresh()
    end
  end)
  add:SetPoint("LEFT", note, "RIGHT", 8, 0)
  note:SetScript("OnEnterPressed", function() add:Click() end)
  local export = K.Button(win, "Export", 64, 22, function()
    local c = Viewed()
    if c then K.CopyBox("Character Journal: " .. tostring(c.name), ns.Export(c)) end
  end)
  export:SetPoint("LEFT", add, "RIGHT", 8, 0)
  local shots = K.Check(win, "Level-up screenshot", function() return o.screens end, function(v) o.screens = v end,
    "Takes a screenshot a moment after every level up.")
  shots:SetPoint("LEFT", export, "RIGHT", 14, 0)

  win:SetScript("OnShow", function() ns.Refresh() end)
  list.Layout()
end

function ns.Show()
  if not ns.db then return end
  if not win then Build() end
  win:Show()
  ns.Refresh()
end

function ns.Toggle()
  if win and win:IsShown() then win:Hide() else ns.Show() end
end

function ns.CreateMinimap()
  ns.mm = K.MinimapButton("Interface\\Icons\\INV_Misc_Book_09", ns.db.opt.minimap, function() ns.Toggle() end,
    "Aurelia: Character Journal", "Click to open. Drag to move.")
end

function ns.UpdateMinimap()
  if ns.mm then ns.mm:SetShown(not ns.db.opt.minimap.hide) end
end
