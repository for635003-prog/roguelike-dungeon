-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/duelist/Feint.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The jump's Callback is a plain function; the anonymous Delayer is a Delayer with onComplete set on
-- the instance, as WildMagic's, and AfterImageSprite's anonymous AlphaTweener an AlphaTweener with
-- onComplete set on it. AfterImage's `defenseSkill` field is Mob's `_defenseSkill`, its `sprite()`
-- Mob's `sprite_()`. AfterImageSprite's updateArmor() is MirrorSprite's one method with an optional
-- tier: the original overrides only the form without one.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local Feint = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.duelist.Feint", ArmorAbility)

local Mob = J.Mob
local AfterImage =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.duelist.Feint$AfterImage", Mob)
Feint.AfterImage = AfterImage

local FlavourBuff = J.FlavourBuff
local FeintConfusion = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.duelist.Feint$AfterImage$FeintConfusion",
	FlavourBuff
)
AfterImage.FeintConfusion = FeintConfusion

local MirrorSprite = J.MirrorSprite
local AfterImageSprite = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.duelist.Feint$AfterImage$AfterImageSprite",
	MirrorSprite
)
AfterImage.AfterImageSprite = AfterImageSprite

function Feint:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 35
end

function Feint:icon(): number
	return J.HeroIcon.FEINT
end

function Feint:useTargeting(): boolean
	return false
end

function Feint:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Feint:targetedPos(_user: any, dst: number): number
	return dst
end

function Feint:activate(armor: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local GLog = J.GLog
	local Char = J.Char

	if not Dungeon.level:adjacent(hero.pos, target) then
		GLog.w(Messages.get(self, "too_far"))
		return
	end

	if Dungeon.hero.rooted then
		J.PixelScene.shake(1, 1)
		GLog.w(Messages.get(self, "bad_location"))
		return
	end

	if Dungeon.level.solid[target] or J.Actor.findChar(target) ~= nil then
		GLog.w(Messages.get(self, "bad_location"))
		return
	end

	hero:busy()
	J.Sample.INSTANCE:play(J.Assets.Sounds.MISS)
	hero.sprite:jump(hero.pos, target, 0, f32(0.1), function()
		if Dungeon.level.map[hero.pos] == J.Terrain.OPEN_DOOR then
			J.Door.leave(hero.pos)
		end
		hero.pos = target
		Dungeon.level:occupyCell(hero)
		J.Invisibility.dispel()
		hero:next()
	end)
	hero:spend(1)

	local image = Class.make(AfterImage)
	image.pos = hero.pos
	J.GameScene.add(image)
	image:syncToHero(hero)

	local imageAttackPos
	local enemyTarget = J.TargetHealthIndicator.instance:target()
	if enemyTarget ~= nil and enemyTarget.alignment == Char.Alignment.ENEMY then
		imageAttackPos = enemyTarget.pos
	else
		imageAttackPos = image.pos + (image.pos - target)
	end
	--do a purely visual attack
	local d = Class.make(J.Delayer, 0)
	d.onComplete = function(_this: any)
		image.sprite:attack(imageAttackPos, function()
			--do nothing, attack is purely visual
		end)
	end
	hero.sprite.parent:add(d)

	for _, m in Dungeon.level.mobs:toArray() do
		if
			(m:isTargeting(hero) and m.state == m.HUNTING)
			or (
				m.alignment == Char.Alignment.ENEMY
				and m.state ~= m.PASSIVE
				and m.state ~= m.SLEEPING
				and Dungeon.level:distance(m.pos, image.pos) <= 2
			)
		then
			m:aggro(image)
		end
	end

	armor.charge = f32(armor.charge - self:chargeUse(hero))
	J.Item.updateQuickslot()
end

function Feint:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.FEIGNED_RETREAT, Talent.EXPOSE_WEAKNESS, Talent.COUNTER_ABILITY, Talent.HEROIC_ENERGY)
end

-- ---------- AfterImage ----------

function AfterImage:init()
	Mob.init(self)
	self.spriteClass = AfterImageSprite
	self._defenseSkill = 0

	self._properties:add(J.Char.Property.IMMOVABLE)

	self.alignment = J.Char.Alignment.ALLY
	self.state = self.PASSIVE

	self.HT = 1
	self.HP = self.HT

	--fades just before the hero's next action
	self._actPriority = J.Actor.HERO_PRIO + 1

	self.immunities:addAll(Class.make(J.BlobImmunity):immunities())
end

function AfterImage:name(): string
	return "" --shouldn't be examinable
end

function AfterImage:description(): string
	return "" --shouldn't be examinable
end

function AfterImage:canInteract(_c: any): boolean
	return false
end

function AfterImage:act(): boolean
	self:destroy()
	self.sprite:die()
	return true
end

function AfterImage:syncToHero(hero: any)
	if self:cooldown() ~= hero:cooldown() then
		self:spendConstant(f32(hero:cooldown() - self:cooldown()))
	end
end

function AfterImage:damage(_dmg: number, _src: any) end

function AfterImage:defenseSkill(enemy: any): number
	local Dungeon = J.Dungeon
	local Talent = J.Talent
	local Buff = J.Buff
	if enemy.alignment == J.Char.Alignment.ENEMY then
		if Class.isA(enemy, Mob) then
			enemy:clearEnemy()
		end
		Buff.affect(enemy, FeintConfusion, 1)
		if enemy.sprite ~= nil then
			enemy.sprite:showLost()
		end
		if Dungeon.hero:hasTalent(Talent.FEIGNED_RETREAT) then
			Buff.prolong(Dungeon.hero, J.Haste, 2 * Dungeon.hero:pointsInTalent(Talent.FEIGNED_RETREAT))
		end
		if Dungeon.hero:hasTalent(Talent.EXPOSE_WEAKNESS) then
			Buff.prolong(enemy, J.Vulnerable, 2 * Dungeon.hero:pointsInTalent(Talent.EXPOSE_WEAKNESS))
			Buff.prolong(enemy, J.Weakness, 2 * Dungeon.hero:pointsInTalent(Talent.EXPOSE_WEAKNESS))
		end
		if Dungeon.hero:hasTalent(Talent.COUNTER_ABILITY) then
			Buff.prolong(Dungeon.hero, Talent.CounterAbilityTacker, 3)
		end
	end
	return 0
end

function AfterImage:add(_buff: any): boolean
	return false
end

function AfterImage:sprite_(): any
	local s = Mob.sprite_(self)
	s:updateArmor()
	return s
end

-- ---------- AfterImageSprite ----------

-- updateArmor() and updateArmor(int tier): only the first is overridden
function AfterImageSprite:updateArmor(tier: number?)
	if tier == nil then
		MirrorSprite.updateArmor(self, 6) --we can assume heroic armor
	else
		MirrorSprite.updateArmor(self, tier)
	end
end

function AfterImageSprite:resetColor()
	MirrorSprite.resetColor(self)
	self:alpha(f32(0.6))
end

function AfterImageSprite:die()
	--don't interrupt current animation to start fading
	--this ensures the fake attack animation plays
	if self.parent ~= nil then
		local tweener = Class.make(J.AlphaTweener, self, 0, 3)
		tweener.onComplete = function(_t: any)
			self:killAndErase()
		end
		self.parent:add(tweener)
	end
end

return Feint
