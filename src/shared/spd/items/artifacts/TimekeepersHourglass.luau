-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/TimekeepersHourglass.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- hourglassRecharge, timeStasis and timeFreeze are non-static inner classes
-- (Artifact.ArtifactBuff); the hourglass saves its active buff itself, as the original does.
-- sandBag is static. The stasis or freeze choice is WndOptions, shown once the windows are ported
-- (Artifact.showOptions); its two branches are `startStasis` and `startFreeze`.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Artifact = J.Artifact
local TimekeepersHourglass =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.TimekeepersHourglass", Artifact)

TimekeepersHourglass.AC_ACTIVATE = "ACTIVATE"

function TimekeepersHourglass:init()
	Artifact.init(self)
	self._image = J.ItemSpriteSheet.ARTIFACT_HOURGLASS

	self.levelCap = 5

	self._charge = 5 + self:level()
	self.partialCharge = 0
	self.chargeCap = 5 + self:level()

	self._defaultAction = TimekeepersHourglass.AC_ACTIVATE

	--keeps track of generated sandbags.
	self.sandBags = 0
end

function TimekeepersHourglass:resetForTrinity(visibleLevel: number)
	Artifact.resetForTrinity(self, visibleLevel)
	self._charge = Jm.idiv(visibleLevel, 2) - 1 --grants 4-10 turns of time freeze
end

function TimekeepersHourglass:actions(hero: any): any
	local actions = Artifact.actions(self, hero)
	if
		self:isEquipped(hero)
		and not self.cursed
		and hero:buff(J.MagicImmune) == nil
		and (self._charge > 0 or self._activeBuff ~= nil)
	then
		actions:add(TimekeepersHourglass.AC_ACTIVATE)
	end
	return actions
end

function TimekeepersHourglass:execute(hero: any, action: string?)
	if action == nil then
		Artifact.execute(self, hero)
		return
	end
	Artifact.execute(self, hero, action)

	if hero:buff(J.MagicImmune) ~= nil then
		return
	end

	if action == TimekeepersHourglass.AC_ACTIVATE then
		local GLog = J.GLog
		local Messages = J.Messages
		if not self:isEquipped(hero) then
			GLog.i(Messages.get(Artifact, "need_to_equip"))
		elseif self._activeBuff ~= nil then
			-- selene: allow(empty_if)
			if Class.isA(self._activeBuff, TimekeepersHourglass.timeStasis) then
				--do nothing
			else
				self._activeBuff:detach()
				GLog.i(Messages.get(self, "deactivate"))
			end
		elseif self._charge <= 0 then
			GLog.i(Messages.get(self, "no_charge"))
		elseif self.cursed then
			GLog.i(Messages.get(self, "cursed"))
		else
			local hourglass = self
			Artifact.showOptions(
				{
					onSelect = function(_wnd: any, index: number)
						if index == 0 then
							hourglass:startStasis()
						elseif index == 1 then
							hourglass:startFreeze()
						end
					end,
				},
				Class.make(J.ItemSprite, self),
				Messages.titleCase(self:name()),
				Messages.get(self, "prompt"),
				Messages.get(self, "stasis"),
				Messages.get(self, "freeze")
			)
		end
	end
end

-- the window's first option
function TimekeepersHourglass:startStasis()
	local Dungeon = J.Dungeon
	J.GLog.i(J.Messages.get(TimekeepersHourglass, "onstasis"))
	J.GameScene.flash(0x80FFFFFF)
	J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)

	self._activeBuff = Class.make(TimekeepersHourglass.timeStasis, self)
	J.Talent.onArtifactUsed(Dungeon.hero)
	self._activeBuff:attachTo(Dungeon.hero)
end

-- the window's second option
function TimekeepersHourglass:startFreeze()
	local Dungeon = J.Dungeon

	--This might be really good...
	for _, mob in Dungeon.level.mobs:toArray() do
		if Dungeon.level.heroFOV[mob.pos] then
			Artifact.artifactProc(mob, self:visiblyUpgraded(), 1)
		end
	end

	J.GLog.i(J.Messages.get(TimekeepersHourglass, "onfreeze"))
	J.GameScene.flash(0x80FFFFFF)
	J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)

	J.Invisibility.dispel(Dungeon.hero)
	self._activeBuff = Class.make(TimekeepersHourglass.timeFreeze, self)
	J.Talent.onArtifactUsed(Dungeon.hero)
	self._activeBuff:attachTo(Dungeon.hero)
	self._charge -= 1
	self._activeBuff:processTime(0)
