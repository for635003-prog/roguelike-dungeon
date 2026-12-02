-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/MonkEnergy.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's field `cooldown` shares its name with Actor's method cooldown(), so the field is
-- `_cooldown` (docs/PORTING.md section 3). The static nested MonkAbility and its subclasses and
-- buffs are fields of this module's classes, as Char.luau reaches them
-- (MonkEnergy.MonkAbility.UnarmedAbilityTracker, MonkAbility.Focus.FocusBuff,
-- MonkAbility.Meditate.MeditateResistance). The callbacks of sprite.attack and sprite.jump are
-- plain functions; Meditate's anonymous Actor is an Actor with act assigned on it (section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Buff = J.Buff
local FlavourBuff = J.FlavourBuff
local MonkEnergy = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.MonkEnergy", Buff)
Class.implements(MonkEnergy, J.ActionIndicator.Action)

local P = "com.shatteredpixel.shatteredpixeldungeon.actors.buffs.MonkEnergy$"

local MAX_COOLDOWN = 5

local function talent(name: string): any
	return J.Talent[name]
end

function MonkEnergy:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self.energy = 0
	self._cooldown = 0 -- currently unused, abilities had cooldowns prior to v2.5
end

function MonkEnergy:icon(): number
	return J.BuffIndicator.MONK_ENERGY
end

function MonkEnergy:tintIcon(icon: any)
	if self._cooldown > 0 then
		icon:hardlight(0.33, 0.33, 1)
	else
		icon:resetColor()
	end
end

function MonkEnergy:iconFadePercent(): number
	return J.GameMath.gate(0, f32(self._cooldown / MAX_COOLDOWN), 1)
end

function MonkEnergy:iconTextDisplay(): string
	if self._cooldown > 0 then
		return tostring(self._cooldown)
	else
		return ""
	end
end

function MonkEnergy:act(): boolean
	if self._cooldown > 0 then
		self._cooldown -= 1
		if self._cooldown == 0 and self.energy >= 1 then
			J.ActionIndicator.setAction(self)
		end
		J.BuffIndicator.refreshHero()
	end

	self:spend(J.Actor.TICK)
	return true
end

function MonkEnergy:detach()
	Buff.detach(self)
	J.ActionIndicator.clearAction()
end

function MonkEnergy:desc(): string
	local desc = J.Messages.get(self, "desc", Jm.toInt(self.energy), self:energyCap())
	if self._cooldown > 0 then
		desc ..= "\n\n" .. J.Messages.get(self, "desc_cooldown", self._cooldown)
	end
	return desc
end

MonkEnergy.ENERGY = "energy"
MonkEnergy.COOLDOWN = "cooldown"

function MonkEnergy:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(MonkEnergy.ENERGY, self.energy)
	bundle:put(MonkEnergy.COOLDOWN, self._cooldown)
end

function MonkEnergy:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.energy = bundle:getFloat(MonkEnergy.ENERGY)
	self._cooldown = bundle:getInt(MonkEnergy.COOLDOWN)

	if self.energy >= 1 and self._cooldown == 0 then
		J.ActionIndicator.setAction(self)
	end
end

