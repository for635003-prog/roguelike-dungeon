-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/mage/WarpBeacon.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous WndOptions of activate() is a WndOptions with onSelect set on the instance; its body
-- is the local function `onWindowSelect`. WarpBeaconTracker's emitter field `e` keeps its name.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local WarpBeacon =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.mage.WarpBeacon", ArmorAbility)

local Buff = J.Buff
local WarpBeaconTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.mage.WarpBeacon$WarpBeaconTracker", Buff)
WarpBeacon.WarpBeaconTracker = WarpBeaconTracker

function WarpBeacon:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 35
end

function WarpBeacon:targetingPrompt(): string?
	local Dungeon = J.Dungeon
	if Dungeon.hero:buff(WarpBeaconTracker) == nil and Dungeon.hero:hasTalent(J.Talent.REMOTE_BEACON) then
		return J.Messages.get(self, "prompt")
	end
	return ArmorAbility.targetingPrompt(self)
end

function WarpBeacon:targetedPos(_user: any, dst: number): number
	return dst
end

-- the onSelect of the anonymous WndOptions
local function onWindowSelect(self: any, armor: any, hero: any, tracker: any, index: number)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Char = J.Char
	local Talent = J.Talent
	local GLog = J.GLog
	local Messages = J.Messages
	local ScrollOfTeleportation = J.ScrollOfTeleportation

	if index == 0 then
		if tracker.depth ~= Dungeon.depth and not hero:hasTalent(Talent.LONGRANGE_WARP) then
			GLog.w(Messages.get(WarpBeacon, "depths"))
			return
		end

		local chargeNeeded = self:chargeUse(hero)

		if tracker.depth ~= Dungeon.depth then
			chargeNeeded = f32(
				chargeNeeded * f32(f32(1.833) - f32(f32(0.333) * Dungeon.hero:pointsInTalent(Talent.LONGRANGE_WARP)))
			)
		end

		if armor.charge < chargeNeeded then
			GLog.w(Messages.get(J.ClassArmor, "low_charge"))
			return
		end

		armor.charge = f32(armor.charge - chargeNeeded)
		J.Item.updateQuickslot()

		if tracker.depth == Dungeon.depth and tracker.branch == Dungeon.branch then
			local existing = Actor.findChar(tracker.pos)

			if existing ~= nil and existing ~= hero then
				if hero:hasTalent(Talent.TELEFRAG) then
					local heroHP = hero.HP + hero:shielding()
					local heroDmg = 5 * hero:pointsInTalent(Talent.TELEFRAG)
					hero:damage(math.min(heroDmg, heroHP - 1), self)

					local damage = J.Hero.heroDamageIntRange(
						10 * hero:pointsInTalent(Talent.TELEFRAG),
						15 * hero:pointsInTalent(Talent.TELEFRAG)
					)
					existing.sprite:flash()
					existing.sprite:bloodBurstA(existing.sprite:center(), damage)
					existing:damage(damage, self)

					local Sample = J.Sample
					Sample.INSTANCE:play(J.Assets.Sounds.HIT_CRUSH)
					Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)

					--handle rare cases where damage causes char swapping or movement
					if Actor.findChar(existing.pos) ~= existing then
						existing = Actor.findChar(existing.pos)
					end
				end

				if existing ~= nil and existing:isAlive() and existing.pos == tracker.pos then
					local toPush = if Char.hasProp(existing, Char.Property.IMMOVABLE) then hero else existing

					local candidates = Class.make(J.ArrayList)
					for _, n in J.PathFinder.NEIGHBOURS8 do
						local cell = tracker.pos + n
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
						ScrollOfTeleportation.appear(hero, tracker.pos)
						Actor.add(Class.make(J.Pushing, toPush, toPush.pos, candidates:get(0)))

						toPush.pos = candidates:get(0)
						Dungeon.level:occupyCell(toPush)
						hero:next()
					else
						GLog.w(Messages.get(ScrollOfTeleportation, "no_tele"))
					end
				else
					ScrollOfTeleportation.appear(hero, tracker.pos)
				end
			else
				ScrollOfTeleportation.appear(hero, tracker.pos)
			end

			J.Invisibility.dispel()
			Dungeon.observe()
			J.GameScene.updateFog()
			hero:checkVisibleMobs()
			J.AttackIndicator.updateState()
		else
			if not Dungeon.interfloorTeleportAllowed() then
				GLog.w(Messages.get(ScrollOfTeleportation, "no_tele"))
				return
			end

			--transition before dispel, to cancel out trap effects
			J.Level.beforeTransition()
			J.Invisibility.dispel()
			local InterlevelScene = J.InterlevelScene
			InterlevelScene.mode = InterlevelScene.Mode.RETURN
			InterlevelScene.returnDepth = tracker.depth
			InterlevelScene.returnBranch = tracker.branch
			InterlevelScene.returnPos = tracker.pos
			J.Game.switchScene(InterlevelScene)
		end
	elseif index == 1 then
		hero:buff(WarpBeaconTracker):detach()
	end
