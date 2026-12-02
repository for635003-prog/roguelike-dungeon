-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/huntress/SpiritHawk.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private static getHawk() is the local `getHawk`. HawkAlly's private fields dodgesUsed and
-- timeRemaining are plain fields; its `defenseSkill` field is Mob's `_defenseSkill`.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local SpiritHawk =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.huntress.SpiritHawk", ArmorAbility)

local DirectableAlly = J.DirectableAlly
local HawkAlly = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.huntress.SpiritHawk$HawkAlly",
	DirectableAlly
)
SpiritHawk.HawkAlly = HawkAlly

local MobSprite = J.MobSprite
local HawkSprite = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.huntress.SpiritHawk$HawkSprite",
	MobSprite
)
SpiritHawk.HawkSprite = HawkSprite

local function getHawk(): any
	for _, ch in J.Actor.chars() do
		if Class.isA(ch, HawkAlly) then
			return ch
		end
	end
	return nil
end

function SpiritHawk:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 35
end

function SpiritHawk:targetingPrompt(): string?
	if getHawk() == nil then
		return ArmorAbility.targetingPrompt(self)
	else
		return J.Messages.get(self, "prompt")
	end
end

function SpiritHawk:useTargeting(): boolean
	return false
end

function SpiritHawk:chargeUse(hero: any): number
	if getHawk() == nil then
		return ArmorAbility.chargeUse(self, hero)
	else
		return 0
	end
end

function SpiritHawk:activate(armor: any, hero: any, target: number?)
	local ally = getHawk()

	if ally ~= nil then
		if target == nil then
			return
		else
			ally:directTocell(target)
		end
	else
		local Actor = J.Actor
		local Dungeon = J.Dungeon
		local spawnPoints = Class.make(J.ArrayList)
		local NEIGHBOURS8 = J.PathFinder.NEIGHBOURS8
		for i = 0, NEIGHBOURS8.length - 1 do
			local p = hero.pos + NEIGHBOURS8[i]
			if Actor.findChar(p) == nil and (Dungeon.level.passable[p] or Dungeon.level.avoid[p]) then
				spawnPoints:add(p)
			end
		end

		if not spawnPoints:isEmpty() then
			armor.charge = f32(armor.charge - self:chargeUse(hero))
			armor:updateQuickslot()

			ally = Class.make(HawkAlly)
			ally.pos = J.Random.element(spawnPoints)
			J.GameScene.add(ally)

			J.ScrollOfTeleportation.appear(ally, ally.pos)
			Dungeon.observe()

			J.Invisibility.dispel()
			hero:spendAndNext(Actor.TICK)
		else
			J.GLog.w(J.Messages.get(self, "no_space"))
		end
	end
end

function SpiritHawk:icon(): number
	return J.HeroIcon.SPIRIT_HAWK
end

function SpiritHawk:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.EAGLE_EYE, Talent.GO_FOR_THE_EYES, Talent.SWIFT_SPIRIT, Talent.HEROIC_ENERGY)
end

-- ---------- HawkAlly ----------

function HawkAlly:init()
	DirectableAlly.init(self)
	local Dungeon = J.Dungeon
	local Talent = J.Talent

	self.spriteClass = HawkSprite

	self.HT = 10
	self.HP = self.HT
	self._defenseSkill = 60

	self.flying = true
	if Dungeon.hero ~= nil then
		self.viewDistance = Jm.toInt(J.GameMath.gate(6, 6 + Dungeon.hero:pointsInTalent(Talent.EAGLE_EYE), 8))
		self.baseSpeed = f32(2 + f32(Dungeon.hero:pointsInTalent(Talent.SWIFT_SPIRIT) / 2))
	else
		self.viewDistance = 6
		self.baseSpeed = 2
	end
	self.attacksAutomatically = false

	self.immunities:addAll(Class.make(J.BlobImmunity):immunities())
	self.immunities:add(J.AllyBuff)

	self.dodgesUsed = 0
	self.timeRemaining = 100
end

function HawkAlly:attackSkill(_target: any): number
	return 60
end

function HawkAlly:defenseSkill(enemy: any): number
	local Dungeon = J.Dungeon
	local Talent = J.Talent
	if
		Dungeon.hero:hasTalent(Talent.SWIFT_SPIRIT)
		and self.dodgesUsed < 2 * Dungeon.hero:pointsInTalent(Talent.SWIFT_SPIRIT)
	then
		self.dodgesUsed += 1
		return J.Char.INFINITE_EVASION
	end
	return DirectableAlly.defenseSkill(self, enemy)
end

function HawkAlly:damageRoll(): number
	return J.Random.NormalIntRange(5, 10)
