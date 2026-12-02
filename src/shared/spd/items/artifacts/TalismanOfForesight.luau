-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/TalismanOfForesight.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Foresight is a non-static inner class (Artifact.ArtifactBuff); CharDetectTracker, CharAwareness
-- and HeapAwareness are static. Foresight's `charge(int boost)` and ArtifactBuff's `charge(Hero,
-- float)` are one function, told apart by the first argument.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Artifact = J.Artifact
local TalismanOfForesight =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.TalismanOfForesight", Artifact)

TalismanOfForesight.AC_SCRY = "SCRY"

function TalismanOfForesight:init()
	Artifact.init(self)
	self._image = J.ItemSpriteSheet.ARTIFACT_TALISMAN

	self.exp = 0
	self.levelCap = 10

	self._charge = 0
	self.partialCharge = 0
	self.chargeCap = 100

	self._defaultAction = TalismanOfForesight.AC_SCRY

	local talisman = self
	local Listener = J.CellSelector.Listener
	local scry = Class.make(Listener)
	scry.onSelect = function(_: any, target: number?)
		talisman:onScrySelect(target)
	end
	scry.prompt = function(_: any): string
		return J.Messages.get(TalismanOfForesight, "prompt")
	end
	self.scry = scry

	self.warn = false
end

function TalismanOfForesight:actions(hero: any): any
	local actions = Artifact.actions(self, hero)
	if self:isEquipped(hero) and not self.cursed and hero:buff(J.MagicImmune) == nil then
		actions:add(TalismanOfForesight.AC_SCRY)
	end
	return actions
end

function TalismanOfForesight:execute(hero: any, action: string?)
	if action == nil then
		Artifact.execute(self, hero)
		return
	end
	Artifact.execute(self, hero, action)

	if hero:buff(J.MagicImmune) ~= nil then
		return
	end

	if action == TalismanOfForesight.AC_SCRY then
		if not self:isEquipped(hero) then
			J.GLog.i(J.Messages.get(Artifact, "need_to_equip"))
		elseif self._charge < 5 then
			J.GLog.i(J.Messages.get(self, "low_charge"))
		else
			J.GameScene.selectCell(self.scry)
		end
	end
end

function TalismanOfForesight:passiveBuff(): any
	return Class.make(TalismanOfForesight.Foresight, self)
end

function TalismanOfForesight:charge(target: any, amount: number)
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
			J.GLog.p(J.Messages.get(TalismanOfForesight, "full_charge"))
		end
		J.Item.updateQuickslot()
	end
end

function TalismanOfForesight:desc(): string
	local desc = Artifact.desc(self)

	if self:isEquipped(J.Dungeon.hero) then
		if not self.cursed then
			desc ..= "\n\n" .. J.Messages.get(self, "desc_worn")
		else
			desc ..= "\n\n" .. J.Messages.get(self, "desc_cursed")
		end
	end

	return desc
end

function TalismanOfForesight:maxDist(): number
	return math.min(5 + 2 * self:level(), self._charge)
end

