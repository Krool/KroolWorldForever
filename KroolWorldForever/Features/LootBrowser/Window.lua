-- Loot Browser's window: dungeons and raids on the left, the chosen one's bosses, rares and trash in
-- the middle, and what the chosen boss drops on the right with the chance per kill. Hover an item for
-- its tooltip; shift-click links it and ctrl-click tries it on (the game's own modified click).
-- Built on first open, never at file scope. Read only.

local _, root = ...
local ns = root.Feature("lootbrowser")
local UI = root.UI

local W, H, ROW_H = 820, 520, 22
local LEFT_W, MID_W, TOP, BOTTOM = 220, 230, -62, 30
local DIM = "|cffaaaaaa"
local frame

-- A scrolling list in an inset, with a title above it.
local function Pane(f)
	local p = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
	local scroll = CreateFrame("ScrollFrame", nil, p, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 4, -4)
	scroll:SetPoint("BOTTOMRIGHT", -26, 4)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(10, 10)
	scroll:SetScrollChild(content)
	p.scroll, p.content, p.rows, p.heads, p.width = scroll, content, {}, {}, 100
	p.title = UI.Text(f, "GameFontNormal")
	p.title:SetPoint("BOTTOMLEFT", p, "TOPLEFT", 6, 4)
	p.title:SetWordWrap(false)
	return p
end

local function Row(p, i)
	local r = p.rows[i]
	if r then
		return r
	end
	r = CreateFrame("Button", nil, p.content)
	r:SetHeight(ROW_H - 2)
	UI.Hover(r)
	r.sel = UI.Selected(r)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(18, 18)
	r.icon:SetPoint("LEFT", 3, 0)
	r.right = UI.Text(r, "GameFontHighlightSmall", "RIGHT")
	r.right:SetPoint("RIGHT", -4, 0)
	r.right:SetWidth(78)
	r.right:SetWordWrap(false)
	r.text = UI.Text(r, "GameFontHighlight")
	r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
	r.text:SetPoint("RIGHT", r.right, "LEFT", -4, 0)
	r.text:SetWordWrap(false)
	r:SetScript("OnClick", UI.Safe(function(self, button)
		if self.onClick then
			self.onClick(self, button)
		end
	end, ns))
	r:SetScript("OnEnter", function(self)
		if self.onEnter and GameTooltip then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			if pcall(self.onEnter, self) then
				GameTooltip:Show()
			end
		end
	end)
	r:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	p.rows[i] = r
	return r
end

local function Head(p, i)
	local h = p.heads[i]
	if not h then
		h = UI.Text(p.content, "GameFontNormalSmall")
		h.line = UI.Divider(p.content, 100)
		h.line:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -2)
		p.heads[i] = h
	end
	return h
end

-- Lays one pane's rows out: entries are { head = text } or a row's fields.
local function Fill(p, entries)
	for _, r in ipairs(p.rows) do
		r:Hide()
	end
	for _, h in ipairs(p.heads) do
		h:Hide()
		h.line:Hide()
	end
	local y, nr, nh = -4, 0, 0
	for _, e in ipairs(entries) do
		if e.head then
			nh = nh + 1
			local h = Head(p, nh)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", 6, y - 6)
			h:SetText(e.head)
			h.line:SetWidth(p.width - 12)
			h:Show()
			h.line:Show()
			y = y - 24
		else
			nr = nr + 1
			local r = Row(p, nr)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, y)
			r:SetWidth(p.width)
			if e.icon then
				UI.SetIcon(r.icon, e.icon)
				r.icon:Show()
			else
				r.icon:Hide()
			end
			r.text:SetText(e.text or "")
			r.right:SetText(e.right or "")
			if e.selected then
				r.sel:Show()
			else
				r.sel:Hide()
			end
			r.onClick, r.onEnter, r.itemID = e.onClick, e.onEnter, e.item
			r:Show()
			y = y - ROW_H
		end
	end
	p.content:SetWidth(p.width)
	p.content:SetHeight(math.max(10, -y + 4))
end

local function ItemTip(row)
	GameTooltip:SetItemByID(row.itemID)
end

local function ItemClick(row)
	local ok, _, link = pcall(C_Item.GetItemInfo, row.itemID)
	if ok and type(link) == "string" and type(HandleModifiedItemClick) == "function" then
		pcall(HandleModifiedItemClick, link) -- shift links it, ctrl tries it on; a plain click does nothing
	end
end

local function Selected()
	local inst = ns.Instance(ns.db.map) or ns.Instances()[1]
	local src = inst and inst.list and (inst.list[ns.db.src] or inst.list[1])
	return inst, src
end

