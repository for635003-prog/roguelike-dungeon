-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/CrystalSpire.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested SpireSpike. The anonymous Callbacks are functions. Checked
-- against the compiled original by tests/spec/mining_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local CrystalSpire = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.CrystalSpire", Mob)

local ABILITY_CD = 15

function CrystalSpire:init()
	Mob.init(self)
	--this translates to roughly 33/27/23/20/18/16 pickaxe hits at +0/1/2/3/4/5
	self.HT = 300
	self.HP = self.HT
	self.spriteClass = J.CrystalSpireSprite

	self.EXP = 20

	--acts after other mobs, which makes baiting crystal guardians more consistent
	self._actPriority = J.Actor.MOB_PRIO - 1

	self.state = self.PASSIVE

	local Char = J.Char
	self.alignment = Char.Alignment.NEUTRAL

	self._properties:add(Char.Property.IMMOVABLE)
	self._properties:add(Char.Property.BOSS)
	self._properties:add(Char.Property.INORGANIC)
	self._properties:add(Char.Property.STATIC)

	self.abilityCooldown = 0

	self.targetedCells = Class.make(J.ArrayList)

	self.hits = 0

	self.immunities:add(J.Blindness)

	-- the constructor's body
	local CrystalSpireSprite = J.CrystalSpireSprite
	local r = J.Random.Int(3)
	if r == 1 then
		self.spriteClass = CrystalSpireSprite.Green
	elseif r == 2 then
		self.spriteClass = CrystalSpireSprite.Red
	else
		self.spriteClass = CrystalSpireSprite.Blue
	end
end

function CrystalSpire:act(): boolean
	local Dungeon, Terrain, Actor = J.Dungeon, J.Terrain, J.Actor
	local Random, PathFinder = J.Random, J.PathFinder
	local Char = J.Char
	local TICK = Actor.TICK
	--char logic
	if self.fieldOfView == nil or self.fieldOfView.length ~= Dungeon.level:length() then
		self.fieldOfView = J.JArray.new(Dungeon.level:length(), false)
	end
	Dungeon.level:updateFieldOfView(self, self.fieldOfView)

	self:throwItems()

	self.sprite:hideAlert()
	self.sprite:hideLost()

	--mob logic
	self.enemy = Dungeon.hero

	--crystal can still track an invisible hero
	self.enemySeen = self.enemy:isAlive() and self.fieldOfView[self.enemy.pos]
	--end of char/mob logic

	if not self.targetedCells:isEmpty() then
		local cellsToAttack = self.targetedCells:removeAt(0)

		for _, i in cellsToAttack do
			local ch = Actor.findChar(i)
			if Class.isA(ch, CrystalSpire) then
				continue --don't spawn crystals on itself
			end

			J.Level.set(i, Terrain.MINE_CRYSTAL)
			J.GameScene.updateMap(i)

			J.Splash.at(i, 0xFFFFFF, 5)
		end

		for _, i in cellsToAttack do
			local ch = Actor.findChar(i)

			if ch ~= nil and not (Class.isA(ch, J.CrystalWisp) or Class.isA(ch, CrystalSpire)) then
				local dmg = Random.NormalIntRange(6, 15)

				--guardians are hit harder by the attack
				if Class.isA(ch, J.CrystalGuardian) then
					dmg += 12 --18-27 damage
					J.Buff.prolong(ch, J.Cripple, 30)
				elseif ch == Dungeon.hero then
					J.Statistics.questScores[2] -= 100
				end
				ch:damage(dmg, Class.make(CrystalSpire.SpireSpike))

				local movePos = i
				--crystal guardians get knocked away from the hero, others get knocked away from the spire
				if Class.isA(ch, J.CrystalGuardian) then
					for _, j in PathFinder.NEIGHBOURS8 do
						if
							not Dungeon.level.solid[i + j]
							and Actor.findChar(i + j) == nil
							and Dungeon.level:trueDistance(i + j, Dungeon.hero.pos)
								> Dungeon.level:trueDistance(movePos, Dungeon.hero.pos)
						then
							movePos = i + j
						end
					end
				elseif not Char.hasProp(ch, Char.Property.IMMOVABLE) then
					for _, j in PathFinder.NEIGHBOURS8 do
						if
							not Dungeon.level.solid[i + j]
							and Actor.findChar(i + j) == nil
							and Dungeon.level:trueDistance(i + j, self.pos)
								> Dungeon.level:trueDistance(movePos, self.pos)
						then
							movePos = i + j
						end
					end
				end

				if ch:isAlive() then
					if movePos ~= i then
						Actor.add(Class.make(J.Pushing, ch, i, movePos))
						ch.pos = movePos
						Dungeon.level:occupyCell(ch)
					end
				elseif ch == Dungeon.hero then
					local Messages = J.Messages
					J.GLog.n(Messages.capitalize(Messages.get(Char, "kill", self:name())))
					Dungeon.fail(self)
				end
			end
		end

		J.PixelScene.shake(1, f32(0.7))
		J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)

		if not self.targetedCells:isEmpty() then
			for _, i in self.targetedCells:get(0) do
				J.GameScene.targetedCell(i, TICK)
			end
		end
	end

	if self.hits < 3 or not self.enemySeen then
		self:spend(TICK)
		return true
	else
		if self.abilityCooldown <= 0 then
			if Random.Int(2) == 0 then
				self:diamondAOEAttack()
			else
				self:lineAttack()
			end

			local delay = J.GameMath.gate(TICK, Jm.toInt(math.ceil(Dungeon.hero:cooldown())), f32(3 * TICK))

			for _, i in self.targetedCells:get(0) do
				J.GameScene.targetedCell(i, delay)
			end

			self.abilityCooldown = f32(self.abilityCooldown + ABILITY_CD)

			self:spend(delay)
			Dungeon.hero:interrupt()
		else
			self.abilityCooldown = f32(self.abilityCooldown - 1)
			self:spend(TICK)
		end
	end

	return true
