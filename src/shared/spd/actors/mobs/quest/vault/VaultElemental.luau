-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/quest/vault/VaultElemental.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class with its nested Fire, Frost and Shock. Checked against the compiled original by
-- tests/spec/vault_mobs.spec.luau (tools/oracle/VaultMobsOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Elemental = J.Elemental
local VaultElemental =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultElemental", Elemental)

function VaultElemental.random(): any
	local roll = J.Random.Float()
	if roll < f32(0.4) then
		return VaultElemental.Fire
	elseif roll < f32(0.8) then
		return VaultElemental.Frost
	else
		return VaultElemental.Shock
	end
end

local function nested(name: string, super: any): any
	local cls =
		Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultElemental$" .. name, super)
	function cls:init()
		super.init(self)
		self:activateSteathGameplayBehaviour()

		--uses base elemental ACC and EVA

		self.maxLvl = 30
		self.EXP = 0
		self.loot = J.DwarfToken
		self._lootChance = 1
	end
	VaultElemental[name] = cls
	return cls
end

nested("Fire", Elemental.FireElemental)
nested("Frost", Elemental.FrostElemental)
nested("Shock", Elemental.ShockElemental)

return VaultElemental
