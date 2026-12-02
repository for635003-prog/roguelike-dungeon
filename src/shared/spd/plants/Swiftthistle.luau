-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/plants/Swiftthistle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- TimeBubble's reset() and reset(int turns) are one method: no argument is 6 turns, as the
-- original's reset() passes.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Plant = J.Plant
local Swiftthistle = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Swiftthistle", Plant)

local Seed = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Swiftthistle$Seed", Plant.Seed)
Swiftthistle.Seed = Seed

local Buff = J.Buff
local TimeBubble = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Swiftthistle$TimeBubble", Buff)
Swiftthistle.TimeBubble = TimeBubble

function Swiftthistle:init()
	Plant.init(self)
	self.image = 2
	self.seedClass = Seed
end

function Swiftthistle:activate(ch: any)
	if ch ~= nil then
		Buff.affect(ch, TimeBubble):reset()
		if Class.isA(ch, J.Hero) and ch.subClass == J.HeroSubClass.WARDEN then
			Buff.affect(ch, J.Haste, 1)
		end
	end
end

function Seed:init()
	Plant.Seed.init(self)
	self._image = J.ItemSpriteSheet.SEED_SWIFTTHISTLE or 0

	self.plantClass = Swiftthistle
end

-- ---------------- TimeBubble ----------------

--FIXME lots of copypasta from time freeze here

function TimeBubble:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE
	self.announced = true

	self.left = 0
	self.presses = Class.make(J.ArrayList)
end

function TimeBubble:icon(): number
	return J.BuffIndicator.TIME
end

function TimeBubble:tintIcon(icon: any)
	icon:hardlight(1, 1, 0)
end

function TimeBubble:iconFadePercent(): number
	return math.max(0, f32(f32(6 - self.left) / 6))
end

function TimeBubble:iconTextDisplay(): string
	return string.format("%d", Jm.toInt(f32(self.left + f32(0.001))))
end

-- reset() and reset(int turns)
function TimeBubble:reset(turns: number?)
	if turns == nil then
		self:reset(6)
		return
	end
	self.left = turns + 1 --add 1 as we're spending it on our action
end

function TimeBubble:desc(): string
	return J.Messages.get(self, "desc", self:dispTurns(math.max(0, self.left)))
end

function TimeBubble:processTime(time: number)
	self.left = f32(self.left - time)

	--use 1/1,000 to account for rounding errors
	if self.left < f32(-0.001) then
		self:detach()
	end
end

function TimeBubble:setDelayedPress(cell: number)
	if not self.presses:contains(cell) then
		self.presses:add(cell)
	end
end

function TimeBubble:triggerPresses()
	local toTrigger = self.presses
	self.presses = Class.make(J.ArrayList)
	local Actor = J.Actor
	local a = Class.make(Actor)
	a._actPriority = Actor.VFX_PRIO
	a.act = function(this: any): boolean
		local level = J.Dungeon.level
		for _, cell in toTrigger do
			local p = level.plants:get(cell)
			if p ~= nil then
				p:trigger()
			end
			local t = level.traps:get(cell)
			if t ~= nil then
				t:trigger()
			end
		end
		Actor.remove(this)
		return true
	end
	Actor.add(a)
end

function TimeBubble:disarmPresses()
	local level = J.Dungeon.level
	local Rotberry = J.Rotberry
	for _, cell in self.presses do
		local p = level.plants:get(cell)
		if p ~= nil and not Class.isA(p, Rotberry) then
			level:uproot(cell)
		end
		local t = level.traps:get(cell)
		if t ~= nil and t.disarmedByActivation then
			t:disarm()
		end
	end

	self.presses = Class.make(J.ArrayList)
end

-- detach(); Buff.detach(target, cl) through this class is the static one
function TimeBubble:detach(cl: any?)
	if cl ~= nil then
		Buff.detach(self, cl)
		return
	end
	Buff.detach(self)
	self:triggerPresses()
	self.target:next()
end

function TimeBubble:fx(on: boolean)
	if not Class.isA(self.target, J.Hero) then
		return
	end
	J.Emitter.freezeEmitters = on
	local State = J.CharSprite.State
	local level = J.Dungeon.level
	if on then
		for _, mob in level.mobs:toArray() do
			if mob.sprite ~= nil then
				mob.sprite:add(State.PARALYSED)
			end
		end
	else
		for _, mob in level.mobs:toArray() do
			if mob.paralysed <= 0 then
				mob.sprite:remove(State.PARALYSED)
			end
		end
	end
end

local PRESSES = "presses"
local LEFT = "left"

function TimeBubble:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)

	local values = J.JArray.new(self.presses:size(), 0)
	for i = 0, values.length - 1 do
		values[i] = self.presses:get(i)
	end
	bundle:put(PRESSES, values)

	bundle:put(LEFT, self.left)
end

function TimeBubble:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)

	local values = bundle:getIntArray(PRESSES)
	for _, value in values do
		self.presses:add(value)
	end

	self.left = bundle:getFloat(LEFT)
end

return Swiftthistle
