-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/DivineSense.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ClericSpell = J.ClericSpell
local DivineSense = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.DivineSense", ClericSpell)

local FlavourBuff = J.FlavourBuff
local DivineSenseTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.DivineSense$DivineSenseTracker", FlavourBuff)
DivineSense.DivineSenseTracker = DivineSenseTracker
DivineSenseTracker.DURATION = 50

DivineSense.INSTANCE = Class.make(DivineSense)

function DivineSense:icon(): number
	return J.HeroIcon.DIVINE_SENSE
end

function DivineSense:chargeUse(_hero: any): number
	return 2
end

function DivineSense:canCast(hero: any): boolean
	return ClericSpell.canCast(self, hero) and hero:hasTalent(J.Talent.DIVINE_SENSE)
end

function DivineSense:onCast(tome: any, hero: any)
	local Buff = J.Buff
	local SpellSprite = J.SpellSprite
	Buff.prolong(hero, DivineSenseTracker, DivineSenseTracker.DURATION)
	J.Dungeon.observe()

	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)

	SpellSprite.show(hero, SpellSprite.VISION)
	hero.sprite:operate(hero.pos)
	hero:next()

	local ally = J.PowerOfMany.getPoweredAlly()
	if ally ~= nil and ally:buff(J.LifeLinkSpell.LifeLinkSpellBuff) ~= nil then
		Buff.prolong(ally, DivineSenseTracker, DivineSenseTracker.DURATION)
		SpellSprite.show(ally, SpellSprite.VISION)
	end

	self:onSpellCast(tome, hero)
end

function DivineSense:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	return Messages.get(self, "desc", 4 + 4 * Dungeon.hero:pointsInTalent(J.Talent.DIVINE_SENSE))
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

-- ---------- DivineSenseTracker ----------

function DivineSenseTracker:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

function DivineSenseTracker:icon(): number
	return J.BuffIndicator.HOLY_SIGHT
end

function DivineSenseTracker:iconFadePercent(): number
	return math.max(0, f32(f32(DivineSenseTracker.DURATION - self:visualcooldown()) / DivineSenseTracker.DURATION))
end

function DivineSenseTracker:detach()
	FlavourBuff.detach(self)
	J.Dungeon.observe()
	J.GameScene.updateFog()
end

return DivineSense
