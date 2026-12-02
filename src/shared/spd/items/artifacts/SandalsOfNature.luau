-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/SandalsOfNature.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Naturalism is a non-static inner class (Artifact.ArtifactBuff). The static HashMaps `seedColors`
-- and `seedChargeReqs` are keyed by Class and only looked up, never iterated: they are tables keyed
-- by the seed class, made on first use (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Artifact = J.Artifact
local SandalsOfNature = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.SandalsOfNature", Artifact)

SandalsOfNature.AC_FEED = "FEED"
SandalsOfNature.AC_ROOT = "ROOT"

local seedColors: { [any]: number }? = nil
local seedChargeReqs: { [any]: number }? = nil

local function tables(): ({ [any]: number }, { [any]: number })
	if seedColors == nil then
		local function seed(name: string): any
			return J[name].Seed
		end
		seedColors = {
			[seed("Rotberry")] = 0xCC0022,
			[seed("Firebloom")] = 0xFF7F00,
			[seed("Swiftthistle")] = 0xCCBB00,
			[seed("Sungrass")] = 0x2EE62E,
			[seed("Icecap")] = 0x66B3FF,
			[seed("Stormvine")] = 0x195D80,
			[seed("Sorrowmoss")] = 0xA15CE5,
			[seed("Mageroyal")] = 0xFF4CD2,
			[seed("Earthroot")] = 0x67583D,
			[seed("Starflower")] = 0x404040,
			[seed("Fadeleaf")] = 0x919999,
			[seed("Blindweed")] = 0XD9D9D9,
		}
		seedChargeReqs = {
			[seed("Rotberry")] = 8,
			[seed("Firebloom")] = 20,
			[seed("Swiftthistle")] = 20,
			[seed("Sungrass")] = 80,
			[seed("Icecap")] = 20,
			[seed("Stormvine")] = 20,
			[seed("Sorrowmoss")] = 20,
			[seed("Mageroyal")] = 12,
			[seed("Earthroot")] = 40,
			[seed("Starflower")] = 40,
			[seed("Fadeleaf")] = 12,
			[seed("Blindweed")] = 12,
		}
	end
	return seedColors :: any, seedChargeReqs :: any
end

-- seedChargeReqs.get(cls)
function SandalsOfNature.seedChargeReq(cls: any): number?
	local _, reqs = tables()
	return reqs[cls]
end

function SandalsOfNature:init()
	Artifact.init(self)
	self._image = J.ItemSpriteSheet.ARTIFACT_SANDALS

	self.levelCap = 3

	self._charge = 0
	self.chargeCap = 100

	self._defaultAction = SandalsOfNature.AC_ROOT

	self.seeds = Class.make(J.ArrayList)
	self.curSeedEffect = nil

	local sandals = self
	self.itemSelector = Artifact.newItemSelector({
		textPrompt = function(_: any): string
			return J.Messages.get(SandalsOfNature, "prompt")
		end,
		preferredBag = function(_: any): any
			return J.VelvetPouch
		end,
		itemSelectable = function(_: any, item: any): boolean
			return sandals:canUseSeed(item)
		end,
		onSelect = function(_: any, item: any)
			sandals:onSeedSelected(item)
		end,
	})

	local Listener = J.CellSelector.Listener
	local cellSelector = Class.make(Listener)
	cellSelector.onSelect = function(_: any, cell: number?)
		sandals:onCellSelected(cell)
	end
	cellSelector.prompt = function(_: any): string
		return J.Messages.get(SandalsOfNature, "prompt_target")
	end
	self.cellSelector = cellSelector
end

function SandalsOfNature:actions(hero: any): any
	local actions = Artifact.actions(self, hero)
	if hero:buff(J.MagicImmune) ~= nil then
		return actions
	end
	if self:isEquipped(hero) and not self.cursed then
		actions:add(SandalsOfNature.AC_FEED)
	end
	if
		self:isEquipped(hero)
		and not self.cursed
		and self.curSeedEffect ~= nil
		and self._charge >= SandalsOfNature.seedChargeReq(self.curSeedEffect)
	then
		actions:add(SandalsOfNature.AC_ROOT)
	end
	return actions
end

function SandalsOfNature:execute(hero: any, action: string?)
	if action == nil then
		Artifact.execute(self, hero)
		return
	end
	Artifact.execute(self, hero, action)

	if hero:buff(J.MagicImmune) ~= nil then
		return
	end

	if action == SandalsOfNature.AC_FEED then
		J.GameScene.selectItem(self.itemSelector)
	elseif action == SandalsOfNature.AC_ROOT and not self.cursed then
		local GLog = J.GLog
		local Messages = J.Messages
		if not self:isEquipped(hero) then
			GLog.i(Messages.get(Artifact, "need_to_equip"))
		elseif self.curSeedEffect == nil then
			GLog.i(Messages.get(self, "no_effect"))
		elseif self._charge < SandalsOfNature.seedChargeReq(self.curSeedEffect) then
			GLog.i(Messages.get(self, "low_charge"))
		else
			J.GameScene.selectCell(self.cellSelector)
		end
	end
end

function SandalsOfNature:passiveBuff(): any
	return Class.make(SandalsOfNature.Naturalism, self)
end

function SandalsOfNature:charge(target: any, amount: number)
	if self.cursed or target:buff(J.MagicImmune) ~= nil then
		return
	end
	if self._charge < self.chargeCap then
		self.partialCharge = f32(self.partialCharge + f32(2 * amount))
		while self.partialCharge >= 1 do
			self._charge += 1
			self.partialCharge = f32(self.partialCharge - 1)
		end
		if self._charge >= self.chargeCap then
			self._charge = self.chargeCap
			self.partialCharge = 0
		end
		J.Item.updateQuickslot()
	end
end

function SandalsOfNature:glowing(): any
	if self.curSeedEffect ~= nil then
		local colors = tables()
		return Class.make(J.ItemSprite.Glowing, colors[self.curSeedEffect])
	end
	return nil
end

function SandalsOfNature:name(): string
	if self:level() == 0 then
		return Artifact.name(self)
	else
		return J.Messages.get(self, "name_" .. self:level())
	end
end

function SandalsOfNature:desc(): string
	local Messages = J.Messages
	local desc = Messages.get(self, "desc_" .. (self:level() + 1))

	if self:isEquipped(J.Dungeon.hero) then
		desc ..= "\n\n"

		if not self.cursed then
			desc ..= Messages.get(self, "desc_hint")
		else
			desc ..= Messages.get(self, "desc_cursed")
		end
	end

	if self.curSeedEffect ~= nil then
		desc ..= "\n\n" .. Messages.get(
			self,
			"desc_ability",
			Messages.titleCase(Messages.get(self.curSeedEffect, "name")),
			SandalsOfNature.seedChargeReq(self.curSeedEffect)
		)
	end

	if not self.seeds:isEmpty() then
		desc ..= "\n\n" .. Messages.get(self, "desc_seeds", self.seeds:size())
	end

	return desc
end

function SandalsOfNature:upgrade(n: any?): any
	if n ~= nil then
		return Artifact.upgrade(self, n)
	end
	local ISS = J.ItemSpriteSheet
	if self:level() < 0 then
		self._image = ISS.ARTIFACT_SANDALS
	elseif self:level() == 0 then
		self._image = ISS.ARTIFACT_SHOES
	elseif self:level() == 1 then
		self._image = ISS.ARTIFACT_BOOTS
	elseif self:level() >= 2 then
		self._image = ISS.ARTIFACT_GREAVES
	end
	return Artifact.upgrade(self)
end

function SandalsOfNature:canUseSeed(item: any): boolean
	return Class.isA(item, J.Plant.Seed)
		and not self.seeds:contains(Class.of(item))
		and (self:level() < 3 or self.curSeedEffect ~= Class.of(item))
end

function SandalsOfNature:resetForTrinity(_visibleLevel: number)
	Artifact.reset(self)
	self.curSeedEffect = nil
end

local SEEDS = "seeds"
local CUR_SEED_EFFECT = "cur_seed_effect"

function SandalsOfNature:storeInBundle(bundle: any)
	Artifact.storeInBundle(self, bundle)
	bundle:put(SEEDS, self.seeds:toArray())
	bundle:put(CUR_SEED_EFFECT, self.curSeedEffect)
end

function SandalsOfNature:restoreFromBundle(bundle: any)
	Artifact.restoreFromBundle(self, bundle)
	self.seeds:clear()
	if bundle:contains(SEEDS) and bundle:getClassArray(SEEDS) ~= nil then
		for _, seed in bundle:getClassArray(SEEDS) do
			if seed ~= nil then
				self.seeds:add(seed)
			end
		end
	end
	self.curSeedEffect = bundle:getClass(CUR_SEED_EFFECT)

	local ISS = J.ItemSpriteSheet
	if self:level() == 1 then
		self._image = ISS.ARTIFACT_SHOES
	elseif self:level() == 2 then
		self._image = ISS.ARTIFACT_BOOTS
	elseif self:level() >= 3 then
		self._image = ISS.ARTIFACT_GREAVES
	end
end

-- itemSelector.onSelect(item)
function SandalsOfNature:onSeedSelected(item: any)
	if item ~= nil and Class.isA(item, J.Plant.Seed) then
		local GLog = J.GLog
		local Messages = J.Messages
		if self:level() < 3 then
			self.seeds:add(0, Class.of(item))
		end
		self.curSeedEffect = Class.of(item)

		local hero = J.Dungeon.hero
		hero.sprite:operate(hero.pos)
		J.Sample.INSTANCE:play(J.Assets.Sounds.PLANT)
		hero:busy()
		hero:spend(J.Actor.TICK)
		--needs 3/5/7 seeds to upgrade to +3/+6/+10
		if self.seeds:size() >= 3 + (self:level() * 2) then
			self.seeds:clear()
			self:upgrade()
			J.Catalog.countUses(SandalsOfNature, if self:level() == 3 then 4 else 3)
			if self:level() >= 1 and self:level() <= 3 then
				GLog.p(Messages.get(SandalsOfNature, "levelup"))
			end
		else
			GLog.i(Messages.get(SandalsOfNature, "absorb_seed"))
		end
		item:detach(hero.belongings.backpack)
	end
end

-- cellSelector.onSelect(cell)
function SandalsOfNature:onCellSelected(cell: number?)
	if cell == nil then
		return
	end
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local curUser = J.Item.curUser
	if not Dungeon.level.heroFOV[cell] or Dungeon.level:distance(curUser.pos, cell) > 3 then
		J.GLog.w(J.Messages.get(SandalsOfNature, "out_of_range"))
	else
		local Ballistica = J.Ballistica
		local aim = Class.make(Ballistica, curUser.pos, cell, Ballistica.STOP_TARGET)
		local CellEmitter = J.CellEmitter
		local LeafParticle = J.LeafParticle
		for _, c in aim:subPath(0, aim.dist) do
			CellEmitter.get(c):burst(LeafParticle.GENERAL, 6)
		end

		local colors = tables()
		local PI = math.pi
		J.Splash.at(J.DungeonTilemap.tileCenterToWorld(cell), f32(-PI / 2), f32(PI / 2), colors[self.curSeedEffect], 6)
		J.Invisibility.dispel(curUser)

		local plant = Class.make(self.curSeedEffect):couch(cell, nil)
		plant:activate(Actor.findChar(cell))
		local Sample = J.Sample
		Sample.INSTANCE:play(J.Assets.Sounds.PLANT)
		Sample.INSTANCE:playDelayed(J.Assets.Sounds.TRAMPLE, f32(0.25), 1, J.Random.Float(f32(0.96), f32(1.05)))

		local req = SandalsOfNature.seedChargeReq(self.curSeedEffect)
		if Actor.findChar(cell) ~= nil then
			Artifact.artifactProc(Actor.findChar(cell), self:visiblyUpgraded(), req)
		end

		self._charge -= req
		J.Talent.onArtifactUsed(Dungeon.hero)
		J.Item.updateQuickslot()
		curUser:spendAndNext(1)
	end
end

-- ---------- Naturalism ----------

local ArtifactBuff = Artifact.ArtifactBuff
local Naturalism = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.SandalsOfNature$Naturalism", ArtifactBuff)
)
SandalsOfNature.Naturalism = Naturalism

-- charge(): Naturalism's own, beside ArtifactBuff's charge(target, amount)
function Naturalism:charge(target: any?, amount: number?)
	if target ~= nil then
		ArtifactBuff.charge(self, target, amount :: number)
		return
	end
	local a = self._artifact
	if a.cursed or self.target:buff(J.MagicImmune) ~= nil then
		return
	end
	if a._charge < a.chargeCap then
		--0.5 charge per grass at +0, up to 1.5 at +10
		local chargeGain = f32(f32(3 + 2 * a:level()) / 6)
		chargeGain = f32(chargeGain * Artifact.rechargeSpeedMultiplier(self.target))
		a.partialCharge = f32(a.partialCharge + math.max(0, chargeGain))
		while a.partialCharge >= 1 do
			a._charge += 1
			a.partialCharge = f32(a.partialCharge - 1)
		end
		a._charge = math.min(a._charge, a.chargeCap)
		J.Item.updateQuickslot()
	end
end

return SandalsOfNature
