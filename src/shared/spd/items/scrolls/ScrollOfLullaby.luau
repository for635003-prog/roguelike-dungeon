-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/ScrollOfLullaby.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Scroll = J.Scroll
local ScrollOfLullaby = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfLullaby", Scroll)

function ScrollOfLullaby:init()
	Scroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_LULLABY
end

function ScrollOfLullaby:doRead()
	local curUser = J.Item.curUser
	local Dungeon = J.Dungeon
	local Speck = J.Speck

	self:detach(curUser.belongings.backpack)
	curUser.sprite:centerEmitter():start(Speck.factory(Speck.NOTE), J.Jm.f32(0.3), 5)
	J.Sample.INSTANCE:play(J.Assets.Sounds.LULLABY)

	for _, mob in Dungeon.level.mobs:toArray() do
		if Dungeon.level.heroFOV[mob.pos] then
			J.Buff.affect(mob, J.Drowsy, J.Drowsy.DURATION)
			mob.sprite:centerEmitter():start(Speck.factory(Speck.NOTE), J.Jm.f32(0.3), 5)
		end
	end

	J.Buff.affect(curUser, J.Drowsy, J.Drowsy.DURATION)

	J.GLog.i(J.Messages.get(self, "sooth"))

	self:identify()
	self:readAnimation()
end

function ScrollOfLullaby:value(): number
	return if self:isKnown() then 40 * self._quantity else Scroll.value(self)
end

return ScrollOfLullaby
