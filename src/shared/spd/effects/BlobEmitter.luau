-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/BlobEmitter.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Made by a blob's use(), from the scene, so the level and the tilemap exist.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Emitter = J.Emitter
local BlobEmitter = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.BlobEmitter", Emitter)

function BlobEmitter:init(blob: any)
	Emitter.init(self)

	-- a field initialiser: Java runs it after super() and before the body, so a blob's use() can
	-- already set it (VaultFlameTraps narrows it)
	self.bound = Class.make(J.RectF, 0, 0, 1, 1)

	self.blob = blob
	blob:use(self)
end

function BlobEmitter:emit(index: number)
	local blob = self.blob
	if blob.volume <= 0 then
		return
	end

	if blob.area:isEmpty() then
		blob:setupArea()
	end

	local Random, level = J.Random, J.Dungeon.level
	local map = blob.cur
	local size = J.DungeonTilemap.SIZE
	local bound = self.bound

	local area = blob.area
	for i = area.left, area.right - 1 do
		for j = area.top, area.bottom - 1 do
			local cell = i + j * level:width()
			local visible = cell < level.heroFOV.length and level.heroFOV[cell]
			if blob.alwaysVisible and cell < level:length() then
				visible = visible or level.mapped[cell] or level.visited[cell]
			end
			if visible and map[cell] > 0 then
				local x = f32(f32(i + Random.Float(bound.left, bound.right)) * size)
				local y = f32(f32(j + Random.Float(bound.top, bound.bottom)) * size)
				self.factory:emit(self, index, x, y)
			end
		end
	end
end

return BlobEmitter
