-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/spells/BeaconOfReturning.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous WndOptions of onCast is a WndOptions made with its onSelect assigned, as Armor's
-- seal transfer window. The private static WHITE glowing is made on first use (`white()`): made at
-- load it would load the sprites with the spell.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Spell = J.Spell
local BeaconOfReturning = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.BeaconOfReturning", Spell)

local OUT_QUANTITY = 5

function BeaconOfReturning:init()
	Spell.init(self)
	self._image = J.ItemSpriteSheet.RETURN_BEACON

	self.talentChance = f32(1 / OUT_QUANTITY)

	--This class has a variety of code for compat with pre-v3.3.0 saves
	--Previously the destination was an item property, but in 3.3.0 this was changed to use a buff

	self.returnDepth = -1
	self.returnBranch = 0
	self.returnPos = 0
end

function BeaconOfReturning:onCast(hero: any)
	local tracker = hero:buff(BeaconOfReturning.BeaconTracker)

	if tracker == nil and self.returnDepth == -1 then
		self:setBeacon(hero)
	else
		local Messages = J.Messages
		local WndOptions = J.WndOptions
		local wnd = Class.make(
			WndOptions,
			Class.make(J.ItemSprite, self),
			Messages.titleCase(self:name()),
			Messages.get(BeaconOfReturning, "wnd_body"),
			Messages.get(BeaconOfReturning, "wnd_set"),
			Messages.get(BeaconOfReturning, "wnd_return")
		)
		wnd.onSelect = function(_this: any, index: number)
			if index == 0 then
				self:setBeacon(hero)
			elseif index == 1 then
				self:returnBeacon(hero)
			end
		end
		J.GameScene.show(wnd)
	end
end

--we reset return depth when beacons are dropped to prevent
--having two stacks of beacons with different return locations

function BeaconOfReturning:onThrow(cell: number)
	if self.returnDepth ~= -1 then
		local Dungeon = J.Dungeon
		if Dungeon.hero.belongings:getItem(Class.of(self)) == nil then
			local Notes = J.Notes
			Notes.remove(Notes.Landmark.BEACON_LOCATION, self.returnDepth)
		end
		self.returnDepth = -1
	end
	Spell.onThrow(self, cell)
end

function BeaconOfReturning:doDrop(hero: any)
	if self.returnDepth ~= -1 then
		local Notes = J.Notes
		Notes.remove(Notes.Landmark.BEACON_LOCATION, self.returnDepth)
		self.returnDepth = -1
	end
	Spell.doDrop(self, hero)
end

function BeaconOfReturning:setBeacon(hero: any)
	local Notes = J.Notes
	local Dungeon = J.Dungeon
	local BeaconTracker = BeaconOfReturning.BeaconTracker
	if self.returnDepth ~= -1 then
		Notes.remove(Notes.Landmark.BEACON_LOCATION, self.returnDepth)
	end
	if hero:buff(BeaconTracker) ~= nil then
		Notes.remove(Notes.Landmark.BEACON_LOCATION, hero:buff(BeaconTracker).returnDepth)
	end

	local tracker = J.Buff.affect(hero, BeaconTracker)
	tracker.returnDepth = Dungeon.depth
	tracker.returnBranch = Dungeon.branch
	tracker.returnPos = hero.pos

	Notes.add(Notes.Landmark.BEACON_LOCATION, tracker.returnDepth)

	hero:spend(1)
	hero:busy()

	J.GLog.i(J.Messages.get(self, "set"))

	hero.sprite:operate(hero.pos)
	J.Sample.INSTANCE:play(J.Assets.Sounds.BEACON)
	J.Item.updateQuickslot()
end

