-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/WandOfCorruption.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- MINOR_DEBUFFS and MAJOR_DEBUFFS name buff classes, so they are filled on first use by
-- `debuffTables()` (docs/PORTING.md section 9). They are HashMaps keyed by class: Java iterates
-- them in identity-hash order, which no two runs share; here in insertion order (section 4), so
-- which debuff a draw names can differ from a given run of the original, while the draw itself is
-- the same.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Wand = J.Wand
local WandOfCorruption = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfCorruption", Wand)

--Note that some debuffs here have a 0% chance to be applied.
-- This is because the wand of corruption considers them to be a certain level of harmful
-- for the purposes of reducing resistance, but does not actually apply them itself

local MINOR_DEBUFF_WEAKEN = f32(1 / 4)
local MAJOR_DEBUFF_WEAKEN = f32(1 / 2)

local MINOR_DEBUFFS: any = nil
local MAJOR_DEBUFFS: any = nil

local function debuffTables(): (any, any)
	if MINOR_DEBUFFS == nil then
		local minor = Class.make(J.HashMap)
		minor:put(J.Weakness, 2)
		minor:put(J.Vulnerable, 2)
		minor:put(J.Cripple, 1)
		minor:put(J.Blindness, 1)
		minor:put(J.Terror, 1)

		minor:put(J.Chill, 0)
		minor:put(J.Ooze, 0)
		minor:put(J.Roots, 0)
		minor:put(J.Vertigo, 0)
		minor:put(J.Drowsy, 0)
		minor:put(J.Bleeding, 0)
		minor:put(J.Burning, 0)
		minor:put(J.Poison, 0)

		local major = Class.make(J.HashMap)
		major:put(J.Amok, 3)
		major:put(J.Slow, 2)
		major:put(J.Hex, 2)
		major:put(J.Paralysis, 1)

		major:put(J.Daze, 0)
		major:put(J.Dread, 0)
		major:put(J.Charm, 0)
		major:put(J.MagicalSleep, 0)
		major:put(J.SoulMark, 0)
		major:put(J.get("spd/actors/buffs/Corrosion"), 0)
		major:put(J.Frost, 0)
		major:put(J.Doom, 0)

		MINOR_DEBUFFS, MAJOR_DEBUFFS = minor, major
	end
	return MINOR_DEBUFFS, MAJOR_DEBUFFS
end
WandOfCorruption.debuffTables = debuffTables

function WandOfCorruption:init()
	Wand.init(self)
	self._image = J.ItemSpriteSheet.WAND_CORRUPTION
end

function WandOfCorruption:onZap(bolt: any)
	local Dungeon = J.Dungeon
	local Buff = J.Buff
	local ch = J.Actor.findChar(bolt.collisionPos)
	local minor, major = debuffTables()

	if ch ~= nil then
		if not Class.isA(ch, J.Mob) then
			return
		end

		local enemy = ch

		if Class.isA(enemy, J.DwarfKing) then
			J.Statistics.qualifiedForBossChallengeBadge = false
		end

		local corruptingPower = f32(3 + f32(self:buffedLvl() / f32(3)))

		--base enemy resistance is usually based on their exp, but in special cases it is based on other criteria
		local enemyResist
		local AscensionChallenge = J.AscensionChallenge
		if Class.isA(ch, J.Mimic) or Class.isA(ch, J.Statue) then
			enemyResist = 1 + Dungeon.depth
		elseif Class.isA(ch, J.Piranha) or Class.isA(ch, J.Bee) then
			enemyResist = f32(1 + f32(Dungeon.depth / f32(2)))
		elseif Class.isA(ch, J.Wraith) then
			--divide by 5 as wraiths are always at full HP and are therefore ~5x harder to corrupt
			enemyResist = f32(f32(1 + f32(Dungeon.scalingDepth() / f32(4))) / 5)
		elseif Class.isA(ch, J.Swarm) then
			--child swarms don't give exp, so we force this here.
			enemyResist = f32(1 + AscensionChallenge.AscensionCorruptResist(enemy))
			if enemyResist == 1 then
				enemyResist = 1 + 3
			end
		else
			enemyResist = f32(1 + AscensionChallenge.AscensionCorruptResist(enemy))
		end

		--100% health: 5x resist   75%: 3.25x resist   50%: 2x resist   25%: 1.25x resist
		enemyResist = f32(enemyResist * (1 + 4 * f32(enemy.HP / f32(enemy.HT)) ^ 2))

		--debuffs placed on the enemy reduce their resistance
		for _, buff in enemy:buffs() do
			-- selene: allow(if_same_then_else)
			if major:containsKey(Class.of(buff)) then
				enemyResist = f32(enemyResist * f32(1 - MAJOR_DEBUFF_WEAKEN))
			elseif minor:containsKey(Class.of(buff)) then
				enemyResist = f32(enemyResist * f32(1 - MINOR_DEBUFF_WEAKEN))
			elseif buff.type == Buff.buffType.NEGATIVE then
				enemyResist = f32(enemyResist * f32(1 - MINOR_DEBUFF_WEAKEN))
			end
		end

		--cannot re-corrupt or doom an enemy, so give them a major debuff instead
		if enemy:buff(J.Corruption) ~= nil or enemy:buff(J.Doom) ~= nil then
			corruptingPower = f32(enemyResist - f32(0.001))
		end

		if corruptingPower > enemyResist then
			self:corruptEnemy(enemy)
		else
			local debuffChance = f32(corruptingPower / enemyResist)
			if J.Random.Float() < debuffChance then
				self:debuffEnemy(enemy, major)
			else
				self:debuffEnemy(enemy, minor)
			end
		end

		self:wandProc(ch, self:chargesPerCast())
		J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_MAGIC, 1, f32(f32(0.8) * J.Random.Float(f32(0.87), f32(1.15))))
	else
		Dungeon.level:pressCell(bolt.collisionPos)
	end
