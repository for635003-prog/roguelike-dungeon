-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/VaultLaser.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. The private static SFXLastPlayed is VaultLaser.SFXLastPlayed. Checked against the
-- compiled original by
-- tests/spec/vault_mobs.spec.luau (tools/oracle/VaultMobsOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local NPC = J.NPC
local VaultLaser = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.VaultLaser", NPC)

--laser sentries will collectively play a SFX at most every 80 ms
VaultLaser.SFXLastPlayed = 0

function VaultLaser:init()
	NPC.init(self)
	self.spriteClass = J.SentrySprite.VaultLaser

	self._properties:add(J.Char.Property.IMMOVABLE)

	--turn into int[][] if we ever want one laser to fire multiple shots per turn
	self.laserDirs = nil :: any
	self.laserDirIdx = 0

	self.curCooldown = 0
	self.afterShotCooldown = 0

	self.shotsAfterCooldown = 1
	self.shotsFired = 0

	--warning is unnecessary in some configurations where patterns are obvious.
	self.giveWarning = true

	--to avoid many sentries calling setSeen every turn
	self.seen = false
end

-- new Eye.DeathGaze()
local function deathGaze(): any
	return Class.make(J.Eye.DeathGaze)
end

function VaultLaser:act(): boolean
	local Dungeon, Actor, Random, Ballistica = J.Dungeon, J.Actor, J.Random, J.Ballistica
	local GameScene, Sample, Assets = J.GameScene, J.Sample, J.Assets
	if not self.seen and Dungeon.level.heroFOV[self.pos] then
		J.Bestiary.setSeen(Class.of(self))
		self.seen = true
	end

	self.curCooldown -= 1
	if self.curCooldown <= 0 then
		local beam = Class.make(Ballistica, self.pos, self.laserDirs[self.laserDirIdx], Ballistica.STOP_SOLID)
		local visible = false
		local observe = false
		for _, cell in beam:subPath(1, beam.dist) do
			if Dungeon.level.heroFOV[cell] then
				visible = true
			end
			if Dungeon.level.flamable[cell] then
				Dungeon.level:destroy(cell)
				observe = true
				GameScene.updateMap(cell)
			end
			local ch = Actor.findChar(cell)
			if ch ~= nil and ch.alignment == J.Char.Alignment.ALLY then
				ch:damage(Random.NormalIntRange(10, 20), deathGaze())
				if ch.sprite.visible then
					ch.sprite:flash()
					J.CellEmitter.center(self.pos):burst(J.PurpleParticle.BURST, Random.IntRange(1, 2))
				end
				if ch == Dungeon.hero then
					Sample.INSTANCE:play(Assets.Sounds.RAY)
					VaultLaser.SFXLastPlayed = J.ShatteredPixelDungeon.realTime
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
		end
		if visible then
			self.sprite.parent:add(
				Class.make(
					J.Beam.DeathRay,
					self.sprite:center(),
					J.DungeonTilemap.raisedTileCenterToWorld(beam.collisionPos)
				)
			)
			local realTime = J.ShatteredPixelDungeon.realTime
			if VaultLaser.SFXLastPlayed + 80 < realTime then
				Sample.INSTANCE:play(Assets.Sounds.RAY, f32(0.5))
				VaultLaser.SFXLastPlayed = realTime
			end
		end

		if observe then
			Dungeon.observe()
		end

		self.laserDirIdx += 1
		if self.laserDirIdx >= self.laserDirs.length then
			self.laserDirIdx = 0
		end

		self.shotsFired += 1
		if self.shotsFired < self.shotsAfterCooldown then
			self.curCooldown = 1
		else
			self.shotsFired = 0
			self.curCooldown = self.afterShotCooldown
		end
	end

	if self.curCooldown == 1 and self.giveWarning then
		local nextBeam = Class.make(Ballistica, self.pos, self.laserDirs[self.laserDirIdx], Ballistica.STOP_SOLID)
		local visible = false
		for _, cell in nextBeam:subPath(1, nextBeam.dist) do
			if Dungeon.level.heroFOV[cell] then
				visible = true
				break
			end
		end
		if visible then
			for _, cell in nextBeam:subPath(1, nextBeam.dist) do
				GameScene.targetedCell(cell, 1)
				if Actor.findChar(cell) == Dungeon.hero then
					--mainly to prevent the hero from auto-picking up items when targeted
					Dungeon.hero:interrupt()
				end
			end
		end
	end

	self:throwItems()

	self:spend(J.Actor.TICK)
	return true
end

function VaultLaser:isImmune(_effect: any): boolean
	return true
end

function VaultLaser:isInvulnerable(_effect: any): boolean
	return true
end

function VaultLaser:reset(): boolean
	return true
end

function VaultLaser:interact(_c: any): boolean
	return true
end

local LASER_DIRS = "laser_dirs"
local LASER_DIR_IDX = "laser_dir_idx"

local AFTER_SHOT_COOLDOWN = "after_shot_cooldown"
local CUR_COOLDOWN = "cur_cooldown"

local SHOTS = "shots"
local SHOTS_FIRED = "shots_fired"

local WARNING = "warning"

function VaultLaser:storeInBundle(bundle: any)
	NPC.storeInBundle(self, bundle)
	bundle:put(LASER_DIRS, self.laserDirs)
	bundle:put(LASER_DIR_IDX, self.laserDirIdx)
	bundle:put(AFTER_SHOT_COOLDOWN, self.afterShotCooldown)
	bundle:put(CUR_COOLDOWN, self.curCooldown)
	bundle:put(SHOTS, self.shotsAfterCooldown)
	bundle:put(SHOTS_FIRED, self.shotsFired)
	bundle:put(WARNING, self.giveWarning)
end

function VaultLaser:restoreFromBundle(bundle: any)
	NPC.restoreFromBundle(self, bundle)
	self.laserDirs = bundle:getIntArray(LASER_DIRS)
	self.laserDirIdx = bundle:getInt(LASER_DIR_IDX)
	if bundle:contains(AFTER_SHOT_COOLDOWN) then
		self.afterShotCooldown = bundle:getInt(AFTER_SHOT_COOLDOWN)
		self.curCooldown = bundle:getInt(CUR_COOLDOWN)
		self.shotsAfterCooldown = bundle:getInt(SHOTS)
		self.shotsFired = bundle:getInt(SHOTS_FIRED)
		self.giveWarning = bundle:getBoolean(WARNING)
	--3.3.X saves
	else
		local Random = J.Random
		self.afterShotCooldown = Random.IntRange(3, 7)
		self.curCooldown = Random.IntRange(1, self.afterShotCooldown)
	end
end

return VaultLaser
