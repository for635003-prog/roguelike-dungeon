-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/SnipersMark.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local FlavourBuff = J.FlavourBuff
local SnipersMark = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.SnipersMark", FlavourBuff)
Class.implements(SnipersMark, J.ActionIndicator.Action)

local OBJECT = "object"
local BONUS = "bonus"

SnipersMark.DURATION = 4

function SnipersMark:init()
	FlavourBuff.init(self)
	self.object = 0
	self.percentDmgBonus = 0
	self.type = J.Buff.buffType.POSITIVE
end

function SnipersMark:set(object: number, bonus: number)
	self.object = object
	self.percentDmgBonus = bonus
	local bow = J.Dungeon.hero.belongings:getItem(J.SpiritBow)
	if bow ~= nil then
		J.ActionIndicator.setAction(self)
	end
end

function SnipersMark:detach()
	FlavourBuff.detach(self)
	J.ActionIndicator.clearAction(self)
end

function SnipersMark:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(OBJECT, self.object)
	bundle:put(BONUS, f32(self.percentDmgBonus))
end

function SnipersMark:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.object = bundle:getInt(OBJECT)
	self.percentDmgBonus = bundle:getFloat(BONUS)
end

function SnipersMark:icon(): number
	return J.BuffIndicator.MARK
end

function SnipersMark:iconFadePercent(): number
	return math.max(0, f32(f32(SnipersMark.DURATION - self:visualcooldown()) / SnipersMark.DURATION))
end

function SnipersMark:actionName(): string?
	local bow = J.Dungeon.hero.belongings:getItem(J.SpiritBow)

	if bow == nil then
		return nil
	end

	local Augment = J.Weapon.Augment
	if bow.augment == Augment.SPEED then
		return J.Messages.get(self, "action_name_volley")
	elseif bow.augment == Augment.DAMAGE then
		return J.Messages.get(self, "action_name_sniper")
	else
		return J.Messages.get(self, "action_name_snapshot")
	end
end

function SnipersMark:actionIcon(): number
	return J.HeroIcon.SNIPERS_MARK
end

function SnipersMark:indicatorColor(): number
	return 0x444444
end

function SnipersMark:doAction()
	local hero = J.Dungeon.hero
	if hero == nil then
		return
	end

	local bow = hero.belongings:getItem(J.SpiritBow)
	if bow == nil then
		return
	end

	local arrow = bow:knockArrow()
	if arrow == nil then
		return
	end

	local ch = J.Actor.findById(self.object)
	if ch == nil then
		return
	end

	local cell = J.QuickSlotButton.autoAim(ch, arrow)
	if cell == -1 then
		return
	end

	bow.sniperSpecial = true
	bow.sniperSpecialBonusDamage = self.percentDmgBonus

	arrow:cast(hero, cell)
	self:detach()
end

return SnipersMark
