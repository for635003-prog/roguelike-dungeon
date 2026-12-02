-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/duelist/ElementalStrike.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static map effectTypes is keyed by enchantment class (and null) and filled in __clinit. The
-- attack's Callback is a plain function; the private methods are locals taking the ability. The
-- comparators of Collections.sort are plain functions.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local ElementalStrike =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.duelist.ElementalStrike", ArmorAbility)

local FlavourBuff = J.FlavourBuff
local DirectedPowerTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.duelist.ElementalStrike$DirectedPowerTracker",
	FlavourBuff
)
ElementalStrike.DirectedPowerTracker = DirectedPowerTracker

local Buff = J.Buff
local ElementalStrikeLuckyTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.duelist.ElementalStrike$ElementalStrikeLuckyTracker",
	Buff
)
ElementalStrike.ElementalStrikeLuckyTracker = ElementalStrikeLuckyTracker

local CounterBuff = J.CounterBuff
local ElementalStrikeFurrowCounter = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.duelist.ElementalStrike$ElementalStrikeFurrowCounter",
	CounterBuff
)
ElementalStrike.ElementalStrikeFurrowCounter = ElementalStrikeFurrowCounter

--TODO a few duplicates here (curse duplicates are fine)
local effectTypes: any = nil

function ElementalStrike.__clinit()
	local MagicMissile = J.MagicMissile
	effectTypes = Class.make(J.HashMap)
	effectTypes:put(J.Blazing, MagicMissile.FIRE_CONE)
	effectTypes:put(J.Chilling, MagicMissile.FROST_CONE)
	effectTypes:put(J.Kinetic, MagicMissile.FORCE_CONE)
	effectTypes:put(J.Shocking, MagicMissile.SPARK_CONE)
	effectTypes:put(J.Venomous, MagicMissile.POISON_CONE)
	effectTypes:put(J.Blocking, MagicMissile.WARD_CONE)
	effectTypes:put(J.Blooming, MagicMissile.FOLIAGE_CONE)
	effectTypes:put(J.Eldritch, MagicMissile.SHADOW_CONE)
	effectTypes:put(J.Elastic, MagicMissile.FORCE_CONE)
	effectTypes:put(J.Lucky, MagicMissile.RAINBOW_CONE)
	effectTypes:put(J.Projecting, MagicMissile.PURPLE_CONE)
	effectTypes:put(J.Unstable, MagicMissile.RAINBOW_CONE)
	effectTypes:put(J.Vorpal, MagicMissile.BLOOD_CONE)
	effectTypes:put(J.Corrupting, MagicMissile.SHADOW_CONE)
	effectTypes:put(J.Crystal, MagicMissile.SPECK + J.Speck.LIGHT)
	effectTypes:put(J.Grim, MagicMissile.SHADOW_CONE)
	effectTypes:put(J.Vampiric, MagicMissile.BLOOD_CONE)

	effectTypes:put(J.Annoying, MagicMissile.SHADOW_CONE)
	effectTypes:put(J.Displacing, MagicMissile.SHADOW_CONE)
	effectTypes:put(J.Dazzling, MagicMissile.SHADOW_CONE)
	effectTypes:put(J.Explosive, MagicMissile.SHADOW_CONE)
	effectTypes:put(J.Friendly, MagicMissile.SHADOW_CONE)
	effectTypes:put(J.Polarized, MagicMissile.SHADOW_CONE)
	effectTypes:put(J.Pressurized, MagicMissile.SHADOW_CONE)
	effectTypes:put(J.Sacrificial, MagicMissile.SHADOW_CONE)
	effectTypes:put(J.Wayward, MagicMissile.SHADOW_CONE)
	effectTypes:put(J.Wondrous, MagicMissile.SHADOW_CONE)

	effectTypes:put(nil, MagicMissile.MAGIC_MISS_CONE)
end

function ElementalStrike:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 25

	self.storedKineticDamage = 0
	self.oldEnemyPos = 0
