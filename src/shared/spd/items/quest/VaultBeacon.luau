-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/quest/VaultBeacon.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. The static Glowing WHITE is made the first time it is asked for, so loading the
-- item does not load the sprites. Checked against the compiled original by
-- tests/spec/misc_items.spec.luau (tools/oracle/TrinketsMiscOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Spell = J.Spell
local VaultBeacon = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.quest.VaultBeacon", Spell)

function VaultBeacon:init()
	Spell.init(self)
	self._image = J.ItemSpriteSheet.RETURN_BEACON

	self.stackable = true
	self.unique = true
end

function VaultBeacon:onCast(hero: any)
	if J.ScrollOfTeleportation.teleportToLocation(hero, J.Dungeon.level:entrance()) then
		hero:spendAndNext(1)
		J.Catalog.countUse(Class.of(self))
		self:detach(hero.belongings.backpack)
	end
end

local WHITE: any = nil

function VaultBeacon:glowing(): any
	if WHITE == nil then
		WHITE = Class.make(J.ItemSprite.Glowing, 0xFFFFFF)
	end
	return WHITE
end

return VaultBeacon
