-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/WallOfLight.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- LightWall's instance `seed(Level, int, int)` is Blob's `seed_` (the static `seed` keeps the name,
-- as in Blob).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local TargetedClericSpell = J.TargetedClericSpell
local WallOfLight =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.WallOfLight", TargetedClericSpell)

local Blob = J.Blob
local LightWall = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.WallOfLight$LightWall", Blob)
WallOfLight.LightWall = LightWall

WallOfLight.INSTANCE = Class.make(WallOfLight)

function WallOfLight:icon(): number
	return J.HeroIcon.WALL_OF_LIGHT
end

function WallOfLight:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	return Messages.get(self, "desc", 1 + 2 * Dungeon.hero:pointsInTalent(J.Talent.WALL_OF_LIGHT))
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

function WallOfLight:targetingFlags(): number
	return -1 --auto-targeting behaviour is often wrong, so we don't use it
end

function WallOfLight:chargeUse(_hero: any): number
	local blobs = J.Dungeon.level.blobs
	if blobs:get(LightWall) ~= nil and blobs:get(LightWall).volume > 0 then
		return 0
	end
	return 3
end

function WallOfLight:canCast(hero: any): boolean
	return TargetedClericSpell.canCast(self, hero) and hero:hasTalent(J.Talent.WALL_OF_LIGHT)
end

function WallOfLight:onCast(tome: any, hero: any)
	local blobs = J.Dungeon.level.blobs
	if blobs:get(LightWall) ~= nil and blobs:get(LightWall).volume > 0 then
		blobs:get(LightWall):fullyClear()
		J.GLog.i(J.Messages.get(self, "early_end"))
		return
	end
	TargetedClericSpell.onCast(self, tome, hero)
end

-- private void placeWall(int pos, int knockbackDIR)
local function placeWall(pos: number, knockbackDIR: number)
	local Dungeon = J.Dungeon
	if not Dungeon.level.solid[pos] then
		J.GameScene.add(Blob.seed(pos, 20, LightWall))

		local ch = J.Actor.findChar(pos)
		if ch ~= nil and ch.alignment == J.Char.Alignment.ENEMY then
			local Ballistica = J.Ballistica
			J.WandOfBlastWave.throwChar(
				ch,
				Class.make(Ballistica, pos, pos + knockbackDIR, Ballistica.PROJECTILE),
				1,
				false,
				false,
				WallOfLight.INSTANCE
			)
			J.Buff.affect(ch, J.Paralysis, ch:cooldown())
		end
	end
end