end

function TimekeepersHourglass:activate(ch: any)
	Artifact.activate(self, ch)
	if self._activeBuff ~= nil then
		self._activeBuff:attachTo(ch)
	end
end

function TimekeepersHourglass:doUnequip(hero: any, collect: boolean, single: boolean?): boolean
	if Artifact.doUnequip(self, hero, collect, single) then
		if self._activeBuff ~= nil then
			self._activeBuff:detach()
			self._activeBuff = nil
		end
		return true
	else
		return false
	end
end

function TimekeepersHourglass:passiveBuff(): any
	return Class.make(TimekeepersHourglass.hourglassRecharge, self)
end

function TimekeepersHourglass:charge(target: any, amount: number)
	if self._charge < self.chargeCap and not self.cursed and target:buff(J.MagicImmune) == nil then
		self.partialCharge = f32(self.partialCharge + f32(f32(0.25) * amount))
		while self.partialCharge >= 1 do
			self.partialCharge = f32(self.partialCharge - 1)
			self._charge += 1
		end
		if self._charge >= self.chargeCap then
			self.partialCharge = 0
		end
		J.Item.updateQuickslot()
	end
end

function TimekeepersHourglass:upgrade(n: any?): any
	if n ~= nil then
		return Artifact.upgrade(self, n)
	end
	self.chargeCap += 1

	--for artifact transmutation.
	while self:level() + 1 > self.sandBags do
		self.sandBags += 1
	end

	return Artifact.upgrade(self)
end

function TimekeepersHourglass:desc(): string
	local desc = Artifact.desc(self)

	if self:isEquipped(J.Dungeon.hero) then
		if not self.cursed then
			if self:level() < self.levelCap then
				desc ..= "\n\n" .. J.Messages.get(self, "desc_hint")
			end
		else
			desc ..= "\n\n" .. J.Messages.get(self, "desc_cursed")
		end
	end
	return desc
end

local SANDBAGS = "sandbags"
local BUFF = "buff"
local PRESSES = "presses"
local TURNSTOCOST = "turnsToCost"

function TimekeepersHourglass:storeInBundle(bundle: any)
	Artifact.storeInBundle(self, bundle)
	bundle:put(SANDBAGS, self.sandBags)

	if self._activeBuff ~= nil then
		bundle:put(BUFF, self._activeBuff)
	end
end

function TimekeepersHourglass:restoreFromBundle(bundle: any)
	Artifact.restoreFromBundle(self, bundle)
	self.sandBags = bundle:getInt(SANDBAGS)

	--these buffs belong to hourglass, need to handle unbundling within the hourglass class.
	if bundle:contains(BUFF) then
		local buffBundle = bundle:getBundle(BUFF)

		if buffBundle:contains(PRESSES) then
			self._activeBuff = Class.make(TimekeepersHourglass.timeFreeze, self)
		else
			self._activeBuff = Class.make(TimekeepersHourglass.timeStasis, self)
		end

		self._activeBuff:restoreFromBundle(buffBundle)
	end
end

-- ---------- hourglassRecharge ----------

local ArtifactBuff = Artifact.ArtifactBuff
local hourglassRecharge = Class.inner(
	Class.new(
		"com.shatteredpixel.shatteredpixeldungeon.items.artifacts.TimekeepersHourglass$hourglassRecharge",
		ArtifactBuff
	)
)
TimekeepersHourglass.hourglassRecharge = hourglassRecharge

