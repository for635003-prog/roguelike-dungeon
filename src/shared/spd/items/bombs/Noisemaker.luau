-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bombs/Noisemaker.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Bomb = J.Bomb
local Noisemaker = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.Noisemaker", Bomb)

function Noisemaker:init()
	Bomb.init(self)
	self._image = J.ItemSpriteSheet.NOISEMAKER or 0
end

function Noisemaker:explosionRange(): number
	return 2
end

function Noisemaker:createFuse(): any
	return Class.make(Noisemaker.NoisemakerFuse)
end

-- doPickUp(hero) picks up at the hero's cell
function Noisemaker:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end
	--cannot pickup after first trigger
	if Class.isA(self.fuse, Noisemaker.NoisemakerFuse) and self.fuse.triggered then
		return false
	end
	return Bomb.doPickUp(self, hero, pos)
end

--does not instantly explode
local Fuse = Bomb.Fuse
local NoisemakerFuse = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.Noisemaker$NoisemakerFuse", Fuse)
Noisemaker.NoisemakerFuse = NoisemakerFuse

function NoisemakerFuse:init()
	Fuse.init(self)
	self.triggered = false

	self.left = 0
end

function NoisemakerFuse:act(): boolean
	if not self.triggered then
		--acts like a normal fuse until first trigger
		return Fuse.act(self)
	else
		local Dungeon = J.Dungeon
		local Actor = J.Actor
		for _, heap in Dungeon.level.heaps:valueList() do
			if heap.items:contains(self.bomb) then
				--active noisemakers cannot be snuffed out, blow it up!
				if self.bomb.fuse ~= self then
					self:trigger(heap)

				--check if there is a nearby char, blow up if there is
				elseif Actor.findChar(heap.pos) ~= nil then
					heap.items:remove(self.bomb)
					if heap.items:isEmpty() then
						heap:destroy()
					end

					self:trigger(heap)

				--otherwise tick down our counter to alert
				else
					self:spend(Actor.TICK)
					self.left -= 1

					if self.left <= 0 then
						local Speck = J.Speck
						J.CellEmitter.center(heap.pos):start(Speck.factory(Speck.SCREAM), J.Jm.f32(0.3), 3)
						J.Sample.INSTANCE:play(J.Assets.Sounds.ALERT)

						for _, mob in Dungeon.level.mobs:toArray() do
							mob:beckon(heap.pos)
						end
						self.left = 6
					end
				end

				return true
			end
		end

		--can't find our bomb, something must have removed it, do nothing.
		self.bomb.fuse = nil
		Actor.remove(self)
		return true
	end
end

--first trigger sets the alarm mechanism, second explodes
function NoisemakerFuse:trigger(heap: any)
	if not self.triggered then
		self.triggered = true
	else
		Fuse.trigger(self, heap)
	end
end

function NoisemakerFuse:freeze(): boolean
	if not self.triggered then
		return Fuse.freeze(self)
	else
		--noisemakers cannot have their fuse snuffed once triggered
		return false
	end
end

local LEFT = "left"
local TRIGGERED = "triggered"

function NoisemakerFuse:storeInBundle(bundle: any)
	Fuse.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
	bundle:put(TRIGGERED, self.triggered)
end

function NoisemakerFuse:restoreFromBundle(bundle: any)
	Fuse.restoreFromBundle(self, bundle)
	self.left = bundle:getInt(LEFT)
	self.triggered = bundle:getBoolean(TRIGGERED)
end

function Noisemaker:value(): number
	--prices of ingredients
	return self._quantity * (20 + 40)
end

return Noisemaker
