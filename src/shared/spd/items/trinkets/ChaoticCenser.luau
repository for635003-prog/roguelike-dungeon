-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/ChaoticCenser.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- averageTurnsUntilGas() and averageTurnsUntilGas(level) are one function: no level is the held
-- trinket's. The private static produceGas is a module local.
--
-- The gas tables are HashMaps keyed by Class: Java iterates them in identity-hash order, which no
-- run repeats; here they keep insertion order (docs/PORTING.md section 4), and are made on first
-- use since they name the blob classes.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Trinket = J.Trinket
local ChaoticCenser = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.ChaoticCenser", Trinket)

function ChaoticCenser:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.CHAOTIC_CENSER or 0
end

function ChaoticCenser:upgradeEnergyCost(): number
	--6 -> 6(12) -> 8(20) -> 10(30)
	return 6 + 2 * self:level()
end

function ChaoticCenser:statsDesc(): string
	local Messages = J.Messages
	if self:isIdentified() then
		return Messages.get(self, "stats_desc", ChaoticCenser.averageTurnsUntilGas(self:buffedLvl()))
	else
		return Messages.get(self, "stats_desc", ChaoticCenser.averageTurnsUntilGas(0))
	end
end

function ChaoticCenser.averageTurnsUntilGas(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(ChaoticCenser)
	end
	if (level :: number) <= -1 then
		return -1
	else
		return 300 // ((level :: number) + 1)
	end
end

local produceGas: (target: any) -> boolean

-- ---------- CenserGasTracker ----------

local Buff = J.Buff
local CenserGasTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.ChaoticCenser$CenserGasTracker", Buff)
ChaoticCenser.CenserGasTracker = CenserGasTracker

function CenserGasTracker:init()
	Buff.init(self)
	self.left = Jm.INT_MAX
	self.safeAreaDelay = 100
end

function CenserGasTracker:act(): boolean
	local Random = J.Random
	local avgTurns = ChaoticCenser.averageTurnsUntilGas()

	if avgTurns == -1 then
		self:spend(Random.NormalIntRange(1, 5))
		return true
	elseif self.left > f32(avgTurns * f32(1.2)) then
		self.left = Random.IntRange(Jm.toInt(f32(avgTurns * f32(0.833))), Jm.toInt(f32(avgTurns * f32(1.2))))
	end

	if self.left <= 0 then
		local TargetHealthIndicator = J.TargetHealthIndicator
		if TargetHealthIndicator.instance ~= nil and TargetHealthIndicator.instance:isVisible() then
			local target = TargetHealthIndicator.instance:target()

			if
				target ~= nil
				and target:isActive()
				and target.alignment == J.Char.Alignment.ENEMY
				and (not Class.isA(target, J.Mob) or target.state ~= target.PASSIVE)
			then
				if produceGas(target) then
					J.Sample.INSTANCE:play(J.Assets.Sounds.GAS, f32(0.5))
					J.Dungeon.hero:interrupt()
					self.left += Random.IntRange(Jm.toInt(f32(avgTurns * f32(0.9))), Jm.toInt(f32(avgTurns * f32(1.1))))
				end
			end
		end
	end

	--buff ticks an average of every 3 turns
	local delay = Random.NormalIntRange(1, 3)
	self:spend(delay)
	self.left = Jm.toInt(math.max(self.left - delay, f32(-avgTurns / 3)))

	return true
end

local LEFT = "left"

function CenserGasTracker:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
end

function CenserGasTracker:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	if bundle:contains(LEFT) then
		self.left = bundle:getInt(LEFT)
	end
end

-- ---------- the static tables ----------

local GAS_CAT_CHANCES = J.JArray.new(4, nil)
GAS_CAT_CHANCES[0] = J.JArray.of(80, 10, 10)
GAS_CAT_CHANCES[1] = J.JArray.of(67, 13, 20)
GAS_CAT_CHANCES[2] = J.JArray.of(54, 16, 30)
GAS_CAT_CHANCES[3] = J.JArray.of(40, 20, 40)

local COMMON_GASSES: any = nil
local UNCOMMON_GASSES: any = nil
local RARE_GASSES: any = nil

local function gasses(): (any, any, any)
	if COMMON_GASSES == nil then
		COMMON_GASSES = Class.make(J.HashMap)
		COMMON_GASSES:put(J.ToxicGas, 300)
		COMMON_GASSES:put(J.ConfusionGas, 300)
		COMMON_GASSES:put(J.StenchGas, 200)

		--all non-harmful, don't scale as well as rares
		UNCOMMON_GASSES = Class.make(J.HashMap)
		UNCOMMON_GASSES:put(J.StormCloud, 300)
		UNCOMMON_GASSES:put(J.SmokeScreen, 300)
		UNCOMMON_GASSES:put(J.Regrowth, 200)

		RARE_GASSES = Class.make(J.HashMap)
		RARE_GASSES:put(J.Inferno, 300)
		RARE_GASSES:put(J.Blizzard, 300)
		RARE_GASSES:put(J.CorrosiveGas, 200)
	end
	return COMMON_GASSES, UNCOMMON_GASSES, RARE_GASSES
end
ChaoticCenser.gasses = gasses

local MISSILE_VFX: any = nil

-- the bolt for a gas (the original's static MISSILE_VFX map, made on first use)
local function missileVfx(gasType: any): any
	if MISSILE_VFX == nil then
		local MagicMissile, Speck = J.MagicMissile, J.Speck
		MISSILE_VFX = Class.make(J.HashMap)
		MISSILE_VFX:put(J.ToxicGas, MagicMissile.SPECK + Speck.TOXIC)
		MISSILE_VFX:put(J.ConfusionGas, MagicMissile.SPECK + Speck.CONFUSION)
		MISSILE_VFX:put(J.Regrowth, MagicMissile.FOLIAGE)
		MISSILE_VFX:put(J.StormCloud, MagicMissile.SPECK + Speck.STORM)
		MISSILE_VFX:put(J.SmokeScreen, MagicMissile.SPECK + Speck.SMOKE)
		MISSILE_VFX:put(J.StenchGas, MagicMissile.SPECK + Speck.STENCH)
		MISSILE_VFX:put(J.Inferno, MagicMissile.SPECK + Speck.INFERNO)
		MISSILE_VFX:put(J.Blizzard, MagicMissile.SPECK + Speck.BLIZZARD)
		MISSILE_VFX:put(J.CorrosiveGas, MagicMissile.SPECK + Speck.CORROSION)
	end
	return MISSILE_VFX:get(gasType)
end

-- ---------- produceGas ----------

produceGas = function(target: any): boolean
	local Dungeon = J.Dungeon
	local Random = J.Random
	local PathFinder = J.PathFinder
	local level = Trinket.trinketLevel(ChaoticCenser)

	if level < 0 or level > 3 then
		return false
	end

	local common, uncommon, rare = gasses()
	local gasToSpawn
	local gasQuantity
	local cat = Random.chances(GAS_CAT_CHANCES[level])
	if cat == 1 then
		gasToSpawn = Random.element(uncommon:keySet())
		gasQuantity = uncommon:get(gasToSpawn)
	elseif cat == 2 then
		gasToSpawn = Random.element(rare:keySet())
		gasQuantity = rare:get(gasToSpawn)
	else -- case 0: default:
		repeat
			gasToSpawn = Random.element(common:keySet())
		until not (not J.Regeneration.regenOn() and gasToSpawn == J.Regrowth)
		gasQuantity = common:get(gasToSpawn)
	end

	local candidateCells = Class.make(J.HashMap)
	PathFinder.buildDistanceMap(Dungeon.hero.pos, J.BArray.not_(Dungeon.level.solid, nil), 6)

	--spawn gas in a random visible cell 2-6 tiles away
	for i = 0, Dungeon.level:length() - 1 do
		if Dungeon.level.heroFOV[i] and PathFinder.distance[i] < Jm.INT_MAX then
			if PathFinder.distance[i] >= 2 and PathFinder.distance[i] <= 6 then
				candidateCells:put(i, 0)
			end
		end
	end

	--strongly prefer cells closer to target
	local targetpos = target.pos
	if Dungeon.level:trueDistance(target.pos, Dungeon.hero.pos) >= 4 then
		--if target is a distance from the hero, aim in front of them instead
		for _, i in PathFinder.NEIGHBOURS8 do
			while
				not Dungeon.level.solid[target.pos + i]
				and Dungeon.level:trueDistance(target.pos + i, Dungeon.hero.pos)
					< Dungeon.level:trueDistance(targetpos, Dungeon.hero.pos)
			do
				targetpos = target.pos + i
			end
		end
	end
	local closest = 100
	for _, cell in candidateCells:keySet() do
		local dist = Dungeon.level:distance(cell, targetpos)
		if dist < closest then
			closest = dist
		end
	end
	for _, cell in candidateCells:keySet() do
		local dist = Dungeon.level:distance(cell, targetpos)
		if dist - closest == 0 then
			candidateCells:put(cell, 8)
		elseif dist - closest <= 1 then
			candidateCells:put(cell, 1)
		else
			candidateCells:put(cell, 0)
		end
	end

	if not candidateCells:isEmpty() then
		local targetCell = Random.chancesMap(candidateCells)
		if targetCell ~= nil then
			J.Buff
				.affect(Dungeon.hero, ChaoticCenser.GasSpewer, Dungeon.hero:cooldown())
				:set(targetCell, gasToSpawn, Jm.toInt(gasQuantity))
			local Messages = J.Messages
			J.GLog.w(Messages.get(ChaoticCenser, "spew", Messages.titleCase(Messages.get(gasToSpawn, "name"))))
			if target.sprite ~= nil and target.sprite.parent ~= nil then
				J.GameScene.targetedCell(targetCell, Dungeon.hero:cooldown())
			end
			return true
		end
	end

	return false
end
ChaoticCenser.produceGas = produceGas

-- ---------- GasSpewer ----------

local FlavourBuff = J.FlavourBuff
local GasSpewer =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.ChaoticCenser$GasSpewer", FlavourBuff)
ChaoticCenser.GasSpewer = GasSpewer

function GasSpewer:init()
	FlavourBuff.init(self)
	self.targetCell = 0

	self.depth = 0
	self.branch = 0

	self.gasType = nil
	self.gasQuantity = 0
end

function GasSpewer:set(targetCell: number, gasType: any, gasQuantity: number)
	local Dungeon = J.Dungeon
	self.targetCell = targetCell

	self.depth = Dungeon.depth
	self.branch = Dungeon.branch

	self.gasType = gasType
	self.gasQuantity = gasQuantity
end

function GasSpewer:act(): boolean
	local Dungeon = J.Dungeon
	if self.depth == Dungeon.depth and self.branch == Dungeon.branch then
		J.GameScene.add(J.Blob.seed(self.targetCell, self.gasQuantity, self.gasType))

		--corrosion starts at the same level as potion of corrosive gas
		if self.gasType == J.CorrosiveGas then
			Dungeon.level.blobs:get(J.CorrosiveGas):setStrength(2 + Dungeon.scalingDepth() // 5, ChaoticCenser)
		end

		local sprite = Dungeon.hero.sprite
		J.MagicMissile.boltFromChar(
			if sprite ~= nil then sprite.parent else nil,
			missileVfx(self.gasType),
			sprite,
			self.targetCell,
			nil
		)
		J.Sample.INSTANCE:play(J.Assets.Sounds.GAS)
	end

	self:detach()
	return true
end

local CELL = "cell"
local DEPTH = "depth"
local BRANCH = "branch"
local GAS_TYPE = "gas_type"
local GAS_QUANTITY = "gas_quantity"

function GasSpewer:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(CELL, self.targetCell)
	bundle:put(DEPTH, self.depth)
	bundle:put(BRANCH, self.branch)
	bundle:put(GAS_TYPE, self.gasType)
	bundle:put(GAS_QUANTITY, self.gasQuantity)
end

function GasSpewer:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.targetCell = bundle:getInt(CELL)
	self.depth = bundle:getInt(DEPTH)
	self.branch = bundle:getInt(BRANCH)
	self.gasType = bundle:getClass(GAS_TYPE)
	self.gasQuantity = bundle:getInt(GAS_QUANTITY)
end

return ChaoticCenser
