-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/quest/vault/VaultSkeleton.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/vault_mobs.spec.luau
-- (tools/oracle/VaultMobsOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Skeleton = J.Skeleton
local VaultSkeleton =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultSkeleton", Skeleton)

function VaultSkeleton:init()
	Skeleton.init(self)
	self:activateSteathGameplayBehaviour()
	self.spriteClass = J.SkeletonSprite.Vault

	self._defenseSkill = 20

	self.maxLvl = 30
	self.EXP = 0
	self.loot = J.DwarfToken
	self._lootChance = 1
end

function VaultSkeleton:attackSkill(_target: any): number
	return 24
end

function VaultSkeleton:lootChance(): number
	return 1
end

function VaultSkeleton:createLoot(): any
	return Class.make(J.DwarfToken)
end

function VaultSkeleton:drRoll(): number
	--buff to DR to help offset high hero HP and bonus dmg from excess str
	return Skeleton.drRoll(self) + 4
end

return VaultSkeleton
