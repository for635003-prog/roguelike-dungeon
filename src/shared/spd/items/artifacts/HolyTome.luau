-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/HolyTome.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- TomeRecharge is a non-static inner class (Artifact.ArtifactBuff); ActionIndicator.Action is the
-- interface's, as Momentum's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Artifact = J.Artifact
local HolyTome = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.HolyTome", Artifact)

HolyTome.AC_CAST = "CAST"

function HolyTome:init()
	Artifact.init(self)
	self._image = J.ItemSpriteSheet.ARTIFACT_TOME

	self.exp = 0
	self.levelCap = 10

	self._charge = math.min(self:level() + 3, 10)
	self.partialCharge = 0
	self.chargeCap = math.min(self:level() + 3, 10)

	self._defaultAction = HolyTome.AC_CAST

	self.unique = true
	self.bones = false

	--used to ensure tome has variable targeting logic for whatever spell is being case
	self.targetingSpell = nil

	self.quickSpell = nil
end

function HolyTome:actions(hero: any): any
	local actions = Artifact.actions(self, hero)
	if
		(self:isEquipped(hero) or hero:hasTalent(J.Talent.LIGHT_READING))
		and not self.cursed
		and hero:buff(J.MagicImmune) == nil
	then
		actions:add(HolyTome.AC_CAST)
	end
	return actions
end

function HolyTome:execute(hero: any, action: string?)
	if action == nil then
		Artifact.execute(self, hero)
		return
	end
	Artifact.execute(self, hero, action)

	if hero:buff(J.MagicImmune) ~= nil then
		return
	end

	if action == HolyTome.AC_CAST then
		if not self:isEquipped(hero) and not hero:hasTalent(J.Talent.LIGHT_READING) then
			J.GLog.i(J.Messages.get(Artifact, "need_to_equip"))
		elseif self.cursed then
			J.GLog.i(J.Messages.get(self, "cursed"))
		else
			J.GameScene.show(Class.make(J.WndClericSpells, self, hero, false))
		end
	end
end

function HolyTome:targetingPos(user: any, dst: number): number
	if self.targetingSpell == nil or self.targetingSpell:targetingFlags() == -1 then
		return Artifact.targetingPos(self, user, dst)
	else
		return Class.make(J.Ballistica, user.pos, dst, self.targetingSpell:targetingFlags()).collisionPos
	end
end

function HolyTome:doUnequip(hero: any, collect: boolean, single: boolean?): boolean
	if Artifact.doUnequip(self, hero, collect, single) then
		if collect and hero:hasTalent(J.Talent.LIGHT_READING) then
			self:activate(hero)
		end

		return true
	else
		return false
	end
end

function HolyTome:collect(container: any?): boolean
	if container == nil then
		container = J.Dungeon.hero.belongings.backpack
	end
	if Artifact.collect(self, container) then
		if
			Class.isA(container.owner, J.Hero)
			and self._passiveBuff == nil
			and container.owner:hasTalent(J.Talent.LIGHT_READING)
		then
			self:activate(container.owner)
		end
		return true
	else
		return false
	end
end

function HolyTome:onDetach()
	if self._passiveBuff ~= nil then
		self._passiveBuff:detach()
		self._passiveBuff = nil
	end
end

function HolyTome:canCast(hero: any, spell: any): boolean
	return (
		self:isEquipped(hero) or (J.Dungeon.hero:hasTalent(J.Talent.LIGHT_READING) and hero.belongings:contains(self))
	)
		and hero:buff(J.MagicImmune) == nil
		and self._charge >= spell:chargeUse(hero)
		and spell:canCast(hero)
end

function HolyTome:spendCharge(chargesSpent: number)
	self.partialCharge = f32(self.partialCharge - chargesSpent)
	while self.partialCharge < 0 do
		self._charge -= 1
		self.partialCharge = f32(self.partialCharge + 1)
	end

	--target hero level is 1 + 2*tome level
	local lvlDiffFromTarget = J.Dungeon.hero.lvl - (1 + self:level() * 2)
	--plus an extra one for each level after 6
	if self:level() >= 7 then
		lvlDiffFromTarget -= self:level() - 6
	end

	if lvlDiffFromTarget >= 0 then
		self.exp += Jm.round(f32(chargesSpent * 10) * f32(1.1) ^ lvlDiffFromTarget)
	else
		self.exp += Jm.round(f32(chargesSpent * 10) * f32(0.75) ^ -lvlDiffFromTarget)
	end

	if self.exp >= (self:level() + 1) * 50 and self:level() < self.levelCap then
		self:upgrade()
		J.Catalog.countUse(HolyTome)
		self.exp -= self:level() * 50
		J.GLog.p(J.Messages.get(self, "levelup"))
	end

	J.Item.updateQuickslot()
end

function HolyTome:directCharge(amount: number)
	if self._charge < self.chargeCap then
		self.partialCharge = f32(self.partialCharge + amount)
		while self.partialCharge >= 1 do
			self._charge += 1
			self.partialCharge = f32(self.partialCharge - 1)
		end
		if self._charge >= self.chargeCap then
			self.partialCharge = 0
			self._charge = self.chargeCap
		end
		J.Item.updateQuickslot()
	end
	J.Item.updateQuickslot()
end

function HolyTome:upgrade(n: any?): any
	if n == nil then
		self.chargeCap = math.min(self.chargeCap + 1, 10)
	end
	return Artifact.upgrade(self, n)
end

function HolyTome:passiveBuff(): any
	return Class.make(HolyTome.TomeRecharge, self)
end

