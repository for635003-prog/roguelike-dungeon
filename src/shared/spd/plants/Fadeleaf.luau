-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/plants/Fadeleaf.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Plant = J.Plant
local Fadeleaf = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Fadeleaf", Plant)

local Seed = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Fadeleaf$Seed", Plant.Seed)
Fadeleaf.Seed = Seed

function Fadeleaf:init()
	Plant.init(self)
	self.image = 10
	self.seedClass = Seed
end

function Fadeleaf:activate(ch: any)
	local Dungeon = J.Dungeon

	if Class.isA(ch, J.Hero) then
		ch.curAction = nil

		if ch.subClass == J.HeroSubClass.WARDEN and Dungeon.interfloorTeleportAllowed() then
			local InterlevelScene = J.InterlevelScene
			J.Level.beforeTransition()
			InterlevelScene.mode = InterlevelScene.Mode.RETURN
			InterlevelScene.returnDepth = math.max(1, (Dungeon.depth - 1))
			InterlevelScene.returnBranch = 0
			InterlevelScene.returnPos = -2
			J.Game.switchScene(InterlevelScene)
		else
			J.ScrollOfTeleportation.teleportChar(ch, Fadeleaf)
		end
	elseif Class.isA(ch, J.Mob) and not ch:properties():contains(J.Char.Property.IMMOVABLE) then
		local HazardAssistTracker = J.Trap.HazardAssistTracker
		J.Buff.prolong(ch, HazardAssistTracker, HazardAssistTracker.DURATION)
		J.ScrollOfTeleportation.teleportChar(ch, Fadeleaf)
	end

	if Dungeon.level.heroFOV[self.pos] then
		local Speck = J.Speck
		J.CellEmitter.get(self.pos):start(Speck.factory(Speck.LIGHT), 0.2, 3)
	end
end

function Seed:init()
	Plant.Seed.init(self)
	self._image = J.ItemSpriteSheet.SEED_FADELEAF or 0

	self.plantClass = Fadeleaf
end

return Fadeleaf
