-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/CurrencyIndicator.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Component = J.Component
local CurrencyIndicator = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.CurrencyIndicator", Component)

local TIME = 2

CurrencyIndicator.showGold = false

function CurrencyIndicator:init()
	-- read by createChildren before Java's initializers would run
	self.lastGold = 0
	self.lastEnergy = 0
	Component.init(self)
	self.lastGold = 0
	self.lastEnergy = 0
	self.goldTime = 0
	self.energyTime = 0
end

function CurrencyIndicator:createChildren()
	local BitmapText, PixelScene = J.BitmapText, J.PixelScene
	self.gold = Class.make(BitmapText, PixelScene.pixelFont)
	self.gold:text(tostring(self.lastGold))
	self.gold:measure()
	self.gold:hardlight(0xFFFF00)
	self:add(self.gold)

	self.energy = Class.make(BitmapText, PixelScene.pixelFont)
	self.energy:text(tostring(self.lastEnergy))
	self.energy:measure()
	self.energy:hardlight(0x44CCFF)
	self:add(self.energy)

	self.gold.visible = false
	self.energy.visible = false
end

function CurrencyIndicator:layout()
	local gold, energy = self.gold, self.energy
	gold.x = self.x + 1
	gold.y = self:top() + 1

	energy.x = self.x + 1
	if gold.visible then
		energy.y = self:top() + energy:height() - 1
	else
		energy.y = self:top() + 1
	end
end

function CurrencyIndicator:update()
	Component.update(self)

	local Game, Dungeon = J.Game, J.Dungeon
	local gold, energy = self.gold, self.energy

	if gold.visible then
		self.goldTime = f32(self.goldTime - Game.elapsed)
		if self.goldTime > 0 then
			gold:alpha(if self.goldTime > TIME / 2 then 1 else f32(self.goldTime * 2 / TIME))
		else
			gold.visible = false
		end
	end

	if energy.visible then
		self.energyTime = f32(self.energyTime - Game.elapsed)
		if self.energyTime > 0 then
			energy:alpha(if self.energyTime > TIME / 2 then 1 else f32(self.energyTime * 2 / TIME))
		else
			energy.visible = false
		end
	end

	if Dungeon.gold ~= self.lastGold then
		self.lastGold = Dungeon.gold
		gold:text(tostring(self.lastGold))
		gold:measure()
		gold.visible = true
		self.goldTime = TIME
		self:layout()
	end

	if Dungeon.energy ~= self.lastEnergy then
		self.lastEnergy = Dungeon.energy
		energy:text(tostring(self.lastEnergy))
		energy:measure()
		energy.visible = true
		self.energyTime = TIME
		self:layout()
	end

	if CurrencyIndicator.showGold then
		if not gold.visible then
			gold.visible = true
			self:layout()
		end
		self.goldTime = TIME / 2
	end
end

return CurrencyIndicator