end

function HawkAlly:attackProc(enemy: any, damage: number): number
	local Buff = J.Buff
	damage = DirectableAlly.attackProc(self, enemy, damage)
	local points = J.Dungeon.hero:pointsInTalent(J.Talent.GO_FOR_THE_EYES)
	-- selene: allow(empty_if)
	if points == 1 then
		Buff.prolong(enemy, J.Blindness, 2)
	elseif points == 2 then
		Buff.prolong(enemy, J.Blindness, 5)
	elseif points == 3 then
		Buff.prolong(enemy, J.Blindness, 5)
		Buff.prolong(enemy, J.Cripple, 2)
	elseif points == 4 then
		Buff.prolong(enemy, J.Blindness, 5)
		Buff.prolong(enemy, J.Cripple, 5)
	else
		--do nothing
	end

	return damage
end

function HawkAlly:act(): boolean
	local Dungeon = J.Dungeon
	local Talent = J.Talent
	if self.timeRemaining <= 0 then
		self:die(nil)
		Dungeon.hero:interrupt()
		return true
	end
	self.viewDistance = 6 + Dungeon.hero:pointsInTalent(Talent.EAGLE_EYE)
	self.baseSpeed = f32(2 + f32(Dungeon.hero:pointsInTalent(Talent.SWIFT_SPIRIT) / 2))
	local result = DirectableAlly.act(self)
	Dungeon.level:updateFieldOfView(self, self.fieldOfView)
	J.GameScene.updateFog(self.pos, self.viewDistance + Jm.toInt(math.ceil(self:speed())))
	return result
end

function HawkAlly:die(cause: any)
	self.flying = false
	DirectableAlly.die(self, cause)
end

function HawkAlly:spend(time: number)
	DirectableAlly.spend(self, time)
	self.timeRemaining = f32(self.timeRemaining - time)
end

function HawkAlly:destroy()
	DirectableAlly.destroy(self)
	J.Dungeon.observe()
	J.GameScene.updateFog()
end

function HawkAlly:defendPos(cell: number)
	J.GLog.i(J.Messages.get(self, "direct_defend"))
	DirectableAlly.defendPos(self, cell)
end

function HawkAlly:followHero()
	J.GLog.i(J.Messages.get(self, "direct_follow"))
	DirectableAlly.followHero(self)
end

function HawkAlly:targetChar(ch: any)
	J.GLog.i(J.Messages.get(self, "direct_attack"))
	DirectableAlly.targetChar(self, ch)
end

function HawkAlly:description(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	local Talent = J.Talent
	local message = Messages.get(self, "desc", Jm.toInt(self.timeRemaining))
	if J.Actor.chars():contains(self) then
		message ..= "\n\n" .. Messages.get(self, "desc_remaining", Jm.toInt(self.timeRemaining))
		if self.dodgesUsed < 2 * Dungeon.hero:pointsInTalent(Talent.SWIFT_SPIRIT) then
			message ..= "\n" .. Messages.get(
				self,
				"desc_dodges",
				(2 * Dungeon.hero:pointsInTalent(Talent.SWIFT_SPIRIT) - self.dodgesUsed)
			)
		end
	end
	return message
end

local DODGES_USED = "dodges_used"
local TIME_REMAINING = "time_remaining"

function HawkAlly:storeInBundle(bundle: any)
	DirectableAlly.storeInBundle(self, bundle)
	bundle:put(DODGES_USED, self.dodgesUsed)
	bundle:put(TIME_REMAINING, self.timeRemaining)
end

function HawkAlly:restoreFromBundle(bundle: any)
	DirectableAlly.restoreFromBundle(self, bundle)
	self.dodgesUsed = bundle:getInt(DODGES_USED)
	self.timeRemaining = bundle:getFloat(TIME_REMAINING)
end

-- ---------- HawkSprite ----------

local Animation = J.MovieClip.Animation

function HawkSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.SPIRIT_HAWK)

	local frames = Class.make(J.TextureFilm, self._texture, 15, 15)

	self._idle = Class.make(Animation, 6, true)
	self._idle:frames(frames, 0, 1)

	self.run = Class.make(Animation, 8, true)
	self.run:frames(frames, 0, 1)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 2, 3, 0, 1)

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 4, 5, 6)

	self:play(self._idle)
end

function HawkSprite:blood(): number
	return 0xFF00FFFF
end

function HawkSprite:die()
	MobSprite.die(self)
	self:emitter():start(J.ShaftParticle.FACTORY, f32(0.3), 4)
	self:emitter():start(J.Speck.factory(J.Speck.LIGHT), f32(0.2), 3)
end

return SpiritHawk
