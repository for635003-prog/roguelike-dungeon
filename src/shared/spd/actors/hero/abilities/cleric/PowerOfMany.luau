-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/cleric/PowerOfMany.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- LightAlly's `sprite()` is Mob's `sprite_()`.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local PowerOfMany =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.cleric.PowerOfMany", ArmorAbility)

local FlavourBuff = J.FlavourBuff
local PowerBuff = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.cleric.PowerOfMany$PowerBuff",
	FlavourBuff
)
PowerOfMany.PowerBuff = PowerBuff

local DirectableAlly = J.DirectableAlly
local LightAlly = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.cleric.PowerOfMany$LightAlly",
	DirectableAlly
)
PowerOfMany.LightAlly = LightAlly

local MobSprite = J.MobSprite
local LightAllySprite = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.cleric.PowerOfMany$LightAllySprite",
	MobSprite
)
PowerOfMany.LightAllySprite = LightAllySprite

function PowerOfMany:chargeUse(hero: any): number
	if Class.isA(PowerOfMany.getPoweredAlly(), LightAlly) then
		return 0
	end
	return ArmorAbility.chargeUse(self, hero)
end

function PowerOfMany:targetingPrompt(): string?
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local ally = PowerOfMany.getPoweredAlly()

	local allyExists = ally ~= nil

	if Dungeon.hero:buff(J.PrismaticGuard) ~= nil and Dungeon.hero:buff(J.PrismaticGuard):isEmpowered() then
		allyExists = true
	end

	local RockArmor = J.WandOfLivingEarth.RockArmor
	if Dungeon.hero:buff(RockArmor) ~= nil and Dungeon.hero:buff(RockArmor):isEmpowered() then
		allyExists = true
	end

	if J.Stasis.getStasisAlly() ~= nil then
		allyExists = true
	end

	if Class.isA(ally, LightAlly) then
		return Messages.get(self, "prompt_ally")
	elseif not allyExists then
		return Messages.get(self, "prompt_default")
	else
		return nil
	end
end

function PowerOfMany:useTargeting(): boolean
	return false
end

function PowerOfMany:activate(armor: any, hero: any, target: number?)
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local GLog = J.GLog
	local Buff = J.Buff

	local ally = PowerOfMany.getPoweredAlly()

	local allyExists = ally ~= nil

	if hero:buff(J.PrismaticGuard) ~= nil and hero:buff(J.PrismaticGuard):isEmpowered() then
		allyExists = true
	end

	local RockArmor = J.WandOfLivingEarth.RockArmor
	if hero:buff(RockArmor) ~= nil and hero:buff(RockArmor):isEmpowered() then
		allyExists = true
	end

	if J.Stasis.getStasisAlly() ~= nil then
		allyExists = true
	end

	if Class.isA(ally, LightAlly) then
		if target == nil then
			return
		else
			ally:directTocell(target)
		end
	elseif allyExists then
		GLog.w(Messages.get(self, "ally_exists"))
	else
		if target == nil then
			return
		end

		if not Dungeon.level.heroFOV[target] then
			GLog.w(Messages.get(self, "no_vision"))
			return
		end

		--pre-calculate as cost becomes 0 if light ally starts to exist
		local chargeUse = self:chargeUse(hero)

		local ch = J.Actor.findChar(target)
		if ch ~= nil then
			if ch.alignment ~= J.Char.Alignment.ALLY or ch == Dungeon.hero then
				GLog.w(Messages.get(self, "only_allies"))
				return
			end
		else
			if not Dungeon.level.passable[target] or Dungeon.level.avoid[target] then
				GLog.w(Messages.get(J.ClericSpell, "invalid_target"))
				return
			end

			ch = Class.make(LightAlly, hero.lvl)
			ch.pos = target
			J.GameScene.add(ch)
			J.ScrollOfTeleportation.appear(ch, ch.pos)
		end

		Buff.affect(ch, PowerBuff, 100)
		Buff.affect(ch, J.Barrier):setShield(25)

		armor.charge = f32(armor.charge - chargeUse)
		armor:updateQuickslot()

		hero.sprite:zap(target)
		J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)

		J.Invisibility.dispel()
		hero:spendAndNext(J.Actor.TICK)
	end
end

function PowerOfMany:icon(): number
	return J.HeroIcon.POWER_OF_MANY
end

function PowerOfMany:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.BEAMING_RAY, Talent.LIFE_LINK, Talent.STASIS, Talent.HEROIC_ENERGY)
end

function PowerOfMany.getPoweredAlly(): any
	for _, ch in J.Actor.chars() do
		if ch:buff(PowerBuff) ~= nil then
			return ch
		end
	end
	return nil
end

-- ---------- PowerBuff ----------

PowerBuff.DURATION = 100

function PowerBuff:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
	self.announced = true
end

function PowerBuff:icon(): number
	return J.BuffIndicator.MANY_POWER
end

function PowerBuff:iconFadePercent(): number
	return math.max(0, f32(f32(PowerBuff.DURATION - self:visualcooldown()) / PowerBuff.DURATION))
end

function PowerBuff:fx(on: boolean)
	local State = J.CharSprite.State
	if on then
		self.target.sprite:add(State.GLOWING)
	else
		self.target.sprite:remove(State.GLOWING)
	end
