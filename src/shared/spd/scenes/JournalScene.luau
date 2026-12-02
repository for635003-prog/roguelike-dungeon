-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/JournalScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The journal from the title screen: one of WndJournal's tabs (badges, catalog, guide, alchemy) in
-- a panel, and the buttons that switch between them.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local PixelScene = J.PixelScene
local JournalScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.JournalScene", PixelScene)

JournalScene.WIDTH_P = 126
JournalScene.WIDTH_L = 216

local lastIDX = 0

-- the tab the original's switch makes for lastIDX, and whether it updates its list
local TABS = {
	[0] = { "BadgesTab", false },
	[1] = { "CatalogTab", true },
	[2] = { "GuideTab", true },
	[3] = { "AlchemyTab", false },
}
JournalScene.TABS = TABS

function JournalScene:create()
	PixelScene.create(self)

	local Camera, Icons, Messages, Chrome = J.Camera, J.Icons, J.Messages, J.Chrome
	local SPD, StyledButton = J.ShatteredPixelDungeon, J.StyledButton

	J.Dungeon.hero = nil
	J.Badges.loadGlobal()
	J.Journal.loadGlobal()

	J.Potion.clearColors()
	J.Scroll.clearLabels()
	J.Ring.clearGems()

	-- need to re-initialize the texture here, as it may be invalid
	Class.make(J.TerrainFeaturesTilemap, Class.make(J.SparseArray), Class.make(J.SparseArray))

	local Assets = J.Assets
	J.Music.INSTANCE:playTracks(J.JArray.of(Assets.Music.THEME_1, Assets.Music.THEME_2), J.JArray.of(1, 1), false)

	PixelScene.uiCamera.visible = false

	local w = Camera.main.width
	local h = Camera.main.height

	local insets = self:getCommonInsets()

	local BG = Class.make(J.TitleBackground, w, h)
	-- BG added later

	w = Jm.toInt(f32(w - f32(insets.left + insets.right)))
	h = Jm.toInt(f32(h - f32(insets.top + insets.bottom)))

	local top = 20

	local title = Class.make(J.IconTitle, Icons.JOURNAL:get(), Messages.get(self, "title"))
	title:setSize(200, 0)
	title:setPos(
		f32(insets.left + f32(f32(w - title:reqWidth()) / 2)),
		f32(insets.top + f32(f32(top - title:height()) / 2))
	)
	PixelScene.align(title)
	self:add(title)

	local panel = Chrome.get(Chrome.Type.TOAST)

	local pw = (if PixelScene.landscape() then JournalScene.WIDTH_L else JournalScene.WIDTH_P) + panel:marginHor()
	local ph = h - 50 + panel:marginVer()

	panel:size(pw, ph)
	panel.x = f32(insets.left + f32(f32(w - pw) / 2))
	panel.y = f32(insets.top + top)
	self:add(panel)

	-- case 0: default:
	local tab = TABS[lastIDX] or TABS[0]
	local t = Class.make(J.WndJournal[tab[1]])
	self:add(t)
	t:setRect(
		f32(panel.x + panel:marginLeft()),
		f32(panel.y + panel:marginTop()),
		f32(panel:width() - panel:marginHor()),
		f32(panel:height() - panel:marginVer())
	)
	if tab[2] then
		t:updateList()
	end

	local function tabButton(idx: number, titleKey: string): any
		local b = Class.make(StyledButton, Chrome.Type.GREY_BUTTON_TR, "")
		b.onClick = function(btn: any)
			if lastIDX ~= idx then
				lastIDX = idx
			end
			SPD.seamlessResetScene()
			StyledButton.onClick(btn)
		end
		b.hoverText = function(_btn: any): string?
			return Messages.get(J.WndJournal[titleKey], "title")
		end
		return b
	end

	local btnBadges = tabButton(0, "BadgesTab")
	btnBadges:icon(Icons.BADGES:get())
	btnBadges:setRect(panel.x, f32(f32(panel.y + ph) - 3), f32(f32(pw / 4) + 1.5), if lastIDX == 0 then 25 else 20)
	PixelScene.align(btnBadges)
	if lastIDX ~= 0 then
		btnBadges:icon():brightness(f32(0.6))
	end
	self:addToBack(btnBadges)

	local btnCatalog = tabButton(1, "CatalogTab")
	btnCatalog:icon(Icons.CATALOG:get())
	btnCatalog:setRect(
		f32(btnBadges:right() - 2),
		btnBadges:top(),
		f32(f32(pw / 4) + 1.5),
		if lastIDX == 1 then 25 else 20
	)
	PixelScene.align(btnCatalog)
	if lastIDX ~= 1 then
		btnCatalog:icon():brightness(f32(0.6))
	end
	self:addToBack(btnCatalog)

	local btnGuide = tabButton(2, "GuideTab")
	btnGuide:icon(Class.make(J.ItemSprite, J.ItemSpriteSheet.MASTERY))
	btnGuide:setRect(
		f32(btnCatalog:right() - 2),
		btnBadges:top(),
		f32(f32(pw / 4) + 1.5),
		if lastIDX == 2 then 25 else 20
	)
	PixelScene.align(btnGuide)
	if lastIDX ~= 2 then
		btnGuide:icon():brightness(f32(0.6))
	end
	self:addToBack(btnGuide)

	local btnAlchemy = tabButton(3, "AlchemyTab")
	btnAlchemy:icon(Icons.ALCHEMY:get())
	btnAlchemy:setRect(
		f32(btnGuide:right() - 2),
		btnBadges:top(),
		f32(f32(pw / 4) + 1.5),
		if lastIDX == 3 then 25 else 20
	)
	PixelScene.align(btnAlchemy)
	if lastIDX ~= 3 then
		btnAlchemy:icon():brightness(f32(0.6))
	end
	self:addToBack(btnAlchemy)

	self:addToBack(BG)

	local btnExit = Class.make(J.ExitButton)
	btnExit:setPos(f32(f32(insets.left + w) - btnExit:width()), insets.top)
	self:add(btnExit)

	self:fadeIn()
end

function JournalScene:destroy()
	J.Badges.saveGlobal()

	PixelScene.destroy(self)
end

function JournalScene:onBackPressed()
	J.ShatteredPixelDungeon.switchNoFade(J.TitleScene)
end

return JournalScene
