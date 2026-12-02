-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/quest/CeremonialCandle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- A heap's sprite is touched only when it has one (a scene makes it).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local CeremonialCandle = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.quest.CeremonialCandle", Item)

--generated with the wandmaker quest
CeremonialCandle.ritualPos = 0

-- GameScene.add(Mob, delay): the level's mobs while no scene is up
local function addMob(mob: any, delay: number)
	J.GameScene.add(mob, delay)
end

local checkCandles: () -> ()

function CeremonialCandle:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.CANDLE or 0

	self._defaultAction = Item.AC_THROW

	self.unique = true
	self.stackable = true

	self.aflame = false
end

function CeremonialCandle:isUpgradable(): boolean
	return false
end

function CeremonialCandle:isIdentified(): boolean
	return true
end

function CeremonialCandle:doDrop(hero: any)
	Item.doDrop(self, hero)
	self.aflame = false
	checkCandles()
end

function CeremonialCandle:onThrow(cell: number)
	Item.onThrow(self, cell)
	self.aflame = false
	checkCandles()
end

function CeremonialCandle:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end
	if Item.doPickUp(self, hero, pos) then
		self.aflame = false
		return true
	end
	return false
end

CeremonialCandle.AFLAME = "aflame"

function CeremonialCandle:storeInBundle(bundle: any)
	Item.storeInBundle(self, bundle)
	bundle:put(CeremonialCandle.AFLAME, self.aflame)
end

function CeremonialCandle:restoreFromBundle(bundle: any)
	Item.restoreFromBundle(self, bundle)
	self.aflame = bundle:getBoolean(CeremonialCandle.AFLAME)
end

function CeremonialCandle:emitter(): any
	if self.aflame then
		local emitter = Class.make(J.Emitter)
		emitter:pos(6, 0)
		emitter.fillTarget = false
		emitter:pour(J.ElmoParticle.FACTORY, J.Jm.f32(0.25))
		return emitter
	end
	return Item.emitter(self)
end

checkCandles = function()
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	if not Class.isA(level, J.RegularLevel) then
		return
	end

	local ritualPos = CeremonialCandle.ritualPos
	if not Class.isA(level:room(ritualPos), J.RitualSiteRoom) then
		return
	end

	local candleHeaps = J.JArray.new(4, nil)

	candleHeaps[0] = level.heaps:get(ritualPos - level:width())
	candleHeaps[1] = level.heaps:get(ritualPos + 1)
	candleHeaps[2] = level.heaps:get(ritualPos + level:width())
	candleHeaps[3] = level.heaps:get(ritualPos - 1)

	local allCandles = true
	for i = 0, 3 do
		local h = candleHeaps[i]
		if h ~= nil and h.type == J.Heap.Type.HEAP then
			local foundCandle = false
			for _, item in h.items do
				if Class.isA(item, CeremonialCandle) then
					if not item.aflame then
						item.aflame = true
						if h.sprite ~= nil then
							h.sprite:view(h):place(h.pos)
						end
					end
					foundCandle = true
				end
			end
			if not foundCandle then
				allCandles = false
			end
		else
			allCandles = false
		end
	end

	if allCandles then
		for i = 0, 3 do
			local h = candleHeaps[i]
			for _, item in h.items:toArray() do
				if Class.isA(item, CeremonialCandle) then
					h:remove(item)
				end
			end
		end

		local Actor = J.Actor
		local elemental = Class.make(J.Elemental.NewbornFireElemental)
		local elementalPos
		local ch = Actor.findChar(ritualPos)
		if ch ~= nil then
			local candidates = Class.make(J.ArrayList)
			for _, n in J.PathFinder.NEIGHBOURS8 do
				local cell = ritualPos + n
				if (level.passable[cell] or level.avoid[cell]) and Actor.findChar(cell) == nil then
					candidates:add(cell)
				end
			end
			if candidates:size() > 0 then
				elementalPos = J.Random.element(candidates)
			else
				elementalPos = ritualPos
			end
		else
			elementalPos = ritualPos
		end
		elemental.pos = elementalPos
		elemental.state = elemental.HUNTING
		addMob(elemental, 1)

		if Class.isA(level, J.PrisonLevel) then
			level:updateWandmakerQuestMusic()
		end

		local CellEmitter, ElmoParticle = J.CellEmitter, J.ElmoParticle
		for _, i in J.PathFinder.NEIGHBOURS9 do
			CellEmitter.get(ritualPos + i):burst(ElmoParticle.FACTORY, 10)
		end
		J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
	end
end
CeremonialCandle.checkCandles = checkCandles

return CeremonialCandle
