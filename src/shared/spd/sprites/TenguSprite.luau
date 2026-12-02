-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/TenguSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local TenguSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.TenguSprite", MobSprite)

local Animation = J.MovieClip.Animation

function TenguSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.TENGU)

	local frames = Class.make(J.TextureFilm, self._texture, 14, 16)

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, 0, 0, 0, 1)

	self.run = Class.make(Animation, 15, false)
	self.run:frames(frames, 2, 3, 4, 5, 0)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, 6, 7, 7, 0)

	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 8, false)
	self._die:frames(frames, 8, 9, 10, 10, 10, 10, 10, 10)

	self:play(self.run)
	self.isMoving = true
end

-- play(Animation anim); play(anim, force) is MovieClip's
function TenguSprite:play(anim: any, ...: any)
	if select("#", ...) > 0 then
		MobSprite.play(self, anim, ...)
		return
	end
	if self.isMoving and anim ~= self.run then
		-- synchronized: notifyAll() is isMoving going false (CharSprite.wait)
		self.isMoving = false
	end
	MobSprite.play(self, anim)
end

function TenguSprite:move(from: number, to: number)
	self:place(to)

	self:play(self.run)
	self:turnTo(from, to)

	self.isMoving = true

	if J.Dungeon.level.water[to] then
		J.GameScene.ripple(to)
	end
end

function TenguSprite:update()
	if self.paused and not self.curAnim.looped then
		self:updateAnimation()
	end
	MobSprite.update(self)
end

-- attack(int cell); attack(cell, callback) is CharSprite's
function TenguSprite:attack(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.attack(self, cell, ...)
		return
	end
	if not J.Dungeon.level:adjacent(cell, self.ch.pos) then
		self.parent:recycle(J.MissileSprite):reset(self, cell, Class.make(TenguSprite.TenguShuriken), function()
			self.ch:onAttackComplete()
		end)

		self:zap(self.ch.pos)
	else
		MobSprite.attack(self, cell)
	end
end

function TenguSprite:onComplete(anim: any)
	if anim == self.run then
		-- synchronized: notifyAll() is isMoving going false (CharSprite.wait)
		self.isMoving = false
		self:idle()
	else
		MobSprite.onComplete(self, anim)
	end
end

-- ---------- TenguSprite.TenguShuriken ----------

local Item = J.Item
local TenguShuriken = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.TenguSprite$TenguShuriken", Item)
TenguSprite.TenguShuriken = TenguShuriken

function TenguShuriken:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.SHURIKEN
end

return TenguSprite
