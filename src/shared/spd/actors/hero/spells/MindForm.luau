-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/MindForm.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ClericSpell = J.ClericSpell
local MindForm = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.MindForm", ClericSpell)

local Listener = J.CellSelector.Listener
local targetSelector =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.MindForm$targetSelector", Listener)
MindForm.targetSelector = targetSelector

MindForm.INSTANCE = Class.make(MindForm)

function MindForm:icon(): number
	return J.HeroIcon.MIND_FORM
end

function MindForm:desc(): string
	local Messages = J.Messages
	return Messages.get(self, "desc", MindForm.itemLevel())
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(J.Dungeon.hero)))
end

function MindForm:chargeUse(_hero: any): number
	return 3
end

function MindForm:canCast(hero: any): boolean
	return ClericSpell.canCast(self, hero) and hero:hasTalent(J.Talent.MIND_FORM)
end

function MindForm.effectLevel(): number
	return 2 + J.Dungeon.hero:pointsInTalent(J.Talent.MIND_FORM)
end

function MindForm:onCast(tome: any, _hero: any)
	J.GameScene.show(Class.make(J.Trinity.WndItemtypeSelect, tome, self))
end

function MindForm.itemLevel(): number
	return 2 + J.Dungeon.hero:pointsInTalent(J.Talent.MIND_FORM)
end

-- ---------- targetSelector ----------

function targetSelector:init()
	if Listener.init then
		Listener.init(self)
	end
	self.effect = nil
end

function targetSelector:setEffect(effect: any)
	self.effect = effect
end

-- private Wand wand()
local function wand(self: any): any
	if Class.isA(self.effect, J.Wand) then
		self.effect:level(MindForm.effectLevel())
		self.effect.curCharges = self.effect.maxCharges
		self.effect:identify(false)
		return self.effect
	end
	return nil
end

-- private MissileWeapon thrown()
local function thrown(self: any): any
	if Class.isA(self.effect, J.MissileWeapon) then
		self.effect:level(MindForm.effectLevel())
		self.effect:repair(100)
		self.effect:identify(false)
		self.effect.spawnedForEffect = true
		return self.effect
	end
	return nil
end

function targetSelector:onSelect(target: number?)
	if target == nil then
		return
	end
	local Dungeon = J.Dungeon
	if wand(self) ~= nil then
		local w = wand(self)
		if w:tryToZap(Dungeon.hero, target) then
			local Ballistica = J.Ballistica
			local Actor = J.Actor
			local shot = Class.make(Ballistica, Dungeon.hero.pos, target, w:collisionProperties(target))
			local cell = shot.collisionPos

			if target == Dungeon.hero.pos or cell == Dungeon.hero.pos then
				J.GLog.i(J.Messages.get(J.Wand, "self_target"))
				return
			end

			Dungeon.hero.sprite:zap(cell)

			--attempts to target the cell aimed at if something is there, otherwise targets the collision pos.
			if Actor.findChar(target) ~= nil then
				J.QuickSlotButton.target(Actor.findChar(target))
			else
				J.QuickSlotButton.target(Actor.findChar(cell))
			end

			w:fx(shot, function()
				w:onZap(shot)
				local WondrousResin = J.WondrousResin
				if J.Random.Float() < WondrousResin.extraCurseEffectChance() then
					WondrousResin.forcePositive = true
					J.CursedWand.cursedZap(
						w,
						Dungeon.hero,
						Class.make(Ballistica, Dungeon.hero.pos, cell, Ballistica.MAGIC_BOLT),
						function()
							WondrousResin.forcePositive = false
						end
					)
				end
				local armor = Dungeon.hero.belongings:armor()
				armor.charge = f32(armor.charge - J.Trinity.trinityChargeUsePerEffect(Class.of(w)))
				w:wandUsed()
			end)
		end
	elseif thrown(self) ~= nil then
		local t = thrown(self)
		t:cast(Dungeon.hero, target)
		local armor = Dungeon.hero.belongings:armor()
		armor.charge = f32(armor.charge - J.Trinity.trinityChargeUsePerEffect(Class.of(t)))
	end
end

function targetSelector:prompt(): string
	if wand(self) ~= nil then
		return J.Messages.get(J.Wand, "prompt")
	else
		return J.Messages.get(J.Item, "prompt")
	end
end

return MindForm
