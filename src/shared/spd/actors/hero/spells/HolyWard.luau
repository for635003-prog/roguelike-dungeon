-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/HolyWard.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ClericSpell = J.ClericSpell
local HolyWard = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.HolyWard", ClericSpell)

local FlavourBuff = J.FlavourBuff
local HolyArmBuff =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.HolyWard$HolyArmBuff", FlavourBuff)
HolyWard.HolyArmBuff = HolyArmBuff

HolyWard.INSTANCE = Class.make(HolyWard)

function HolyWard:icon(): number
	return J.HeroIcon.HOLY_WARD
end

function HolyWard:onCast(tome: any, hero: any)
	J.Buff.affect(hero, HolyArmBuff, 50)
	J.Item.updateQuickslot()

	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
	hero.sprite:operate(hero.pos)
	if hero.belongings:armor() ~= nil then
		J.Enchanting.show(hero, hero.belongings:armor())
	end

	self:onSpellCast(tome, hero)
end

function HolyWard:desc(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	local desc = Messages.get(self, "desc")
	if Dungeon.hero.subClass == J.HeroSubClass.PALADIN then
		desc ..= "\n\n" .. Messages.get(self, "desc_paladin")
	end
	return desc .. "\n\n" .. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

-- ---------- HolyArmBuff ----------

HolyArmBuff.DURATION = 50

function HolyArmBuff:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

function HolyArmBuff:icon(): number
	return J.BuffIndicator.HOLY_ARMOR
end

function HolyArmBuff:iconFadePercent(): number
	return math.max(0, f32(f32(HolyArmBuff.DURATION - self:visualcooldown()) / HolyArmBuff.DURATION))
end

function HolyArmBuff:desc(): string
	local Messages = J.Messages
	if J.Dungeon.hero.subClass == J.HeroSubClass.PALADIN then
		return Messages.get(self, "desc_paladin", self:dispTurns())
	else
		return Messages.get(self, "desc", self:dispTurns())
	end
end

function HolyArmBuff:detach()
	FlavourBuff.detach(self)
	J.Item.updateQuickslot()
end

function HolyArmBuff:extend(extension: number)
	if f32(self:cooldown() + extension) <= 2 * HolyArmBuff.DURATION then
		self:spend(extension)
	else
		self:postpone(2 * HolyArmBuff.DURATION)
	end
end

return HolyWard
