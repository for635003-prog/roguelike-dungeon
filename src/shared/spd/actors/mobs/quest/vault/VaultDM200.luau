-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/quest/vault/VaultDM200.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/vault_mobs.spec.luau
-- (tools/oracle/VaultMobsOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local DM200 = J.DM200
local VaultDM200 = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultDM200", DM200)

function VaultDM200:init()
	DM200.init(self)
	self:activateSteathGameplayBehaviour()
	self.spriteClass = J.DM200Sprite.Vault

	self._defenseSkill = 15

	self.maxLvl = 30
	self.EXP = 0
	self.loot = J.DwarfToken
	self._lootChance = 1
end

function VaultDM200:attackSkill(_target: any): number
	return 28
end

function VaultDM200:lootChance(): number
	return 1
end

function VaultDM200:createLoot(): any
	return Class.make(J.DwarfToken)
end

return VaultDM200
