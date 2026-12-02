-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/MasterThievesArmband.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Thievery is a non-static inner class (Artifact.ArtifactBuff); StolenTracker is static.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Artifact = J.Artifact
local MasterThievesArmband =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.MasterThievesArmband", Artifact)

MasterThievesArmband.AC_STEAL = "STEAL"

function MasterThievesArmband:init()
	Artifact.init(self)
	self._image = J.ItemSpriteSheet.ARTIFACT_ARMBAND

	self.levelCap = 10

	self._charge = 0
	self.partialCharge = 0
	self.chargeCap = 5 + self:level() // 2

	self._defaultAction = MasterThievesArmband.AC_STEAL

	local armband = self
	local Listener = J.CellSelector.Listener
	local targeter = Class.make(Listener)
	targeter.onSelect = function(_: any, target: number?)
		armband:onTargeterSelect(target)
	end
	targeter.prompt = function(_: any): string
		return J.Messages.get(MasterThievesArmband, "prompt")
	end
	self.targeter = targeter
end

function MasterThievesArmband:actions(hero: any): any
	local actions = Artifact.actions(self, hero)
	if self:isEquipped(hero) and self._charge > 0 and hero:buff(J.MagicImmune) == nil and not self.cursed then
		actions:add(MasterThievesArmband.AC_STEAL)
	end
	return actions
end

function MasterThievesArmband:execute(hero: any, action: string?)
	if action == nil then
		Artifact.execute(self, hero)
		return
	end
	Artifact.execute(self, hero, action)

	if hero:buff(J.MagicImmune) ~= nil then
		return
	end

	if action == MasterThievesArmband.AC_STEAL then
		local GLog = J.GLog
		local Messages = J.Messages
		J.Item.curUser = hero

		if not self:isEquipped(hero) then
			GLog.i(Messages.get(Artifact, "need_to_equip"))
			self.usesTargeting = false
		elseif self._charge < 1 then
			GLog.i(Messages.get(self, "no_charge"))
			self.usesTargeting = false
		elseif self.cursed then
			GLog.w(Messages.get(self, "cursed"))
			self.usesTargeting = false
		else
			self.usesTargeting = true
			J.GameScene.selectCell(self.targeter)
		end
	end
end

-- the steal, once the hero's attack animation has played
function MasterThievesArmband:stealFrom(ch: any)
	local Dungeon = J.Dungeon
	local Buff = J.Buff
	local GLog = J.GLog
	local Messages = J.Messages
	local Sample = J.Sample
	local curUser = J.Item.curUser
	local StolenTracker = MasterThievesArmband.StolenTracker

	Sample.INSTANCE:play(J.Assets.Sounds.HIT)

	local surprised = ch:surprisedBy(curUser, false)
	local lootMultiplier = f32(1 + f32(f32(0.1) * self:level()))
	local debuffDuration = 3 + self:level() // 2

	J.Invisibility.dispel(curUser)

	if surprised then
		lootMultiplier = f32(lootMultiplier + f32(0.5))
		J.Surprise.hit(ch)
		Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
		debuffDuration += 2
		self.exp += 2
	end

	local lootChance = f32(ch:lootChance() * lootMultiplier)

	-- selene: allow(if_same_then_else)
	if Dungeon.hero.lvl > ch.maxLvl + 2 then
		lootChance = 0
	elseif ch:buff(StolenTracker) ~= nil then
		lootChance = 0
	end

	if lootChance == 0 then
		GLog.w(Messages.get(MasterThievesArmband, "no_steal"))
	elseif J.Random.Float() <= lootChance then
		local loot = ch:createLoot()
		if J.Challenges.isItemBlocked(loot) then
			GLog.i(Messages.get(MasterThievesArmband, "failed_steal"))
			Buff.affect(ch, StolenTracker):setItemStolen(false)
		else
			if loot:doPickUp(curUser) then
				--item collection happens instantly
				curUser:spend(-loot:pickupDelay())
			else
				Dungeon.level:drop(loot, curUser.pos).sprite:drop()
			end
			GLog.i(Messages.get(MasterThievesArmband, "stole_item", loot:name()))
			Buff.affect(ch, StolenTracker):setItemStolen(true)
		end
	else
		GLog.i(Messages.get(MasterThievesArmband, "failed_steal"))
		Buff.affect(ch, StolenTracker):setItemStolen(false)
	end

	Buff.prolong(ch, J.Blindness, debuffDuration)
	Buff.prolong(ch, J.Cripple, debuffDuration)
	if surprised then
		Buff.prolong(ch, J.Weakness, debuffDuration)
	end

	Artifact.artifactProc(ch, self:visiblyUpgraded(), 1)

	self._charge -= 1
	self.exp += 3
	J.Talent.onArtifactUsed(Dungeon.hero)
	while self.exp >= (10 + Jm.round(f32(f32(3.33) * self:level()))) and self:level() < self.levelCap do
		self.exp -= 10 + Jm.round(f32(f32(3.33) * self:level()))
		J.Catalog.countUse(MasterThievesArmband)
		GLog.p(Messages.get(MasterThievesArmband, "level_up"))
		self:upgrade()
	end
	J.Item.updateQuickslot()
	curUser:next()
end

