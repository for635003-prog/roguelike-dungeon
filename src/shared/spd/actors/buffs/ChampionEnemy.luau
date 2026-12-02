-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/ChampionEnemy.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Abstract in Java; its static nested classes are fields of it (ChampionEnemy.Blazing ...).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local ChampionEnemy = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.ChampionEnemy", Buff)

local P = "com.shatteredpixel.shatteredpixeldungeon.actors.buffs.ChampionEnemy$"

function ChampionEnemy:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE
	self.revivePersists = true

	self.color = 0
	self.rays = 0

	self._immunities:add(J.AllyBuff)
end

function ChampionEnemy:icon(): number
	return J.BuffIndicator.CORRUPT
end

function ChampionEnemy:tintIcon(icon: any)
	icon:hardlight(self.color)
end

function ChampionEnemy:fx(on: boolean)
	if on then
		self.target.sprite:aura(self.color, self.rays)
	else
		self.target.sprite:clearAura()
	end
end

function ChampionEnemy:onAttackProc(_enemy: any) end

function ChampionEnemy:canAttackWithExtraReach(_enemy: any): boolean
	return false
end

function ChampionEnemy:meleeDamageFactor(): number
	return 1
end

function ChampionEnemy:damageTakenFactor(): number
	return 1
end

function ChampionEnemy:evasionAndAccuracyFactor(): number
	return 1
end

function ChampionEnemy.rollForChampion(m: any)
	local Dungeon = J.Dungeon
	Dungeon.mobsToChampion = f32(Dungeon.mobsToChampion - 1)

	--we roll for a champion enemy even if we aren't spawning one to ensure that
	--mobsToChampion does not affect levelgen RNG (number of calls to Random.Int() is constant)
	local buffCls
	local roll = J.Random.Int(6)
	if roll == 1 then
		buffCls = ChampionEnemy.Projecting
	elseif roll == 2 then
		buffCls = ChampionEnemy.AntiMagic
	elseif roll == 3 then
		buffCls = ChampionEnemy.Giant
	elseif roll == 4 then
		buffCls = ChampionEnemy.Blessed
	elseif roll == 5 then
		buffCls = ChampionEnemy.Growing
	else
		buffCls = ChampionEnemy.Blazing
	end

	if Dungeon.mobsToChampion <= 0 and Dungeon.isChallenged(J.Challenges.CHAMPION_ENEMIES) then
		--we block certain standout enemies on floor <10 from becoming champions
		if Class.isA(m, J.Crab) and Dungeon.scalingDepth() <= 3 then
			return
		end
		if Class.isA(m, J.Thief) and Dungeon.scalingDepth() <= 4 then
			return
		end
		if Class.isA(m, J.Guard) and Dungeon.scalingDepth() <= 7 then
			return
		end
		if Class.isA(m, J.Bat) and Dungeon.scalingDepth() <= 9 then
			return
		end

		Buff.affect(m, buffCls)
		--numbers of mobs until a champion scales from 1/8 to 1/6 as depths increases
		Dungeon.mobsToChampion =
			f32(Dungeon.mobsToChampion + f32(8 - f32(math.min(20, Dungeon.scalingDepth() - 1) / 10)))
		if m.state ~= m.PASSIVE then
			m.state = m.WANDERING
		end
	end
end

-- Projecting and Giant: whether `enemy` can be reached in `reach` steps
local function canReach(self: any, enemy: any, reach: number): boolean
	local Dungeon = J.Dungeon
	if Dungeon.level:distance(self.target.pos, enemy.pos) > reach then
		return false
	else
		local PathFinder = J.PathFinder
		local passable = J.BArray.not_(Dungeon.level.solid, nil)
		for _, ch in J.Actor.chars() do
			--our own tile is always passable
			passable[ch.pos] = ch == self.target
		end
		PathFinder.buildDistanceMap(enemy.pos, passable, reach)

		return PathFinder.distance[self.target.pos] <= reach
	end
end

local Blazing = Class.new(P .. "Blazing", ChampionEnemy)
ChampionEnemy.Blazing = Blazing

