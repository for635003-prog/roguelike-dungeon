-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Blooming.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).
-- Random.shuffle of a List is Random.shuffleList (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Enchantment = J.Weapon.Enchantment
local Blooming = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Blooming", Enchantment)

local DARK_GREEN: any = nil

local function plantGrass(cell: number): boolean
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local t = Dungeon.level.map[cell]
	if
		(
			t == Terrain.EMPTY
			or t == Terrain.EMPTY_DECO
			or t == Terrain.EMBERS
			or t == Terrain.GRASS
			or t == Terrain.FURROWED_GRASS
		) and Dungeon.level.plants:get(cell) == nil
	then
		local Level = J.Level
		if not J.Regeneration.regenOn() then
			Level.set(cell, Terrain.FURROWED_GRASS)
		else
			Level.set(cell, Terrain.HIGH_GRASS)
		end
		J.GameScene.updateMap(cell)
		J.CellEmitter.get(cell):burst(J.LeafParticle.LEVEL_SPECIFIC, 4)
		return true
	end
	return false
end

function Blooming:proc(weapon: any, attacker: any, defender: any, damage: number): number
	local Random = J.Random
	local level = math.max(0, weapon:buffedLvl())

	-- lvl 0 - 33%
	-- lvl 1 - 50%
	-- lvl 2 - 60%
	local procChance = f32(f32((level + 1) / (level + 3)) * self:procChanceMultiplier(attacker))
	if Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		local plants = f32(f32(f32(1.5) + f32(f32(0.1) * level)) * powerMulti)
		if Random.Float() < math.fmod(plants, 1) then
			plants = math.ceil(plants)
		else
			plants = math.floor(plants)
		end

		if plantGrass(defender.pos) then
			plants -= 1
			if plants <= 0 then
				return damage
			end
		end

		local positions = Class.make(J.ArrayList)
		for _, i in J.PathFinder.NEIGHBOURS8 do
			if defender.pos + i ~= attacker.pos then
				positions:add(defender.pos + i)
			end
		end
		Random.shuffleList(positions)

		--The attacker's position is always lowest priority
		if J.Dungeon.level:adjacent(attacker.pos, defender.pos) then
			positions:add(attacker.pos)
		end

		for _, i in positions do
			if plantGrass(i) then
				plants -= 1
				if plants <= 0 then
					return damage
				end
			end
		end
	end

	return damage
end

function Blooming:glowing(): any
	if DARK_GREEN == nil then
		DARK_GREEN = Class.make(J.ItemSprite.Glowing, 0x008800)
	end
	return DARK_GREEN
end

return Blooming
