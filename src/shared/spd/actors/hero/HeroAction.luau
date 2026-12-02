-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/HeroAction.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local HeroAction = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroAction")

function HeroAction:init()
	self.dst = 0
end

-- a nested action whose constructor takes the destination cell
local function cellAction(name: string): any
	local cls = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroAction$" .. name, HeroAction)
	function cls:init(dst: number)
		HeroAction.init(self)
		self.dst = dst
	end
	return cls
end

HeroAction.Move = cellAction("Move")

HeroAction.PickUp = cellAction("PickUp")

HeroAction.OpenChest = cellAction("OpenChest")

HeroAction.Buy = cellAction("Buy")

local Interact = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroAction$Interact", HeroAction)
HeroAction.Interact = Interact
function Interact:init(ch: any)
	HeroAction.init(self)
	self.ch = ch
end

-- Unlock( int door )
HeroAction.Unlock = cellAction("Unlock")

-- LvlTransition( int stairs )
HeroAction.LvlTransition = cellAction("LvlTransition")

-- Mine( int wall )
HeroAction.Mine = cellAction("Mine")

-- Alchemy( int pot )
HeroAction.Alchemy = cellAction("Alchemy")

local Attack = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroAction$Attack", HeroAction)
HeroAction.Attack = Attack
function Attack:init(target: any)
	HeroAction.init(self)
	self.target = target
end

return HeroAction