function HolyTome:charge(target: any, amount: number)
	if self.cursed or target:buff(J.MagicImmune) ~= nil then
		return
	end

	if self._charge < self.chargeCap then
		if not self:isEquipped(target) then
			amount = f32(amount * f32(f32(f32(0.75) * target:pointsInTalent(J.Talent.LIGHT_READING)) / 3))
		end
		self.partialCharge = f32(self.partialCharge + f32(f32(0.25) * amount))
		while self.partialCharge >= 1 do
			self._charge += 1
			self.partialCharge = f32(self.partialCharge - 1)
		end
		if self._charge >= self.chargeCap then
			self.partialCharge = 0
			self._charge = self.chargeCap
		end
		J.Item.updateQuickslot()
	end
end

function HolyTome:setQuickSpell(spell: any)
	local ActionIndicator = J.ActionIndicator
	if self.quickSpell == spell then
		self.quickSpell = nil --re-assigning the same spell clears the quick spell
		if self._passiveBuff ~= nil then
			ActionIndicator.clearAction(self._passiveBuff)
		end
	else
		self.quickSpell = spell
		if self._passiveBuff ~= nil then
			ActionIndicator.setAction(self._passiveBuff)
		end
	end
end

local QUICK_CLS = "quick_cls"

function HolyTome:storeInBundle(bundle: any)
	Artifact.storeInBundle(self, bundle)
	if self.quickSpell ~= nil then
		bundle:put(QUICK_CLS, Class.of(self.quickSpell))
	end
end

function HolyTome:restoreFromBundle(bundle: any)
	Artifact.restoreFromBundle(self, bundle)
	if bundle:contains(QUICK_CLS) then
		local quickCls = bundle:getClass(QUICK_CLS)
		for _, spell in J.ClericSpell.getAllSpells() do
			if Class.of(spell) == quickCls then
				self.quickSpell = spell
			end
		end
	end
end

-- ---------- TomeRecharge ----------

local ArtifactBuff = Artifact.ArtifactBuff
local TomeRecharge = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.HolyTome$TomeRecharge", ArtifactBuff)
)
Class.implements(TomeRecharge, J.ActionIndicator.Action)
HolyTome.TomeRecharge = TomeRecharge

function TomeRecharge:attachTo(target: any): boolean
	if ArtifactBuff.attachTo(self, target) then
		if self._artifact.quickSpell ~= nil then
			J.ActionIndicator.setAction(self)
		end
		return true
	else
		return false
	end
end

function TomeRecharge:detach()
	ArtifactBuff.detach(self)
	J.ActionIndicator.clearAction(self)
end

function TomeRecharge:act(): boolean
	local tome = self._artifact
	local Dungeon = J.Dungeon
	if tome._charge < tome.chargeCap and not tome.cursed and self.target:buff(J.MagicImmune) == nil then
		if J.Regeneration.regenOn() then
			local missing = f32(tome.chargeCap - tome._charge)
			if tome:level() > 7 then
				missing = f32(missing + f32((5 * (tome:level() - 7)) / 3))
			end
			local turnsToCharge = f32(45 - missing)
			turnsToCharge = f32(turnsToCharge / Artifact.rechargeSpeedMultiplier(self.target))
			local chargeToGain = f32(1 / turnsToCharge)
			if not tome:isEquipped(Dungeon.hero) then
				chargeToGain =
					f32(chargeToGain * f32(f32(f32(0.75) * Dungeon.hero:pointsInTalent(J.Talent.LIGHT_READING)) / 3))
			end
			tome.partialCharge = f32(tome.partialCharge + chargeToGain)
		end

		while tome.partialCharge >= 1 do
			tome._charge += 1
			tome.partialCharge = f32(tome.partialCharge - 1)
			if tome._charge == tome.chargeCap then
				tome.partialCharge = 0
			end
		end
	else
		tome.partialCharge = 0
	end

	J.Item.updateQuickslot()

	self:spend(J.Actor.TICK)

	return true
end

function TomeRecharge:actionName(): string
	return self._artifact.quickSpell:name()
end

function TomeRecharge:actionIcon(): number
	return self._artifact.quickSpell:icon() + J.HeroIcon.SPELL_ACTION_OFFSET
end

function TomeRecharge:indicatorColor(): number
	local quickSpell = self._artifact.quickSpell
	if quickSpell == J.GuidingLight.INSTANCE and quickSpell:chargeUse(J.Dungeon.hero) == 0 then
		return 0x0063ff
	else
		return 0x002157
	end
end

function TomeRecharge:doAction()
	local tome = self._artifact
	local Dungeon = J.Dungeon
	local quickSpell = tome.quickSpell
	if tome.cursed then
		J.GLog.w(J.Messages.get(tome, "cursed"))
		return
	end

	if not tome:canCast(Dungeon.hero, quickSpell) then
		J.GLog.w(J.Messages.get(tome, "no_spell"))
		return
	end

	-- only the interface calls doAction, so QuickSlotButton and GameScene exist when it runs
	local QuickSlotButton = J.QuickSlotButton
	local GameScene = J.GameScene
	if QuickSlotButton.targetingSlot ~= -1 and Dungeon.quickslot:getItem(QuickSlotButton.targetingSlot) == tome then
		tome.targetingSpell = quickSpell
		local cell = QuickSlotButton.autoAim(QuickSlotButton.lastTarget, tome)

		if cell ~= -1 then
			GameScene.handleCell(cell)
		else
			--couldn't auto-aim, just target the position and hope for the best.
			GameScene.handleCell(QuickSlotButton.lastTarget.pos)
		end
	else
		quickSpell:onCast(tome, Dungeon.hero)

		if quickSpell:targetingFlags() ~= -1 and Dungeon.quickslot:contains(tome) then
			tome.targetingSpell = quickSpell
			QuickSlotButton.useTargeting(Dungeon.quickslot:getSlot(tome))
		end
	end
end

return HolyTome