end

function PowerBuff:act(): boolean
	if
		self.target:buff(J.BeamingRay.BeamingRayBoost) ~= nil
		or self.target:buff(J.LifeLinkSpell.LifeLinkSpellBuff) ~= nil
	then
		self:spend(J.Actor.TICK)
		return true
	end
	return FlavourBuff.act(self)
end

function PowerBuff:detach()
	FlavourBuff.detach(self)
	J.Dungeon.observe()
	J.GameScene.updateFog()
end

-- ---------- LightAlly ----------

function LightAlly:init(heroLevel: number?)
	DirectableAlly.init(self)
	self.spriteClass = LightAllySprite

	self.HT = 80
	self.HP = self.HT

	self.immunities:add(J.AllyBuff)

	self._properties:add(J.Char.Property.INORGANIC)

	self.cls = J.HeroClass.values()[J.Random.Int(5)]

	if heroLevel ~= nil then
		self._defenseSkill = heroLevel + 4 --equal to base hero defense skill
	end
end

function LightAlly:act(): boolean
	if self:buff(PowerBuff) == nil then
		self:die(nil)
		return true
	end
	local oldPos = self.pos
	local result = DirectableAlly.act(self)
	--partially simulates how the hero switches to idle animation
	if (self.pos == self.target or oldPos == self.pos) and self.sprite:looping() then
		self.sprite:idle()
	end
	return result
end

function LightAlly:defendPos(cell: number)
	J.GLog.i(J.Messages.get(self, "direct_defend"))
	DirectableAlly.defendPos(self, cell)
end

function LightAlly:followHero()
	J.GLog.i(J.Messages.get(self, "direct_follow"))
	DirectableAlly.followHero(self)
end

function LightAlly:targetChar(ch: any)
	J.GLog.i(J.Messages.get(self, "direct_attack"))
	DirectableAlly.targetChar(self, ch)
end

function LightAlly:attackSkill(_target: any): number
	return self._defenseSkill + 5 --equal to base hero attack skill
end

function LightAlly:damageRoll(): number
	return J.Random.NormalIntRange(5, 30) --+0 greatsword
end

function LightAlly:drRoll(): number
	return DirectableAlly.drRoll(self) + J.Random.NormalIntRange(1, 5) --+0 plate
end

function LightAlly:speed(): number
	local Dungeon = J.Dungeon
	local speed = DirectableAlly.speed(self)

	--moves 2 tiles at a time when returning to the hero
	if
		self.state == self.WANDERING
		and self.defendingPos == -1
		and Dungeon.level:distance(self.pos, Dungeon.hero.pos) > 1
	then
		speed = f32(speed * 2)
	end

	return speed
end

function LightAlly:sprite_(): any
	local sprite = DirectableAlly.sprite_(self)
	sprite:setup(self.cls)
	return sprite
end

local HERO_CLS = "hero_cls"
local DEF_SKILL = "def_skill"

function LightAlly:storeInBundle(bundle: any)
	DirectableAlly.storeInBundle(self, bundle)
	bundle:put(HERO_CLS, self.cls)
	bundle:put(DEF_SKILL, self._defenseSkill)
end

function LightAlly:restoreFromBundle(bundle: any)
	DirectableAlly.restoreFromBundle(self, bundle)
	self.cls = bundle:getEnum(HERO_CLS, J.HeroClass)
	self._defenseSkill = bundle:getInt(DEF_SKILL)
end

-- ---------- LightAllySprite ----------

function LightAllySprite:init()
	MobSprite.init(self)

	self:setup(J.HeroClass.values()[J.Random.Int(5)])
end

function LightAllySprite:setup(cls: any)
	local Animation = J.MovieClip.Animation
	self:texture(cls:spritesheet())

	local film = Class.make(J.TextureFilm, J.HeroSprite.tiers(), 6, 12, 15)

	self._idle = Class.make(Animation, 1, true)
	self._idle:frames(film, 0, 0, 0, 1, 0, 0, 1, 1)

	self.run = Class.make(Animation, 20, true)
	self.run:frames(film, 2, 3, 4, 5, 6, 7)

	self._die = Class.make(Animation, 20, false)
	self._die:frames(film, 0)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(film, 13, 14, 15, 0)

	self:play(self._idle, true)
	self:resetColor()
end

function LightAllySprite:link(ch: any)
	MobSprite.link(self, ch)
	if Class.isA(ch, LightAlly) then
		self:setup(ch.cls)
	end
end

function LightAllySprite:resetColor()
	MobSprite.resetColor(self)
	self:alpha(f32(0.8))
	self:tint(f32(1.33), f32(1.33), f32(0.8), f32(0.6))
	self.rm, self.gm, self.bm = 0, 0, 0
end

function LightAllySprite:die()
	MobSprite.die(self)
	self:emitter():start(J.ShaftParticle.FACTORY, f32(0.3), 4)
	self:emitter():start(J.Speck.factory(J.Speck.LIGHT), f32(0.2), 3)
end

function LightAllySprite:draw()
	if self:alpha() >= f32(0.8) then
		self:alpha(f32(0.8))
	end
	self.rm, self.gm, self.bm = 0, 0, 0 --always flat and transparent
	MobSprite.draw(self)
end

return PowerOfMany
