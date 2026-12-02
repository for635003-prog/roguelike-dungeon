-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/brews/AquaBrew.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Brew = J.Brew
local AquaBrew = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.brews.AquaBrew", Brew)

-- AquaBrew.Recipe's private static OUT_QUANTITY
local OUT_QUANTITY = 8

function AquaBrew:init()
	Brew.init(self)
	self._image = J.ItemSpriteSheet.BREW_AQUA

	self.talentChance = f32(1 / OUT_QUANTITY)
end

function AquaBrew:shatter(cell: number)
	local geyser = Class.make(J.GeyserTrap)
	geyser.pos = cell
	geyser.source = self

	local curUser = J.Item.curUser
	local userPos = if curUser == nil then cell else curUser.pos
	if userPos ~= cell then
		local Ballistica = J.Ballistica
		local aim = Class.make(Ballistica, userPos, cell, Ballistica.STOP_TARGET)
		if aim.path:size() > aim.dist + 1 then
			geyser.centerKnockBackDirection = aim.path:get(aim.dist + 1)
		end
	end
	geyser:activate()
end

function AquaBrew:value(): number
	return Jm.toInt(f32(60 * f32(self._quantity / OUT_QUANTITY)))
end

function AquaBrew:energyVal(): number
	return Jm.toInt(f32(12 * f32(self._quantity / OUT_QUANTITY)))
end

-- ---------- Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.brews.AquaBrew$Recipe", SimpleRecipe)
AquaBrew.Recipe = Recipe

Recipe.OUT_QUANTITY = OUT_QUANTITY

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.PotionOfStormClouds)
	self.inQuantity = J.JArray.of(1)

	self._cost = 8

	self.output = AquaBrew
	self.outQuantity = OUT_QUANTITY
end

return AquaBrew
