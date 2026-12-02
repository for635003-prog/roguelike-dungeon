-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/CheckedCell.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's private field `alpha` shares its name with Visual's alpha(), so it is `_alpha`. Made by
-- the scene (GameScene.checkCell...), so the level and the tilemap exist.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Image = J.Image
local CheckedCell = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.CheckedCell", Image)

function CheckedCell:init()
	Image.init(self, J.TextureCache.createSolid(0xFF55AAFF))
	self._alpha = 0
	self.delay = 0
end

function CheckedCell:reset(pos: number, visSource: number)
	self:revive()

	self.origin:set(f32(0.5))

	local DungeonTilemap = J.DungeonTilemap
	self:point(DungeonTilemap.tileToWorld(pos):offset(DungeonTilemap.SIZE / 2, DungeonTilemap.SIZE / 2))

	self._alpha = f32(0.8)
	self.scale:set(f32(DungeonTilemap.SIZE * self._alpha))

	self.delay = f32(J.Dungeon.level:trueDistance(pos, visSource) - 1)
	-- delay steadily accelerates as distance increases
	if self.delay > 0 then
		self.delay = f32(f32(self.delay ^ f32(0.67)) / 10)
		self:alpha(0)
	end
end

function CheckedCell:update()
	local elapsed = J.Game.elapsed
	self.delay = f32(self.delay - elapsed)
	if self.delay > 0 then
		self:alpha(0)
		return
	end
	self._alpha = f32(self._alpha - elapsed)
	if self._alpha > 0 then
		self:alpha(self._alpha)
		self.scale:set(f32(J.DungeonTilemap.SIZE * self._alpha))
	else
		self:kill()
	end
end

return CheckedCell
