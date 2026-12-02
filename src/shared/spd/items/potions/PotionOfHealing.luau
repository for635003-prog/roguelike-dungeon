-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/PotionOfHealing.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Potion = J.Potion
local PotionOfHealing = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfHealing", Potion)

function PotionOfHealing:init()
	Potion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_HEALING

	self.bones = true
end

function PotionOfHealing:apply(hero: any)
	self:identify()
	PotionOfHealing.cure(hero)
	PotionOfHealing.heal(hero)
end

function PotionOfHealing.heal(ch: any)
	local Dungeon = J.Dungeon
	if ch == Dungeon.hero and Dungeon.isChallenged(J.Challenges.NO_HEALING) then
		PotionOfHealing.pharmacophobiaProc(Dungeon.hero)
	else
		--starts out healing 30 hp, equalizes with hero health total at level 11
		local Healing = J.Healing
		local healing = J.Buff.affect(ch, Healing)
		healing:setHeal(Jm.toInt(f32(f32(f32(0.8) * ch.HT) + 14)), f32(0.25), 0, true)
		if ch == Dungeon.hero then
			J.GLog.p(J.Messages.get(PotionOfHealing, "heal"))
		end
	end
end

function PotionOfHealing.pharmacophobiaProc(hero: any)
	-- harms the hero for ~40% of their max HP in poison
	local Poison = J.Poison
	J.Buff.affect(hero, Poison):set(4 + hero.lvl // 2)
end

function PotionOfHealing.cure(ch: any)
	local Buff = J.Buff
	Buff.detach(ch, J.Poison)
	Buff.detach(ch, J.Cripple)
	Buff.detach(ch, J.Weakness)
	Buff.detach(ch, J.Vulnerable)
	Buff.detach(ch, J.Bleeding)
	Buff.detach(ch, J.Blindness)
	Buff.detach(ch, J.Drowsy)
	Buff.detach(ch, J.Slow)
	Buff.detach(ch, J.Vertigo)
end

function PotionOfHealing:value(): number
	return if self:isKnown() then 30 * self._quantity else Potion.value(self)
end

return PotionOfHealing
