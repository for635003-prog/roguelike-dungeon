-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/HolyWeapon.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ClericSpell = J.ClericSpell
local HolyWeapon = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.HolyWeapon", ClericSpell)

local FlavourBuff = J.FlavourBuff
local HolyWepBuff =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.HolyWeapon$HolyWepBuff", FlavourBuff)
HolyWeapon.HolyWepBuff = HolyWepBuff

HolyWeapon.INSTANCE = Class.make(HolyWeapon)

function HolyWeapon:icon(): number
	return J.HeroIcon.HOLY_WEAPON
end

function HolyWeapon:chargeUse(_hero: any): number
	return 2
end

function HolyWeapon:onCast(tome: any, hero: any)
	J.Buff.affect(hero, HolyWepBuff, 50)
	J.Item.updateQuickslot()

	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
	hero.sprite:operate(hero.pos)
	if hero.belongings:weapon() ~= nil then
		J.Enchanting.show(hero, hero.belongings:weapon())
	end

	self:onSpellCast(tome, hero)
end

function HolyWeapon:desc(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	local desc = Messages.get(self, "desc")
	if Dungeon.hero.subClass == J.HeroSubClass.PALADIN then
		desc ..= "\n\n" .. Messages.get(self, "desc_paladin")
	end
	return desc .. "\n\n" .. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

-- ---------- HolyWepBuff ----------

HolyWepBuff.DURATION = 50

function HolyWepBuff:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

function HolyWepBuff:icon(): number
	return J.BuffIndicator.HOLY_WEAPON
end

function HolyWepBuff:iconFadePercent(): number
	return math.max(0, f32(f32(HolyWepBuff.DURATION - self:visualcooldown()) / HolyWepBuff.DURATION))
end

function HolyWepBuff:desc(): string
	local Messages = J.Messages
	if J.Dungeon.hero.subClass == J.HeroSubClass.PALADIN then
		return Messages.get(self, "desc_paladin", self:dispTurns())
	else
		return Messages.get(self, "desc", self:dispTurns())
	end
end

function HolyWepBuff:detach()
	FlavourBuff.detach(self)
	J.Item.updateQuickslot()
end

function HolyWepBuff:extend(extension: number)
	if f32(self:cooldown() + extension) <= 2 * HolyWepBuff.DURATION then
		self:spend(extension)
	else
		self:postpone(2 * HolyWepBuff.DURATION)
	end
end

return HolyWeapon
