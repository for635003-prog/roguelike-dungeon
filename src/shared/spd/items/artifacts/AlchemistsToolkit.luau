-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/AlchemistsToolkit.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- kitEnergy is a non-static inner class (Artifact.ArtifactBuff). The ENERGIZE window is WndOptions,
-- shown once the windows are ported (Artifact.showOptions).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Artifact = J.Artifact
local AlchemistsToolkit =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.AlchemistsToolkit", Artifact)

AlchemistsToolkit.AC_BREW = "BREW"
AlchemistsToolkit.AC_ENERGIZE = "ENERGIZE"

function AlchemistsToolkit:init()
	Artifact.init(self)
	self._image = J.ItemSpriteSheet.ARTIFACT_TOOLKIT
	self._defaultAction = AlchemistsToolkit.AC_BREW

	self.levelCap = 10

	self._charge = 0
	self.partialCharge = 0

	self.warmUpDelay = 0
end

function AlchemistsToolkit:actions(hero: any): any
	local actions = Artifact.actions(self, hero)
	if self:isEquipped(hero) and not self.cursed and hero:buff(J.MagicImmune) == nil then
		actions:add(AlchemistsToolkit.AC_BREW)
		if self:level() < self.levelCap then
			actions:add(AlchemistsToolkit.AC_ENERGIZE)
		end
	end
	return actions
end

function AlchemistsToolkit:execute(hero: any, action: string?)
	if action == nil then
		Artifact.execute(self, hero)
		return
	end
	Artifact.execute(self, hero, action)

	if hero:buff(J.MagicImmune) ~= nil then
		return
	end

	local GLog = J.GLog
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	if action == AlchemistsToolkit.AC_BREW then
		if not self:isEquipped(hero) then
			GLog.i(Messages.get(self, "need_to_equip"))
		elseif self.cursed then
			GLog.w(Messages.get(self, "cursed"))
		elseif self.warmUpDelay > 0 then
			GLog.w(Messages.get(self, "not_ready"))
		else
			J.AlchemyScene.assignToolkit(self)
			J.Game.switchScene(J.AlchemyScene)
		end
	elseif action == AlchemistsToolkit.AC_ENERGIZE then
		if not self:isEquipped(hero) then
			GLog.i(Messages.get(self, "need_to_equip"))
		elseif self.cursed then
			GLog.w(Messages.get(self, "cursed"))
		elseif Dungeon.energy < 6 then
			GLog.w(Messages.get(self, "need_energy"))
		else
			local maxLevels = math.min(self.levelCap - self:level(), Dungeon.energy // 6)

			local options
			if maxLevels > 1 then
				options = {
					Messages.get(self, "energize_1"),
					Messages.get(self, "energize_all", 6 * maxLevels, maxLevels),
				}
			else
				options = { Messages.get(self, "energize_1") }
			end

			local toolkit = self
			Artifact.showOptions(
				{
					onSelect = function(wnd: any, index: number)
						J.WndOptions.onSelect(wnd, index)

						local Sample = J.Sample
						local Assets = J.Assets
						if index == 0 then
							Dungeon.energy -= 6
							Sample.INSTANCE:play(Assets.Sounds.DRINK)
							Sample.INSTANCE:playDelayed(Assets.Sounds.PUFF, f32(0.5))
							Dungeon.hero.sprite:operate(Dungeon.hero.pos)
							toolkit:upgrade()
							J.Catalog.countUse(AlchemistsToolkit)
						elseif index == 1 then
							Dungeon.energy -= 6 * maxLevels
							Sample.INSTANCE:play(Assets.Sounds.DRINK)
							Sample.INSTANCE:playDelayed(Assets.Sounds.PUFF, f32(0.5))
							Dungeon.hero.sprite:operate(Dungeon.hero.pos)
							toolkit:upgrade(maxLevels)
							J.Catalog.countUses(AlchemistsToolkit, maxLevels)
						end
					end,
					hasIcon = function(_wnd: any, _index: number): boolean
						return true
					end,
					getIcon = function(_wnd: any, _index: number): any
						return Class.make(J.ItemSprite, J.ItemSpriteSheet.ENERGY)
					end,
				},
				Class.make(J.ItemSprite, self._image),
				Messages.titleCase(self:name()),
				Messages.get(self, "energize_desc"),
				table.unpack(options)
			)
		end
	end

	J.Item.updateQuickslot()
end

function AlchemistsToolkit:status(): string?
	if self:isEquipped(J.Dungeon.hero) and self.warmUpDelay > 0 and not self.cursed then
		return J.Messages.format("%d%%", math.max(0, 100 - Jm.toInt(self.warmUpDelay)))
	else
		return Artifact.status(self)
	end
end

function AlchemistsToolkit:passiveBuff(): any
	return Class.make(AlchemistsToolkit.kitEnergy, self)
end

function AlchemistsToolkit:charge(target: any, amount: number)
	if target:buff(J.MagicImmune) ~= nil then
		return
	end
	self.partialCharge = f32(self.partialCharge + f32(f32(0.25) * amount))
	while self.partialCharge >= 1 do
		self.partialCharge = f32(self.partialCharge - 1)
		self._charge += 1
		J.Item.updateQuickslot()
	end
end

function AlchemistsToolkit:availableEnergy(): number
	return self._charge
end

function AlchemistsToolkit:consumeEnergy(amount: number): number
	local result = amount - self._charge
	self._charge = math.max(0, self._charge - amount)
	J.Talent.onArtifactUsed(J.Dungeon.hero)
	return math.max(0, result)
end

function AlchemistsToolkit:desc(): string
	local Messages = J.Messages
	local result = Messages.get(self, "desc")

	if self:isEquipped(J.Dungeon.hero) then
		if self.cursed then
			result ..= "\n\n" .. Messages.get(self, "desc_cursed")
		elseif self.warmUpDelay > 0 then
			result ..= "\n\n" .. Messages.get(self, "desc_warming")
		else
			result ..= "\n\n" .. Messages.get(self, "desc_hint")
		end
	end

	return result
end

function AlchemistsToolkit:doEquip(hero: any): boolean
	if Artifact.doEquip(self, hero) then
		self.warmUpDelay = 101
		return true
	else
		return false
	end
end

local WARM_UP = "warm_up"

function AlchemistsToolkit:storeInBundle(bundle: any)
	Artifact.storeInBundle(self, bundle)
	bundle:put(WARM_UP, self.warmUpDelay)
end

function AlchemistsToolkit:restoreFromBundle(bundle: any)
	Artifact.restoreFromBundle(self, bundle)
	self.warmUpDelay = bundle:getFloat(WARM_UP)
end

-- ---------- kitEnergy ----------

local ArtifactBuff = Artifact.ArtifactBuff
local kitEnergy = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.AlchemistsToolkit$kitEnergy", ArtifactBuff)
)
AlchemistsToolkit.kitEnergy = kitEnergy

