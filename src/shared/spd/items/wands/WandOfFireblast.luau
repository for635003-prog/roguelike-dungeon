-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/WandOfFireblast.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- GameScene.add(Blob) adds the fire as an actor (and its sprite when a scene is up): without
-- GameScene, Actor.add.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local DamageWand = J.DamageWand
local WandOfFireblast = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfFireblast", DamageWand)

local function addBlob(gas: any)
	J.GameScene.add(gas)
end

function WandOfFireblast:init()
	DamageWand.init(self)
	self._image = J.ItemSpriteSheet.WAND_FIREBOLT

	--only used for targeting, actual projectile logic is Ballistica.STOP_SOLID | Ballistica.IGNORE_SOFT_SOLID
	self._collisionProperties = J.Ballistica.WONT_STOP

	self.cone = nil
end

--1/2/3 base damage with 1/2/3 scaling based on charges used
function WandOfFireblast:minAt(lvl: number): number
	return (1 + lvl) * self:chargesPerCast()
end

--2/8/18 base damage with 2/4/6 scaling based on charges used
function WandOfFireblast:maxAt(lvl: number): number
	local c = self:chargesPerCast()
	if c == 2 then
		return 2 * (4 + 2 * lvl)
	elseif c == 3 then
		return 3 * (6 + 2 * lvl)
	else
		return 2 + 2 * lvl
	end
end

function WandOfFireblast:onZap(bolt: any)
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local Actor = J.Actor
	local Blob = J.Blob
	local Fire = J.Fire
	local Terrain = J.Terrain
	local GameScene = J.GameScene

	local affectedChars = Class.make(J.ArrayList)
	local adjacentCells = Class.make(J.ArrayList)
	for _, cell in self.cone.cells do
		--ignore caster cell
		if cell == bolt.sourcePos then
			continue
		end

		--knock doors open
		if level.map[cell] == Terrain.DOOR then
			J.Level.set(cell, Terrain.OPEN_DOOR)
			GameScene.updateMap(cell)
		end

		--only ignite cells directly near caster if they are flammable or solid
		if level:adjacent(bolt.sourcePos, cell) and not (level.flamable[cell] or level.solid[cell]) then
			adjacentCells:add(cell)
			--do burn any heaps located here though
			if level.heaps:get(cell) ~= nil then
				level.heaps:get(cell):burn()
			end
		else
			addBlob(Blob.seed(cell, 1 + self:chargesPerCast(), Fire))
		end

		local ch = Actor.findChar(cell)
		if ch ~= nil then
			affectedChars:add(ch)
		end
	end

	--if wand was shot right at a wall
	if self.cone.cells:isEmpty() then
		adjacentCells:add(bolt.sourcePos)
	end

	--ignite cells that share a side with an adjacent cell, are flammable, and are closer to the collision pos
	--This prevents short-range casts not igniting barricades or bookshelves
	for _, cell in adjacentCells do
		for _, i in J.PathFinder.NEIGHBOURS8 do
			if
				level:trueDistance(cell + i, bolt.collisionPos) < level:trueDistance(cell, bolt.collisionPos)
				and level.flamable[cell + i]
				and Blob.volumeAt(cell + i, Fire) == 0
			then
				addBlob(Blob.seed(cell + i, 1 + self:chargesPerCast(), Fire))
			end
		end
	end

	local Buff = J.Buff
	for _, ch in affectedChars do
		self:wandProc(ch, self:chargesPerCast())
		ch:damage(self:damageRoll(), self)
		if ch:isActive() then
			Buff.affect(ch, J.Burning):reignite(ch)
			local c = self:chargesPerCast()
			if c == 2 then
				Buff.affect(ch, J.Cripple, 4)
			elseif c == 3 then
				Buff.affect(ch, J.Paralysis, 4)
			end
		end
	end
end

