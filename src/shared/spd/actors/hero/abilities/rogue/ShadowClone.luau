-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/rogue/ShadowClone.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- ShadowAlly's two constructors are one init(heroLevel?). Its private static appear() is
-- `ShadowAlly.appear`.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local ShadowClone =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.rogue.ShadowClone", ArmorAbility)

local DirectableAlly = J.DirectableAlly
local ShadowAlly = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.rogue.ShadowClone$ShadowAlly",
	DirectableAlly
)
ShadowClone.ShadowAlly = ShadowAlly

local MobSprite = J.MobSprite
local ShadowSprite = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.rogue.ShadowClone$ShadowSprite",
	MobSprite
)
ShadowClone.ShadowSprite = ShadowSprite

local function getShadowAlly(): any
	for _, ch in J.Actor.chars() do
		if Class.isA(ch, ShadowAlly) then
			return ch
		end
	end
	return nil
end

function ShadowClone:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 35
end

function ShadowClone:targetingPrompt(): string?
	if getShadowAlly() == nil then
		return ArmorAbility.targetingPrompt(self)
	else
		return J.Messages.get(self, "prompt")
	end
end

function ShadowClone:useTargeting(): boolean
	return false
end

function ShadowClone:chargeUse(hero: any): number
	if getShadowAlly() == nil then
		return ArmorAbility.chargeUse(self, hero)
	else
		return 0
	end
end

function ShadowClone:activate(armor: any, hero: any, target: number?)
	local ally = getShadowAlly()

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
			if Actor.findChar(p) == nil and Dungeon.level.passable[p] then
				spawnPoints:add(p)
			end
		end

		if not spawnPoints:isEmpty() then
			armor.charge = f32(armor.charge - self:chargeUse(hero))
			J.Item.updateQuickslot()

			ally = Class.make(ShadowAlly, hero.lvl)
			ally.pos = J.Random.element(spawnPoints)
			J.GameScene.add(ally)

			ShadowAlly.appear(ally, ally.pos)

			J.Invisibility.dispel()
			hero:spendAndNext(Actor.TICK)
		else
			J.GLog.w(J.Messages.get(J.SpiritHawk, "no_space"))
		end
	end
end

function ShadowClone:icon(): number
	return J.HeroIcon.SHADOW_CLONE
end

function ShadowClone:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.SHADOW_BLADE, Talent.CLONED_ARMOR, Talent.PERFECT_COPY, Talent.HEROIC_ENERGY)
end

-- ---------- ShadowAlly ----------

-- new ShadowAlly() and new ShadowAlly(heroLevel)
function ShadowAlly:init(heroLevel: number?)
	DirectableAlly.init(self)
	self.spriteClass = ShadowSprite

	self.HT = 80
	self.HP = self.HT

	self.immunities:add(J.AllyBuff)

	self._properties:add(J.Char.Property.INORGANIC)

	if heroLevel ~= nil then
		local hpBonus = 15 + 5 * heroLevel
		hpBonus = Jm.round(f32(f32(f32(0.1) * J.Dungeon.hero:pointsInTalent(J.Talent.PERFECT_COPY)) * hpBonus))
		if hpBonus > 0 then
			self.HT += hpBonus
			self.HP += hpBonus
		end
		self._defenseSkill = heroLevel + 4 --equal to base hero defense skill
	end
end

function ShadowAlly:act(): boolean
	local oldPos = self.pos
	local result = DirectableAlly.act(self)
	--partially simulates how the hero switches to idle animation
	if (self.pos == self.target or oldPos == self.pos) and self.sprite:looping() then
		self.sprite:idle()
	end
	return result
end

function ShadowAlly:defendPos(cell: number)
	J.GLog.i(J.Messages.get(self, "direct_defend"))
	DirectableAlly.defendPos(self, cell)
end

function ShadowAlly:followHero()
	J.GLog.i(J.Messages.get(self, "direct_follow"))
	DirectableAlly.followHero(self)
end

function ShadowAlly:targetChar(ch: any)
	J.GLog.i(J.Messages.get(self, "direct_attack"))
	DirectableAlly.targetChar(self, ch)
end

function ShadowAlly:attackSkill(_target: any): number
	return self._defenseSkill + 5 --equal to base hero attack skill
end

function ShadowAlly:damageRoll(): number
	local Dungeon = J.Dungeon
	local damage = J.Random.NormalIntRange(10, 20)
	local heroDamage = Dungeon.hero:damageRoll()
	heroDamage = Jm.toInt(f32(heroDamage / Dungeon.hero:attackDelay())) --normalize hero damage based on atk speed
	heroDamage = Jm.round(f32(f32(f32(0.08) * Dungeon.hero:pointsInTalent(J.Talent.SHADOW_BLADE)) * heroDamage))
	if heroDamage > 0 then
		damage += heroDamage
	end
	return damage
end

function ShadowAlly:attackProc(enemy: any, damage: number): number
	local Dungeon = J.Dungeon
	damage = DirectableAlly.attackProc(self, enemy, damage)
	if
		J.Random.Int(4) < Dungeon.hero:pointsInTalent(J.Talent.SHADOW_BLADE)
		and Dungeon.hero.belongings:weapon() ~= nil
	then
		return Dungeon.hero.belongings:weapon():proc(self, enemy, damage)
	else
		return damage
	end
end

