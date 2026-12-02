-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/BadgeBanner.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The constructor is private: show(image) makes one. highlightPositions is Java's
-- HashMap<Integer, Point>, filled in __clinit with the hardcoded case.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Image = J.Image
local BadgeBanner = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.BadgeBanner", Image)

local State = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.effects.BadgeBanner$State", {
	"FADE_IN",
	"STATIC",
	"FADE_OUT",
})
BadgeBanner.State = State

BadgeBanner.DEFAULT_SCALE = 3
BadgeBanner.SIZE = 16

local FADE_IN_TIME = f32(0.25)
local STATIC_TIME = 1
local FADE_OUT_TIME = f32(1.75)

local atlas: any = nil

BadgeBanner.showing = nil :: any

-- map to cache highlight positions so we don't have to keep looking at texture pixels
local highlightPositions: any = nil

function BadgeBanner.__clinit()
	BadgeBanner.showing = Class.make(J.ArrayList)
	highlightPositions = Class.make(J.HashMap)
	-- we also hardcode any special cases
	highlightPositions:put(J.Badges.Badge.MASTERY_COMBO.image, Class.make(J.Point, 3, 7))
end

function BadgeBanner:init(index: number)
	Image.init(self, J.Assets.Interfaces.BADGES)

	self.state = nil
	self.index = 0
	self.time = 0

	if atlas == nil then
		atlas = Class.make(J.TextureFilm, self._texture, BadgeBanner.SIZE, BadgeBanner.SIZE)
	end

	self:setup(index)
end

function BadgeBanner:setup(index: number)
	self.index = index

	self:frame(atlas:get(index))
	self.origin:set(self._width / 2, self._height / 2)

	self:alpha(0)
	self.scale:set(2 * BadgeBanner.DEFAULT_SCALE)

	self.state = State.FADE_IN
	self.time = FADE_IN_TIME

	J.Sample.INSTANCE:play(J.Assets.Sounds.BADGE)
end

function BadgeBanner:update()
	Image.update(self)

	local DEFAULT_SCALE = BadgeBanner.DEFAULT_SCALE
	self.time = f32(self.time - J.Game.elapsed)
	if self.time >= 0 then
		if self.state == State.FADE_IN then
			local p = f32(self.time / FADE_IN_TIME)
			self.scale:set((1 + p) * DEFAULT_SCALE)
			self:alpha(1 - p)
		elseif self.state == State.FADE_OUT then
			self:alpha(f32(self.time / FADE_OUT_TIME))
		end
	else
		if self.state == State.FADE_IN then
			self.time = STATIC_TIME
			self.state = State.STATIC
			self.scale:set(DEFAULT_SCALE)
			self:alpha(1)
			BadgeBanner.highlight(self, self.index)
		elseif self.state == State.STATIC then
			self.time = FADE_OUT_TIME
			self.state = State.FADE_OUT
		elseif self.state == State.FADE_OUT then
			self:killAndErase()
		end
	end
end

function BadgeBanner:kill()
	BadgeBanner.showing:remove(self)
	Image.kill(self)
end

function BadgeBanner:destroy()
	BadgeBanner.showing:remove(self)
	Image.destroy(self)
end

-- adds a shine to an appropriate pixel on a badge
function BadgeBanner.highlight(image: any, index: number)
	local p = Class.make(J.PointF)

	if highlightPositions:containsKey(index) then
		local hp = highlightPositions:get(index)
		p.x = hp.x * image.scale.x
		p.y = hp.y * image.scale.y
	else
		local tx = J.TextureCache.get(J.Assets.Interfaces.BADGES)

		local size = 16

		local cols = tx.width // size
		local row = index // cols
		local col = index % cols

		local x = 3
		local y = 4
		local bgColor = tx:getPixel(col * size + x, row * size + y)
		local curColor = 0
		x = 3
		while x <= 12 do
			curColor = tx:getPixel(col * size + x, row * size + y)
			if curColor ~= bgColor then
				break
			end
			x += 1
		end
		if curColor == bgColor then
			y += 1
			x = 3
			while x <= 12 do
				curColor = tx:getPixel(col * size + x, row * size + y)
				if curColor ~= bgColor then
					break
				end
				x += 1
			end
		end

		p.x = x * image.scale.x
		p.y = y * image.scale.y

		highlightPositions:put(index, Class.make(J.Point, x, y))
	end

	p:offset(-image.origin.x * (image.scale.x - 1), -image.origin.y * (image.scale.y - 1))
	p:offset(image:point())

	local Speck = J.Speck
	local star = Class.make(Speck)
	star:reset(0, p.x, p.y, Speck.DISCOVER)
	star._camera = image:camera()
	image.parent:add(star)
end

function BadgeBanner.show(image: number): any
	local banner = Class.make(BadgeBanner, image)
	BadgeBanner.showing:add(banner)
	return banner
end

function BadgeBanner.isShowingBadges(): boolean
	return not BadgeBanner.showing:isEmpty()
end

function BadgeBanner.image(index: number): any
	local image = Class.make(J.Image, J.Assets.Interfaces.BADGES)
	if atlas == nil then
		atlas = Class.make(J.TextureFilm, image._texture, 16, 16)
	end
	image:frame(atlas:get(index))
	return image
end

return BadgeBanner
