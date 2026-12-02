-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/WandOfWarding.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Ward's `wandHeal(wandLevel)` and `wandHeal(wandLevel, healFactor)` are one method (the factor
-- defaults to 1); its `sprite()` is `sprite_()`, as Mob's (the field `sprite` keeps the name).
-- GameScene.add(Mob, delay) puts the ward on the level (and adds its sprite and actor when a scene
-- is up): without GameScene, Dungeon.level.mobs.add. The dismiss window is a WndOptions handed to
-- GameScene's show.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Wand = J.Wand
local WandOfWarding = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfWarding", Wand)

local NPC = J.NPC
local Ward = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfWarding$Ward", NPC)
WandOfWarding.Ward = Ward

--this class is used so that wards and sentries can have two entries in the Bestiary
local WardSentry = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfWarding$Ward$WardSentry", Ward)
Ward.WardSentry = WardSentry

function WandOfWarding:init()
	Wand.init(self)
	self._image = J.ItemSpriteSheet.WAND_WARDING
	self.usesTargeting = false --player usually targets wards or spaces, not enemies

	self.wardAvailable = true
end

function WandOfWarding:collisionProperties(target: number): number
	local Ballistica = J.Ballistica
	if self.cursed then
		return Wand.collisionProperties(self, target)
	elseif not J.Dungeon.level.heroFOV[target] then
		return Ballistica.PROJECTILE
	else
		return Ballistica.STOP_TARGET
	end
end

function WandOfWarding:execute(hero: any, action: string?)
	--cursed warding does use targeting as it's just doing regular cursed zaps
	self.usesTargeting = self.cursed and self.cursedKnown
	Wand.execute(self, hero, action)
end

function WandOfWarding:tryToZap(owner: any, target: number): boolean
	if self.cursed then
		--we're not spawning a ward/sentry if cursed, so skip all special logic here
		return Wand.tryToZap(self, owner, target)
	end

	local Actor = J.Actor
	local currentWardEnergy = 0
	for _, ch in Actor.chars() do
		if Class.isA(ch, Ward) then
			currentWardEnergy += ch.tier
		end
	end

	if Class.isA(J.Stasis.getStasisAlly(), Ward) then
		currentWardEnergy += J.Stasis.getStasisAlly().tier
	end

	local maxWardEnergy = 0
	for _, buff in J.Item.curUser:buffs() do
		if Class.isA(buff, Wand.Charger) then
			if Class.isA(buff:wand(), WandOfWarding) then
				maxWardEnergy += 2 + buff:wand():level()
			end
		end
	end

	self.wardAvailable = (currentWardEnergy < maxWardEnergy)

	local ch = Actor.findChar(target)
	if Class.isA(ch, Ward) then
		if not self.wardAvailable and ch.tier <= 3 then
			J.GLog.w(J.Messages.get(self, "no_more_wards"))
			return false
		end
	else
		if (currentWardEnergy + 1) > maxWardEnergy then
			J.GLog.w(J.Messages.get(self, "no_more_wards"))
			return false
		end
	end

	return Wand.tryToZap(self, owner, target)
end

function WandOfWarding:onZap(bolt: any)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local GLog = J.GLog
	local Messages = J.Messages
	local WardParticle = J.MagicMissile.WardParticle

	local target = bolt.collisionPos
	local ch = Actor.findChar(target)
	if ch ~= nil and not Class.isA(ch, Ward) then
		if bolt.dist > 1 then
			target = bolt.path:get(bolt.dist - 1)
		end

		ch = Actor.findChar(target)
		if ch ~= nil and not Class.isA(ch, Ward) then
			GLog.w(Messages.get(self, "bad_location"))
			Dungeon.level:pressCell(bolt.collisionPos)
			return
		end
	end

	if ch ~= nil then
		if Class.isA(ch, Ward) then
			if self.wardAvailable then
				ch:upgrade(self:buffedLvl())
			else
				ch:wandHeal(self:buffedLvl())
			end
			ch.sprite:emitter():burst(WardParticle.UP, ch.tier)
		else
			GLog.w(Messages.get(self, "bad_location"))
			Dungeon.level:pressCell(target)
		end
	elseif not Dungeon.level.passable[target] then
		GLog.w(Messages.get(self, "bad_location"))
		Dungeon.level:pressCell(target)
	else
		local ward = Class.make(Ward)
		ward.pos = target
		ward.wandLevel = self:buffedLvl()
		J.GameScene.add(ward, 1)
		Dungeon.level:occupyCell(ward)
		ward.sprite:emitter():burst(WardParticle.UP, ward.tier)
		Dungeon.level:pressCell(target)
	end
end