function Blazing:init()
	ChampionEnemy.init(self)
	self.color = 0xFF8800
	self.rays = 4

	self._immunities:add(J.Burning)
end

function Blazing:onAttackProc(enemy: any)
	if not J.Dungeon.level.water[enemy.pos] then
		Buff.affect(enemy, J.Burning):reignite(enemy)
	end
end

function Blazing:detach()
	local Dungeon = J.Dungeon
	local target = self.target
	--don't trigger when killed by being knocked into a pit
	if target.flying or not Dungeon.level.pit[target.pos] then
		for _, i in J.PathFinder.NEIGHBOURS9 do
			if not Dungeon.level.solid[target.pos + i] and not Dungeon.level.water[target.pos + i] then
				J.GameScene.add(J.Blob.seed(target.pos + i, 2, J.Fire))
			end
		end
	end
	ChampionEnemy.detach(self)
end

function Blazing:meleeDamageFactor(): number
	return f32(1.25)
end

local Projecting = Class.new(P .. "Projecting", ChampionEnemy)
ChampionEnemy.Projecting = Projecting

function Projecting:init()
	ChampionEnemy.init(self)
	self.color = 0x8800FF
	self.rays = 4
end

function Projecting:meleeDamageFactor(): number
	return f32(1.25)
end

function Projecting:canAttackWithExtraReach(enemy: any): boolean
	return canReach(self, enemy, 4)
end

local AntiMagic = Class.new(P .. "AntiMagic", ChampionEnemy)
ChampionEnemy.AntiMagic = AntiMagic

function AntiMagic:init()
	ChampionEnemy.init(self)
	self.color = 0x00FF00
	self.rays = 5

	-- items.armor.glyphs.AntiMagic.RESISTS
	local glyph = J.AntiMagic
	self._immunities:addAll(glyph.RESISTS)
end

function AntiMagic:damageTakenFactor(): number
	return f32(0.5)
end

--Also makes target large, see Char.properties()
local Giant = Class.new(P .. "Giant", ChampionEnemy)
ChampionEnemy.Giant = Giant

function Giant:init()
	ChampionEnemy.init(self)
	self.color = 0x0088FF
	self.rays = 5
end

function Giant:damageTakenFactor(): number
	return f32(0.25)
end

function Giant:canAttackWithExtraReach(enemy: any): boolean
	return canReach(self, enemy, 2)
end

local Blessed = Class.new(P .. "Blessed", ChampionEnemy)
ChampionEnemy.Blessed = Blessed

function Blessed:init()
	ChampionEnemy.init(self)
	self.color = 0xFFFF00
	self.rays = 6
end

function Blessed:evasionAndAccuracyFactor(): number
	return 4
end

local Growing = Class.new(P .. "Growing", ChampionEnemy)
ChampionEnemy.Growing = Growing

function Growing:init()
	ChampionEnemy.init(self)
	self.color = 0xFF2222 --a little white helps it stick out from background
	self.rays = 6

	self.multiplier = f32(1.19)
end

function Growing:act(): boolean
	self.multiplier = f32(self.multiplier + f32(0.01))
	--4/5/6/7/8 turns at 1.2/1.5/1.83/2.17/2.5, etc.
	self:spend(Jm.round(f32(3 * self.multiplier)))
	return true
end

function Growing:meleeDamageFactor(): number
	return self.multiplier
end

function Growing:damageTakenFactor(): number
	return f32(1 / self.multiplier)
end

function Growing:evasionAndAccuracyFactor(): number
	return self.multiplier
end

function Growing:desc(): string
	return J.Messages.get(
		self,
		"desc",
		Jm.toInt(f32(100 * f32(self.multiplier - 1))),
		Jm.toInt(f32(100 * f32(1 - f32(1 / self.multiplier))))
	)
end

local MULTIPLIER = "multiplier"

function Growing:storeInBundle(bundle: any)
	ChampionEnemy.storeInBundle(self, bundle)
	bundle:put(MULTIPLIER, self.multiplier)
end

function Growing:restoreFromBundle(bundle: any)
	ChampionEnemy.restoreFromBundle(self, bundle)
	self.multiplier = bundle:getFloat(MULTIPLIER)
end

return ChampionEnemy