function hourglassRecharge:act(): boolean
	local a = self._artifact
	if
		a._charge < a.chargeCap
		and not a.cursed
		and self.target:buff(J.MagicImmune) == nil
		and J.Regeneration.regenOn()
	then
		--90 turns to charge at full, 60 turns to charge at 0/10
		local chargeGain = f32(1 / f32(90 - f32((a.chargeCap - a._charge) * 3)))
		chargeGain = f32(chargeGain * Artifact.rechargeSpeedMultiplier(self.target))
		a.partialCharge = f32(a.partialCharge + chargeGain)

		while a.partialCharge >= 1 do
			a.partialCharge = f32(a.partialCharge - 1)
			a._charge += 1

			if a._charge == a.chargeCap then
				a.partialCharge = 0
			end
		end
	elseif a.cursed and J.Random.Int(10) == 0 then
		self.target:spend(J.Actor.TICK)
	end

	J.Item.updateQuickslot()

	self:spend(J.Actor.TICK)

	return true
end

-- ---------- timeStasis ----------

local timeStasis = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.TimekeepersHourglass$timeStasis", ArtifactBuff)
)
TimekeepersHourglass.timeStasis = timeStasis

function timeStasis:init(artifact: any)
	ArtifactBuff.init(self, artifact)
	self.type = J.Buff.buffType.POSITIVE
	self._actPriority = J.Actor.BUFF_PRIO - 3 --acts after all other buffs, so they are prevented
end

function timeStasis:attachTo(target: any): boolean
	if ArtifactBuff.attachTo(self, target) then
		local a = self._artifact
		J.Invisibility.dispel()

		local usedCharge = math.min(a._charge, 2)
		--buffs always act last, so the stasis buff should end a turn early.
		self:spend(5 * usedCharge)

		--shouldn't punish the player for going into stasis frequently
		local hunger = J.Buff.affect(target, J.Hunger)
		if hunger ~= nil and not hunger:isStarving() then
			hunger:satisfy(5 * usedCharge)
		end

		a._charge -= usedCharge

		target.invisible += 1
		target.paralysed += 1
		target:next()

		J.Item.updateQuickslot()

		if J.Dungeon.hero ~= nil then
			J.Dungeon.observe()
		end

		return true
	else
		return false
	end
end

function timeStasis:act(): boolean
	self:detach()
	return true
end

function timeStasis:detach()
	if self.target.invisible > 0 then
		self.target.invisible -= 1
	end
	if self.target.paralysed > 0 then
		self.target.paralysed -= 1
	end
	ArtifactBuff.detach(self)
	self._artifact._activeBuff = nil
	J.Dungeon.observe()
end

function timeStasis:fx(on: boolean)
	local State = J.CharSprite.State
	if on then
		self.target.sprite:add(State.PARALYSED)
	else
		if self.target.paralysed == 0 then
			self.target.sprite:remove(State.PARALYSED)
		end
		if self.target.invisible == 0 then
			self.target.sprite:remove(State.INVISIBLE)
		end
	end
end

-- ---------- timeFreeze ----------

local timeFreeze = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.TimekeepersHourglass$timeFreeze", ArtifactBuff)
)
TimekeepersHourglass.timeFreeze = timeFreeze
timeFreeze.PRESSES = PRESSES

function timeFreeze:init(artifact: any)
	ArtifactBuff.init(self, artifact)
	self.type = J.Buff.buffType.POSITIVE

	self.turnsToCost = 2

	self.presses = Class.make(J.ArrayList)
end

function timeFreeze:processTime(time: number)
	local a = self._artifact
	self.turnsToCost = f32(self.turnsToCost - time)

	--use 1/1,000 to account for rounding errors
	while self.turnsToCost < f32(-0.001) do
		self.turnsToCost = f32(self.turnsToCost + 2)
		a._charge -= 1
	end

	J.Item.updateQuickslot()

	if a._charge < 0 or a._charge == 0 and self.turnsToCost <= 0 then
		a._charge = 0
		self:detach()
	end
end

function timeFreeze:setDelayedPress(cell: number)
	if not self.presses:contains(cell) then
		self.presses:add(cell)
	end
end

function timeFreeze:triggerPresses()
	local Actor = J.Actor
	local toTrigger = self.presses
	self.presses = Class.make(J.ArrayList)
	local a = Class.make(Actor)
	a._actPriority = Actor.VFX_PRIO
	a.act = function(this: any): boolean
		local level = J.Dungeon.level
		for _, cell in toTrigger do
			local p = level.plants:get(cell)
			if p ~= nil then
				p:trigger()
			end
			local t = level.traps:get(cell)
			if t ~= nil then
				t:trigger()
			end
		end
		Actor.remove(this)
		return true
	end
	Actor.add(a)
