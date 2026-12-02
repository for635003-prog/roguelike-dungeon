-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/MissileSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The five reset overloads are one, told apart by whether `from` and `to` are cells, Visuals or
-- PointFs. ANGULAR_SPEEDS, a HashMap keyed by class, is the list of its entries in put order
-- (`angularSpeeds()`, made on first use, as it names item classes of other packages): Java walks it
-- in identity-hash order, but no key is a subclass of another, so the first match is the only one.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ItemSprite = J.ItemSprite
local MissileSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.MissileSprite", ItemSprite)
Class.implements(MissileSprite, J.Tweener.Listener)

local SPEED = 240

local function raisedTileCenterToWorld(cell: number): any
	return J.CharSprite.raisedTileCenterToWorld(cell)
end

-- the PointF a reset starts or ends at: a cell's raised tile centre (the original asks
-- Dungeon.level.solid[cell] and takes it either way), a Visual's centre, or the point itself
local function pointOf(x: any): any
	if type(x) == "number" then
		-- selene: allow(if_same_then_else)
		if J.Dungeon.level.solid[x] then
			return raisedTileCenterToWorld(x)
		end
		return raisedTileCenterToWorld(x)
	elseif Class.isA(x, J.Visual) then
		return x:center()
	end
	return x
end

function MissileSprite:init()
	ItemSprite.init(self)
	self.callback = nil
end

-- reset(int|Visual|PointF from, int|Visual|PointF to, Item item, Callback listener)
function MissileSprite:reset(from: any, to: any, item: any, listener: any?)
	if type(from) == "number" or type(to) == "number" or Class.isA(from, J.Visual) or Class.isA(to, J.Visual) then
		self:reset(pointOf(from), pointOf(to), item, listener)
		return
	end
	self:revive()

	if item == nil then
		self:view(0, nil)
	else
		self:view(item)
	end

	self:setup(from, to, item, listener)
end

local DEFAULT_ANGULAR_SPEED = 720

local ANGULAR_SPEEDS: { { any } }? = nil
local function angularSpeeds(): { { any } }
	if ANGULAR_SPEEDS == nil then
		ANGULAR_SPEEDS = {
			{ J.Dart, 0 },
			{ J.ThrowingKnife, 0 },
			{ J.ThrowingSpike, 0 },
			{ J.FishingSpear, 0 },
			{ J.ThrowingSpear, 0 },
			{ J.Kunai, 0 },
			{ J.Javelin, 0 },
			{ J.Trident, 0 },
			{ J.SpiritBow.SpiritArrow, 0 },
			{ J.ScorpioSprite.ScorpioShot, 0 },
			{ J.HolyLance.HolyLanceVFX, 0 },
			--720 is default

			{ J.GnollGeomancer.Boulder, 90 },

			{ J.HeavyBoomerang, 1440 },
			{ J.Bolas, 1440 },

			{ J.Shuriken, 2160 },
			{ J.TenguSprite.TenguShuriken, 2160 },
		}
	end
	return ANGULAR_SPEEDS :: { { any } }
end

--TODO it might be nice to have a source and destination angle, to improve thrown weapon visuals
function MissileSprite:setup(from: any, to: any, item: any, listener: any?)
	self:originToCenter()

	--adjust points so they work with the center of the missile sprite, not the corner
	from.x = f32(from.x - f32(self:width() / 2))
	to.x = f32(to.x - f32(self:width() / 2))
	from.y = f32(from.y - f32(self:height() / 2))
	to.y = f32(to.y - f32(self:height() / 2))

	self.callback = listener

	self:point(from)

	local PointF = J.PointF
	local d = PointF.diff(to, from)
	self.speed:set(d):normalize():scale(SPEED)

	self.angularSpeed = DEFAULT_ANGULAR_SPEED
	local itemClass = Class.of(item)
	for _, entry in angularSpeeds() do
		if Class.extends(itemClass, entry[1]) then
			self.angularSpeed = entry[2]
			break
		end
	end

	self.angle = f32(135 - f32(math.atan2(d.x, d.y) / 3.1415926 * 180))

	if d.x >= 0 then
		self.flipHorizontal = false
		self:updateFrame()
	else
		self.angularSpeed = -self.angularSpeed
		self.angle = f32(self.angle + 90)
		self.flipHorizontal = true
		self:updateFrame()
	end

	if Class.isA(item, J.GnollGeomancer.Boulder) then
		self.angle = 0
		self.flipHorizontal = false
		self:updateFrame()
	end

	local speed = SPEED
	local belongings = if J.Dungeon.hero ~= nil then J.Dungeon.hero.belongings else nil
	local Crossbow = J.Crossbow
	if
		Class.isA(item, J.Dart)
		and (Class.isA(belongings:weapon(), Crossbow) or Class.isA(belongings:secondWep(), Crossbow))
	then
		speed = f32(speed * 3)
	elseif
		Class.isA(item, J.SpiritBow.SpiritArrow)
		or Class.isA(item, J.ScorpioSprite.ScorpioShot)
		or Class.isA(item, J.TenguSprite.TenguShuriken)
	then
		speed = f32(speed * f32(1.5))
	end

	local tweener = Class.make(J.PosTweener, self, to, f32(d:length() / speed))
	tweener.listener = self
	self.parent:add(tweener)
end

function MissileSprite:onComplete(_tweener: any)
	self:kill()
	if self.callback ~= nil then
		self.callback()
	end
end

return MissileSprite