function WandOfWarding:fx(bolt: any, callback: () -> ())
	local curUser = J.Item.curUser
	local MagicMissile = J.MagicMissile
	local m =
		MagicMissile.boltFromChar(curUser.sprite.parent, MagicMissile.WARD, curUser.sprite, bolt.collisionPos, callback)

	if bolt.dist > 10 then
		m:setSpeed(bolt.dist * 20)
	end
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function WandOfWarding:onHit(staff: any, attacker: any, _defender: any, _damage: number)
	local level = math.max(0, staff:buffedLvl())

	-- lvl 0 - 20%
	-- lvl 1 - 33%
	-- lvl 2 - 43%
	local procChance = f32(f32(f32(level + 1) / f32(level + 5)) * Wand.procChanceMultiplier(attacker))
	if J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		for _, ch in J.Actor.chars() do
			if Class.isA(ch, Ward) then
				ch:wandHeal(staff:buffedLvl(), powerMulti)
				ch.sprite:emitter():burst(J.MagicMissile.WardParticle.UP, ch.tier)
			end
		end
	end
end

function WandOfWarding:staffFx(particle: any)
	particle:color(0x8822FF)
	particle.am = f32(0.3)
	particle:setLifespan(3)
	particle.speed:polar(J.Random.Float(J.PointF.PI2), f32(0.3))
	particle:setSize(1, 2)
	particle:radiateXY(f32(2.5))
end

function WandOfWarding:statsDesc(): string
	if self.levelKnown then
		return J.Messages.get(self, "stats_desc", self:level() + 2)
	else
		return J.Messages.get(self, "stats_desc", 2)
	end
end

function WandOfWarding:upgradeStat1(level: number): string?
	return tostring(2 + level) .. "-" .. tostring(8 + 4 * level)
end

function WandOfWarding:upgradeStat2(level: number): string?
	return tostring(level + 2)
end

-- ---------- Ward ----------

function Ward:init()
	NPC.init(self)
	local Char = J.Char

	self.tier = 1
	self.wandLevel = 1

	self.totalZaps = 0

	self.spriteClass = J.WardSprite

	self.alignment = Char.Alignment.ALLY

	self._properties:add(Char.Property.IMMOVABLE)
	self._properties:add(Char.Property.INORGANIC)

	self.viewDistance = 4
	self.state = self.WANDERING

	self.immunities:add(J.Sleep)
	self.immunities:add(J.Terror)
	self.immunities:add(J.Dread)
	self.immunities:add(J.Vertigo)
	self.immunities:add(J.AllyBuff)
end

function Ward:name(): string
	return J.Messages.get(self, "name_" .. tostring(self.tier))
end

function Ward:upgrade(wandLevel: number)
	if self.wandLevel < wandLevel then
		self.wandLevel = wandLevel
	end

	local tier = self.tier
	if tier == 3 then
		self.HT = 35
		self.HP = 15 + (5 - self.totalZaps) * 4
	elseif tier == 4 then
		self.HT = 54
		self.HP += 19
	elseif tier == 5 then
		self.HT = 84
		self.HP += 30
	elseif tier == 6 then
		self:wandHeal(wandLevel)
	end
	-- tiers 1 and 2 (and any other): do nothing

	if J.Actor.chars():contains(self) and self.tier >= 3 then
		J.Bestiary.setSeen(WardSentry)
	end

	if self.tier < 6 then
		self.tier += 1
		self.viewDistance += 1
		if self.sprite ~= nil then
			self.sprite:updateTier(self.tier)
			self.sprite:place(self.pos)
		end
		J.GameScene.updateFog(self.pos, self.viewDistance + 1)
	end
end

-- wandHeal(wandLevel) and wandHeal(wandLevel, healFactor)
function Ward:wandHeal(wandLevel: number, healFactor: number?)
	local factor = if healFactor == nil then 1 else healFactor
	if self.wandLevel < wandLevel then
		self.wandLevel = wandLevel
	end

	local heal
	local tier = self.tier
	if tier == 2 then
		heal = Jm.round(f32(1 * factor))
	elseif tier == 3 then
		heal = Jm.round(f32(J.Random.IntRange(1, 2) * factor))
	elseif tier == 4 then
		heal = Jm.round(f32(9 * factor)) --9/5 1.8
	elseif tier == 5 then
		heal = Jm.round(f32(12 * factor)) --12/6, 2
	elseif tier == 6 then
		heal = Jm.round(f32(16 * factor)) --16/7, 2.28
	else
		return
	end

	if self.tier <= 3 then
		self.totalZaps = math.max(0, self.totalZaps - heal)
	else
		self.HP = math.min(self.HT, self.HP + heal)
	end
	if self.sprite ~= nil then
		self.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(heal), J.FloatingText.HEALING)
	end
