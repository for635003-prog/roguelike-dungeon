-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndQuest.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- NPC.sprite() is Mob's `sprite()`, which the port names `sprite_()` (Char's field `sprite` would
-- hide it; docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local WndTitledMessage = J.WndTitledMessage
local WndQuest = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndQuest", WndTitledMessage)

function WndQuest:init(questgiver: any, text: string)
	WndTitledMessage.init(self, questgiver:sprite_(), J.Messages.titleCase(questgiver:name()), text)
end

return WndQuest
