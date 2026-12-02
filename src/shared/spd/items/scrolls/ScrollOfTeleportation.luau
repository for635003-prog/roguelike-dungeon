-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/ScrollOfTeleportation.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- teleportChar(ch) and teleportChar(ch, source) are one function: with no source it is this class,
-- as the first overload passes it on. The private static teleportInNonRegularLevel is a local of
-- this module.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Scroll = J.Scroll
local ScrollOfTeleportation =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfTeleportation", Scroll)

function ScrollOfTeleportation:init()
	Scroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_TELEPORT
end

function ScrollOfTeleportation:doRead()
	local curUser = J.Item.curUser
	self:detach(curUser.belongings.backpack)
	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)

	if ScrollOfTeleportation.teleportPreferringUnseen(curUser) then
		self:readAnimation()
	end
	self:identify()
end

function ScrollOfTeleportation.teleportToLocation(ch: any, pos: number): boolean
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local PathFinder = J.PathFinder
	PathFinder.buildDistanceMap(pos, J.BArray.or_(Dungeon.level.passable, Dungeon.level.avoid, nil))
	if
		PathFinder.distance[ch.pos] == Jm.INT_MAX
		or (not Dungeon.level.passable[pos] and not Dungeon.level.avoid[pos])
		or (Actor.findChar(pos) ~= nil and Actor.findChar(pos) ~= ch)
	then
		if ch == Dungeon.hero then
			J.GLog.w(J.Messages.get(ScrollOfTeleportation, "cant_reach"))
		end
		return false
	end

	ScrollOfTeleportation.appear(ch, pos)
	Dungeon.level:occupyCell(ch)
	J.Buff.detach(ch, J.Roots)
	if ch == Dungeon.hero then
		Dungeon.observe()
		J.GameScene.updateFog()
	end
	return true
end

local function teleportInNonRegularLevel(ch: any, preferNotSeen: boolean): boolean
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Char = J.Char
	local PathFinder = J.PathFinder
	local GLog = J.GLog
	local Messages = J.Messages

	if Char.hasProp(ch, Char.Property.IMMOVABLE) then
		GLog.w(Messages.get(ScrollOfTeleportation, "no_tele"))
		return false
	end

	local visibleValid = Class.make(J.ArrayList)
	local notVisibleValid = Class.make(J.ArrayList)
	local notSeenValid = Class.make(J.ArrayList)

	local passable = Dungeon.level.passable

	if Char.hasProp(ch, Char.Property.LARGE) then
		passable = J.BArray.and_(passable, Dungeon.level.openSpace, nil)
	end

	PathFinder.buildDistanceMap(ch.pos, passable)

	for i = 0, Dungeon.level:length() - 1 do
		if PathFinder.distance[i] < Jm.INT_MAX and not Dungeon.level.secret[i] and Actor.findChar(i) == nil then
			if preferNotSeen and not Dungeon.level.visited[i] then
				notSeenValid:add(i)
			elseif Dungeon.level.heroFOV[i] then
				visibleValid:add(i)
			else
				notVisibleValid:add(i)
			end
		end
	end

	local Random = J.Random
	local pos

	if not notSeenValid:isEmpty() then
		pos = Random.element(notSeenValid)
	elseif not notVisibleValid:isEmpty() then
		pos = Random.element(notVisibleValid)
	elseif not visibleValid:isEmpty() then
		pos = Random.element(visibleValid)
	else
		GLog.w(Messages.get(ScrollOfTeleportation, "no_tele"))
		return false
	end

	ScrollOfTeleportation.appear(ch, pos)
	Dungeon.level:occupyCell(ch)

	J.Buff.detach(ch, J.Roots)

	if ch == Dungeon.hero then
		GLog.i(Messages.get(ScrollOfTeleportation, "tele"))

		Dungeon.observe()
		J.GameScene.updateFog()
		Dungeon.hero:interrupt()
	end

	return true
end

-- teleportChar(ch), and teleportChar(ch, source)
function ScrollOfTeleportation.teleportChar(ch: any, source: any?): boolean
	if source == nil then
		source = ScrollOfTeleportation
	end
	local Dungeon = J.Dungeon
	local Char = J.Char
	local GLog = J.GLog
	local Messages = J.Messages

	--in locked levels, we must do a pathfind check, so just default to non-regular level logic
	if not Class.isA(Dungeon.level, J.RegularLevel) or Dungeon.level.locked then
		return teleportInNonRegularLevel(ch, false)
	end

	if Char.hasProp(ch, Char.Property.IMMOVABLE) or ch:isImmune(source) then
		GLog.w(Messages.get(ScrollOfTeleportation, "no_tele"))
		return false
	end

	local count = 20
	local pos
	repeat
		pos = Dungeon.level:randomRespawnCell(ch)
		local stop = count <= 0
		count -= 1
		if stop then
			break
		end
	until not (pos == -1 or Dungeon.level.secret[pos])

	if pos == -1 then
		GLog.w(Messages.get(ScrollOfTeleportation, "no_tele"))
		return false
	else
		ScrollOfTeleportation.appear(ch, pos)
		Dungeon.level:occupyCell(ch)
		J.Buff.detach(ch, J.Roots)

		if ch == Dungeon.hero then
			GLog.i(Messages.get(ScrollOfTeleportation, "tele"))

			Dungeon.observe()
			J.GameScene.updateFog()
			Dungeon.hero:interrupt()
		end
		return true
	end
end

