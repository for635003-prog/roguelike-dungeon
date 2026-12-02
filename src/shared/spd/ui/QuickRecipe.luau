-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/QuickRecipe.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `QuickRecipe(SimpleRecipe)` and `QuickRecipe(Recipe, inputs, output)` are one init, told apart
-- by the argument count. The public inner class `arrow` is `QuickRecipe.arrow` (marked inner; its
-- constructor takes the recipe first, `outer`), with its three constructors as one init. The
-- anonymous ItemSlots, WndBag.Placeholder and Blandfruit are objects of their classes with their
-- overrides assigned (the ItemSlots' instance initializer runs after their constructor, as
-- Java's does). The fields `inputs`, `output` and `arrow` are `_inputs`, `_output` and `_arrow`,
-- apart from the constructor's arguments and the class `arrow`; Component's `width`/`height` are
-- `_width`/`_height`, IconButton's `icon` is `_icon`. Layout arithmetic Java does in floats is in
-- Jm.f32.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Component = J.Component
local QuickRecipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.QuickRecipe", Component)

local IconButton = J.IconButton
local arrow = Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.QuickRecipe$arrow", IconButton))
QuickRecipe.arrow = arrow

--used to ensure that un-IDed items are not spoiled
local function anonymize(item: any)
	-- selene: allow(if_same_then_else)
	if Class.isA(item, J.Potion) then
		item:anonymize()
	elseif Class.isA(item, J.Scroll) then
		item:anonymize()
	end
end

local function sampleClick()
	J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK)
end

-- QuickRecipe(Recipe.SimpleRecipe r) or QuickRecipe(Recipe r, ArrayList<Item> inputs, final Item output)
function QuickRecipe:init(r: any, inputs: any, output: any)
	if inputs == nil then
		inputs, output = r:getIngredients(), r:sampleOutput(nil)
	end

	Component.init(self)

	local Dungeon, ShatteredPixelDungeon, ItemSlot = J.Dungeon, J.ShatteredPixelDungeon, J.ItemSlot
	local PointerArea = J.PointerArea

	self.ingredients = inputs
	local cost = r:cost(inputs)
	local hasInputs = true
	self._inputs = Class.make(J.ArrayList)
	for _, inItem in inputs do
		anonymize(inItem)
		local curr = Class.make(ItemSlot, inItem)
		curr.hotArea.blockLevel = PointerArea.NEVER_BLOCK
		curr.onPointerDown = function(s: any)
			s.sprite:brightness(1.5)
			sampleClick()
		end
		curr.onPointerUp = function(s: any)
			s.sprite:resetColor()
		end
		curr.onClick = function(_s: any)
			ShatteredPixelDungeon.scene():addToFront(Class.make(J.WndInfoItem, inItem))
		end

		local quantity = 0
		if Dungeon.hero ~= nil then
			local similar = Dungeon.hero.belongings:getAllSimilar(inItem)
			for _, sim in similar do
				--if we are looking for a specific item, it must be IDed
				if Class.of(sim) ~= Class.of(inItem) or sim:isIdentified() then
					quantity += sim:quantity()
				end
			end
			if quantity < inItem:quantity() then
				curr.sprite:alpha(0.3)
				hasInputs = false
			end
		else
			hasInputs = false
		end

		curr:showExtraInfo(false)
		self:add(curr)
		self._inputs:add(curr)
	end

	local Icons = J.Icons
	if cost > 0 then
		self._arrow = Class.make(arrow, self, Icons.get(Icons.ARROW), cost)
		self._arrow:hardlightText(0x44CCFF)
	else
		self._arrow = Class.make(arrow, self, Icons.get(Icons.ARROW))
	end
	if hasInputs then
		self._arrow._icon:tint(1, 1, 0, 1)
		if not Class.isA(ShatteredPixelDungeon.scene(), J.AlchemyScene) then
			self._arrow:enable(false)
		end
	else
		self._arrow._icon:color(0, 0, 0)
		self._arrow:enable(false)
	end
	self:add(self._arrow)

	anonymize(output)
	local outSlot = Class.make(ItemSlot, output)
	outSlot.onPointerDown = function(s: any)
		s.sprite:brightness(1.5)
		sampleClick()
	end
	outSlot.onPointerUp = function(s: any)
		s.sprite:resetColor()
	end
	outSlot.onClick = function(_s: any)
		ShatteredPixelDungeon.scene():addToFront(Class.make(J.WndInfoItem, output))
	end
	self._output = outSlot
	if Dungeon.hero ~= nil and not hasInputs then
		self._output.sprite:alpha(0.3)
	end
	self._output:showExtraInfo(false)
	self:add(self._output)

	self:layout()
