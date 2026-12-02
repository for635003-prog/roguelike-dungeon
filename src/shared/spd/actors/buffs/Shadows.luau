-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Shadows.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The instance prolong() shares its name with Buff's static prolong(target, class, duration), which
-- Shadows inherits: one function, the static one when it is given a class (docs/PORTING.md section
-- 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Buff = J.Buff
local Invisibility = J.Invisibility
local Shadows = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Shadows", Invisibility)

local LEFT = "left"

function Shadows:init()
	Invisibility.init(self)
	self.left = 0

	self.announced = false
	self.type = Buff.buffType.POSITIVE
end

function Shadows:storeInBundle(bundle: any)
	Invisibility.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
end

function Shadows:restoreFromBundle(bundle: any)
	Invisibility.restoreFromBundle(self, bundle)
	self.left = bundle:getFloat(LEFT)
end

function Shadows:attachTo(target: any): boolean
	local Dungeon = J.Dungeon
	if Dungeon.level ~= nil then
		for _, m in Dungeon.level.mobs do
			if Dungeon.level:adjacent(m.pos, target.pos) and m.alignment ~= target.alignment then
				return false
			end
		end
	end
	if Invisibility.attachTo(self, target) then
		if Dungeon.level ~= nil then
			J.Sample.INSTANCE:play(J.Assets.Sounds.MELD)
			Dungeon.observe()
		end
		return true
	else
		return false
	end
end

function Shadows:detach()
	Invisibility.detach(self)
	J.Dungeon.observe()
end

function Shadows:act(): boolean
	local Dungeon = J.Dungeon
	if self.target:isAlive() then
		self:spend(J.Actor.TICK)

		self.left = f32(self.left - 1)
		if self.left <= 0 then
			self:detach()
			return true
		end

		for _, m in Dungeon.level.mobs do
			if Dungeon.level:adjacent(m.pos, self.target.pos) and m.alignment ~= self.target.alignment then
				self:detach()
				return true
			end
		end
	else
		self:detach()
	end

	return true
end

-- prolong() on a Shadows buff; Shadows.prolong(target, buffClass, duration) is Buff's static one
function Shadows.prolong(self: any, buffClass: any?, duration: number?): any
	if buffClass ~= nil then
		return Buff.prolong(self, buffClass, duration :: number)
	end
	self.left = 2
	return nil
end

function Shadows:icon(): number
	return J.BuffIndicator.SHADOWS
end

function Shadows:iconFadePercent(): number
	return 0
end

function Shadows:desc(): string
	return J.Messages.get(self, "desc")
end

return Shadows
