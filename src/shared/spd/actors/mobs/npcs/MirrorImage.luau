-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/MirrorImage.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The method `sprite()` is Mob's `sprite_()` (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local NPC = J.NPC
local MirrorImage = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.MirrorImage", NPC)

local Invisibility = J.Invisibility
local MirrorInvis =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.MirrorImage$MirrorInvis", Invisibility)
MirrorImage.MirrorInvis = MirrorInvis

function MirrorImage:init()
	NPC.init(self)
	self.spriteClass = J.MirrorSprite

	self.HT = 1
	self.HP = self.HT
	self._defenseSkill = 1

	self.alignment = J.Char.Alignment.ALLY
	self.state = self.HUNTING

	--before other mobs
	self._actPriority = J.Actor.MOB_PRIO + 1

	self.hero = nil :: any
	self.heroID = 0
	self.armTier = 0

	self.immunities:add(J.ToxicGas)
	self.immunities:add(J.CorrosiveGas)
	self.immunities:add(J.Burning)
	self.immunities:add(J.AllyBuff)
end

function MirrorImage:act(): boolean
	if self.hero == nil then
		self.hero = J.Actor.findById(self.heroID)
		if self.hero == nil then
			self:die(nil)
			self.sprite:killAndErase()
			return true
		end
	end

	if self.hero:tier() ~= self.armTier then
		self.armTier = self.hero:tier()
		self.sprite:updateArmor(self.armTier)
	end

	return NPC.act(self)
end

local HEROID = "hero_id"

function MirrorImage:storeInBundle(bundle: any)
	NPC.storeInBundle(self, bundle)
	bundle:put(HEROID, self.heroID)
end

function MirrorImage:restoreFromBundle(bundle: any)
	NPC.restoreFromBundle(self, bundle)
	self.heroID = bundle:getInt(HEROID)
end

function MirrorImage:duplicate(hero: any)
	self.hero = hero
	self.heroID = self.hero:id()
	J.Buff.affect(self, MirrorInvis, 32767) -- Short.MAX_VALUE
end

function MirrorImage:damageRoll(): number
	local hero = self.hero
	local damage
	if hero.belongings:weapon() ~= nil then
		damage = hero.belongings:weapon():damageRoll(self)
	else
		damage = hero:damageRoll() --handles ring of force
	end
	return Jm.idiv(damage + 1, 2) --half hero damage, rounded up
end

function MirrorImage:attackSkill(target: any): number
	local hero = self.hero
	--same base attack skill as hero, benefits from accuracy ring and weapon
	local attackSkill = 9 + hero.lvl
	attackSkill = Jm.toInt(f32(attackSkill * J.RingOfAccuracy.accuracyMultiplier(hero)))
	if hero.belongings:attackingWeapon() ~= nil then
		attackSkill = Jm.toInt(f32(attackSkill * hero.belongings:attackingWeapon():accuracyFactor(self, target)))
	end
	return attackSkill
end

function MirrorImage:defenseSkill(enemy: any): number
	local hero = self.hero
	if hero ~= nil then
		local baseEvasion = 4 + hero.lvl
		local heroEvasion = Jm.toInt(f32((4 + hero.lvl) * J.RingOfEvasion.evasionMultiplier(hero)))

		--if the hero has more/less evasion, 50% of it is applied
		--includes ring of evasion boost
		return Jm.idiv(NPC.defenseSkill(self, enemy) * (baseEvasion + heroEvasion), 2)
	else
		return 0
	end
end

function MirrorImage:attackDelay(): number
	return self.hero:attackDelay() --handles ring of furor
end

function MirrorImage:canAttack(enemy: any): boolean
	local hero = self.hero
	return NPC.canAttack(self, enemy)
		or (hero.belongings:weapon() ~= nil and hero.belongings:weapon():canReach(self, enemy.pos))
end

function MirrorImage:drRoll(): number
	local hero = self.hero
	local dr = NPC.drRoll(self)
	if hero ~= nil and hero.belongings:weapon() ~= nil then
		return dr + J.Random.NormalIntRange(0, Jm.idiv(hero.belongings:weapon():defenseFactor(self), 2))
	else
		return dr
	end
end

function MirrorImage:attackProc(enemy: any, damage: number): number
	local hero = self.hero
	local Char = J.Char
	damage = NPC.attackProc(self, enemy, damage)

	local buff = self:buff(MirrorInvis)
	if buff ~= nil then
		buff:detach()
	end

	if Class.isA(enemy, J.Mob) then
		enemy:aggro(self)
	end
	if hero.belongings:weapon() ~= nil then
		damage = hero.belongings:weapon():proc(self, enemy, damage)
		local Dungeon = J.Dungeon
		if not enemy:isAlive() and enemy == Dungeon.hero then
			Dungeon.fail(self)
			local Messages = J.Messages
			J.GLog.n(Messages.capitalize(Messages.get(Char, "kill", self:name())))
		end
		return damage
	else
		--hero benefits from holy weapon and body form when unarmed, so do mirror images
		local wasEnemy = enemy.alignment == Char.Alignment.ENEMY
		local BodyFormBuff = J.BodyForm.BodyFormBuff
		if hero:buff(BodyFormBuff) ~= nil and hero:buff(BodyFormBuff):enchant() ~= nil then
			damage = hero:buff(BodyFormBuff):enchant():proc(Class.make(J.WornShortsword), self, enemy, damage)
		end
		if not wasEnemy or enemy.alignment == Char.Alignment.ENEMY then
			local HolyWeapon = J.HolyWeapon
			if hero:buff(HolyWeapon.HolyWepBuff) ~= nil then
				local dmg = if hero.subClass == J.HeroSubClass.PALADIN then 6 else 2
				enemy:damage(
					Jm.round(f32(dmg * J.Weapon.Enchantment.genericProcChanceMultiplier(self))),
					HolyWeapon.INSTANCE
				)
			end
		end
		return damage
	end
end

function MirrorImage:sprite_(): any
	local s = NPC.sprite_(self)

	self.hero = J.Actor.findById(self.heroID)
	if self.hero ~= nil then
		self.armTier = self.hero:tier()
	else
		self.armTier = 1
	end
	s:updateArmor(self.armTier)
	return s
end

-- ---------------- MirrorInvis ----------------

function MirrorInvis:init()
	Invisibility.init(self)
	self.announced = false
end

function MirrorInvis:icon(): number
	return J.BuffIndicator.NONE
end

return MirrorImage
