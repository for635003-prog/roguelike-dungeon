-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/ScrollOfRage.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Scroll = J.Scroll
local ScrollOfRage = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfRage", Scroll)

function ScrollOfRage:init()
	Scroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_RAGE
end

function ScrollOfRage:doRead()
	local curUser = J.Item.curUser
	local Dungeon = J.Dungeon
	local Amok = J.Amok

	self:detach(curUser.belongings.backpack)
	for _, mob in Dungeon.level.mobs:toArray() do
		mob:beckon(curUser.pos)
		if mob.alignment ~= J.Char.Alignment.ALLY and Dungeon.level.heroFOV[mob.pos] then
			J.Buff.prolong(mob, Amok, 5)
		end
	end

	J.GLog.w(J.Messages.get(self, "roar"))
	self:identify()

	local Speck = J.Speck
	curUser.sprite:centerEmitter():start(Speck.factory(Speck.SCREAM), J.Jm.f32(0.3), 3)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CHALLENGE)

	self:readAnimation()
end

function ScrollOfRage:value(): number
	return if self:isKnown() then 40 * self._quantity else Scroll.value(self)
end

return ScrollOfRage
