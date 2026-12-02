-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/CorrosiveGas.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- setStrength(str) and setStrength(str, source) are one method: no source is null, as the
-- one-argument overload passes. The buff Corrosion shares its simple name with the armour glyph,
-- so it is reached by its path (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Blob = J.Blob
local CorrosiveGas = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.CorrosiveGas", Blob)

function CorrosiveGas:init()
	Blob.init(self)

	--FIXME should have strength per-cell
	self.strength = 0

	--used in specific cases where the source of the corrosion is important for death logic
	self.source = nil :: any
end

function CorrosiveGas:evolve()
	Blob.evolve(self)

	if self.volume == 0 then
		self.strength = 0
		self.source = nil
	else
		local ch
		local cell

		local Actor = J.Actor
		local Corrosion = J.get("spd/actors/buffs/Corrosion")
		local width = J.Dungeon.level:width()
		local area = self.area
		local cur = self.cur
		local i = area.left
		while i < area.right do
			local j = area.top
			while j < area.bottom do
				cell = i + j * width
				if cur[cell] > 0 then
					ch = Actor.findChar(cell)
					if ch ~= nil then
						if not ch:isImmune(Class.of(self)) then
							J.Buff.affect(ch, Corrosion):set(2, self.strength, self.source)
						end
					end
				end
				j += 1
			end
			i += 1
		end
	end
end

-- setStrength(int str) and setStrength(int str, Class source)
function CorrosiveGas:setStrength(str: number, source: any?): any
	if str > self.strength then
		self.strength = str
		self.source = source
	end
	return self
end

local STRENGTH = "strength"
local SOURCE = "source"

function CorrosiveGas:restoreFromBundle(bundle: any)
	Blob.restoreFromBundle(self, bundle)
	self.strength = bundle:getInt(STRENGTH)
	self.source = bundle:getClass(SOURCE)
end

function CorrosiveGas:storeInBundle(bundle: any)
	Blob.storeInBundle(self, bundle)
	bundle:put(STRENGTH, self.strength)
	bundle:put(SOURCE, self.source)
end

function CorrosiveGas:use(emitter: any)
	Blob.use(self, emitter)

	local Speck = J.Speck
	emitter:pour(Speck.factory(Speck.CORROSION), 0.4)
end

function CorrosiveGas:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return CorrosiveGas