end

-- ---------- CrystalSpire.SpireSpike (public static) ----------

local SpireSpike = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.CrystalSpire$SpireSpike")
CrystalSpire.SpireSpike = SpireSpike

-- private ArrayList<Integer> spreadDiamondAOE(ArrayList<Integer> currentCells)
local function spreadDiamondAOE(currentCells: any): any
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local spreadCells = Class.make(J.ArrayList)
	for _, i in currentCells do
		for _, j in J.PathFinder.NEIGHBOURS4 do
			if
				(not Dungeon.level.solid[i + j] or Dungeon.level.map[i + j] == Terrain.MINE_CRYSTAL)
				and not spreadCells:contains(i + j)
				and not currentCells:contains(i + j)
			then
				spreadCells:add(i + j)
			end
		end
	end
	return spreadCells
end

-- private ArrayList<Integer> spreadAOE(ArrayList<Integer> currentCells), unused in the original
function CrystalSpire:spreadAOE(currentCells: any): any
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local spreadCells = Class.make(J.ArrayList)
	for _, i in currentCells do
		for _, j in J.PathFinder.NEIGHBOURS8 do
			if
				(not Dungeon.level.solid[i + j] or Dungeon.level.map[i + j] == Terrain.MINE_CRYSTAL)
				and not spreadCells:contains(i + j)
				and not currentCells:contains(i + j)
			then
				spreadCells:add(i + j)
			end
		end
	end
	return spreadCells
end

-- private void diamondAOEAttack()
function CrystalSpire:diamondAOEAttack()
	local ArrayList = J.ArrayList
	self.targetedCells:clear()

	local aoeCells = Class.make(ArrayList)
	aoeCells:add(J.Dungeon.hero.pos)
	aoeCells:addAll(spreadDiamondAOE(aoeCells))
	self.targetedCells:add(Class.make(ArrayList, aoeCells))

	if self.HP < f32(2 * self.HT / f32(3)) then
		aoeCells:addAll(spreadDiamondAOE(aoeCells))
		self.targetedCells:add(Class.make(ArrayList, aoeCells))
		if self.HP < f32(self.HT / f32(3)) then
			aoeCells:addAll(spreadDiamondAOE(aoeCells))
			self.targetedCells:add(aoeCells)
		end
	end
end

-- private void lineAttack()
function CrystalSpire:lineAttack()
	local Dungeon, Terrain, Ballistica = J.Dungeon, J.Terrain, J.Ballistica
	local ArrayList = J.ArrayList
	self.targetedCells:clear()

	local lineCells = Class.make(ArrayList)
	local aim = Class.make(Ballistica, self.pos, Dungeon.hero.pos, Ballistica.WONT_STOP)
	for _, i in aim:subPath(1, 7) do
		if not Dungeon.level.solid[i] or Dungeon.level.map[i] == Terrain.MINE_CRYSTAL then
			lineCells:add(i)
		else
			break
		end
	end

	self.targetedCells:add(Class.make(ArrayList, lineCells))
	if self.HP < f32(2 * self.HT / f32(3)) then
		lineCells:addAll(spreadDiamondAOE(lineCells))
		self.targetedCells:add(Class.make(ArrayList, lineCells))
		if self.HP < f32(self.HT / f32(3)) then
			lineCells:addAll(spreadDiamondAOE(lineCells))
			self.targetedCells:add(lineCells)
		end
	end
