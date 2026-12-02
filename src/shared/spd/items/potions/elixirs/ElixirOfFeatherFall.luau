-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/elixirs/ElixirOfFeatherFall.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested buff is ElixirOfFeatherFall.FeatherBuff.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Elixir = J.Elixir
local ElixirOfFeatherFall =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfFeatherFall", Elixir)

-- the private static OUT_QUANTITY of the Recipe
local OUT_QUANTITY = 1

function ElixirOfFeatherFall:init()
	Elixir.init(self)
	self._image = J.ItemSpriteSheet.ELIXIR_FEATHER

	self.talentChance = f32(1 / OUT_QUANTITY)
end

function ElixirOfFeatherFall:apply(hero: any)
	local FeatherBuff = ElixirOfFeatherFall.FeatherBuff
	J.Buff.append(hero, FeatherBuff, FeatherBuff.DURATION)

	local Speck = J.Speck
	hero.sprite:emitter():burst(Speck.factory(Speck.JET), 20)
	J.GLog.p(J.Messages.get(self, "light"))
end

-- ---------- FeatherBuff ----------

local FlavourBuff = J.FlavourBuff
local FeatherBuff = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfFeatherFall$FeatherBuff",
	FlavourBuff
)
ElixirOfFeatherFall.FeatherBuff = FeatherBuff

--does nothing, just waits to be triggered by chasm falling
function FeatherBuff:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

function FeatherBuff:processFall()
	self:spend(-10)
	if self:cooldown() <= 0 then
		self:detach()
	end
end

FeatherBuff.DURATION = 50

function FeatherBuff:icon(): number
	return J.BuffIndicator.LEVITATION
end

function FeatherBuff:tintIcon(icon: any)
	icon:hardlight(1, 2, 1.25)
end

function FeatherBuff:iconFadePercent(): number
	return math.max(0, f32(f32(FeatherBuff.DURATION - self:visualcooldown()) / FeatherBuff.DURATION))
end

-- ---------- Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfFeatherFall$Recipe", SimpleRecipe)
ElixirOfFeatherFall.Recipe = Recipe

Recipe.OUT_QUANTITY = OUT_QUANTITY

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.PotionOfLevitation)
	self.inQuantity = J.JArray.of(1)

	self._cost = 10

	self.output = ElixirOfFeatherFall
	self.outQuantity = OUT_QUANTITY
end

return ElixirOfFeatherFall