function kitEnergy:act(): boolean
	local kit = self._artifact
	if kit.warmUpDelay > 0 then
		if kit:level() == 10 then
			kit.warmUpDelay = 0
		elseif kit.warmUpDelay == 101 then
			kit.warmUpDelay = 100
		elseif not kit.cursed and self.target:buff(J.MagicImmune) == nil then
			local turnsToWarmUp = Jm.toInt((10 - kit:level()) ^ 2)
			kit.warmUpDelay = f32(kit.warmUpDelay - f32(100 / turnsToWarmUp))
		end
		J.Item.updateQuickslot()
	end

	self:spend(J.Actor.TICK)
	return true
end

function kitEnergy:gainCharge(levelPortion: number)
	local kit = self._artifact
	if kit.cursed or self.target:buff(J.MagicImmune) ~= nil then
		return
	end

	--generates 2 energy every hero level, +1 energy per toolkit level
	--to a max of 12 energy per hero level
	--This means that energy absorbed into the kit is recovered in 5 hero levels
	local chargeGain = f32((2 + kit:level()) * levelPortion)
	chargeGain = f32(chargeGain * Artifact.rechargeSpeedMultiplier(self.target))
	kit.partialCharge = f32(kit.partialCharge + chargeGain)

	--charge is in increments of 1 energy.
	while kit.partialCharge >= 1 do
		kit._charge += 1
		kit.partialCharge = f32(kit.partialCharge - 1)

		J.Item.updateQuickslot()
	end
end

return AlchemistsToolkit