function ShadowAlly:drRoll(): number
	local Dungeon = J.Dungeon
	local dr = DirectableAlly.drRoll(self)
	local heroRoll = Dungeon.hero:drRoll()
	heroRoll = Jm.round(f32(f32(f32(0.12) * Dungeon.hero:pointsInTalent(J.Talent.CLONED_ARMOR)) * heroRoll))
	if heroRoll > 0 then
		dr += heroRoll
	end
	return dr
end

function ShadowAlly:glyphLevel(cls: any): number
	local Dungeon = J.Dungeon
	if Dungeon.hero ~= nil and J.Random.Int(4) < Dungeon.hero:pointsInTalent(J.Talent.CLONED_ARMOR) then
		return math.max(DirectableAlly.glyphLevel(self, cls), Dungeon.hero:glyphLevel(cls))
	else
		return DirectableAlly.glyphLevel(self, cls)
	end
end

function ShadowAlly:defenseProc(enemy: any, damage: number): number
	local Dungeon = J.Dungeon
	damage = DirectableAlly.defenseProc(self, enemy, damage)
	if
		J.Random.Int(4) < Dungeon.hero:pointsInTalent(J.Talent.CLONED_ARMOR)
		and Dungeon.hero.belongings:armor() ~= nil
	then
		return Dungeon.hero.belongings:armor():proc(enemy, self, damage)
	else
		return damage
	end
end

function ShadowAlly:speed(): number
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

function ShadowAlly:canInteract(c: any): boolean
	local Dungeon = J.Dungeon
	if DirectableAlly.canInteract(self, c) then
		return true
	elseif Dungeon.level:distance(self.pos, c.pos) <= Dungeon.hero:pointsInTalent(J.Talent.PERFECT_COPY) then
		return true
	else
		return false
	end
end

function ShadowAlly:interact(c: any): boolean
	local Dungeon = J.Dungeon
	local Property = J.Char.Property
	if not Dungeon.hero:hasTalent(J.Talent.PERFECT_COPY) then
		return DirectableAlly.interact(self, c)
	end

	--some checks from super.interact
	if not Dungeon.level.passable[self.pos] and not c.flying then
		return true
	end

	if
		self:properties():contains(Property.LARGE) and not Dungeon.level.openSpace[c.pos]
		or c:properties():contains(Property.LARGE) and not Dungeon.level.openSpace[self.pos]
	then
		return true
	end

	local curPos = self.pos

	--warp instantly with the clone
	local PathFinder = J.PathFinder
	PathFinder.buildDistanceMap(c.pos, J.BArray.or_(Dungeon.level.passable, Dungeon.level.avoid, nil))
	if PathFinder.distance[self.pos] == Jm.INT_MAX then
		return true
	end
	ShadowAlly.appear(self, Dungeon.hero.pos)
	ShadowAlly.appear(Dungeon.hero, curPos)
	Dungeon.observe()
	J.GameScene.updateFog()
	return true
end

-- the private static appear(Char ch, int pos)
function ShadowAlly.appear(ch: any, pos: number)
	local Dungeon = J.Dungeon
	ch.sprite:interruptMotion()

	if Dungeon.level.heroFOV[pos] or Dungeon.level.heroFOV[ch.pos] then
		J.Sample.INSTANCE:play(J.Assets.Sounds.PUFF)
	end

	ch:move(pos)
	if ch.pos == pos then
		ch.sprite:place(pos)
	end

	if Dungeon.level.heroFOV[pos] or ch == Dungeon.hero then
		ch.sprite:emitter():burst(J.SmokeParticle.FACTORY, 10)
	end
end

local DEF_SKILL = "def_skill"

function ShadowAlly:storeInBundle(bundle: any)
	DirectableAlly.storeInBundle(self, bundle)
	bundle:put(DEF_SKILL, self._defenseSkill)
end

function ShadowAlly:restoreFromBundle(bundle: any)
	DirectableAlly.restoreFromBundle(self, bundle)
	self._defenseSkill = bundle:getInt(DEF_SKILL)
end

-- ---------- ShadowSprite ----------

function ShadowSprite:init()
	MobSprite.init(self)

	self.smoke = nil :: any

	self:texture(J.HeroClass.ROGUE:spritesheet())

	local film = Class.make(J.TextureFilm, J.HeroSprite.tiers(), 6, 12, 15)

	local Animation = J.MovieClip.Animation
	self._idle = Class.make(Animation, 1, true)
	self._idle:frames(film, 0, 0, 0, 1, 0, 0, 1, 1)

	self.run = Class.make(Animation, 20, true)
	self.run:frames(film, 2, 3, 4, 5, 6, 7)

	self._die = Class.make(Animation, 20, false)
	self._die:frames(film, 0)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(film, 13, 14, 15, 0)

	self:idle()
	self:resetColor()
end

function ShadowSprite:onComplete(tweener: any)
	MobSprite.onComplete(self, tweener)
end

function ShadowSprite:resetColor()
	MobSprite.resetColor(self)
	self:alpha(f32(0.8))
	self:brightness(0)
end

function ShadowSprite:link(ch: any)
	MobSprite.link(self, ch)
	self.renderShadow = false

	if self.smoke == nil then
		self.smoke = self:emitter()
		self.smoke:pour(J.CityLevel.Smoke.factory, f32(0.2))
	end
end

function ShadowSprite:update()
	MobSprite.update(self)

	if self.smoke ~= nil then
		self.smoke.visible = self.visible
	end
end

function ShadowSprite:kill()
	MobSprite.kill(self)

	if self.smoke ~= nil then
		self.smoke.on = false
	end
end

return ShadowClone
