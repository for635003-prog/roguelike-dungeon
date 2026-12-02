-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/DelayedRockFall.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, a FlavourBuff that DM-300 (and the gnoll geomancer) leaves behind; its users
-- override affectChar and affectCell on the instance (docs/PORTING.md section 3). Checked against
-- the compiled original by tests/spec/caves_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local FlavourBuff = J.FlavourBuff
local DelayedRockFall = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DelayedRockFall", FlavourBuff)

function DelayedRockFall:init()
	FlavourBuff.init(self)
	self.rockPositions = nil :: any
	self.rockEmitters = Class.make(J.ArrayList)
end

function DelayedRockFall:setRockPositions(rockPositions: any)
	self.rockPositions = J.JArray.new(rockPositions:size(), 0)
	for i = 0, rockPositions:size() - 1 do
		self.rockPositions[i] = rockPositions:get(i)
	end

	self:fx(true)
end

function DelayedRockFall:act(): boolean
	local Speck = J.Speck
	for _, i in self.rockPositions do
		J.CellEmitter.get(i):start(Speck.factory(Speck.ROCK), f32(0.07), 10)

		local ch = J.Actor.findChar(i)
		if ch ~= nil then
			self:affectChar(ch)
		else
			self:affectCell(i)
		end
	end

	J.PixelScene.shake(3, f32(0.7))
	J.Sample.INSTANCE:play(J.Assets.Sounds.ROCKS)

	self:detach()
	return FlavourBuff.act(self)
end

function DelayedRockFall:affectChar(_ch: any)
	--do nothing by default
end

function DelayedRockFall:affectCell(_cell: number)
	--do nothing by default
end

function DelayedRockFall:fx(on: boolean)
	if on and self.rockPositions ~= nil then
		local DungeonTilemap = J.DungeonTilemap
		for _, i in self.rockPositions do
			local e = J.CellEmitter.get(i)
			e.y = f32(e.y - f32(DungeonTilemap.SIZE * f32(0.2)))
			e.height = f32(e.height * f32(0.4))
			e:pour(J.EarthParticle.FALLING, f32(0.1))
			self.rockEmitters:add(e)
		end
	else
		for _, e in self.rockEmitters do
			e.on = false
		end
	end
end

local POSITIONS = "positions"

function DelayedRockFall:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(POSITIONS, self.rockPositions)
end

function DelayedRockFall:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.rockPositions = bundle:getIntArray(POSITIONS)
end

return DelayedRockFall
