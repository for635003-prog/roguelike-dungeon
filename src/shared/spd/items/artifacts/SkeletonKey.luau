-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/SkeletonKey.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- keyRecharge is a non-static inner class (Artifact.ArtifactBuff); KeyWall and
-- KeyReplacementTracker are static.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Artifact = J.Artifact
local SkeletonKey = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.SkeletonKey", Artifact)

SkeletonKey.AC_INSERT = "INSERT"

-- curUser.sprite.operate(target, callback)
local function operate(user: any, target: number, callback: () -> ())
	user.sprite:operate(target, callback)
end

function SkeletonKey:init()
	Artifact.init(self)
	self._image = J.ItemSpriteSheet.ARTIFACT_KEY

	self.levelCap = 10

	self._charge = 3 + self:level() // 2
	self.partialCharge = 0
	self.chargeCap = 3 + self:level() // 2

	self._defaultAction = SkeletonKey.AC_INSERT

	local key = self
	local Listener = J.CellSelector.Listener
	local targeter = Class.make(Listener)
	targeter.onSelect = function(_: any, target: number?)
		key:onTargeterSelect(target)
	end
	targeter.prompt = function(_: any): string
		return J.Messages.get(SkeletonKey, "prompt")
	end
	self.targeter = targeter
end

function SkeletonKey:actions(hero: any): any
	local actions = Artifact.actions(self, hero)
	if self:isEquipped(hero) and hero:buff(J.MagicImmune) == nil and not self.cursed then
		actions:add(SkeletonKey.AC_INSERT)
	end
	return actions
end

function SkeletonKey:execute(hero: any, action: string?)
	if action == nil then
		Artifact.execute(self, hero)
		return
	end
	Artifact.execute(self, hero, action)

	if hero:buff(J.MagicImmune) ~= nil then
		return
	end

	if action == SkeletonKey.AC_INSERT then
		J.Item.curUser = hero

		if not self:isEquipped(hero) then
			J.GLog.i(J.Messages.get(Artifact, "need_to_equip"))
		elseif self.cursed then
			J.GLog.w(J.Messages.get(self, "cursed"))
		else
			J.GameScene.selectCell(self.targeter)
		end
	end
end

--levels when used, with bonus xp for opening locks that could be opened with keys
function SkeletonKey:gainExp(xpGain: number)
	if self:level() == self.levelCap then
		return
	end

	self.exp += xpGain
	if self.exp > 4 + self:level() then
		self.exp -= 4 + self:level()
		self:upgrade()
		J.GLog.p(J.Messages.get(self, "levelup"))
		J.Catalog.countUse(SkeletonKey)
	end
end

