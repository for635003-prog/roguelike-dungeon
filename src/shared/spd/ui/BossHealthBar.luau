-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/BossHealthBar.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private statics boss, asset, instance and bleeding are fields of the class; `synchronized`
-- disappears. assignBoss(boss) and assignBoss(boss, forceSpriteRefresh) are one function. The
-- info button is an anonymous Button (Class.makeWith). Mob's sprite() is `sprite_()` (its field
-- `sprite`).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Component = J.Component
local BossHealthBar = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.BossHealthBar", Component)

BossHealthBar.boss = nil :: any
BossHealthBar.instance = nil :: any
BossHealthBar.bleeding = false

local function asset(): string
	return J.Assets.Interfaces.BOSSHP
end

function BossHealthBar:init()
	self.buffs = nil
	self.skull = nil
	self.large = false
	Component.init(self)

	local visible = BossHealthBar.boss ~= nil
	self.visible = visible
	self.active = visible
	BossHealthBar.instance = self
end

function BossHealthBar:destroy()
	Component.destroy(self)
	if BossHealthBar.instance == self then
		BossHealthBar.instance = nil
	end
	if self.buffs ~= nil then
		J.BuffIndicator.setBossInstance(nil)
	end
end

function BossHealthBar:createChildren()
	local Image, SPDSettings, PixelScene = J.Image, J.SPDSettings, J.PixelScene
	local boss = BossHealthBar.boss
	local a = asset()
	self.large = SPDSettings.interfaceSize() ~= 0
	local large = self.large

	self.bar = if large then Class.make(Image, a, 0, 16, 128, 30) else Class.make(Image, a, 0, 0, 64, 16)
	self:add(self.bar)

	self._width = self.bar._width
	self._height = self.bar._height

	self.shieldHP = if large then Class.make(Image, a, 0, 55, 96, 9) else Class.make(Image, a, 71, 5, 47, 4)
	self:add(self.shieldHP)

	self.hp = if large then Class.make(Image, a, 0, 46, 96, 9) else Class.make(Image, a, 71, 0, 47, 4)
	self:add(self.hp)

	self.Dot = if large then Class.make(Image, a, 0, 46, 96, 9) else Class.make(Image, a, 71, 0, 47, 4)
	self.Dot:hardlight(0, 0, 0)
	self.Dot:alpha(f32(0.25))
	self:add(self.Dot)

	self.hpText = Class.make(J.BitmapText, PixelScene.pixelFont)
	self.hpText:alpha(f32(0.6))
	self:add(self.hpText)

	self.bossInfo = Class.makeWith(J.Button, {
		onClick = function(button: any)
			J.Button.onClick(button)
			if BossHealthBar.boss ~= nil then
				J.GameScene.show(Class.make(J.WndInfoMob, BossHealthBar.boss))
			end
		end,
		hoverText = function(button: any): string?
			if BossHealthBar.boss ~= nil then
				return BossHealthBar.boss:name()
			end
			return J.Button.hoverText(button)
		end,
	})
	self:add(self.bossInfo)

	if boss ~= nil then
		self.buffs = Class.make(J.BuffIndicator, boss, large)
		J.BuffIndicator.setBossInstance(self.buffs)
		self:add(self.buffs)
	end

	if boss ~= nil and large then
		self.skull = boss:sprite_()
	else
		self.skull = Class.make(Image, a, 64, 0, 6, 6)
	end
	self:add(self.skull)

	self.blood = Class.make(J.Emitter)
	self.blood:pos(self.skull)
	self.blood:pour(J.BloodParticle.FACTORY, f32(0.3))
	self.blood.autoKill = false
	self.blood.on = false
	self:add(self.blood)
end

function BossHealthBar:layout()
	local PixelScene = J.PixelScene
	local large = self.large
	local bar, hp, shieldHP, Dot, hpText = self.bar, self.hp, self.shieldHP, self.Dot, self.hpText
	bar.x = self.x
	bar.y = self.y

	local hx = bar.x + (if large then 30 else 15)
	hp.x, shieldHP.x, Dot.x = hx, hx, hx
	local hy = bar.y + (if large then 2 else 3)
	hp.y, shieldHP.y, Dot.y = hy, hy, hy

	if not large then
		hpText.scale:set(PixelScene.align(0.5))
	end
	hpText.x = hp.x + (if large then (96 - hpText:width()) / 2 else 1)
	hpText.y = hp.y + (hp._height - (hpText:baseLine() + hpText.scale.y)) / 2
	hpText.y -= f32(0.001) --prefer to be slightly higher
	PixelScene.align(hpText)

	self.bossInfo:setRect(self.x, self.y, bar._width, bar._height)

	local buffs = self.buffs
	if buffs ~= nil then
		buffs.maxBuffs = 12
		if large then
			--little extra width here for a 6th column
			buffs:setRect(hp.x + 1, hp.y + 12, 102, 34)
		else
			buffs:setRect(hp.x, hp.y + 5, 47, 16)
		end
	end

	local paneSize = if large then 30 else 16
	local skull = self.skull
	if skull:height() > 24 or skull:width() > 24 then
		skull.scale:set(f32(skull.scale.x * PixelScene.align(f32(24 / math.max(skull:width(), skull:height())))))
	end
	skull.x = bar.x + (paneSize - skull:width()) / 2
	skull.y = bar.y + (paneSize - skull:height()) / 2
