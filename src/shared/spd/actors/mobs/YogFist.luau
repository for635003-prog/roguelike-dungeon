-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/YogFist.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole (abstract) class, with its nested BurningFist, SoiledFist, RottingFist, RustedFist,
-- BrightFist (with LightBeam) and DarkFist (with DarkBolt), as fields of YogFist. SoiledFist's
-- private canSpreadGrass is a local function. `rangedCooldown` is a float. Checked against the
-- compiled original by tests/spec/halls_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local YogFist = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.YogFist", Mob)

function YogFist:init()
	Mob.init(self)
	local Property = J.Char.Property
	self.HT = 300
	self.HP = self.HT
	self._defenseSkill = 20

	self.viewDistance = J.Light.DISTANCE

	--for doomed resistance
	self.EXP = 25
	self.maxLvl = -2

	self.state = self.HUNTING

	self._properties:add(Property.BOSS)
	self._properties:add(Property.DEMONIC)

	self.rangedCooldown = 0
	self.canRangedInMelee = true

	self.invulnWarned = false

	self.immunities:add(J.Sleep)
end

function YogFist:incrementRangedCooldown()
	self.rangedCooldown = f32(self.rangedCooldown + J.Random.NormalFloat(8, 12))
end

function YogFist:act(): boolean
	local Dungeon = J.Dungeon
	if self.paralysed <= 0 and self.rangedCooldown > 0 then
		self.rangedCooldown = f32(self.rangedCooldown - 1)
	end

	if Dungeon.hero.invisible <= 0 and self.state == self.WANDERING then
		self:beckon(Dungeon.hero.pos)
		self.state = self.HUNTING
		self.enemy = Dungeon.hero
	end

	return Mob.act(self)
end

function YogFist:canAttack(enemy: any): boolean
	if self.rangedCooldown <= 0 then
		local Ballistica = J.Ballistica
		return Class.make(Ballistica, self.pos, enemy.pos, Ballistica.MAGIC_BOLT).collisionPos == enemy.pos
	else
		return Mob.canAttack(self, enemy)
	end
end

function YogFist:isNearYog(): boolean
	local level = J.Dungeon.level
	local yogPos = level:exit() + 3 * level:width()
	return level:distance(self.pos, yogPos) <= 4
end

function YogFist:isInvulnerable(effect: any): boolean
	if self:isNearYog() and not self.invulnWarned then
		self.invulnWarned = true
		J.GLog.w(J.Messages.get(self, "invuln_warn"))
	end
	return self:isNearYog() or Mob.isInvulnerable(self, effect)
end

function YogFist:doAttack(enemy: any): boolean
	if J.Dungeon.level:adjacent(self.pos, enemy.pos) and (not self.canRangedInMelee or self.rangedCooldown > 0) then
		return Mob.doAttack(self, enemy)
	else
		self:incrementRangedCooldown()
		if self.sprite ~= nil and (self.sprite.visible or enemy.sprite.visible) then
			self.sprite:zap(enemy.pos)
			return false
		else
			self:zap()
			return true
		end
	end
end

function YogFist:damage(dmg: number, src: any)
	local Dungeon = J.Dungeon
	local preHP = self.HP
	Mob.damage(self, dmg, src)
	local dmgTaken = preHP - self.HP

	local lock = Dungeon.hero:buff(J.LockedFloor)
	if dmgTaken > 0 and lock ~= nil and not self:isImmune(Class.of(src)) and not self:isInvulnerable(Class.of(src)) then
		if Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then
			lock:addTime(f32(dmgTaken / 4))
		else
			lock:addTime(f32(dmgTaken / 2))
		end
	end
end

function YogFist:die(cause: any)
	Mob.die(self, cause)
	local YogDzewa = J.YogDzewa
	for _, c in J.Actor.chars() do
		if Class.isA(c, YogDzewa) then
			c:processFistDeath()
		end
	end
end

-- protected abstract void zap()

