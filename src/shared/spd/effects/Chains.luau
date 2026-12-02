-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Chains.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- new Chains(int from, int to, ...) and new Chains(PointF from, PointF to, ...) are one init; a
-- cell is placed by DungeonTilemap (the tiles package).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Group = J.Group
local Chains = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Chains", Group)

local A = 180 / math.pi

function Chains:init(from: any, to: any, effectType: any, callback: (() -> ())?)
	Group.init(self)

	if type(from) == "number" then
		local DungeonTilemap = J.DungeonTilemap
		from = DungeonTilemap.tileCenterToWorld(from)
		to = DungeonTilemap.tileCenterToWorld(to)
	end

	self.spent = 0
	self.rotation = 0

	self.callback = callback

	self.from = from
	self.to = to

	local dx = f32(to.x - from.x)
	local dy = f32(to.y - from.y)
	self.distance = f32(math.sqrt(dx * dx + dy * dy))

	-- base of 200ms, plus 50ms per tile travelled
	self.duration = f32(f32(self.distance / 320) + f32(0.2))

	self.rotation = f32(f32(math.atan2(dy, dx) * A) + 90)

	self.numChains = J.Jm.round(f32(self.distance / 6)) + 1

	local Image, Effects = J.Image, J.Effects
	self.chains = J.JArray.new(self.numChains)
	for i = 0, self.chains.length - 1 do
		local c = Class.make(Image, Effects.get(effectType))
		self.chains[i] = c
		c.angle = self.rotation
		c.origin:set(c:width() / 2, c:height())
		self:add(c)
	end
end

function Chains:update()
	self.spent = f32(self.spent + J.Game.elapsed)
	if self.spent > self.duration then
		self:killAndErase()
		if self.callback ~= nil then
			self.callback()
		end
	else
		local from, to = self.from, self.to
		local dx = f32(to.x - from.x)
		local dy = f32(to.y - from.y)
		local n = self.chains.length
		local progress = f32(self.spent / self.duration)
		for i = 0, n - 1 do
			self.chains[i]:center(
				Class.make(
					J.PointF,
					f32(from.x + f32(f32(dx * f32(i / n)) * progress)),
					f32(from.y + f32(f32(dy * f32(i / n)) * progress))
				)
			)
		end
	end
end

return Chains
