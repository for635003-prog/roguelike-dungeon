-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/AllyBuff.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- generic class for buffs which convert an enemy into an ally There is a decent amount of logic
-- that ties into this, which is why it has its own abstract class
--
-- Abstract in Java.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Buff = J.Buff
local AllyBuff = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.AllyBuff", Buff)

function AllyBuff:init()
	Buff.init(self)
	self.revivePersists = true
end

function AllyBuff:attachTo(target: any): boolean
	if Buff.attachTo(self, target) then
		target.alignment = J.Char.Alignment.ALLY
		if target:buff(J.PinCushion) ~= nil then
			target:buff(J.PinCushion):detach()
		end
		return true
	else
		return false
	end
end

--for when applying an ally buff should also cause that enemy to give exp/loot as if they had died
--consider that chars with the ally alignment do not drop items or award exp on death
function AllyBuff.affectAndLoot(enemy: any, hero: any, buffCls: any)
	local wasEnemy = enemy.alignment == J.Char.Alignment.ENEMY or Class.isA(enemy, J.Mimic)

	Buff.affect(enemy, buffCls)

	if enemy:buff(buffCls) ~= nil and wasEnemy then
		enemy:rollToDropLoot()

		local Statistics = J.Statistics
		Statistics.enemiesSlain += 1
		J.Badges.validateMonstersSlain()
		Statistics.qualifiedForNoKilling = false
		J.Bestiary.setSeen(Class.of(enemy))
		J.Bestiary.countEncounter(Class.of(enemy))

		J.AscensionChallenge.processEnemyKill(enemy)

		local exp = if hero.lvl <= enemy.maxLvl then enemy.EXP else 0
		if exp > 0 then
			hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(exp), J.FloatingText.EXPERIENCE)
		end
		hero:earnExp(exp, Class.of(enemy))

		if hero.subClass == J.HeroSubClass.MONK then
			Buff.affect(hero, J.MonkEnergy):gainEnergy(enemy)
		end
	end
end

return AllyBuff
