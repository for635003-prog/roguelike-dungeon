-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/ToxicGas.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Blob = J.Blob
local ToxicGas = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.ToxicGas", Blob)
Class.implements(ToxicGas, J.Hero.Doom)

function ToxicGas:evolve()
	Blob.evolve(self)

	local Dungeon = J.Dungeon
	local damage = 1 + Dungeon.scalingDepth() // 5

	local ch
	local cell

	local Actor = J.Actor
	local width = Dungeon.level:width()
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
						ch:damage(damage, self)
					end
				end
			end
			j += 1
		end
		i += 1
	end
end

function ToxicGas:use(emitter: any)
	Blob.use(self, emitter)

	local Speck = J.Speck
	emitter:pour(Speck.factory(Speck.TOXIC), 0.4)
end

function ToxicGas:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

function ToxicGas:onDeath()
	J.Badges.validateDeathFromGas()

	J.Dungeon.fail(self)
	J.GLog.n(J.Messages.get(self, "ondeath"))
end

return ToxicGas
