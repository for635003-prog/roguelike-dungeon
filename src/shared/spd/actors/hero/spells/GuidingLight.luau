-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/GuidingLight.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local TargetedClericSpell = J.TargetedClericSpell
local GuidingLight =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.GuidingLight", TargetedClericSpell)

local FlavourBuff = J.FlavourBuff
local Buff = J.Buff

local GuidingLightPriestCooldown = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.GuidingLight$GuidingLightPriestCooldown",
	FlavourBuff
)
GuidingLight.GuidingLightPriestCooldown = GuidingLightPriestCooldown

local Illuminated =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.GuidingLight$Illuminated", Buff)
GuidingLight.Illuminated = Illuminated

local WasIlluminatedTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.GuidingLight$WasIlluminatedTracker", Buff)
GuidingLight.WasIlluminatedTracker = WasIlluminatedTracker

GuidingLight.INSTANCE = Class.make(GuidingLight)

function GuidingLight:icon(): number
	return J.HeroIcon.GUIDING_LIGHT
end

function GuidingLight:onTargetSelected(tome: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local Actor = J.Actor
	local aim = Class.make(J.Ballistica, hero.pos, target, self:targetingFlags())

	if Actor.findChar(aim.collisionPos) == hero then
		J.GLog.i(J.Messages.get(J.Wand, "self_target"))
		return
	end

	if Actor.findChar(aim.collisionPos) ~= nil then
		J.QuickSlotButton.target(Actor.findChar(aim.collisionPos))
	else
		J.QuickSlotButton.target(Actor.findChar(target))
	end

	hero:busy()
	local Sample = J.Sample
	Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
	hero.sprite:zap(target)
	local MagicMissile = J.MagicMissile
	MagicMissile.boltFromChar(hero.sprite.parent, MagicMissile.LIGHT_MISSILE, hero.sprite, aim.collisionPos, function()
		local ch = Actor.findChar(aim.collisionPos)
		if ch ~= nil then
			ch:damage(J.Hero.heroDamageIntRange(2, 8), self)
			Sample.INSTANCE:play(J.Assets.Sounds.HIT_MAGIC, 1, J.Random.Float(f32(0.87), f32(1.15)))
			ch.sprite:burst(0xFFFFFF44, 3)
			if ch:isAlive() then
				Buff.affect(ch, Illuminated)
				Buff.affect(ch, WasIlluminatedTracker)
			end
		else
			J.Dungeon.level:pressCell(aim.collisionPos)
		end

		hero:spend(1)
		hero:next()

		self:onSpellCast(tome, hero)
		if hero.subClass == J.HeroSubClass.PRIEST and hero:buff(GuidingLightPriestCooldown) == nil then
			Buff.prolong(hero, GuidingLightPriestCooldown, 50)
			J.ActionIndicator.refresh()
		end
	end)
end

function GuidingLight:chargeUse(hero: any): number
	if hero.subClass == J.HeroSubClass.PRIEST and hero:buff(GuidingLightPriestCooldown) == nil then
		return 0
	else
		return 1
	end
end

function GuidingLight:desc(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	local desc = Messages.get(self, "desc")
	if Dungeon.hero.subClass == J.HeroSubClass.PRIEST then
		desc ..= "\n\n" .. Messages.get(self, "desc_priest")
	end
	return desc .. "\n\n" .. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

-- ---------- GuidingLightPriestCooldown ----------

function GuidingLightPriestCooldown:icon(): number
	return J.BuffIndicator.ILLUMINATED
end

function GuidingLightPriestCooldown:tintIcon(icon: any)
	icon:brightness(0.5)
end

function GuidingLightPriestCooldown:iconFadePercent(): number
	return math.max(0, f32(self:visualcooldown() / 50))
end

function GuidingLightPriestCooldown:detach()
	FlavourBuff.detach(self)
	J.ActionIndicator.refresh()
end

-- ---------- Illuminated ----------

function Illuminated:init()
	Buff.init(self)
	self.type = Buff.buffType.NEGATIVE
end

function Illuminated:icon(): number
	return J.BuffIndicator.ILLUMINATED
end

function Illuminated:fx(on: boolean)
	local State = J.CharSprite.State
	if on then
		self.target.sprite:add(State.ILLUMINATED)
	else
		self.target.sprite:remove(State.ILLUMINATED)
	end
end

function Illuminated:desc(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	local desc = Buff.desc(self)

	if Dungeon.hero.subClass == J.HeroSubClass.PRIEST then
		desc ..= "\n\n" .. Messages.get(self, "desc_priest")
	elseif Dungeon.hero.heroClass ~= J.HeroClass.CLERIC then
		desc ..= "\n\n" .. Messages.get(self, "desc_generic")
	end

	return desc
end

return GuidingLight