end

function WandOfCorruption:debuffEnemy(enemy: any, category: any)
	local minor, major = debuffTables()
	--do not consider buffs which are already assigned, or that the enemy is immune to.
	local debuffs = Class.make(J.HashMap, category)
	for _, existing in enemy:buffs() do
		if debuffs:containsKey(Class.of(existing)) then
			debuffs:put(Class.of(existing), 0)
		end
	end
	for _, toAssign in debuffs:keySet() do
		if debuffs:get(toAssign) > 0 and enemy:isImmune(toAssign) then
			debuffs:put(toAssign, 0)
		end
	end

	--all buffs with a > 0 chance are flavor buffs
	local debuffCls = J.Random.chancesMap(debuffs)

	if debuffCls ~= nil then
		J.Buff.append(enemy, debuffCls, 6 + self:buffedLvl() * 3)
	else
		--if no debuff can be applied (all are present), then go up one tier
		if category == minor then
			self:debuffEnemy(enemy, major)
		elseif category == major then
			self:corruptEnemy(enemy)
		end
	end
end

function WandOfCorruption:corruptEnemy(enemy: any)
	local Corruption = J.Corruption
	--cannot re-corrupt or doom an enemy, so give them a major debuff instead
	if enemy:buff(Corruption) ~= nil or enemy:buff(J.Doom) ~= nil then
		J.GLog.w(J.Messages.get(self, "already_corrupted"))
		return
	end

	if not enemy:isImmune(Corruption) then
		Corruption.corruptionHeal(enemy)

		J.AllyBuff.affectAndLoot(enemy, J.Item.curUser, Corruption)
	else
		J.Buff.affect(enemy, J.Doom)
	end
end

function WandOfCorruption:onHit(_staff: any, attacker: any, defender: any, _damage: number)
	local level = math.max(0, self:buffedLvl())

	-- lvl 0 - 16%
	-- lvl 1 - 28.5%
	-- lvl 2 - 37.5%
	local procChance = f32(f32(f32(level + 1) / f32(level + 6)) * Wand.procChanceMultiplier(attacker))
	if J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		J.Buff.prolong(defender, J.Amok, Jm.round(f32((4 + level * 2) * powerMulti)))
	end
end

function WandOfCorruption:upgradeStat1(level: number): string?
	return J.Messages.decimalFormat("#.##", f32(3 + f32(level / f32(3))))
end

function WandOfCorruption:upgradeStat2(level: number): string?
	return tostring(6 + 3 * level)
end

function WandOfCorruption:fx(bolt: any, callback: () -> ())
	local curUser = J.Item.curUser
	local MagicMissile = J.MagicMissile
	MagicMissile.boltFromChar(curUser.sprite.parent, MagicMissile.SHADOW, curUser.sprite, bolt.collisionPos, callback)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function WandOfCorruption:staffFx(particle: any)
	particle:color(0)
	particle.am = f32(0.6)
	particle:setLifespan(2)
	particle.speed:set(0, 5)
	particle:setSize(f32(0.5), 2)
	particle:shuffleXY(1)
end

return WandOfCorruption
