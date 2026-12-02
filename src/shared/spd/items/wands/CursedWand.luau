-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/CursedWand.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each effect is a static nested class of CursedWand, made once into the four effect lists, as the
-- original's static blocks do. `FX` keeps its name; its callback is a plain function.
-- WondrousResin's chance is its value with no trinket (0, or 1 while forcePositive is set).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

--helper class to contain all the cursed wand zapping logic, so the main wand class doesn't get huge.
local CursedWand = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.CursedWand")

-- GameScene.add(blob)
local function addBlob(gas: any)
	J.GameScene.add(gas)
end

-- GameScene.add(mob)
local function addMob(mob: any)
	J.GameScene.add(mob)
end

local function positiveCurseEffectChance(): number
	return J.WondrousResin.positiveCurseEffectChance()
end

local function newFlare(n: number, size: number): any
	return Class.make(J.Flare, n, size)
end

function CursedWand.cursedZap(origin: any, user: any, bolt: any, afterZap: () -> ())
	local positiveOnly = user == J.Dungeon.hero and J.Random.Float() < positiveCurseEffectChance()
	local effect = CursedWand.randomValidEffect(origin, user, bolt, positiveOnly)

	effect:FX(origin, user, bolt, function()
		effect:effect(origin, user, bolt, positiveOnly)
		afterZap()
	end)
end

function CursedWand.tryForWandProc(target: any, origin: any)
	if target ~= nil and target ~= J.Dungeon.hero and Class.isA(origin, J.Wand) then
		J.Wand.wandProcStatic(target, origin:buffedLvl(), 1)
	end
end

local tryForWandProc = CursedWand.tryForWandProc

--*** Cursed Effects ***

local CursedEffect = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.CursedWand$CursedEffect")
CursedWand.CursedEffect = CursedEffect

function CursedEffect:valid(_origin: any, _user: any, _bolt: any, _positiveOnly: boolean): boolean
	return true
end

function CursedEffect:FX(_origin: any, user: any, bolt: any, callback: () -> ())
	local MagicMissile = J.MagicMissile
	MagicMissile.boltFromChar(user.sprite.parent, MagicMissile.RAINBOW, user.sprite, bolt.collisionPos, callback)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function CursedEffect:effect(_origin: any, _user: any, _bolt: any, _positiveOnly: boolean): boolean
	error("CursedEffect.effect is abstract")
end

local function effectClass(name: string): any
	local cls = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.CursedWand$" .. name, CursedEffect)
	CursedWand[name] = cls
	return cls
end

-- an effect with no vfx calls its callback at once
local function noFX(_self: any, _origin: any, _user: any, _bolt: any, callback: () -> ())
	callback() --no vfx
end

-- common/uncommon/rare/v.rare have a 60/30/9/1% chance respectively
local EFFECT_CAT_CHANCES: any

local COMMON_EFFECTS: any, UNCOMMON_EFFECTS: any, RARE_EFFECTS: any, VERY_RARE_EFFECTS: any

local function randomValid(list: any, origin: any, user: any, bolt: any, positiveOnly: boolean): any
	local effect
	repeat
		effect = J.Random.element(list)
	until effect:valid(origin, user, bolt, positiveOnly)
	return effect
end

function CursedWand.randomEffect(): any
	local c = J.Random.chances(EFFECT_CAT_CHANCES)
	if c == 1 then
		return CursedWand.randomUncommonEffect()
	elseif c == 2 then
		return CursedWand.randomRareEffect()
	elseif c == 3 then
		return CursedWand.randomVeryRareEffect()
	else
		return CursedWand.randomCommonEffect()
	end
end

function CursedWand.randomValidEffect(origin: any, user: any, bolt: any, positiveOnly: boolean): any
	local c = J.Random.chances(EFFECT_CAT_CHANCES)
	if c == 1 then
		return CursedWand.randomValidUncommonEffect(origin, user, bolt, positiveOnly)
	elseif c == 2 then
		return CursedWand.randomValidRareEffect(origin, user, bolt, positiveOnly)
	elseif c == 3 then
		return CursedWand.randomValidVeryRareEffect(origin, user, bolt, positiveOnly)
	else
		return CursedWand.randomValidCommonEffect(origin, user, bolt, positiveOnly)
	end
end

--**********************
--*** Common Effects ***
--**********************

function CursedWand.randomCommonEffect(): any
	return J.Random.element(COMMON_EFFECTS)
end

function CursedWand.randomValidCommonEffect(origin: any, user: any, bolt: any, positiveOnly: boolean): any
	return randomValid(COMMON_EFFECTS, origin, user, bolt, positiveOnly)
end

local BurnAndFreeze = effectClass("BurnAndFreeze")
function BurnAndFreeze:effect(origin: any, user: any, bolt: any, positiveOnly: boolean): boolean
	local Buff = J.Buff
	local Burning = J.Burning
	local Frost = J.Frost
	local target = J.Actor.findChar(bolt.collisionPos)
	--doesn't affect caster if positive only
	if J.Random.Int(2) == 0 then
		if target ~= nil then
			Buff.affect(target, Burning):reignite(target)
		end
		if not positiveOnly then
			Buff.affect(user, Frost, Frost.DURATION)
		end
	else
		if not positiveOnly then
			Buff.affect(user, Burning):reignite(user)
		end
		if target ~= nil then
			Buff.affect(target, Frost, Frost.DURATION)
		end
	end
	tryForWandProc(target, origin)
	return true
end

