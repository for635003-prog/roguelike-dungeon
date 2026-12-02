-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/Ratmogrify.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local Ratmogrify = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.Ratmogrify", ArmorAbility)

local Mob = J.Mob
local TransmogRat =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.Ratmogrify$TransmogRat", Mob)
Ratmogrify.TransmogRat = TransmogRat

function Ratmogrify:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 50
end

--this is sort of hacky, but we need it to know when to use alternate name/icon for heroic energy
Ratmogrify.useRatroicEnergy = false

function Ratmogrify:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Ratmogrify:targetedPos(_user: any, dst: number): number
	return dst
end

function Ratmogrify:activate(armor: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local Actor = J.Actor
	local Dungeon = J.Dungeon
	local Char = J.Char
	local Talent = J.Talent
	local Buff = J.Buff
	local GLog = J.GLog
	local Messages = J.Messages
	local GameScene = J.GameScene
	local Speck = J.Speck
	local Sounds = J.Assets.Sounds

	local ch = Actor.findChar(target)

	if ch == nil or not Dungeon.level.heroFOV[target] then
		GLog.w(Messages.get(self, "no_target"))
		return
	elseif ch == hero then
		if not hero:hasTalent(Talent.RATFORCEMENTS) then
			GLog.w(Messages.get(self, "self_target"))
			return
		else
			local spawnPoints = Class.make(J.ArrayList)

			local NEIGHBOURS8 = J.PathFinder.NEIGHBOURS8
			for i = 0, NEIGHBOURS8.length - 1 do
				local p = hero.pos + NEIGHBOURS8[i]
				if Actor.findChar(p) == nil and Dungeon.level.passable[p] then
					spawnPoints:add(p)
				end
			end

			local ratsToSpawn = hero:pointsInTalent(Talent.RATFORCEMENTS)

			while ratsToSpawn > 0 and spawnPoints:size() > 0 do
				local index = J.Random.index(spawnPoints)

				local rat = Class.make(J.Rat)
				rat.alignment = Char.Alignment.ALLY
				rat.state = rat.HUNTING
				Buff.affect(rat, J.AscensionChallenge.AscensionBuffBlocker)
				GameScene.add(rat)
				J.ScrollOfTeleportation.appear(rat, spawnPoints:get(index))

				spawnPoints:removeAt(index)
				ratsToSpawn -= 1
			end
		end
	elseif ch.alignment ~= Char.Alignment.ENEMY or not Class.isA(ch, Mob) or Class.isA(ch, J.Rat) then
		GLog.w(Messages.get(self, "cant_transform"))
		return
	elseif Class.isA(ch, TransmogRat) then
		if ch.allied or not hero:hasTalent(Talent.RATLOMACY) then
			GLog.w(Messages.get(self, "cant_transform"))
			return
		else
			ch:makeAlly()
			ch.sprite:emitter():start(Speck.factory(Speck.HEART), 0.2, 5)
			J.Sample.INSTANCE:play(Sounds.TELEPORT)
			if hero:pointsInTalent(Talent.RATLOMACY) > 1 then
				Buff.affect(ch, J.Adrenaline, 2 * (hero:pointsInTalent(Talent.RATLOMACY) - 1))
			end
		end
	elseif Char.hasProp(ch, Char.Property.MINIBOSS) or Char.hasProp(ch, Char.Property.BOSS) then
		GLog.w(Messages.get(self, "too_strong"))
		return
	else
		local rat = Class.make(TransmogRat)
		rat:setup(ch)
		rat.pos = ch.pos

		--preserve some buffs
		local persistentBuffs = Class.make(J.HashSet)
		for _, b in ch:buffs() do
			if b.revivePersists then
				persistentBuffs:add(b)
			end
		end

		Actor.remove(ch)
		ch.sprite:killAndErase()
		Dungeon.level.mobs:remove(ch)

		for _, b in persistentBuffs do
			ch:add(b)
		end

		GameScene.add(rat)

		J.TargetHealthIndicator.instance:target(nil)
		J.CellEmitter.get(rat.pos):burst(Speck.factory(Speck.WOOL), 4)
		J.Sample.INSTANCE:play(Sounds.PUFF)

		--for rare cases where a buff was keeping a mob alive (e.g. gnoll brute rage)
		if not rat:isAlive() then
			rat:die(self)
		else
			Dungeon.level:occupyCell(rat)
		end
	end

	armor.charge = f32(armor.charge - self:chargeUse(hero))
	J.Item.updateQuickslot()
	J.Invisibility.dispel()
	hero:spendAndNext(Actor.TICK)
end

function Ratmogrify:icon(): number
	return J.HeroIcon.RATMOGRIFY
end

function Ratmogrify:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.RATSISTANCE, Talent.RATLOMACY, Talent.RATFORCEMENTS, Talent.HEROIC_ENERGY)
end

