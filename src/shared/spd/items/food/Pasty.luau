-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/food/Pasty.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each switch on Holiday.getCurrentHoliday() is an if chain ending in the NONE/default branch.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Food = J.Food
local Pasty = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.Pasty", Food)

local function currentHoliday(): any
	return J.Holiday.getCurrentHoliday()
end

-- a constant of Holiday
local function holiday(name: string): any
	return J.Holiday[name]
end

function Pasty:init()
	Food.init(self)
	self:reset()

	self.energy = J.Hunger.STARVING

	self.bones = true
end

function Pasty:reset()
	Food.reset(self)
	local ItemSpriteSheet = J.ItemSpriteSheet
	local h = currentHoliday()
	if h == holiday("LUNAR_NEW_YEAR") then
		self._image = ItemSpriteSheet.STEAMED_FISH or 0
	elseif h == holiday("APRIL_FOOLS") then
		self._image = ItemSpriteSheet.CHOC_AMULET or 0
	elseif h == holiday("EASTER") then
		self._image = ItemSpriteSheet.EASTER_EGG or 0
	elseif h == holiday("PRIDE") then
		self._image = ItemSpriteSheet.RAINBOW_POTION or 0
	elseif h == holiday("SHATTEREDPD_BIRTHDAY") then
		self._image = ItemSpriteSheet.SHATTERED_CAKE or 0
	elseif h == holiday("HALLOWEEN") then
		self._image = ItemSpriteSheet.PUMPKIN_PIE or 0
	elseif h == holiday("PD_BIRTHDAY") then
		self._image = ItemSpriteSheet.VANILLA_CAKE or 0
	elseif h == holiday("WINTER_HOLIDAYS") then
		self._image = ItemSpriteSheet.CANDY_CANE or 0
	elseif h == holiday("NEW_YEARS") then
		self._image = ItemSpriteSheet.SPARKLING_POTION or 0
	else --case NONE: default:
		self._image = ItemSpriteSheet.PASTY or 0
	end
end

function Pasty:eatSFX()
	local h = currentHoliday()
	if h == holiday("PRIDE") or h == holiday("NEW_YEARS") then
		J.Sample.INSTANCE:play(J.Assets.Sounds.DRINK)
		return
	end
	Food.eatSFX(self)
end

function Pasty:satisfy(hero: any)
	local Hunger = J.Hunger
	if currentHoliday() == holiday("LUNAR_NEW_YEAR") then
		--main item only clears 300 hunger on lunar new year...
		self.energy = Hunger.HUNGRY
	end

	Food.satisfy(self, hero)

	local Dungeon = J.Dungeon
	local CharSprite = J.CharSprite
	local FloatingText = J.FloatingText
	local h = currentHoliday()
	if h == holiday("LUNAR_NEW_YEAR") then
		--...but it also awards an extra item that restores 150 hunger
		local left = Class.make(Pasty.FishLeftover)
		if not left:collect() then
			Dungeon.level:drop(left, hero.pos).sprite:drop()
		end
	elseif h == holiday("APRIL_FOOLS") or h == holiday("EASTER") then
		if h == holiday("APRIL_FOOLS") then
			J.Sample.INSTANCE:play(J.Assets.Sounds.MIMIC)
		end
		--falls through to EASTER
		J.ArtifactRecharge.chargeArtifacts(hero, 2)
		J.ScrollOfRecharging.charge(hero)
	elseif h == holiday("PRIDE") then
		local Char = J.Char
		local target = nil

		--charms an adjacent non-boss enemy, prioritizing the one the hero is focusing on
		for _, ch in J.Actor.chars() do
			if
				not Char.hasProp(ch, Char.Property.BOSS)
				and not Char.hasProp(ch, Char.Property.MINIBOSS)
				and ch.alignment == Char.Alignment.ENEMY
				and Dungeon.level:adjacent(hero.pos, ch.pos)
			then
				if target == nil or ch == J.TargetHealthIndicator.instance:target() then
					target = ch
				end
			end
		end

		if target ~= nil then
			J.Buff.affect(target, J.Charm, 5).object = hero:id()
		end
		hero.sprite:emitter():burst(J.RainbowParticle.BURST, 15)
	elseif h == holiday("SHATTEREDPD_BIRTHDAY") or h == holiday("PD_BIRTHDAY") then
		--gives 10% of level in exp, min of 2
		local expToGive = math.max(2, hero:maxExp() // 10)
		hero.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(expToGive), FloatingText.EXPERIENCE)
		hero:earnExp(expToGive, J.PotionOfExperience)
	elseif h == holiday("HALLOWEEN") then
		--heals for 5% max hp, min of 3
		local toHeal = math.max(3, hero.HT // 20)
		hero.HP = math.min(hero.HP + toHeal, hero.HT)
		hero.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(toHeal), FloatingText.HEALING)
	elseif h == holiday("WINTER_HOLIDAYS") then
		hero.belongings:charge(0.5) --2 turns worth
		J.ScrollOfRecharging.charge(hero)
	elseif h == holiday("NEW_YEARS") then
		--shields for 10% of max hp, min of 5
		local toShield = math.max(5, hero.HT // 10)
		J.Buff.affect(hero, J.Barrier):setShield(toShield)
		hero.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(toShield), FloatingText.SHIELDING)
	end
	--default: do nothing extra
end

-- the holiday's message key, or nil for NONE
local function holidayKey(h: any): string?
	for name, key in
		{
			LUNAR_NEW_YEAR = "fish",
			APRIL_FOOLS = "amulet",
			EASTER = "egg",
			PRIDE = "rainbow",
			SHATTEREDPD_BIRTHDAY = "shattered",
			HALLOWEEN = "pie",
			PD_BIRTHDAY = "vanilla",
			WINTER_HOLIDAYS = "cane",
			NEW_YEARS = "sparkling",
		}
	do
		if h ~= nil and h == holiday(name) then
			return key
		end
	end
	return nil
end

function Pasty:name(): string
	local key = holidayKey(currentHoliday())
	if key == nil then --case NONE: default:
		return Food.name(self)
	end
	return J.Messages.get(self, key .. "_name")
end

function Pasty:desc(): string
	local key = holidayKey(currentHoliday())
	if key == nil then --case NONE: default:
		return Food.desc(self)
	end
	return J.Messages.get(self, key .. "_desc")
end

function Pasty:value(): number
	return 20 * self._quantity
end

local FishLeftover = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.Pasty$FishLeftover", Food)
Pasty.FishLeftover = FishLeftover

function FishLeftover:init()
	Food.init(self)
	self._image = J.ItemSpriteSheet.FISH_LEFTOVER or 0
	self.energy = J.Jm.f32(J.Hunger.HUNGRY / 2)
end

function FishLeftover:value(): number
	return 10 * self._quantity
end

return Pasty
