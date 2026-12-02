-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Splash.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The four at(...) overloads are one at(): a number first is a cell; then (p, color, n), (p, dir,
-- cone, color, n) and (p, dir, cone, color, n, interval) by their count.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Splash = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Splash")

-- each color has its own factory, let's multiple splash effects occur at once
local FACTORIES: any = nil

local Factory = J.Emitter.Factory
local SplashFactory = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Splash$SplashFactory", Factory)
Splash.SplashFactory = SplashFactory

function SplashFactory:init()
	self.color = 0
	self.dir = 0
	self.cone = 0
end

function SplashFactory:emit(emitter: any, _index: number, x: number, y: number)
	local Random = J.Random
	local p = emitter:recycle(J.PixelParticle.Shrinking)

	p:reset(x, y, self.color, 4, Random.Float(f32(0.5), 1))
	p.speed:polar(
		Random.Float(f32(self.dir - f32(self.cone / 2)), f32(self.dir + f32(self.cone / 2))),
		Random.Float(40, 80)
	)
	p.acc:set(0, 100)
end

local function factoryFor(color: number): any
	if FACTORIES == nil then
		FACTORIES = Class.make(J.HashMap)
	end
	if not FACTORIES:containsKey(color) then
		FACTORIES:put(color, Class.make(SplashFactory))
	end
	return FACTORIES:get(color)
end

local function start(emitter: any, color: number, dir: number, cone: number, n: number, interval: number?)
	local fact = factoryFor(color)
	fact.color = color
	fact.dir = f32(dir)
	fact.cone = f32(cone)
	if interval == nil then
		emitter:burst(fact, n)
	else
		emitter:start(fact, interval, n)
	end
end

function Splash.at(p: any, a: number, b: number, c: number?, d: number?, e: number?)
	if type(p) == "number" then
		Splash.at(J.DungeonTilemap.tileCenterToWorld(p), a, b)
		return
	end
	local n = if c == nil then b else d :: number
	if n <= 0 then
		return
	end

	local emitter = J.GameScene.emitter()
	if emitter == nil then
		return
	end
	emitter:pos(p)

	if c == nil then
		start(emitter, a, f32(-J.PointF.PI / 2), J.PointF.PI, n)
	else
		start(emitter, c, a, b, n, e)
	end
end

function Splash.around(v: any, color: number, n: number)
	if n <= 0 then
		return
	end

	local emitter = J.GameScene.emitter()
	if emitter == nil then
		return
	end
	emitter:pos(v)

	start(emitter, color, f32(-J.PointF.PI / 2), J.PointF.PI, n)
end

return Splash
