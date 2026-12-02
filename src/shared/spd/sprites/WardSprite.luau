-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/WardSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Float.isNaN(baseY) is `baseY ~= baseY`. The anonymous AlphaTweener of die() is an AlphaTweener
-- with onComplete assigned on it, as MobSprite's fade.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local WardSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.WardSprite", MobSprite)

local Animation = J.MovieClip.Animation

function WardSprite:init()
	MobSprite.init(self)

	self.tierIdles = J.JArray.new(7)

	self.baseY = 0 / 0 -- Float.NaN

	self:texture(J.Assets.Sprites.WARDS)

	local texture = self._texture
	local tierIdles = self.tierIdles

	tierIdles[1] = Class.make(Animation, 1, true)
	tierIdles[1]:frames(texture:uvRect(0, 0, 9, 10))

	tierIdles[2] = Class.make(Animation, 1, true)
	tierIdles[2]:frames(texture:uvRect(10, 0, 21, 12))

	tierIdles[3] = Class.make(Animation, 1, true)
	tierIdles[3]:frames(texture:uvRect(22, 0, 37, 16))

	tierIdles[4] = Class.make(Animation, 1, true)
	tierIdles[4]:frames(texture:uvRect(38, 0, 44, 13))

	tierIdles[5] = Class.make(Animation, 1, true)
	tierIdles[5]:frames(texture:uvRect(45, 0, 51, 15))

	tierIdles[6] = Class.make(Animation, 1, true)
	tierIdles[6]:frames(texture:uvRect(52, 0, 60, 15))
end

-- zap(int pos); zap(pos, callback) is CharSprite's
function WardSprite:zap(pos: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, pos, ...)
		return
	end
	self:idle()
	self:flash()
	self:emitter():burst(J.MagicMissile.WardParticle.UP, 2)
	local Actor = J.Actor
	if Actor.findChar(pos) ~= nil then
		self.parent:add(Class.make(J.Beam.DeathRay, self:center(), Actor.findChar(pos).sprite:center()))
	else
		self.parent:add(Class.make(J.Beam.DeathRay, self:center(), J.CharSprite.raisedTileCenterToWorld(pos)))
	end
	J.Sample.INSTANCE:play(J.Assets.Sounds.RAY)
	self.ch:onZapComplete()
end

function WardSprite:turnTo(_from: number, _to: number)
	--do nothing
end

function WardSprite:die()
	MobSprite.die(self)
	--cancels die animation and fades out immediately
	self:play(self._idle, true)
	self:emitter():burst(J.MagicMissile.WardParticle.UP, 10)
	local fade = Class.make(J.AlphaTweener, self, 0, 2)
	fade.onComplete = function(t: any)
		self:killAndErase()
		-- `parent` is the tweener's own: an anonymous class finds its inherited field first
		t.parent:erase(t)
	end
	self.parent:add(fade)
end

function WardSprite:resetColor()
	MobSprite.resetColor(self)
	local ch = self.ch
	if Class.isA(ch, J.WandOfWarding.Ward) then
		local ward = ch
		if ward.tier <= 3 then
			self:brightness(math.max(f32(0.2), f32(1 - f32(ward.totalZaps / (2 * ward.tier - 1)))))
		end
	end
end

function WardSprite:linkVisuals(ch: any)
	if Class.isA(ch, J.WandOfWarding.Ward) then
		self:updateTier(ch.tier)
	else
		self:updateTier(5) --defaults to 5
	end
end

function WardSprite:updateTier(tier: number)
	self._idle = self.tierIdles[tier]
	self.run = self._idle:clone()
	self._attack = self._idle:clone()
	self._die = self._idle:clone()

	--always render first
	if self.parent ~= nil then
		self.parent:sendToBack(self)
	end

	self:resetColor()
	if self.ch ~= nil then
		self:place(self.ch.pos)
	end
	self:idle()

	if tier <= 3 then
		self.shadowWidth = 1
		self.shadowHeight = 1
		self.perspectiveRaise = f32(f32(16 - self:height()) / 32) --center of the cell
	else
		self.shadowWidth = f32(1.2)
		self.shadowHeight = f32(0.25)
		self.perspectiveRaise = f32(6 / 16) --6 pixels
	end
end

function WardSprite:place(cell: number)
	MobSprite.place(self, cell)
	self.baseY = self.y
end

function WardSprite:update()
	MobSprite.update(self)
	--if tier is greater than 3
	if self.perspectiveRaise >= f32(6 / 16) and not self.paused then
		if self.baseY ~= self.baseY then
			self.baseY = self.y
		end
		local s = f32(math.sin(J.Game.timeTotal))
		self.y = f32(self.baseY + s)
		self.shadowOffset = f32(f32(0.25) - f32(f32(0.8) * s))
	end
end

function WardSprite:blood(): number
	return 0xFFCC33FF
end

return WardSprite