end

function QuickRecipe:layout()
	self._height = 16
	self._width = 0

	local padding = if self._inputs:size() == 1 then 8 else 0

	for _, item in self._inputs do
		item:setRect(f32(f32(self.x + self._width) + padding), self.y, 16, 16)
		self._width += 16 + padding
	end

	self._arrow:setRect(f32(self.x + self._width), self.y, 14, 16)
	self._width += 14

	self._output:setRect(f32(self.x + self._width), self.y, 16, 16)
	self._width += 16

	self._width += padding
end

-- ---------------- arrow ----------------

-- arrow(), arrow(Image icon) or arrow(Image icon, int count)
function arrow:init(outer: any, icon: any?, count: number?)
	self.outer = outer
	IconButton.init(self, icon)
	self.text = nil
	if count ~= nil then
		self.hotArea.blockLevel = J.PointerArea.NEVER_BLOCK

		local PixelScene = J.PixelScene
		self.text = Class.make(J.BitmapText, tostring(count), PixelScene.pixelFont)
		self.text:measure()
		self:add(self.text)
	end
end

function arrow:layout()
	IconButton.layout(self)

	if self.text ~= nil then
		self.text.x = self.x
		self.text.y = self.y
		J.PixelScene.align(self.text)
	end
end

function arrow:onPointerUp()
	self._icon:brightness(1)
end

function arrow:onClick()
	IconButton.onClick(self)

	--find the window this is inside of and close it
	local parent = self.parent
	while parent ~= nil do
		if Class.isA(parent, J.Window) then
			parent:hide()
			break
		else
			parent = parent.parent
		end
	end

	J.ShatteredPixelDungeon.scene():populate(self.outer.ingredients, J.Dungeon.hero.belongings)
end

function arrow:hardlightText(color: number)
	if self.text ~= nil then
		self.text:hardlight(color)
	end
end

-- ---------------- getRecipes ----------------

local function listOf(...: any): any
	return J.ArrayList.of(...)
end

local function simple(recipeClass: any): any
	return Class.make(QuickRecipe, Class.make(recipeClass))
end

