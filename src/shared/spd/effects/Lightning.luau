-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Lightning.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- new Lightning(from, to, callback), with from and to each a cell or a PointF, and new
-- Lightning(List<Arc> arcs, callback) are one init: a list first is the arcs. Arc's four
-- constructors are one init the same way. A cell is placed by DungeonTilemap (the tiles package).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Group = J.Group
local Lightning = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Lightning", Group)

local DURATION = f32(0.3)

local A = 180 / math.pi

local function isPoint(v: any): boolean
	return type(v) == "number" or Class.isA(v, J.PointF)
end

function Lightning:init(a: any, b: any, c: any?)
	Group.init(self)

	local arcs, callback
	if isPoint(a) then
		arcs = J.ArrayList.of(Class.make(Lightning.Arc, a, b))
		callback = c
	else
		arcs = a
		callback = b
	end

	self.arcs = arcs
	for _, arc in self.arcs do
		self:add(arc)
	end

	self.callback = callback
	self.life = DURATION
end

function Lightning:update()
	self.life = f32(self.life - J.Game.elapsed)
	if self.life < 0 then
		self:killAndErase()
		if self.callback ~= nil then
			self.callback()
		end
	else
		local alpha = f32(self.life / DURATION)
		for _, arc in self.arcs do
			arc:alpha(alpha)
		end

		Group.update(self)
	end
end

function Lightning:draw()
	local Blending = J.Blending
	Blending.setLightMode()
	Group.draw(self)
	Blending.setNormalMode()
end

-- ---------- Lightning.Arc ----------

-- A lightning object is meant to be loaded up with arcs.
-- these act as a means of easily expressing lighting between two points.
local Arc = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Lightning$Arc", Group)
Lightning.Arc = Arc

local function world(p: any): any
	if type(p) == "number" then
		return J.DungeonTilemap.tileCenterToWorld(p)
	end
	return p
end

function Arc:init(from: any, to: any)
	Group.init(self)

	-- starting and ending x/y values
	self.start = world(from)
	self["end"] = world(to)

	local Image, Effects = J.Image, J.Effects

	local arc1 = Class.make(Image, Effects.get(Effects.Type.LIGHTNING))
	self.arc1 = arc1
	arc1.x = f32(self.start.x - arc1.origin.x)
	arc1.y = f32(self.start.y - arc1.origin.y)
	arc1.origin:set(0, arc1:height() / 2)
	self:add(arc1)

	local arc2 = Class.make(Image, Effects.get(Effects.Type.LIGHTNING))
	self.arc2 = arc2
	arc2.origin:set(0, arc2:height() / 2)
	self:add(arc2)

	self:update()
end

-- alpha(float): both images' alpha multiplier
function Arc:alpha(alpha: number)
	self.arc1.am = alpha
	self.arc2.am = alpha
end

function Arc:update()
	local Random = J.Random
	local start, finish = self.start, self["end"]
	local arc1, arc2 = self.arc1, self.arc2

	local x2 = f32(f32(f32(start.x + finish.x) / 2) + Random.Float(-4, 4))
	local y2 = f32(f32(f32(start.y + finish.y) / 2) + Random.Float(-4, 4))

	local dx = f32(x2 - start.x)
	local dy = f32(y2 - start.y)
	arc1.angle = f32(math.atan2(dy, dx) * A)
	arc1.scale.x = f32(f32(math.sqrt(dx * dx + dy * dy)) / arc1._width)

	dx = f32(finish.x - x2)
	dy = f32(finish.y - y2)
	arc2.angle = f32(math.atan2(dy, dx) * A)
	arc2.scale.x = f32(f32(math.sqrt(dx * dx + dy * dy)) / arc2._width)
	arc2.x = f32(x2 - arc2.origin.x)
	arc2.y = f32(y2 - arc2.origin.x)
end

return Lightning
