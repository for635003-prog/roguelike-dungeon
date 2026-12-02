-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/AttackIndicator.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private method visible(boolean) shares its name with Gizmo's field `visible`: it is
-- `visible_`, as ItemSprite's (docs/PORTING.md section 9). The statics `delay` and `instance` are
-- fields of the class; `synchronized` disappears. Reflection.newInstance(spriteClass) is
-- Class.make. WndKeyBindings' text is asked for by the full key.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Tag = J.Tag
local AttackIndicator = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.AttackIndicator", Tag)

local ENABLED = 1.0
local DISABLED = f32(0.3)

AttackIndicator.delay = 0
AttackIndicator.instance = nil :: any

function AttackIndicator:init()
	Tag.init(self, J.DangerIndicator.COLOR)
	self.sprite = nil
	self.lastTarget = nil
	self.candidates = Class.make(J.ArrayList)
	self.enabled = true

	AttackIndicator.instance = self
	self.lastTarget = nil

	self:setSize(Tag.SIZE, Tag.SIZE)
	self:visible_(false)
	self:enable(false)
end

function AttackIndicator:keyAction(): any
	return J.SPDAction.TAG_ATTACK
end

function AttackIndicator:createChildren()
	Tag.createChildren(self)
end

function AttackIndicator:layout()
	Tag.layout(self)

	local sprite = self.sprite
	if sprite ~= nil then
		local SIZE = Tag.SIZE
		if not self.flipped then
			sprite.x = self.x + (SIZE - sprite:width()) / 2 + 1
		else
			sprite.x = self.x + self._width - (SIZE + sprite:width()) / 2 - 1
		end
		sprite.y = self.y + (self._height - sprite:height()) / 2
		J.PixelScene.align(sprite)
	end
end

function AttackIndicator:update()
	Tag.update(self)

	if not self.bg.visible then
		if self.sprite ~= nil then
			self.sprite.visible = false
		end
		self:enable(false)
		if AttackIndicator.delay > 0 then
			AttackIndicator.delay = f32(AttackIndicator.delay - J.Game.elapsed)
		end
		if AttackIndicator.delay <= 0 then
			self.active = false
		end
	else
		AttackIndicator.delay = f32(0.75)
		self.active = true
		if self.bg._width > 0 and self.sprite ~= nil then
			self.sprite.visible = true
		end
		local hero = J.Dungeon.hero
		if hero:isAlive() then
			self:enable(hero._ready)
		else
			self:visible_(false)
			self:enable(false)
		end
	end
end

function AttackIndicator:checkEnemies()
	local hero = J.Dungeon.hero
	local candidates = self.candidates
	candidates:clear()
	local v = hero:visibleEnemies()
	for i = 0, v - 1 do
		local mob = hero:visibleEnemy(i)
		if hero:canAttack(mob) then
			candidates:add(mob)
		end
	end

	if self.lastTarget == nil or not candidates:contains(self.lastTarget) then
		if candidates:isEmpty() then
			self.lastTarget = nil
		else
			self.active = true
			self.lastTarget = J.Random.element(candidates)
			self:updateImage()
			self:flash()
		end
	else
		self.active = true
		if not self.bg.visible then
			self:flash()
		end
	end

	self:visible_(self.lastTarget ~= nil)
	self:enable(self.bg.visible)
end

function AttackIndicator:updateImage()
	if self.sprite ~= nil then
		self.sprite:killAndErase()
		self.sprite = nil
	end

	local lastTarget = self.lastTarget
	local sprite = Class.make(lastTarget.spriteClass)
	self.sprite = sprite
	self.active = true
	sprite:linkVisuals(lastTarget)
	sprite:idle()
	sprite.paused = true
	sprite.visible = self.bg.visible

	if sprite:width() > 20 or sprite:height() > 20 then
		sprite.scale:set(f32(sprite.scale.x * J.PixelScene.align(f32(20 / math.max(sprite:width(), sprite:height())))))
	end

	self:add(sprite)
	self:layout()
end

function AttackIndicator:enable(value: boolean)
	self.enabled = value
	if self.sprite ~= nil then
		self.sprite:alpha(if value then ENABLED else DISABLED)
	end
end

-- the private visible(boolean)
function AttackIndicator:visible_(value: boolean)
	self.bg.visible = value
end

function AttackIndicator:onPointerDown()
	if self.enabled and J.Dungeon.hero._ready then
		self:brightnessWithColor(1.5)
	end
end

function AttackIndicator:onPointerUp()
	if self.enabled and J.Dungeon.hero._ready then
		self:brightnessWithColor(1)
	end
end

function AttackIndicator:onClick()
	Tag.onClick(self)
	local hero = J.Dungeon.hero
	if self.enabled and hero._ready then
		if hero:handle(self.lastTarget.pos) then
			hero:next()
		end
	end
end

function AttackIndicator:hoverText(): string?
	local Messages = J.Messages
	return Messages.titleCase(Messages.get(J.WndKeyBindings, "tag_attack"))
end

function AttackIndicator.target(target: any)
	if target == nil then
		return
	end
	local instance = AttackIndicator.instance
	instance.lastTarget = target
	instance:updateImage()

	J.QuickSlotButton.target(target)
end

function AttackIndicator.updateState()
	AttackIndicator.instance:checkEnemies()
end

return AttackIndicator
