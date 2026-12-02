-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/AuraOfProtection.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- AuraBuff's field `particles` is the sprite's emitter, the view.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ClericSpell = J.ClericSpell
local AuraOfProtection =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.AuraOfProtection", ClericSpell)

local FlavourBuff = J.FlavourBuff
local AuraBuff =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.AuraOfProtection$AuraBuff", FlavourBuff)
AuraOfProtection.AuraBuff = AuraBuff
AuraBuff.DURATION = 20

AuraOfProtection.INSTANCE = Class.make(AuraOfProtection)

function AuraOfProtection:icon(): number
	return J.HeroIcon.AURA_OF_PROTECTION
end

function AuraOfProtection:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local Talent = J.Talent
	local dmgReduction = 10 + 10 * Dungeon.hero:pointsInTalent(Talent.AURA_OF_PROTECTION)
	local glyphPow = 25 + 25 * Dungeon.hero:pointsInTalent(Talent.AURA_OF_PROTECTION)
	return Messages.get(self, "desc", dmgReduction, glyphPow)
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

function AuraOfProtection:chargeUse(_hero: any): number
	return 2
end

function AuraOfProtection:canCast(hero: any): boolean
	return ClericSpell.canCast(self, hero) and hero:hasTalent(J.Talent.AURA_OF_PROTECTION)
end

function AuraOfProtection:onCast(tome: any, hero: any)
	J.Buff.affect(hero, AuraBuff, AuraBuff.DURATION)

	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)

	hero:spend(1)
	hero:busy()
	hero.sprite:operate(hero.pos)

	self:onSpellCast(tome, hero)
end

-- ---------- AuraBuff ----------

function AuraBuff:init()
	FlavourBuff.init(self)
	self.particles = nil
	self.type = J.Buff.buffType.POSITIVE
end

function AuraBuff:icon(): number
	return J.BuffIndicator.PROT_AURA
end

function AuraBuff:fx(on: boolean)
	if on and (self.particles == nil or self.particles.parent == nil) then
		self.particles = self.target.sprite:emitter() --emitter is much bigger than char so it needs to manage itself
		self.particles:pos(self.target.sprite, -32, -32, 80, 80)
		self.particles.fillTarget = false
		local Speck = J.Speck
		self.particles:pour(Speck.factory(Speck.LIGHT), 0.02)
	elseif not on and self.particles ~= nil then
		self.particles.on = false
	end
end

function AuraBuff:iconFadePercent(): number
	return math.max(0, f32(f32(AuraBuff.DURATION - self:visualcooldown()) / AuraBuff.DURATION))
end

return AuraOfProtection
