-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Dagger.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Dagger = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Dagger", MeleeWeapon)

function Dagger:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.DAGGER or 0
	self._hitSound = J.Assets.Sounds.HIT_STAB
	self.hitSoundPitch = f32(1.1)

	self.tier = 1

	self.bones = false
end

function Dagger:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 4 * (self.tier + 1) --8 base, down from 10
		+ lvl * (self.tier + 1) --scaling unchanged
end

function Dagger:damageRoll(owner: any): number
	if Class.isA(owner, J.Hero) then
		local hero = owner
		local enemy = hero:attackTarget()
		if Class.isA(enemy, J.Mob) and enemy:surprisedBy(hero) then
			--deals 75% toward max to max on surprise, instead of min to max.
			local diff = self:max() - self:min()
			local Hero = J.Hero
			local damage = self.augment:damageFactor(
				Hero.heroDamageIntRange(self:min() + Jm.round(f32(diff * f32(0.75))), self:max())
			)
			local exStr = hero:STR() - self:STRReq()
			if exStr > 0 then
				damage += Hero.heroDamageIntRange(0, exStr)
			end
			return damage
		end
	end
	return MeleeWeapon.damageRoll(self, owner)
end

function Dagger:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Dagger:useTargeting(): boolean
	return false
end

function Dagger:duelistAbility(hero: any, target: number?)
	Dagger.sneakAbility(hero, target, 5, 2 + self:buffedLvl(), self)
end

function Dagger:abilityInfo(): string
	if self.levelKnown then
		return J.Messages.get(self, "ability_desc", 2 + self:buffedLvl())
	else
		return J.Messages.get(self, "typical_ability_desc", 2)
	end
end

function Dagger:upgradeAbilityStat(level: number): string?
	return string.format("%d", 2 + level)
end

function Dagger.sneakAbility(hero: any, target: number?, maxDist: number, invisTurns: number, wep: any)
	if target == nil then
		return
	end

	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	local GLog = J.GLog
	local Messages = J.Messages
	PathFinder.buildDistanceMap(
		Dungeon.hero.pos,
		J.BArray.or_(Dungeon.level.passable, Dungeon.level.avoid, nil),
		maxDist
	)
	if PathFinder.distance[target] == Jm.INT_MAX or not Dungeon.level.heroFOV[target] or hero.rooted then
		GLog.w(Messages.get(wep, "ability_target_range"))
		if Dungeon.hero.rooted then
			J.PixelScene.shake(1, 1)
		end
		return
	end

	if J.Actor.findChar(target) ~= nil then
		GLog.w(Messages.get(wep, "ability_occupied"))
		return
	end

	wep:beforeAbilityUsed(hero, nil)
	J.Buff.prolong(hero, J.Invisibility, invisTurns - 1) --1 fewer turns as ability is instant

	Dungeon.hero.sprite:turnTo(Dungeon.hero.pos, target)
	Dungeon.hero.pos = target
	Dungeon.level:occupyCell(Dungeon.hero)
	Dungeon.observe()
	J.GameScene.updateFog()
	Dungeon.hero:checkVisibleMobs()

	Dungeon.hero.sprite:place(Dungeon.hero.pos)
	local Speck = J.Speck
	J.CellEmitter.get(Dungeon.hero.pos):burst(Speck.factory(Speck.WOOL), 6)
	J.Sample.INSTANCE:play(J.Assets.Sounds.PUFF)

	hero:next()
	wep:afterAbilityUsed(hero)
end

return Dagger
