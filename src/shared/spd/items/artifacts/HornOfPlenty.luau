-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/HornOfPlenty.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- hornRecharge is a non-static inner class (Artifact.ArtifactBuff). The static `itemSelector` (a
-- WndBag.ItemSelector) is made on first use by `HornOfPlenty.getItemSelector()` (Artifact.
-- newItemSelector). `level()`/`level(n)` is one method, as Item's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Artifact = J.Artifact
local HornOfPlenty = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.HornOfPlenty", Artifact)

HornOfPlenty.AC_SNACK = "SNACK"
HornOfPlenty.AC_EAT = "EAT"
HornOfPlenty.AC_STORE = "STORE"

-- the horn's picture by its charge
local function updateImage(horn: any, withFirst: boolean)
	local ISS = J.ItemSpriteSheet
	if horn._charge >= 8 then
		horn._image = ISS.ARTIFACT_HORN4
	elseif horn._charge >= 5 then
		horn._image = ISS.ARTIFACT_HORN3
	elseif horn._charge >= 2 then
		horn._image = ISS.ARTIFACT_HORN2
	elseif withFirst then
		horn._image = ISS.ARTIFACT_HORN1
	end
end

function HornOfPlenty:init()
	Artifact.init(self)
	self._image = J.ItemSpriteSheet.ARTIFACT_HORN1

	self.levelCap = 10

	self._charge = 0
	self.partialCharge = 0
	self.chargeCap = 5 + self:level() // 2

	self._defaultAction = HornOfPlenty.AC_SNACK

	self.storedFoodEnergy = 0
end

function HornOfPlenty:actions(hero: any): any
	local actions = Artifact.actions(self, hero)
	if hero:buff(J.MagicImmune) ~= nil then
		return actions
	end
	if self:isEquipped(hero) and self._charge > 0 then
		actions:add(HornOfPlenty.AC_SNACK)
		actions:add(HornOfPlenty.AC_EAT)
	end
	if self:isEquipped(hero) and self:level() < self.levelCap and not self.cursed then
		actions:add(HornOfPlenty.AC_STORE)
	end
	return actions
end

local function satietyPerChargeOf(): number
	local satietyPerCharge = Jm.toInt(f32(J.Hunger.STARVING / 5))
	if J.Dungeon.isChallenged(J.Challenges.NO_FOOD) then
		satietyPerCharge = satietyPerCharge // 3
	end
	return satietyPerCharge
end

function HornOfPlenty:execute(hero: any, action: string?)
	if action == nil then
		Artifact.execute(self, hero)
		return
	end
	Artifact.execute(self, hero, action)

	if hero:buff(J.MagicImmune) ~= nil then
		return
	end

	if action == HornOfPlenty.AC_EAT or action == HornOfPlenty.AC_SNACK then
		if not self:isEquipped(hero) then
			J.GLog.i(J.Messages.get(Artifact, "need_to_equip"))
		elseif self._charge == 0 then
			J.GLog.i(J.Messages.get(self, "no_food"))
		else
			--consume as much food as it takes to be full, to a minimum of 1
			local satietyPerCharge = satietyPerChargeOf()

			local hunger = J.Buff.affect(J.Dungeon.hero, J.Hunger)
			local chargesToUse = math.max(1, Jm.idiv(hunger:hunger(), satietyPerCharge))
			if chargesToUse > self._charge then
				chargesToUse = self._charge
			end

			--always use 1 charge if snacking
			if action == HornOfPlenty.AC_SNACK then
				chargesToUse = 1
			end

			self:doEatEffect(hero, chargesToUse)
		end
	elseif action == HornOfPlenty.AC_STORE then
		J.GameScene.selectItem(HornOfPlenty.getItemSelector())
	end
end

