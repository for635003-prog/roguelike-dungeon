-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/MagicalFireRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested EternalFire (a Blob) is a field of the class; its instance seed(level, cell, amount)
-- is `seed_`, as Blob's (docs/PORTING.md section 9). Checked against the compiled original by
-- tests/spec/rooms.spec.luau and tests/spec/special_rooms_a.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local MagicalFireRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.MagicalFireRoom", SpecialRoom)

function MagicalFireRoom:minWidth(): number
	return 7
end

function MagicalFireRoom:minHeight(): number
	return 7
end

local function prize(level: any): any
	local Random, Generator = J.Random, J.Generator

	if Random.Int(3) ~= 0 then
		local item = level:findPrizeItem()
		if item ~= nil then
			return item
		end
	end

	local Category = Generator.Category
	return Generator.random(Random.oneOf(Category.POTION, Category.SCROLL, Category.FOOD, Category.GOLD))
end

function MagicalFireRoom:paint(level: any)
	local Painter, Terrain, Random, Blob = J.Painter, J.Terrain, J.Random, J.Blob

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local door = self:entrance()
	door:set(J.Room.Door.Type.REGULAR)

	local firePos = self:center()
	local behindFire = Class.make(J.EmptyRoom)

	if door.x == self.left or door.x == self.right then
		firePos.y = self.top + 1
		while firePos.y ~= self.bottom do
			Blob.seed(level:pointToCell(firePos), 1, MagicalFireRoom.EternalFire, level)
			Painter.set(level, firePos, Terrain.EMPTY_SP)
			firePos.y += 1
		end
		if door.x == self.left then
			behindFire:set(firePos.x + 1, self.top + 1, self.right - 1, self.bottom - 1)
		else
			behindFire:set(self.left + 1, self.top + 1, firePos.x - 1, self.bottom - 1)
		end
	else
		firePos.x = self.left + 1
		while firePos.x ~= self.right do
			Blob.seed(level:pointToCell(firePos), 1, MagicalFireRoom.EternalFire, level)
			Painter.set(level, firePos, Terrain.EMPTY_SP)
			firePos.x += 1
		end
		if door.y == self.top then
			behindFire:set(self.left + 1, firePos.y + 1, self.right - 1, self.bottom - 1)
		else
			behindFire:set(self.left + 1, self.top + 1, self.right - 1, firePos.y - 1)
		end
	end

	Painter.fill(level, behindFire, Terrain.EMPTY_SP)

	local honeyPot = Random.Int(2) == 0

	local n = Random.IntRange(3, 4)

	for _ = 0, n - 1 do
		local pos
		repeat
			pos = level:pointToCell(behindFire:random(0))
		until level.heaps:get(pos) == nil
		if honeyPot then
			level:drop(Class.make(J.Honeypot), pos)
			honeyPot = false
		else
			level:drop(prize(level), pos)
		end
	end

	level:addItemToSpawn(Class.make(J.PotionOfFrost))
end

function MagicalFireRoom:canPlaceGrass(_p: any): boolean
	return false
end

function MagicalFireRoom:canPlaceCharacter(p: any, l: any): boolean
	local fire = l.blobs:get(MagicalFireRoom.EternalFire)

	--disallow placing on special tiles or next to fire if fire is present.
	--note that this is slightly brittle, assumes the fire is either all there or totally gone
	if fire ~= nil and fire.volume > 0 then
		local cell = l:pointToCell(p)
		if l.map[cell] == J.Terrain.EMPTY_SP then
			return false
		end

		if fire.cur[cell] > 0 then
			return false
		end
		for _, i in J.PathFinder.NEIGHBOURS4 do
			if fire.cur[cell + i] > 0 then
				return false
			end
		end
	end

	return SpecialRoom.canPlaceCharacter(self, p, l)
end

-- ---------- MagicalFireRoom.EternalFire ----------

local Blob = J.Blob
local EternalFire =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.MagicalFireRoom$EternalFire", Blob)
MagicalFireRoom.EternalFire = EternalFire

