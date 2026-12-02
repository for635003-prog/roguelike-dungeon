-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/keys/WornKey.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- ShatteredPixelDungeon.scene() and reportException are Game's statics.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Key = J.Key
local WornKey = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.keys.WornKey", Key)

-- WornKey() and WornKey(depth)
function WornKey:init(depth: number?)
	Key.init(self)
	self._image = J.ItemSpriteSheet.WORN_KEY or 0
	self.depth = depth or 0
end

function WornKey:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		return self:doPickUp(hero, hero.pos)
	end
	-- this game shows no support window: the original's guide disables it here
	-- (src/shared/Rebrand; docs/PORTING.md section 9)
	if not J.Rebrand.ON and not J.SPDSettings.supportNagged() then
		local ok, err = pcall(function()
			J.Dungeon.saveAll()
			J.Game.runOnRenderThread(function()
				local WndSupportPrompt = J.WndSupportPrompt
				J.Game.scene():add(Class.make(WndSupportPrompt))
			end)
		end)
		if not ok then
			if Jm.catches(err, "IOException") then
				J.Game.reportException(err)
			else
				error(err, 0)
			end
		end
	end

	return Key.doPickUp(self, hero, pos)
end

return WornKey