end

function Ward:defenseSkill(enemy: any): number
	if self.tier > 3 then
		self._defenseSkill = 4 + J.Dungeon.scalingDepth()
	end
	return NPC.defenseSkill(self, enemy)
end

function Ward:drRoll(): number
	local dr = NPC.drRoll(self)
	if self.tier > 3 then
		return dr + Jm.round(f32(J.Random.NormalIntRange(0, 3 + J.Dungeon.scalingDepth() // 2) / f32(7 - self.tier)))
	else
		return dr
	end
end

function Ward:canAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	return Class.make(Ballistica, self.pos, enemy.pos, Ballistica.MAGIC_BOLT).collisionPos == enemy.pos
end

function Ward:doAttack(enemy: any): boolean
	local visible = self.fieldOfView[self.pos] or self.fieldOfView[enemy.pos]
	if visible then
		self.sprite:zap(enemy.pos)
	else
		self:zap()
	end

	return not visible
end

function Ward:zap()
	local Dungeon = J.Dungeon
	self:spend(1)

	--always hits
	local dmg = J.Hero.heroDamageIntRange(2 + self.wandLevel, 8 + 4 * self.wandLevel)
	local enemy = self.enemy
	enemy:damage(dmg, self)
	if enemy:isAlive() then
		Wand.wandProcStatic(enemy, self.wandLevel, 1)
	end

	if not enemy:isAlive() and enemy == Dungeon.hero then
		J.Badges.validateDeathFromFriendlyMagic()
		local Messages = J.Messages
		J.GLog.n(Messages.capitalize(Messages.get(self, "kill", self:name())))
		Dungeon.fail(WandOfWarding)
	end

	self.totalZaps += 1
	local tier = self.tier
	if tier == 4 then
		self:damage(5, self)
	elseif tier == 5 then
		self:damage(6, self)
	elseif tier == 6 then
		self:damage(7, self)
	else
		if self.totalZaps >= (2 * tier - 1) then
			self:die(self)
		end
	end
end

function Ward:onZapComplete()
	self:zap()
	self:next()
end

function Ward:getCloser(_target: number): boolean
	return false
end

function Ward:getFurther(_target: number): boolean
	return false
end

function Ward:sprite_(): any
	local sprite = NPC.sprite_(self)
	sprite:linkVisuals(self)
	return sprite
end

function Ward:updateSpriteState()
	NPC.updateSpriteState(self)
	self.sprite:updateTier(self.tier)
	self.sprite:place(self.pos)
end

function Ward:destroy()
	NPC.destroy(self)
	J.Dungeon.observe()
	J.GameScene.updateFog(self.pos, self.viewDistance + 1)
end

function Ward:canInteract(_c: any): boolean
	return true
end

function Ward:interact(c: any): boolean
	if c ~= J.Dungeon.hero then
		return true
	end
	J.Game.runOnRenderThread(function()
		local Messages = J.Messages
		local wnd = Class.make(
			J.WndOptions,
			self:sprite_(),
			Messages.get(self, "dismiss_title"),
			Messages.get(self, "dismiss_body"),
			Messages.get(self, "dismiss_confirm"),
			Messages.get(self, "dismiss_cancel")
		)
		wnd.onSelect = function(_: any, index: number)
			if index == 0 then
				self:die(nil)
			end
		end
		J.GameScene.show(wnd)
	end)
	return true
end

function Ward:description(): string
	local Messages = J.Messages
	if not J.Actor.chars():contains(self) then
		--for viewing in the journal
		if self.tier < 4 then
			return Messages.get(self, "desc_generic_ward")
		else
			return Messages.get(self, "desc_generic_sentry")
		end
	else
		return Messages.get(self, "desc_" .. tostring(self.tier), 2 + self.wandLevel, 8 + 4 * self.wandLevel, self.tier)
	end
end

local TIER = "tier"
local WAND_LEVEL = "wand_level"
local TOTAL_ZAPS = "total_zaps"

function Ward:storeInBundle(bundle: any)
	NPC.storeInBundle(self, bundle)
	bundle:put(TIER, self.tier)
	bundle:put(WAND_LEVEL, self.wandLevel)
	bundle:put(TOTAL_ZAPS, self.totalZaps)
end

function Ward:restoreFromBundle(bundle: any)
	NPC.restoreFromBundle(self, bundle)
	self.tier = bundle:getInt(TIER)
	self.viewDistance = 3 + self.tier
	self.wandLevel = bundle:getInt(WAND_LEVEL)
	self.totalZaps = bundle:getInt(TOTAL_ZAPS)
end

return WandOfWarding