function YogFist:onZapComplete()
	self:zap()
	self:next()
end

function YogFist:attackSkill(_target: any): number
	return 36
end

function YogFist:damageRoll(): number
	return J.Random.NormalIntRange(18, 36)
end

function YogFist:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 15)
end

function YogFist:description(): string
	local Messages = J.Messages
	return Messages.get(YogFist, "desc") .. "\n\n" .. Messages.get(self, "desc")
end

YogFist.RANGED_COOLDOWN = "ranged_cooldown"

function YogFist:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(YogFist.RANGED_COOLDOWN, self.rangedCooldown)
end

function YogFist:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.rangedCooldown = bundle:getFloat(YogFist.RANGED_COOLDOWN)
end

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.actors.mobs.YogFist$"

-- ---------- YogFist.BurningFist (public static) ----------

local BurningFist = Class.new(PREFIX .. "BurningFist", YogFist)
YogFist.BurningFist = BurningFist

function BurningFist:init()
	YogFist.init(self)
	self.spriteClass = J.FistSprite.Burning

	self._properties:add(J.Char.Property.FIERY)

	self.immunities:add(J.Frost)

	self.resistances:add(J.StormCloud)
	self.resistances:add(J.GeyserTrap)
end

-- the water at a cell boils away: BurningFist's repeated lines
local function evaporate(cell: number)
	J.Level.set(cell, J.Terrain.EMPTY)
	J.GameScene.updateMap(cell)
	local Speck = J.Speck
	J.CellEmitter.get(cell):burst(Speck.factory(Speck.STEAM), 10)
end

function BurningFist:act(): boolean
	local Dungeon, Random, PathFinder, Terrain = J.Dungeon, J.Random, J.PathFinder, J.Terrain
	local Blob, Fire = J.Blob, J.Fire
	local result = YogFist.act(self)

	if Dungeon.level.map[self.pos] == Terrain.WATER then
		evaporate(self.pos)
	end

	--1.67 evaporated tiles on average
	local evaporatedTiles = Random.chances(J.JArray.of(0, 1, 2))

	for _ = 0, evaporatedTiles - 1 do
		local cell = self.pos + PathFinder.NEIGHBOURS8[Random.Int(8)]
		if Dungeon.level.map[cell] == Terrain.WATER then
			evaporate(cell)
		end
	end

	for _, i in PathFinder.NEIGHBOURS9 do
		local vol = Blob.volumeAt(self.pos + i, Fire)
		if vol < 4 and not Dungeon.level.water[self.pos + i] and not Dungeon.level.solid[self.pos + i] then
			J.GameScene.add(Blob.seed(self.pos + i, 4 - vol, Fire))
		end
	end

	return result
end

function BurningFist:zap()
	local Dungeon, PathFinder, Terrain = J.Dungeon, J.PathFinder, J.Terrain
	local Blob, Fire = J.Blob, J.Fire
	self:spend(1)

	local enemy = self.enemy
	if Dungeon.level.map[enemy.pos] == Terrain.WATER then
		evaporate(enemy.pos)
	else
		J.Buff.affect(enemy, J.Burning):reignite(enemy)
	end

	for _, i in PathFinder.NEIGHBOURS9 do
		if not Dungeon.level.water[enemy.pos + i] and not Dungeon.level.solid[enemy.pos + i] then
			local vol = Blob.volumeAt(enemy.pos + i, Fire)
			if vol < 4 then
				J.GameScene.add(Blob.seed(enemy.pos + i, 4 - vol, Fire))
			end
		end
	end
end

-- ---------- YogFist.SoiledFist (public static) ----------

local SoiledFist = Class.new(PREFIX .. "SoiledFist", YogFist)
YogFist.SoiledFist = SoiledFist

function SoiledFist:init()
	YogFist.init(self)
	self.spriteClass = J.FistSprite.Soiled
end

