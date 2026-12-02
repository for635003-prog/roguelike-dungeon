-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/exotic/ScrollOfPassage.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticScroll = J.ExoticScroll
local ScrollOfPassage =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfPassage", ExoticScroll)

function ScrollOfPassage:init()
	ExoticScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_PASSAGE
end

function ScrollOfPassage:doRead()
	local curUser = J.Item.curUser
	local Dungeon = J.Dungeon
	self:detach(curUser.belongings.backpack)
	self:identify()
	self:readAnimation()

	if not Dungeon.interfloorTeleportAllowed() then
		J.GLog.w(J.Messages.get(J.ScrollOfTeleportation, "no_tele"))
		return
	end

	J.Level.beforeTransition()
	local InterlevelScene = J.InterlevelScene
	InterlevelScene.mode = InterlevelScene.Mode.RETURN
	InterlevelScene.returnDepth = math.max(1, (Dungeon.depth - 1 - math.fmod(Dungeon.depth - 2, 5)))
	InterlevelScene.returnBranch = 0
	InterlevelScene.returnPos = -1
	J.Game.switchScene(InterlevelScene)
end

return ScrollOfPassage
