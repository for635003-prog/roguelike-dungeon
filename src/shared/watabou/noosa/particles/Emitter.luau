-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/particles/Emitter.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Times and positions are Java floats (f32), and every Random draw is the original's, in its order:
-- start draws its delay even for a burst (Random.Float(0)), and each emit draws x before y.
-- `x`, `y`, `width` and `height` are plain fields (Emitter has no width() method). A Factory is a
-- class (Emitter.Factory); an anonymous one is an instance with emit (and lightMode) set on it
-- (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Group = J.Group
local Emitter = Class.new("com.watabou.noosa.particles.Emitter", Group)

Emitter.freezeEmitters = false

function Emitter:init()
	Group.init(self)

	self.lightMode = false

	self.x = 0
	self.y = 0
	self.width = 0
	self.height = 0

	self.target = nil
	self.fillTarget = true

	self.interval = 0
	self.quantity = 0

	self.on = false

	self.started = false
	self.autoKill = true

	self.count = 0
	self.time = 0

	self.factory = nil
end

-- pos(x, y), pos(PointF p), pos(x, y, width, height), pos(Visual target) and
-- pos(Visual target, x, y, width, height)
function Emitter:pos(a: any, b: number?, c: number?, d: number?, e: number?)
	if type(a) == "table" then
		if Class.isA(a, J.Visual) then
			if b ~= nil then
				self:pos(b, c :: number, d :: number, e :: number)
			end
			self.target = a
			return
		end
		-- a PointF
		self:pos(a.x, a.y, 0, 0)
		return
	end
	self.x = f32(a)
	self.y = f32(b :: number)
	self.width = f32(c or 0)
	self.height = f32(d or 0)

	self.target = nil
end

function Emitter:burst(factory: any, quantity: number)
	self:start(factory, 0, quantity)
end

function Emitter:pour(factory: any, interval: number)
	self:start(factory, interval, 0)
end

function Emitter:start(factory: any, interval: number, quantity: number)
	-- by default the delay is random, up to the interval
	self:startDelayed(factory, interval, quantity, J.Random.Float(f32(interval)))
end

function Emitter:startDelayed(factory: any, interval: number, quantity: number, delay: number)
	self.factory = factory
	self.lightMode = factory:lightMode()

	self.interval = f32(interval)
	self.quantity = quantity

	self.count = 0
	self.time = f32(self.interval - f32(delay))

	self.on = true
	self.started = true
end

function Emitter:isFrozen(): boolean
	return J.Game.timeTotal > 1 and Emitter.freezeEmitters
end

function Emitter:update()
	if self:isFrozen() then
		return
	end

	if self.on then
		self.time = f32(self.time + f32(J.Game.elapsed))
		while self.time > self.interval do
			self.time = f32(self.time - self.interval)
			local index = self.count
			self.count += 1
			self:emit(index)
			if self.quantity > 0 and self.count >= self.quantity then
				self.on = false
				break
			end
		end
	elseif self.started and self.autoKill and self:countLiving() == 0 then
		self:kill()
	end

	Group.update(self)
end

function Emitter:revive()
	-- ensure certain emitter variables default to true
	self.started = false
	self.visible = true
	self.fillTarget = true
	self.autoKill = true
	Group.revive(self)
end

function Emitter:emit(index: number)
	local Random = J.Random
	local target = self.target
	if target == nil then
		local x = f32(self.x + Random.Float(self.width))
		local y = f32(self.y + Random.Float(self.height))
		self.factory:emit(self, index, x, y)
	else
		if self.fillTarget then
			local x = f32(f32(target.x) + Random.Float(f32(target:width())))
			local y = f32(f32(target.y) + Random.Float(f32(target:height())))
			self.factory:emit(self, index, x, y)
		else
			local x = f32(f32(target.x + self.x) + Random.Float(self.width))
			local y = f32(f32(target.y + self.y) + Random.Float(self.height))
			self.factory:emit(self, index, x, y)
		end
	end
end

function Emitter:draw()
	local Blending = J.Blending
	if self.lightMode then
		Blending.setLightMode()
		Group.draw(self)
		Blending.setNormalMode()
	else
		Group.draw(self)
	end
end

-- ---------- Emitter.Factory ----------

local Factory = Class.new("com.watabou.noosa.particles.Emitter$Factory")
Emitter.Factory = Factory

-- abstract
function Factory:emit(_emitter: any, _index: number, _x: number, _y: number)
	error("Emitter.Factory.emit is abstract", 2)
end

function Factory:lightMode(): boolean
	return false
end

return Emitter
