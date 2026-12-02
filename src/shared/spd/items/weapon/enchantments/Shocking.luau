-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Shocking.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Enchantment = J.Weapon.Enchantment
local Shocking = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Shocking", Enchantment)

local WHITE: any = nil

function Shocking:init()
	self.affected = Class.make(J.ArrayList)
	self.arcs = Class.make(J.ArrayList)
end

function Shocking:proc(weapon: any, attacker: any, defender: any, damage: number): number
	local _level = math.max(0, weapon:buffedLvl())

	-- flat 33% proc chance, effect scales with level via damage dealt
	local procChance = f32(f32(1 / 3) * self:procChanceMultiplier(attacker))
	if J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		self.affected:clear()
		self.arcs:clear()

		Shocking.arc(attacker, defender, 2, self.affected, self.arcs)

		self.affected:remove(defender) --defender isn't hurt by lightning
		for _, ch in self.affected do
			if ch.alignment ~= attacker.alignment then
				ch:damage(Jm.round(f32(f32(damage * f32(0.5)) * powerMulti)), self)
			end
		end

		attacker.sprite.parent:addToFront(Class.make(J.Lightning, self.arcs, nil))
		J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
	end

	return damage
end

function Shocking:glowing(): any
	if WHITE == nil then
		WHITE = Class.make(J.ItemSprite.Glowing, 0xFFFFFF, f32(0.5))
	end
	return WHITE
end

function Shocking.arc(attacker: any, defender: any, dist: number, affected: any, arcs: any)
	defender.sprite:centerEmitter():burst(J.SparkParticle.FACTORY, 3)
	defender.sprite:flash()

	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	local Actor = J.Actor
	local hitThisArc = Class.make(J.ArrayList)
	PathFinder.buildDistanceMap(defender.pos, J.BArray.not_(Dungeon.level.solid, nil), dist)
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < Jm.INT_MAX then
			local n = Actor.findChar(i)
			if n ~= nil and n ~= attacker and not affected:contains(n) then
				hitThisArc:add(n)
			end
		end
	end

	affected:addAll(hitThisArc)
	for _, hit in hitThisArc do
		arcs:add(Class.make(J.Lightning.Arc, defender.sprite:center(), hit.sprite:center()))
		Shocking.arc(attacker, hit, if Dungeon.level.water[hit.pos] and not hit.flying then 2 else 1, affected, arcs)
	end
end

return Shocking
