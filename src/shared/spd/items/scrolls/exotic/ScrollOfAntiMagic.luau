-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/exotic/ScrollOfAntiMagic.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticScroll = J.ExoticScroll
local ScrollOfAntiMagic =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfAntiMagic", ExoticScroll)

function ScrollOfAntiMagic:init()
	ExoticScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_ANTIMAGIC
end

function ScrollOfAntiMagic:doRead()
	local curUser = J.Item.curUser
	self:detach(curUser.belongings.backpack)
	J.Buff.affect(curUser, J.MagicImmune, J.MagicImmune.DURATION)
	Class.make(J.Flare, 5, 32):color(0x00FF00, true):show(curUser.sprite, 2)

	self:identify()

	self:readAnimation()
end

return ScrollOfAntiMagic
