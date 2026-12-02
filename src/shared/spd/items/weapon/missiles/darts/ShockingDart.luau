-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/darts/ShockingDart.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local TippedDart = J.TippedDart
local ShockingDart =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.ShockingDart", TippedDart)

function ShockingDart:init()
	TippedDart.init(self)
	self._image = J.ItemSpriteSheet.SHOCKING_DART or 0
end

function ShockingDart:proc(attacker: any, defender: any, damage: number): number
	--when processing charged shot, only shock enemies
	if not self.processingChargedShot or attacker.alignment ~= defender.alignment then
		local Dungeon = J.Dungeon
		defender:damage(
			J.Random.NormalIntRange(5 + Dungeon.scalingDepth() // 4, 10 + Dungeon.scalingDepth() // 4),
			Class.make(J.Electricity)
		)
		local s = defender.sprite
		if s ~= nil and s.parent ~= nil then
			local Lightning = J.Lightning
			local PointF = J.PointF
			local arcs = Class.make(J.ArrayList)
			arcs:add(
				Class.make(
					Lightning.Arc,
					Class.make(PointF, s.x, s.y + s._height / 2),
					Class.make(PointF, s.x + s._width, s.y + s._height / 2)
				)
			)
			arcs:add(
				Class.make(
					Lightning.Arc,
					Class.make(PointF, s.x + s._width / 2, s.y),
					Class.make(PointF, s.x + s._width / 2, s.y + s._height)
				)
			)
			s.parent:add(Class.make(Lightning, arcs, nil))
			J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
		end
	end

	return TippedDart.proc(self, attacker, defender, damage)
end

return ShockingDart