local SpawnRegrowth = effectClass("SpawnRegrowth")
function SpawnRegrowth:effect(origin: any, _user: any, bolt: any, _positiveOnly: boolean): boolean
	local Actor = J.Actor
	if Actor.findChar(bolt.collisionPos) == nil then
		J.Dungeon.level:pressCell(bolt.collisionPos)
	end
	addBlob(J.Blob.seed(bolt.collisionPos, 30, J.Regrowth))
	tryForWandProc(Actor.findChar(bolt.collisionPos), origin)
	return true
end

local RandomTeleport = effectClass("RandomTeleport")
function RandomTeleport:valid(_origin: any, _user: any, bolt: any, positiveOnly: boolean): boolean
	local target = J.Actor.findChar(bolt.collisionPos)
	if positiveOnly and (target == nil or J.Char.hasProp(target, J.Char.Property.IMMOVABLE)) then
		return false
	end
	return true
end

--might be nice to have no fx if self teleports?

function RandomTeleport:effect(origin: any, user: any, bolt: any, positiveOnly: boolean): boolean
	local Char = J.Char
	local IMMOVABLE = Char.Property.IMMOVABLE
	local ScrollOfTeleportation = J.ScrollOfTeleportation
	local target = J.Actor.findChar(bolt.collisionPos)
	--can only teleport target if positive only
	if target ~= nil and not Char.hasProp(target, IMMOVABLE) and (positiveOnly or J.Random.Int(2) == 0) then
		ScrollOfTeleportation.teleportChar(target)
		tryForWandProc(target, origin)
		return true
	else
		if positiveOnly or user == nil or Char.hasProp(user, IMMOVABLE) then
			return false
		else
			ScrollOfTeleportation.teleportChar(user)
			return true
		end
	end
end

local RandomGas = effectClass("RandomGas")
function RandomGas:effect(origin: any, _user: any, bolt: any, _positiveOnly: boolean): boolean
	local Actor = J.Actor
	local Blob = J.Blob
	J.Sample.INSTANCE:play(J.Assets.Sounds.GAS)
	tryForWandProc(Actor.findChar(bolt.collisionPos), origin)
	if Actor.findChar(bolt.collisionPos) == nil then
		J.Dungeon.level:pressCell(bolt.collisionPos)
	end
	local r = J.Random.Int(3)
	if r == 1 then
		addBlob(Blob.seed(bolt.collisionPos, 500, J.ToxicGas))
	elseif r == 2 then
		addBlob(Blob.seed(bolt.collisionPos, 200, J.ParalyticGas))
	else
		addBlob(Blob.seed(bolt.collisionPos, 800, J.ConfusionGas))
	end
	return true
end

local RandomAreaEffect = effectClass("RandomAreaEffect")
function RandomAreaEffect:effect(origin: any, _user: any, bolt: any, _positiveOnly: boolean): boolean
	local Actor = J.Actor
	tryForWandProc(Actor.findChar(bolt.collisionPos), origin)
	if Actor.findChar(bolt.collisionPos) == nil then
		J.Dungeon.level:pressCell(bolt.collisionPos)
	end
	local r = J.Random.Int(3)
	if r == 1 then
		Class.make(J.ChillingTrap):set(bolt.collisionPos):activate()
	elseif r == 2 then
		Class.make(J.ShockingTrap):set(bolt.collisionPos):activate()
	else
		local BurningTrap = J.BurningTrap
		if BurningTrap ~= nil then
			Class.make(BurningTrap):set(bolt.collisionPos):activate()
		end
	end
	return true
end

local Bubbles = effectClass("Bubbles")
function Bubbles:FX(_origin: any, user: any, bolt: any, callback: () -> ())
	local MagicMissile = J.MagicMissile
	-- MagicMissile.SPECK + Speck.BUBBLE, once both are ported
	local kind = MagicMissile.SPECK + J.Speck.BUBBLE
	MagicMissile.boltFromChar(user.sprite.parent, kind, user.sprite, bolt.collisionPos, callback)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function Bubbles:effect(origin: any, _user: any, bolt: any, _positiveOnly: boolean): boolean
	local Actor = J.Actor
	local Dungeon = J.Dungeon
	if Actor.findChar(bolt.collisionPos) == nil then
		Dungeon.level:pressCell(bolt.collisionPos)
	end
	tryForWandProc(Actor.findChar(bolt.collisionPos), origin)
	local Speck = J.Speck
	for _, i in J.PathFinder.NEIGHBOURS9 do
		if not Dungeon.level.solid[bolt.collisionPos + i] then
			J.CellEmitter.get(bolt.collisionPos + i):start(Speck.factory(Speck.BUBBLE), f32(0.25), 40)
		end
	end
	return true
end

local RandomWand = effectClass("RandomWand")
function RandomWand:init()
	self.wand = nil
end

function RandomWand:valid(origin: any, user: any, bolt: any, positiveOnly: boolean): boolean
	--only trigger this one if cursed zap fx are coming from a wand
	return CursedEffect.valid(self, origin, user, bolt, positiveOnly) and Class.isA(origin, J.Wand)
end

function RandomWand:FX(_origin: any, _user: any, bolt: any, callback: () -> ())
	if self.wand == nil then
		local Generator = J.Generator
		self.wand = Generator.randomUsingDefaults(Generator.Category.WAND)
	end
	self.wand:fx(bolt, callback)
end