-- targeter.onSelect(target)
function SkeletonKey:onTargeterSelect(target: number?)
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local curUser = J.Item.curUser
	if target == nil or not (level.visited[target] or level.mapped[target]) then
		return
	end
	local GLog = J.GLog
	local Messages = J.Messages
	local Terrain = J.Terrain
	local Level = J.Level
	local Buff = J.Buff
	local Actor = J.Actor
	local Char = J.Char
	local Talent = J.Talent
	local GameScene = J.GameScene
	local Sample = J.Sample
	local Sounds = J.Assets.Sounds
	local Tracker = SkeletonKey.KeyReplacementTracker
	local Heap = J.Heap

	if target == curUser.pos then
		GLog.w(Messages.get(SkeletonKey, "invalid_target"))
		return
	end

	if level:adjacent(target, curUser.pos) then
		if level.map[target] == Terrain.LOCKED_EXIT then
			GLog.w(Messages.get(SkeletonKey, "wont_open"))
			return
		end
		if level.map[target] == Terrain.LOCKED_DOOR then
			if level.locked or Dungeon.branch ~= 0 then
				GLog.w(Messages.get(SkeletonKey, "wont_open"))
				return
			end
			if self._charge < 1 then
				GLog.i(Messages.get(SkeletonKey, "iron_charges"))
				return
			end
			Sample.INSTANCE:play(Sounds.UNLOCK)
			operate(curUser, target, function()
				Buff.affect(curUser, Tracker):processIronLockOpened()
				Level.set(target, Terrain.DOOR)
				GameScene.updateMap(target)
				self._charge -= 1
				self:gainExp(2 + 1)
				Talent.onArtifactUsed(Dungeon.hero)
				curUser:spendAndNext(Actor.TICK)
				curUser.sprite:idle()
			end)
			curUser:busy()
			return
		elseif level.map[target] == Terrain.HERO_LKD_DR then
			Sample.INSTANCE:play(Sounds.UNLOCK)
			operate(curUser, target, function()
				Level.set(target, Terrain.DOOR)
				GameScene.updateMap(target)
				--no charge cost, no artifact on-use
				curUser:spendAndNext(Actor.TICK)
				curUser.sprite:idle()
			end)
			curUser:busy()
			return
		elseif level.map[target] == Terrain.CRYSTAL_DOOR then
			if self._charge < 5 then
				GLog.i(Messages.get(SkeletonKey, "crystal_charges"))
				return
			end
			Sample.INSTANCE:play(Sounds.UNLOCK)
			operate(curUser, target, function()
				Buff.affect(curUser, Tracker):processCrystalLockOpened()
				Level.set(target, Terrain.EMPTY)
				GameScene.updateMap(target)
				self._charge -= 5
				self:gainExp(2 + 5)
				Talent.onArtifactUsed(Dungeon.hero)
				Sample.INSTANCE:play(Sounds.TELEPORT)
				local Speck = J.Speck
				J.CellEmitter.get(target):start(Speck.factory(Speck.DISCOVER), f32(0.025), 20)
				curUser:spendAndNext(Actor.TICK)
				curUser.sprite:idle()

				--if there is a distant well landmark above, remove it, as we just opened the door
				J.Notes.remove(J.Notes.Landmark.DISTANT_WELL, Dungeon.depth - 1)
			end)
			curUser:busy()
			return
		elseif level.map[target] == Terrain.DOOR or level.map[target] == Terrain.OPEN_DOOR then
			if self._charge < 2 then
				GLog.i(Messages.get(SkeletonKey, "lock_charges"))
				return
			end

			--attempt to knock back char
			if Actor.findChar(target) ~= nil then
				local toMove = Actor.findChar(target)

				local pushCell = -1

				--try to push to the cell opposite the hero...
				local oppositeCell = target + (target - curUser.pos)
				if
					not level.solid[oppositeCell]
					and Actor.findChar(oppositeCell) == nil
					and (level.openSpace[oppositeCell] or not Char.hasProp(toMove, Char.Property.LARGE))
				then
					pushCell = oppositeCell
				else
					--otherwise push to the furthest open cell
					for _, i in J.PathFinder.NEIGHBOURS8 do
						if
							not level.solid[target + i]
							and Actor.findChar(target + i) == nil
							and (level.openSpace[target + i] or not Char.hasProp(toMove, Char.Property.LARGE))
							and (
								pushCell == -1
								or level:trueDistance(curUser.pos, pushCell)
									< level:trueDistance(curUser.pos, target + i)
							)
						then
							pushCell = target + i
						end
					end
				end

				if pushCell ~= -1 and not Char.hasProp(toMove, Char.Property.IMMOVABLE) then
					local Ballistica = J.Ballistica
					local push = Class.make(Ballistica, target, pushCell, Ballistica.PROJECTILE)
					J.WandOfBlastWave.throwChar(toMove, push, 1, false, false, self.targeter)
					Artifact.artifactProc(toMove, self:visiblyUpgraded(), 2)
				else
					GLog.w(Messages.get(SkeletonKey, "lock_no_space"))
					return
				end
			end

			Sample.INSTANCE:play(Sounds.UNLOCK)
			operate(curUser, target, function()
				Level.set(target, Terrain.HERO_LKD_DR)
				GameScene.updateMap(target)
				self._charge -= 2
				self:gainExp(2)
				Talent.onArtifactUsed(Dungeon.hero)
				curUser:spendAndNext(Actor.TICK)
				curUser.sprite:idle()

				--throw items inside the door in random directions
				if level.heaps:get(target) ~= nil then
					local candidates = Class.make(J.ArrayList)
					for _, n in J.PathFinder.NEIGHBOURS8 do
						if level.passable[target + n] then
							candidates:add(target + n)
						end
					end
					if not candidates:isEmpty() then
						local heap = level.heaps:get(target)
						while not heap:isEmpty() do
							level:drop(heap:pickUp(), J.Random.element(candidates)).sprite:drop(target)
						end
					end
				end
			end)
			curUser:busy()
			return
		elseif level.heaps:get(target) ~= nil and level.heaps:get(target).type == Heap.Type.LOCKED_CHEST then
			if self._charge < 2 then
				GLog.i(Messages.get(SkeletonKey, "gold_charges"))
				return
			end
			Sample.INSTANCE:play(Sounds.UNLOCK)
			operate(curUser, target, function()
				Buff.affect(curUser, Tracker):processGoldLockOpened()
				level.heaps:get(target):open(curUser)
				self._charge -= 2
				self:gainExp(2 + 2)
				Talent.onArtifactUsed(Dungeon.hero)
				curUser:spendAndNext(Actor.TICK)
				curUser.sprite:idle()
			end)
			curUser:busy()
			return
		elseif level.heaps:get(target) ~= nil and level.heaps:get(target).type == Heap.Type.CRYSTAL_CHEST then
			if self._charge < 5 then
				GLog.i(Messages.get(SkeletonKey, "crystal_charges"))
				return
			end
			Sample.INSTANCE:play(Sounds.UNLOCK)
			operate(curUser, target, function()
				Buff.affect(curUser, Tracker):processCrystalLockOpened()
				level.heaps:get(target):open(curUser)
				self._charge -= 5
				self:gainExp(2 + 5)
				Talent.onArtifactUsed(Dungeon.hero)
				curUser:spendAndNext(Actor.TICK)
				curUser.sprite:idle()
			end)
			curUser:busy()
			return
		end
	end

	if self._charge < 2 then
		GLog.i(Messages.get(SkeletonKey, "wall_charges"))
		return
	end

	local CIRCLE8 = J.PathFinder.CIRCLE8
	local closest = curUser.pos
	local closestIdx = -1

	for i = 0, CIRCLE8.length - 1 do
		local ofs = CIRCLE8[i]
		if level:trueDistance(target, curUser.pos + ofs) < level:trueDistance(target, closest) then
			closest = curUser.pos + ofs
			closestIdx = i
		end
	end

	local knockBackDir = CIRCLE8[closestIdx]

	if level.solid[closest] then
		GLog.w(Messages.get(SkeletonKey, "invalid_target"))
		return
	end

	local finalClosestIdx = closestIdx
	Sample.INSTANCE:play(Sounds.UNLOCK)
	operate(curUser, target, function()
		self:placeWall(curUser.pos + CIRCLE8[finalClosestIdx], knockBackDir)
		self:placeWall(curUser.pos + CIRCLE8[(finalClosestIdx + 7) % 8], knockBackDir)
		self:placeWall(curUser.pos + CIRCLE8[(finalClosestIdx + 1) % 8], knockBackDir)

		--if we're in a diagonal direction
		if finalClosestIdx % 2 == 0 then
			self:placeWall(curUser.pos + 2 * CIRCLE8[(finalClosestIdx + 7) % 8], knockBackDir)
			self:placeWall(curUser.pos + 2 * CIRCLE8[(finalClosestIdx + 1) % 8], knockBackDir)
		end

		self._charge -= 2
		self:gainExp(2)

		Dungeon.observe()
		GameScene.updateFog()
		Sample.INSTANCE:play(Sounds.TELEPORT)

		Talent.onArtifactUsed(Dungeon.hero)
		curUser:spendAndNext(Actor.TICK)
		curUser.sprite:idle()
	end)
	curUser:busy()
