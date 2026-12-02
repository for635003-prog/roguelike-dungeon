-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/SpellSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- show(ch, index) and show(ch, index, r, g, b) are one show. `all` is Java's HashMap<Char,
-- SpellSprite>, keyed by the char itself.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Image = J.Image
local SpellSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.SpellSprite", Image)

SpellSprite.FOOD = 0
SpellSprite.MAP = 1
SpellSprite.CHARGE = 2
SpellSprite.BERSERK = 3
SpellSprite.ANKH = 4
SpellSprite.HASTE = 5
SpellSprite.VISION = 6
SpellSprite.PURITY = 7

local SIZE = 16

local Phase = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.effects.SpellSprite$Phase", {
	"FADE_IN",
	"STATIC",
	"FADE_OUT",
})
SpellSprite.Phase = Phase

local FADE_IN_TIME = f32(0.2)
local STATIC_TIME = f32(0.8)
local FADE_OUT_TIME = f32(0.4)

local film: any = nil

local all: { [any]: any } = {}

function SpellSprite:init()
	Image.init(self, J.Assets.Effects.SPELL_ICONS)

	self.target = nil
	self.phase = nil
	self.duration = 0
	self.passed = 0

	if film == nil then
		film = Class.make(J.TextureFilm, self._texture, SIZE)
	end
end

function SpellSprite:reset(index: number)
	self:frame(film:get(index))
	self.origin:set(self._width / 2, self._height / 2)

	self.phase = Phase.FADE_IN

	self.duration = FADE_IN_TIME
	self.passed = 0
end

function SpellSprite:update()
	Image.update(self)

	local target = self.target
	if target ~= nil and target.sprite ~= nil then
		self.x = target.sprite:center().x - SIZE / 2
		self.y = target.sprite.y - SIZE
	end

	if self.phase == nil or target == nil then
		return
	end

	local phase = self.phase
	if phase == Phase.FADE_IN then
		self:alpha(f32(self.passed / self.duration))
		self.scale:set(f32(self.passed / self.duration))
	elseif phase == Phase.FADE_OUT then
		self:alpha(1 - f32(self.passed / self.duration))
	end

	self.passed = f32(self.passed + J.Game.elapsed)
	if self.passed > self.duration then
		if phase == Phase.FADE_IN then
			self.phase = Phase.STATIC
			self.duration = STATIC_TIME
		elseif phase == Phase.STATIC then
			self.phase = Phase.FADE_OUT
			self.duration = FADE_OUT_TIME
		elseif phase == Phase.FADE_OUT then
			self:kill()
		end
		self.passed = 0
	end
end

function SpellSprite:kill()
	Image.kill(self)
	if self.target ~= nil then
		all[self.target] = nil
	end
end

function SpellSprite.show(ch: any, index: number, r: number?, g: number?, b: number?)
	if not ch.sprite.visible then
		return
	end

	local old = all[ch]
	if old ~= nil then
		old:kill()
	end

	local sprite = J.GameScene.spellSprite()
	sprite.target = ch
	sprite:reset(index)
	sprite:hardlight(r or 1, g or 1, b or 1)
	sprite:revive()
	all[ch] = sprite
end

return SpellSprite
