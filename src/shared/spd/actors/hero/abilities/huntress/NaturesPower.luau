-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/huntress/NaturesPower.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested buff keeps the original's lower-case name: `NaturesPower.naturesPowerTracker`.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local NaturesPower =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.huntress.NaturesPower", ArmorAbility)

local FlavourBuff = J.FlavourBuff
local naturesPowerTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.huntress.NaturesPower$naturesPowerTracker",
	FlavourBuff
)
NaturesPower.naturesPowerTracker = naturesPowerTracker

function NaturesPower:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 35
end

function NaturesPower:activate(armor: any, hero: any, _target: number?)
	J.Buff.prolong(hero, naturesPowerTracker, naturesPowerTracker.DURATION)
	hero:buff(naturesPowerTracker).extensionsLeft = 2
	hero.sprite:operate(hero.pos)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)
	hero.sprite:emitter():burst(J.LeafParticle.GENERAL, 10)

	armor.charge = f32(armor.charge - self:chargeUse(hero))
	armor:updateQuickslot()
	J.Invisibility.dispel()
	hero:spendAndNext(J.Actor.TICK)
end

function NaturesPower:icon(): number
	return J.HeroIcon.NATURES_POWER
end

function NaturesPower:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.GROWING_POWER, Talent.NATURES_WRATH, Talent.WILD_MOMENTUM, Talent.HEROIC_ENERGY)
end

-- ---------- naturesPowerTracker ----------

naturesPowerTracker.DURATION = 8

function naturesPowerTracker:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE

	self.extensionsLeft = 2
end

function naturesPowerTracker:extend(turns: number)
	if self.extensionsLeft > 0 and turns > 0 then
		self:spend(turns)
		self.extensionsLeft -= 1
	end
end

function naturesPowerTracker:icon(): number
	return J.BuffIndicator.NATURE_POWER
end

function naturesPowerTracker:iconFadePercent(): number
	return math.max(0, f32(f32(naturesPowerTracker.DURATION - self:visualcooldown()) / naturesPowerTracker.DURATION))
end

return NaturesPower