function EternalFire:evolve()
	local Dungeon, Terrain, PathFinder = J.Dungeon, J.Terrain, J.PathFinder

	local cell

	local freeze = Dungeon.level.blobs:get(J.Freezing)
	local bliz = Dungeon.level.blobs:get(J.Blizzard)

	local fire = Dungeon.level.blobs:get(J.Fire)

	--if any part of the fire is cleared, cleanse the whole thing
	--Note that this is a bit brittle atm, it assumes only one group of eternal fire per floor
	local clearAll = false

	local l = Dungeon.level
	local area, cur, off = self.area, self.cur, self.off
	local i = area.left - 1
	while i <= area.right do
		local j = area.top - 1
		while j <= area.bottom do
			cell = i + j * l:width()

			if cur[cell] > 0 then
				--evaporates in the presence of water, frost, or blizzard
				--this blob is not considered interchangeable with fire, so those blobs do not interact with it otherwise
				--potion of purity can cleanse it though
				if l.water[cell] then
					cur[cell] = 0
					clearAll = true
				end
				--overrides fire
				if fire ~= nil and fire.volume > 0 and fire.cur[cell] > 0 then
					fire:clear(cell)
				end

				--clears itself if there is frost/blizzard on or next to it
				for _, k in PathFinder.NEIGHBOURS9 do
					if freeze ~= nil and freeze.volume > 0 and freeze.cur[cell + k] > 0 then
						freeze:clear(cell)
						cur[cell] = 0
						clearAll = true
					end
					if bliz ~= nil and bliz.volume > 0 and bliz.cur[cell + k] > 0 then
						bliz:clear(cell)
						cur[cell] = 0
						clearAll = true
					end
				end
			end

			if
				cur[cell] > 0
				or cur[cell - 1] > 0
				or cur[cell + 1] > 0
				or cur[cell - Dungeon.level:width()] > 0
				or cur[cell + Dungeon.level:width()] > 0
			then
				--spread fire to nearby flammable cells
				if Dungeon.level.flamable[cell] and (fire == nil or fire.volume == 0 or fire.cur[cell] == 0) then
					J.GameScene.add(Blob.seed(cell, 4, J.Fire))
				end

				--ignite adjacent chars
				local ch = J.Actor.findChar(cell)
				if ch ~= nil and not ch:isImmune(Class.of(self)) then
					J.Buff.affect(ch, J.Burning):reignite(ch, 4)
				end

				--burn adjacent heaps, but only on outside and non-water cells
				if
					Dungeon.level.heaps:get(cell) ~= nil
					and Dungeon.level.map[cell] ~= Terrain.EMPTY_SP
					and Dungeon.level.map[cell] ~= Terrain.WATER
				then
					Dungeon.level.heaps:get(cell):burn()
				end
			end

			off[cell] = cur[cell]
			self.volume += off[cell]
			j += 1
		end
		i += 1
	end

	if clearAll then
		self:fullyClear()
	end
end

function EternalFire:seed_(level: any, cell: number, amount: number)
	Blob.seed_(self, level, cell, amount)
	level:updateCellFlags(cell)
end

function EternalFire:clear(cell: number)
	if self.volume > 0 and self.cur[cell] > 0 then
		self:fullyClear()
	end
end

function EternalFire:fullyClear()
	Blob.fullyClear(self)
	J.Dungeon.level:buildFlagMaps()
end

function EternalFire:use(emitter: any)
	Blob.use(self, emitter)
	emitter:pour(J.ElmoParticle.FACTORY, 0.02)
end

function EternalFire:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

function EternalFire:onBuildFlagMaps(l: any)
	if self.volume > 0 then
		for i = 0, l:length() - 1 do
			self:onUpdateCellFlags(l, i)
		end
	end
end

function EternalFire:onUpdateCellFlags(l: any, cell: number)
	if self.volume > 0 and self.cur[cell] > 0 then
		l.passable[cell] = false
		l.avoid[cell] = false
	end
end

return MagicalFireRoom
