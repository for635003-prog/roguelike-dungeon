-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/ToxicImbue.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Until all three are ported no gas is seeded (docs/PORTING.md section 9); the rest of act() runs
-- as the original's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Buff = J.Buff
local ToxicImbue = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.ToxicImbue", Buff)

ToxicImbue.DURATION = 50

local LEFT = "left"

-- GameScene.add(Blob.seed(cell, amount, ToxicGas.class))
local function seedToxicGas(cell: number, amount: number)
	J.GameScene.add(J.Blob.seed(cell, amount, J.ToxicGas))
end

function ToxicImbue:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE
	self.announced = true

	self.left = 0

	self._immunities:add(J.ToxicGas)
	self._immunities:add(J.Poison)
end

function ToxicImbue:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
end

function ToxicImbue:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.left = bundle:getFloat(LEFT)
end

function ToxicImbue:set(duration: number)
	self.left = duration
end

function ToxicImbue:extend(duration: number)
	self.left = f32(self.left + duration)
end

function ToxicImbue:act(): boolean
	if self.left > 0 then
		-- spreads 54 units of gas total
		local centerVolume = 6
		local solid = J.Dungeon.level.solid
		for _, i in J.PathFinder.NEIGHBOURS8 do
			if not solid[self.target.pos + i] then
				seedToxicGas(self.target.pos + i, 6)
			else
				centerVolume += 6
			end
		end
		seedToxicGas(self.target.pos, centerVolume)
	end

	self:spend(J.Actor.TICK)
	self.left = f32(self.left - J.Actor.TICK)
	if self.left <= -5 then
		self:detach()
	end

	return true
end

function ToxicImbue:icon(): number
	local BuffIndicator = J.BuffIndicator
	return if self.left > 0 then BuffIndicator.IMBUE else BuffIndicator.NONE
end

function ToxicImbue:tintIcon(icon: any)
	icon:hardlight(1, 1.5, 0)
end

function ToxicImbue:iconFadePercent(): number
	return math.max(0, f32(f32(ToxicImbue.DURATION - self.left) / ToxicImbue.DURATION))
end

function ToxicImbue:iconTextDisplay(): string
	return tostring(Jm.toInt(self.left))
end

function ToxicImbue:desc(): string
	return J.Messages.get(self, "desc", self:dispTurns(self.left))
end

function ToxicImbue:attachTo(target: any): boolean
	if Buff.attachTo(self, target) then
		Buff.detach(target, J.Poison)
		return true
	else
		return false
	end
end

return ToxicImbue
