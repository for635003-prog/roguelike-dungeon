-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Corrupting.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Enchantment = J.Weapon.Enchantment
local Corrupting =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Corrupting", Enchantment)

local BLACK: any = nil

function Corrupting:proc(weapon: any, attacker: any, defender: any, damage: number): number
	local level = math.max(0, weapon:buffedLvl())

	-- lvl 0 - 25%
	-- lvl 1 ~ 28.5%
	-- lvl 2 ~ 32%
	local procChance = f32(f32((level + 5) / (level + 20)) * self:procChanceMultiplier(attacker))
	local Corruption = J.Corruption
	if
		J.Random.Float() < procChance
		and attacker.alignment == J.Char.Alignment.ALLY --enemies cannot inflict corruption
		and not defender:isImmune(Corruption)
		and defender:buff(Corruption) == nil
		and Class.isA(defender, J.Mob)
		and defender:isAlive()
	then
		--we use a tracker so that anything that kills the enemy as part of this attack triggers
		J.Buff.affect(defender, Corrupting.CorruptingTracker).powerMulti = math.max(1, procChance)
	end

	return damage
end

-- ---------- CorruptingTracker ----------

local Buff = J.Buff
local CorruptingTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Corrupting$CorruptingTracker", Buff)
Corrupting.CorruptingTracker = CorruptingTracker

function CorruptingTracker:init()
	Buff.init(self)
	self._actPriority = J.Actor.VFX_PRIO

	self.powerMulti = 1
end

function CorruptingTracker:act(): boolean
	self:detach()
	return true
end

function CorruptingTracker:detach()
	if not self.target:isAlive() then
		local corrupted = J.Multiplicity.duplicate(self.target)

		if corrupted ~= nil then
			self.target.sprite:killAndErase()

			corrupted:timeToNow()
			corrupted.pos = self.target.pos
			J.GameScene.add(corrupted)

			local Corruption = J.Corruption
			Corruption.corruptionHeal(corrupted)
			Buff.affect(corrupted, Corruption)

			if self.powerMulti > f32(1.1) then
				--1 turn of adrenaline for each 20% above 100% proc rate
				Buff.affect(corrupted, J.Adrenaline, Jm.round(f32(5 * f32(self.powerMulti - 1))))
			end
		end
	end
	Buff.detach(self)
end

function Corrupting:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x440066)
	end
	return BLACK
end

return Corrupting
