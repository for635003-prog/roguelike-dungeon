-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/quest/vault/VaultDM100.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/vault_mobs.spec.luau
-- (tools/oracle/VaultMobsOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local DM100 = J.DM100
local VaultDM100 = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultDM100", DM100)

function VaultDM100:init()
	DM100.init(self)
	self:activateSteathGameplayBehaviour()
	self.spriteClass = J.DM100Sprite.Vault

	self._defenseSkill = 18

	self.maxLvl = 30
	self.EXP = 0
	self.loot = J.DwarfToken
	self._lootChance = 1
end

function VaultDM100:attackSkill(_target: any): number
	return 25
end

function VaultDM100:drRoll(): number
	--buff to DR to help offset high hero HP and bonus dmg from excess str
	return DM100.drRoll(self) + 4
end

return VaultDM100
