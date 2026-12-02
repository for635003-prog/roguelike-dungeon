-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/VaultSentry.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. scanDirs is a JArray of JArrays (int[][]). The private static SFXLastPlayed is
-- VaultSentry.SFXLastPlayed. Checked against the compiled original by
-- tests/spec/vault_mobs.spec.luau (tools/oracle/VaultMobsOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local f32 = J.Jm.f32

local NPC = J.NPC
local VaultSentry = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.VaultSentry", NPC)

--scan sentries will collectively play a SFX at most every 80 ms
VaultSentry.SFXLastPlayed = 0

function VaultSentry:init()
	NPC.init(self)
	self.spriteClass = J.SentrySprite.VaultScan

	self._properties:add(J.Char.Property.IMMOVABLE)

	self.scanWidth = 0
	self.scanLength = 0
	self.scanDirs = nil :: any
	self.scanDirIdx = 0

	--defaults to scanning every turn
	self.curCooldown = 1
	self.afterScanCooldown = 1

	self.scansAfterCooldown = 1
	self.scansMade = 0

	--warning is unnecessary in some configurations where patterns are obvious.
	self.giveWarning = false

	--to avoid many sentries calling setSeen every turn
	self.seen = false

	self.recentZaps = Class.make(J.ArrayList)
end

-- the cells one scan direction covers (shared by the scan and its warning)
local function scanCells(self: any, scanDir: number): any
	local Ballistica = J.Ballistica
	local aim = Class.make(Ballistica, self.pos, scanDir, Ballistica.WONT_STOP)
	local scan = Class.make(
		J.ConeAOE,
		aim,
		self.scanLength,
		self.scanWidth,
		bit32.bor(Ballistica.STOP_SOLID, Ballistica.STOP_TARGET)
	)

	if scan.cells:isEmpty() and aim.path:size() >= 2 then
		scan.cells:add(aim.path:get(1))
	end
	return scan
end

function VaultSentry:act(): boolean
	local Dungeon, Actor, Random = J.Dungeon, J.Actor, J.Random
	local GameScene, Sample, Assets = J.GameScene, J.Sample, J.Assets
	if not self.seen and Dungeon.level.heroFOV[self.pos] then
		J.Bestiary.setSeen(Class.of(self))
		self.seen = true
	end

	if self.fieldOfView == nil or self.fieldOfView.length ~= Dungeon.level:length() then
		self.fieldOfView = JArray.new(Dungeon.level:length(), false)
	end
	Dungeon.level:updateFieldOfView(self, self.fieldOfView)

	self.curCooldown -= 1

	local curZaps = Class.make(J.ArrayList)

	if self.curCooldown <= 0 then
		local scanDirsThisTurn = self.scanDirs[self.scanDirIdx]

		local visible = false
		for _, scanDir in scanDirsThisTurn do
			local scan = scanCells(self, scanDir)

			for _, cell in scan.cells do
				if self.fieldOfView[cell] and Dungeon.level.heroFOV[cell] then
					visible = true
					break
				end
			end
			if visible then
				for _, cell in scan.cells do
					if self.fieldOfView[cell] then
						local ch = Actor.findChar(cell)
						if ch ~= nil and ch.alignment == J.Char.Alignment.ALLY and ch.invisible == 0 then
							if self.recentZaps:contains(ch:id()) then
								ch:damage(Random.NormalIntRange(3, 6), Class.make(J.DM100.LightningBolt))
							else
								ch:damage(Random.NormalIntRange(6, 12), Class.make(J.DM100.LightningBolt))
							end
							curZaps:add(ch:id())
							if ch.sprite.visible or self.sprite.visible then
								Sample.INSTANCE:play(Assets.Sounds.LIGHTNING)
								self.sprite.parent:add(
									Class.make(J.Lightning, self.sprite:center(), ch.sprite:destinationCenter(), nil)
								)
								if ch.sprite.visible then
									local e = GameScene.emitter()
									if e ~= nil then
										e:pos(ch.sprite:destinationCenter())
										e:burst(J.SparkParticle.FACTORY, 3)
									end
									ch.sprite:flash()
								end
							end
							if ch == Dungeon.hero then
								local Quest = J.Imp.Quest
								if Quest.hazardFreebies > 0 then
									Quest.hazardFreebies -= 1
								else
									J.Statistics.questScores[3] -= 100
								end
								if not ch:isAlive() then
									J.Badges.validateDeathFromEnemyMagic()
									Dungeon.fail(self)
									J.GLog.n(J.Messages.get(self, "ondeath"))
								end
							end
						end
						GameScene.checkedCell(cell, self.pos)
					end
				end
			end
		end

		local realTime = J.ShatteredPixelDungeon.realTime
		if visible and VaultSentry.SFXLastPlayed + 80 < realTime then
			Sample.INSTANCE:play(Assets.Sounds.ZAP, f32(0.5))
			VaultSentry.SFXLastPlayed = realTime
		end

		self.scanDirIdx += 1
		if self.scanDirIdx >= self.scanDirs.length then
			self.scanDirIdx = 0
		end

		self.scansMade += 1
		if self.scansMade < self.scansAfterCooldown then
			self.curCooldown = 1
		else
			self.scansMade = 0
			self.curCooldown = self.afterScanCooldown
		end
	end

	self.recentZaps:clear()
	self.recentZaps:addAll(curZaps)

	if self.curCooldown == 1 and self.giveWarning then
		local scanDirsNextTurn = self.scanDirs[self.scanDirIdx]
		for _, scanDir in scanDirsNextTurn do
			local scan = scanCells(self, scanDir)

			local visible = false
			for _, cell in scan.cells do
				if Dungeon.level.heroFOV[cell] and self.fieldOfView[cell] then
					visible = true
				end
			end
			if visible then
				for _, cell in scan.cells do
					if self.fieldOfView[cell] then
						--mainly to prevent the hero from auto-picking up items when targeted
						Dungeon.hero:interrupt()
						GameScene.targetedCell(cell, 0xFF0000, J.Actor.TICK)
					end
				end
			end
		end
	end

	self:throwItems()

	self:spend(J.Actor.TICK)
	return true
end

function VaultSentry:isImmune(_effect: any): boolean
	return true
end

function VaultSentry:isInvulnerable(_effect: any): boolean
	return true
end

function VaultSentry:reset(): boolean
	return true
end

function VaultSentry:interact(_c: any): boolean
	return true
end

local SCAN_WIDTH = "scan_width"
local SCAN_LENGTH = "scan_length"
local SCAN_DIR_IDX = "scan_dir_idx"
local SCAN_DIRS = "scan_dirs_"
local SCAN_DIRS_LEN = "scan_dirs_len"

local AFTER_SCAN_COOLDOWN = "after_shot_cooldown"
local CUR_COOLDOWN = "cur_cooldown"

local SCANS = "shots"
local SCANS_MADE = "shots_fired"

local WARNING = "warning"

local RECENT_ZAPS = "recent_zaps"

function VaultSentry:storeInBundle(bundle: any)
	NPC.storeInBundle(self, bundle)
	bundle:put(SCAN_WIDTH, self.scanWidth)
	bundle:put(SCAN_LENGTH, self.scanLength)
	bundle:put(SCAN_DIR_IDX, self.scanDirIdx)
	bundle:put(SCAN_DIRS_LEN, self.scanDirs.length)
	for i = 0, self.scanDirs.length - 1 do
		bundle:put(SCAN_DIRS .. i, self.scanDirs[i])
	end

	bundle:put(AFTER_SCAN_COOLDOWN, self.afterScanCooldown)
	bundle:put(CUR_COOLDOWN, self.curCooldown)
	bundle:put(SCANS, self.scansAfterCooldown)
	bundle:put(SCANS_MADE, self.scansMade)
	bundle:put(WARNING, self.giveWarning)

	local recent = JArray.new(self.recentZaps:size(), 0)
	for i = 0, recent.length - 1 do
		recent[i] = self.recentZaps:get(i)
	end
	bundle:put(RECENT_ZAPS, recent)
end

function VaultSentry:restoreFromBundle(bundle: any)
	NPC.restoreFromBundle(self, bundle)
	self.scanWidth = bundle:getFloat(SCAN_WIDTH)
	self.scanLength = bundle:getFloat(SCAN_LENGTH)
	self.scanDirIdx = bundle:getInt(SCAN_DIR_IDX)
	self.scanDirs = JArray.new(bundle:getInt(SCAN_DIRS_LEN), nil)
	for i = 0, self.scanDirs.length - 1 do
		self.scanDirs[i] = bundle:getIntArray(SCAN_DIRS .. i)
	end

	--3.3.X saves
	if bundle:contains(AFTER_SCAN_COOLDOWN) then
		self.afterScanCooldown = bundle:getInt(AFTER_SCAN_COOLDOWN)
		self.curCooldown = bundle:getInt(CUR_COOLDOWN)
		self.scansAfterCooldown = bundle:getInt(SCANS)
		self.scansMade = bundle:getInt(SCANS_MADE)
		self.giveWarning = bundle:getBoolean(WARNING)
	end
	if bundle:contains(RECENT_ZAPS) then
		self.recentZaps:clear()
		for _, i in bundle:getIntArray(RECENT_ZAPS) do
			self.recentZaps:add(i)
		end
	end
end

return VaultSentry