end

function SkeletonKey:passiveBuff(): any
	return Class.make(SkeletonKey.keyRecharge, self)
end

function SkeletonKey:charge(target: any, amount: number)
	if self._charge < self.chargeCap and not self.cursed and target:buff(J.MagicImmune) == nil then
		self.partialCharge = f32(self.partialCharge + f32(f32(0.133) * amount))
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

function SkeletonKey:desc(): string
	local desc = Artifact.desc(self)

	if self:isEquipped(J.Dungeon.hero) then
		if self.cursed then
			desc ..= "\n\n" .. J.Messages.get(self, "desc_cursed")
		else
			desc ..= "\n\n" .. J.Messages.get(self, "desc_worn")
		end
	end

	return desc
end

-- ---------- keyRecharge ----------

local ArtifactBuff = Artifact.ArtifactBuff
local keyRecharge = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.SkeletonKey$keyRecharge", ArtifactBuff)
)
SkeletonKey.keyRecharge = keyRecharge

function keyRecharge:act(): boolean
	local a = self._artifact
	if
		a._charge < a.chargeCap
		and not a.cursed
		and self.target:buff(J.MagicImmune) == nil
		and J.Regeneration.regenOn()
	then
		--120 turns to charge at full, 60 turns to charge at 0/8
		local chargeGain = f32(1 / f32(120 - f32((a.chargeCap - a._charge) * f32(7.5))))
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