function ScrollOfTeleportation.teleportPreferringUnseen(hero: any): boolean
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Terrain = J.Terrain
	local SpecialRoom = J.SpecialRoom
	local VaultTreasureRoom = J.VaultTreasureRoom

	--in locked levels, we must do a pathfind check, so just default to non-regular level logic
	if not Class.isA(Dungeon.level, J.RegularLevel) or Dungeon.level.locked then
		return teleportInNonRegularLevel(hero, true)
	end

	local level = Dungeon.level
	local candidates = Class.make(J.ArrayList)

	--iterate though all rooms
	for _, r in level:rooms() do
		local skip = false
		--special rooms have extra considerations, as we teleport to their entrance door
		if Class.isA(r, SpecialRoom) or Class.isA(r, VaultTreasureRoom) then
			local entrance = nil
			if Class.isA(r, SpecialRoom) then
				entrance = r:entrance()
			end
			if Class.isA(r, VaultTreasureRoom) then
				entrance = r:entrance()
			end
			local doorPos = level:pointToCell(entrance)
			local terr = level.map[doorPos]

			--always skip doors that are locked/blocked
			-- (the original's two branches, each a `continue`)
			-- selene: allow(if_same_then_else)
			if terr == Terrain.LOCKED_DOOR or terr == Terrain.CRYSTAL_DOOR or terr == Terrain.BARRICADE then
				skip = true
			--also skip open rooms whose door is in hero FOV
			--except rooms with a hidden door, they are always considered
			elseif terr ~= Terrain.SECRET_DOOR and hero.fieldOfView[doorPos] then
				skip = true
			end
		end

		if not skip then
			--otherwise, add all unseen points as a teleport candidate
			local cell
			for _, p in r:charPlaceablePoints(level) do
				cell = level:pointToCell(p)
				if
					level.passable[cell]
					and not level.visited[cell]
					and not level.secret[cell]
					and Actor.findChar(cell) == nil
				then
					candidates:add(cell)
				end
			end
		end
	end

	if candidates:isEmpty() then
		--no unseen candidates, so revert to teleporting randomly
		return ScrollOfTeleportation.teleportChar(hero)
	else
		local pos = J.Random.element(candidates)
		local secretDoor = false
		local doorPos = -1
		local room = level:room(pos)
		if Class.isA(room, SpecialRoom) or Class.isA(room, VaultTreasureRoom) then
			local entrance = nil
			if Class.isA(room, SpecialRoom) then
				entrance = room:entrance()
			end
			if Class.isA(room, VaultTreasureRoom) then
				entrance = room:entrance()
			end
			if entrance ~= nil then
				doorPos = level:pointToCell(entrance)
				for _, i in J.PathFinder.NEIGHBOURS8 do
					if
						not room:inside(level:cellToPoint(doorPos + i))
						and level.passable[doorPos + i]
						and Actor.findChar(doorPos + i) == nil
					then
						secretDoor = Class.isA(room, J.SecretRoom)
						pos = doorPos + i
						break
					end
				end
			end
		end
		J.GLog.i(J.Messages.get(ScrollOfTeleportation, "tele"))
		ScrollOfTeleportation.appear(hero, pos)
		Dungeon.level:occupyCell(hero)
		J.Buff.detach(hero, J.Roots)
		local GameScene = J.GameScene
		if secretDoor and level.map[doorPos] == Terrain.SECRET_DOOR then
			J.Sample.INSTANCE:play(J.Assets.Sounds.SECRET)
			local oldValue = Dungeon.level.map[doorPos]
			GameScene.discoverTile(doorPos, oldValue)
			Dungeon.level:discover(doorPos)
			J.ScrollOfMagicMapping.discover(doorPos)
		end
		Dungeon.observe()
		GameScene.updateFog()
		return true
	end
end

function ScrollOfTeleportation.appear(ch: any, pos: number)
	local Dungeon = J.Dungeon
	local Sample = J.Sample
	local Speck = J.Speck

	ch.sprite:interruptMotion()

	if Dungeon.level.heroFOV[pos] or Dungeon.level.heroFOV[ch.pos] then
		Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
	end

	if Dungeon.level.heroFOV[ch.pos] and ch ~= Dungeon.hero then
		J.CellEmitter.get(ch.pos):start(Speck.factory(Speck.LIGHT), Jm.f32(0.2), 3)
	end

	ch:move(pos, false)
	if ch.pos == pos then
		ch.sprite:interruptMotion()
		ch.sprite:place(pos)
	end

	if ch.invisible == 0 then
		ch.sprite:alpha(0)
		ch.sprite.parent:add(Class.make(J.AlphaTweener, ch.sprite, 1, Jm.f32(0.4)))
	end

	if Dungeon.level.heroFOV[pos] or ch == Dungeon.hero then
		ch.sprite:emitter():start(Speck.factory(Speck.LIGHT), Jm.f32(0.2), 3)
	else
		local Camera = J.Camera
		if Camera.main:followTarget() == ch.sprite then
			--clear the follow in this case as the teleport target is going out of vision
			Camera.main:panFollow(nil, 5)
		end
	end
end

--just plays the VFX for teleporting, without any position changes, does re-press cells though
function ScrollOfTeleportation.appearVFX(ch: any)
	local Dungeon = J.Dungeon
	if Dungeon.level.heroFOV[ch.pos] then
		J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
	end

	Dungeon.level:occupyCell(ch)

	if ch.invisible == 0 then
		ch.sprite:alpha(0)
		ch.sprite.parent:add(Class.make(J.AlphaTweener, ch.sprite, 1, Jm.f32(0.4)))
	end

	if Dungeon.level.heroFOV[ch.pos] then
		local Speck = J.Speck
		ch.sprite:emitter():start(Speck.factory(Speck.LIGHT), Jm.f32(0.2), 3)
	end
end

function ScrollOfTeleportation:value(): number
	return if self:isKnown() then 30 * self._quantity else Scroll.value(self)
end

return ScrollOfTeleportation