local function canSpreadGrass(cell: number): boolean
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local level = Dungeon.level
	local yogPos = level:exit() + level:width() * 3
	return level:distance(cell, yogPos) > 4
		and not level.solid[cell]
		and not (level.map[cell] == Terrain.FURROWED_GRASS or level.map[cell] == Terrain.HIGH_GRASS)
end

function SoiledFist:act(): boolean
	local Dungeon, Random, PathFinder, Terrain = J.Dungeon, J.Random, J.PathFinder, J.Terrain
	local Level, GameScene = J.Level, J.GameScene
	local result = YogFist.act(self)

	--1.33 grass tiles on average
	local furrowedTiles = Random.chances(J.JArray.of(0, 2, 1))

	for _ = 0, furrowedTiles - 1 do
		local cell = self.pos + PathFinder.NEIGHBOURS9[Random.Int(9)]
		if Dungeon.level.map[cell] == Terrain.GRASS then
			Level.set(cell, Terrain.FURROWED_GRASS)
			GameScene.updateMap(cell)
			J.CellEmitter.get(cell):burst(J.LeafParticle.GENERAL, 10)
		end
	end

	Dungeon.observe()

	for _, i in PathFinder.NEIGHBOURS9 do
		local cell = self.pos + i
		if canSpreadGrass(cell) then
			Level.set(self.pos + i, Terrain.GRASS)
			GameScene.updateMap(self.pos + i)
		end
	end

	return result
end

function SoiledFist:damage(dmg: number, src: any)
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local grassCells = 0
	for _, i in J.PathFinder.NEIGHBOURS9 do
		local t = Dungeon.level.map[self.pos + i]
		if t == Terrain.FURROWED_GRASS or t == Terrain.HIGH_GRASS then
			grassCells += 1
		end
	end
	if grassCells > 0 then
		dmg = Jm.round(f32(dmg * (6 - grassCells) / 6))
	end

	--can be ignited, but takes no damage from burning
	if Class.of(src) == J.Burning then
		return
	end

	YogFist.damage(self, dmg, src)
end

function SoiledFist:incomingDOT(): number
	if not self.needsIncomingDOTUpdate then
		return self.cachedIncomingDOT
	end
	local total = YogFist.incomingDOT(self)
	--we have special immunity rules to burning, so account for that here
	local b = self:buff(J.Burning)
	if b ~= nil then
		total -= b:totalIncomingDMG()
	end
	self.cachedIncomingDOT = total
	return total
end

function SoiledFist:zap()
	local Dungeon, Random, PathFinder, Terrain = J.Dungeon, J.Random, J.PathFinder, J.Terrain
	local Level, GameScene = J.Level, J.GameScene
	self:spend(1)

	J.Invisibility.dispel(self)
	local enemy = self.enemy
	if J.Char.hit(self, enemy, true) then
		J.Buff.affect(enemy, J.Roots, 3)
	else
		enemy.sprite:showStatus(J.CharSprite.NEUTRAL, enemy:defenseVerb())
	end

	for _, i in PathFinder.NEIGHBOURS9 do
		local cell = enemy.pos + i
		if canSpreadGrass(cell) then
			if Random.Int(5) == 0 then
				Level.set(cell, Terrain.FURROWED_GRASS)
				GameScene.updateMap(cell)
			else
				Level.set(cell, Terrain.GRASS)
				GameScene.updateMap(cell)
			end
			J.CellEmitter.get(cell):burst(J.LeafParticle.GENERAL, 10)
		end
	end
	Dungeon.observe()
end

-- ---------- YogFist.RottingFist (public static) ----------

local RottingFist = Class.new(PREFIX .. "RottingFist", YogFist)
YogFist.RottingFist = RottingFist

function RottingFist:init()
	YogFist.init(self)
	self.spriteClass = J.FistSprite.Rotting

	self._properties:add(J.Char.Property.ACIDIC)

	self.immunities:add(J.ToxicGas)
end

