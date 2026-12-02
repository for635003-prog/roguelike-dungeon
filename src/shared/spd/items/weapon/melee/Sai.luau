-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Sai.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The sprite's attack callback is a plain function (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Sai = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Sai", MeleeWeapon)

function Sai:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.SAI or 0
	self._hitSound = J.Assets.Sounds.HIT_STAB
	self.hitSoundPitch = f32(1.3)

	self.tier = 3
	self.DLY = f32(0.5) --2x speed
end

function Sai:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return Jm.round(f32(f32(2.5) * (self.tier + 1))) --10 base, down from 20
		+ lvl * Jm.round(f32(f32(0.5) * (self.tier + 1))) --+2 per level, down from +4
end

function Sai:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Sai:duelistAbility(hero: any, target: number?)
	--+(4+lvl) damage, roughly +60% base damage, +67% scaling
	local dmgBoost = self.augment:damageFactor(4 + self:buffedLvl())
	Sai.comboStrikeAbility(hero, target, 0, dmgBoost, self)
end

function Sai:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 4 + self:buffedLvl() else 4
	if self.levelKnown then
		return J.Messages.get(self, "ability_desc", self.augment:damageFactor(dmgBoost))
	else
		return J.Messages.get(self, "typical_ability_desc", self.augment:damageFactor(dmgBoost))
	end
end

function Sai:upgradeAbilityStat(level: number): string?
	return "+" .. string.format("%d", self.augment:damageFactor(4 + level))
end

function Sai.comboStrikeAbility(hero: any, target: number?, multiPerHit: number, boostPerHit: number, wep: any)
	if target == nil then
		return
	end

	local Dungeon = J.Dungeon
	local GLog = J.GLog
	local Messages = J.Messages
	local enemy = J.Actor.findChar(target)
	if enemy == nil or enemy == hero or hero:isCharmedBy(enemy) or not Dungeon.level.heroFOV[target] then
		GLog.w(Messages.get(wep, "ability_no_target"))
		return
	end

	hero.belongings.abilityWeapon = wep
	if not hero:canAttack(enemy) then
		GLog.w(Messages.get(wep, "ability_target_range"))
		hero.belongings.abilityWeapon = nil
		return
	end
	hero.belongings.abilityWeapon = nil

	hero.sprite:attack(enemy.pos, function()
		wep:beforeAbilityUsed(hero, enemy)
		J.AttackIndicator.target(enemy)

		local recentHits = 0
		local buff = hero:buff(Sai.ComboStrikeTracker)
		if buff ~= nil then
			recentHits = buff.hits
			buff:detach()
		end

		local hit = hero:attack(
			enemy,
			f32(1 + f32(multiPerHit * recentHits)),
			boostPerHit * recentHits,
			J.Char.INFINITE_ACCURACY
		)
		if hit and not enemy:isAlive() then
			wep.onAbilityKill(hero, enemy)
		end

		J.Invisibility.dispel()
		hero:spendAndNext(hero:attackDelay())
		if recentHits >= 2 and hit then
			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
		end

		wep:afterAbilityUsed(hero)
	end)
end

-- ---------- ComboStrikeTracker ----------

local Buff = J.Buff
local ComboStrikeTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Sai$ComboStrikeTracker", Buff)
Sai.ComboStrikeTracker = ComboStrikeTracker

ComboStrikeTracker.DURATION = 5

function ComboStrikeTracker:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self.comboTime = 0
	self.initialTime = 5
	self.hits = 0
end

function ComboStrikeTracker:icon(): number
	local hero = J.Dungeon.hero
	local Gloves, Gauntlet = J.Gloves, J.Gauntlet
	local weapon, second = hero.belongings:weapon(), hero.belongings:secondWep()
	local BuffIndicator = J.BuffIndicator
	if
		Class.isA(weapon, Gloves)
		or Class.isA(weapon, Sai)
		or Class.isA(weapon, Gauntlet)
		or Class.isA(second, Gloves)
		or Class.isA(second, Sai)
		or Class.isA(second, Gauntlet)
	then
		return BuffIndicator.DUEL_COMBO
	else
		return BuffIndicator.NONE
	end
end

function ComboStrikeTracker:act(): boolean
	self.comboTime = f32(self.comboTime - J.Actor.TICK)
	self:spend(J.Actor.TICK)
	if self.comboTime <= 0 then
		self:detach()
	end
	return true
end

function ComboStrikeTracker:addHit(enemy: any)
	self.hits += 1
	if self.comboTime <= 5 then
		self.comboTime = 5
		self.initialTime = 5
	end

	if not enemy:isAlive() or (enemy:buff(J.Corruption) ~= nil and enemy.HP == enemy.HT) then
		self.comboTime = 15
		self.initialTime = 15
	end

	if self.hits >= 2 and self:icon() ~= J.BuffIndicator.NONE then
		J.GLog.p(J.Messages.get(J.Combo, "combo", self.hits))
	end
end

function ComboStrikeTracker:iconFadePercent(): number
	return math.max(0, f32((self.initialTime - self.comboTime) / self.initialTime))
end

function ComboStrikeTracker:iconTextDisplay(): string
	return string.format("%d", Jm.toInt(self.comboTime))
end

function ComboStrikeTracker:desc(): string
	return J.Messages.get(self, "desc", self.hits, self:dispTurns(self.comboTime))
end

local TIME = "combo_time"
local INITIAL_TIME = "initial_time"
ComboStrikeTracker.RECENT_HITS = "recent_hits"

function ComboStrikeTracker:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(TIME, self.comboTime)
	bundle:put(INITIAL_TIME, self.initialTime)
	bundle:put(ComboStrikeTracker.RECENT_HITS, self.hits)
end

function ComboStrikeTracker:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.comboTime = bundle:getInt(TIME)
	self.initialTime = bundle:getInt(INITIAL_TIME)
	self.hits = bundle:getInt(ComboStrikeTracker.RECENT_HITS)
end

return Sai
