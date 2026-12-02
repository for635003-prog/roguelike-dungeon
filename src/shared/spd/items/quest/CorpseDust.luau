-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/quest/CorpseDust.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- DustWraith overrides the four-argument Char.attack; the port's one `attack` is called with the
-- enemy alone too, and passes that on as Char's does (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local CorpseDust = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.quest.CorpseDust", Item)

function CorpseDust:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.DUST or 0

	self.cursed = true
	self.cursedKnown = true

	self.unique = true
end

function CorpseDust:actions(_hero: any): any
	return Class.make(J.ArrayList) --yup, no dropping this one
end

function CorpseDust:isUpgradable(): boolean
	return false
end

function CorpseDust:isIdentified(): boolean
	return true
end

function CorpseDust:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end
	if Item.doPickUp(self, hero, pos) then
		J.GLog.n(J.Messages.get(self, "chill"))
		J.Buff.affect(hero, CorpseDust.DustGhostSpawner)
		return true
	end
	return false
end

function CorpseDust:onDetach()
	local spawner = J.Dungeon.hero:buff(CorpseDust.DustGhostSpawner)
	if spawner ~= nil then
		spawner:dispel()
	end
end

-- ---------- DustGhostSpawner ----------

local Buff = J.Buff
local DustGhostSpawner =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.quest.CorpseDust$DustGhostSpawner", Buff)
CorpseDust.DustGhostSpawner = DustGhostSpawner

function DustGhostSpawner:init()
	Buff.init(self)
	self.spawnPower = 0

	--not cleansed by reviving, but does check to ensure the dust is still present
	self.revivePersists = true
end

function DustGhostSpawner:act(): boolean
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	if Class.isA(self.target, J.Hero) and self.target.belongings:getItem(CorpseDust) == nil then
		self.spawnPower = 0
		self:spend(Actor.TICK)
		return true
	end

	self.spawnPower += 1
	local wraiths = 1 --we include the wraith we're trying to spawn
	for _, mob in Dungeon.level.mobs do
		if Class.isA(mob, CorpseDust.DustWraith) then
			wraiths += 1
		end
	end

	--summoning a new wraith requires 1/4/9/16/25/36/49/49/... turns of energy
	--note that logic for summoning wraiths kind of has an odd, undocumented balance history:
	--v0.3.1-v0.6.5: wraith every 1/4/9/16/25/25... turns, basically guaranteed
	--v0.7.0-v2.1.4: bugged, same rate as above but high (often >50%) chance that spawning fails. failed spawning resets delay!
	--v2.2.0+: fixed bug, increased summon delay cap to counteract a bit, wraiths also now have to spawn at a slight distance
	local powerNeeded = math.min(49, wraiths * wraiths)
	if powerNeeded <= self.spawnPower then
		local candidates = Class.make(J.ArrayList)
		--min distance scales based on hero's view distance
		-- wraiths must spawn at least 4/3/2/1 tiles away at view distance of 8(default)/7/4/1
		local minDist = J.Jm.round(J.Jm.f32(Dungeon.hero.viewDistance / 3))
		for i = 0, Dungeon.level:length() - 1 do
			if
				Dungeon.level.heroFOV[i]
				and not Dungeon.level.solid[i]
				and Actor.findChar(i) == nil
				and Dungeon.level:distance(i, Dungeon.hero.pos) > minDist
			then
				candidates:add(i)
			end
		end
		if not candidates:isEmpty() then
			J.Wraith.spawnAt(J.Random.element(candidates), CorpseDust.DustWraith)
			J.Sample.INSTANCE:play(J.Assets.Sounds.CURSED)
			self.spawnPower -= powerNeeded
		else
			--prevents excessive spawn power buildup
			self.spawnPower = math.min(self.spawnPower, 2 * wraiths)
		end
	end

	self:spend(Actor.TICK)
	return true
end

function DustGhostSpawner:dispel()
	self:detach()
	local Dungeon = J.Dungeon
	for _, mob in Dungeon.level.mobs:toArray() do
		if Class.isA(mob, CorpseDust.DustWraith) then
			mob:die(nil)
		end
	end
	J.Game.runOnRenderThread(function()
		J.Music.INSTANCE:fadeOut(1, function()
			if Dungeon.level ~= nil then
				Dungeon.level:playLevelMusic()
			end
		end)
	end)
end

local SPAWNPOWER = "spawnpower"

function DustGhostSpawner:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(SPAWNPOWER, self.spawnPower)
end

function DustGhostSpawner:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.spawnPower = bundle:getInt(SPAWNPOWER)
end

-- ---------- DustWraith ----------

local Wraith = J.Wraith
local DustWraith = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.quest.CorpseDust$DustWraith", Wraith)
CorpseDust.DustWraith = DustWraith

function DustWraith:init()
	Wraith.init(self)
	self.atkCount = 0
end

function DustWraith:attack(enemy: any, dmgMulti: number?, dmgBonus: number?, accMulti: number?): boolean
	if dmgMulti == nil then
		return self:attack(enemy, 1, 0, 1)
	end
	if enemy == J.Dungeon.hero then
		self.atkCount += 1
		--first attack from each wraith is free, max of -200 point penalty per wraith
		if self.atkCount == 2 or self.atkCount == 3 then
			J.Statistics.questScores[1] -= 100
		end
	end
	return Wraith.attack(self, enemy, dmgMulti, dmgBonus, accMulti)
end

local ATK_COUNT = "atk_count"

function DustWraith:storeInBundle(bundle: any)
	Wraith.storeInBundle(self, bundle)
	bundle:put(ATK_COUNT, self.atkCount)
end

function DustWraith:restoreFromBundle(bundle: any)
	Wraith.restoreFromBundle(self, bundle)
	self.atkCount = bundle:getInt(ATK_COUNT)
end

return CorpseDust
