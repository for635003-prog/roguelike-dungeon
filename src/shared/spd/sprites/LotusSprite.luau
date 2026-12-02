-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/LotusSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local LotusSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.LotusSprite", MobSprite)

local Animation = J.MovieClip.Animation

function LotusSprite:init()
	MobSprite.init(self)

	self.grassVfx = nil

	self.perspectiveRaise = 0

	self:texture(J.Assets.Sprites.LOTUS)

	local frames = Class.make(J.TextureFilm, self._texture, 19, 16)

	self._idle = Class.make(Animation, 1, true)
	self._idle:frames(frames, 0)

	self.run = Class.make(Animation, 1, true)
	self.run:frames(frames, 0)

	self._attack = Class.make(Animation, 1, false)
	self._attack:frames(frames, 0)

	self._die = Class.make(Animation, 1, false)
	self._die:frames(frames, 0)

	self:play(self._idle)
end

function LotusSprite:link(ch: any)
	MobSprite.link(self, ch)

	self.renderShadow = false

	if self.grassVfx == nil and Class.isA(ch, J.WandOfRegrowth.Lotus) then
		local l = ch
		self.grassVfx = Class.make(J.ArrayList)
		local Dungeon = J.Dungeon
		for i = 0, Dungeon.level:length() - 1 do
			if not Dungeon.level.solid[i] and l:inRange(i) then
				local e = J.CellEmitter.get(i)
				e:pour(J.LeafParticle.LEVEL_SPECIFIC, f32(0.5))
				self.grassVfx:add(e)
			end
		end
	end
end

function LotusSprite:place(cell: number)
	if self.parent ~= nil then
		self.parent:sendToBack(self)
	end
	MobSprite.place(self, cell)
end

function LotusSprite:turnTo(_from: number, _to: number)
	--do nothing
end

function LotusSprite:update()
	self.visible = true
	MobSprite.update(self)
end

function LotusSprite:die()
	MobSprite.die(self)

	if self.grassVfx ~= nil then
		for _, e in self.grassVfx do
			e.on = false
		end
		self.grassVfx = nil
	end
end

function LotusSprite:kill()
	MobSprite.kill(self)

	if self.grassVfx ~= nil then
		for _, e in self.grassVfx do
			e.on = false
		end
		self.grassVfx = nil
	end
end

return LotusSprite