-- targeter.onSelect(target)
function MasterThievesArmband:onTargeterSelect(target: number?)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Char = J.Char
	local GLog = J.GLog
	local Messages = J.Messages
	local curUser = J.Item.curUser

	if target == nil then
		return
	elseif not Dungeon.level:adjacent(curUser.pos, target) or Actor.findChar(target) == nil then
		GLog.w(Messages.get(MasterThievesArmband, "no_target"))
	else
		local ch = Actor.findChar(target)
		if Class.isA(ch, J.Shopkeeper) then
			GLog.w(Messages.get(MasterThievesArmband, "steal_shopkeeper"))
		elseif
			ch.alignment ~= Char.Alignment.ENEMY
			and not (Class.isA(ch, J.Mimic) and ch.alignment == Char.Alignment.NEUTRAL)
		then
			GLog.w(Messages.get(MasterThievesArmband, "no_target"))
		elseif Class.isA(ch, J.Mob) then
			curUser:busy()
			local callback = function()
				self:stealFrom(ch)
			end
			curUser.sprite:attack(target, callback)
		end
	end
end

-- ---------- StolenTracker ----------

local CounterBuff = J.CounterBuff
--counter of 0 for attempt but no success, 1 for success
local StolenTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.items.artifacts.MasterThievesArmband$StolenTracker",
	CounterBuff
)
MasterThievesArmband.StolenTracker = StolenTracker

function StolenTracker:init()
	CounterBuff.init(self)
	self.revivePersists = true
end

function StolenTracker:setItemStolen(stolen: boolean)
	if stolen then
		self:countUp(1)
	end
end

function StolenTracker:itemWasStolen(): boolean
	return self:count() > 0
end

function MasterThievesArmband:passiveBuff(): any
	return Class.make(MasterThievesArmband.Thievery, self)
end

function MasterThievesArmband:charge(target: any, amount: number)
	if self.cursed or target:buff(J.MagicImmune) ~= nil then
		return
	end
	if self._charge < self.chargeCap then
		self.partialCharge = f32(self.partialCharge + f32(f32(0.1) * amount))
		while self.partialCharge >= 1 do
			self._charge += 1
			self.partialCharge = f32(self.partialCharge - 1)
		end
		if self._charge >= self.chargeCap then
			J.GLog.p(J.Messages.get(MasterThievesArmband, "full"))
			self.partialCharge = 0
			self._charge = self.chargeCap
		end
		J.Item.updateQuickslot()
	end
end

function MasterThievesArmband:upgrade(n: any?): any
	if n ~= nil then
		return Artifact.upgrade(self, n)
	end
	self.chargeCap = 5 + (self:level() + 1) // 2
	return Artifact.upgrade(self)
end

function MasterThievesArmband:desc(): string
	local desc = Artifact.desc(self)

	if self:isEquipped(J.Dungeon.hero) then
		if self.cursed then
			desc ..= "\n\n" .. J.Messages.get(self, "desc_cursed")
		else
			desc ..= "\n\n" .. J.Messages.get(self, "desc_worn")
		end
	end

	return desc
end

-- ---------- Thievery ----------

local ArtifactBuff = Artifact.ArtifactBuff
local Thievery = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.MasterThievesArmband$Thievery", ArtifactBuff)
)
MasterThievesArmband.Thievery = Thievery

function Thievery:act(): boolean
	local Dungeon = J.Dungeon
	if self._artifact.cursed and Dungeon.gold > 0 and J.Random.Int(5) == 0 then
		Dungeon.gold -= 1
		J.Item.updateQuickslot()
	end

	self:spend(J.Actor.TICK)
	return true
end

function Thievery:gainCharge(levelPortion: number)
	local a = self._artifact
	if a.cursed or self.target:buff(J.MagicImmune) ~= nil then
		return
	end

	if a._charge < a.chargeCap then
		--3 charges per hero lvl at +0, scaling to 4.5 per lvl at +10
		local chargeGain = f32(f32(3 + f32(f32(0.15) * a:level())) * levelPortion)
		chargeGain = f32(chargeGain * Artifact.rechargeSpeedMultiplier(self.target))

		a.partialCharge = f32(a.partialCharge + chargeGain)
		while a.partialCharge > 1 do
			a.partialCharge = f32(a.partialCharge - 1)
			a._charge += 1
			J.Item.updateQuickslot()

			if a._charge == a.chargeCap then
				J.GLog.p(J.Messages.get(MasterThievesArmband, "full"))
				a.partialCharge = 0
			end
		end
	else
		a.partialCharge = 0
	end
end

function Thievery:steal(item: any): boolean
	local a = self._artifact
	local chargesUsed = self:chargesToUse(item)
	local stealChance = self:stealChance(item)
	if J.Random.Float() > stealChance then
		return false
	else
		a._charge -= chargesUsed
		a.exp += 4 * chargesUsed
		J.GLog.i(J.Messages.get(MasterThievesArmband, "stole_item", item:name()))

		J.Talent.onArtifactUsed(J.Dungeon.hero)
		while a.exp >= (10 + Jm.round(f32(f32(3.33) * a:level()))) and a:level() < a.levelCap do
			a.exp -= 10 + Jm.round(f32(f32(3.33) * a:level()))
			J.Catalog.countUse(MasterThievesArmband)
			J.GLog.p(J.Messages.get(MasterThievesArmband, "level_up"))
			a:upgrade()
		end
		J.Item.updateQuickslot()
		return true
	end
end

function Thievery:stealChance(item: any): number
	local chargesUsed = self:chargesToUse(item)
	local val = f32(chargesUsed * f32(10 + f32(self._artifact:level() / 2)))
	return math.min(1, f32(val / item:value()))
end

function Thievery:chargesToUse(item: any): number
	local a = self._artifact
	local value = item:value()
	local valUsing = 0
	local chargesUsed = 0
	while valUsing < value and chargesUsed < a._charge do
		valUsing = f32(valUsing + f32(10 + f32(a:level() / 2)))
		chargesUsed += 1
	end
	return chargesUsed
end

return MasterThievesArmband
