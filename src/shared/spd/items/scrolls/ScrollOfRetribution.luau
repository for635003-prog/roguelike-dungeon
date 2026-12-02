-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/ScrollOfRetribution.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Floats are rounded to float32 as Java's are (Jm.f32).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Scroll = J.Scroll
local ScrollOfRetribution =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfRetribution", Scroll)

function ScrollOfRetribution:init()
	Scroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_RETRIB
end

function ScrollOfRetribution:doRead()
	local curUser = J.Item.curUser
	local Dungeon = J.Dungeon

	self:detach(curUser.belongings.backpack)
	J.GameScene.flash(0x80FFFFFF)

	--scales from 0x to 1x power, maxing at ~10% HP
	local hpPercent = f32((curUser.HT - curUser.HP) / f32(curUser.HT))
	local power = math.min(4, f32(f32(4.45) * hpPercent))

	J.Sample.INSTANCE:play(J.Assets.Sounds.BLAST)
	J.GLog.i(J.Messages.get(self, "blast"))

	local targets = Class.make(J.ArrayList)

	--calculate targets first, in case damaging/blinding a target affects hero vision
	for _, mob in Dungeon.level.mobs:toArray() do
		if Dungeon.level.heroFOV[mob.pos] then
			targets:add(mob)
		end
	end

	for _, mob in targets do
		--deals 10%HT, plus 0-90%HP based on scaling
		mob:damage(Jm.round(f32(f32(mob.HT / f32(10)) + f32(f32(mob.HP * power) * f32(0.225)))), self)
		if mob:isAlive() then
			J.Buff.prolong(mob, J.Blindness, J.Blindness.DURATION)
		end
	end

	J.Buff.prolong(curUser, J.Weakness, J.Weakness.DURATION)
	J.Buff.prolong(curUser, J.Blindness, J.Blindness.DURATION)
	Dungeon.observe()

	self:identify()

	self:readAnimation()
end

function ScrollOfRetribution:value(): number
	return if self:isKnown() then 40 * self._quantity else Scroll.value(self)
end

return ScrollOfRetribution