end

function ElementalStrike:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function ElementalStrike:targetedPos(_user: any, dst: number): number
	return dst
end

local preAttackEffect, perCellEffect, perCharEffect

function ElementalStrike:activate(armor: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local Talent = J.Talent
	local Ballistica = J.Ballistica
	local Char = J.Char

	armor.charge = f32(armor.charge - self:chargeUse(hero))
	J.Item.updateQuickslot()

	local aim = Class.make(Ballistica, hero.pos, target, Ballistica.WONT_STOP)

	local maxDist = 4 + hero:pointsInTalent(Talent.ELEMENTAL_REACH)
	local dist = math.min(aim.dist, maxDist)

	local cone = Class.make(
		J.ConeAOE,
		aim,
		dist,
		65 + 10 * hero:pointsInTalent(Talent.ELEMENTAL_REACH),
		bit32.bor(Ballistica.STOP_SOLID, Ballistica.STOP_TARGET)
	)

	local w = hero.belongings:weapon()
	local enchantment = nil
	if Class.isA(w, J.MeleeWeapon) then
		enchantment = w.enchantment
	end
	local enchCls = nil
	if enchantment ~= nil then
		enchCls = Class.of(enchantment)
	end

	--cast to cells at the tip, rather than all cells, better performance.
	for _, ray in cone.outerRays do
		hero.sprite.parent
			:recycle(J.MagicMissile)
			:reset(effectTypes:get(enchCls), hero.sprite, ray.path:get(ray.dist), nil)
	end

	local finalEnchantment = enchantment
	local Sample = J.Sample
	hero.sprite:attack(target, function()
		local enemy = J.Actor.findChar(target)

		if enemy ~= nil then
			-- selene: allow(if_same_then_else)
			if hero:isCharmedBy(enemy) then
				enemy = nil
			elseif enemy.alignment == hero.alignment then
				enemy = nil
			elseif not hero:canAttack(enemy) then
				enemy = nil
			end
		end

		preAttackEffect(self, cone, hero, finalEnchantment)

		if enemy ~= nil then
			J.AttackIndicator.target(enemy)
			self.oldEnemyPos = enemy.pos
			if hero:attack(enemy, 1, 0, Char.INFINITE_ACCURACY) then
				Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
			end
		end

		perCellEffect(self, cone, finalEnchantment)

		perCharEffect(self, cone, hero, enemy, finalEnchantment)

		J.Invisibility.dispel()
		hero:spendAndNext(hero:attackDelay())
	end)

	Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)
	hero:busy()
end

--effects that trigger before the attack
preAttackEffect = function(self: any, cone: any, hero: any, ench: any)
	local Talent = J.Talent

	local targetsHit = 0
	for _, ch in J.Actor.chars() do
		if ch.alignment == J.Char.Alignment.ENEMY and cone.cells:contains(ch.pos) then
			targetsHit += 1
		end
	end

	if hero:hasTalent(Talent.DIRECTED_POWER) then
		local enchBoost = f32(f32(f32(0.3) * targetsHit) * hero:pointsInTalent(Talent.DIRECTED_POWER))
		Buff.affect(hero, DirectedPowerTracker, 0).enchBoost = enchBoost
	end

	local powerMulti = f32(1 + f32(f32(0.3) * J.Dungeon.hero:pointsInTalent(Talent.STRIKING_FORCE)))

	--*** Kinetic ***
	if Class.isA(ench, J.Kinetic) then
		if hero:buff(J.Kinetic.ConservedDamage) ~= nil then
			self.storedKineticDamage = hero:buff(J.Kinetic.ConservedDamage):damageBonus()
		end

	--*** Blocking ***
	elseif Class.isA(ench, J.Blocking) then
		if targetsHit > 0 then
			local shield = Jm.round(Jm.round(f32(f32(6 * targetsHit) * powerMulti)))
			Buff.affect(hero, J.Barrier):setShield(Jm.round(f32(f32(6 * targetsHit) * powerMulti)))
			hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(shield), J.FloatingText.SHIELDING)
		end

	--*** Vampiric ***
	elseif Class.isA(ench, J.Vampiric) then
		if targetsHit > 0 then
			local heal = Jm.round(f32(f32(f32(2.5) * targetsHit) * powerMulti))
			heal = math.min(heal, hero.HT - hero.HP)
			if heal > 0 then
				hero.HP += heal
				hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(heal), J.FloatingText.HEALING)
			end
		end

	--*** Sacrificial ***
	elseif Class.isA(ench, J.Sacrificial) then
		Buff.affect(hero, J.Bleeding):set(f32(10 * powerMulti))
	end
