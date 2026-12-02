-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/WaterOfAwareness.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local WellWater = J.WellWater
local WaterOfAwareness = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.WaterOfAwareness", WellWater)

function WaterOfAwareness:affectHero(hero: any): boolean
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local Assets = J.Assets

	J.Sample.INSTANCE:play(Assets.Sounds.DRINK)
	self.emitter.parent:add(Class.make(J.Identification, hero.sprite:center()))

	hero.belongings:observe()

	local level = Dungeon.level
	for i = 0, level:length() - 1 do
		local terr = level.map[i]
		if bit32.band(Terrain.flags[terr], Terrain.SECRET) ~= 0 then
			level:discover(i)

			if level.heroFOV[i] then
				J.GameScene.discoverTile(i, terr)
			end
		end
	end

	local Awareness = J.Awareness
	J.Buff.affect(hero, Awareness, Awareness.DURATION)
	Dungeon.observe()

	Dungeon.hero:interrupt()

	J.GLog.p(J.Messages.get(self, "procced"))

	return true
end

function WaterOfAwareness:affectItem(item: any, pos: number): any
	if item:isIdentified() then
		return nil
	else
		J.ScrollOfIdentify.IDItem(item)

		J.Sample.INSTANCE:play(J.Assets.Sounds.DRINK)
		self.emitter.parent:add(Class.make(J.Identification, J.DungeonTilemap.tileCenterToWorld(pos)))

		return item
	end
end

function WaterOfAwareness:landmark(): any
	return J.Notes.Landmark.WELL_OF_AWARENESS
end

function WaterOfAwareness:use(emitter: any)
	WellWater.use(self, emitter)
	local Speck = J.Speck
	emitter:pour(Speck.factory(Speck.QUESTION), 0.3)
end

function WaterOfAwareness:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return WaterOfAwareness