function HornOfPlenty:doEatEffect(hero: any, chargesToUse: number)
	local Dungeon = J.Dungeon
	local Talent = J.Talent
	local satietyPerCharge = satietyPerChargeOf()

	J.Buff.affect(hero, J.Hunger):satisfy(satietyPerCharge * chargesToUse)

	J.Statistics.foodEaten += 1

	self._charge -= chargesToUse
	Talent.onArtifactUsed(hero)

	hero.sprite:operate(hero.pos)
	hero:busy()
	local SpellSprite = J.SpellSprite
	SpellSprite.show(hero, SpellSprite.FOOD)
	J.Sample.INSTANCE:play(J.Assets.Sounds.EAT)
	J.GLog.i(J.Messages.get(self, "eat"))

	local Food = J.Food
	local h = Dungeon.hero
	if
		h:hasTalent(Talent.IRON_STOMACH)
		or h:hasTalent(Talent.ENERGIZING_MEAL)
		or h:hasTalent(Talent.MYSTICAL_MEAL)
		or h:hasTalent(Talent.INVIGORATING_MEAL)
		or h:hasTalent(Talent.FOCUSED_MEAL)
		or h:hasTalent(Talent.ENLIGHTENING_MEAL)
	then
		hero:spend(Food.TIME_TO_EAT - 2)
	else
		hero:spend(Food.TIME_TO_EAT)
	end

	Talent.onFoodEaten(hero, satietyPerCharge * chargesToUse, self)

	J.Badges.validateFoodEaten()

	updateImage(self, true)

	J.Item.updateQuickslot()
end

function HornOfPlenty:passiveBuff(): any
	return Class.make(HornOfPlenty.hornRecharge, self)
end

function HornOfPlenty:charge(target: any, amount: number)
	if self._charge < self.chargeCap and not self.cursed and target:buff(J.MagicImmune) == nil then
		self.partialCharge = f32(self.partialCharge + f32(f32(0.25) * amount))
		while self.partialCharge >= 1 do
			self.partialCharge = f32(self.partialCharge - 1)
			self._charge += 1

			if self._charge == self.chargeCap then
				J.GLog.p(J.Messages.get(HornOfPlenty, "full"))
				self.partialCharge = 0
			end

			updateImage(self, true)

			J.Item.updateQuickslot()
		end
	end
end

function HornOfPlenty:desc(): string
	local Messages = J.Messages
	local desc = Artifact.desc(self)

	if self:isEquipped(J.Dungeon.hero) then
		if not self.cursed then
			if self:level() < self.levelCap then
				desc ..= "\n\n" .. Messages.get(self, "desc_hint")
			end
		else
			desc ..= "\n\n" .. Messages.get(self, "desc_cursed")
		end
	end

	return desc
end

-- level() reads; level(value) sets and updates the charge cap
function HornOfPlenty:level(value: number?): any
	if value == nil then
		return Artifact.level(self)
	end
	Artifact.level(self, value)
	self.chargeCap = 5 + self:level() // 2
	return self
end

function HornOfPlenty:upgrade(n: any?): any
	if n ~= nil then
		return Artifact.upgrade(self, n)
	end
	Artifact.upgrade(self)
	self.chargeCap = 5 + self:level() // 2
	return self
end

function HornOfPlenty:gainFoodValue(food: any)
	if self:level() >= 10 then
		return
	end
	local Hunger = J.Hunger
	local GLog = J.GLog
	local Messages = J.Messages

	-- int += float: the sum is cast back to int
	self.storedFoodEnergy = Jm.toInt(f32(self.storedFoodEnergy + food.energy))
	--Pasties and phantom meat are worth two upgrades instead of 1.5, meat pies are worth 4 instead of 3!
	if Class.isA(food, J.Pasty) or Class.isA(food, J.PhantomMeat) then
		self.storedFoodEnergy = Jm.toInt(f32(self.storedFoodEnergy + f32(Hunger.HUNGRY / 2)))
	elseif Class.isA(food, J.MeatPie) then
		self.storedFoodEnergy = Jm.toInt(f32(self.storedFoodEnergy + Hunger.HUNGRY))
	end
	if self.storedFoodEnergy >= Hunger.HUNGRY then
		local upgrades = Jm.idiv(self.storedFoodEnergy, Jm.toInt(Hunger.HUNGRY))
		upgrades = math.min(upgrades, 10 - self:level())
		self:upgrade(upgrades)
		J.Catalog.countUse(HornOfPlenty)
		self.storedFoodEnergy = Jm.toInt(f32(self.storedFoodEnergy - f32(upgrades * Hunger.HUNGRY)))
		if self:level() == 10 then
			self.storedFoodEnergy = 0
			GLog.p(Messages.get(self, "maxlevel"))
		else
			GLog.p(Messages.get(self, "levelup"))
		end
	else
		GLog.i(Messages.get(self, "feed"))
	end