end

-- ---------- DirectedPowerTracker, ElementalStrikeLuckyTracker, ElementalStrikeFurrowCounter ----------

function DirectedPowerTracker:init()
	FlavourBuff.init(self)
	self.enchBoost = 0
end

function ElementalStrikeFurrowCounter:init()
	CounterBuff.init(self)
	self.revivePersists = true
end

--effects that affect the cells of the environment themselves
perCellEffect = function(_self: any, cone: any, ench: any)
	local Dungeon = J.Dungeon
	local GameScene = J.GameScene
	local Blob = J.Blob
	local Random = J.Random

	local targetsHit = 0
	for _, ch in J.Actor.chars() do
		if ch.alignment == J.Char.Alignment.ENEMY and cone.cells:contains(ch.pos) then
			targetsHit += 1
		end
	end

	local powerMulti = f32(1 + f32(f32(0.3) * Dungeon.hero:pointsInTalent(J.Talent.STRIKING_FORCE)))

	--*** Blazing ***
	if Class.isA(ench, J.Blazing) then
		for _, cell in cone.cells do
			GameScene.add(Blob.seed(cell, Jm.round(f32(8 * powerMulti)), J.Fire))
		end

	--*** Chilling ***
	elseif Class.isA(ench, J.Chilling) then
		for _, cell in cone.cells do
			GameScene.add(Blob.seed(cell, Jm.round(f32(8 * powerMulti)), J.Freezing))
		end

	--*** Shocking ***
	elseif Class.isA(ench, J.Shocking) then
		for _, cell in cone.cells do
			GameScene.add(Blob.seed(cell, Jm.round(f32(8 * powerMulti)), J.Electricity))
		end

	--*** Blooming ***
	elseif Class.isA(ench, J.Blooming) then
		local Terrain = J.Terrain
		local cells = Class.make(J.ArrayList, cone.cells)
		Random.shuffleList(cells)
		local grassToPlace = Jm.round(f32(8 * powerMulti))

		--start spawning furrowed grass if exp is not being gained
		-- each hero level is worth 20 normal uses, but just 5 if no enemies are present
		-- cap of 40/10 uses
		local highGrassType = Terrain.HIGH_GRASS
		if Buff.affect(Dungeon.hero, ElementalStrikeFurrowCounter):count() >= 40 then
			highGrassType = Terrain.FURROWED_GRASS
		else
			if Dungeon.hero:visibleEnemies() == 0 and targetsHit == 0 then
				Buff.count(Dungeon.hero, ElementalStrikeFurrowCounter, 4)
			else
				Buff.count(Dungeon.hero, ElementalStrikeFurrowCounter, 1)
			end
		end

		for _, cell in cells do
			local terr = Dungeon.level.map[cell]
			if
				terr == Terrain.EMPTY
				or terr == Terrain.EMBERS
				or terr == Terrain.EMPTY_DECO
				or terr == Terrain.GRASS
			then
				if
					grassToPlace > 0
					and not J.Char.hasProp(J.Actor.findChar(cell), J.Char.Property.IMMOVABLE)
					and Dungeon.level.plants:get(cell) == nil
				then
					J.Level.set(cell, highGrassType)
					grassToPlace -= 1
				else
					J.Level.set(cell, Terrain.GRASS)
				end
				GameScene.updateMap(cell)
			end
		end
		Dungeon.observe()

	--*** Pressurized ***
	elseif Class.isA(ench, J.Pressurized) then
		for _, cell in cone.cells do
			if Random.Float() < f32(powerMulti / 2) then
				J.Splash.at(cell, 0x5bc1e3, 5)
				Dungeon.level:setCellToWater(true, cell)
			end
		end
	end
