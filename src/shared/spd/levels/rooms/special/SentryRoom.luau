-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/SentryRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested Sentry (an NPC) is a field of the class. Its sprite class is SentrySprite.Red and the
-- source of its zap's damage Eye.DeathGaze, made directly since Eye is ported (#147); only the
-- sprite's zap animation calls onZapComplete. Mob's sprite() is `sprite_` (section 9). Checked against the compiled
-- original by tests/spec/rooms.spec.luau and tests/spec/special_rooms_a.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local SpecialRoom = J.SpecialRoom
local SentryRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.SentryRoom", SpecialRoom)

function SentryRoom:minWidth(): number
	return 7
end

function SentryRoom:minHeight(): number
	return 7
end

local function prize(level: any): any
	local Random, Generator, Dungeon = J.Random, J.Generator, J.Dungeon

	local item

	--50% chance for prize item
	if Random.Int(2) == 0 then
		item = level:findPrizeItem()
		if item ~= nil then
			return item
		end
	end

	--1 floor set higher in probability, never cursed
	local r = Random.Int(5)
	if r == 2 then
		item = Generator.randomMissile(Dungeon.depth // 5 + 1)
		if item:hasCurseEnchant() then
			item:enchant(nil)
		end
	elseif r == 3 or r == 4 then
		item = Generator.randomArmor(Dungeon.depth // 5 + 1)
		if item:hasCurseGlyph() then
			item:inscribe(nil)
		end
	else -- case 0: case 1: default:
		item = Generator.randomWeapon(Dungeon.depth // 5 + 1)
		if item:hasCurseEnchant() then
			item:enchant(nil)
		end
	end
	item.cursed = false
	item.cursedKnown = true

	--33% chance for an extra update.
	if Random.Int(3) == 0 then
		item:upgrade()
	end

	return item
end

function SentryRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	local EMPTY, EMPTY_SP, STATUE, STATUE_SP = Terrain.EMPTY, Terrain.EMPTY_SP, Terrain.STATUE, Terrain.STATUE_SP

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, EMPTY_SP)

	local entrance = self:entrance()

	local center
	repeat
		center = self:center()
	until not (center.x == entrance.x or center.y == entrance.y)

	local sentryPos = Class.make(J.Point)
	local treasurePos = Class.make(J.Point)

	--length of dangerous path from entrance to treasure and back
	local dangerDist = 0

	local left, top, right, bottom = self.left, self.top, self.right, self.bottom
	local w = level:width()

	--determine position of sentry, treasure, and paint safe tiles / statues
	if entrance.x == left then
		sentryPos:set(right - 1, center.y)
		Painter.fill(level, left + 1, top + 1, 1, self:height() - 2, EMPTY)
		if entrance.y > center.y then
			treasurePos:set(left + 1, (top + 1 + center.y) // 2)
			Painter.fill(level, left + 1, top + 1, 2, center.y - top - 1, EMPTY)
		else
			treasurePos:set(left + 1, (bottom + center.y) // 2)
			Painter.fill(level, left + 1, center.y + 1, 2, bottom - center.y - 1, EMPTY)
		end
		local x = right - 3
		while x > left do
			if level.map[x + (center.y * w)] == EMPTY_SP then
				Painter.set(level, x, center.y, STATUE_SP)
			else
				Painter.set(level, x, center.y, STATUE)
			end
			x -= 1
		end
		dangerDist = 2 * (self:width() - 5)
	elseif entrance.x == right then
		sentryPos:set(left + 1, center.y)
		Painter.fill(level, right - 1, top + 1, 1, self:height() - 2, EMPTY)
		if entrance.y > center.y then
			treasurePos:set(right - 1, (top + 1 + center.y) // 2)
			Painter.fill(level, right - 2, top + 1, 2, center.y - top - 1, EMPTY)
		else
			treasurePos:set(right - 1, (bottom + 1 + center.y) // 2)
			Painter.fill(level, right - 2, center.y + 1, 2, bottom - center.y - 1, EMPTY)
		end
		for x = left + 3, right - 1 do
			if level.map[x + (center.y * w)] == EMPTY_SP then
				Painter.set(level, x, center.y, STATUE_SP)
			else
				Painter.set(level, x, center.y, STATUE)
			end
		end
		dangerDist = 2 * (self:width() - 5)
	elseif entrance.y == top then
		sentryPos:set(center.x, bottom - 1)
		Painter.fill(level, left + 1, top + 1, self:width() - 2, 1, EMPTY)
		if entrance.x > center.x then
			treasurePos:set((left + 1 + center.x) // 2, top + 1)
			Painter.fill(level, left + 1, top + 1, center.x - left - 1, 2, EMPTY)
		else
			treasurePos:set((right + center.x) // 2, top + 1)
			Painter.fill(level, center.x + 1, top + 1, right - center.x - 1, 2, EMPTY)
		end
		local y = bottom - 3
		while y > top do
			if level.map[center.x + (y * w)] == EMPTY_SP then
				Painter.set(level, center.x, y, STATUE_SP)
			else
				Painter.set(level, center.x, y, STATUE)
			end
			y -= 1
		end
		dangerDist = 2 * (self:height() - 5)
	elseif entrance.y == bottom then
		sentryPos:set(center.x, top + 1)
		Painter.fill(level, left + 1, bottom - 1, self:width() - 2, 1, EMPTY)
		if entrance.x > center.x then
			treasurePos:set((left + 1 + center.x) // 2, bottom - 1)
			Painter.fill(level, left + 1, bottom - 2, center.x - left - 1, 2, EMPTY)
		else
			treasurePos:set((right + center.x) // 2, bottom - 1)
			Painter.fill(level, center.x + 1, bottom - 2, right - center.x - 1, 2, EMPTY)
		end
		for y = top + 3, bottom - 1 do
			if level.map[center.x + (y * w)] == EMPTY_SP then
				Painter.set(level, center.x, y, STATUE_SP)
			else
				Painter.set(level, center.x, y, STATUE)
			end
		end
		dangerDist = 2 * (self:height() - 5)
	end

	Painter.set(level, sentryPos, Terrain.PEDESTAL)
	local sentry = Class.make(SentryRoom.Sentry)
	sentry.pos = level:pointToCell(sentryPos)
	sentry.room = Class.make(J.EmptyRoom)
	-- sentry.room.set((Rect)this): Rect's set, which copies the bounds only
	J.Rect.set(sentry.room, self)
	sentry.curChargeDelay = f32(f32(dangerDist / 3) + f32(0.1))
	sentry.initialChargeDelay = sentry.curChargeDelay
	level.mobs:add(sentry)

	Painter.set(level, treasurePos, Terrain.PEDESTAL)
	level:drop(prize(level), level:pointToCell(treasurePos)).type = J.Heap.Type.CHEST

	level:addItemToSpawn(Class.make(J.PotionOfHaste))

	entrance:set(J.Room.Door.Type.REGULAR)
end

function SentryRoom:canConnect(p: any): boolean
	if not SpecialRoom.canConnect(self, p) then
		return false
	end
	--don't place door in the exact center, if that exists
	if math.fmod(self:width(), 2) == 1 and p.x == self:center().x then
		return false
	end
	if math.fmod(self:height(), 2) == 1 and p.y == self:center().y then
		return false
	end
	return true
end

-- ---------- SentryRoom.Sentry ----------

local NPC = J.NPC
local Sentry = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.SentryRoom$Sentry", NPC)
SentryRoom.Sentry = Sentry

function Sentry:init()
	NPC.init(self)
	self.spriteClass = J.SentrySprite.Red

	self._properties:add(J.Char.Property.IMMOVABLE)

	self.initialChargeDelay = 0
	self.curChargeDelay = 0

	self.room = nil :: any
end

function Sentry:act(): boolean
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local hero = Dungeon.hero
	if Dungeon.level.heroFOV[self.pos] then
		J.Bestiary.setSeen(Class.of(self))
	end

	if self.fieldOfView == nil or self.fieldOfView.length ~= Dungeon.level:length() then
		self.fieldOfView = J.JArray.new(Dungeon.level:length(), false)
	end
	Dungeon.level:updateFieldOfView(self, self.fieldOfView)

	if self:properties():contains(J.Char.Property.IMMOVABLE) then
		self:throwItems()
	end

	if hero ~= nil then
		if
			self.fieldOfView[hero.pos]
			and Dungeon.level.map[hero.pos] == Terrain.EMPTY_SP
			and self.room:inside(Dungeon.level:cellToPoint(hero.pos))
			and not hero.belongings:lostInventory()
		then
			if self.curChargeDelay > f32(0.001) then --helps prevent rounding errors
				if self.curChargeDelay == self.initialChargeDelay then
					self.sprite:charge()
				end
				self.curChargeDelay = f32(self.curChargeDelay - hero:cooldown())
				--pity mechanic so mistaps don't get people instakilled
				if hero:cooldown() >= f32(0.34) then
					hero:interrupt()
				end
			end

			if self.curChargeDelay <= f32(0.001) then
				self.curChargeDelay = 1
				self.sprite:zap(hero.pos)
				self.sprite:charge()
			end

			self:spend(hero:cooldown())
			return true
		else
			self.curChargeDelay = self.initialChargeDelay
			self.sprite:idle()
		end

		self:spend(hero:cooldown())
	else
		self:spend(1)
	end
	return true
end

function Sentry:onZapComplete()
	local Dungeon, Messages = J.Dungeon, J.Messages
	local hero = Dungeon.hero
	if J.Char.hit(self, hero, true) then
		hero:damage(J.Random.NormalIntRange(2 + Dungeon.depth // 2, 4 + Dungeon.depth), Class.make(J.Eye.DeathGaze))
		if not hero:isAlive() then
			J.Badges.validateDeathFromEnemyMagic()
			Dungeon.fail(self)
			J.GLog.n(Messages.capitalize(Messages.get(J.Char, "kill", self:name())))
		end
	else
		hero.sprite:showStatus(J.CharSprite.NEUTRAL, hero:defenseVerb())
	end
end

function Sentry:sprite_(): any
	local sprite = NPC.sprite_(self)
	if self.curChargeDelay ~= self.initialChargeDelay then
		sprite:charge()
	end
	return sprite
end

function Sentry:attackSkill(_target: any): number
	return 20 + J.Dungeon.depth * 2
end

function Sentry:defenseSkill(_enemy: any): number
	return J.Char.INFINITE_EVASION
end

function Sentry:damage(_dmg: number, _src: any)
	--do nothing
end

function Sentry:add(_buff: any): boolean
	return false
end

function Sentry:reset(): boolean
	return true
end

function Sentry:interact(_c: any): boolean
	return true
end

local INITIAL_DELAY = "initial_delay"
local CUR_DELAY = "cur_delay"
local ROOM = "room"

function Sentry:storeInBundle(bundle: any)
	NPC.storeInBundle(self, bundle)
	bundle:put(INITIAL_DELAY, self.initialChargeDelay)
	bundle:put(CUR_DELAY, self.curChargeDelay)
	bundle:put(ROOM, self.room)
end

function Sentry:restoreFromBundle(bundle: any)
	NPC.restoreFromBundle(self, bundle)
	self.initialChargeDelay = bundle:getFloat(INITIAL_DELAY)
	self.curChargeDelay = bundle:getFloat(CUR_DELAY)
	self.room = bundle:get(ROOM)
end

return SentryRoom
