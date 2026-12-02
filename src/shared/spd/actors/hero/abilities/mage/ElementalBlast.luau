-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/mage/ElementalBlast.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static maps effectTypes and damageFactors are keyed by wand class and filled in __clinit. The
-- missile's Callback is the local function `blast`, the body of the original's anonymous class.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local ElementalBlast =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.mage.ElementalBlast", ArmorAbility)

local effectTypes: any = nil
local damageFactors: any = nil

function ElementalBlast.__clinit()
	local MagicMissile = J.MagicMissile
	effectTypes = Class.make(J.HashMap)
	effectTypes:put(J.WandOfMagicMissile, MagicMissile.MAGIC_MISS_CONE)
	effectTypes:put(J.WandOfLightning, MagicMissile.SPARK_CONE)
	effectTypes:put(J.WandOfDisintegration, MagicMissile.PURPLE_CONE)
	effectTypes:put(J.WandOfFireblast, MagicMissile.FIRE_CONE)
	effectTypes:put(J.WandOfCorrosion, MagicMissile.CORROSION_CONE)
	effectTypes:put(J.WandOfBlastWave, MagicMissile.FORCE_CONE)
	effectTypes:put(J.WandOfLivingEarth, MagicMissile.EARTH_CONE)
	effectTypes:put(J.WandOfFrost, MagicMissile.FROST_CONE)
	effectTypes:put(J.WandOfPrismaticLight, MagicMissile.RAINBOW_CONE)
	effectTypes:put(J.WandOfWarding, MagicMissile.WARD_CONE)
	effectTypes:put(J.WandOfTransfusion, MagicMissile.BLOOD_CONE)
	effectTypes:put(J.WandOfCorruption, MagicMissile.SHADOW_CONE)
	effectTypes:put(J.WandOfRegrowth, MagicMissile.FOLIAGE_CONE)

	damageFactors = Class.make(J.HashMap)
	damageFactors:put(J.WandOfMagicMissile, f32(0.5))
	damageFactors:put(J.WandOfLightning, 1)
	damageFactors:put(J.WandOfDisintegration, 1)
	damageFactors:put(J.WandOfFireblast, 1)
	damageFactors:put(J.WandOfCorrosion, 0)
	damageFactors:put(J.WandOfBlastWave, f32(0.67))
	damageFactors:put(J.WandOfLivingEarth, f32(0.5))
	damageFactors:put(J.WandOfFrost, 1)
	damageFactors:put(J.WandOfPrismaticLight, f32(0.67))
	damageFactors:put(J.WandOfWarding, 0)
	damageFactors:put(J.WandOfTransfusion, 0)
	damageFactors:put(J.WandOfCorruption, 0)
	damageFactors:put(J.WandOfRegrowth, 0)
end

function ElementalBlast:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 35
end