function SkeletonKey:upgrade(n: any?): any
	if n ~= nil then
		return Artifact.upgrade(self, n)
	end
	self.chargeCap = 3 + (self:level() + 1) // 2
	return Artifact.upgrade(self)
end

function SkeletonKey:placeWall(pos: number, knockbackDIR: number)
	local Dungeon = J.Dungeon
	local KeyWall = SkeletonKey.KeyWall
	local wall = Dungeon.level.blobs:get(KeyWall)
	if not Dungeon.level.solid[pos] or (wall ~= nil and wall.cur[pos] > 0) then
		J.GameScene.add(J.Blob.seed(pos, 10, KeyWall))

		local ch = J.Actor.findChar(pos)
		if ch ~= nil and ch.alignment == J.Char.Alignment.ENEMY then
			local Ballistica = J.Ballistica
			J.WandOfBlastWave.throwChar(
				ch,
				Class.make(Ballistica, pos, pos + knockbackDIR, Ballistica.PROJECTILE),
				1,
				false,
				false,
				self
			)
			Artifact.artifactProc(ch, self:visiblyUpgraded(), 2)
		end
	end
end

-- ---------- KeyWall ----------

local Blob = J.Blob
local KeyWall = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.SkeletonKey$KeyWall", Blob)
SkeletonKey.KeyWall = KeyWall

function KeyWall:init()
	Blob.init(self)
	self.alwaysVisible = true
end

function KeyWall:evolve()
	local cell
	local cellEnded = false

	local l = J.Dungeon.level
	local width = l:width()
	local area = self.area
	local cur, off = self.cur, self.off
	local i = area.left
	while i < area.right do
		local j = area.top
		while j < area.bottom do
			cell = i + j * width
			off[cell] = if cur[cell] > 0 then cur[cell] - 1 else 0

			if cur[cell] > 0 and off[cell] == 0 then
				cellEnded = true
			end

			--caps at 10 turns
			off[cell] = math.min(off[cell], 9)

			self.volume += off[cell]

			if off[cell] == 0 and cur[cell] > 0 then
				self.cellsToFlagUpdate:add(cell)
			end
			j += 1
		end
		i += 1
	end

	if cellEnded then
		J.Dungeon.observe()
	end
end

function KeyWall:seed_(level: any, cell: number, amount: number)
	Blob.seed_(self, level, cell, amount)
	level:updateCellFlags(cell)
end

function KeyWall:clear(cell: number)
	Blob.clear(self, cell)
	if self.cur == nil then
		return
	end
	J.Dungeon.level:updateCellFlags(cell)
end

function KeyWall:fullyClear()
	Blob.fullyClear(self)
	J.Dungeon.level:buildFlagMaps()
end

function KeyWall:onBuildFlagMaps(l: any)
	if self.volume > 0 then
		for i = 0, l:length() - 1 do
			self:onUpdateCellFlags(l, i)
		end
	end
end

function KeyWall:onUpdateCellFlags(l: any, cell: number)
	if self.volume > 0 and self.cur[cell] > 0 then
		l.losBlocking[cell] = true
		l.solid[cell] = true
		l.passable[cell] = false
		l.avoid[cell] = false
		--openSpace will be updated as part of updating flags in Level
	end
end

function KeyWall:use(emitter: any)
	Blob.use(self, emitter)
	emitter:pour(J.SpectralWallParticle.FACTORY, f32(0.05))
end

function KeyWall:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

-- ---------- KeyReplacementTracker ----------

local Buff = J.Buff
local KeyReplacementTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.SkeletonKey$KeyReplacementTracker", Buff)
SkeletonKey.KeyReplacementTracker = KeyReplacementTracker

