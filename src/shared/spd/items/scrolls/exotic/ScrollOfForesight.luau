-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/exotic/ScrollOfForesight.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticScroll = J.ExoticScroll
local ScrollOfForesight =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfForesight", ExoticScroll)

function ScrollOfForesight:init()
	ExoticScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_FORESIGHT
end

function ScrollOfForesight:doRead()
	local curUser = J.Item.curUser
	self:detach(curUser.belongings.backpack)
	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)

	J.Buff.affect(curUser, J.Foresight, J.Foresight.DURATION)

	self:identify()

	self:readAnimation()
end

return ScrollOfForesight
