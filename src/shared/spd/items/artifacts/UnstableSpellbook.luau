-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/UnstableSpellbook.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- bookRecharge is a non-static inner class (Artifact.ArtifactBuff); ExploitHandler is static. The
-- empowered-read window is a WndOptions made by Artifact.showOptions.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Artifact = J.Artifact
local UnstableSpellbook =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.UnstableSpellbook", Artifact)

UnstableSpellbook.AC_READ = "READ"
UnstableSpellbook.AC_ADD = "ADD"

function UnstableSpellbook:init()
	Artifact.init(self)
	self._image = J.ItemSpriteSheet.ARTIFACT_SPELLBOOK

	self.levelCap = 10

	self._charge = Jm.toInt(f32(self:level() * f32(0.6))) + 2
	self.partialCharge = 0
	self.chargeCap = Jm.toInt(f32(self:level() * f32(0.6))) + 2

	self._defaultAction = UnstableSpellbook.AC_READ

	self.scrolls = Class.make(J.ArrayList)

	local book = self
	self.itemSelector = Artifact.newItemSelector({
		textPrompt = function(_: any): string
			return J.Messages.get(UnstableSpellbook, "prompt")
		end,
		preferredBag = function(_: any): any
			return J.ScrollHolder
		end,
		itemSelectable = function(_: any, item: any): boolean
			return Class.isA(item, J.Scroll) and item:isIdentified() and book.scrolls:contains(Class.of(item))
		end,
		onSelect = function(_: any, item: any)
			book:onScrollSelected(item)
		end,
	})

	-- the constructor's body
	self:setupScrolls()
end

function UnstableSpellbook:setupScrolls()
	local Generator = J.Generator
	local Random = J.Random
	self.scrolls:clear()

	local scrollClasses = Generator.Category.SCROLL.classes
	local probs = J.JArray.clone(Generator.Category.SCROLL.defaultProbsTotal) --array of primitives, clone gives deep copy.
	local i = Random.chances(probs)

	while i ~= -1 do
		self.scrolls:add(scrollClasses[i])
		probs[i] = 0

		i = Random.chances(probs)
	end
	self.scrolls:remove(J.ScrollOfTransmutation)
end

function UnstableSpellbook:actions(hero: any): any
	local actions = Artifact.actions(self, hero)
	if self:isEquipped(hero) and self._charge > 0 and not self.cursed and hero:buff(J.MagicImmune) == nil then
		actions:add(UnstableSpellbook.AC_READ)
	end
	if
		self:isEquipped(hero)
		and self:level() < self.levelCap
		and not self.cursed
		and hero:buff(J.MagicImmune) == nil
	then
		actions:add(UnstableSpellbook.AC_ADD)
	end
	return actions
end

function UnstableSpellbook:execute(hero: any, action: string?)
	if action == nil then
		Artifact.execute(self, hero)
		return
	end
	Artifact.execute(self, hero, action)

	if hero:buff(J.MagicImmune) ~= nil then
		return
	end

	if action == UnstableSpellbook.AC_READ then
		local GLog = J.GLog
		local Messages = J.Messages
		if hero:buff(J.Blindness) ~= nil then
			GLog.w(Messages.get(self, "blinded"))
		elseif not self:isEquipped(hero) then
			GLog.i(Messages.get(Artifact, "need_to_equip"))
		elseif self._charge <= 0 then
			GLog.i(Messages.get(self, "no_charge"))
		elseif self.cursed then
			GLog.i(Messages.get(self, "cursed"))
		else
			self:doReadEffect(hero)
		end
	elseif action == UnstableSpellbook.AC_ADD then
		J.GameScene.selectItem(self.itemSelector)
	end
end

