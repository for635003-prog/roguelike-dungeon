-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/TormentedSpirit.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/vault_mobs.spec.luau
-- (tools/oracle/VaultMobsOracle.java), its cleanse records.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Wraith = J.Wraith
local TormentedSpirit = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.TormentedSpirit", Wraith)

function TormentedSpirit:init()
	Wraith.init(self)
	self.spriteClass = J.TormentedSpiritSprite
end

--50% more damage scaling than regular wraiths
function TormentedSpirit:damageRoll(): number
	return J.Random.NormalIntRange(1 + Jm.idiv(Jm.round(f32(1.5 * self.level)), 2), 2 + Jm.round(f32(1.5 * self.level)))
end

--50% more accuracy (and by extension evasion) scaling than regular wraiths
function TormentedSpirit:attackSkill(_target: any): number
	return 10 + Jm.round(f32(1.5 * self.level))
end

function TormentedSpirit:cleanse()
	local Random, Generator = J.Random, J.Generator
	J.Sample.INSTANCE:play(J.Assets.Sounds.GHOST)
	self:yell(J.Messages.get(self, "thank_you"))

	--50/50 between weapon or armor, always uncursed & enchanted, 50% chance to be +1 if level 0
	local prize
	if Random.Int(2) == 0 then
		prize = Generator.randomWeapon(true)
		prize:enchant()
	else
		prize = Generator.randomArmor()
		prize:inscribe()
	end
	prize.cursed = false
	prize.cursedKnown = true

	if prize:level() == 0 and Random.Int(2) == 0 then
		prize:upgrade()
	end

	J.Dungeon.level:drop(prize, self.pos).sprite:drop()

	self:destroy()
	self.sprite:die()
	self.sprite:tint(1, 1, 1, 1)
	self.sprite:emitter():start(J.ShaftParticle.FACTORY, f32(0.3), 4)
	self.sprite:emitter():start(J.Speck.factory(J.Speck.LIGHT), f32(0.2), 3)
end

return TormentedSpirit
