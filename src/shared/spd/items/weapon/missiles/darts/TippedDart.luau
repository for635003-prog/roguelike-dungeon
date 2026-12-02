-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/darts/TippedDart.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static map `types` (seed class to dart class) names the subclasses, so it is
-- `TippedDart.types()`, filled on first use (docs/PORTING.md section 9), as Potion.colors() is.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Dart = J.Dart
local TippedDart = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.TippedDart", Dart)

TippedDart.AC_CLEAN = "CLEAN"

function TippedDart:init()
	Dart.init(self)
	self.tier = 2
	self.baseUses = 1

	self.useRoundingInDurabilityCalc = false
end

function TippedDart:actions(hero: any): any
	local actions = Dart.actions(self, hero)
	actions:remove(Dart.AC_TIP)
	actions:add(TippedDart.AC_CLEAN)
	return actions
end

function TippedDart:execute(hero: any, action: string?)
	Dart.execute(self, hero, action)
	if action == TippedDart.AC_CLEAN then
		local Messages = J.Messages
		local options: { string }
		if self:quantity() > 1 then
			options = {
				Messages.get(self, "clean_all"),
				Messages.get(self, "clean_one"),
				Messages.get(self, "cancel"),
			}
		else
			options = {
				Messages.get(self, "clean_one"),
				Messages.get(self, "cancel"),
			}
		end

		local WndOptions = J.WndOptions
		local wnd = Class.make(
			WndOptions,
			Class.make(J.ItemSprite, self),
			Messages.titleCase(self:name()),
			Messages.get(self, "clean_desc"),
			table.unpack(options)
		)
		wnd.onSelect = function(_this: any, index: number)
			if index == 0 then
				self:detachAll(hero.belongings.backpack)
				Class.make(Dart):quantity(self._quantity):collect()

				hero:spend(1)
				hero:busy()
				hero.sprite:operate(hero.pos)
			elseif index == 1 and self:quantity() > 1 then
				self:detach(hero.belongings.backpack)
				if not Class.make(Dart):quantity(1):collect() then
					J.Dungeon.level:drop(Class.make(Dart):quantity(1), hero.pos).sprite:drop()
				end
				--reset durability if there are darts left in the stack
				self.durability = J.MissileWeapon.MAX_DURABILITY

				hero:spend(1)
				hero:busy()
				hero.sprite:operate(hero.pos)
			end
		end
		J.GameScene.show(wnd)
	end
end

--the cell the last dart hit (the original's private static targetPos)
local targetPos = -1

--exact same damage as regular darts, despite being higher tier.
function TippedDart:rangedHit(enemy: any, cell: number)
	targetPos = cell
	Dart.rangedHit(self, enemy, cell)

	--need to spawn a dart
	if self.durability <= 0 and not self.spawnedForEffect then
		--attempt to stick the dart to the enemy, just drop it if we can't.
		local d = Class.make(Dart)
		d:quantity(1)
		J.Catalog.countUse(Class.of(self))
		if self.sticky and enemy ~= nil and enemy:isAlive() and enemy.alignment ~= J.Char.Alignment.ALLY then
			local p = J.Buff.affect(enemy, J.PinCushion)
			if p.target == enemy then
				p:stick(d)
				return
			end
		end
		J.Dungeon.level:drop(d, enemy.pos).sprite:drop()
	end
end

--the number of regular darts lost due to merge being called
TippedDart.lostDarts = 0

function TippedDart:merge(other: any): any
	local total = self:quantity() + other:quantity()
	Dart.merge(self, other)
	local extra = total - self:quantity()
	--need to spawn waste tipped darts as regular darts
	if extra > 0 then
		TippedDart.lostDarts += extra
	end
	return self
end

-- durabilityPerUse() and durabilityPerUse(level)
function TippedDart:durabilityPerUse(level: number?): number
	if level == nil then
		return Dart.durabilityPerUse(self)
	end
	local use = Dart.durabilityPerUse(self, level)

	local Dungeon = J.Dungeon
	local MAX_DURABILITY = J.MissileWeapon.MAX_DURABILITY
	if Dungeon.hero ~= nil then
		use = f32(use / (1 + Dungeon.hero:pointsInTalent(J.Talent.DURABLE_TIPS)))
		--checks both destination and source position
		local lotusPreserve = 0
		local Lotus = J.WandOfRegrowth.Lotus
		local Actor = J.Actor
		if targetPos ~= -1 then
			for _, ch in Actor.chars() do
				if Class.isA(ch, Lotus) then
					local l = ch
					if l:inRange(targetPos) then
						lotusPreserve = math.max(lotusPreserve, l:seedPreservation())
					end
				end
			end
			targetPos = -1
		end
		local curUser = J.Item.curUser
		local p = if curUser == nil then Dungeon.hero.pos else curUser.pos
		for _, ch in Actor.chars() do
			if Class.isA(ch, Lotus) then
				local l = ch
				if l:inRange(p) then
					lotusPreserve = math.max(lotusPreserve, l:seedPreservation())
				end
			end
		end
		use = f32(use * f32(1 - lotusPreserve))
	end

	local usages = Jm.round(f32(MAX_DURABILITY / use))

	--grants 3+lvl extra uses with charged shot
	local bow = Dart.bow
	if bow ~= nil and Dungeon.hero ~= nil and Dungeon.hero:buff(J.Crossbow.ChargedShot) ~= nil then
		usages += 3 + bow:buffedLvl()
	end

	--at 100 uses, items just last forever.
	if usages >= 100 then
		return 0
	end

	--add a tiny amount to account for rounding error for calculations like 1/3
	return f32(f32(MAX_DURABILITY / usages) + f32(0.001))
end

function TippedDart:value(): number
	--value of regular dart plus half of the seed
	return Jm.round(f32(f32(7.5) * self._quantity))
end

local types: any = nil

-- the static LinkedHashMap `types`: seed class to tipped dart class
function TippedDart.types(): any
	if types == nil then
		local map = Class.make(J.LinkedHashMap)
		map:put(J.Rotberry.Seed, J.RotDart)
		map:put(J.Sungrass.Seed, J.HealingDart)
		map:put(J.Fadeleaf.Seed, J.DisplacingDart)
		map:put(J.Icecap.Seed, J.ChillingDart)
		map:put(J.Firebloom.Seed, J.IncendiaryDart)
		map:put(J.Sorrowmoss.Seed, J.PoisonDart)
		map:put(J.Swiftthistle.Seed, J.AdrenalineDart)
		map:put(J.Blindweed.Seed, J.BlindingDart)
		map:put(J.Stormvine.Seed, J.ShockingDart)
		map:put(J.Earthroot.Seed, J.ParalyticDart)
		map:put(J.Mageroyal.Seed, J.CleansingDart)
		map:put(J.Starflower.Seed, J.HolyDart)
		types = map
	end
	return types
end

function TippedDart.getTipped(s: any, quantity: number): any
	return J.Item.newInstance(TippedDart.types():get(Class.of(s))):quantity(quantity)
end

function TippedDart.randomTipped(quantity: number): any
	local Generator = J.Generator
	local s
	repeat
		s = Generator.randomUsingDefaults(Generator.Category.SEED)
	until TippedDart.types():containsKey(Class.of(s))

	return TippedDart.getTipped(s, quantity)
end

return TippedDart
