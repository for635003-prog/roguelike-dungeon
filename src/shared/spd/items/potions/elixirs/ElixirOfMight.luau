-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/elixirs/ElixirOfMight.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested buff is ElixirOfMight.HTBoost. Its static boost(int HT) is HTBoost.boostHT(HT); the
-- instance boost() keeps the name (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Elixir = J.Elixir
local ElixirOfMight = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfMight", Elixir)

function ElixirOfMight:init()
	Elixir.init(self)
	self._image = J.ItemSpriteSheet.ELIXIR_MIGHT

	self.unique = true

	self.talentFactor = 2
end

function ElixirOfMight:apply(hero: any)
	self:identify()

	hero._STR += 1
	hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, "1", J.FloatingText.STRENGTH)

	local Buff = J.Buff
	local HTBoost = ElixirOfMight.HTBoost
	Buff.affect(hero, HTBoost):reset()
	local boost = Buff.affect(hero, HTBoost)
	boost:reset()

	hero:updateHT(true)
	J.GLog.p(J.Messages.get(self, "msg", hero:STR()))

	local Badges = J.Badges
	Badges.validateStrengthAttained()
	Badges.validateDuelistUnlock()
end

function ElixirOfMight:desc(): string
	local Dungeon = J.Dungeon
	local ht = if Dungeon.hero ~= nil then Dungeon.hero.HT else 20
	return J.Messages.get(self, "desc", ElixirOfMight.HTBoost.boostHT(ht))
end

-- ---------- Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfMight$Recipe", SimpleRecipe)
ElixirOfMight.Recipe = Recipe

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.PotionOfStrength)
	self.inQuantity = J.JArray.of(1)

	self._cost = 16

	self.output = ElixirOfMight
	self.outQuantity = 1
end

-- ---------- HTBoost ----------

local Buff = J.Buff
local HTBoost = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfMight$HTBoost", Buff)
ElixirOfMight.HTBoost = HTBoost

function HTBoost:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self.left = 0
end

function HTBoost:reset()
	self.left = 5
end

function HTBoost:boost(): number
	return Jm.round(f32(f32(self.left * HTBoost.boostHT(15 + 5 * self.target.lvl)) / 5))
end

-- the static boost(int HT)
function HTBoost.boostHT(HT: number): number
	return Jm.round(f32(4 + f32(HT / 20)))
end

function HTBoost:onLevelUp()
	self.left -= 1
	if self.left <= 0 then
		self:detach()
	end
end

function HTBoost:icon(): number
	return J.BuffIndicator.HEALING
end

function HTBoost:tintIcon(icon: any)
	icon:hardlight(1, 0.5, 0)
end

function HTBoost:iconFadePercent(): number
	return f32(f32(5 - self.left) / 5)
end

function HTBoost:iconTextDisplay(): string
	return tostring(self.left)
end

function HTBoost:desc(): string
	return J.Messages.get(self, "desc", self:boost(), self.left)
end

local LEFT = "left"

function HTBoost:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
end

function HTBoost:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.left = bundle:getInt(LEFT)
end

return ElixirOfMight