function WallOfLight:onTargetSelected(tome: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local Dungeon = J.Dungeon
	local CIRCLE8 = J.PathFinder.CIRCLE8

	if target == hero.pos then
		J.GLog.w(J.Messages.get(self, "invalid_target"))
		return
	end

	local closest = hero.pos
	local closestIdx = -1

	for i = 0, CIRCLE8.length - 1 do
		local ofs = CIRCLE8[i]
		if Dungeon.level:trueDistance(target, hero.pos + ofs) < Dungeon.level:trueDistance(target, closest) then
			closest = hero.pos + ofs
			closestIdx = i
		end
	end

	local leftDirX = 0
	local leftDirY = 0

	local rightDirX = 0
	local rightDirY = 0

	local steps = Dungeon.hero:pointsInTalent(J.Talent.WALL_OF_LIGHT)

	-- the original's switch, one case per direction
	-- selene: allow(if_same_then_else)
	if closestIdx == 0 then --top left
		leftDirX = -1
		leftDirY = 1
		rightDirX = 1
		rightDirY = -1
	elseif closestIdx == 1 then --top
		leftDirX = -1
		rightDirX = 1
		leftDirY, rightDirY = 0, 0
	elseif closestIdx == 2 then --top right (left and right DIR are purposefully inverted)
		leftDirX = 1
		leftDirY = 1
		rightDirX = -1
		rightDirY = -1
	elseif closestIdx == 3 then --right
		leftDirY = -1
		rightDirY = 1
		leftDirX, rightDirX = 0, 0
	elseif closestIdx == 4 then --bottom right (left and right DIR are purposefully inverted)
		leftDirX = 1
		leftDirY = -1
		rightDirX = -1
		rightDirY = 1
	elseif closestIdx == 5 then --bottom
		leftDirX = 1
		rightDirX = -1
		leftDirY, rightDirY = 0, 0
	elseif closestIdx == 6 then --bottom left
		leftDirX = -1
		leftDirY = -1
		rightDirX = 1
		rightDirY = 1
	elseif closestIdx == 7 then --left
		leftDirY = -1
		rightDirY = 1
		leftDirX, rightDirX = 0, 0
	end

	if Dungeon.level.blobs:get(LightWall) ~= nil then
		Dungeon.level.blobs:get(LightWall):fullyClear()
	end

	local knockBackDir = CIRCLE8[closestIdx]

	--if all 3 tiles in front of Paladin are blocked, assume cast was in error and cancel
	if
		Dungeon.level.solid[closest]
		and Dungeon.level.solid[hero.pos + CIRCLE8[(closestIdx + 1) % 8]]
		and Dungeon.level.solid[hero.pos + CIRCLE8[(closestIdx + 7) % 8]]
	then
		J.GLog.w(J.Messages.get(self, "invalid_target"))
		return
	end

	--process early so that cost is calculated before walls are added
	self:onSpellCast(tome, hero)

	placeWall(closest, knockBackDir)

	local leftPos = closest
	local rightPos = closest

	--iterate to the left and right, placing walls as we go
	for _ = 0, steps - 1 do
		if leftDirY ~= 0 then
			leftPos += leftDirY * Dungeon.level:width()
			if not Dungeon.level:insideMap(leftPos) then
				break
			end
			placeWall(leftPos, knockBackDir)
		end
		if leftDirX ~= 0 then
			leftPos += leftDirX
			if not Dungeon.level:insideMap(leftPos) then
				break
			end
			placeWall(leftPos, knockBackDir)
		end
	end
	for _ = 0, steps - 1 do
		if rightDirX ~= 0 then
			rightPos += rightDirX
			if not Dungeon.level:insideMap(rightPos) then
				break
			end
			placeWall(rightPos, knockBackDir)
		end
		if rightDirY ~= 0 then
			rightPos += rightDirY * Dungeon.level:width()
			if not Dungeon.level:insideMap(rightPos) then
				break
			end
			placeWall(rightPos, knockBackDir)
		end
	end

	J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)

	hero.sprite:zap(closest)
	Dungeon.hero:spendAndNext(1)
end

-- ---------- LightWall ----------

function LightWall:init()
	Blob.init(self)
	self.alwaysVisible = true
end

function LightWall:evolve()
	local cell

	local l = J.Dungeon.level
	local area = self.area
	local cur, off = self.cur, self.off
	for i = area.left, area.right - 1 do
		for j = area.top, area.bottom - 1 do
			cell = i + j * l:width()
			off[cell] = if cur[cell] > 0 then cur[cell] - 1 else 0

			self.volume += off[cell]

			if off[cell] == 0 and cur[cell] > 0 then
				self.cellsToFlagUpdate:add(cell)
			end
		end
	end
end

function LightWall:seed_(level: any, cell: number, amount: number)
	Blob.seed_(self, level, cell, amount)
	level:updateCellFlags(cell)
end

function LightWall:clear(cell: number)
	Blob.clear(self, cell)
	if self.cur == nil then
		return
	end
	J.Dungeon.level:updateCellFlags(cell)
end

function LightWall:fullyClear()
	Blob.fullyClear(self)
	J.Dungeon.level:buildFlagMaps()
end

function LightWall:onBuildFlagMaps(l: any)
	if self.volume > 0 then
		for i = 0, l:length() - 1 do
			self:onUpdateCellFlags(l, i)
		end
	end
end

function LightWall:onUpdateCellFlags(l: any, cell: number)
	if self.volume > 0 and self.cur[cell] > 0 then
		l.solid[cell] = true
		l.passable[cell] = false
		l.avoid[cell] = false
		--openSpace will be updated as part of updating flags in Level
	end
end

function LightWall:use(emitter: any)
	Blob.use(self, emitter)
	emitter:pour(J.MagicMissile.WhiteParticle.WALL, 0.02)
end

function LightWall:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return WallOfLight