function UnstableSpellbook:doReadEffect(hero: any)
	local Generator = J.Generator
	local Random = J.Random
	local Item = J.Item
	local Dungeon = J.Dungeon
	self._charge -= 1

	local scroll
	repeat
		scroll = Generator.randomUsingDefaults(Generator.Category.SCROLL)
	until not (
			scroll == nil
			--reduce the frequency of these scrolls by half
			or ((Class.isA(scroll, J.ScrollOfIdentify) or Class.isA(scroll, J.ScrollOfRemoveCurse) or Class.isA(
				scroll,
				J.ScrollOfMagicMapping
			)) and Random.Int(2) == 0)
			--cannot roll transmutation
			or Class.isA(scroll, J.ScrollOfTransmutation)
		)

	scroll:anonymize()
	scroll.talentChance = 0 --spellbook does not trigger on-scroll talents
	Item.curItem = scroll
	Item.curUser = hero

	--if there are charges left and the scroll has been given to the book
	if self._charge > 0 and not self.scrolls:contains(Class.of(scroll)) then
		local fScroll = scroll

		local handler = J.Buff.affect(hero, UnstableSpellbook.ExploitHandler)
		handler.scroll = scroll

		local Messages = J.Messages
		local regToExo = J.ExoticScroll.regToExo
		local book = self
		Artifact.showOptions(
			{
				onSelect = function(_wnd: any, index: number)
					handler:detach()
					if index == 1 then
						local exotic = Item.newInstance(regToExo:get(Class.of(fScroll)))
						Item.curItem = exotic
						book._charge -= 1
						exotic:anonymize()
						exotic.talentChance = 0
						book:checkForArtifactProc(Item.curUser, exotic)
						exotic:doRead()
						J.Talent.onArtifactUsed(Dungeon.hero)
					else
						book:checkForArtifactProc(Item.curUser, fScroll)
						fScroll:doRead()
						J.Talent.onArtifactUsed(Dungeon.hero)
					end
					Item.updateQuickslot()
				end,
				onBackPressed = function(_wnd: any)
					--do nothing
				end,
			},
			Class.make(J.ItemSprite, self),
			Messages.get(self, "prompt"),
			Messages.get(self, "read_empowered"),
			scroll:trueName(),
			Messages.get(regToExo:get(Class.of(scroll)), "name")
		)
	else
		self:checkForArtifactProc(Item.curUser, scroll)
		scroll:doRead()
		J.Talent.onArtifactUsed(Dungeon.hero)
	end

	Item.updateQuickslot()
end

function UnstableSpellbook:checkForArtifactProc(_user: any, scroll: any)
	local Dungeon = J.Dungeon
	--if the base scroll (exotics all match) is an AOE effect, then also trigger illuminate
	if
		Class.isA(scroll, J.ScrollOfLullaby)
		or Class.isA(scroll, J.ScrollOfRetribution)
		or Class.isA(scroll, J.ScrollOfTerror)
	then
		for _, mob in Dungeon.level.mobs:toArray() do
			if Dungeon.level.heroFOV[mob.pos] then
				Artifact.artifactProc(mob, self:visiblyUpgraded(), 1)
			end
		end
		--except rage, which affects everything even if it isn't visible
	elseif Class.isA(scroll, J.ScrollOfRage) then
		for _, mob in Dungeon.level.mobs:toArray() do
			Artifact.artifactProc(mob, self:visiblyUpgraded(), 1)
		end
	end
end

-- ---------- ExploitHandler ----------

local Buff = J.Buff
--forces the reading of a regular scroll if the player tried to exploit by quitting the game when the menu was up
local ExploitHandler =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.UnstableSpellbook$ExploitHandler", Buff)
UnstableSpellbook.ExploitHandler = ExploitHandler

function ExploitHandler:init()
	Buff.init(self)
	self._actPriority = J.Actor.VFX_PRIO

	self.scroll = nil
end

function ExploitHandler:act(): boolean
	local Item = J.Item
	Item.curUser = J.Dungeon.hero
	Item.curItem = self.scroll
	local scroll = self.scroll
	scroll:anonymize()
	scroll.talentChance = 0
	J.Game.runOnRenderThread(function()
		scroll:doRead()
		Item.updateQuickslot()
	end)
	self:detach()
	return true
end

function ExploitHandler:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put("scroll", self.scroll)
end

function ExploitHandler:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.scroll = bundle:get("scroll")
end

function UnstableSpellbook:passiveBuff(): any
	return Class.make(UnstableSpellbook.bookRecharge, self)
end

function UnstableSpellbook:charge(target: any, amount: number)
	if self._charge < self.chargeCap and not self.cursed and target:buff(J.MagicImmune) == nil then
		self.partialCharge = f32(self.partialCharge + f32(f32(0.1) * amount))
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

function UnstableSpellbook:upgrade(n: any?): any
	if n ~= nil then
		return Artifact.upgrade(self, n)
	end
	self.chargeCap = Jm.toInt(f32((self:level() + 1) * f32(0.6))) + 2

	--for artifact transmutation.
	while not self.scrolls:isEmpty() and self.scrolls:size() > (self.levelCap - 1 - self:level()) do
		self.scrolls:removeAt(0)
	end

	return Artifact.upgrade(self)
