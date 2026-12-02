-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/quest/vault/VaultGhoul.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/vault_mobs.spec.luau
-- (tools/oracle/VaultMobsOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Ghoul = J.Ghoul
local VaultGhoul = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultGhoul", Ghoul)

function VaultGhoul:init()
	Ghoul.init(self)
	self:activateSteathGameplayBehaviour()
	self.partnerID = -2 --does not spawn a partner

	--uses base ghoul ACC and EVA

	self.maxLvl = 30
	self.EXP = 0
	self.loot = J.DwarfToken
	self._lootChance = 1
end

function VaultGhoul:act(): boolean
	local Dungeon = J.Dungeon
	if self.state == self.WANDERING or self.state == self.SLEEPING then
		--finds nearby ghouls and is drawn to whatever they're targeting
		-- to simulate normal ghoul behaviour of partners sharing aggro
		for _, m in Dungeon.level.mobs do
			if
				Class.isA(m, VaultGhoul)
				and Dungeon.level:distance(self.pos, m.pos) < 4
				and (m.state == m.INVESTIGATING or m.state == m.HUNTING)
			then
				self:beckon(m.pos)
				break
			end
		end
	end
	return Ghoul.act(self)
end

return VaultGhoul
