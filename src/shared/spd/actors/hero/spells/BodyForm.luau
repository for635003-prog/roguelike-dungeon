-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/BodyForm.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ClericSpell = J.ClericSpell
local BodyForm = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.BodyForm", ClericSpell)

local FlavourBuff = J.FlavourBuff
local BodyFormBuff =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.BodyForm$BodyFormBuff", FlavourBuff)
BodyForm.BodyFormBuff = BodyFormBuff

BodyForm.INSTANCE = Class.make(BodyForm)

function BodyForm:icon(): number
	return J.HeroIcon.BODY_FORM
end

function BodyForm:desc(): string
	local Messages = J.Messages
	return Messages.get(self, "desc", BodyForm.duration())
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(J.Dungeon.hero)))
end

function BodyForm:chargeUse(_hero: any): number
	return 2
end

function BodyForm:canCast(hero: any): boolean
	return ClericSpell.canCast(self, hero) and hero:hasTalent(J.Talent.BODY_FORM)
end

function BodyForm:onCast(tome: any, _hero: any)
	J.GameScene.show(Class.make(J.Trinity.WndItemtypeSelect, tome, self))
end

function BodyForm.duration(): number
	return Jm.round(f32(f32(13.33) + f32(f32(6.67) * J.Dungeon.hero:pointsInTalent(J.Talent.BODY_FORM))))
end

-- ---------- BodyFormBuff ----------

function BodyFormBuff:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
	self.effect = nil
end

function BodyFormBuff:icon(): number
	return J.BuffIndicator.TRINITY_FORM
end

function BodyFormBuff:tintIcon(icon: any)
	icon:hardlight(1, 0, 0)
end

function BodyFormBuff:iconFadePercent(): number
	return math.max(0, f32(f32(BodyForm.duration() - self:visualcooldown()) / BodyForm.duration()))
end

function BodyFormBuff:setEffect(effect: any)
	self.effect = effect
end

function BodyFormBuff:enchant(): any
	if Class.isA(self.effect, J.Weapon.Enchantment) then
		return self.effect
	end
	return nil
end

function BodyFormBuff:glyph(): any
	if Class.isA(self.effect, J.Armor.Glyph) then
		return self.effect
	end
	return nil
end

function BodyFormBuff:desc(): string
	local Messages = J.Messages
	if self:enchant() ~= nil then
		return Messages.get(self, "desc", Messages.titleCase(self:enchant():name()), self:dispTurns())
	elseif self:glyph() ~= nil then
		return Messages.get(self, "desc", Messages.titleCase(self:glyph():name()), self:dispTurns())
	end
	return FlavourBuff.desc(self)
end

local EFFECT = "effect"

function BodyFormBuff:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(EFFECT, self.effect)
end

function BodyFormBuff:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.effect = bundle:get(EFFECT)
end

return BodyForm
