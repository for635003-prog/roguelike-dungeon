-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultLongRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. The private field `wide` shares its name with the method wide() and is `_wide`
-- (docs/PORTING.md section 3). Checked against the original's vault by
-- tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local VaultRoom = J.VaultRoom
local VaultLongRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultLongRoom", VaultRoom)

function VaultLongRoom:init()
	VaultRoom.init(self)
	--just used during init, afterward we refer to the width and height themselves
	self._wide = J.Random.Int(2) == 0
end

function VaultLongRoom:wide(): boolean
	if self:width() == self:height() then
		return self._wide
	else
		return self:width() > self:height()
	end
end

function VaultLongRoom:minWidth(): number
	return if self:wide() then 21 else 11
end

function VaultLongRoom:maxWidth(): number
	return self:minWidth()
end

function VaultLongRoom:minHeight(): number
	return if self:wide() then 11 else 21
end

function VaultLongRoom:maxHeight(): number
	return self:minHeight()
end

function VaultLongRoom:sizeFactor(): number
	return 2
end

return VaultLongRoom
