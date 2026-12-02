-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/ArmorAbility.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- An abstract class: activate(armor, hero, target) and talents() are given by each ability. The
-- `target` of activate is a Java Integer, so it may be nil. The anonymous CellSelector.Listener of
-- use() is an instance of CellSelector.Listener with onSelect and prompt on it.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.ArmorAbility")
Class.implements(ArmorAbility, J.Bundlable)

function ArmorAbility:init()
	self.baseChargeUse = 35
end

function ArmorAbility:use(armor: any, hero: any)
	if self:targetingPrompt() == nil then
		self:activate(armor, hero, hero.pos)
	else
		local listener = Class.make(J.CellSelector.Listener)
		listener.onSelect = function(_: any, cell: number?)
			self:activate(armor, hero, cell)
		end
		listener.prompt = function(_: any): string?
			return self:targetingPrompt()
		end
		J.GameScene.selectCell(listener)
	end
end

--leave null for no targeting
function ArmorAbility:targetingPrompt(): string?
	return nil
end

function ArmorAbility:useTargeting(): boolean
	return self:targetingPrompt() ~= nil
end

function ArmorAbility:targetedPos(user: any, dst: number): number
	local Ballistica = J.Ballistica
	return Class.make(Ballistica, user.pos, dst, Ballistica.PROJECTILE).collisionPos
end

function ArmorAbility:chargeUse(hero: any): number
	local chargeUse = self.baseChargeUse
	local Talent = J.Talent
	if hero:hasTalent(Talent.HEROIC_ENERGY) then
		--reduced charge use by 12%/23%/32%/40%
		local points = hero:pointsInTalent(Talent.HEROIC_ENERGY)
		if points == 2 then
			chargeUse = f32(chargeUse * f32(0.77))
		elseif points == 3 then
			chargeUse = f32(chargeUse * f32(0.68))
		elseif points == 4 then
			chargeUse = f32(chargeUse * f32(0.6))
		else -- case 1: default:
			chargeUse = f32(chargeUse * f32(0.88))
		end
	end
	return chargeUse
end

function ArmorAbility:activate(_armor: any, _hero: any, _target: number?)
	error("ArmorAbility.activate is abstract", 2)
end

function ArmorAbility:name(): string
	return J.Messages.get(self, "name")
end

function ArmorAbility:shortDesc(): string
	return J.Messages.get(self, "short_desc")
end

function ArmorAbility:desc(): string
	local Messages = J.Messages
	return Messages.get(self, "desc") .. "\n\n" .. Messages.get(self, "cost", Jm.toInt(self.baseChargeUse))
end

function ArmorAbility:icon(): number
	return J.HeroIcon.NONE
end

function ArmorAbility:talents(): any
	error("ArmorAbility.talents is abstract", 2)
end

function ArmorAbility:storeInBundle(_bundle: any) end

function ArmorAbility:restoreFromBundle(_bundle: any) end

return ArmorAbility