-- the body of the Callback the 2/3-way missile calls
local function blast(self: any, hero: any, aoe: any, aoeSize: number, effectMulti: number, finalWandCls: any)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Char = J.Char
	local Buff = J.Buff
	local GameScene = J.GameScene
	local Terrain = J.Terrain
	local Level = J.Level
	local Talent = J.Talent
	local Speck = J.Speck
	local CharSprite = J.CharSprite
	local FloatingText = J.FloatingText
	local Ballistica = J.Ballistica

	local charsHit = 0
	local freeze = Dungeon.level.blobs:get(J.Freezing)
	local fire = Dungeon.level.blobs:get(J.Fire)
	for _, cell in aoe.cells do
		--### Cell effects ###
		--*** Wand of Lightning ***
		if finalWandCls == J.WandOfLightning then
			if Dungeon.level.water[cell] then
				GameScene.add(J.Blob.seed(cell, 4, J.Electricity))
			end

		--*** Wand of Fireblast ***
		elseif finalWandCls == J.WandOfFireblast then
			if Dungeon.level.map[cell] == Terrain.DOOR then
				Level.set(cell, Terrain.OPEN_DOOR)
				GameScene.updateMap(cell)
			end
			if freeze ~= nil then
				freeze:clear(cell)
			end
			if Dungeon.level.flamable[cell] then
				GameScene.add(J.Blob.seed(cell, 4, J.Fire))
			end

		--*** Wand of Frost ***
		elseif finalWandCls == J.WandOfFrost then
			if fire ~= nil then
				fire:clear(cell)
			end

		--*** Wand of Prismatic Light ***
		elseif finalWandCls == J.WandOfPrismaticLight then
			for _, n in J.PathFinder.NEIGHBOURS9 do
				local c = cell + n

				if Dungeon.level.discoverable[c] then
					Dungeon.level.mapped[c] = true
				end

				local terr = Dungeon.level.map[c]
				if bit32.band(Terrain.flags[terr], Terrain.SECRET) ~= 0 then
					Dungeon.level:discover(c)

					GameScene.discoverTile(c, terr)
					J.ScrollOfMagicMapping.discover(c)
				end
			end

		--*** Wand of Regrowth ***
		elseif finalWandCls == J.WandOfRegrowth then
			--TODO: spend 3 charges worth of regrowth energy from staff?
			local t = Dungeon.level.map[cell]
			if J.Random.Float() < f32(f32(0.33) * effectMulti) then
				if
					(
						t == Terrain.EMPTY
						or t == Terrain.EMPTY_DECO
						or t == Terrain.EMBERS
						or t == Terrain.GRASS
						or t == Terrain.FURROWED_GRASS
					) and Dungeon.level.plants:get(cell) == nil
				then
					Level.set(cell, Terrain.HIGH_GRASS)
					GameScene.updateMap(cell)
				end
			end
		end

		--### Deal damage ###
		local mob = Actor.findChar(cell)
		local damage =
			Jm.round(f32(f32(J.Hero.heroDamageIntRange(15, 25) * effectMulti) * damageFactors:get(finalWandCls)))

		if mob ~= nil and damage > 0 and mob.alignment ~= Char.Alignment.ALLY then
			mob:damage(damage, J.Reflection.newInstance(finalWandCls))
			charsHit += 1
		end

		--### Other Char Effects ###
		if mob ~= nil and mob ~= hero then
			--*** Wand of Lightning ***
			if finalWandCls == J.WandOfLightning then
				if mob:isAlive() and mob.alignment ~= Char.Alignment.ALLY then
					Buff.affect(mob, J.Paralysis, f32(f32(effectMulti * J.Paralysis.DURATION) / 2))
				end

			--*** Wand of Fireblast ***
			elseif finalWandCls == J.WandOfFireblast then
				if mob:isAlive() and mob.alignment ~= Char.Alignment.ALLY then
					Buff.affect(mob, J.Burning):reignite(mob)
				end

			--*** Wand of Corrosion ***
			elseif finalWandCls == J.WandOfCorrosion then
				if mob:isAlive() and mob.alignment ~= Char.Alignment.ALLY then
					Buff.affect(mob, J.get("spd/actors/buffs/Corrosion")):set(4, Jm.round(f32(6 * effectMulti)))
					charsHit += 1
				end

			--*** Wand of Blast Wave ***
			elseif finalWandCls == J.WandOfBlastWave then
				if mob.alignment ~= Char.Alignment.ALLY then
					local aim = Class.make(Ballistica, hero.pos, mob.pos, Ballistica.WONT_STOP)
					local knockback = aoeSize + 1 - Jm.toInt(Dungeon.level:trueDistance(hero.pos, mob.pos))
					knockback = Jm.toInt(f32(knockback * effectMulti))
					J.WandOfBlastWave.throwChar(
						mob,
						Class.make(Ballistica, mob.pos, aim.collisionPos, Ballistica.MAGIC_BOLT),
						knockback,
						true,
						true,
						self
					)
				end

			--*** Wand of Frost ***
			elseif finalWandCls == J.WandOfFrost then
				if mob:isAlive() and mob.alignment ~= Char.Alignment.ALLY then
					Buff.affect(mob, J.Frost, f32(effectMulti * J.Frost.DURATION))
				end

			--*** Wand of Prismatic Light ***
			elseif finalWandCls == J.WandOfPrismaticLight then
				if mob:isAlive() and mob.alignment ~= Char.Alignment.ALLY then
					Buff.prolong(mob, J.Blindness, f32(f32(effectMulti * J.Blindness.DURATION) / 2))
					charsHit += 1
				end

			--*** Wand of Warding ***
			elseif finalWandCls == J.WandOfWarding then
				if Class.isA(mob, J.WandOfWarding.Ward) then
					mob:wandHeal(0, effectMulti)
					charsHit += 1
				end

			--*** Wand of Transfusion ***
			elseif finalWandCls == J.WandOfTransfusion then
				if mob.alignment == Char.Alignment.ALLY or mob:buff(J.Charm) ~= nil then
					local healing = Jm.round(f32(10 * effectMulti))
					local shielding = (mob.HP + healing) - mob.HT
					if shielding > 0 then
						healing -= shielding
						Buff.affect(mob, J.Barrier):setShield(shielding)
					else
						shielding = 0
					end
					mob.HP += healing

					mob.sprite:emitter():burst(Speck.factory(Speck.HEALING), 4)

					if healing > 0 then
						mob.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(healing), FloatingText.HEALING)
					end
					if shielding > 0 then
						mob.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(shielding), FloatingText.SHIELDING)
					end
				else
					if not mob:properties():contains(Char.Property.UNDEAD) then
						local charm = Buff.affect(mob, J.Charm, f32(f32(effectMulti * J.Charm.DURATION) / 2))
						charm.object = hero:id()
						charm.ignoreHeroAllies = true
						mob.sprite:centerEmitter():start(Speck.factory(Speck.HEART), 0.2, 3)
					else
						damage = Jm.round(f32(J.Hero.heroDamageIntRange(15, 25) * effectMulti))
						mob:damage(damage, J.Reflection.newInstance(finalWandCls))
						mob.sprite:emitter():start(J.ShadowParticle.UP, 0.05, 10)
					end
				end
				charsHit += 1

			--*** Wand of Corruption ***
			elseif finalWandCls == J.WandOfCorruption then
				if mob:isAlive() and mob.alignment ~= Char.Alignment.ALLY then
					Buff.prolong(mob, J.Amok, f32(effectMulti * 5))
					charsHit += 1
				end

			--*** Wand of Regrowth ***
			elseif finalWandCls == J.WandOfRegrowth then
				if mob.alignment ~= Char.Alignment.ALLY then
					Buff.prolong(mob, J.Roots, f32(effectMulti * J.Roots.DURATION))
					charsHit += 1
				end
			end
		end
	end

	--### Self-Effects ###
	--*** Wand of Magic Missile ***
	if finalWandCls == J.WandOfMagicMissile then
		Buff.affect(hero, J.Recharging, f32(f32(effectMulti * J.Recharging.DURATION) / 2))
		J.SpellSprite.show(hero, J.SpellSprite.CHARGE)

	--*** Wand of Living Earth ***
	elseif finalWandCls == J.WandOfLivingEarth and charsHit > 0 then
		for _, m in Dungeon.level.mobs do
			if Class.isA(m, J.WandOfLivingEarth.EarthGuardian) then
				m:setInfo(hero, 0, Jm.round(f32(f32(effectMulti * charsHit) * 5)))
				m.sprite:centerEmitter():burst(J.MagicMissile.EarthParticle.ATTRACT, 8 + charsHit)
				break
			end
		end

	--*** Wand of Frost ***
	elseif finalWandCls == J.WandOfFrost then
		if hero:buff(J.Burning) ~= nil then
			hero:buff(J.Burning):detach()
		end

	--*** Wand of Prismatic Light ***
	elseif finalWandCls == J.WandOfPrismaticLight then
		if Dungeon.isChallenged(J.Challenges.DARKNESS) then
			Buff.prolong(hero, J.Light, f32(effectMulti * 10))
		else
			Buff.prolong(hero, J.Light, f32(effectMulti * 50))
		end
	end

	charsHit = math.min(4 + hero:pointsInTalent(Talent.REACTIVE_BARRIER), charsHit)
	if charsHit > 0 and hero:hasTalent(Talent.REACTIVE_BARRIER) then
		local shielding = Jm.round(f32(f32(charsHit * f32(2.5)) * hero:pointsInTalent(Talent.REACTIVE_BARRIER)))
		hero.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(shielding), FloatingText.SHIELDING)
		Buff.affect(hero, J.Barrier):setShield(shielding)
	end

	hero:spendAndNext(Actor.TICK)
