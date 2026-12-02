-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/quest/vault/VaultRat.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/vault_mobs.spec.luau
-- (tools/oracle/VaultMobsOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Rat = J.Rat
local VaultRat = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultRat", Rat)

function VaultRat:init()
	Rat.init(self)
	self:activateSteathGameplayBehaviour()

	self._defenseSkill = 18

	self.maxLvl = 30
	self.EXP = 0
	self.loot = J.DwarfToken
	self._lootChance = 1
end

function VaultRat:attackSkill(_target: any): number
	return 24
end

function VaultRat:description(): string
	return J.Messages.get(J.Rat, "desc") .. "\n\n" .. Rat.description(self)
end

return VaultRat
