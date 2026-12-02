-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/LloydsBeacon.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- beaconRecharge is a non-static inner class (Artifact.ArtifactBuff). The static Glowing WHITE is
-- made on first use by the view that asks for it.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Artifact = J.Artifact
local LloydsBeacon = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.LloydsBeacon", Artifact)

LloydsBeacon.TIME_TO_USE = 1

LloydsBeacon.AC_ZAP = "ZAP"
LloydsBeacon.AC_SET = "SET"
LloydsBeacon.AC_RETURN = "RETURN"

function LloydsBeacon:init()
	Artifact.init(self)
	self.returnDepth = -1
	self.returnPos = 0

	self._image = J.ItemSpriteSheet.ARTIFACT_BEACON

	self.levelCap = 3

	self._charge = 0
	self.chargeCap = 3 + self:level()

	self._defaultAction = LloydsBeacon.AC_ZAP
	self.usesTargeting = true

	local beacon = self
	local Listener = J.CellSelector.Listener
	local zapper = Class.make(Listener)
	zapper.onSelect = function(_: any, target: number?)
		beacon:onZapperSelect(target)
	end
	zapper.prompt = function(_: any): string
		return J.Messages.get(LloydsBeacon, "prompt")
	end
	self.zapper = zapper
end

local DEPTH = "depth"
local POS = "pos"

function LloydsBeacon:storeInBundle(bundle: any)
	Artifact.storeInBundle(self, bundle)
	bundle:put(DEPTH, self.returnDepth)
	if self.returnDepth ~= -1 then
		bundle:put(POS, self.returnPos)
	end
end

function LloydsBeacon:restoreFromBundle(bundle: any)
	Artifact.restoreFromBundle(self, bundle)
	self.returnDepth = bundle:getInt(DEPTH)
	self.returnPos = bundle:getInt(POS)
end

function LloydsBeacon:actions(hero: any): any
	local actions = Artifact.actions(self, hero)
	actions:add(LloydsBeacon.AC_ZAP)
	actions:add(LloydsBeacon.AC_SET)
	if self.returnDepth ~= -1 then
		actions:add(LloydsBeacon.AC_RETURN)
	end
	return actions
end

function LloydsBeacon:execute(hero: any, action: string?)
	if action == nil then
		Artifact.execute(self, hero)
		return
	end
	Artifact.execute(self, hero, action)

	local Dungeon = J.Dungeon
	local GLog = J.GLog
	local Messages = J.Messages
	local Actor = J.Actor
	local PathFinder = J.PathFinder

	if action == LloydsBeacon.AC_SET or action == LloydsBeacon.AC_RETURN then
		if Dungeon.bossLevel() or not Dungeon.interfloorTeleportAllowed() then
			hero:spend(LloydsBeacon.TIME_TO_USE)
			GLog.w(Messages.get(self, "preventing"))
			return
		end

		for i = 0, PathFinder.NEIGHBOURS8.length - 1 do
			local ch = Actor.findChar(hero.pos + PathFinder.NEIGHBOURS8[i])
			if ch ~= nil and ch.alignment == J.Char.Alignment.ENEMY then
				GLog.w(Messages.get(self, "creatures"))
				return
			end
		end
	end

	if action == LloydsBeacon.AC_ZAP then
		J.Item.curUser = hero
		local chargesToUse = if Dungeon.depth > 20 then 2 else 1

		if not self:isEquipped(hero) then
			GLog.i(Messages.get(Artifact, "need_to_equip"))
			J.QuickSlotButton.cancel()
		elseif self._charge < chargesToUse then
			GLog.i(Messages.get(self, "no_charge"))
			J.QuickSlotButton.cancel()
		else
			J.GameScene.selectCell(self.zapper)
		end
	elseif action == LloydsBeacon.AC_SET then
		self.returnDepth = Dungeon.depth
		self.returnPos = hero.pos

		hero:spend(LloydsBeacon.TIME_TO_USE)
		hero:busy()

		hero.sprite:operate(hero.pos)
		J.Sample.INSTANCE:play(J.Assets.Sounds.BEACON)

		GLog.i(Messages.get(self, "return"))
	elseif action == LloydsBeacon.AC_RETURN then
		if self.returnDepth == Dungeon.depth then
			J.ScrollOfTeleportation.appear(hero, self.returnPos)
			for _, m in Dungeon.level.mobs do
				if m.pos == hero.pos then
					--displace mob
					for _, i in PathFinder.NEIGHBOURS8 do
						if Actor.findChar(m.pos + i) == nil and Dungeon.level.passable[m.pos + i] then
							m.pos += i
							if m.sprite ~= nil then
								m.sprite:point(m.sprite:worldToCamera(m.pos))
							end
							break
						end
					end
				end
			end
			Dungeon.level:occupyCell(hero)
			Dungeon.observe()
			J.GameScene.updateFog()
		else
			J.Level.beforeTransition()
			local InterlevelScene = J.InterlevelScene
			InterlevelScene.mode = InterlevelScene.Mode.RETURN
			InterlevelScene.returnDepth = self.returnDepth
			InterlevelScene.returnPos = self.returnPos
			J.Game.switchScene(InterlevelScene)
		end
	end
