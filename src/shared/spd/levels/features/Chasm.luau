-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/features/Chasm.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous WndOptions of heroJump is a WndOptions with its update, hide and onSelect assigned
-- on the instance (docs/PORTING.md section 3); its private field `elapsed` is a local of the
-- callback. The private static heroPos is a local.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Chasm = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.features.Chasm")
Class.implements(Chasm, J.Hero.Doom)

Chasm.jumpConfirmed = false
local heroPos = 0

function Chasm.heroJump(hero: any)
	heroPos = hero.pos
	J.Game.runOnRenderThread(function()
		local Dungeon = J.Dungeon
		local Messages = J.Messages
		local Game = J.Game
		local WndOptions = J.WndOptions

		local wnd = Class.make(
			WndOptions,
			Class.make(J.Image, Dungeon.level:tilesTex(), 176, 16, 16, 16),
			Messages.get(Chasm, "chasm"),
			Messages.get(Chasm, "jump"),
			Messages.get(Chasm, "yes"),
			Messages.get(Chasm, "no")
		)

		local elapsed = 0

		wnd.update = function(self)
			WndOptions.update(self)
			elapsed = f32(elapsed + Game.elapsed)
		end

		wnd.hide = function(self)
			if elapsed > f32(0.2) then
				WndOptions.hide(self)
			end
		end

		wnd.onSelect = function(_self, index: number)
			if index == 0 and elapsed > f32(0.2) then
				if Dungeon.hero.pos == heroPos then
					Chasm.jumpConfirmed = true
					hero:resume()
				end
			end
		end

		J.GameScene.show(wnd)
	end)
end

function Chasm.heroFall(pos: number)
	local Dungeon = J.Dungeon

	Chasm.jumpConfirmed = false

	J.Sample.INSTANCE:play(J.Assets.Sounds.FALLING)

	J.Level.beforeTransition()

	if Dungeon.hero:isAlive() then
		Dungeon.hero:interrupt()
		local InterlevelScene = J.InterlevelScene
		InterlevelScene.mode = InterlevelScene.Mode.FALL
		if Class.isA(Dungeon.level, J.RegularLevel) and Class.isA(Dungeon.level:room(pos), J.WeakFloorRoom) then
			InterlevelScene.fallIntoPit = true
			J.Notes.remove(J.Notes.Landmark.DISTANT_WELL)
		else
			InterlevelScene.fallIntoPit = false
		end
		J.Game.switchScene(InterlevelScene)
	else
		Dungeon.hero.sprite.visible = false
	end
end

function Chasm:onDeath()
	J.Badges.validateDeathFromFalling()

	J.Dungeon.fail(Chasm)
	J.GLog.n(J.Messages.get(Chasm, "ondeath"))
end

function Chasm.heroLand()
	local Dungeon = J.Dungeon
	local Buff = J.Buff

	local hero = Dungeon.hero

	local b = hero:buff(J.ElixirOfFeatherFall.FeatherBuff)

	if b ~= nil then
		local Speck = J.Speck
		hero.sprite:emitter():burst(Speck.factory(Speck.JET), 20)
		b:processFall()
		return
	end

	J.PixelScene.shake(4, 1)

	Dungeon.level:occupyCell(hero)
	Buff.prolong(hero, J.Cripple, J.Cripple.DURATION)

	--The lower the hero's HP, the more bleed and the less upfront damage.
	--Hero has a 50% chance to bleed out at 66% HP, and begins to risk instant-death at 25%
	Buff.affect(hero, J.Bleeding):set(Jm.round(f32(hero.HT / f32(6 + f32(6 * f32(hero.HP / hero.HT))))), Chasm)
	hero:damage(
		math.max(Jm.idiv(hero.HP, 2), J.Random.NormalIntRange(Jm.idiv(hero.HP, 2), Jm.idiv(hero.HT, 4))),
		Class.make(Chasm)
	)
end

function Chasm.mobFall(mob: any)
	if mob:isAlive() then
		local Trap = J.Trap
		J.Buff.prolong(mob, Trap.HazardAssistTracker, Trap.HazardAssistTracker.DURATION)
		mob:die(Chasm)
	end

	if mob.sprite ~= nil then
		mob.sprite:fall()
	end
end

local Buff = J.Buff
Chasm.Falling = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.features.Chasm$Falling", Buff)
local Falling = Chasm.Falling

function Falling:init()
	Buff.init(self)
	self._actPriority = Buff.VFX_PRIO
end

function Falling:act(): boolean
	Chasm.heroLand()
	self:detach()
	return true
end

return Chasm