end

function WarpBeacon:activate(armor: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local GLog = J.GLog

	if hero:buff(WarpBeaconTracker) ~= nil then
		local tracker = hero:buff(WarpBeaconTracker)

		local WndOptions = J.WndOptions
		local wnd = Class.make(
			WndOptions,
			Class.make(J.Image, hero.sprite),
			Messages.titleCase(self:name()),
			Messages.get(WarpBeacon, "window_desc", tracker.depth),
			Messages.get(WarpBeacon, "window_tele"),
			Messages.get(WarpBeacon, "window_clear"),
			Messages.get(WarpBeacon, "window_cancel")
		)
		wnd.onSelect = function(_this: any, index: number)
			onWindowSelect(self, armor, hero, tracker, index)
		end
		J.GameScene.show(wnd)
	else
		if not Dungeon.level.mapped[target] and not Dungeon.level.visited[target] then
			return
		end

		if Dungeon.level:distance(hero.pos, target) > 4 * hero:pointsInTalent(J.Talent.REMOTE_BEACON) then
			GLog.w(Messages.get(WarpBeacon, "too_far"))
			return
		end

		local PathFinder = J.PathFinder
		PathFinder.buildDistanceMap(target, J.BArray.or_(Dungeon.level.passable, Dungeon.level.avoid, nil))
		if
			Dungeon.level.pit[target]
			or (Dungeon.level.solid[target] and not Dungeon.level.passable[target])
			or not (Dungeon.level.passable[target] or Dungeon.level.avoid[target])
			or PathFinder.distance[hero.pos] == Jm.INT_MAX
		then
			GLog.w(Messages.get(WarpBeacon, "invalid_beacon"))
			return
		end

		local tracker = Class.make(WarpBeaconTracker)
		tracker.pos = target
		tracker.depth = Dungeon.depth
		tracker.branch = Dungeon.branch
		tracker:attachTo(hero)

		hero.sprite:operate(target)
		J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
		J.Invisibility.dispel()
		hero:spendAndNext(J.Actor.TICK)
	end
end

-- ---------- WarpBeaconTracker ----------

function WarpBeaconTracker:init()
	Buff.init(self)
	self.revivePersists = true

	self.pos = 0
	self.depth = 0
	self.branch = 0

	self.e = nil
end

function WarpBeaconTracker:fx(on: boolean)
	if on and self.depth == J.Dungeon.depth then
		self.e = J.CellEmitter.center(self.pos)
		self.e:pour(J.MagicMissile.WardParticle.UP, 0.05)
	elseif self.e ~= nil then
		self.e.on = false
	end
end

WarpBeaconTracker.POS = "pos"
WarpBeaconTracker.DEPTH = "depth"
WarpBeaconTracker.BRANCH = "branch"

function WarpBeaconTracker:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(WarpBeaconTracker.POS, self.pos)
	bundle:put(WarpBeaconTracker.DEPTH, self.depth)
	bundle:put(WarpBeaconTracker.BRANCH, self.branch)
end

function WarpBeaconTracker:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.pos = bundle:getInt(WarpBeaconTracker.POS)
	self.depth = bundle:getInt(WarpBeaconTracker.DEPTH)
	self.branch = bundle:getInt(WarpBeaconTracker.BRANCH)
end

function WarpBeacon:icon(): number
	return J.HeroIcon.WARP_BEACON
end

function WarpBeacon:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.TELEFRAG, Talent.REMOTE_BEACON, Talent.LONGRANGE_WARP, Talent.HEROIC_ENERGY)
end

return WarpBeacon