end

function BossHealthBar:update()
	Component.update(self)
	local boss = BossHealthBar.boss
	if boss ~= nil then
		if not boss:isAlive() or not J.Dungeon.level.mobs:contains(boss) then
			BossHealthBar.boss = nil
			self.visible = false
			self.active = false
			if self.buffs ~= nil then
				J.BuffIndicator.setBossInstance(nil)
				self:remove(self.buffs)
				self.buffs:destroy()
				self.buffs = nil
			end
		else
			local health = boss.HP
			local shield = boss:shielding()
			local incomingDOT = boss:incomingDOT()
			local max = boss.HT

			local healthPercent = f32(health / max)
			local shieldPercent = f32(shield / max)
			local DOTPercent = f32(incomingDOT / max)

			if f32(healthPercent + shieldPercent) > 1 then
				local excess = f32(healthPercent + shieldPercent)
				healthPercent = f32(healthPercent / excess)
				shieldPercent = f32(shieldPercent / excess)
				DOTPercent = f32(DOTPercent / excess)
			end

			local hp, shieldHP, Dot = self.hp, self.shieldHP, self.Dot
			hp.scale.x = healthPercent
			shieldHP.scale.x = f32(healthPercent + shieldPercent)
			Dot.scale.x = math.min(DOTPercent, shieldHP.scale.x)

			Dot.x = shieldHP.x + shieldHP:width() - Dot:width()

			local blood, skull = self.blood, self.skull
			if BossHealthBar.bleeding ~= blood.on then
				if BossHealthBar.bleeding then
					skull:tint(0xcc0000, if self.large then f32(0.3) else f32(0.6))
				else
					skull:resetColor()
				end
				self:bringToFront(blood)
				blood:pos(skull)
				blood.on = BossHealthBar.bleeding
			end

			local hpText = self.hpText
			if shield <= 0 then
				hpText:text(health .. "/" .. max)
			else
				hpText:text(health .. "+" .. shield .. "/" .. max)
			end
			hpText:measure()
			hpText.x = hp.x + (if self.large then (96 - hpText:width()) / 2 else 1)
		end
	end
end

-- assignBoss(boss) and assignBoss(boss, forceSpriteRefresh)
function BossHealthBar.assignBoss(boss: any, forceSpriteRefresh: boolean?)
	local ShatteredPixelDungeon = J.ShatteredPixelDungeon
	if BossHealthBar.boss == boss and BossHealthBar.instance ~= nil then
		--re-assign sprite if it has changed
		if forceSpriteRefresh and BossHealthBar.instance.large then
			ShatteredPixelDungeon.runOnRenderThread(function()
				local instance = BossHealthBar.instance
				instance:remove(instance.skull)
				instance.skull:destroy()
				instance.skull = boss:sprite_()
				instance:add(instance.skull)
				instance:layout()
			end)
		end
		return
	end
	BossHealthBar.boss = boss
	BossHealthBar.bleed(false)
	if BossHealthBar.instance ~= nil then
		ShatteredPixelDungeon.runOnRenderThread(function()
			local instance = BossHealthBar.instance
			instance.visible = true
			instance.active = true
			if boss ~= nil then
				if instance.large then
					if instance.skull ~= nil then
						instance:remove(instance.skull)
						instance.skull:destroy()
					end
					instance.skull = boss:sprite_()
					instance:add(instance.skull)
				end
				if instance.buffs ~= nil then
					instance:remove(instance.buffs)
					instance.buffs:destroy()
				end
				instance.buffs = Class.make(J.BuffIndicator, boss, instance.large)
				J.BuffIndicator.setBossInstance(instance.buffs)
				instance:add(instance.buffs)
				instance:layout()
			end
		end)
	end
end

function BossHealthBar.isAssigned(): boolean
	local boss = BossHealthBar.boss
	return boss ~= nil and boss:isAlive() and J.Dungeon.level.mobs:contains(boss)
end

function BossHealthBar.bleed(value: boolean)
	BossHealthBar.bleeding = value
end

function BossHealthBar.isBleeding(): boolean
	return BossHealthBar.isAssigned() and BossHealthBar.bleeding
end

return BossHealthBar