function MonkEnergy:gainEnergy(enemy: any)
	if self.target == nil then
		return
	end

	if not J.Regeneration.regenOn() then
		return -- to prevent farming boss minions
	end

	local energyGain

	-- bosses and minibosses give extra energy, certain enemies give half, otherwise give 1
	local Char = J.Char
	-- selene: allow(if_same_then_else)
	if Char.hasProp(enemy, Char.Property.BOSS) then
		energyGain = 5
	elseif Char.hasProp(enemy, Char.Property.MINIBOSS) then
		energyGain = 3
	elseif Class.isA(enemy, J.Ghoul) then
		energyGain = 0.5
	elseif Class.isA(enemy, J.RipperDemon) then
		energyGain = 0.5
	elseif Class.isA(enemy, J.YogDzewa.Larva) then
		energyGain = 0.5
	elseif Class.isA(enemy, J.Wraith) then
		energyGain = 0.5
	else
		energyGain = 1
	end

	local enGainMulti = 1
	local target = self.target
	if Class.isA(target, J.Hero) then
		local hero = target
		if hero:hasTalent(talent("UNENCUMBERED_SPIRIT")) then
			local points = hero:pointsInTalent(talent("UNENCUMBERED_SPIRIT"))

			local armor = hero.belongings:armor()
			if armor ~= nil then
				if armor.tier <= 1 and points >= 3 then
					enGainMulti = f32(enGainMulti + 1.00)
				elseif armor.tier <= 2 and points >= 2 then
					enGainMulti = f32(enGainMulti + 0.75)
				elseif armor.tier <= 3 and points >= 1 then
					enGainMulti = f32(enGainMulti + 0.50)
				end
			end

			local weapon = hero.belongings:weapon()
			local BrawlersStance = J.RingOfForce.BrawlersStance
			if
				Class.isA(weapon, J.MeleeWeapon)
				and (hero:buff(BrawlersStance) == nil or not hero:buff(BrawlersStance).active)
			then
				if weapon.tier <= 1 and points >= 3 then
					enGainMulti = f32(enGainMulti + 1.00)
				elseif weapon.tier <= 2 and points >= 2 then
					enGainMulti = f32(enGainMulti + 0.75)
				elseif weapon.tier <= 3 and points >= 1 then
					enGainMulti = f32(enGainMulti + 0.50)
				end
			end
		end
	end
	energyGain = f32(energyGain * enGainMulti)

	self.energy = f32(self.energy + energyGain)
	-- if we kill while using an ability, don't apply the cap yet, will be enforced after spending
	if target:buff(MonkEnergy.MonkAbility.UnarmedAbilityTracker) == nil then
		self.energy = math.min(self.energy, self:energyCap())
	end

	if self.energy >= 1 and self._cooldown == 0 then
		J.ActionIndicator.setAction(self)
	end
	J.BuffIndicator.refreshHero()
end