-- scry.onSelect(target)
function TalismanOfForesight:onScrySelect(target: number?)
	local Dungeon = J.Dungeon
	local curUser = J.Item.curUser
	if target == nil or target == curUser.pos then
		return
	end
	local level = Dungeon.level
	local Ballistica = J.Ballistica
	local Buff = J.Buff
	local Actor = J.Actor
	local GameScene = J.GameScene

	--enforces at least 2 tiles of distance
	if level:adjacent(target, curUser.pos) then
		target += (target - curUser.pos)
	end

	local dist = f32(level:trueDistance(curUser.pos, target))

	if dist > self:maxDist() then
		local trajectory = Class.make(Ballistica, curUser.pos, target, Ballistica.STOP_TARGET)
		local i = 0
		while
			i < trajectory.path:size() and level:trueDistance(curUser.pos, trajectory.path:get(i)) <= self:maxDist()
		do
			target = trajectory.path:get(i)
			i += 1
		end
		dist = f32(level:trueDistance(curUser.pos, target))
	elseif dist < 5 then
		local trajectory = Class.make(Ballistica, curUser.pos, target, Ballistica.WONT_STOP)
		local i = 0
		while i < trajectory.path:size() and level:trueDistance(curUser.pos, trajectory.path:get(i)) <= 5 do
			target = trajectory.path:get(i)
			i += 1
		end
		dist = f32(level:trueDistance(curUser.pos, target))
	end
	local t = target :: number

	--starts at 160 degrees, loses 5% per tile of distance
	-- roughly 123/96/74/57/44 degrees at 5/10/15/20/25 tiles
	local angle = Jm.round(f32(160 * f32(0.95 ^ dist)))
	local cone = Class.make(J.ConeAOE, Class.make(Ballistica, curUser.pos, t, Ballistica.STOP_TARGET), angle)

	local discoveredTiles = 0
	local discoveredTraps = 0
	local discoveredHeaps = 0
	local discoveredEnemies = 0
	local discoveredDoors = 0
	local noticed = false
	local Terrain = J.Terrain
	local lvl = self:level()
	for _, cell in cone.cells do
		GameScene.checkedCell(cell, curUser.pos)
		if level.discoverable[cell] and not (level.mapped[cell] or level.visited[cell]) then
			level.mapped[cell] = true
			discoveredTiles = f32(discoveredTiles + 1)
		end

		if level.secret[cell] then
			local oldValue = level.map[cell]
			GameScene.discoverTile(cell, oldValue)
			level:discover(cell)
			J.ScrollOfMagicMapping.discover(cell)
			noticed = true

			if oldValue == Terrain.SECRET_TRAP then
				if Class.isA(level.traps:get(cell), J.TenguDartTrap) then
					--due to there being so many, Tengu traps give less exp
					discoveredTraps = f32(discoveredTraps + f32(0.4))
				else
					discoveredTraps = f32(discoveredTraps + 1)
				end
			elseif oldValue == Terrain.SECRET_DOOR then
				discoveredDoors = f32(discoveredDoors + 1)
			end
		end

		local ch = Actor.findChar(cell)
		local Char = J.Char
		if
			ch ~= nil
			and (ch.alignment ~= Char.Alignment.NEUTRAL or Class.isA(ch, J.Mimic))
			and ch.alignment ~= curUser.alignment
		then
			Buff.append(curUser, TalismanOfForesight.CharAwareness, 5 + 2 * lvl).charID = ch:id()

			Artifact.artifactProc(ch, self:visiblyUpgraded(), Jm.toInt(dist))

			if not curUser.fieldOfView[ch.pos] and ch:buff(TalismanOfForesight.CharDetectTracker) == nil then
				discoveredEnemies = f32(discoveredEnemies + 1)
				Buff.affect(ch, TalismanOfForesight.CharDetectTracker)
			end
		end

		local h = level.heaps:get(cell)
		if h ~= nil then
			Buff.append(curUser, TalismanOfForesight.HeapAwareness, 5 + 2 * lvl).pos = h.pos

			if not h.seen then
				discoveredHeaps = f32(discoveredHeaps + 1)
			end
		end
	end

	-- int += float: each sum is cast back to int
	self.exp = Jm.toInt(f32(self.exp + math.min(discoveredTiles, f32(2 * dist)))) --capped to ensure empty scans aren't too rewarding
	self.exp = Jm.toInt(f32(self.exp + f32(5 * discoveredTraps)))
	self.exp = Jm.toInt(f32(self.exp + f32(10 * discoveredHeaps)))
	self.exp = Jm.toInt(f32(self.exp + f32(20 * discoveredEnemies)))
	self.exp = Jm.toInt(f32(self.exp + f32(100 * discoveredDoors)))
	if self.exp >= 50 + 50 * self:level() and self:level() < self.levelCap then
		self.exp -= 50 + 50 * self:level()
		self:upgrade()
		J.Catalog.countUse(TalismanOfForesight)
		J.GLog.p(J.Messages.get(TalismanOfForesight, "levelup"))
	end
	J.Item.updateQuickslot()

	self._charge = Jm.toInt(f32(self._charge - dist))
	J.Invisibility.dispel(curUser)
	J.Talent.onArtifactUsed(Dungeon.hero)
	J.Item.updateQuickslot()
	Dungeon.observe()
	Dungeon.hero:checkVisibleMobs()
	GameScene.updateFog()

	curUser.sprite:zap(t)
	curUser:spendAndNext(Actor.TICK)
	local Sample = J.Sample
	Sample.INSTANCE:play(J.Assets.Sounds.SCAN)
	if noticed then
		Sample.INSTANCE:play(J.Assets.Sounds.SECRET)
	end
end

local Buff = J.Buff
local FlavourBuff = J.FlavourBuff
local ArtifactBuff = Artifact.ArtifactBuff

local CharDetectTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.TalismanOfForesight$CharDetectTracker", Buff)
TalismanOfForesight.CharDetectTracker = CharDetectTracker

local WARN = "warn"

function TalismanOfForesight:storeInBundle(bundle: any)
	Artifact.storeInBundle(self, bundle)
	bundle:put(WARN, self.warn)
end

function TalismanOfForesight:restoreFromBundle(bundle: any)
	Artifact.restoreFromBundle(self, bundle)
	self.warn = bundle:getBoolean(WARN)
end

-- ---------- Foresight ----------