end

local STORED = "stored"

function HornOfPlenty:storeInBundle(bundle: any)
	Artifact.storeInBundle(self, bundle)
	bundle:put(STORED, self.storedFoodEnergy)
end

function HornOfPlenty:restoreFromBundle(bundle: any)
	Artifact.restoreFromBundle(self, bundle)

	self.storedFoodEnergy = bundle:getInt(STORED)

	updateImage(self, false)
end

-- ---------- hornRecharge ----------

local ArtifactBuff = Artifact.ArtifactBuff
local hornRecharge = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.HornOfPlenty$hornRecharge", ArtifactBuff)
)
HornOfPlenty.hornRecharge = hornRecharge

function hornRecharge:gainCharge(levelPortion: number)
	local horn = self._artifact
	if horn.cursed or self.target:buff(J.MagicImmune) ~= nil then
		return
	end

	if horn._charge < horn.chargeCap then
		local STARVING = J.Hunger.STARVING
		--generates 0.25x max hunger value every hero level, +0.125x max value per horn level
		--to a max of 1.5x max hunger value per hero level
		--This means that a standard ration will be recovered in ~5.333 hero levels
		local chargeGain = f32(f32(STARVING * levelPortion) * f32(f32(0.25) + f32(f32(0.125) * horn:level())))
		chargeGain = f32(chargeGain * Artifact.rechargeSpeedMultiplier(self.target))

		--each charge is equal to 1/5 the max hunger value
		chargeGain = f32(chargeGain / f32(STARVING / 5))
		horn.partialCharge = f32(horn.partialCharge + chargeGain)

		--charge is in increments of 1/5 max hunger value.
		while horn.partialCharge >= 1 do
			horn._charge += 1
			horn.partialCharge = f32(horn.partialCharge - 1)

			updateImage(horn, true)

			J.Item.updateQuickslot()

			if horn._charge == horn.chargeCap then
				J.GLog.p(J.Messages.get(HornOfPlenty, "full"))
				horn.partialCharge = 0
			end
		end
	else
		horn.partialCharge = 0
	end
end

-- ---------- itemSelector ----------

function HornOfPlenty.getItemSelector(): any
	if HornOfPlenty.itemSelector == nil then
		HornOfPlenty.itemSelector = Artifact.newItemSelector({
			textPrompt = function(_: any): string
				return J.Messages.get(HornOfPlenty, "prompt")
			end,
			preferredBag = function(_: any): any
				return J.Belongings.Backpack
			end,
			itemSelectable = function(_: any, item: any): boolean
				return Class.isA(item, J.Food)
			end,
			onSelect = function(_: any, item: any)
				local Food = J.Food
				if item ~= nil and Class.isA(item, Food) then
					local Blandfruit = J.Blandfruit
					if Class.isA(item, Blandfruit) and item.potionAttrib == nil then
						J.GLog.w(J.Messages.get(HornOfPlenty, "reject"))
					else
						local hero = J.Dungeon.hero
						hero.sprite:operate(hero.pos)
						hero:busy()
						hero:spend(Food.TIME_TO_EAT)

						J.Item.curItem:gainFoodValue(item)
						item:detach(hero.belongings.backpack)
					end
				end
			end,
		})
	end
	return HornOfPlenty.itemSelector
end

return HornOfPlenty