-- ---------- TransmogRat ----------

function TransmogRat:init()
	Mob.init(self)
	self.spriteClass = J.RatSprite

	--always false, as we derive stats from what we are transmogging from (which was already added)
	self.firstAdded = false

	self.original = nil :: any
	self.allied = false

	self.timeLeft = 6

	self.immunities:add(J.AllyBuff)
end

function TransmogRat:setup(original: any)
	self.original = original
	original:clearTime()

	self.HP = original.HP
	self.HT = original.HT

	self._defenseSkill = original._defenseSkill

	self.EXP = original.EXP
	self.maxLvl = original.maxLvl

	if original.state == original.SLEEPING then
		self.state = self.SLEEPING
	elseif original.state == original.HUNTING then
		self.state = self.HUNTING
	else
		self.state = self.WANDERING
	end
end

function TransmogRat:getOriginal(): any
	if self.original ~= nil then
		self.original.HP = self.HP
		self.original.pos = self.pos
	end
	return self.original
end

function TransmogRat:act(): boolean
	if self.timeLeft <= 0 then
		local original = self:getOriginal()
		self.original = nil
		J.GameScene.add(original)

		self.EXP = 0
		self:destroy()
		self.sprite:killAndErase()
		J.CellEmitter.get(original.pos):burst(J.Speck.factory(J.Speck.WOOL), 4)
		J.Sample.INSTANCE:play(J.Assets.Sounds.PUFF)
		return true
	else
		return Mob.act(self)
	end
end

function TransmogRat:spend(time: number)
	if not self.allied then
		self.timeLeft = f32(self.timeLeft - time)
	end
	Mob.spend(self, time)
end

function TransmogRat:makeAlly()
	self.allied = true
	self.alignment = J.Char.Alignment.ALLY
	self.timeLeft = math.huge
	if self.original ~= nil then
		self.original.pos = self.pos
		--the specific ally buff doesn't matter here, we just want to process ally effects
		J.AllyBuff.affectAndLoot(self.original, J.Dungeon.hero, J.ScrollOfSirensSong.Enthralled)
	end
end

function TransmogRat:attackSkill(target: any): number
	return self.original:attackSkill(target)
end

function TransmogRat:drRoll(): number
	return self.original:drRoll()
end

function TransmogRat:damageRoll(): number
	local damage = self.original:damageRoll()
	local Dungeon = J.Dungeon
	local Talent = J.Talent
	if not self.allied and Dungeon.hero:hasTalent(Talent.RATSISTANCE) then
		damage = Jm.toInt(damage * f32(0.9) ^ Dungeon.hero:pointsInTalent(Talent.RATSISTANCE))
	end
	return damage
end

function TransmogRat:attackDelay(): number
	return self.original:attackDelay()
end

function TransmogRat:rollToDropLoot()
	self.original.pos = self.pos
	self.original:rollToDropLoot()
end

function TransmogRat:destroy()
	Mob.destroy(self)
	if self.alignment == J.Char.Alignment.ENEMY and self.original ~= nil then
		J.Bestiary.setSeen(Class.of(self.original))
		J.Bestiary.countEncounter(Class.of(self.original))
	end
	if Class.isA(self.original, J.Statue) then
		J.Notes.remove(self.original:landmark())
	end
end

function TransmogRat:name(): string
	return J.Messages.get(self, "name", self.original:name())
end

local ORIGINAL = "original"
local ALLIED = "allied"

function TransmogRat:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(ORIGINAL, self.original)
	bundle:put(ALLIED, self.allied)
end

function TransmogRat:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)

	self.original = bundle:get(ORIGINAL)
	self._defenseSkill = self.original._defenseSkill
	self.EXP = self.original.EXP

	self.allied = bundle:getBoolean(ALLIED)
	if self.allied then
		self.alignment = J.Char.Alignment.ALLY
	end
end

return Ratmogrify
