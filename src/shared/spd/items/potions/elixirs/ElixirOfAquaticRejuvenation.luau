-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/elixirs/ElixirOfAquaticRejuvenation.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested buff is ElixirOfAquaticRejuvenation.AquaHealing.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Elixir = J.Elixir
local ElixirOfAquaticRejuvenation =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfAquaticRejuvenation", Elixir)

function ElixirOfAquaticRejuvenation:init()
	Elixir.init(self)
	self._image = J.ItemSpriteSheet.ELIXIR_AQUA
end

function ElixirOfAquaticRejuvenation:apply(hero: any)
	if J.Dungeon.isChallenged(J.Challenges.NO_HEALING) then
		J.PotionOfHealing.pharmacophobiaProc(hero)
	else
		J.Buff.affect(hero, ElixirOfAquaticRejuvenation.AquaHealing):set(Jm.round(f32(hero.HT * f32(1.5))))
	end
end

-- ---------- AquaHealing ----------

local Buff = J.Buff
local AquaHealing = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfAquaticRejuvenation$AquaHealing",
	Buff
)
ElixirOfAquaticRejuvenation.AquaHealing = AquaHealing

function AquaHealing:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE
	self.announced = true

	self.left = 0
end

function AquaHealing:set(amount: number)
	if amount > self.left then
		self.left = amount
	end
end

-- left += duration on an int field: the sum is a float cast back to int
function AquaHealing:extend(duration: number)
	self.left = Jm.toInt(f32(self.left + duration))
end

function AquaHealing:act(): boolean
	local target = self.target
	local Dungeon = J.Dungeon
	if not target.flying and Dungeon.level.water[target.pos] and target.HP < target.HT then
		local healAmt = J.GameMath.gate(1, f32(target.HT / 50), self.left)
		healAmt = math.min(healAmt, target.HT - target.HP)
		if J.Random.Float() < f32(math.fmod(healAmt, 1)) then
			healAmt = math.ceil(healAmt)
		else
			healAmt = math.floor(healAmt)
		end
		target.HP += Jm.toInt(healAmt)
		self.left -= Jm.toInt(healAmt)
		target.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(Jm.toInt(healAmt)), J.FloatingText.HEALING)

		if target.HP >= target.HT then
			target.HP = target.HT
			if Class.isA(target, J.Hero) then
				target.resting = false
			end
		end
	end

	if self.left <= 0 then
		self:detach()
		if Class.isA(target, J.Hero) then
			target.resting = false
		end
	else
		self:spend(J.Actor.TICK)
	end
	return true
end

function AquaHealing:icon(): number
	return J.BuffIndicator.HEALING
end

function AquaHealing:tintIcon(icon: any)
	icon:hardlight(0, 0.75, 0.75)
end

function AquaHealing:iconFadePercent(): number
	local max = Jm.round(f32(self.target.HT * f32(1.5)))
	return math.max(0, f32((max - self.left) / max))
end

function AquaHealing:iconTextDisplay(): string
	return tostring(self.left)
end

function AquaHealing:desc(): string
	return J.Messages.get(self, "desc", self.left)
end

local LEFT = "left"

function AquaHealing:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
end

function AquaHealing:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.left = bundle:getInt(LEFT)
end

-- ---------- Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfAquaticRejuvenation$Recipe",
	SimpleRecipe
)
ElixirOfAquaticRejuvenation.Recipe = Recipe

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.PotionOfHealing, J.GooBlob)
	self.inQuantity = J.JArray.of(1, 1)

	self._cost = 6

	self.output = ElixirOfAquaticRejuvenation
	self.outQuantity = 1
end

function Recipe:brew(ingredients: any): any
	J.Catalog.countUse(J.GooBlob)
	return SimpleRecipe.brew(self, ingredients)
end

return ElixirOfAquaticRejuvenation