end

-- zapper.onSelect(target)
function LloydsBeacon:onZapperSelect(target: number?)
	if target == nil then
		return
	end
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local ScrollOfTeleportation = J.ScrollOfTeleportation
	local curUser = J.Item.curUser

	J.Invisibility.dispel()
	self._charge -= if Dungeon.scalingDepth() > 20 then 2 else 1
	J.Item.updateQuickslot()

	if Actor.findChar(target) == curUser then
		ScrollOfTeleportation.teleportChar(curUser)
		curUser:spendAndNext(1)
	else
		local Ballistica = J.Ballistica
		local bolt = Class.make(Ballistica, curUser.pos, target, Ballistica.MAGIC_BOLT)
		local ch = Actor.findChar(bolt.collisionPos)

		if ch == curUser then
			ScrollOfTeleportation.teleportChar(curUser)
			curUser:spendAndNext(1)
		else
			J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
			curUser.sprite:zap(bolt.collisionPos)
			curUser:busy()

			local function callback()
				if ch ~= nil then
					local count = 10
					local pos
					repeat
						pos = Dungeon.level:randomRespawnCell(ch)
						local c = count
						count -= 1
						if c <= 0 then
							break
						end
					until pos ~= -1

					if pos == -1 or Dungeon.bossLevel() then
						J.GLog.w(J.Messages.get(ScrollOfTeleportation, "no_tele"))
					elseif ch:properties():contains(J.Char.Property.IMMOVABLE) then
						J.GLog.w(J.Messages.get(LloydsBeacon, "tele_fail"))
					else
						ch.pos = pos
						if Class.isA(ch, J.Mob) and ch.state == ch.HUNTING then
							ch.state = ch.WANDERING
						end
						if ch.sprite ~= nil then
							ch.sprite:place(ch.pos)
							ch.sprite.visible = Dungeon.level.heroFOV[pos]
						end
					end
				end
				curUser:spendAndNext(1)
			end

			do
				local MagicMissile = J.MagicMissile
				MagicMissile.boltFromChar(
					curUser.sprite.parent,
					MagicMissile.BEACON,
					curUser.sprite,
					bolt.collisionPos,
					callback
				)
			end
		end
	end
end

function LloydsBeacon:passiveBuff(): any
	return Class.make(LloydsBeacon.beaconRecharge, self)
end

function LloydsBeacon:charge(_target: any, amount: number)
	if self._charge < self.chargeCap then
		self.partialCharge = f32(self.partialCharge + f32(f32(0.25) * amount))
		while self.partialCharge >= 1 do
			self.partialCharge = f32(self.partialCharge - 1)
			self._charge += 1
		end
		if self._charge >= self.chargeCap then
			self.partialCharge = 0
			self._charge = self.chargeCap
		end
		J.Item.updateQuickslot()
	end
end

function LloydsBeacon:upgrade(n: any?): any
	if n ~= nil then
		return Artifact.upgrade(self, n)
	end
	if self:level() == self.levelCap then
		return self
	end
	self.chargeCap += 1
	J.GLog.p(J.Messages.get(self, "levelup"))
	return Artifact.upgrade(self)
end

function LloydsBeacon:desc(): string
	local desc = Artifact.desc(self)
	if self.returnDepth ~= -1 then
		desc ..= "\n\n" .. J.Messages.get(self, "desc_set", self.returnDepth)
	end
	return desc
end

local WHITE = nil

function LloydsBeacon:glowing(): any
	if self.returnDepth == -1 then
		return nil
	end
	if WHITE == nil then
		WHITE = Class.make(J.ItemSprite.Glowing, 0xFFFFFF)
	end
	return WHITE
end

-- ---------- beaconRecharge ----------

local ArtifactBuff = Artifact.ArtifactBuff
local beaconRecharge = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.LloydsBeacon$beaconRecharge", ArtifactBuff)
)
LloydsBeacon.beaconRecharge = beaconRecharge

function beaconRecharge:act(): boolean
	local b = self._artifact
	if b._charge < b.chargeCap and not b.cursed and J.Regeneration.regenOn() then
		b.partialCharge = f32(b.partialCharge + f32(1 / f32(100 - f32((b.chargeCap - b._charge) * 10))))

		while b.partialCharge >= 1 do
			b.partialCharge = f32(b.partialCharge - 1)
			b._charge += 1

			if b._charge == b.chargeCap then
				b.partialCharge = 0
			end
		end
	end

	J.Item.updateQuickslot()
	self:spend(J.Actor.TICK)
	return true
end

return LloydsBeacon
