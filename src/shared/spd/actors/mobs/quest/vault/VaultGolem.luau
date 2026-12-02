-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/quest/vault/VaultGolem.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/vault_mobs.spec.luau
-- (tools/oracle/VaultMobsOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Golem = J.Golem
local VaultGolem = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultGolem", Golem)

function VaultGolem:init()
	Golem.init(self)
	self:activateSteathGameplayBehaviour()

	--uses base golem ACC and EVA

	self.maxLvl = 30
	self.EXP = 0
	self.loot = J.DwarfToken
	self._lootChance = 1
end

function VaultGolem:lootChance(): number
	return 1
end

function VaultGolem:createLoot(): any
	return Class.make(J.DwarfToken)
end

return VaultGolem