end

function CrystalSpire:beckon(_cell: number)
	--do nothing
end

function CrystalSpire:reset(): boolean
	return true
end

function CrystalSpire:damage(dmg: number, src: any)
	if not Class.isA(src, J.Pickaxe) then
		dmg = 0
	end
	Mob.damage(self, dmg, src)
end

function CrystalSpire:isInvulnerable(effect: any): boolean
	return Mob.isInvulnerable(self, effect) or effect ~= J.Pickaxe
end

function CrystalSpire:add(_buff: any): boolean
	return false --immune to all buffs and debuffs
end

function CrystalSpire:interact(c: any): boolean
	local Dungeon = J.Dungeon
	if c == Dungeon.hero then
		local p = Dungeon.hero.belongings:getItem(J.Pickaxe)

		if p == nil then
			return true
		end

		Dungeon.hero.sprite:attack(self.pos, function()
			local Terrain, Actor, Random, PathFinder = J.Terrain, J.Actor, J.Random, J.PathFinder
			local Sample, Assets, PixelScene, GameScene = J.Sample, J.Assets, J.PixelScene, J.GameScene
			local BossHealthBar, Bestiary, Buff, GLog, Messages =
				J.BossHealthBar, J.Bestiary, J.Buff, J.GLog, J.Messages
			local CrystalGuardian, CrystalWisp = J.CrystalGuardian, J.CrystalWisp
			--does its own special damage calculation that's only influenced by pickaxe level and augment
			--we pretend the spire is the owner here so that properties like hero str or or other equipment do not factor in
			local dmg = p:damageRoll(self)

			self:damage(dmg, p)
			self.abilityCooldown = f32(self.abilityCooldown - f32(dmg / f32(10)))
			self.sprite:bloodBurstA(Dungeon.hero.sprite:center(), dmg)
			self.sprite:flash()

			BossHealthBar.bleed(self.HP <= self.HT // 3)

			if self:isAlive() then
				Sample.INSTANCE:play(Assets.Sounds.SHATTER, 1, Random.Float(f32(1.15), f32(1.25)))
				self.sprite:updateIdle()
			else
				Sample.INSTANCE:play(Assets.Sounds.SHATTER)
				Sample.INSTANCE:playDelayed(Assets.Sounds.ROCKS, f32(0.1))
				PixelScene.shake(3, f32(0.7))
				J.Blacksmith.Quest.beatBoss()

				GameScene.bossSlain()
				J.Game.runOnRenderThread(function()
					local Music = J.Music
					Music.INSTANCE:fadeOut(5, function()
						Music.INSTANCE:end_()
					end)
				end)

				Bestiary.setSeen(CrystalSpire)
				Bestiary.countEncounter(CrystalSpire)

				if self.fieldOfView == nil or self.fieldOfView.length ~= Dungeon.level:length() then
					self.fieldOfView = J.JArray.new(Dungeon.level:length(), false)
					Dungeon.level:updateFieldOfView(self, self.fieldOfView)
				end

				for i = 0, Dungeon.level:length() - 1 do
					if self.fieldOfView[i] and Dungeon.level.map[i] == Terrain.MINE_CRYSTAL then
						J.Level.set(i, Terrain.EMPTY)
						GameScene.updateMap(i)
						J.Splash.at(i, 0xFFFFFF, 5)
					end
				end

				Bestiary.skipCountingEncounters = true
				for _, ch in Actor.chars() do
					if self.fieldOfView[ch.pos] then
						if Class.isA(ch, CrystalGuardian) then
							ch:damage(ch.HT, Class.make(SpireSpike))
						end
						if Class.isA(ch, CrystalWisp) then
							Buff.affect(ch, J.Blindness, 5)
						end
					end
				end
				Bestiary.skipCountingEncounters = false
			end

			self.hits += 1

			if self.hits == 1 then
				GLog.w(Messages.get(CrystalSpire, "warning"))
				PixelScene.shake(1, f32(0.7))
				Sample.INSTANCE:play(Assets.Sounds.MINE)
			elseif self.hits >= 3 then
				if self.hits == 3 then
					Sample.INSTANCE:play(Assets.Sounds.ROCKS)
					PixelScene.shake(3, f32(0.7))
					GLog.n(Messages.get(CrystalSpire, "alert"))
					BossHealthBar.assignBoss(self)

					self.abilityCooldown = 1 --delay first attack by 1 turn
				end

				local affectingGuardians = false
				for _, ch in Actor.chars() do
					if Class.isA(ch, CrystalWisp) then
						if ch.state ~= ch.HUNTING and ch.target ~= self.pos then
							ch:beckon(self.pos)
						end
					elseif Class.isA(ch, CrystalGuardian) then
						if ch.state ~= ch.HUNTING and ch.target ~= self.pos then
							affectingGuardians = true
						end
					end
				end

				--build a pathfind route to the guardians
				-- cripple close sleeping guardians to give more time
				-- haste far awake guardians to punish waking them
				if affectingGuardians then
					local passable = J.JArray.new(Dungeon.level:length(), false)
					for i = 0, Dungeon.level:length() - 1 do
						if Dungeon.level.map[i] == Terrain.MINE_CRYSTAL then
							passable[i] = true
						else
							--grab from tiles themselves, ignore blobs that affect terrain
							passable[i] = bit32.band(Terrain.flags[Dungeon.level.map[i]], Terrain.PASSABLE) ~= 0
						end
					end
					PathFinder.buildDistanceMap(self.pos, passable)

					for _, ch in Actor.chars() do
						if Class.isA(ch, CrystalGuardian) then
							if ch.state == ch.SLEEPING then
								ch:aggro(Dungeon.hero)
								ch:beckon(self.pos)

								--delays sleeping guardians that happen to be near to the crystal
								if PathFinder.distance[ch.pos] < 20 then
									Buff.affect(ch, J.Paralysis, 20 - PathFinder.distance[ch.pos])
								end
							elseif ch.state ~= ch.HUNTING and ch.target ~= self.pos then
								ch:beckon(self.pos)
								-- the spire's own HUNTING, as the original compares
								if ch.state ~= self.HUNTING then
									ch:aggro(Dungeon.hero)
								end

								--speeds up already woken guardians that aren't very close
								if PathFinder.distance[ch.pos] > 8 then
									Buff.affect(
										ch,
										J.Haste,
										math.max(15, Jm.round(f32((PathFinder.distance[ch.pos] - 8) / f32(2))))
									)
								end
							end
						end
					end
				end
			end

			J.Invisibility.dispel(Dungeon.hero)
			Dungeon.hero:spendAndNext(p:delayFactor(self))
		end)
		return false
	end
	return true
end

function CrystalSpire:spawningWeight(): number
	return 0
end

CrystalSpire.SPRITE = "sprite"
CrystalSpire.HITS = "hits"

CrystalSpire.ABILITY_COOLDOWN = "ability_cooldown"
CrystalSpire.TARGETED_CELLS = "targeted_cells"

function CrystalSpire:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(CrystalSpire.SPRITE, self.spriteClass)
	bundle:put(CrystalSpire.HITS, self.hits)

	bundle:put(CrystalSpire.ABILITY_COOLDOWN, self.abilityCooldown)
	for i = 0, self.targetedCells:size() - 1 do
		local bundleArr = J.JArray.new(self.targetedCells:get(i):size(), 0)
		for j = 0, self.targetedCells:get(i):size() - 1 do
			bundleArr[j] = self.targetedCells:get(i):get(j)
		end
		bundle:put(CrystalSpire.TARGETED_CELLS .. i, bundleArr)
	end
end

function CrystalSpire:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.spriteClass = bundle:getClass(CrystalSpire.SPRITE)
	self.hits = bundle:getInt(CrystalSpire.HITS)

	if self.hits >= 3 then
		J.BossHealthBar.assignBoss(self)
	end

	self.abilityCooldown = bundle:getFloat(CrystalSpire.ABILITY_COOLDOWN)
	self.targetedCells:clear()
	local i = 0
	while bundle:contains(CrystalSpire.TARGETED_CELLS .. i) do
		local targets = Class.make(J.ArrayList)
		for _, j in bundle:getIntArray(CrystalSpire.TARGETED_CELLS .. i) do
			targets:add(j)
		end
		self.targetedCells:add(targets)
		i += 1
	end
end

return CrystalSpire
