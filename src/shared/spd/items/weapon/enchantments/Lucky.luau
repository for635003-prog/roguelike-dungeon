-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Lucky.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite). RingOfWealth
-- is another package's and is reached through J. LuckProc's private ringLevel is read by Mob.die
-- through genLoot only.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Enchantment = J.Weapon.Enchantment
local Lucky = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Lucky", Enchantment)

local GREEN: any = nil

function Lucky:proc(weapon: any, attacker: any, defender: any, damage: number): number
	local level = math.max(0, weapon:buffedLvl())

	-- lvl 0 - 10%
	-- lvl 1 ~ 12%
	-- lvl 2 ~ 14%
	local procChance = f32(f32((level + 4) / (level + 40)) * self:procChanceMultiplier(attacker))
	if J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		--default is -5: 80% common, 20% uncommon, 0% rare
		--ring level increases by 1 for each 20% above 100% proc rate
		J.Buff.affect(defender, Lucky.LuckProc).ringLevel = -10 + Jm.round(f32(5 * powerMulti))
	else
		--in rare cases where we attack many times at once (e.g. gladiator fury)
		-- make sure that failed luck procs override prior succeeded ones
		if defender:buff(Lucky.LuckProc) ~= nil then
			defender:buff(Lucky.LuckProc):detach()
		end
	end

	return damage
end

function Lucky.genLoot(): any
	--80% common, 20% uncommon, 0% rare
	return J.RingOfWealth.genConsumableDrop(-5)
end

function Lucky.showFlare(vis: any)
	J.RingOfWealth.showFlareForBonusDrop(vis)
end

function Lucky:glowing(): any
	if GREEN == nil then
		GREEN = Class.make(J.ItemSprite.Glowing, 0x00FF00)
	end
	return GREEN
end

-- ---------- LuckProc ----------

--used to keep track of whether a luck proc is incoming. see Mob.die()
local Buff = J.Buff
local LuckProc = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Lucky$LuckProc", Buff)
Lucky.LuckProc = LuckProc

function LuckProc:init()
	Buff.init(self)
	self.ringLevel = -5
end

function LuckProc:act(): boolean
	self:detach()
	return true
end

function LuckProc:genLoot(): any
	self:detach()
	return J.RingOfWealth.genConsumableDrop(self.ringLevel)
end

return Lucky