end

-- sorts affected from furthest to closest (the original's anonymous Comparator)
local function byDistance(hero: any): (any, any) -> number
	return function(a: any, b: any): number
		return J.Dungeon.level:distance(hero.pos, a.pos) - J.Dungeon.level:distance(hero.pos, b.pos)
	end
end

--effects that affect the characters within the cone AOE
perCharEffect = function(self: any, cone: any, hero: any, primaryTarget: any, ench: any)
	local Dungeon = J.Dungeon
	local Random = J.Random
	local Char = J.Char
	local Hero = J.Hero
	local Ballistica = J.Ballistica

	local powerMulti = f32(1 + f32(f32(0.3) * Dungeon.hero:pointsInTalent(J.Talent.STRIKING_FORCE)))

	local affected = Class.make(J.ArrayList)

	for _, ch in J.Actor.chars() do
		if ch.alignment ~= Char.Alignment.ALLY and cone.cells:contains(ch.pos) then
			affected:add(ch)
		end
	end

	--*** no enchantment ***
	if ench == nil then
		for _, ch in affected do
			ch:damage(Jm.round(f32(powerMulti * Hero.heroDamageIntRange(6, 12))), self)
		end

	--*** Kinetic ***
	elseif Class.isA(ench, J.Kinetic) then
		if self.storedKineticDamage > 0 then
			for _, ch in affected do
				if ch ~= primaryTarget then
					ch:damage(Jm.round(f32(f32(self.storedKineticDamage * f32(0.4)) * powerMulti)), ench)
				end
			end
			self.storedKineticDamage = 0
		end
		--clear stored damage if there was no primary target
		if primaryTarget == nil and hero:buff(J.Kinetic.ConservedDamage) ~= nil then
			hero:buff(J.Kinetic.ConservedDamage):detach()
		end

	--*** Venomous **
	elseif Class.isA(ench, J.Venomous) then
		for _, ch in affected do
			if ch ~= primaryTarget then
				local p = ch:buff(J.Poison)
				if p == nil then
					p = Buff.affect(ch, J.Poison)
					p:delay(3)
				end
				--22 total damage at base
				p:extend(f32(powerMulti * 10))
			end
		end

	--*** Blooming ***
	elseif Class.isA(ench, J.Blooming) then
		for _, ch in affected do
			Buff.affect(ch, J.Roots, Jm.round(f32(6 * powerMulti)))
		end

	--*** Elastic ***
	elseif Class.isA(ench, J.Elastic) then
		--sorts affected from furthest to closest
		J.Collections.sort(affected, byDistance(hero))

		for _, ch in affected do
			if ch == primaryTarget and self.oldEnemyPos ~= primaryTarget.pos then
				continue
			end

			local aim = Class.make(Ballistica, hero.pos, ch.pos, Ballistica.WONT_STOP)
			local knockback = Jm.round(f32(5 * powerMulti))
			J.WandOfBlastWave.throwChar(
				ch,
				Class.make(Ballistica, ch.pos, aim.collisionPos, Ballistica.MAGIC_BOLT),
				knockback,
				true,
				true,
				self
			)
		end

	--*** Eldritch ***
	elseif Class.isA(ench, J.Eldritch) then
		for _, ch in affected do
			Buff.affect(ch, J.Terror, f32(powerMulti * 10)).object = hero:id()
		end

	--*** Lucky ***
	elseif Class.isA(ench, J.Lucky) then
		for _, ch in affected do
			if
				ch.alignment == Char.Alignment.ENEMY
				and Random.Float() < f32(f32(0.125) * powerMulti)
				and ch:buff(ElementalStrikeLuckyTracker) == nil
			then
				Dungeon.level:drop(J.Lucky.genLoot(), ch.pos).sprite:drop()
				J.Lucky.showFlare(ch.sprite)
				Buff.affect(ch, ElementalStrikeLuckyTracker)
			end
		end

	--*** Projecting ***
	elseif Class.isA(ench, J.Projecting) then
		for _, ch in affected do
			if ch ~= primaryTarget then
				ch:damage(Jm.round(f32(f32(hero:damageRoll() * f32(0.3)) * powerMulti)), ench)
			end
		end

	--*** Unstable ***
	elseif Class.isA(ench, J.Unstable) then
		local w = hero.belongings:weapon()
		if Class.isA(w, J.Weapon) then
			for _, ch in affected do
				if ch ~= primaryTarget then
					ench:proc(w, hero, ch, w:damageRoll(hero))
				end
			end
		end

	--*** Vorpal ***
	elseif Class.isA(ench, J.Vorpal) then
		for _, ch in affected do
			if ch ~= primaryTarget then
				Buff.affect(ch, J.Bleeding):set(f32(powerMulti * 10))
			end
		end

	--*** Corrupting ***
	elseif Class.isA(ench, J.Corrupting) then
		local Corruption = J.Corruption
		for _, ch in affected do
			if
				ch ~= primaryTarget
				and not ch:isImmune(Corruption)
				and ch:buff(Corruption) == nil
				and Class.isA(ch, J.Mob)
				and ch:isAlive()
			then
				local hpMissing = f32(1 - f32(ch.HP / ch.HT))
				local chance = f32(f32(0.05) + f32(f32(0.2) * hpMissing)) --5-25%
				if Random.Float() < f32(chance * powerMulti) then
					Corruption.corruptionHeal(ch)
					J.AllyBuff.affectAndLoot(ch, hero, Corruption)
				end
			end
		end

	--*** Crystal **
	elseif Class.isA(ench, J.Crystal) then
		for _, ch in affected do
			if ch ~= primaryTarget then
				ch:damage(Jm.round(f32(powerMulti * Hero.heroDamageIntRange(10, 20))), self)
				ench:repair(nil, false, f32(4 * powerMulti))
			end
		end

	--*** Grim ***
	elseif Class.isA(ench, J.Grim) then
		for _, ch in affected do
			if ch ~= primaryTarget then
				local hpMissing = f32(1 - f32(ch.HP / ch.HT))
				local chance = f32(f32(0.06) + f32(f32(0.24) * hpMissing)) --6-30%
				if Random.Float() < f32(chance * powerMulti) then
					ch:damage(ch.HP, J.Grim)
					ch.sprite:emitter():burst(J.ShadowParticle.UP, 5)
				end
			end
		end

	--*** Annoying ***
	elseif Class.isA(ench, J.Annoying) then
		for _, ch in affected do
			if Random.Float() < f32(f32(0.2) * powerMulti) then
				--TODO totally should add a bit of dialogue here
				Buff.affect(ch, J.Amok, 6)
			end
		end

	--*** Displacing ***
	elseif Class.isA(ench, J.Displacing) then
		for _, ch in affected do
			if Random.Float() < f32(f32(0.5) * powerMulti) then
				local oldpos = ch.pos
				if J.ScrollOfTeleportation.teleportChar(ch) then
					if Dungeon.level.heroFOV[oldpos] then
						J.CellEmitter.get(oldpos):start(J.Speck.factory(J.Speck.LIGHT), f32(0.2), 3)
					end

					if Class.isA(ch, J.Mob) and ch.state == ch.HUNTING then
						ch.state = ch.WANDERING
					end
				end
			end
		end

	--*** Dazzling ***
	elseif Class.isA(ench, J.Dazzling) then
		for _, ch in affected do
			if Random.Float() < f32(f32(0.5) * powerMulti) then
				Buff.affect(ch, J.Blindness, 6)
			end
		end

	--*** Explosive ***
	elseif Class.isA(ench, J.Explosive) then
		if Random.Float() < f32(f32(0.5) * powerMulti) then
			local exploding = Random.element(affected)
			if exploding ~= nil then
				Class.make(J.Bomb.ConjuredBomb):explode(exploding.pos)
			end
		end

	--*** Sacrificial ***
	elseif Class.isA(ench, J.Sacrificial) then
		for _, ch in affected do
			Buff.affect(ch, J.Bleeding):set(f32(12 * powerMulti))
		end

	--*** Wayward ***
	elseif Class.isA(ench, J.Wayward) then
		for _, ch in affected do
			if Random.Float() < f32(f32(0.5) * powerMulti) then
				Buff.affect(ch, J.Hex, 6)
			end
		end

	--*** Polarized ***
	elseif Class.isA(ench, J.Polarized) then
		for _, ch in affected do
			if Random.Float() < f32(f32(0.5) * powerMulti) then
				ch:damage(Hero.heroDamageIntRange(24, 36), self)
			end
		end

	--*** Friendly ***
	elseif Class.isA(ench, J.Friendly) then
		for _, ch in affected do
			if Random.Float() < f32(f32(0.5) * powerMulti) then
				Buff.affect(ch, J.Charm, 6).object = hero:id()
			end
		end

	--*** Wondrous ***
	elseif Class.isA(ench, J.Wondrous) then
		local positiveOnly = Random.Float() < J.WondrousResin.positiveCurseEffectChance()
		for _, ch in affected do
			if Random.Float() < f32(powerMulti / 2) then
				local aim = Class.make(Ballistica, hero.pos, ch.pos, Ballistica.STOP_TARGET)
				ch.sprite:emitter():burst(J.RainbowParticle.BURST, 25)
				J.CursedWand.randomValidEffect(nil, hero, aim, positiveOnly):effect(nil, hero, aim, positiveOnly)
			end
		end

	--*** Pressurized ***
	elseif Class.isA(ench, J.Pressurized) then
		--sorts affected from furthest to closest
		J.Collections.sort(affected, byDistance(hero))

		for _, ch in affected do
			if ch == primaryTarget and self.oldEnemyPos ~= primaryTarget.pos then
				continue
			end

			local aim = Class.make(Ballistica, hero.pos, ch.pos, Ballistica.WONT_STOP)
			local knockback = Jm.round(f32(2 * powerMulti))
			J.WandOfBlastWave.throwChar(
				ch,
				Class.make(Ballistica, ch.pos, aim.collisionPos, Ballistica.MAGIC_BOLT),
				knockback,
				true,
				true,
				self
			)
		end
	end
end

function ElementalStrike:desc(): string
	local Messages = J.Messages
	local desc = Messages.get(self, "desc")
	if Class.isA(J.Game.scene(), J.GameScene) then
		local w = J.Dungeon.hero.belongings:weapon()
		if Class.isA(w, J.MeleeWeapon) and w.enchantment ~= nil then
			desc ..= "\n\n" .. Messages.get(w.enchantment, "elestrike_desc")
		else
			desc ..= "\n\n" .. Messages.get(self, "generic_desc")
		end
	else
		desc ..= "\n\n" .. Messages.get(self, "generic_desc")
	end
	desc ..= "\n\n" .. Messages.get(self, "cost", Jm.toInt(self.baseChargeUse))
	return desc
end

function ElementalStrike:icon(): number
	return J.HeroIcon.ELEMENTAL_STRIKE
end

function ElementalStrike:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.ELEMENTAL_REACH, Talent.STRIKING_FORCE, Talent.DIRECTED_POWER, Talent.HEROIC_ENERGY)
end

return ElementalStrike