--gets recipes for a particular alchemy guide page
--a null entry indicates a break in section
function QuickRecipe.getRecipes(pageIdx: number): any
	local Messages, Reflection, Category = J.Messages, J.Reflection, J.Generator.Category
	local PixelScene = J.PixelScene
	local result = Class.make(J.ArrayList)
	if pageIdx == 1 then
		local r = Class.make(J.Scroll.ScrollToStone)
		for _, cls in Category.SCROLL.classes do
			local scroll = Reflection.newInstance(cls)
			if not scroll:isKnown() then
				scroll:anonymize()
			end
			local inList = listOf(scroll)
			result:add(Class.make(QuickRecipe, r, inList, r:sampleOutput(inList)))
		end
		return result
	elseif pageIdx == 2 then
		local StewedMeat, Blandfruit = J.StewedMeat, J.Blandfruit
		result:add(simple(StewedMeat.oneMeat))
		result:add(simple(StewedMeat.twoMeat))
		result:add(simple(StewedMeat.threeMeat))
		result:add(nil)
		result:add(
			Class.make(
				QuickRecipe,
				Class.make(J.MeatPie.Recipe),
				listOf(Class.make(J.Pasty), Class.make(J.Food), Class.make(J.MysteryMeat.PlaceHolder)),
				Class.make(J.MeatPie)
			)
		)
		result:add(nil)
		local cooked = Class.make(Blandfruit)
		cooked.name = function(_self: any): string
			return Messages.get(Blandfruit, "cooked")
		end
		cooked.info = function(_self: any): string
			return ""
		end
		result:add(
			Class.make(
				QuickRecipe,
				Class.make(Blandfruit.CookFruit),
				listOf(Class.make(Blandfruit), Class.make(J.Plant.Seed.PlaceHolder)),
				cooked
			)
		)
		return result
	elseif pageIdx == 3 then
		local r = Class.make(J.ExoticPotion.PotionToExotic)
		for _, cls in Category.POTION.classes do
			local pot = Reflection.newInstance(cls)
			local inList = listOf(pot)
			result:add(Class.make(QuickRecipe, r, inList, r:sampleOutput(inList)))
		end
		return result
	elseif pageIdx == 4 then
		local r = Class.make(J.ExoticScroll.ScrollToExotic)
		for _, cls in Category.SCROLL.classes do
			local scroll = Reflection.newInstance(cls)
			local inList = listOf(scroll)
			result:add(Class.make(QuickRecipe, r, inList, r:sampleOutput(inList)))
		end
		return result
	elseif pageIdx == 5 then
		local Bomb = J.Bomb
		local r = Class.make(Bomb.EnhanceBomb)
		local i = 0
		for _, cls in Bomb.EnhanceBomb.validIngredients():keySet() do
			if i == 2 then
				result:add(nil)
				i = 0
			end
			local item = Reflection.newInstance(cls)
			local inList = listOf(Class.make(Bomb), item)
			result:add(Class.make(QuickRecipe, r, inList, r:sampleOutput(inList)))
			i += 1
		end
		return result
	elseif pageIdx == 6 then
		result:add(
			Class.make(
				QuickRecipe,
				Class.make(J.LiquidMetal.Recipe),
				listOf(Class.make(J.MissileWeapon.PlaceHolder)),
				Class.make(J.LiquidMetal)
			)
		)
		result:add(
			Class.make(
				QuickRecipe,
				Class.make(J.ArcaneResin.Recipe),
				listOf(Class.make(J.Wand.PlaceHolder)),
				Class.make(J.ArcaneResin)
			)
		)
		return result
	elseif pageIdx == 7 then
		result:add(
			Class.make(
				QuickRecipe,
				Class.make(J.UnstableBrew.Recipe),
				listOf(Class.make(J.Potion.PlaceHolder), Class.make(J.Plant.Seed.PlaceHolder)),
				Class.make(J.UnstableBrew)
			)
		)
		result:add(simple(J.CausticBrew.Recipe))
		result:add(simple(J.BlizzardBrew.Recipe))
		result:add(simple(J.ShockingBrew.Recipe))
		result:add(simple(J.InfernalBrew.Recipe))
		result:add(simple(J.AquaBrew.Recipe))
		result:add(nil)
		result:add(nil)
		result:add(simple(J.ElixirOfHoneyedHealing.Recipe))
		result:add(simple(J.ElixirOfAquaticRejuvenation.Recipe))
		result:add(simple(J.ElixirOfArcaneArmor.Recipe))
		result:add(simple(J.ElixirOfIcyTouch.Recipe))
		result:add(simple(J.ElixirOfToxicEssence.Recipe))
		result:add(simple(J.ElixirOfDragonsBlood.Recipe))
		result:add(simple(J.ElixirOfFeatherFall.Recipe))
		result:add(simple(J.ElixirOfMight.Recipe))
		return result
	elseif pageIdx == 8 then
		result:add(
			Class.make(
				QuickRecipe,
				Class.make(J.UnstableSpell.Recipe),
				listOf(Class.make(J.Scroll.PlaceHolder), Class.make(J.Runestone.PlaceHolder)),
				Class.make(J.UnstableSpell)
			)
		)
		result:add(simple(J.WildEnergy.Recipe))
		result:add(simple(J.TelekineticGrab.Recipe))
		result:add(simple(J.PhaseShift.Recipe))
		if not PixelScene.landscape() then
			result:add(nil)
		end
		result:add(nil)
		result:add(
			Class.make(
				QuickRecipe,
				Class.make(J.Alchemize.Recipe),
				listOf(Class.make(J.Plant.Seed.PlaceHolder), Class.make(J.Runestone.PlaceHolder)),
				Class.make(J.Alchemize):quantity(8)
			)
		)
		result:add(simple(J.CurseInfusion.Recipe))
		result:add(simple(J.MagicalInfusion.Recipe))
		result:add(simple(J.Recycle.Recipe))
		if not PixelScene.landscape() then
			result:add(nil)
		end
		result:add(nil)
		result:add(simple(J.ReclaimTrap.Recipe))
		result:add(simple(J.SummonElemental.Recipe))
		result:add(simple(J.BeaconOfReturning.Recipe))
		return result
	else --case 0: default:
		local placeholder = Class.make(J.WndBag.Placeholder, J.ItemSpriteSheet.POTION_HOLDER)
		placeholder.name = function(_self: any): string
			return Messages.get(J.Potion.SeedToPotion, "name")
		end
		placeholder.info = function(_self: any): string
			return ""
		end
		result:add(
			Class.make(
				QuickRecipe,
				Class.make(J.Potion.SeedToPotion),
				listOf(Class.make(J.Plant.Seed.PlaceHolder):quantity(3)),
				placeholder
			)
		)
		return result
	end
end

return QuickRecipe