end

function ElementalBlast:activate(armor: any, hero: any, _target: number?)
	local Dungeon = J.Dungeon
	local Ballistica = J.Ballistica
	local MagicMissile = J.MagicMissile
	local Talent = J.Talent

	local aim
	--The direction of the aim only matters if it goes outside the map
	--So we try to aim in the cardinal direction that has the most space
	local width = Dungeon.level:width()
	local height = Dungeon.level:height()
	local x = hero.pos % width
	local y = hero.pos // width

	if math.max(x, width - x) >= math.max(y, height - y) then
		if x > width // 2 then
			aim = Class.make(Ballistica, hero.pos, hero.pos - 1, Ballistica.WONT_STOP)
		else
			aim = Class.make(Ballistica, hero.pos, hero.pos + 1, Ballistica.WONT_STOP)
		end
	else
		if y > height // 2 then
			aim = Class.make(Ballistica, hero.pos, hero.pos - width, Ballistica.WONT_STOP)
		else
			aim = Class.make(Ballistica, hero.pos, hero.pos + width, Ballistica.WONT_STOP)
		end
	end

	local wandCls = nil
	if hero.belongings:getItem(J.MagesStaff) ~= nil then
		wandCls = hero.belongings:getItem(J.MagesStaff):wandClass()
	end

	if wandCls == nil then
		J.GLog.w(J.Messages.get(self, "no_staff"))
		return
	end

	local aoeSize = 4 + hero:pointsInTalent(Talent.BLAST_RADIUS)

	local projectileProps = bit32.bor(Ballistica.STOP_SOLID, Ballistica.STOP_TARGET)

	--### Special Projectile Properties ###
	--*** Wand of Disintegration ***
	-- the original's branches for disintegration and warding are the same
	-- selene: allow(if_same_then_else)
	if wandCls == J.WandOfDisintegration then
		projectileProps = Ballistica.STOP_TARGET

	--*** Wand of Fireblast ***
	elseif wandCls == J.WandOfFireblast then
		projectileProps = bit32.bor(projectileProps, Ballistica.IGNORE_SOFT_SOLID)

	--*** Wand of Warding ***
	elseif wandCls == J.WandOfWarding then
		projectileProps = Ballistica.STOP_TARGET
	end

	local aoe = Class.make(J.ConeAOE, aim, aoeSize, 360, projectileProps)

	for _, ray in aoe.outerRays do
		hero.sprite.parent
			:recycle(MagicMissile)
			:reset(effectTypes:get(wandCls), hero.sprite, ray.path:get(ray.dist), nil)
	end

	local effectMulti = f32(1 + f32(f32(0.25) * hero:pointsInTalent(Talent.ELEMENTAL_POWER)))

	--cast a ray 2/3 the way, and do effects
	local finalWandCls = wandCls
	hero.sprite.parent
		:recycle(MagicMissile)
		:reset(
			effectTypes:get(wandCls),
			hero.sprite,
			aim.path:get(math.min(aoeSize // 2, aim.path:size() - 1)),
			function()
				blast(self, hero, aoe, aoeSize, effectMulti, finalWandCls)
			end
		)

	hero.sprite:operate(hero.pos)
	J.Invisibility.dispel()
	hero:busy()

	armor.charge = f32(armor.charge - self:chargeUse(hero))
	J.Item.updateQuickslot()

	J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)
end

function ElementalBlast:desc(): string
	local Messages = J.Messages
	local desc = Messages.get(self, "desc")
	if Class.isA(J.Game.scene(), J.GameScene) then
		local staff = J.Dungeon.hero.belongings:getItem(J.MagesStaff)
		if staff ~= nil and staff:wandClass() ~= nil then
			desc ..= "\n\n" .. Messages.get(staff:wandClass(), "eleblast_desc")
		else
			desc ..= "\n\n" .. Messages.get(self, "generic_desc")
		end
	else
		desc ..= "\n\n" .. Messages.get(self, "generic_desc")
	end
	desc ..= "\n\n" .. Messages.get(self, "cost", Jm.toInt(self.baseChargeUse))
	return desc
end

function ElementalBlast:icon(): number
	return J.HeroIcon.ELEMENTAL_BLAST
end

function ElementalBlast:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.BLAST_RADIUS, Talent.ELEMENTAL_POWER, Talent.REACTIVE_BARRIER, Talent.HEROIC_ENERGY)
end

return ElementalBlast
