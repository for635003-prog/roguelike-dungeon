-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/SpiritForm.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The Alchemist's Toolkit's effect switches to AlchemyScene, as the original does.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ClericSpell = J.ClericSpell
local SpiritForm = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.SpiritForm", ClericSpell)

local FlavourBuff = J.FlavourBuff
local SpiritFormBuff =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.SpiritForm$SpiritFormBuff", FlavourBuff)
SpiritForm.SpiritFormBuff = SpiritFormBuff
SpiritFormBuff.DURATION = 20

SpiritForm.INSTANCE = Class.make(SpiritForm)

function SpiritForm:icon(): number
	return J.HeroIcon.SPIRIT_FORM
end

function SpiritForm:desc(): string
	local Messages = J.Messages
	return Messages.get(self, "desc", SpiritForm.ringLevel(), SpiritForm.artifactLevel())
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(J.Dungeon.hero)))
end

function SpiritForm:chargeUse(_hero: any): number
	return 4
end

function SpiritForm:canCast(hero: any): boolean
	return ClericSpell.canCast(self, hero) and hero:hasTalent(J.Talent.SPIRIT_FORM)
end

function SpiritForm:onCast(tome: any, _hero: any)
	J.GameScene.show(Class.make(J.Trinity.WndItemtypeSelect, tome, self))
end

function SpiritForm.ringLevel(): number
	return J.Dungeon.hero:pointsInTalent(J.Talent.SPIRIT_FORM)
end

function SpiritForm.artifactLevel(): number
	return 2 + 2 * J.Dungeon.hero:pointsInTalent(J.Talent.SPIRIT_FORM)
end

-- ---------- SpiritFormBuff ----------

function SpiritFormBuff:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
	self.effect = nil
end

function SpiritFormBuff:icon(): number
	return J.BuffIndicator.TRINITY_FORM
end

function SpiritFormBuff:tintIcon(icon: any)
	icon:hardlight(0, 1, 0)
end

function SpiritFormBuff:iconFadePercent(): number
	return math.max(0, f32(f32(SpiritFormBuff.DURATION - self:visualcooldown()) / SpiritFormBuff.DURATION))
end

function SpiritFormBuff:setEffect(effect: any)
	self.effect = effect
	if Class.isA(effect, J.RingOfMight) then
		effect:level(SpiritForm.ringLevel())
		J.Dungeon.hero:updateHT(false)
	end
end

function SpiritFormBuff:detach()
	FlavourBuff.detach(self)
	if Class.isA(self.effect, J.RingOfMight) then
		J.Dungeon.hero:updateHT(false)
	end
end

function SpiritFormBuff:ring(): any
	if Class.isA(self.effect, J.Ring) then
		self.effect:level(SpiritForm.ringLevel())
		return self.effect
	end
	return nil
end

function SpiritFormBuff:artifact(): any
	if Class.isA(self.effect, J.Artifact) then
		if self.effect:visiblyUpgraded() < SpiritForm.artifactLevel() then
			self.effect:transferUpgrade(SpiritForm.artifactLevel() - self.effect:visiblyUpgraded())
		end
		return self.effect
	end
	return nil
end

function SpiritFormBuff:desc(): string
	local Messages = J.Messages
	if self:ring() ~= nil then
		return Messages.get(self, "desc", Messages.titleCase(self:ring():name()), self:dispTurns())
	elseif self:artifact() ~= nil then
		return Messages.get(self, "desc", Messages.titleCase(self:artifact():name()), self:dispTurns())
	end
	return FlavourBuff.desc(self)
end

local EFFECT = "effect"

function SpiritFormBuff:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(EFFECT, self.effect)
end

function SpiritFormBuff:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.effect = bundle:get(EFFECT)
end

function SpiritForm.applyActiveArtifactEffect(armor: any, effect: any)
	local Dungeon = J.Dungeon
	local Talent = J.Talent
	local GameScene = J.GameScene
	local QuickSlotButton = J.QuickSlotButton
	local isA = Class.isA
	if isA(effect, J.AlchemistsToolkit) then
		Talent.onArtifactUsed(Dungeon.hero)
		J.AlchemyScene.assignToolkit(effect)
		J.Game.switchScene(J.AlchemyScene)
	elseif isA(effect, J.DriedRose) then
		local PathFinder = J.PathFinder
		local Actor = J.Actor
		local Random = J.Random
		local spawnPoints = Class.make(J.ArrayList)
		for i = 0, PathFinder.NEIGHBOURS8.length - 1 do
			local p = Dungeon.hero.pos + PathFinder.NEIGHBOURS8[i]
			if Actor.findChar(p) == nil and not Dungeon.level.solid[p] then
				spawnPoints:add(p)
			end
		end
		if not spawnPoints:isEmpty() then
			local Wraith = J.Wraith
			local w = Wraith.spawnAt(Random.element(spawnPoints), Wraith)
			w.HT = 20 + 8 * SpiritForm.artifactLevel()
			w.HP = w.HT
			J.Buff.affect(w, J.Corruption)
		end
		Talent.onArtifactUsed(Dungeon.hero)
		Dungeon.hero:spendAndNext(1)
	elseif isA(effect, J.EtherealChains) then
		GameScene.selectCell(effect.caster)
		if Dungeon.quickslot:contains(armor) then
			QuickSlotButton.useTargeting(Dungeon.quickslot:getSlot(armor))
		end
	elseif isA(effect, J.HornOfPlenty) then
		effect:doEatEffect(Dungeon.hero, 1)
	elseif isA(effect, J.MasterThievesArmband) then
		GameScene.selectCell(effect.targeter)
		if Dungeon.quickslot:contains(armor) then
			QuickSlotButton.useTargeting(Dungeon.quickslot:getSlot(armor))
		end
	elseif isA(effect, J.SandalsOfNature) then
		effect.curSeedEffect = J.Random.oneOf(
			J.Blindweed.Seed,
			J.Fadeleaf.Seed,
			J.Firebloom.Seed,
			J.Icecap.Seed,
			J.Sorrowmoss.Seed,
			J.Stormvine.Seed
		)

		GameScene.selectCell(effect.cellSelector)
		if Dungeon.quickslot:contains(armor) then
			QuickSlotButton.useTargeting(Dungeon.quickslot:getSlot(armor))
		end
	elseif isA(effect, J.TalismanOfForesight) then
		GameScene.selectCell(effect.scry)
	elseif isA(effect, J.TimekeepersHourglass) then
		J.Buff.affect(Dungeon.hero, J.Swiftthistle.TimeBubble):reset(SpiritForm.artifactLevel())
		Dungeon.hero:spendAndNext(1)
	elseif isA(effect, J.UnstableSpellbook) then
		effect:doReadEffect(Dungeon.hero)
	elseif isA(effect, J.SkeletonKey) then
		GameScene.selectCell(effect.targeter)
	end
end

return SpiritForm