local Foresight = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.TalismanOfForesight$Foresight", ArtifactBuff)
)
TalismanOfForesight.Foresight = Foresight

function Foresight:act(): boolean
	local a = self._artifact
	self:spend(J.Actor.TICK)

	if
		a._charge < a.chargeCap
		and not a.cursed
		and self.target:buff(J.MagicImmune) == nil
		and J.Regeneration.regenOn()
	then
		--fully charges in 1500 turns at +0, scaling to 750 turns at +10.
		local chargeGain = f32(f32(0.067) + f32(a:level() * f32(0.0067)))
		chargeGain = f32(chargeGain * Artifact.rechargeSpeedMultiplier(self.target))
		a.partialCharge = f32(a.partialCharge + chargeGain)

		while a.partialCharge >= 1 do
			a.partialCharge = f32(a.partialCharge - 1)
			a._charge += 1
			if a._charge >= a.chargeCap then
				a.partialCharge = 0
				J.GLog.p(J.Messages.get(TalismanOfForesight, "full_charge"))
			end
			J.Item.updateQuickslot()
		end
	end

	return true
end

function Foresight:checkAwareness()
	local a = self._artifact
	local level = J.Dungeon.level
	local Terrain = J.Terrain
	local smthFound = false

	local distance = 3

	local cx = self.target.pos % level:width()
	local cy = self.target.pos // level:width()
	local ax = cx - distance
	if ax < 0 then
		ax = 0
	end
	local bx = cx + distance
	if bx >= level:width() then
		bx = level:width() - 1
	end
	local ay = cy - distance
	if ay < 0 then
		ay = 0
	end
	local by = cy + distance
	if by >= level:height() then
		by = level:height() - 1
	end

	for y = ay, by do
		local p = ax + y * level:width()
		for _ = ax, bx do
			if level.heroFOV[p] and level.secret[p] and level.map[p] ~= Terrain.SECRET_DOOR then
				if level.traps:get(p) ~= nil and level.traps:get(p).canBeSearched then
					smthFound = true
				end
			end
			p += 1
		end
	end

	if smthFound and not a.cursed and self.target:buff(J.MagicImmune) == nil then
		if not a.warn then
			J.GLog.w(J.Messages.get(self, "uneasy"))
			if Class.isA(self.target, J.Hero) then
				self.target:interrupt()
			end
			a.warn = true
		end
	else
		a.warn = false
	end
end

-- charge(int boost), and ArtifactBuff's charge(Hero target, float amount)
function Foresight:charge(boostOrTarget: any, amount: number?)
	if type(boostOrTarget) ~= "number" then
		ArtifactBuff.charge(self, boostOrTarget, amount :: number)
		return
	end
	local a = self._artifact
	if not a.cursed and self.target:buff(J.MagicImmune) == nil then
		a._charge = math.min((a._charge + boostOrTarget), a.chargeCap)
		J.Item.updateQuickslot()
	end
end

function Foresight:icon(): number
	local BuffIndicator = J.BuffIndicator
	if self._artifact.warn then
		return BuffIndicator.FORESIGHT
	else
		return BuffIndicator.NONE
	end
end

-- ---------- CharAwareness ----------

local CharAwareness =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.TalismanOfForesight$CharAwareness", FlavourBuff)
TalismanOfForesight.CharAwareness = CharAwareness

local CHAR_ID = "char_id"

function CharAwareness:init()
	FlavourBuff.init(self)
	self.charID = 0
end

function CharAwareness:detach()
	FlavourBuff.detach(self)
	J.Dungeon.observe()
	J.GameScene.updateFog()
end

function CharAwareness:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.charID = bundle:getInt(CHAR_ID)
end

function CharAwareness:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(CHAR_ID, self.charID)
end

-- ---------- HeapAwareness ----------

local HeapAwareness =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.TalismanOfForesight$HeapAwareness", FlavourBuff)
TalismanOfForesight.HeapAwareness = HeapAwareness

local POS = "pos"
local DEPTH = "depth"
local BRANCH = "branch"

function HeapAwareness:init()
	FlavourBuff.init(self)
	self.pos = 0
	self.depth = J.Dungeon.depth
	self.branch = J.Dungeon.branch
end

function HeapAwareness:detach()
	FlavourBuff.detach(self)
	J.Dungeon.observe()
	J.GameScene.updateFog()
end

function HeapAwareness:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.pos = bundle:getInt(POS)
	self.depth = bundle:getInt(DEPTH)
	self.branch = bundle:getInt(BRANCH)
end

function HeapAwareness:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(POS, self.pos)
	bundle:put(DEPTH, self.depth)
	bundle:put(BRANCH, self.branch)
end

return TalismanOfForesight
