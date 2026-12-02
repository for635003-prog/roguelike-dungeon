-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/quest/vault/VaultShaman.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/vault_mobs.spec.luau
-- (tools/oracle/VaultMobsOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Shaman = J.Shaman
local VaultShaman = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultShaman", Shaman)

function VaultShaman:init()
	Shaman.init(self)
	self:activateSteathGameplayBehaviour()
	self.spriteClass = J.ShamanSprite.Vault

	self._defenseSkill = 18

	self.maxLvl = 30
	self.EXP = 0
	self.loot = J.DwarfToken
	self._lootChance = 1

	self.type = J.Random.Int(5)
end

function VaultShaman:attackSkill(_target: any): number
	return 25
end

function VaultShaman:lootChance(): number
	return 1
end

function VaultShaman:createLoot(): any
	return Class.make(J.DwarfToken)
end

function VaultShaman:debuff(enemy: any)
	local Buff = J.Buff
	if self.type == 0 or self.type == 1 then
		Buff.prolong(enemy, J.Weakness, J.Weakness.DURATION)
	elseif self.type == 2 or self.type == 3 then
		Buff.prolong(enemy, J.Vulnerable, J.Vulnerable.DURATION)
	elseif self.type == 4 then
		Buff.prolong(enemy, J.Hex, J.Hex.DURATION)
	end
end

function VaultShaman:damageRoll(): number
	--buff to melee damage, equal to a brute (no rage), as shamans are otherwise weak in melee
	return J.Random.NormalIntRange(5, 25)
end

function VaultShaman:drRoll(): number
	--buff to DR to help offset high hero HP and bonus dmg from excess str
	return Shaman.drRoll(self) + 5
end

VaultShaman.TYPE = "type"

function VaultShaman:storeInBundle(bundle: any)
	Shaman.storeInBundle(self, bundle)
	bundle:put(VaultShaman.TYPE, self.type)
end

function VaultShaman:restoreFromBundle(bundle: any)
	Shaman.restoreFromBundle(self, bundle)
	self.type = bundle:getInt(VaultShaman.TYPE)
end

return VaultShaman
