-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/Bundlable.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- A class that a Bundle can save tags itself with `Class.implements(Cls, J.Bundlable)` and defines
-- both methods. Bundle makes it again from its Java class name with the class's no-argument init,
-- then calls restoreFromBundle.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Bundlable = Class.interface("com.watabou.utils.Bundlable")

-- void restoreFromBundle( Bundle bundle );
-- void storeInBundle( Bundle bundle );

return Bundlable