function WandOfFireblast:onHit(_staff: any, attacker: any, defender: any, _damage: number)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Blob = J.Blob
	local Fire = J.Fire
	local Burning = J.Burning
	local PathFinder = J.PathFinder

	--proc chance is initially 0..
	local procChance = 0
	for _, i in PathFinder.NEIGHBOURS9 do
		--+25% proc chance per burning char within 3x3 of target
		-- this includes the attacker and defender
		if Actor.findChar(defender.pos + i) ~= nil and Actor.findChar(defender.pos + i):buff(Burning) ~= nil then
			procChance = f32(procChance + f32(0.25))

		--otherwise +5% proc chance per burning tile within 3x3 of target
		elseif Blob.volumeAt(defender.pos + i, Fire) > 0 then
			procChance = f32(procChance + f32(0.05))
		end
	end

	procChance = math.min(1, procChance)
	procChance = f32(procChance * J.Wand.procChanceMultiplier(attacker))

	if J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		local fire = Dungeon.level.blobs:get(Fire)

		--explode, dealing damage to enemies in 3x3, and clearing all fire
		local CellEmitter = J.CellEmitter
		CellEmitter.center(defender.pos):burst(J.BlastParticle.FACTORY, 30)
		if fire ~= nil then
			for _, i in PathFinder.NEIGHBOURS9 do
				CellEmitter.get(defender.pos + i):burst(J.SmokeParticle.FACTORY, 4)
				if Blob.volumeAt(defender.pos + i, Fire) > 0 then
					Dungeon.level:destroy(defender.pos + i)
					J.GameScene.updateMap(defender.pos + i)
					fire:clear(defender.pos + i)
				end

				local ch = Actor.findChar(defender.pos + i)
				if ch ~= nil then
					if ch:buff(Burning) ~= nil then
						ch:buff(Burning):detach()
					end
					if ch.alignment == J.Char.Alignment.ENEMY then
						--damage of a 2-charge zap
						ch:damage(
							Jm.round(
								f32(
									powerMulti
										* J.Hero.heroDamageIntRange(2 + 2 * self:buffedLvl(), 8 + 4 * self:buffedLvl())
								)
							),
							self
						)
					end
				end
			end
		end

		J.Sample.INSTANCE:play(J.Assets.Sounds.BLAST)
	end
end

function WandOfFireblast:fx(bolt: any, callback: () -> ())
	local Ballistica = J.Ballistica
	local curUser = J.Item.curUser
	--need to perform flame spread logic here so we can determine what cells to put flames in.

	-- 5/7/9 distance
	local maxDist = 3 + 2 * self:chargesPerCast()

	self.cone = Class.make(
		J.ConeAOE,
		bolt,
		maxDist,
		30 + 20 * self:chargesPerCast(),
		bit32.bor(Ballistica.STOP_TARGET, Ballistica.STOP_SOLID, Ballistica.IGNORE_SOFT_SOLID)
	)

	local MagicMissile = J.MagicMissile
	--cast to cells at the tip, rather than all cells, better performance.
	local longestRay = nil
	for _, ray in self.cone.outerRays do
		if longestRay == nil or ray.dist > longestRay.dist then
			longestRay = ray
		end
		curUser.sprite.parent
			:recycle(MagicMissile)
			:reset(MagicMissile.FIRE_CONE, curUser.sprite, ray.path:get(ray.dist), nil)
	end

	--final zap at half distance of the longest ray, for timing of the actual wand effect
	MagicMissile.boltFromChar(
		curUser.sprite.parent,
		MagicMissile.FIRE_CONE,
		curUser.sprite,
		longestRay.path:get(longestRay.dist // 2),
		callback
	)
	local Sample = J.Sample
	Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
	Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
end

function WandOfFireblast:chargesPerCast(): number
	local WildMagicTracker = J.WildMagic.WildMagicTracker
	if
		self.cursed
		or (
			self.charger ~= nil
			and self.charger.target ~= nil
			and WildMagicTracker ~= nil
			and self.charger.target:buff(WildMagicTracker) ~= nil
		)
	then
		return 1
	end
	--consumes 30% of current charges, rounded up, with a min of 1 and a max of 3.
	return Jm.toInt(J.GameMath.gate(1, math.ceil(f32(self.curCharges * f32(0.3))), 3))
end

function WandOfFireblast:statsDesc(): string
	if self.levelKnown then
		return J.Messages.get(self, "stats_desc", self:chargesPerCast(), self:min(), self:max())
	else
		return J.Messages.get(self, "stats_desc", self:chargesPerCast(), self:min(0), self:max(0))
	end
end

function WandOfFireblast:upgradeStat1(level: number): string?
	return tostring(1 + level) .. "-" .. tostring(2 + 2 * level)
end

function WandOfFireblast:upgradeStat2(level: number): string?
	return tostring(2 + 2 * level) .. "-" .. tostring(2 * (4 + 2 * level))
end

function WandOfFireblast:upgradeStat3(level: number): string?
	return tostring(3 + 3 * level) .. "-" .. tostring(3 * (6 + 2 * level))
end

function WandOfFireblast:staffFx(particle: any)
	particle:color(0xEE7722)
	particle.am = f32(0.5)
	particle:setLifespan(f32(0.6))
	particle.acc:set(0, -40)
	particle:setSize(0, 3)
	particle:shuffleXY(f32(1.5))
end

return WandOfFireblast