function RandomWand:effect(origin: any, _user: any, bolt: any, _positiveOnly: boolean): boolean
	if self.wand == nil then
		local Generator = J.Generator
		self.wand = Generator.randomUsingDefaults(Generator.Category.WAND)
	end
	if Class.isA(origin, J.Wand) then
		self.wand:upgrade(origin:level())
	else
		self.wand:upgrade(J.Dungeon.scalingDepth() // 5)
	end
	self.wand.levelKnown = false
	self.wand:onZap(bolt)
	self.wand = nil
	return true
end

local SelfOoze = effectClass("SelfOoze")
SelfOoze.FX = noFX

function SelfOoze:effect(_origin: any, user: any, _bolt: any, positiveOnly: boolean): boolean
	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	local Ooze = J.Ooze
	PathFinder.buildDistanceMap(user.pos, J.BArray.not_(Dungeon.level.solid, nil), 2)
	local distance = PathFinder.distance
	for i = 0, distance.length - 1 do
		if distance[i] < Jm.INT_MAX then
			J.Splash.at(i, 0x000000, 5)
			local ch = J.Actor.findChar(i)
			--does not harm hero or allies when positive only
			if ch ~= nil and (not positiveOnly or ch.alignment ~= J.Char.Alignment.ALLY) then
				J.Buff.affect(ch, Ooze):set(Ooze.DURATION)
			end
		end
	end
	J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
	return true
end

--************************
--*** Uncommon Effects ***
--************************

function CursedWand.randomUncommonEffect(): any
	return J.Random.element(UNCOMMON_EFFECTS)
end

function CursedWand.randomValidUncommonEffect(origin: any, user: any, bolt: any, positiveOnly: boolean): any
	return randomValid(UNCOMMON_EFFECTS, origin, user, bolt, positiveOnly)
end

local RandomPlant = effectClass("RandomPlant")
function RandomPlant:valid(_origin: any, _user: any, bolt: any, _positiveOnly: boolean): boolean
	local Dungeon = J.Dungeon
	local pos = bolt.collisionPos

	if
		Dungeon.level.map[pos] ~= J.Terrain.ALCHEMY
		and not Dungeon.level.pit[pos]
		and Dungeon.level.traps:get(pos) == nil
		and not Dungeon.isChallenged(J.Challenges.NO_HERBALISM)
	then
		return true
	else
		return false
	end
end

function RandomPlant:effect(origin: any, user: any, bolt: any, positiveOnly: boolean): boolean
	if self:valid(origin, user, bolt, positiveOnly) then
		tryForWandProc(J.Actor.findChar(bolt.collisionPos), origin)
		local Generator = J.Generator
		J.Dungeon.level:plant(Generator.randomUsingDefaults(Generator.Category.SEED), bolt.collisionPos)
		return true
	else
		return false
	end
end

local HealthTransfer = effectClass("HealthTransfer")
function HealthTransfer:valid(_origin: any, _user: any, bolt: any, _positiveOnly: boolean): boolean
	return J.Actor.findChar(bolt.collisionPos) ~= nil
end

function HealthTransfer:effect(origin: any, user: any, bolt: any, positiveOnly: boolean): boolean
	local Dungeon = J.Dungeon
	local target = J.Actor.findChar(bolt.collisionPos)
	if target ~= nil then
		local damage = Dungeon.scalingDepth() * 2
		local toHeal, toDamage

		--can only harm target if positive only
		if positiveOnly or J.Random.Int(2) == 0 then
			toHeal = user
			toDamage = target
		else
			toHeal = target
			toDamage = user
		end
		toHeal.HP = math.min(toHeal.HT, toHeal.HP + damage // 2)
		local Speck = J.Speck
		toHeal.sprite:emitter():burst(Speck.factory(Speck.HEALING), 3)
		toHeal.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(damage // 2), J.FloatingText.HEALING)

		toDamage:damage(damage, Class.make(CursedWand))
		toDamage.sprite:emitter():start(J.ShadowParticle.UP, f32(0.05), 10)

		local Sample = J.Sample
		if toDamage == Dungeon.hero then
			Sample.INSTANCE:play(J.Assets.Sounds.CURSED)
			if not toDamage:isAlive() then
				if user == Dungeon.hero and origin ~= nil then
					J.Badges.validateDeathFromFriendlyMagic()
					Dungeon.fail(origin)
					J.GLog.n(J.Messages.get(CursedWand, "ondeath", origin:name()))
				else
					J.Badges.validateDeathFromEnemyMagic()
					Dungeon.fail(toHeal)
				end
			end
		else
			Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
		end
		tryForWandProc(target, origin)
		return true
	else
		return false
	end
end

local Explosion = effectClass("Explosion")
function Explosion:effect(origin: any, _user: any, bolt: any, _positiveOnly: boolean): boolean
	local ConjuredBomb = J.Bomb.ConjuredBomb
	if ConjuredBomb ~= nil then
		Class.make(ConjuredBomb):explode(bolt.collisionPos)
	end
	tryForWandProc(J.Actor.findChar(bolt.collisionPos), origin)
	return true
end

-- the hero died to a cursed effect: of the user's own wand, or of an enemy's magic
local function heroDied(origin: any, user: any)
	local Dungeon = J.Dungeon
	if user == Dungeon.hero and origin ~= nil then
		J.Badges.validateDeathFromFriendlyMagic()
		Dungeon.fail(origin)
		J.GLog.n(J.Messages.get(CursedWand, "ondeath", origin:name()))
	else
		J.Badges.validateDeathFromEnemyMagic()
		Dungeon.fail(user)
	end
end

local LightningBolt = effectClass("LightningBolt")
function LightningBolt:FX(_origin: any, user: any, bolt: any, callback: () -> ())
	local ch = J.Actor.findChar(bolt.collisionPos)
	if ch ~= nil then
		user.sprite.parent:addToFront(Class.make(J.Lightning, user.sprite:center(), ch.sprite:center(), nil))
	else
		user.sprite.parent:addToFront(
			Class.make(
				J.Lightning,
				user.sprite:center(),
				J.DungeonTilemap.raisedTileCenterToWorld(bolt.collisionPos),
				nil
			)
		)
	end
	J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
	callback()
end

function LightningBolt:effect(origin: any, user: any, bolt: any, positiveOnly: boolean): boolean
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Buff = J.Buff
	local width = Dungeon.level:width()
	local parent = user.sprite.parent

	local affected = Class.make(J.ArrayList)

	parent:add(Class.make(J.Lightning, user.pos - 1, user.pos + 1, nil))
	parent:add(Class.make(J.Lightning, user.pos - width, user.pos + width, nil))
	parent:add(Class.make(J.Lightning, user.pos - 1 - width, user.pos + 1 + width, nil))
	parent:add(Class.make(J.Lightning, user.pos - 1 + width, user.pos + 1 - width, nil))
	for _, i in J.PathFinder.NEIGHBOURS9 do
		if Actor.findChar(user.pos + i) ~= nil then
			affected:add(Actor.findChar(user.pos + i))
		end
	end

	local pos = bolt.collisionPos
	parent:add(Class.make(J.Lightning, pos - 1, user.pos + 1, nil))
	parent:add(Class.make(J.Lightning, pos - width, pos + width, nil))
	parent:add(Class.make(J.Lightning, pos - 1 - width, pos + 1 + width, nil))
	parent:add(Class.make(J.Lightning, pos - 1 + width, pos + 1 - width, nil))
	for _, i in J.PathFinder.NEIGHBOURS9 do
		if Actor.findChar(pos + i) ~= nil and not affected:contains(Actor.findChar(pos + i)) then
			affected:add(Actor.findChar(pos + i))
		end
	end

	tryForWandProc(Actor.findChar(bolt.collisionPos), origin)

	for _, ch in affected do
		if Class.isA(ch, J.Hero) then
			local Recharging = J.Recharging
			Buff.prolong(ch, Recharging, f32(Recharging.DURATION / f32(3)))
			J.ScrollOfRecharging.charge(ch)
			local SpellSprite = J.SpellSprite
			SpellSprite.show(ch, SpellSprite.CHARGE)
		end
		--does not harm allies if positive only
		if ch.alignment ~= J.Char.Alignment.ALLY or not positiveOnly then
			--shocking dart damage and a little stun
			ch:damage(
				J.Random.NormalIntRange(5 + Dungeon.scalingDepth() // 4, 10 + Dungeon.scalingDepth() // 4),
				Class.make(J.Electricity)
			)
			if ch:isAlive() then
				local Paralysis = J.Paralysis
				Buff.affect(ch, Paralysis, f32(Paralysis.DURATION / f32(2)))
			elseif ch == Dungeon.hero then
				heroDied(origin, user)
			end
		end
	end

	return true
end

local Geyser = effectClass("Geyser")
function Geyser:effect(origin: any, user: any, bolt: any, _positiveOnly: boolean): boolean
	tryForWandProc(J.Actor.findChar(bolt.collisionPos), origin)
	local GeyserTrap = J.GeyserTrap
	if GeyserTrap ~= nil then
		local geyser = Class.make(GeyserTrap)
		geyser.pos = bolt.collisionPos
		geyser.source = if origin == nil then user else origin
		geyser:activate()
	end
	return true
end

local SummonSheep = effectClass("SummonSheep")
function SummonSheep:effect(origin: any, _user: any, bolt: any, _positiveOnly: boolean): boolean
	tryForWandProc(J.Actor.findChar(bolt.collisionPos), origin)
	Class.make(J.FlockTrap):set(bolt.collisionPos):activate()
	return true
end

local Levitate = effectClass("Levitate")
function Levitate:valid(_origin: any, _user: any, bolt: any, positiveOnly: boolean): boolean
	return positiveOnly or J.Actor.findChar(bolt.collisionPos) ~= nil
end

function Levitate:effect(_origin: any, user: any, bolt: any, positiveOnly: boolean): boolean
	local Levitation = J.Levitation
	local ch = J.Actor.findChar(bolt.collisionPos)
	if
		(not positiveOnly or Class.isA(ch, J.Piranha))
		and ch ~= nil
		and not ch.flying
		and not J.Char.hasProp(ch, J.Char.Property.IMMOVABLE)
	then
		J.Buff.affect(ch, Levitation, Levitation.DURATION)
	else
		J.Buff.affect(user, Levitation, Levitation.DURATION)
	end
	return true
end

local Alarm = effectClass("Alarm")
Alarm.FX = noFX

function Alarm:effect(_origin: any, user: any, _bolt: any, positiveOnly: boolean): boolean
	for _, mob in J.Dungeon.level.mobs do
		mob:beckon(user.pos)
	end
	local Speck = J.Speck
	user.sprite:centerEmitter():start(Speck.factory(Speck.SCREAM), f32(0.3), 3)
	local Sample = J.Sample
	if positiveOnly then
		J.Buff.affect(user, J.ScrollOfChallenge.ChallengeArena):setup(user.pos)
		Sample.INSTANCE:play(J.Assets.Sounds.CHALLENGE)
	else
		Sample.INSTANCE:play(J.Assets.Sounds.ALERT)
	end
	return true
end

--********************
--*** Rare Effects ***
--********************

function CursedWand.randomRareEffect(): any
	return J.Random.element(RARE_EFFECTS)
end

function CursedWand.randomValidRareEffect(origin: any, user: any, bolt: any, positiveOnly: boolean): any
	return randomValid(RARE_EFFECTS, origin, user, bolt, positiveOnly)
end

local SheepPolymorph = effectClass("SheepPolymorph")
function SheepPolymorph:valid(_origin: any, _user: any, bolt: any, _positiveOnly: boolean): boolean
	local Char = J.Char
	local ch = J.Actor.findChar(bolt.collisionPos)
	if
		ch ~= nil
		and not Class.isA(ch, J.Hero)
		--ignores bosses, questgivers, rat king, etc.
		and not ch:properties():contains(Char.Property.BOSS)
		and not ch:properties():contains(Char.Property.MINIBOSS)
		and not (Class.isA(ch, J.NPC) and ch.alignment == Char.Alignment.NEUTRAL)
	then
		return true
	else
		return false
	end
end

function SheepPolymorph:effect(origin: any, user: any, bolt: any, positiveOnly: boolean): boolean
	if self:valid(origin, user, bolt, positiveOnly) then
		local Dungeon = J.Dungeon
		local ch = J.Actor.findChar(bolt.collisionPos)
		local sheep = Class.make(J.Sheep)
		sheep:initialize(10)
		sheep.pos = ch.pos
		ch:destroy()
		ch.sprite:killAndErase()
		Dungeon.level.mobs:remove(ch)
		J.TargetHealthIndicator.instance:target(nil)
		addMob(sheep)
		local Speck = J.Speck
		J.CellEmitter.get(sheep.pos):burst(Speck.factory(Speck.WOOL), 4)
		local Sample = J.Sample
		Sample.INSTANCE:play(J.Assets.Sounds.PUFF)
		Sample.INSTANCE:play(J.Assets.Sounds.SHEEP)
		Dungeon.level:occupyCell(sheep)
		return true
	else
		return false
	end
end

local CurseEquipment = effectClass("CurseEquipment")
function CurseEquipment:effect(_origin: any, user: any, bolt: any, positiveOnly: boolean): boolean
	--hexes target if positive only or user isn't hero
	if positiveOnly or not Class.isA(user, J.Hero) then
		local ch = J.Actor.findChar(bolt.collisionPos)
		if ch ~= nil then
			local Hex = J.Hex
			J.Buff.affect(ch, Hex, Hex.DURATION)
		end
		return true
	else
		local CursingTrap = J.CursingTrap
		if CursingTrap ~= nil then
			CursingTrap.curse(user)
		end
		return true
	end
end

local InterFloorTeleport = effectClass("InterFloorTeleport")
InterFloorTeleport.FX = noFX

function InterFloorTeleport:effect(_origin: any, user: any, _bolt: any, positiveOnly: boolean): boolean
	local Dungeon = J.Dungeon
	if not positiveOnly and Dungeon.depth > 1 and Dungeon.interfloorTeleportAllowed() and user == Dungeon.hero then
		--starting from 10 floors up (or floor 1), each floor has 1 more weight
		local depths = J.JArray.new(Dungeon.depth - 1, 0)
		local start = math.max(1, Dungeon.depth - 10)
		for i = start, Dungeon.depth - 1 do
			depths[i - 1] = i - start + 1
		end
		local depth = 1 + J.Random.chances(depths)

		J.Level.beforeTransition()
		local InterlevelScene = J.InterlevelScene
		InterlevelScene.mode = InterlevelScene.Mode.RETURN
		InterlevelScene.returnDepth = depth
		InterlevelScene.returnBranch = 0
		InterlevelScene.returnPos = -1
		J.Game.switchScene(InterlevelScene)

	--scroll of teleportation if positive only, or inter-floor teleport disallowed
	else
		J.ScrollOfTeleportation.teleportChar(user)
	end
	return true
end

local SummonMonsters = effectClass("SummonMonsters")
function SummonMonsters:effect(_origin: any, user: any, bolt: any, positiveOnly: boolean): boolean
	local Dungeon = J.Dungeon
	--mirror images if positive only and user is hero
	if positiveOnly and user == Dungeon.hero then
		J.ScrollOfMirrorImage.spawnImages(Dungeon.hero, bolt.collisionPos, 2)
	else
		Class.make(J.SummoningTrap):set(bolt.collisionPos):activate()
	end
	return true
end

local FireBall = effectClass("FireBall")
function FireBall:effect(origin: any, _user: any, bolt: any, positiveOnly: boolean): boolean
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local Actor = J.Actor
	local Burning = J.Burning

	local c = level:cellToPoint(bolt.collisionPos)
	local fieldOfView = J.JArray.new(level:length(), false)
	J.ShadowCaster.castShadow(c.x, c.y, level:width(), fieldOfView, level.solid, 3)

	tryForWandProc(Actor.findChar(bolt.collisionPos), origin)

	for i = 0, level:length() - 1 do
		if fieldOfView[i] and not level.solid[i] then
			--does not directly harm allies
			if positiveOnly and Actor.findChar(i) ~= nil and Actor.findChar(i).alignment == J.Char.Alignment.ALLY then
				continue
			end

			J.CellEmitter.get(i):burst(J.FlameParticle.FACTORY, 10)
			if Actor.findChar(i) ~= nil then
				local ch = Actor.findChar(i)
				local burning = J.Buff.affect(ch, Burning)
				burning:reignite(ch)
				local dmg = J.Random.NormalIntRange(5 + Dungeon.scalingDepth(), 10 + Dungeon.scalingDepth() * 2)
				ch:damage(dmg, burning)
			end
			if level.flamable[i] then
				addBlob(J.Blob.seed(i, 4, J.Fire))
			end
		end
	end
	J.WandOfBlastWave.BlastWave.blast(bolt.collisionPos, 6)
	local Sample = J.Sample
	Sample.INSTANCE:play(J.Assets.Sounds.BLAST)
	Sample.INSTANCE:play(J.Assets.Sounds.BURNING)

	return false
end

local ConeOfColors = effectClass("ConeOfColors")
function ConeOfColors:init()
	self.cone = nil
end

function ConeOfColors:FX(_origin: any, user: any, bolt: any, callback: () -> ())
	local Ballistica = J.Ballistica

	--need to re-do bolt as it should go through chars
	bolt = Class.make(Ballistica, bolt.sourcePos, bolt.collisionPos, Ballistica.STOP_SOLID)

	self.cone = Class.make(J.ConeAOE, bolt, 8, 90, Ballistica.STOP_SOLID)

	local MagicMissile = J.MagicMissile
	local longestRay = nil
	for _, ray in self.cone.outerRays do
		if longestRay == nil or ray.dist > longestRay.dist then
			longestRay = ray
		end
		user.sprite.parent
			:recycle(MagicMissile)
			:reset(MagicMissile.RAINBOW_CONE, user.sprite, ray.path:get(ray.dist), nil)
	end

	--final zap at half distance of the longest ray, for timing of the actual effect
	MagicMissile.boltFromChar(
		user.sprite.parent,
		MagicMissile.RAINBOW_CONE,
		user.sprite,
		longestRay.path:get(longestRay.dist // 2),
		callback
	)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function ConeOfColors:effect(origin: any, user: any, bolt: any, positiveOnly: boolean): boolean
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Buff = J.Buff
	local Random = J.Random

	local affectedChars = Class.make(J.ArrayList)
	if self.cone == nil and Actor.findChar(bolt.collisionPos) ~= nil then
		--cone may be null in cases like chaos elemental melee
		affectedChars:add(Actor.findChar(bolt.collisionPos))
	else
		for _, cell in self.cone.cells do
			if cell == user.pos then
				continue
			end
			if Actor.findChar(cell) ~= nil then
				affectedChars:add(Actor.findChar(cell))
			end
		end
	end

	tryForWandProc(Actor.findChar(bolt.collisionPos), origin)

	local Splash = J.Splash
	for _, ch in affectedChars do
		--positive only does not harm allies
		if positiveOnly and ch.alignment == J.Char.Alignment.ALLY then
			continue
		else
			local dmg = Random.NormalIntRange(5 + Dungeon.scalingDepth(), 10 + Dungeon.scalingDepth() * 2)
			local r = Random.Int(5)
			if r == 1 then
				local Frost = J.Frost
				ch:damage(dmg, Class.make(Frost))
				if ch:isAlive() then
					Buff.affect(ch, Frost, Frost.DURATION)
				end
				Splash.at(ch.sprite:center(), 0xFFB2D6FF, 20)
			elseif r == 2 then
				local poison = Buff.affect(ch, J.Poison)
				poison:set(4 + Dungeon.scalingDepth() // 2)
				ch:damage(dmg, poison)
				ch.sprite:emitter():burst(J.PoisonParticle.SPLASH, 20)
			elseif r == 3 then
				local Ooze = J.Ooze
				local ooze = Buff.affect(ch, Ooze)
				ooze:set(Ooze.DURATION)
				ch:damage(dmg, ooze)
				Splash.at(ch.sprite:center(), 0x000000, 20)
			elseif r == 4 then
				ch:damage(dmg, Class.make(J.Electricity))
				if ch:isAlive() then
					local Paralysis = J.Paralysis
					Buff.affect(ch, Paralysis, Paralysis.DURATION)
				end
				ch.sprite:emitter():burst(J.SparkParticle.FACTORY, 20)
			else
				local burning = Buff.affect(ch, J.Burning)
				burning:reignite(ch)
				ch:damage(dmg, burning)
				ch.sprite:emitter():burst(J.FlameParticle.FACTORY, 20)
			end

			if ch == Dungeon.hero and not ch:isAlive() then
				heroDied(origin, user)
			end
		end
	end
	return true
end

local MassInvuln = effectClass("MassInvuln")
MassInvuln.FX = noFX

function MassInvuln:effect(_origin: any, user: any, _bolt: any, _positiveOnly: boolean): boolean
	local Buff = J.Buff
	for _, ch in J.Actor.chars() do
		Buff.affect(ch, J.Invulnerability, 10)
		Buff.affect(ch, J.Bless, J.Bless.DURATION)
	end

	newFlare(5, 48):color(0xFFFF00, true):show(user.sprite, 3)
	J.GameScene.flash(0x80FFFF40)
	J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
	J.GLog.p(J.Messages.get(CursedWand, "mass_invuln"))

	return true
end

local Petrify = effectClass("Petrify")
function Petrify:valid(_origin: any, user: any, _bolt: any, _positiveOnly: boolean): boolean
	return user == J.Dungeon.hero
end

Petrify.FX = noFX

function Petrify:effect(_origin: any, user: any, _bolt: any, _positiveOnly: boolean): boolean
	J.Buff.affect(user, J.TimeStasis, 100)
	J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)

	local Speck = J.Speck
	user.sprite:emitter():burst(Speck.factory(Speck.STEAM), 10)
	J.GLog.w(J.Messages.get(CursedWand, "petrify"))

	return true
end

--*************************
--*** Very Rare Effects ***
--*************************

function CursedWand.randomVeryRareEffect(): any
	return J.Random.element(VERY_RARE_EFFECTS)
end

function CursedWand.randomValidVeryRareEffect(origin: any, user: any, bolt: any, positiveOnly: boolean): any
	return randomValid(VERY_RARE_EFFECTS, origin, user, bolt, positiveOnly)
end

local ForestFire = effectClass("ForestFire")
function ForestFire:effect(_origin: any, user: any, _bolt: any, positiveOnly: boolean): boolean
	local Dungeon = J.Dungeon
	local Blob = J.Blob
	for i = 0, Dungeon.level:length() - 1 do
		addBlob(Blob.seed(i, 15, J.Regrowth))
	end

	newFlare(8, 32):color(0xFFFF66, true):show(user.sprite, 2)
	J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
	J.GLog.p(J.Messages.get(CursedWand, "grass"))
	--only grass, no fire, if positive only
	if not positiveOnly then
		J.GLog.w(J.Messages.get(CursedWand, "fire"))
		repeat
			addBlob(Blob.seed(Dungeon.level:randomDestination(nil), 10, J.Fire))
		until J.Random.Int(5) == 0
	end
	return true
end

local SpawnGoldenMimic = effectClass("SpawnGoldenMimic")
function SpawnGoldenMimic:effect(_origin: any, _user: any, bolt: any, positiveOnly: boolean): boolean
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Random = J.Random
	local ch = Actor.findChar(bolt.collisionPos)
	local spawnCell = bolt.collisionPos
	if ch ~= nil then
		local candidates = Class.make(J.ArrayList)
		for _, n in J.PathFinder.NEIGHBOURS8 do
			local cell = bolt.collisionPos + n
			if Dungeon.level.passable[cell] and Actor.findChar(cell) == nil then
				candidates:add(cell)
			end
		end
		if not candidates:isEmpty() then
			spawnCell = Random.element(candidates)
		else
			return false
		end
	end

	local mimic = J.Mimic.spawnAt(spawnCell, J.GoldenMimic, false)
	mimic:stopHiding()
	mimic.alignment = J.Char.Alignment.ENEMY
	--play vfx/sfx manually as mimic isn't in the scene yet
	J.Sample.INSTANCE:play(J.Assets.Sounds.MIMIC, 1, f32(0.85))
	local Speck = J.Speck
	J.CellEmitter.get(mimic.pos):burst(Speck.factory(Speck.STAR), 10)
	mimic.items:clear()
	addMob(mimic)

	--mimic is enthralled, but also contains no extra reward, if positive only
	if positiveOnly then
		J.Buff.affect(mimic, J.ScrollOfSirensSong.Enthralled)
	else
		local Generator = J.Generator
		local Category = Generator.Category
		local reward
		repeat
			reward = Generator.randomUsingDefaults(
				Random.oneOf(Category.WEAPON, Category.ARMOR, Category.RING, Category.WAND)
			)
		until reward:level() >= 1
		mimic.items:add(reward)
	end

	Dungeon.level:occupyCell(mimic)

	return true
end

local AbortRetryFail = effectClass("AbortRetryFail")
function AbortRetryFail:effect(_origin: any, _user: any, _bolt: any, _positiveOnly: boolean): boolean
	--appears to crash the game (actually just closes it)
	local ok, err = pcall(J.Dungeon.saveAll)
	if not ok then
		if Jm.catches(err, "IOException") then
			J.ShatteredPixelDungeon.reportException(err)
			--maybe don't kill the game if the save failed, just do nothing
			return false
		end
		error(err, 0)
	end
	local Messages = J.Messages
	if Messages.lang() ~= J.Languages.ENGLISH then
		--Don't bother doing this joke to none-english speakers, I doubt it would translate.
		--we still consider the effect valid here though as it's cosmetic anyway
		return false
	else
		J.ShatteredPixelDungeon.runOnRenderThread(function()
			local WndOptions = J.WndOptions
			local Icons = J.Icons
			local wnd = Class.make(
				WndOptions,
				Icons.get(Icons.WARNING),
				"CURSED WAND ERROR",
				"this application will now self-destruct",
				"abort",
				"retry",
				"fail"
			)
			wnd.onSelect = function(_: any, _index: number)
				J.Game.instance:finish()
			end
			wnd.onBackPressed = function(_: any)
				--do nothing
			end
			J.GameScene.show(wnd)
		end)
		return false
	end
end

local RandomTransmogrify = effectClass("RandomTransmogrify")
function RandomTransmogrify:valid(origin: any, user: any, _bolt: any, positiveOnly: boolean): boolean
	local Dungeon = J.Dungeon
	if positiveOnly then
		return true
	elseif origin == nil or origin.unique or user ~= Dungeon.hero or not Dungeon.hero.belongings:contains(origin) then
		return false
	else
		return true
	end
end

function RandomTransmogrify:effect(origin: any, user: any, _bolt: any, positiveOnly: boolean): boolean
	local Dungeon = J.Dungeon
	--triggers metamorph effect if positive only
	if positiveOnly then
		J.GameScene.show(Class.make(J.ScrollOfMetamorphosis.WndMetamorphChoose))
		return true
	end

	--skips this effect if there is no item to transmogrify
	if origin == nil or user ~= Dungeon.hero or not Dungeon.hero.belongings:contains(origin) then
		return false
	end
	if origin:isEquipped(Dungeon.hero) and Class.isA(origin, J.EquipableItem) then
		origin.cursed = false
		origin:doUnequip(Dungeon.hero, false)
	else
		origin:detach(Dungeon.hero.belongings.backpack)
	end
	local Generator = J.Generator
	local Category = Generator.Category
	local result
	repeat
		result = Generator.randomUsingDefaults(
			J.Random.oneOf(Category.WEAPON, Category.ARMOR, Category.RING, Category.ARTIFACT)
		)
	until not result.cursed
	if result:isUpgradable() then
		result:upgrade()
	end
	result.cursed = true
	result.cursedKnown = true
	if Class.isA(origin, J.Wand) then
		J.GLog.w(J.Messages.get(CursedWand, "transmogrify_wand"))
	else
		J.GLog.w(J.Messages.get(CursedWand, "transmogrify_other"))
	end
	Dungeon.level:drop(result, user.pos).sprite:drop()
	return true
end

local HeroShapeShift = effectClass("HeroShapeShift")
function HeroShapeShift:valid(_origin: any, user: any, bolt: any, _positiveOnly: boolean): boolean
	return Class.isA(user, J.Hero) or Class.isA(J.Actor.findChar(bolt.collisionPos), J.Hero)
end

function HeroShapeShift:effect(_origin: any, user: any, bolt: any, _positiveOnly: boolean): boolean
	local HeroDisguise = J.HeroDisguise
	local Hero = J.Hero
	if Class.isA(user, Hero) then
		J.Buff.affect(user, HeroDisguise, HeroDisguise.DURATION)
		J.GLog.w(J.Messages.get(CursedWand, "disguise"))
		return true
	elseif Class.isA(J.Actor.findChar(bolt.collisionPos), Hero) then
		J.Buff.affect(J.Actor.findChar(bolt.collisionPos), HeroDisguise, HeroDisguise.DURATION)
		J.GLog.w(J.Messages.get(CursedWand, "disguise"))
		return true
	end
	return false
end

local SuperNova = effectClass("SuperNova")
function SuperNova:effect(_origin: any, _user: any, bolt: any, positiveOnly: boolean): boolean
	local nova = J.Buff.append(J.Dungeon.hero, J.SuperNovaTracker)
	nova.pos = bolt.collisionPos
	nova.harmsAllies = not positiveOnly
	if positiveOnly then
		J.GLog.p(J.Messages.get(CursedWand, "supernova_positive"))
	else
		J.GLog.w(J.Messages.get(CursedWand, "supernova"))
	end

	return true
end

local SinkHole = effectClass("SinkHole")
function SinkHole:valid(_origin: any, _user: any, _bolt: any, _positiveOnly: boolean): boolean
	local Dungeon = J.Dungeon
	--can't happen on floors where chasms aren't allowed
	if Dungeon.bossLevel() or Dungeon.depth > 25 or Dungeon.branch ~= 0 then
		return false
	end
	return true
end

SinkHole.FX = noFX

function SinkHole:effect(_origin: any, user: any, _bolt: any, positiveOnly: boolean): boolean
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local PathFinder = J.PathFinder
	local BArray = J.BArray
	local passable = BArray.not_(level.solid, nil)
	BArray.or_(passable, level.passable, passable)
	PathFinder.buildDistanceMap(user.pos, passable, 5)
	local positions = Class.make(J.ArrayList)
	local distance = PathFinder.distance
	for i = 0, distance.length - 1 do
		if distance[i] < Jm.INT_MAX then
			if not level.solid[i] or level.passable[i] then
				J.CellEmitter.floor(i):burst(J.PitfallParticle.FACTORY4, 8)
				positions:add(i)
			end
		end
	end
	local DelayedPit = J.PitfallTrap.DelayedPit
	local p = nil
	if DelayedPit ~= nil then
		p = J.Buff.append(Dungeon.hero, DelayedPit, 1)
		p.depth = Dungeon.depth
		p.branch = Dungeon.branch
		p:setPositions(positions)
	end

	--effect does not harm hero/allies if positive only
	if positiveOnly then
		if p ~= nil then
			p.ignoreAllies = true
		end
		J.GLog.p(J.Messages.get(CursedWand, "sinkhole_positive"))
	else
		J.GLog.w(J.Messages.get(CursedWand, "sinkhole"))
	end
	return true
end

local GravityChaos = effectClass("GravityChaos")
GravityChaos.FX = noFX

function GravityChaos:effect(_origin: any, user: any, _bolt: any, positiveOnly: boolean): boolean
	J.Buff.append(user, J.GravityChaosTracker).positiveOnly = positiveOnly
	J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
	if positiveOnly then
		J.GLog.p(J.Messages.get(CursedWand, "gravity_positive"))
	else
		J.GLog.w(J.Messages.get(CursedWand, "gravity"))
	end
	return true
end

-- the effect lists, as the original's static blocks fill them
local function list(...: any): any
	local l = Class.make(J.ArrayList)
	for _, cls in { ... } do
		l:add(Class.make(cls))
	end
	return l
end

function CursedWand.__clinit()
	EFFECT_CAT_CHANCES = J.JArray.of(60, 30, 9, 1)
	COMMON_EFFECTS =
		list(BurnAndFreeze, SpawnRegrowth, RandomTeleport, RandomGas, RandomAreaEffect, Bubbles, RandomWand, SelfOoze)
	UNCOMMON_EFFECTS = list(RandomPlant, HealthTransfer, Explosion, LightningBolt, Geyser, SummonSheep, Levitate, Alarm)
	RARE_EFFECTS = list(
		SheepPolymorph,
		CurseEquipment,
		InterFloorTeleport,
		SummonMonsters,
		FireBall,
		ConeOfColors,
		MassInvuln,
		Petrify
	)
	VERY_RARE_EFFECTS = list(
		ForestFire,
		SpawnGoldenMimic,
		AbortRetryFail,
		RandomTransmogrify,
		HeroShapeShift,
		SuperNova,
		SinkHole,
		GravityChaos
	)
end

return CursedWand