function RottingFist:act(): boolean
	--ensures toxic gas acts at the appropriate time when added
	J.GameScene.add(J.Blob.seed(self.pos, 0, J.ToxicGas))

	if J.Dungeon.level.water[self.pos] and self.HP < self.HT then
		self.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(self.HT // 50), J.FloatingText.HEALING)
		self.HP = math.min(self.HT, self.HP + self.HT // 50)
	end

	return YogFist.act(self)
end

function RottingFist:damage(dmg: number, src: any)
	local Bleeding = J.Bleeding
	if
		not self:isInvulnerable(Class.of(src))
		and not Class.isA(src, Bleeding)
		and self:buff(J.Sickle.HarvestBleedTracker) == nil
	then
		dmg = Jm.round(f32(dmg * self:resist(Class.of(src))))
		if dmg < 0 then
			return
		end
		local b = self:buff(Bleeding)
		if b == nil then
			b = Class.make(Bleeding)
		end
		b.announced = false
		b:attachTo(self)
		b:set(f32(dmg * f32(0.6)))
		self.sprite:showStatus(
			J.CharSprite.WARNING,
			J.Messages.titleCase(b:name()) .. " " .. tostring(Jm.toInt(b:level()))
		)
	else
		YogFist.damage(self, dmg, src)
	end
end

function RottingFist:zap()
	self:spend(1)
	J.GameScene.add(J.Blob.seed(self.enemy.pos, 100, J.ToxicGas))
end

function RottingFist:attackProc(enemy: any, damage: number): number
	damage = YogFist.attackProc(self, enemy, damage)

	if J.Random.Int(2) == 0 then
		local Ooze = J.Ooze
		J.Buff.affect(enemy, Ooze):set(Ooze.DURATION)
		enemy.sprite:burst(0xFF000000, 5)
	end

	return damage
end

-- ---------- YogFist.RustedFist (public static) ----------

local RustedFist = Class.new(PREFIX .. "RustedFist", YogFist)
YogFist.RustedFist = RustedFist

function RustedFist:init()
	YogFist.init(self)
	local Property = J.Char.Property
	self.spriteClass = J.FistSprite.Rusted

	self._properties:add(Property.LARGE)
	self._properties:add(Property.INORGANIC)
end

function RustedFist:damageRoll(): number
	return J.Random.NormalIntRange(22, 44)
end

function RustedFist:damage(dmg: number, src: any)
	local Viscosity = J.Viscosity
	if not self:isInvulnerable(Class.of(src)) and not Class.isA(src, Viscosity.DeferedDamage) then
		dmg = Jm.round(f32(dmg * self:resist(Class.of(src))))
		if dmg >= 0 then
			J.Buff.affect(self, Viscosity.DeferedDamage):extend(dmg)
			self.sprite:showStatus(J.CharSprite.WARNING, J.Messages.get(Viscosity, "deferred", dmg))
		end
	else
		YogFist.damage(self, dmg, src)
	end
end

function RustedFist:zap()
	self:spend(1)
	J.Buff.affect(self.enemy, J.Cripple, 4)
end

-- the magic bolt of the bright and dark fists: their zap() but for what a hit does
local function boltZap(self: any, onHit: (enemy: any) -> ())
	local Dungeon = J.Dungeon
	self:spend(1)

	J.Invisibility.dispel(self)
	local enemy = self.enemy
	if J.Char.hit(self, enemy, true) then
		onHit(enemy)

		if not enemy:isAlive() and enemy == Dungeon.hero then
			J.Badges.validateDeathFromEnemyMagic()
			Dungeon.fail(self)
			J.GLog.n(J.Messages.get(J.Char, "kill", self:name()))
		end
	else
		enemy.sprite:showStatus(J.CharSprite.NEUTRAL, enemy:defenseVerb())
	end
end

-- the teleport away from the hero at half health, shared by the bright and dark fists
local function teleportAway(self: any)
	local Dungeon, Random, Actor, PathFinder = J.Dungeon, J.Random, J.Actor, J.PathFinder
	local level = Dungeon.level
	local i
	repeat
		i = Random.Int(level:length())
	until not (
			level.heroFOV[i]
			or level.solid[i]
			or Actor.findChar(i) ~= nil
			or PathFinder.getStep(i, level:exit(), level.passable) == -1
		)
	J.ScrollOfTeleportation.appear(self, i)
	self.state = self.WANDERING
end

-- ---------- YogFist.BrightFist (public static) ----------

local BrightFist = Class.new(PREFIX .. "BrightFist", YogFist)
YogFist.BrightFist = BrightFist

--used so resistances can differentiate between melee and magical attacks
local LightBeam = Class.new(PREFIX .. "BrightFist$LightBeam")
BrightFist.LightBeam = LightBeam

function BrightFist:init()
	YogFist.init(self)
	self.spriteClass = J.FistSprite.Bright

	self._properties:add(J.Char.Property.ELECTRIC)

	self.canRangedInMelee = false
end

function BrightFist:incrementRangedCooldown()
	--ranged attack has no cooldown
end

function BrightFist:zap()
	boltZap(self, function(enemy: any)
		local Blindness = J.Blindness
		enemy:damage(J.Random.NormalIntRange(10, 20), Class.make(LightBeam))
		J.Buff.prolong(enemy, Blindness, f32(Blindness.DURATION / 2))
	end)
end

function BrightFist:damage(dmg: number, src: any)
	local Dungeon, Blindness = J.Dungeon, J.Blindness
	local beforeHP = self.HP
	YogFist.damage(self, dmg, src)
	if self:isAlive() and beforeHP > self.HT // 2 and self.HP <= self.HT // 2 then
		self.HP = self.HT // 2
		J.Buff.prolong(Dungeon.hero, Blindness, f32(Blindness.DURATION * f32(1.5)))
		teleportAway(self)
		J.GameScene.flash(0x80FFFFFF)
		J.GLog.w(J.Messages.get(self, "teleport"))
	elseif not self:isAlive() then
		J.Buff.prolong(Dungeon.hero, Blindness, f32(Blindness.DURATION * 3))
		J.GameScene.flash(0x80FFFFFF)
	end
end

-- ---------- YogFist.DarkFist (public static) ----------

local DarkFist = Class.new(PREFIX .. "DarkFist", YogFist)
YogFist.DarkFist = DarkFist

--used so resistances can differentiate between melee and magical attacks
local DarkBolt = Class.new(PREFIX .. "DarkFist$DarkBolt")
DarkFist.DarkBolt = DarkBolt

function DarkFist:init()
	YogFist.init(self)
	self.spriteClass = J.FistSprite.Dark

	self.canRangedInMelee = false
end

function DarkFist:incrementRangedCooldown()
	--ranged attack has no cooldown
end

function DarkFist:zap()
	boltZap(self, function(enemy: any)
		enemy:damage(J.Random.NormalIntRange(10, 20), Class.make(DarkBolt))

		local l = enemy:buff(J.Light)
		if l ~= nil then
			l:weaken(50)
		end
	end)
end

function DarkFist:damage(dmg: number, src: any)
	local Dungeon = J.Dungeon
	local beforeHP = self.HP
	YogFist.damage(self, dmg, src)
	if self:isAlive() and beforeHP > self.HT // 2 and self.HP <= self.HT // 2 then
		self.HP = self.HT // 2
		local l = Dungeon.hero:buff(J.Light)
		if l ~= nil then
			l:detach()
		end
		teleportAway(self)
		J.GameScene.flash(0, false)
		J.GLog.w(J.Messages.get(self, "teleport"))
	elseif not self:isAlive() then
		local l = Dungeon.hero:buff(J.Light)
		if l ~= nil then
			l:detach()
		end
		J.GameScene.flash(0, false)
	end
end

return YogFist