-- 10 at base, 20 at level 30
function MonkEnergy:energyCap(): number
	return math.max(10, 5 + J.Dungeon.hero.lvl // 2)
end

function MonkEnergy:abilityUsed(abil: any)
	self.energy = f32(self.energy - abil:energyCost())
	self.energy = math.min(self.energy, self:energyCap())

	local target = self.target
	if
		Class.isA(target, J.Hero)
		and target:hasTalent(talent("COMBINED_ENERGY"))
		and abil:energyCost() >= 5 - target:pointsInTalent(talent("COMBINED_ENERGY"))
	then
		local Tracker = J.Talent.CombinedEnergyAbilityTracker
		local tracker = target:buff(Tracker)
		if tracker == nil or not tracker.wepAbilUsed then
			Buff.prolong(target, Tracker, 5).monkAbilused = true
		else
			tracker.monkAbilused = true
			self:processCombinedEnergy(tracker)
		end
	end

	if self._cooldown > 0 or self.energy < 1 then
		J.ActionIndicator.clearAction(self)
	else
		J.ActionIndicator.refresh()
	end
	J.BuffIndicator.refreshHero()
end

function MonkEnergy:abilitiesEmpowered(hero: any): boolean
	-- 100%/80%/60% energy at +1/+2/+3
	return f32(self.energy / self:energyCap())
		>= f32(f32(1.2) - f32(f32(0.2) * hero:pointsInTalent(talent("MONASTIC_VIGOR"))))
end

function MonkEnergy:processCombinedEnergy(tracker: any)
	self.energy = math.min(f32(self.energy + 1), self:energyCap())
	tracker:detach()
	if self.energy >= 1 then
		J.ActionIndicator.setAction(self)
	end
	J.BuffIndicator.refreshHero()
end

function MonkEnergy:actionName(): string
	return J.Messages.get(self, "action")
end

function MonkEnergy:actionIcon(): number
	return J.HeroIcon.MONK_ABILITIES
end

function MonkEnergy:secondaryVisual(): any
	local txt = Class.make(J.BitmapText, J.PixelScene.pixelFont)
	txt:text(tostring(Jm.toInt(self.energy)))
	txt:hardlight(J.CharSprite.POSITIVE)
	txt:measure()
	return txt
end

function MonkEnergy:indicatorColor(): number
	if self:abilitiesEmpowered(J.Dungeon.hero) then
		return 0xAAEE22
	else
		return 0xA08840
	end
end

function MonkEnergy:doAction()
	J.GameScene.show(Class.make(J.WndMonkAbilities, self))
end

-- ---------------- MonkAbility ----------------

local MonkAbility = Class.new(P .. "MonkAbility")
MonkEnergy.MonkAbility = MonkAbility

local function empowered(hero: any): boolean
	return Buff.affect(hero, MonkEnergy):abilitiesEmpowered(hero)
end

function MonkAbility:name(): string
	return J.Messages.get(self, "name")
end

function MonkAbility:desc(): string
	if empowered(J.Dungeon.hero) then
		return J.Messages.get(self, "empower_desc")
	else
		return J.Messages.get(self, "desc")
	end
end

-- public abstract int energyCost()
function MonkAbility:energyCost(): number
	error("abstract method MonkAbility.energyCost called on " .. tostring(Class.of(self)), 2)
end

function MonkAbility:usable(buff: any): boolean
	return buff.energy >= self:energyCost()
end

function MonkAbility:targetingPrompt(): string?
	return nil -- return a string if uses targeting
end

-- public abstract void doAbility(Hero hero, Integer target)
function MonkAbility:doAbility(_hero: any, _target: number?)
	error("abstract method MonkAbility.doAbility called on " .. tostring(Class.of(self)), 2)
end

local UnarmedAbilityTracker = Class.new(P .. "MonkAbility$UnarmedAbilityTracker", FlavourBuff)
MonkAbility.UnarmedAbilityTracker = UnarmedAbilityTracker

local FlurryEmpowerTracker = Class.new(P .. "MonkAbility$FlurryEmpowerTracker", FlavourBuff)
MonkAbility.FlurryEmpowerTracker = FlurryEmpowerTracker

local FlurryCooldownTracker = Class.new(P .. "MonkAbility$FlurryCooldownTracker", FlavourBuff)
MonkAbility.FlurryCooldownTracker = FlurryCooldownTracker

-- ---------------- Flurry ----------------

local Flurry = Class.new(P .. "MonkAbility$Flurry", MonkAbility)
MonkAbility.Flurry = Flurry

function Flurry:energyCost(): number
	return 1
end

function Flurry:usable(buff: any): boolean
	return MonkAbility.usable(self, buff) and buff.target:buff(FlurryCooldownTracker) == nil
end

function Flurry:desc(): string
	local hero = J.Dungeon.hero
	if empowered(hero) then
		-- 1.5x hero unarmed damage (rounds the result)
		return J.Messages.get(self, "empower_desc", 2, Jm.round(f32(1.5 * (hero:STR() - 8))))
	else
		-- 1.5x hero unarmed damage (rounds the result)
		return J.Messages.get(self, "desc", 2, Jm.round(f32(1.5 * (hero:STR() - 8))))
	end
end

function Flurry:targetingPrompt(): string?
	return J.Messages.get(J.MeleeWeapon, "prompt")
end

function Flurry:doAbility(hero: any, target: number?)
	if target == nil or target == -1 then
		return
	end

	local Actor = J.Actor
	local Messages = J.Messages
	local enemy = Actor.findChar(target)
	if enemy == nil or enemy == hero or hero:isCharmedBy(enemy) or not J.Dungeon.level.heroFOV[target] then
		J.GLog.w(Messages.get(J.MeleeWeapon, "ability_no_target"))
		return
	end

	if empowered(hero) then
		Buff.affect(hero, FlurryEmpowerTracker, 0)
	end

	local tracker = Buff.affect(hero, UnarmedAbilityTracker)
	if not hero:canAttack(enemy) then
		J.GLog.w(Messages.get(J.MeleeWeapon, "ability_target_range"))
		tracker:detach()
		if hero:buff(FlurryEmpowerTracker) ~= nil then
			hero:buff(FlurryEmpowerTracker):detach()
		end
		return
	end

	local function finish()
		J.Invisibility.dispel()
		hero:next()
		tracker:detach()
		Buff.affect(hero, MonkEnergy):abilityUsed(self)
		if hero:buff(FlurryEmpowerTracker) ~= nil then
			hero:buff(FlurryEmpowerTracker):detach()
		end
		Buff.affect(hero, FlurryCooldownTracker, 0)
	end

	local INFINITE_ACCURACY = J.Char.INFINITE_ACCURACY
	hero.sprite:attack(enemy.pos, function()
		J.AttackIndicator.target(enemy)
		hero:attack(enemy, 1.5, 0, INFINITE_ACCURACY)

		if enemy:isAlive() then
			hero.sprite:attack(enemy.pos, function()
				hero:attack(enemy, 1.5, 0, INFINITE_ACCURACY)
				finish()
			end)
		else
			finish()
		end
	end)
end

-- ---------------- Focus ----------------

local Focus = Class.new(P .. "MonkAbility$Focus", MonkAbility)
MonkAbility.Focus = Focus

local FocusBuff = Class.new(P .. "MonkAbility$Focus$FocusBuff", Buff)
Focus.FocusBuff = FocusBuff

function Focus:energyCost(): number
	return 2
end

function Focus:usable(buff: any): boolean
	return MonkAbility.usable(self, buff) and buff.target:buff(FocusBuff) == nil
end

function Focus:doAbility(hero: any, _target: number?)
	Buff.affect(hero, FocusBuff)

	if empowered(hero) then
		hero:next()
	else
		hero:spendAndNext(1)
	end
	Buff.affect(hero, MonkEnergy):abilityUsed(self)
end

function FocusBuff:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE
	self.announced = true
end

function FocusBuff:icon(): number
	return J.BuffIndicator.MIND_VISION
end

function FocusBuff:tintIcon(icon: any)
	icon:hardlight(0.25, 1.5, 1)
end

-- ---------------- Dash ----------------

local Dash = Class.new(P .. "MonkAbility$Dash", MonkAbility)
MonkAbility.Dash = Dash

function Dash:energyCost(): number
	return 3
end

function Dash:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Dash:doAbility(hero: any, target: number?)
	if target == nil or target == -1 then
		return
	end
	local cell = target :: number

	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local Messages = J.Messages

	local range = 4
	if empowered(hero) then
		range += 4
	end

	if Dungeon.hero.rooted then
		J.PixelScene.shake(1, 1)
		J.GLog.w(Messages.get(J.MeleeWeapon, "ability_target_range"))
		return
	end

	if level:distance(hero.pos, cell) > range then
		J.GLog.w(Messages.get(J.MeleeWeapon, "ability_target_range"))
		return
	end

	if J.Actor.findChar(cell) ~= nil then
		J.GLog.w(Messages.get(J.MeleeWeapon, "ability_occupied"))
		return
	end

	local Ballistica = J.Ballistica
	local dash = Class.make(Ballistica, hero.pos, cell, Ballistica.PROJECTILE)

	if dash.collisionPos ~= cell or (level.solid[cell] and not level.passable[cell]) then
		J.GLog.w(Messages.get(J.MeleeWeapon, "ability_target_range"))
		return
	end

	hero:busy()
	J.Sample.INSTANCE:play(J.Assets.Sounds.MISS)
	local Speck = J.Speck
	hero.sprite
		:emitter()
		:start(Speck.factory(Speck.JET), 0.01, Jm.round(f32(4 + f32(2 * level:trueDistance(hero.pos, cell)))))
	hero.sprite:jump(hero.pos, cell, 0, 0.1, function()
		if level.map[hero.pos] == J.Terrain.OPEN_DOOR then
			J.Door.leave(hero.pos)
		end
		hero.pos = cell
		level:occupyCell(hero)
		hero:next()
	end)

	Buff.affect(hero, MonkEnergy):abilityUsed(self)
end

-- ---------------- DragonKick ----------------

local DragonKick = Class.new(P .. "MonkAbility$DragonKick", MonkAbility)
MonkAbility.DragonKick = DragonKick

function DragonKick:energyCost(): number
	return 4
end

function DragonKick:desc(): string
	local hero = J.Dungeon.hero
	if empowered(hero) then
		-- 9x hero unarmed damage
		return J.Messages.get(self, "empower_desc", 9, 9 * (hero:STR() - 8))
	else
		-- 6x hero unarmed damage
		return J.Messages.get(self, "desc", 6, 6 * (hero:STR() - 8))
	end
end

function DragonKick:targetingPrompt(): string?
	return J.Messages.get(J.MeleeWeapon, "prompt")
end

-- knocks ch back along the line from the hero through it, paralysing it for the distance flown
-- when `para` is still active (the original checks the kicked enemy for every knocked char)
local function knockBack(hero: any, ch: any, para: any)
	local Ballistica = J.Ballistica
	-- trace a ballistica to our target (which will also extend past them
	local trajectory = Class.make(Ballistica, hero.pos, ch.pos, Ballistica.STOP_TARGET)
	-- trim it to just be the part that goes past them
	trajectory = Class.make(
		Ballistica,
		trajectory.collisionPos,
		trajectory.path:get(trajectory.path:size() - 1),
		Ballistica.PROJECTILE
	)
	-- knock them back along that ballistica
	J.WandOfBlastWave.throwChar(ch, trajectory, 6, true, false, hero)

	if trajectory.dist > 0 and para:isActive() then
		Buff.affect(ch, J.Paralysis, math.min(6, trajectory.dist))
	end
end

function DragonKick:doAbility(hero: any, target: number?)
	if target == nil or target == -1 then
		return
	end

	local Actor = J.Actor
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	local enemy = Actor.findChar(target)
	if enemy == nil or enemy == hero or hero:isCharmedBy(enemy) or not Dungeon.level.heroFOV[target] then
		J.GLog.w(Messages.get(J.MeleeWeapon, "ability_no_target"))
		return
	end

	local tracker = Buff.affect(hero, UnarmedAbilityTracker)
	if not hero:canAttack(enemy) then
		J.GLog.w(Messages.get(J.MeleeWeapon, "ability_target_range"))
		tracker:detach()
		return
	end

	hero.sprite:attack(enemy.pos, function()
		J.AttackIndicator.target(enemy)
		local isEmpowered = empowered(hero)

		local oldPos = enemy.pos
		if hero:attack(enemy, if isEmpowered then 9 else 6, 0, J.Char.INFINITE_ACCURACY) then
			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
		end

		if oldPos == enemy.pos then
			knockBack(hero, enemy, enemy)
		end
		J.Invisibility.dispel()
		hero:spendAndNext(hero:attackDelay())
		tracker:detach()
		Buff.affect(hero, MonkEnergy):abilityUsed(self)

		if isEmpowered then
			for _, ch in Actor.chars() do
				if
					ch ~= enemy
					and ch.alignment == J.Char.Alignment.ENEMY
					and Dungeon.level:adjacent(ch.pos, hero.pos)
				then
					knockBack(hero, ch, enemy)
				end
			end
		end
	end)
end

-- ---------------- Meditate ----------------

local Meditate = Class.new(P .. "MonkAbility$Meditate", MonkAbility)
MonkAbility.Meditate = Meditate

local MeditateResistance = Class.new(P .. "MonkAbility$Meditate$MeditateResistance", FlavourBuff)
Meditate.MeditateResistance = MeditateResistance

function MeditateResistance:init()
	FlavourBuff.init(self)
	self._actPriority = J.Actor.HERO_PRIO + 1 -- ends just before the hero acts
end

function Meditate:energyCost(): number
	return 5
end

function Meditate:doAbility(hero: any, _target: number?)
	local Actor = J.Actor

	hero.sprite:operate(hero.pos)
	J.GameScene.flash(0x88000000, false)
	J.Sample.INSTANCE:play(J.Assets.Sounds.SCAN)

	for _, b in hero:buffs() do
		if b.type == Buff.buffType.NEGATIVE and not Class.isA(b, J.AllyBuff) and not Class.isA(b, J.LostInventory) then
			b:detach()
		end
	end

	-- we process this as 5x wait actions instead of one 5 tick action to prevent
	-- effects like time freeze from eating the whole action duration
	for _ = 1, 5 do
		hero:spendConstant(Actor.TICK)
	end

	if empowered(hero) then
		local toHeal = Jm.round(f32((hero.HT - hero.HP) / 5))
		if toHeal > 0 then
			Buff.affect(hero, J.Healing):setHeal(toHeal, 0, 1)
		end
		Buff.affect(hero, MeditateResistance, hero:cooldown())
	end

	local delayed = Class.make(Actor)
	delayed._actPriority = Actor.VFX_PRIO
	delayed.act = function(this: any): boolean
		Buff.affect(hero, J.Recharging, 8)
		Buff.affect(hero, J.ArtifactRecharge):extend(8).ignoreHornOfPlenty = false
		Actor.remove(this)
		return true
	end
	Actor.addDelayed(delayed, f32(hero:cooldown() - 1))

	hero:next()
	hero:busy()
	Buff.affect(hero, MonkEnergy):abilityUsed(self)
end

MonkAbility.abilities =
	J.JArray.of(Class.make(Flurry), Class.make(Focus), Class.make(Dash), Class.make(DragonKick), Class.make(Meditate))

return MonkEnergy