end

function UnstableSpellbook:resetForTrinity(visibleLevel: number)
	Artifact.resetForTrinity(self, visibleLevel)
	self:setupScrolls()
	while not self.scrolls:isEmpty() and self.scrolls:size() > (self.levelCap - 1 - self:level()) do
		self.scrolls:removeAt(0)
	end
end

function UnstableSpellbook:desc(): string
	local Messages = J.Messages
	local desc = Artifact.desc(self)

	if self:isEquipped(J.Dungeon.hero) then
		if self.cursed then
			desc ..= "\n\n" .. Messages.get(self, "desc_cursed")
		end

		if self:level() < self.levelCap and self.scrolls:size() > 0 then
			desc ..= "\n\n" .. Messages.get(self, "desc_index")
			desc ..= "\n" .. "_" .. Messages.get(self.scrolls:get(0), "name") .. "_"
			if self.scrolls:size() > 1 then
				desc ..= "\n" .. "_" .. Messages.get(self.scrolls:get(1), "name") .. "_"
			end
		end
	end

	if self:level() > 0 then
		desc ..= "\n\n" .. Messages.get(self, "desc_empowered")
	end

	return desc
end

local SCROLLS = "scrolls"

function UnstableSpellbook:storeInBundle(bundle: any)
	Artifact.storeInBundle(self, bundle)
	bundle:put(SCROLLS, self.scrolls:toArray())
end

function UnstableSpellbook:restoreFromBundle(bundle: any)
	Artifact.restoreFromBundle(self, bundle)
	self.scrolls:clear()
	if bundle:contains(SCROLLS) and bundle:getClassArray(SCROLLS) ~= nil then
		for _, scroll in bundle:getClassArray(SCROLLS) do
			if scroll ~= nil then
				self.scrolls:add(scroll)
			end
		end
	end
end

-- ---------- bookRecharge ----------

local ArtifactBuff = Artifact.ArtifactBuff
local bookRecharge = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.UnstableSpellbook$bookRecharge", ArtifactBuff)
)
UnstableSpellbook.bookRecharge = bookRecharge

function bookRecharge:act(): boolean
	local a = self._artifact
	if
		a._charge < a.chargeCap
		and not a.cursed
		and self.target:buff(J.MagicImmune) == nil
		and J.Regeneration.regenOn()
	then
		--120 turns to charge at full, 80 turns to charge at 0/8
		local chargeGain = f32(1 / f32(120 - f32((a.chargeCap - a._charge) * 5)))
		chargeGain = f32(chargeGain * Artifact.rechargeSpeedMultiplier(self.target))
		a.partialCharge = f32(a.partialCharge + chargeGain)

		while a.partialCharge >= 1 do
			a.partialCharge = f32(a.partialCharge - 1)
			a._charge += 1

			if a._charge == a.chargeCap then
				a.partialCharge = 0
			end
		end
	end

	J.Item.updateQuickslot()

	self:spend(J.Actor.TICK)

	return true
end

-- itemSelector.onSelect(item)
function UnstableSpellbook:onScrollSelected(item: any)
	local GLog = J.GLog
	local Messages = J.Messages
	local Scroll = J.Scroll
	if item ~= nil and Class.isA(item, Scroll) and item:isIdentified() then
		local hero = J.Dungeon.hero
		local i = 0
		while i <= 1 and i < self.scrolls:size() do
			if self.scrolls:get(i) == Class.of(item) then
				hero.sprite:operate(hero.pos)
				hero:busy()
				hero:spend(2)
				J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
				hero.sprite:emitter():burst(J.ElmoParticle.FACTORY, 12)

				self.scrolls:removeAt(i)
				item:detach(hero.belongings.backpack)

				self:upgrade()
				J.Catalog.countUse(UnstableSpellbook)
				GLog.i(Messages.get(UnstableSpellbook, "infuse_scroll"))
				return
			end
			i += 1
		end
		GLog.w(Messages.get(UnstableSpellbook, "unable_scroll"))
	elseif Class.isA(item, Scroll) and not item:isIdentified() then
		GLog.w(Messages.get(UnstableSpellbook, "unknown_scroll"))
	end
end

return UnstableSpellbook
