-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/exotic/ScrollOfPsionicBlast.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The damage is float arithmetic, rounded as Java's is (Jm.f32, Jm.round).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ExoticScroll = J.ExoticScroll
local ScrollOfPsionicBlast =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfPsionicBlast", ExoticScroll)

function ScrollOfPsionicBlast:init()
	ExoticScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_PSIBLAST
end

function ScrollOfPsionicBlast:doRead()
	local curUser = J.Item.curUser
	local Dungeon = J.Dungeon
	local Buff = J.Buff
	local Blindness = J.Blindness

	self:detach(curUser.belongings.backpack)
	J.GameScene.flash(0x80FFFFFF)

	J.Sample.INSTANCE:play(J.Assets.Sounds.BLAST)
	J.GLog.i(J.Messages.get(J.ScrollOfRetribution, "blast"))

	local targets = Class.make(J.ArrayList)

	--calculate targets first, in case damaging/blinding a target affects hero vision
	for _, mob in Dungeon.level.mobs:toArray() do
		if Dungeon.level.heroFOV[mob.pos] then
			targets:add(mob)
		end
	end

	for _, mob in targets do
		--always kills non-resistant enemies
		--resistant enemies take 50% current HP at full health, scaling to 75% at 1/2 HP, and 100% at 1/3 hp
		mob:damage(Jm.round(f32(f32(mob.HT / f32(2)) + f32(mob.HP / f32(2)))), self)
		if mob:isAlive() then
			Buff.prolong(mob, Blindness, Blindness.DURATION)
		end
	end

	curUser:damage(math.max(0, Jm.round(f32(curUser.HT * f32(f32(0.5) * f32(math.pow(0.9, targets:size())))))), self)
	if curUser:isAlive() then
		Buff.prolong(curUser, Blindness, Blindness.DURATION)
		Buff.prolong(curUser, J.Weakness, f32(J.Weakness.DURATION * f32(5)))
		Dungeon.observe()
		self:readAnimation()
	else
		J.Badges.validateDeathFromFriendlyMagic()
		Dungeon.fail(self)
		J.GLog.n(J.Messages.get(self, "ondeath"))
	end

	self:identify()
end

return ScrollOfPsionicBlast
