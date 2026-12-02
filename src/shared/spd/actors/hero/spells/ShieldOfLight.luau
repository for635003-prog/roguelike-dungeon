-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/ShieldOfLight.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local TargetedClericSpell = J.TargetedClericSpell
local ShieldOfLight =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.ShieldOfLight", TargetedClericSpell)

local FlavourBuff = J.FlavourBuff
local ShieldOfLightTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.ShieldOfLight$ShieldOfLightTracker",
	FlavourBuff
)
ShieldOfLight.ShieldOfLightTracker = ShieldOfLightTracker

ShieldOfLight.INSTANCE = Class.make(ShieldOfLight)

function ShieldOfLight:icon(): number
	return J.HeroIcon.SHIELD_OF_LIGHT
end

function ShieldOfLight:targetingFlags(): number
	return J.Ballistica.STOP_TARGET
end

function ShieldOfLight:canCast(hero: any): boolean
	return TargetedClericSpell.canCast(self, hero) and hero:hasTalent(J.Talent.SHIELD_OF_LIGHT)
end

function ShieldOfLight:onTargetSelected(tome: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local Dungeon = J.Dungeon
	local Buff = J.Buff
	local ch = J.Actor.findChar(target)
	if ch == nil or ch.alignment == J.Char.Alignment.ALLY or not Dungeon.level.heroFOV[target] then
		J.GLog.w(J.Messages.get(self, "no_target"))
		return
	end

	J.QuickSlotButton.target(ch)

	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
	hero.sprite:operate(hero.pos)

	--1 turn less as the casting is instant
	Buff.prolong(hero, ShieldOfLightTracker, 4).object = ch:id()

	if hero.subClass == J.HeroSubClass.PRIEST then
		Buff.affect(ch, J.GuidingLight.Illuminated)
	end

	hero:busy()
	hero.sprite:operate(hero.pos)
	local Speck = J.Speck
	hero.sprite:emitter():start(Speck.factory(Speck.LIGHT), 0.15, 6)

	local ally = J.PowerOfMany.getPoweredAlly()
	if ally ~= nil and ally:buff(J.LifeLinkSpell.LifeLinkSpellBuff) ~= nil then
		Buff.prolong(ally, ShieldOfLightTracker, 3).object = ch:id()
		ally.sprite:emitter():start(Speck.factory(Speck.LIGHT), 0.15, 6)
	end

	self:onSpellCast(tome, hero)
end

function ShieldOfLight:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local min = 1 + Dungeon.hero:pointsInTalent(J.Talent.SHIELD_OF_LIGHT)
	local max = 2 * min
	return Messages.get(self, "desc", min, max)
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

-- ---------- ShieldOfLightTracker ----------

local DURATION = 5

function ShieldOfLightTracker:init()
	FlavourBuff.init(self)
	self.object = 0
	self.type = J.Buff.buffType.POSITIVE
end

function ShieldOfLightTracker:icon(): number
	return J.BuffIndicator.LIGHT_SHIELD
end

function ShieldOfLightTracker:iconFadePercent(): number
	return math.max(0, f32(f32(DURATION - self:visualcooldown()) / DURATION))
end

local OBJECT = "object"

function ShieldOfLightTracker:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(OBJECT, self.object)
end

function ShieldOfLightTracker:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.object = bundle:getInt(OBJECT)
end

return ShieldOfLight
