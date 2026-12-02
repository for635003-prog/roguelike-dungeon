-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/Potion.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static colours, mustThrowPots and canThrowPots are made on first use (Potion.colors(),
-- Potion.throwSets()), not when Potion loads: the sets name Potion's own subclasses, which load
-- Potion first.
--
-- SeedToPotion's static map `types` is `SeedToPotion.types()`, made on first use. Its sample output
-- is an anonymous WndBag.Placeholder: an instance of that class with the Placeholder's methods
-- assigned on it (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Potion = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.Potion", Item)

Potion.AC_DRINK = "DRINK"

--used internally for potions that can be drunk or thrown
Potion.AC_CHOOSE = "CHOOSE"

local TIME_TO_DRINK = 1

local colors: any = nil
function Potion.colors(): any
	if colors == nil then
		local ItemSpriteSheet = J.ItemSpriteSheet
		colors = Class.make(J.LinkedHashMap)
		colors:put("crimson", ItemSpriteSheet.POTION_CRIMSON or 0)
		colors:put("amber", ItemSpriteSheet.POTION_AMBER or 0)
		colors:put("golden", ItemSpriteSheet.POTION_GOLDEN or 0)
		colors:put("jade", ItemSpriteSheet.POTION_JADE or 0)
		colors:put("turquoise", ItemSpriteSheet.POTION_TURQUOISE or 0)
		colors:put("azure", ItemSpriteSheet.POTION_AZURE or 0)
		colors:put("indigo", ItemSpriteSheet.POTION_INDIGO or 0)
		colors:put("magenta", ItemSpriteSheet.POTION_MAGENTA or 0)
		colors:put("bistre", ItemSpriteSheet.POTION_BISTRE or 0)
		colors:put("charcoal", ItemSpriteSheet.POTION_CHARCOAL or 0)
		colors:put("silver", ItemSpriteSheet.POTION_SILVER or 0)
		colors:put("ivory", ItemSpriteSheet.POTION_IVORY or 0)
	end
	return colors
end

-- mustThrowPots and canThrowPots
function Potion.throwSets(): (any, any)
	if Potion.mustThrowPots == nil then
		local function cls(name: string): any
			return Item.classFor("com.shatteredpixel.shatteredpixeldungeon.items.potions." .. name)
		end
		local mustThrowPots = Class.make(J.HashSet)
		mustThrowPots:add(cls("PotionOfToxicGas"))
		mustThrowPots:add(cls("PotionOfLiquidFlame"))
		mustThrowPots:add(cls("PotionOfParalyticGas"))
		mustThrowPots:add(cls("PotionOfFrost"))

		--exotic
		mustThrowPots:add(cls("exotic.PotionOfCorrosiveGas"))
		mustThrowPots:add(cls("exotic.PotionOfSnapFreeze"))
		mustThrowPots:add(cls("exotic.PotionOfShroudingFog"))
		mustThrowPots:add(cls("exotic.PotionOfStormClouds"))

		--also all brews except unstable, hardcoded

		local canThrowPots = Class.make(J.HashSet)
		canThrowPots:add(cls("PotionOfPurity"))
		canThrowPots:add(cls("PotionOfLevitation"))

		--exotic
		canThrowPots:add(cls("exotic.PotionOfCleansing"))

		--elixirs
		canThrowPots:add(cls("elixirs.ElixirOfHoneyedHealing"))

		Potion.mustThrowPots = mustThrowPots
		Potion.canThrowPots = canThrowPots
	end
	return Potion.mustThrowPots, Potion.canThrowPots
end

Potion.handler = nil :: any

function Potion.initColors()
	Potion.handler = Class.make(J.ItemStatusHandler, J.Generator.Category.POTION.classes, Potion.colors())
end

function Potion.clearColors()
	Potion.handler = nil
end

function Potion.save(bundle: any)
	Potion.handler:save(bundle)
end

function Potion.saveSelectively(bundle: any, items: any)
	local classes = Class.make(J.ArrayList)
	local ExoticPotion = J.ExoticPotion
	for _, i in items do
		if Class.isA(i, ExoticPotion) then
			if not classes:contains(ExoticPotion.exoToReg:get(Class.of(i))) then
				classes:add(ExoticPotion.exoToReg:get(Class.of(i)))
			end
		elseif Class.isA(i, Potion) then
			if not classes:contains(Class.of(i)) then
				classes:add(Class.of(i))
			end
		end
	end
	Potion.handler:saveClassesSelectively(bundle, classes)
end

function Potion.restore(bundle: any)
	Potion.handler = Class.make(J.ItemStatusHandler, J.Generator.Category.POTION.classes, Potion.colors(), bundle)
end

function Potion:init()
	Item.init(self)
	self.color = nil

	--affects how strongly on-potion talents trigger from this potion
	self.talentFactor = 1
	--the chance (0-1) of whether on-potion talents trigger from this potion
	self.talentChance = 1

	self.stackable = true
	self._defaultAction = Potion.AC_DRINK

	--anonymous potions are always IDed, do not affect ID status,
	--and their sprite is replaced by a placeholder if they are not known,
	--useful for items that appear in UIs, or which are only spawned for their effects
	self.anonymous = false

	self:reset()
end

function Potion:anonymize()
	if not self:isKnown() then
		self._image = J.ItemSpriteSheet.POTION_HOLDER or 0
	end
	self.anonymous = true
end

function Potion:reset()
	Item.reset(self)
	local handler = Potion.handler
	if handler ~= nil and handler:contains(self) then
		self._image = handler:image(self)
		self.color = handler:label(self)
	else
		self._image = J.ItemSpriteSheet.POTION_CRIMSON or 0
		self.color = "crimson"
	end
end

function Potion:defaultAction(): string?
	local mustThrowPots, canThrowPots = Potion.throwSets()
	if self:isKnown() and mustThrowPots:contains(Class.of(self)) then
		return Item.AC_THROW
	elseif self:isKnown() and canThrowPots:contains(Class.of(self)) then
		return Potion.AC_CHOOSE
	else
		return Potion.AC_DRINK
	end
end

function Potion:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(Potion.AC_DRINK)
	return actions
end

function Potion:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == Potion.AC_CHOOSE then
		J.GameScene.show(Class.make(J.WndUseItem, nil, self))
	elseif action == Potion.AC_DRINK then
		local mustThrowPots = Potion.throwSets()
		if self:isKnown() and mustThrowPots:contains(Class.of(self)) then
			local Messages = J.Messages
			local wnd = Class.make(
				J.WndOptions,
				Class.make(J.ItemSprite, self),
				Messages.get(Potion, "harmful"),
				Messages.get(Potion, "sure_drink"),
				Messages.get(Potion, "yes"),
				Messages.get(Potion, "no")
			)
			wnd.onSelect = function(_this: any, index: number)
				if index == 0 then
					self:drink(hero)
				end
			end
			J.GameScene.show(wnd)
		else
			self:drink(hero)
		end
	end
end

function Potion:doThrow(hero: any)
	local mustThrowPots, canThrowPots = Potion.throwSets()
	if self:isKnown() and not mustThrowPots:contains(Class.of(self)) and not canThrowPots:contains(Class.of(self)) then
		local Messages = J.Messages
		local wnd = Class.make(
			J.WndOptions,
			Class.make(J.ItemSprite, self),
			Messages.get(Potion, "beneficial"),
			Messages.get(Potion, "sure_throw"),
			Messages.get(Potion, "yes"),
			Messages.get(Potion, "no")
		)
		wnd.onSelect = function(_this: any, index: number)
			if index == 0 then
				Item.doThrow(self, hero)
			end
		end
		J.GameScene.show(wnd)
	else
		Item.doThrow(self, hero)
	end
end

-- Talent.onPotionUsed: with no talent class there is no talent to trigger
local function onPotionUsed(hero: any, cell: number, factor: number)
	local Talent = J.Talent
	Talent.onPotionUsed(hero, cell, factor)
end

function Potion:drink(hero: any)
	self:detach(hero.belongings.backpack)

	hero:spend(TIME_TO_DRINK)
	hero:busy()
	self:apply(hero)

	J.Sample.INSTANCE:play(J.Assets.Sounds.DRINK)

	hero.sprite:operate(hero.pos)

	if not self.anonymous then
		J.Catalog.countUse(Class.of(self))
		if J.Random.Float() < self.talentChance then
			local curUser = Item.curUser
			onPotionUsed(curUser, curUser.pos, self.talentFactor)
		end
	end
end

function Potion:onThrow(cell: number)
	local Dungeon = J.Dungeon
	if Dungeon.level.map[cell] == J.Terrain.WELL or Dungeon.level.pit[cell] then
		Item.onThrow(self, cell)
	else
		--aqua brew and storm clouds specifically don't press cells, so they can disarm traps
		if not Class.isA(self, J.AquaBrew) and not Class.isA(self, J.PotionOfStormClouds) then
			Dungeon.level:pressCell(cell)
		end
		self:shatter(cell)

		local mustThrowPots, canThrowPots = Potion.throwSets()
		if
			not self.anonymous
			and (
				mustThrowPots:contains(Class.of(self))
				or canThrowPots:contains(Class.of(self))
				or Class.isA(self, J.Brew)
			)
		then
			J.Catalog.countUse(Class.of(self))
			if J.Random.Float() < self.talentChance then
				onPotionUsed(Item.curUser, cell, self.talentFactor)
			end
		end
	end
end

function Potion:apply(hero: any)
	self:shatter(hero.pos)
end

function Potion:shatter(cell: number)
	self:splash(cell)
	if J.Dungeon.level.heroFOV[cell] then
		J.GLog.i(J.Messages.get(Potion, "shatter"))
		J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
	end
end

function Potion:cast(user: any, dst: number)
	Item.cast(self, user, dst)
end

function Potion:isKnown(): boolean
	return self.anonymous or (Potion.handler ~= nil and Potion.handler:isKnown(self))
end

function Potion:setKnown()
	if not self.anonymous then
		if not self:isKnown() then
			Potion.handler:know(self)
			Item.updateQuickslot()
		end

		local Dungeon = J.Dungeon
		if Dungeon.hero:isAlive() then
			J.Catalog.setSeen(Class.of(self))
			J.Statistics.itemTypesDiscovered:add(Class.of(self))
		end
	end
end

function Potion:identify(byHero: boolean?): any
	Item.identify(self, byHero)

	if not self:isKnown() then
		self:setKnown()
	end
	return self
end

function Potion:name(): string
	return if self:isKnown() then Item.name(self) else J.Messages.get(self, self.color)
end

function Potion:info(): string
	--skip custom notes if anonymized and un-Ided
	return if self.anonymous and (Potion.handler == nil or not Potion.handler:isKnown(self))
		then self:desc()
		else Item.info(self)
end

function Potion:desc(): string
	return if self:isKnown() then Item.desc(self) else J.Messages.get(self, "unknown_desc")
end

function Potion:isIdentified(): boolean
	return self:isKnown()
end

function Potion:isUpgradable(): boolean
	return false
end

function Potion.getKnown(): any
	return Potion.handler:known()
end

function Potion.getUnknown(): any
	return Potion.handler:unknown()
end

function Potion.allKnown(): boolean
	return Potion.handler ~= nil and Potion.handler:known():size() == J.Generator.Category.POTION.classes.length
end

function Potion:splashColor(): number
	return if self.anonymous then 0x00AAFF else J.ItemSprite.pick(self._image, 5, 9)
end

function Potion:splash(cell: number)
	local Dungeon = J.Dungeon
	local fire = Dungeon.level.blobs:get(J.Fire)
	if fire ~= nil then
		fire:clear(cell)
	end

	local ch = J.Actor.findChar(cell)
	if ch ~= nil and ch.alignment == J.Char.Alignment.ALLY then
		local Buff = J.Buff
		Buff.detach(ch, J.Burning)
		Buff.detach(ch, J.Ooze)
	end

	if Dungeon.level.heroFOV[cell] then
		local Splash = J.Splash
		if ch ~= nil then
			Splash.at(ch.sprite:center(), self:splashColor(), 5)
		else
			Splash.at(cell, self:splashColor(), 5)
		end
	end
end

function Potion:value(): number
	return 30 * self._quantity
end

function Potion:energyVal(): number
	return 6 * self._quantity
end

-- ---------- PlaceHolder ----------

local PlaceHolder = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.Potion$PlaceHolder", Potion)
Potion.PlaceHolder = PlaceHolder

function PlaceHolder:init()
	Potion.init(self)
	self._image = J.ItemSpriteSheet.POTION_HOLDER or 0
end

function PlaceHolder:isSimilar(item: any): boolean
	local regToExo = J.ExoticPotion.regToExo
	return regToExo:containsKey(Class.of(item)) or regToExo:containsValue(Class.of(item))
end

function PlaceHolder:info(): string
	return ""
end

-- ---------- SeedToPotion ----------

local SeedToPotion = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.Potion$SeedToPotion", J.Recipe)
Potion.SeedToPotion = SeedToPotion

local seedTypes: any = nil
-- the static HashMap `types`: seed class to potion class
function SeedToPotion.types(): any
	if seedTypes == nil then
		local types = Class.make(J.HashMap)
		types:put(J.Blindweed.Seed, J.PotionOfInvisibility)
		types:put(J.Mageroyal.Seed, J.PotionOfPurity)
		types:put(J.Earthroot.Seed, J.PotionOfParalyticGas)
		types:put(J.Fadeleaf.Seed, J.PotionOfMindVision)
		types:put(J.Firebloom.Seed, J.PotionOfLiquidFlame)
		types:put(J.Icecap.Seed, J.PotionOfFrost)
		types:put(J.Rotberry.Seed, J.PotionOfStrength)
		types:put(J.Sorrowmoss.Seed, J.PotionOfToxicGas)
		types:put(J.Starflower.Seed, J.PotionOfExperience)
		types:put(J.Stormvine.Seed, J.PotionOfLevitation)
		types:put(J.Sungrass.Seed, J.PotionOfHealing)
		types:put(J.Swiftthistle.Seed, J.PotionOfHaste)
		seedTypes = types
	end
	return seedTypes
end

function SeedToPotion:testIngredients(ingredients: any): boolean
	if ingredients:size() ~= 3 then
		return false
	end

	for _, ingredient in ingredients do
		if
			not (
				Class.isA(ingredient, J.Plant.Seed)
				and ingredient:quantity() >= 1
				and SeedToPotion.types():containsKey(Class.of(ingredient))
			)
		then
			return false
		end
	end
	return true
end

function SeedToPotion:cost(_ingredients: any): number
	return 0
end

function SeedToPotion:brew(ingredients: any): any
	if not self:testIngredients(ingredients) then
		return nil
	end

	for _, ingredient in ingredients do
		ingredient:quantity(ingredient:quantity() - 1)
	end

	local seeds = Class.make(J.ArrayList)
	for _, i in ingredients do
		if not seeds:contains(Class.of(i)) then
			seeds:add(Class.of(i))
		end
	end

	local result
	local Random = J.Random
	local Generator = J.Generator

	if (seeds:size() == 2 and Random.Int(4) == 0) or (seeds:size() == 3 and Random.Int(2) == 0) then
		result = Generator.randomUsingDefaults(Generator.Category.POTION)
	else
		result = J.Item.newInstance(SeedToPotion.types():get(Class.of(Random.element(ingredients))))
	end

	if seeds:size() == 1 then
		result:identify()
	end

	local COOKING_HP = J.Dungeon.LimitedDrops.COOKING_HP
	while Class.isA(result, J.PotionOfHealing) and Random.Int(10) < COOKING_HP.count do
		result = Generator.randomUsingDefaults(Generator.Category.POTION)
	end

	if Class.isA(result, J.PotionOfHealing) then
		COOKING_HP.count += 1
	end

	return result
end

-- new WndBag.Placeholder(image){ name(), info() }
function SeedToPotion:sampleOutput(_ingredients: any): any
	local image = J.ItemSpriteSheet.POTION_HOLDER or 0
	local WndBag = J.WndBag
	local holder
	holder = Class.make(WndBag.Placeholder, image)
	holder.name = function(_self: any): string
		return J.Messages.get(Potion.SeedToPotion, "name")
	end
	holder.info = function(_self: any): string
		return ""
	end
	return holder
end

return Potion
