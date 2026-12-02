-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/ArmoredBrute.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested ArmoredRage (ArmoredBrute.ArmoredRage, a Brute.BruteRage).
-- Checked against the compiled original by tests/spec/caves_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Brute = J.Brute
local ArmoredBrute = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.ArmoredBrute", Brute)

function ArmoredBrute:init()
	Brute.init(self)
	self.spriteClass = J.ShieldedSprite

	--see rollToDropLoot
	self.loot = J.Generator.Category.ARMOR
	self._lootChance = 1
end

function ArmoredBrute:damageRoll(): number
	local Random = J.Random
	return if self:buff(ArmoredBrute.ArmoredRage) ~= nil
		then Random.NormalIntRange(15, 40)
		else Random.NormalIntRange(5, 25)
end

function ArmoredBrute:drRoll(): number
	return Brute.drRoll(self) + 4 --4-12 DR total
end

function ArmoredBrute:triggerEnrage()
	local CharSprite = J.CharSprite
	J.Buff.affect(self, ArmoredBrute.ArmoredRage):setShield(self.HT // 2 + 1)
	self.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(self.HT // 2), J.FloatingText.SHIELDING)
	if J.Dungeon.level.heroFOV[self.pos] then
		self.sprite:showStatus(CharSprite.WARNING, J.Messages.get(self, "enraged"))
	end
	self:spend(J.Actor.TICK)
	self.hasRaged = true
end

function ArmoredBrute:createLoot(): any
	if J.Random.Int(4) == 0 then
		return Class.make(J.PlateArmor):random()
	end
	return Class.make(J.ScaleArmor):random()
end

-- ---------- ArmoredBrute.ArmoredRage (public static, a Brute.BruteRage) ----------

--similar to regular brute rate, but deteriorates much slower. 60 turns to death total.
local ArmoredRage =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.ArmoredBrute$ArmoredRage", Brute.BruteRage)
ArmoredBrute.ArmoredRage = ArmoredRage

function ArmoredRage:act(): boolean
	if self.target.HP > 0 then
		self:detach()
		return true
	end

	self:absorbDamage(Jm.round(J.AscensionChallenge.statModifier(self.target)))

	if self:shielding() <= 0 then
		self.target:die(nil)
	end

	self:spend(3 * J.Actor.TICK)

	return true
end

return ArmoredBrute