function BeaconOfReturning:returnBeacon(hero: any)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Char = J.Char
	local GLog = J.GLog
	local Messages = J.Messages
	local Notes = J.Notes
	local ScrollOfTeleportation = J.ScrollOfTeleportation
	local BeaconTracker = BeaconOfReturning.BeaconTracker

	local tracker = hero:buff(BeaconTracker)

	if tracker == nil then
		if self.returnDepth == -1 then
			return
		end
		tracker = Class.make(BeaconTracker)
		tracker.returnDepth = self.returnDepth
		tracker.returnBranch = self.returnBranch
		tracker.returnPos = self.returnPos
	end

	if tracker.returnDepth == Dungeon.depth and tracker.returnBranch == Dungeon.branch then
		local existing = Actor.findChar(tracker.returnPos)
		if existing ~= nil and existing ~= hero then
			local toPush = if Char.hasProp(existing, Char.Property.IMMOVABLE) then hero else existing

			local candidates = Class.make(J.ArrayList)
			for _, n in J.PathFinder.NEIGHBOURS8 do
				local cell = tracker.returnPos + n
				if
					not Dungeon.level.solid[cell]
					and Actor.findChar(cell) == nil
					and (not Char.hasProp(toPush, Char.Property.LARGE) or Dungeon.level.openSpace[cell])
				then
					candidates:add(cell)
				end
			end
			J.Random.shuffleList(candidates)

			if not candidates:isEmpty() then
				if toPush == hero then
					tracker.returnPos = candidates:get(0)
				else
					Actor.add(Class.make(J.Pushing, toPush, toPush.pos, candidates:get(0)))
					toPush.pos = candidates:get(0)
					Dungeon.level:occupyCell(toPush)
				end
			else
				GLog.w(Messages.get(ScrollOfTeleportation, "no_tele"))
				return
			end
		end

		if ScrollOfTeleportation.teleportToLocation(hero, tracker.returnPos) then
			hero:spendAndNext(1)
		else
			return
		end
	else
		if not Dungeon.interfloorTeleportAllowed() then
			GLog.w(Messages.get(self, "preventing"))
			return
		end

		--cannot return to mining or vault level
		if tracker.returnDepth >= 11 and tracker.returnDepth <= 19 and tracker.returnBranch == 1 then
			GLog.w(Messages.get(ScrollOfTeleportation, "no_tele"))
			return
		end

		J.Level.beforeTransition()
		J.Invisibility.dispel()
		local InterlevelScene = J.InterlevelScene
		InterlevelScene.mode = InterlevelScene.Mode.RETURN
		InterlevelScene.returnDepth = tracker.returnDepth
		InterlevelScene.returnBranch = tracker.returnBranch
		InterlevelScene.returnPos = tracker.returnPos
		J.Game.switchScene(InterlevelScene)
	end
	if self._quantity == 1 then
		Notes.remove(Notes.Landmark.BEACON_LOCATION, tracker.returnDepth)
		if tracker.target ~= nil then
			tracker:detach()
		end
	end
	self:detach(hero.belongings.backpack)
	J.Catalog.countUse(Class.of(self))
	if J.Random.Float() < self.talentChance then
		local curUser = J.Item.curUser
		J.Talent.onScrollUsed(curUser, curUser.pos, self.talentFactor, Class.of(self))
	end
end

function BeaconOfReturning:desc(): string
	local Dungeon = J.Dungeon
	local desc = Spell.desc(self)
	if Dungeon.hero ~= nil then
		local tracker = Dungeon.hero:buff(BeaconOfReturning.BeaconTracker)
		if tracker ~= nil then
			desc ..= "\n\n" .. J.Messages.get(self, "desc_set", tracker.returnDepth)
		elseif self.returnDepth ~= -1 then
			desc ..= "\n\n" .. J.Messages.get(self, "desc_set", self.returnDepth)
		end
	end
	return desc
end

local WHITE: any = nil
local function white(): any
	if WHITE == nil then
		WHITE = Class.make(J.ItemSprite.Glowing, 0xFFFFFF)
	end
	return WHITE
end

function BeaconOfReturning:glowing(): any
	local Dungeon = J.Dungeon
	if
		Dungeon.hero ~= nil
		and Dungeon.hero.belongings:contains(self)
		and Dungeon.hero:buff(BeaconOfReturning.BeaconTracker) ~= nil
	then
		return white()
	else
		return nil
	end
end

local DEPTH = "depth"
local BRANCH = "branch"
local POS = "pos"

function BeaconOfReturning:storeInBundle(bundle: any)
	Spell.storeInBundle(self, bundle)
	bundle:put(DEPTH, self.returnDepth)
	bundle:put(BRANCH, self.returnBranch)
	if self.returnDepth ~= -1 then
		bundle:put(POS, self.returnPos)
	end
end

function BeaconOfReturning:restoreFromBundle(bundle: any)
	Spell.restoreFromBundle(self, bundle)
	self.returnDepth = bundle:getInt(DEPTH)
	self.returnBranch = bundle:getInt(BRANCH)
	self.returnPos = bundle:getInt(POS)
end

function BeaconOfReturning:value(): number
	return Jm.toInt(f32(60 * f32(self._quantity / OUT_QUANTITY)))
end

function BeaconOfReturning:energyVal(): number
	return Jm.toInt(f32(12 * f32(self._quantity / OUT_QUANTITY)))
end

-- ---------- BeaconOfReturning.Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.BeaconOfReturning$Recipe", SimpleRecipe)
BeaconOfReturning.Recipe = Recipe
Recipe.OUT_QUANTITY = OUT_QUANTITY

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.ScrollOfPassage)
	self.inQuantity = J.JArray.of(1)

	self._cost = 12

	self.output = BeaconOfReturning
	self.outQuantity = OUT_QUANTITY
end

-- ---------- BeaconTracker ----------

local Buff = J.Buff
local BeaconTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.BeaconOfReturning$BeaconTracker", Buff)
BeaconOfReturning.BeaconTracker = BeaconTracker

function BeaconTracker:init()
	Buff.init(self)
	self.revivePersists = true

	self.returnDepth = -1
	self.returnBranch = 0
	self.returnPos = 0
end

function BeaconTracker:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(DEPTH, self.returnDepth)
	bundle:put(BRANCH, self.returnBranch)
	if self.returnDepth ~= -1 then
		bundle:put(POS, self.returnPos)
	end
end

function BeaconTracker:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.returnDepth = bundle:getInt(DEPTH)
	self.returnBranch = bundle:getInt(BRANCH)
	self.returnPos = bundle:getInt(POS)
end

return BeaconOfReturning