function KeyReplacementTracker:init()
	Buff.init(self)
	local JArray = J.JArray
	self.revivePersists = true
	self.ironKeysNeeded = JArray.new(26, -1)
	self.goldenKeysNeeded = JArray.new(26, -1)
	self.crystalKeysNeeded = JArray.new(26, -1)
end

function KeyReplacementTracker:setupKeysForDepth()
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local Type = J.Heap.Type
	local d = Dungeon.depth
	self.ironKeysNeeded[d] = 0
	self.goldenKeysNeeded[d] = 0
	self.crystalKeysNeeded[d] = 0

	for _, h in Dungeon.level.heaps:valueList() do
		if h.type == Type.LOCKED_CHEST then
			self.goldenKeysNeeded[d] += 1
		elseif h.type == Type.CRYSTAL_CHEST then
			self.crystalKeysNeeded[d] += 1
		end
	end

	for i = 0, Dungeon.level:length() - 1 do
		if Dungeon.level.map[i] == Terrain.LOCKED_DOOR then
			self.ironKeysNeeded[d] += 1
		elseif Dungeon.level.map[i] == Terrain.CRYSTAL_DOOR then
			self.crystalKeysNeeded[d] += 1
		end
	end
end

--used if a level was reset, e.g. via unblessed ankh vs. boss
function KeyReplacementTracker:clearDepth()
	local d = J.Dungeon.depth
	self.ironKeysNeeded[d] = -1
	self.goldenKeysNeeded[d] = -1
	self.crystalKeysNeeded[d] = -1
end

function KeyReplacementTracker:processIronLockOpened()
	local d = J.Dungeon.depth
	if self.ironKeysNeeded[d] == -1 then
		self:setupKeysForDepth()
	end
	self.ironKeysNeeded[d] -= 1
	self:processExcessKeys()
end

function KeyReplacementTracker:processGoldLockOpened()
	local d = J.Dungeon.depth
	if self.goldenKeysNeeded[d] == -1 then
		self:setupKeysForDepth()
	end
	self.goldenKeysNeeded[d] -= 1
	self:processExcessKeys()
end

function KeyReplacementTracker:processCrystalLockOpened()
	local d = J.Dungeon.depth
	if self.crystalKeysNeeded[d] == -1 then
		self:setupKeysForDepth()
	end
	self.crystalKeysNeeded[d] -= 1
	self:processExcessKeys()
end

function KeyReplacementTracker:processExcessKeys()
	local Notes = J.Notes
	local d = J.Dungeon.depth
	local removed = false
	local function trim(keysNeeded: number, keyClass: any)
		if keysNeeded >= 0 then
			while Notes.keyCount(Class.make(keyClass, d)) > keysNeeded do
				Notes.remove(Class.make(keyClass, d))
				removed = true
			end
		end
	end
	trim(self.ironKeysNeeded[d], J.IronKey)
	trim(self.goldenKeysNeeded[d], J.GoldenKey)
	trim(self.crystalKeysNeeded[d], J.CrystalKey)
	if removed then
		J.GameScene.updateKeyDisplay()
		J.GLog.i(J.Messages.get(SkeletonKey, "discard"))
	end
end

KeyReplacementTracker.IRON_NEEDED = "iron_needed"
KeyReplacementTracker.GOLDEN_NEEDED = "golden_needed"
KeyReplacementTracker.CRYSTAL_NEEDED = "crystal_needed"

function KeyReplacementTracker:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(KeyReplacementTracker.IRON_NEEDED, self.ironKeysNeeded)
	bundle:put(KeyReplacementTracker.GOLDEN_NEEDED, self.goldenKeysNeeded)
	bundle:put(KeyReplacementTracker.CRYSTAL_NEEDED, self.crystalKeysNeeded)
end

function KeyReplacementTracker:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.ironKeysNeeded = bundle:getIntArray(KeyReplacementTracker.IRON_NEEDED)
	self.goldenKeysNeeded = bundle:getIntArray(KeyReplacementTracker.GOLDEN_NEEDED)
	self.crystalKeysNeeded = bundle:getIntArray(KeyReplacementTracker.CRYSTAL_NEEDED)
end

return SkeletonKey
