-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/FungalCoreSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local FungalCoreSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.FungalCoreSprite", MobSprite)

local Animation = J.MovieClip.Animation

function FungalCoreSprite:init()
	MobSprite.init(self)

	self.wasVisible = false

	self:texture(J.Assets.Sprites.FUNGAL_CORE)

	local frames = Class.make(J.TextureFilm, self._texture, 27, 27)

	self._idle = Class.make(Animation, 0, true)
	self._idle:frames(frames, 0)

	self.run = Class.make(Animation, 0, true)
	self.run:frames(frames, 0)

	self._attack = Class.make(Animation, 24, false)
	self._attack:frames(frames, 0)

	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 0)

	self:play(self._idle)
end

function FungalCoreSprite:blood(): number
	return 0xFF88CC44
end

function FungalCoreSprite:update()
	MobSprite.update(self)

	local ch = self.ch
	if self.curAnim ~= self._die and ch ~= nil and self.visible ~= self.wasVisible then
		local Dungeon = J.Dungeon
		local skipCells = J.DungeonWallsTilemap.skipCells
		if self.visible then
			skipCells:add(ch.pos - 2 * Dungeon.level:width())
			skipCells:add(ch.pos - Dungeon.level:width())
		else
			skipCells:remove(ch.pos - 2 * Dungeon.level:width())
			skipCells:remove(ch.pos - Dungeon.level:width())
		end
		local GameScene = J.GameScene
		GameScene.updateMap(ch.pos - 2 * Dungeon.level:width())
		GameScene.updateMap(ch.pos - Dungeon.level:width())
		self.wasVisible = self.visible
	end
end

function FungalCoreSprite:die()
	MobSprite.die(self)
	local ch = self.ch
	if ch ~= nil and self.visible then
		local Dungeon = J.Dungeon
		local skipCells = J.DungeonWallsTilemap.skipCells
		skipCells:remove(ch.pos - 2 * Dungeon.level:width())
		skipCells:remove(ch.pos - Dungeon.level:width())
		local GameScene = J.GameScene
		GameScene.updateMap(ch.pos - 2 * Dungeon.level:width())
		GameScene.updateMap(ch.pos - Dungeon.level:width())
	end
end

function FungalCoreSprite:turnTo(_from: number, _to: number)
	--do nothing
end

return FungalCoreSprite
