-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Awareness.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local FlavourBuff = J.FlavourBuff
local Awareness = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Awareness", FlavourBuff)

function Awareness:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

Awareness.DURATION = 2

function Awareness:detach()
	FlavourBuff.detach(self)
	J.Dungeon.observe()
	J.GameScene.updateFog()
end

return Awareness
