-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/exotic/ScrollOfDread.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticScroll = J.ExoticScroll
local ScrollOfDread =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfDread", ExoticScroll)

function ScrollOfDread:init()
	ExoticScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_DREAD
end

function ScrollOfDread:doRead()
	local curUser = J.Item.curUser
	local Dungeon = J.Dungeon
	self:detach(curUser.belongings.backpack)
	Class.make(J.Flare, 5, 32):color(0xFF0000, true):show(curUser.sprite, 2)
	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)

	for _, mob in Dungeon.level.mobs:toArray() do
		if mob.alignment ~= J.Char.Alignment.ALLY and Dungeon.level.heroFOV[mob.pos] then
			if not mob:isImmune(J.Dread) then
				J.Buff.affect(mob, J.Dread).object = curUser:id()
			else
				J.Buff.affect(mob, J.Terror, J.Terror.DURATION).object = curUser:id()
			end
		end
	end

	self:identify()

	self:readAnimation()
end

return ScrollOfDread
