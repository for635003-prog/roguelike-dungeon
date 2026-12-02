-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/food/Blandfruit.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Potion.SeedToPotion.types is the static map made on first use, `SeedToPotion.types()`
-- (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Food = J.Food
local Blandfruit = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.Blandfruit", Food)

function Blandfruit:init()
	Food.init(self)
	self.potionAttrib = nil
	self.potionGlow = nil

	self.stackable = true
	self._image = J.ItemSpriteSheet.BLANDFRUIT or 0

	--only applies when blandfruit is cooked
	self.energy = J.Hunger.STARVING

	self.bones = true
end

function Blandfruit:isSimilar(item: any): boolean
	if Food.isSimilar(self, item) then
		local other = item
		if self.potionAttrib == nil and other.potionAttrib == nil then
			return true
		elseif
			self.potionAttrib ~= nil
			and other.potionAttrib ~= nil
			and self.potionAttrib:isSimilar(other.potionAttrib)
		then
			return true
		end
	end
	return false
end

function Blandfruit:defaultAction(): string?
	if self.potionAttrib == nil then
		return nil
	elseif self.potionAttrib:defaultAction() == J.Potion.AC_DRINK then
		return Food.AC_EAT
	else
		return self.potionAttrib:defaultAction()
	end
end

function Blandfruit:execute(hero: any, action: string?)
	if action == J.Potion.AC_CHOOSE then
		J.GameScene.show(Class.make(J.WndUseItem, nil, self))
		return
	end

	if action == Food.AC_EAT and self.potionAttrib == nil then
		J.GLog.w(J.Messages.get(self, "raw"))
		return
	end

	Food.execute(self, hero, action)

	if action == Food.AC_EAT and self.potionAttrib ~= nil then
		self.potionAttrib:apply(hero)
	end
end

function Blandfruit:name(): string
	local Messages = J.Messages
	local p = self.potionAttrib
	if Class.isA(p, J.PotionOfHealing) then
		return Messages.get(self, "sunfruit")
	end
	if Class.isA(p, J.PotionOfStrength) then
		return Messages.get(self, "rotfruit")
	end
	if Class.isA(p, J.PotionOfParalyticGas) then
		return Messages.get(self, "earthfruit")
	end
	if Class.isA(p, J.PotionOfInvisibility) then
		return Messages.get(self, "blindfruit")
	end
	if Class.isA(p, J.PotionOfLiquidFlame) then
		return Messages.get(self, "firefruit")
	end
	if Class.isA(p, J.PotionOfFrost) then
		return Messages.get(self, "icefruit")
	end
	if Class.isA(p, J.PotionOfMindVision) then
		return Messages.get(self, "fadefruit")
	end
	if Class.isA(p, J.PotionOfToxicGas) then
		return Messages.get(self, "sorrowfruit")
	end
	if Class.isA(p, J.PotionOfLevitation) then
		return Messages.get(self, "stormfruit")
	end
	if Class.isA(p, J.PotionOfPurity) then
		return Messages.get(self, "dreamfruit")
	end
	if Class.isA(p, J.PotionOfExperience) then
		return Messages.get(self, "starfruit")
	end
	if Class.isA(p, J.PotionOfHaste) then
		return Messages.get(self, "swiftfruit")
	end
	return Food.name(self)
end

function Blandfruit:desc(): string
	local Messages = J.Messages
	local p = self.potionAttrib
	if p == nil then
		return Food.desc(self)
	else
		local desc = Messages.get(self, "desc_cooked") .. "\n\n"
		if
			Class.isA(p, J.PotionOfFrost)
			or Class.isA(p, J.PotionOfLiquidFlame)
			or Class.isA(p, J.PotionOfToxicGas)
			or Class.isA(p, J.PotionOfParalyticGas)
		then
			desc ..= Messages.get(self, "desc_throw")
		else
			desc ..= Messages.get(self, "desc_eat")
		end
		return desc
	end
end

function Blandfruit:value(): number
	return 20 * self._quantity
end

function Blandfruit:cook(seed: any): any
	return self:imbuePotion(J.Item.newInstance(J.Potion.SeedToPotion.types():get(Class.of(seed))))
end

function Blandfruit:imbuePotion(potion: any): any
	self.potionAttrib = potion
	self.potionAttrib:anonymize()

	self.potionAttrib._image = J.ItemSpriteSheet.BLANDFRUIT or 0

	local p = self.potionAttrib
	if Class.isA(p, J.PotionOfHealing) then
		self.potionGlow = Class.make(J.ItemSprite.Glowing, 0x2EE62E)
	end
	if Class.isA(p, J.PotionOfStrength) then
		self.potionGlow = Class.make(J.ItemSprite.Glowing, 0xCC0022)
	end
	if Class.isA(p, J.PotionOfParalyticGas) then
		self.potionGlow = Class.make(J.ItemSprite.Glowing, 0x67583D)
	end
	if Class.isA(p, J.PotionOfInvisibility) then
		self.potionGlow = Class.make(J.ItemSprite.Glowing, 0xD9D9D9)
	end
	if Class.isA(p, J.PotionOfLiquidFlame) then
		self.potionGlow = Class.make(J.ItemSprite.Glowing, 0xFF7F00)
	end
	if Class.isA(p, J.PotionOfFrost) then
		self.potionGlow = Class.make(J.ItemSprite.Glowing, 0x66B3FF)
	end
	if Class.isA(p, J.PotionOfMindVision) then
		self.potionGlow = Class.make(J.ItemSprite.Glowing, 0x919999)
	end
	if Class.isA(p, J.PotionOfToxicGas) then
		self.potionGlow = Class.make(J.ItemSprite.Glowing, 0xA15CE5)
	end
	if Class.isA(p, J.PotionOfLevitation) then
		self.potionGlow = Class.make(J.ItemSprite.Glowing, 0x1B5F79)
	end
	if Class.isA(p, J.PotionOfPurity) then
		self.potionGlow = Class.make(J.ItemSprite.Glowing, 0xC152AA)
	end
	if Class.isA(p, J.PotionOfExperience) then
		self.potionGlow = Class.make(J.ItemSprite.Glowing, 0x404040)
	end
	if Class.isA(p, J.PotionOfHaste) then
		self.potionGlow = Class.make(J.ItemSprite.Glowing, 0xCCBB00)
	end

	return self
end

Blandfruit.POTIONATTRIB = "potionattrib"

function Blandfruit:onThrow(cell: number)
	local Dungeon = J.Dungeon
	local p = self.potionAttrib
	-- selene: allow(if_same_then_else)
	if Dungeon.level.map[cell] == J.Terrain.WELL or Dungeon.level.pit[cell] then
		Food.onThrow(self, cell)
	elseif
		Class.isA(p, J.PotionOfLiquidFlame)
		or Class.isA(p, J.PotionOfToxicGas)
		or Class.isA(p, J.PotionOfParalyticGas)
		or Class.isA(p, J.PotionOfFrost)
		or Class.isA(p, J.PotionOfLevitation)
		or Class.isA(p, J.PotionOfPurity)
	then
		J.Catalog.countUse(Class.of(self))
		p:shatter(cell)
		Dungeon.level:drop(Class.make(Blandfruit.Chunks), cell).sprite:drop()
	else
		Food.onThrow(self, cell)
	end
end

function Blandfruit:reset()
	Food.reset(self)
	if self.potionAttrib ~= nil then
		self:imbuePotion(self.potionAttrib)
	end
end

function Blandfruit:storeInBundle(bundle: any)
	Food.storeInBundle(self, bundle)
	bundle:put(Blandfruit.POTIONATTRIB, self.potionAttrib)
end

function Blandfruit:restoreFromBundle(bundle: any)
	Food.restoreFromBundle(self, bundle)
	if bundle:contains(Blandfruit.POTIONATTRIB) then
		self:imbuePotion(bundle:get(Blandfruit.POTIONATTRIB))
	end
end

function Blandfruit:glowing(): any
	return self.potionGlow
end

-- ---------- CookFruit ----------

local CookFruit = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.Blandfruit$CookFruit", J.Recipe)
Blandfruit.CookFruit = CookFruit

--also sorts ingredients if it can
function CookFruit:testIngredients(ingredients: any): boolean
	if ingredients:size() ~= 2 then
		return false
	end

	local Seed = J.Plant.Seed
	if Class.isA(ingredients:get(0), Blandfruit) then
		if not Class.isA(ingredients:get(1), Seed) then
			return false
		end
	elseif Class.isA(ingredients:get(0), Seed) then
		if Class.isA(ingredients:get(1), Blandfruit) then
			local temp = ingredients:get(0)
			ingredients:set(0, ingredients:get(1))
			ingredients:set(1, temp)
		else
			return false
		end
	else
		return false
	end

	local fruit = ingredients:get(0)
	local seed = ingredients:get(1)

	if fruit:quantity() >= 1 and fruit.potionAttrib == nil and seed:quantity() >= 1 then
		return true
	end

	return false
end

function CookFruit:cost(_ingredients: any): number
	return 2
end

function CookFruit:brew(ingredients: any): any
	if not self:testIngredients(ingredients) then
		return nil
	end

	ingredients:get(0):quantity(ingredients:get(0):quantity() - 1)
	ingredients:get(1):quantity(ingredients:get(1):quantity() - 1)

	return Class.make(Blandfruit):cook(ingredients:get(1))
end

function CookFruit:sampleOutput(ingredients: any): any
	if not self:testIngredients(ingredients) then
		return nil
	end

	return Class.make(Blandfruit):cook(ingredients:get(1))
end

local Chunks = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.Blandfruit$Chunks", Food)
Blandfruit.Chunks = Chunks

function Chunks:init()
	Food.init(self)
	self.stackable = true
	self._image = J.ItemSpriteSheet.BLAND_CHUNKS or 0

	self.energy = J.Hunger.STARVING

	self.bones = true
end

return Blandfruit