function ns.RefreshWindow()
	if not (frame and frame:IsShown()) then
		return
	end
	local inst, src = Selected()

	-- Left: dungeons, raids, then the ones Forever added (no loot here yet).
	local left, section = {}, nil
	for _, i in ipairs(ns.Instances()) do
		local head = i.raid and "Raids" or "Dungeons"
		if head ~= section then
			left[#left + 1] = { head = head }
			section = head
		end
		left[#left + 1] = {
			text = i.name,
			right = DIM .. ns.Levels(i) .. "|r",
			selected = i == inst,
			onClick = function()
				ns.db.map, ns.db.src = i.map, 1
				UI.Sound("click")
				ns.RefreshWindow()
			end,
		}
	end
	local newer = (ns.Data and ns.Data.newer) or {}
	if #newer > 0 then
		left[#left + 1] = { head = "Added By Forever" }
		for _, name in ipairs(newer) do
			left[#left + 1] = {
				text = DIM .. name .. "|r",
				onEnter = function()
					GameTooltip:SetText(name, 1, 0.82, 0)
					GameTooltip:AddLine("Forever added this dungeon. Its loot is not in Loot Browser's data yet.", 1, 1, 1, true)
				end,
			}
		end
	end
	Fill(frame.left, left)
	frame.left.title:SetText("Dungeons and Raids")

	-- Middle: the instance's bosses in order, its rares, its trash.
	local mid = {}
	section = nil
	if inst then
		for n, s in ipairs(inst.list or {}) do
			local head = s.kind == "boss" and "Bosses" or s.kind == "rare" and "Rares" or "Trash"
			if head ~= section then
				mid[#mid + 1] = { head = head }
				section = head
			end
			mid[#mid + 1] = {
				text = s.kind == "trash" and "Trash Drops" or s.name,
				right = DIM .. #ns.Loot(s) .. "|r",
				selected = s == src,
				onClick = function()
					ns.db.map, ns.db.src = inst.map, n
					UI.Sound("click")
					ns.RefreshWindow()
				end,
				onEnter = function()
					GameTooltip:SetText(ns.SourceName(inst, s), 1, 0.82, 0)
					GameTooltip:AddLine(("%d items worth listing."):format(#ns.Loot(s)), 1, 1, 1, true)
					if s.kind == "trash" then
						GameTooltip:AddLine("What the other creatures here drop that nothing outside the dungeons and raids does, at the best chance of any of them.", 0.7, 0.7, 0.7, true)
					end
				end,
			}
		end
		frame.mid.title:SetText(inst.name .. "  " .. DIM .. (inst.raid and "Raid" or "Dungeon") .. " " .. ns.Levels(inst) .. "|r")
	else
		frame.mid.title:SetText("")
	end
	Fill(frame.mid, mid)

	-- Right: the drops, best quality first, then likeliest.
	local right = {}
	if src then
		for _, e in ipairs(ns.Loot(src)) do
			right[#right + 1] = {
				icon = ns.ItemIconFile(e.id),
				text = ns.Colored(e.id),
				right = ns.Chance(e.pct),
				item = e.id,
				onEnter = ItemTip,
				onClick = ItemClick,
			}
		end
		frame.right.title:SetText(ns.SourceName(inst, src))
	else
		frame.right.title:SetText("")
	end
	Fill(frame.right, right)
	frame.empty:SetShown(#right == 0)
end

local function Layout(f)
	local w = f:GetWidth()
	w = type(w) == "number" and w > 0 and w or W
	local rightW = math.max(200, w - LEFT_W - MID_W - 36)
	f.left:ClearAllPoints()
	f.left:SetPoint("TOPLEFT", 10, TOP)
	f.left:SetPoint("BOTTOMLEFT", 10, BOTTOM)
	f.left:SetWidth(LEFT_W)
	f.mid:ClearAllPoints()
	f.mid:SetPoint("TOPLEFT", f.left, "TOPRIGHT", 8, 0)
	f.mid:SetPoint("BOTTOMLEFT", f.left, "BOTTOMRIGHT", 8, 0)
	f.mid:SetWidth(MID_W)
	f.right:ClearAllPoints()
	f.right:SetPoint("TOPLEFT", f.mid, "TOPRIGHT", 8, 0)
	f.right:SetPoint("BOTTOMRIGHT", -10, BOTTOM)
	f.left.width, f.mid.width, f.right.width = LEFT_W - 34, MID_W - 34, rightW - 34
	ns.RefreshWindow()
end

local function Build()
	frame = UI.Window(root.ID.prefix .. "LootBrowserFrame", "Loot Browser", W, H, ns.icon)
	if type(frame.Inset) == "table" then
		frame.Inset:Hide() -- the panes bring their own insets
	end
	frame.left, frame.mid, frame.right = Pane(frame), Pane(frame), Pane(frame)
	frame.empty = UI.Empty(frame.right, UI.ATLAS.search, 220)
	frame.empty:SetText("Nothing worth listing.")
	frame.note = UI.Text(frame, "GameFontDisableSmall")
	frame.note:SetPoint("BOTTOMLEFT", 14, 10)
	frame.note:SetText("Classic drop data (cmangos): Forever may have changed some drops. Shift-click links an item, ctrl-click tries it on.")
	frame.gear = UI.IconButton(frame, 18, UI.GEAR_ICON, function()
		UI.HandOff(frame)
		root.OpenSettings(ns)
	end)
	frame.gear:SetPoint("BOTTOMRIGHT", -26, 6)
	UI.Tip(frame.gear, function()
		return "Settings", { "Loot Browser's settings." }
	end)
	UI.Resizable(frame, "lootbrowser", 660, 380, Layout)
end

function ns.OnOpen()
	if not ns.enabled then
		return
	end
	if not frame then
		Build()
	end
	frame:Show()
	Layout(frame)
end

function ns.CloseWindow()
	if frame then
		frame:Hide()
	end
end

function ns.WindowFrame()
	return frame
end
