-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/LifeLinkSpell.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ClericSpell = J.ClericSpell
local LifeLinkSpell =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.LifeLinkSpell", ClericSpell)

local FlavourBuff = J.FlavourBuff
local LifeLinkSpellBuff = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.LifeLinkSpell$LifeLinkSpellBuff",
	FlavourBuff
)
LifeLinkSpell.LifeLinkSpellBuff = LifeLinkSpellBuff

LifeLinkSpell.INSTANCE = Class.make(LifeLinkSpell)

function LifeLinkSpell:icon(): number
	return J.HeroIcon.LIFE_LINK
end

function LifeLinkSpell:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local points = Dungeon.hero:pointsInTalent(J.Talent.LIFE_LINK)
	return Messages.get(self, "desc", 4 + 2 * points, 30 + 5 * points)
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

function LifeLinkSpell:canCast(hero: any): boolean
	return ClericSpell.canCast(self, hero)
		and hero:hasTalent(J.Talent.LIFE_LINK)
		and (J.PowerOfMany.getPoweredAlly() ~= nil or J.Stasis.getStasisAlly() ~= nil)
end

function LifeLinkSpell:chargeUse(_hero: any): number
	return 2
end

-- Math.round(6.67f + 3.33f*points)
local function linkDuration(): number
	return Jm.round(f32(f32(6.67) + f32(f32(3.33) * J.Dungeon.hero:pointsInTalent(J.Talent.LIFE_LINK))))
end

function LifeLinkSpell:onCast(tome: any, hero: any)
	local Buff = J.Buff
	local LifeLink = J.LifeLink
	local Stasis = J.Stasis
	local Sample = J.Sample

	local duration = linkDuration()

	local ally = J.PowerOfMany.getPoweredAlly()

	if ally ~= nil then
		hero.sprite:zap(ally.pos)
		hero.sprite.parent:add(Class.make(J.Beam.HealthRay, hero.sprite:center(), ally.sprite:center()))
		Sample.INSTANCE:play(J.Assets.Sounds.RAY)

		Buff.prolong(hero, LifeLink, duration).object = ally:id()
	else
		ally = Stasis.getStasisAlly()
		hero.sprite:operate(hero.pos)
		hero.sprite.parent:add(
			Class.make(J.Beam.HealthRay, J.DungeonTilemap.tileCenterToWorld(hero.pos), hero.sprite:center())
		)
		Sample.INSTANCE:play(J.Assets.Sounds.RAY)
	end

	Buff.prolong(ally, LifeLink, duration).object = hero:id()
	Buff.prolong(ally, LifeLinkSpellBuff, duration)

	if ally == Stasis.getStasisAlly() then
		ally:buff(LifeLink):clearTime()
		ally:buff(LifeLinkSpellBuff):clearTime()
	end

	hero:spendAndNext(J.Actor.TICK)

	self:onSpellCast(tome, hero)
end

-- ---------- LifeLinkSpellBuff ----------

function LifeLinkSpellBuff:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

function LifeLinkSpellBuff:icon(): number
	return J.BuffIndicator.HOLY_ARMOR
end

function LifeLinkSpellBuff:iconFadePercent(): number
	local duration = linkDuration()
	return math.max(0, f32(f32(duration - self:visualcooldown()) / duration))
end

return LifeLinkSpell