end

function timeFreeze:disarmPresses()
	local level = J.Dungeon.level
	for _, cell in self.presses do
		local p = level.plants:get(cell)
		if p ~= nil and not Class.isA(p, J.Rotberry) then
			level:uproot(cell)
		end
		local t = level.traps:get(cell)
		if t ~= nil and t.disarmedByActivation then
			t:disarm()
		end
	end

	self.presses = Class.make(J.ArrayList)
end

function timeFreeze:detach()
	J.Item.updateQuickslot()
	ArtifactBuff.detach(self)
	self._artifact._activeBuff = nil
	self:triggerPresses()
	self.target:next()
end

function timeFreeze:fx(on: boolean)
	if not Class.isA(self.target, J.Hero) then
		return
	end
	J.Emitter.freezeEmitters = on
	local State = J.CharSprite.State
	if on then
		for _, mob in J.Dungeon.level.mobs:toArray() do
			if mob.sprite ~= nil then
				mob.sprite:add(State.PARALYSED)
			end
		end
	else
		for _, mob in J.Dungeon.level.mobs:toArray() do
			if mob.paralysed <= 0 then
				mob.sprite:remove(State.PARALYSED)
			end
		end
	end
end

function timeFreeze:icon(): number
	return J.BuffIndicator.TIME
end

function timeFreeze:tintIcon(icon: any)
	icon:hardlight(1, f32(0.5), 0)
end

function timeFreeze:iconFadePercent(): number
	return math.max(0, f32(f32(2 - self.turnsToCost) / 2))
end

function timeFreeze:iconTextDisplay(): string
	return tostring(Jm.toInt(f32(self.turnsToCost + f32(0.001))))
end

function timeFreeze:desc(): string
	return J.Messages.get(self, "desc", J.Messages.decimalFormat("#.##", math.max(0, self.turnsToCost)))
end

function timeFreeze:storeInBundle(bundle: any)
	ArtifactBuff.storeInBundle(self, bundle)

	local values = J.JArray.new(self.presses:size(), 0)
	for i = 0, values.length - 1 do
		values[i] = self.presses:get(i)
	end
	bundle:put(PRESSES, values)

	bundle:put(TURNSTOCOST, self.turnsToCost)
end

function timeFreeze:restoreFromBundle(bundle: any)
	ArtifactBuff.restoreFromBundle(self, bundle)

	local values = bundle:getIntArray(PRESSES)
	for _, value in values do
		self.presses:add(value)
	end

	self.turnsToCost = bundle:getFloat(TURNSTOCOST)
end

-- ---------- sandBag ----------

local Item = J.Item
local sandBag = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.TimekeepersHourglass$sandBag", Item)
TimekeepersHourglass.sandBag = sandBag

function sandBag:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.SANDBAG
end

function sandBag:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end
	J.Catalog.setSeen(Class.of(self))
	J.Statistics.itemTypesDiscovered:add(Class.of(self))
	local hourglass = hero.belongings:getItem(TimekeepersHourglass)
	if hourglass ~= nil and not hourglass.cursed then
		hourglass:upgrade()
		J.Catalog.countUses(Class.of(hourglass), 2)
		J.Sample.INSTANCE:play(J.Assets.Sounds.DEWDROP)
		if hourglass:level() == hourglass.levelCap then
			J.GLog.p(J.Messages.get(self, "maxlevel"))
		else
			J.GLog.i(J.Messages.get(self, "levelup"))
		end
		J.GameScene.pickUp(self, pos)
		hero:spendAndNext(self:pickupDelay())
		return true
	else
		J.GLog.w(J.Messages.get(self, "no_hourglass"))
		return false
	end
end

function sandBag:value(): number
	return 30
end

function sandBag:isUpgradable(): boolean
	return false
end

function sandBag:isIdentified(): boolean
	return true
end

return TimekeepersHourglass
