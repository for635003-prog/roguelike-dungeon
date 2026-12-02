-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/HoldFast.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Buff = J.Buff
local HoldFast = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.HoldFast", Buff)

function HoldFast:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self.pos = -1
end

function HoldFast:act(): boolean
	if self.pos ~= self.target.pos then
		self:detach()
	else
		self:spend(J.Actor.TICK)
	end
	return true
end

function HoldFast:armorBonus(): number
	local target = self.target
	if self.pos == target.pos and Class.isA(target, J.Hero) then
		local max = 0
		if target.heroClass == J.HeroClass.WARRIOR then
			max = 6
		else
			local armor = target.belongings:armor()
			if armor ~= nil then
				max = armor.tier + armor:buffedLvl()
			end
		end
		local points = target:pointsInTalent(J.Talent.HOLD_FAST)
		local block = J.Random.NormalIntRange(points, 2 * points)
		return math.min(block, max)
	else
		self:detach()
		return 0
	end
end

function HoldFast.buffDecayFactor(target: any): number
	local buff = target:buff(HoldFast)
	if buff ~= nil and target.pos == buff.pos and Class.isA(target, J.Hero) then
		local points = target:pointsInTalent(J.Talent.HOLD_FAST)
		if points == 1 then
			return 0.5
		elseif points == 2 then
			return 0.25
		elseif points == 3 then
			return 0
		end
	elseif buff ~= nil then
		buff:detach()
	end
	return 1
end

function HoldFast:icon(): number
	return J.BuffIndicator.ARMOR
end

function HoldFast:tintIcon(icon: any)
	icon:hardlight(1.9, 2.4, 3.25)
end

function HoldFast:desc(): string
	local points = J.Dungeon.hero:pointsInTalent(J.Talent.HOLD_FAST)
	return J.Messages.get(self, "desc", points, 2 * points, 25 + 25 * points)
end

local POS = "pos"

function HoldFast:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(POS, self.pos)
end

function HoldFast:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.pos = bundle:getInt(POS)
end

return HoldFast
