-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/rings/RingOfWealth.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The overloads dropChanceMultiplier(int)/(Char) are one function, told apart by the argument's
-- type (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Ring = J.Ring
local RingOfWealth = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfWealth", Ring)

local Wealth =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfWealth$Wealth", Ring.RingBuff))
RingOfWealth.Wealth = Wealth

function RingOfWealth:init()
	Ring.init(self)
	self.icon = J.ItemSpriteSheet.Icons.RING_WEALTH
	self.buffClass = Wealth

	--*** Various logic for custom Ring of Wealth drops ***
	self.triesToDrop = Jm.FLOAT_MIN
	self.dropsToRare = Jm.INT_MIN
end

--20% more common regular loot from enemies per level
local LOOT_FACTOR = f32(1.2)

-- dropChanceMultiplier(int bonus) and dropChanceMultiplier(Char target)
function RingOfWealth.dropChanceMultiplier(x: any): number
	if type(x) == "number" then
		return f32(math.pow(LOOT_FACTOR, x))
	end
	return RingOfWealth.dropChanceMultiplier(Ring.getBuffedBonus(x, Wealth))
end

function RingOfWealth:buff(): any
	return Class.make(Wealth, self)
end

function RingOfWealth:statsInfo(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	if self:isIdentified() then
		local info = Messages.get(
			self,
			"stats",
			Messages.decimalFormat(
				"#.##",
				f32(100 * f32(RingOfWealth.dropChanceMultiplier(self:soloBuffedBonus()) - 1))
			)
		)

		if self:isEquipped(Dungeon.hero) and self:soloBuffedBonus() ~= self:combinedBuffedBonus(Dungeon.hero) then
			info ..= "\n\n" .. Messages.get(
				self,
				"combined_stats",
				Messages.decimalFormat(
					"#.##",
					f32(100 * f32(RingOfWealth.dropChanceMultiplier(self:combinedBuffedBonus(Dungeon.hero)) - 1))
				)
			)
		end

		return info
	else
		return Messages.get(
			self,
			"typical_stats",
			Messages.decimalFormat("#.##", f32(100 * f32(RingOfWealth.dropChanceMultiplier(1) - 1)))
		)
	end
end

function RingOfWealth:upgradeStat1(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	return J.Messages.decimalFormat("#.##", f32(100 * f32(RingOfWealth.dropChanceMultiplier(level + 1) - 1))) .. "%"
end

local TRIES_TO_DROP = "tries_to_drop"
local DROPS_TO_RARE = "drops_to_rare"

function RingOfWealth:storeInBundle(bundle: any)
	Ring.storeInBundle(self, bundle)
	bundle:put(TRIES_TO_DROP, self.triesToDrop)
	bundle:put(DROPS_TO_RARE, self.dropsToRare)
end

function RingOfWealth:restoreFromBundle(bundle: any)
	Ring.restoreFromBundle(self, bundle)
	self.triesToDrop = bundle:getFloat(TRIES_TO_DROP)
	self.dropsToRare = bundle:getInt(DROPS_TO_RARE)
end

function RingOfWealth.tryForBonusDrop(target: any, tries: number): any
	local bonus = Ring.getBuffedBonus(target, Wealth)

	if bonus <= 0 then
		return nil
	end

	local Buff = J.Buff
	local Random = J.Random
	local Challenges = J.Challenges

	local triesToDrop = target:buff(RingOfWealth.TriesToDropTracker)
	if triesToDrop == nil then
		triesToDrop = Buff.affect(target, RingOfWealth.TriesToDropTracker)
		triesToDrop:countUp(Random.NormalIntRange(0, 20))
	end

	local dropsToEquip = target:buff(RingOfWealth.DropsToEquipTracker)
	if dropsToEquip == nil then
		dropsToEquip = Buff.affect(target, RingOfWealth.DropsToEquipTracker)
		dropsToEquip:countUp(Random.NormalIntRange(5, 10))
	end

	--now handle reward logic
	local drops = Class.make(J.ArrayList)

	triesToDrop:countDown(tries)
	while triesToDrop:count() <= 0 do
		if dropsToEquip:count() <= 0 then
			local equipBonus = 0

			--A second ring of wealth can be at most +1 when calculating wealth bonus for equips
			--This is to prevent using an upgraded wealth to farm another upgraded wealth and
			--using the two to get substantially more upgrade value than intended
			for _, w in target:buffs(Wealth) do
				if w:buffedLvl() > equipBonus then
					equipBonus = w:buffedLvl() + math.min(equipBonus, 2)
				else
					equipBonus += math.min(w:buffedLvl(), 2)
				end
			end

			local i
			repeat
				i = RingOfWealth.genEquipmentDrop(equipBonus - 1)
			until not Challenges.isItemBlocked(i)
			drops:add(i)
			dropsToEquip:countUp(Random.NormalIntRange(5, 10))
		else
			local i
			repeat
				i = RingOfWealth.genConsumableDrop(bonus - 1)
			until not Challenges.isItemBlocked(i)
			drops:add(i)
			dropsToEquip:countDown(1)
		end
		triesToDrop:countUp(Random.NormalIntRange(0, 20))
	end

	return drops
end

--used for visuals
-- 1/2/3 used for low/mid/high tier consumables
-- 3 used for +0-1 equips, 4 used for +2 or higher equips
RingOfWealth.latestDropTier = 0

function RingOfWealth.showFlareForBonusDrop(vis: any)
	if vis == nil or vis.parent == nil then
		return
	end
	local tier = RingOfWealth.latestDropTier
	if tier == 1 then
		Class.make(J.Flare, 6, 20):color(0x00FF00, true):show(vis, 3)
	elseif tier == 2 then
		Class.make(J.Flare, 6, 24):color(0x00AAFF, true):show(vis, f32(3.33))
	elseif tier == 3 then
		Class.make(J.Flare, 6, 28):color(0xAA00FF, true):show(vis, f32(3.67))
	elseif tier == 4 then
		Class.make(J.Flare, 6, 32):color(0xFFAA00, true):show(vis, 4)
	end
	--default: do nothing
	RingOfWealth.latestDropTier = 0
end

-- watabou's Reflection.newInstance of a class named by the original
local function newOf(javaName: string): any
	return J.Item.newInstance(J.Item.classFor("com.shatteredpixel.shatteredpixeldungeon." .. javaName))
end

local genLowValueConsumable, genMidValueConsumable, genHighValueConsumable

function RingOfWealth.genConsumableDrop(level: number): any
	local roll = J.Random.Float()
	--60% chance - 4% per level. Starting from +15: 0%
	if roll < f32(f32(0.6) - f32(f32(0.04) * level)) then
		RingOfWealth.latestDropTier = 1
		return genLowValueConsumable()
	--30% chance + 2% per level. Starting from +15: 60%-2%*(lvl-15)
	elseif roll < f32(f32(0.9) - f32(f32(0.02) * level)) then
		RingOfWealth.latestDropTier = 2
		return genMidValueConsumable()
	--10% chance + 2% per level. Starting from +15: 40%+2%*(lvl-15)
	else
		RingOfWealth.latestDropTier = 3
		return genHighValueConsumable()
	end
end

function genLowValueConsumable(): any
	local Generator = J.Generator
	local r = J.Random.Int(4)
	if r == 1 then
		return Generator.randomUsingDefaults(Generator.Category.STONE)
	elseif r == 2 then
		return Generator.randomUsingDefaults(Generator.Category.POTION)
	elseif r == 3 then
		return Generator.randomUsingDefaults(Generator.Category.SCROLL)
	else --case 0: default:
		local i = Class.make(J.Gold):random()
		return i:quantity(i:quantity() // 2)
	end
end

function genMidValueConsumable(): any
	local Generator = J.Generator
	local Random = J.Random
	local Item = J.Item
	local r = Random.Int(6)
	if r == 1 then
		local i = Generator.randomUsingDefaults(Generator.Category.POTION)
		if not Class.isA(i, J.ExoticPotion) then
			return Item.newInstance(J.ExoticPotion.regToExo:get(Class.of(i)))
		else
			return Item.newInstance(Class.of(i))
		end
	elseif r == 2 then
		local i = Generator.randomUsingDefaults(Generator.Category.SCROLL)
		if not Class.isA(i, J.ExoticScroll) then
			return Item.newInstance(J.ExoticScroll.regToExo:get(Class.of(i)))
		else
			return Item.newInstance(Class.of(i))
		end
	elseif r == 3 then
		return if Random.Int(2) == 0 then Class.make(J.UnstableBrew) else Class.make(J.UnstableSpell)
	elseif r == 4 then
		return Class.make(J.Bomb)
	elseif r == 5 then
		return newOf("items.Honeypot")
	else --case 0: default:
		local i = genLowValueConsumable()
		return i:quantity(i:quantity() * 2)
	end
end

function genHighValueConsumable(): any
	local Random = J.Random
	local r = Random.Int(4)
	if r == 1 then
		return Class.make(J.StoneOfEnchantment)
	elseif r == 2 then
		return if Random.Float() < J.ExoticCrystals.consumableExoticChance()
			then Class.make(J.PotionOfDivineInspiration)
			else Class.make(J.PotionOfExperience)
	elseif r == 3 then
		return if Random.Float() < J.ExoticCrystals.consumableExoticChance()
			then Class.make(J.ScrollOfMetamorphosis)
			else Class.make(J.ScrollOfTransmutation)
	else --case 0: default:
		local i = genMidValueConsumable()
		if Class.isA(i, J.Bomb) then
			return Class.make(J.Bomb.DoubleBomb)
		else
			return i:quantity(i:quantity() * 2)
		end
	end
end

function RingOfWealth.genEquipmentDrop(level: number): any
	local Generator = J.Generator
	local Random = J.Random
	local result
	--each upgrade increases depth used for calculating drops by 1
	local floorset = Jm.idiv(J.Dungeon.depth + level, 5)
	local r = Random.Int(5)
	if r == 2 then
		local a = Generator.randomArmor(floorset)
		if not a:hasGoodGlyph() and Random.Int(10) < level then
			a:inscribe()
		elseif a:hasCurseGlyph() then
			a:inscribe(nil)
		end
		result = a
	elseif r == 3 then
		result = Generator.randomUsingDefaults(Generator.Category.RING)
	elseif r == 4 then
		result = Generator.random(Generator.Category.ARTIFACT)
	else --default: case 0: case 1:
		local w = Generator.randomWeapon(floorset, true)
		if not w:hasGoodEnchant() and Random.Int(10) < level then
			w:enchant()
		elseif w:hasCurseEnchant() then
			w:enchant(nil)
		end
		result = w
	end
	--minimum level is 1/2/3/4/5/6 when ring level is 1/3/5/7/9/11
	if result:isUpgradable() then
		local minLevel = Jm.idiv(level + 1, 2)
		if result:level() < minLevel then
			result:level(minLevel)
		end
	end
	result.cursed = false
	result.cursedKnown = true
	if result:level() >= 2 then
		RingOfWealth.latestDropTier = 4
	else
		RingOfWealth.latestDropTier = 3
	end
	return result
end

local CounterBuff = J.CounterBuff

local TriesToDropTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfWealth$TriesToDropTracker", CounterBuff)
RingOfWealth.TriesToDropTracker = TriesToDropTracker

function TriesToDropTracker:init()
	CounterBuff.init(self)
	self.revivePersists = true
end

local DropsToEquipTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfWealth$DropsToEquipTracker", CounterBuff)
RingOfWealth.DropsToEquipTracker = DropsToEquipTracker

function DropsToEquipTracker:init()
	CounterBuff.init(self)
	self.revivePersists = true
end

return RingOfWealth
