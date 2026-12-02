-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/TargetedCell.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's private field `alpha` shares its name with Visual's alpha(), so it is `_alpha`. reset()
-- is called by the scene (Icons and the tilemap exist then). `cells` is made in __clinit.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Image = J.Image
local TargetedCell = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.TargetedCell", Image)
Class.implements(TargetedCell, J.Bundlable)

TargetedCell.cells = nil :: any

function TargetedCell.__clinit()
	TargetedCell.cells = Class.make(J.SparseArray)
end

function TargetedCell:init()
	Image.init(self)
	self.pos = 0
	self.time = 0
	self._alpha = 0
end

function TargetedCell:reset(pos: number, time: number)
	local Icons = J.Icons
	self:copy(Icons.get(Icons.TARGET))
	self.origin:set(self._width / 2)
	self._camera = nil

	self.pos = pos
	self:point(J.DungeonTilemap.tileToWorld(pos))

	self:hardlight(0xFF0000)

	self._alpha = 1
	self.time = f32(time)
	self:alpha(1)
	self.scale:set(1)

	TargetedCell.cells:put(pos, self)
end

function TargetedCell:update()
	self._alpha = f32(self._alpha - J.Game.elapsed)
	if self.time >= J.Actor.now() then
		self._alpha = math.max(self._alpha, f32(0.6))
	end
	if self._alpha > 0 then
		self:alpha(self._alpha)
		self.scale:set(f32(self._alpha ^ f32(0.33)))
	else
		self.time = 0
		TargetedCell.cells:remove(self.pos)
		self:killAndErase()
	end
end

function TargetedCell.fixTime(min: number)
	for _, c in TargetedCell.cells:valueList() do
		c.time = f32(c.time - min)
	end
end

local POS = "pos"
local TIME = "time"

function TargetedCell:storeInBundle(bundle: any)
	bundle:put(POS, self.pos)
	bundle:put(TIME, self.time)
end

function TargetedCell:restoreFromBundle(bundle: any)
	self.pos = bundle:getInt(POS)
	self.time = bundle:getInt(TIME)
end

return TargetedCell
