-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/WandOfRegrowth.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private chargeLimit(heroLvl) and chargeLimit(heroLvl, wndLvl) are one method: no wand level
-- is level(). Lotus's private setLevel is called by the wand, as the outer class may.
-- GameScene.add(Mob) puts the lotus on the level (and adds its sprite and actor when a scene is
-- up): without GameScene, Dungeon.level.mobs.add.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Wand = J.Wand
local WandOfRegrowth = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfRegrowth", Wand)

local Plant = J.Plant
local Dewcatcher = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfRegrowth$Dewcatcher", Plant)
WandOfRegrowth.Dewcatcher = Dewcatcher
local DewcatcherSeed =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfRegrowth$Dewcatcher$Seed", Plant.Seed)
Dewcatcher.Seed = DewcatcherSeed

local Seedpod = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfRegrowth$Seedpod", Plant)
WandOfRegrowth.Seedpod = Seedpod
local SeedpodSeed =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfRegrowth$Seedpod$Seed", Plant.Seed)
Seedpod.Seed = SeedpodSeed

local NPC = J.NPC
local Lotus = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfRegrowth$Lotus", NPC)
WandOfRegrowth.Lotus = Lotus

-- GameScene.add(mob)
local function addMob(mob: any)
	J.GameScene.add(mob)
end

function WandOfRegrowth:init()
	Wand.init(self)
	self._image = J.ItemSpriteSheet.WAND_REGROWTH

	--only used for targeting, actual projectile logic is Ballistica.STOP_SOLID
	self._collisionProperties = J.Ballistica.WONT_STOP

	self.totChrgUsed = 0
	self.chargesOverLimit = 0

	self.cone = nil
	self.target = 0
end

function WandOfRegrowth:tryToZap(owner: any, target: number): boolean
	if Wand.tryToZap(self, owner, target) then
		self.target = target
		return true
	else
		return false
	end
end

local function grows(terr: number): boolean
	local Terrain = J.Terrain
	return terr == Terrain.EMPTY
		or terr == Terrain.EMBERS
		or terr == Terrain.EMPTY_DECO
		or terr == Terrain.GRASS
		or terr == Terrain.HIGH_GRASS
		or terr == Terrain.FURROWED_GRASS
end

function WandOfRegrowth:onZap(bolt: any)
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local Terrain = J.Terrain
	local Level = J.Level
	local Actor = J.Actor
	local Random = J.Random
	local GameScene = J.GameScene

	local cells = Class.make(J.ArrayList, self.cone.cells)

	local furrowedChance = 0
	if self.totChrgUsed >= self:chargeLimit(Dungeon.hero.lvl) then
		furrowedChance = f32((self.chargesOverLimit + 1) / f32(5))
	end

	local chrgUsed = self:chargesPerCast()
	local grassToPlace = Jm.round(f32(f32(f32(3.67) + f32(self:buffedLvl() / f32(3))) * chrgUsed))

	--ignore cells which can't have anything grow in them.
	local i = 0
	while i < cells:size() do
		local cell = cells:get(i)
		local terr = level.map[cell]
		-- selene: allow(if_same_then_else)
		if not grows(terr) then
			cells:removeAt(i)
		elseif J.Char.hasProp(Actor.findChar(cell), J.Char.Property.IMMOVABLE) then
			cells:removeAt(i)
		elseif level.plants:get(cell) ~= nil then
			cells:removeAt(i)
		else
			if terr ~= Terrain.HIGH_GRASS and terr ~= Terrain.FURROWED_GRASS then
				Level.set(cell, Terrain.GRASS)
				GameScene.updateMap(cell)
			end
			local ch = Actor.findChar(cell)
			if ch ~= nil then
				if Class.isA(ch, J.DwarfKing) then
					J.Statistics.qualifiedForBossChallengeBadge = false
				end
				self:wandProc(ch, self:chargesPerCast())
				J.Buff.prolong(ch, J.Roots, f32(4 * chrgUsed))
			end
			i += 1
		end
	end

	Random.shuffleList(cells)

	if self:chargesPerCast() >= 3 then
		local l = Class.make(Lotus)
		l:setLevel(self:buffedLvl())
		if cells:contains(self.target) and Actor.findChar(self.target) == nil then
			cells:remove(self.target)
			l.pos = self.target
			addMob(l)
		else
			for k = bolt.path:size() - 1, 0, -1 do
				local c = bolt.path:get(k)
				if cells:contains(c) and Actor.findChar(c) == nil then
					cells:remove(c)
					l.pos = c
					addMob(l)
					break
				end
			end
		end
	end

	--places grass along center of cone
	for _, cell in bolt.path do
		if grassToPlace > 0 and cells:contains(cell) then
			if Random.Float() > furrowedChance then
				Level.set(cell, Terrain.HIGH_GRASS)
			else
				Level.set(cell, Terrain.FURROWED_GRASS)
			end
			GameScene.updateMap(cell)
			grassToPlace -= 1
			--moves cell to the back
			cells:remove(cell)
			cells:add(cell)
		end
	end

	if not cells:isEmpty() and Random.Float() > furrowedChance and (Random.Int(6) < chrgUsed) then -- 16%/33%/50% chance to spawn a seed pod or dewcatcher
		local cell = cells:removeAt(0)
		level:plant(if Random.Int(2) == 0 then Class.make(SeedpodSeed) else Class.make(DewcatcherSeed), cell)
	end

	if not cells:isEmpty() and Random.Float() > furrowedChance and (Random.Int(3) < chrgUsed) then -- 33%/66%/100% chance to spawn a plant
		local cell = cells:removeAt(0)
		local Generator = J.Generator
		level:plant(Generator.randomUsingDefaults(Generator.Category.SEED), cell)
	end

	for _, cell in cells do
		if grassToPlace <= 0 or bolt.path:contains(cell) then
			break
		end

		if level.map[cell] == Terrain.HIGH_GRASS then
			continue
		end

		if Random.Float() > furrowedChance then
			Level.set(cell, Terrain.HIGH_GRASS)
		else
			Level.set(cell, Terrain.FURROWED_GRASS)
		end
		GameScene.updateMap(cell)
		grassToPlace -= 1
	end

	if self.totChrgUsed < self:chargeLimit(Dungeon.hero.lvl) then
		self.chargesOverLimit = 0
		self.totChrgUsed += chrgUsed
		if self.totChrgUsed > self:chargeLimit(Dungeon.hero.lvl) then
			self.chargesOverLimit = self.totChrgUsed - self:chargeLimit(Dungeon.hero.lvl)
			self.totChrgUsed = self:chargeLimit(Dungeon.hero.lvl)
		end
	else
		self.chargesOverLimit += chrgUsed
	end
end

-- chargeLimit(heroLvl) and chargeLimit(heroLvl, wndLvl)
function WandOfRegrowth:chargeLimit(heroLvl: number, wndLvl: number?): number
	if wndLvl == nil then
		return self:chargeLimit(heroLvl, self:level())
	end
	if wndLvl >= 10 then
		return Jm.INT_MAX
	else
		--20 charges at base, plus:
		--2/3.1/4.2/5.5/6.8/8.4/10.4/13.2/18.0/30.8/inf. charges per hero level, at wand level:
		--0/1  /2  /3  /4  /5  /6   /7   /8   /9   /10
		return Jm.round(f32(20 + f32(heroLvl * (2 + wndLvl) * f32(1 + Jm.idiv(wndLvl, 50 - 5 * wndLvl)))))
	end
end

function WandOfRegrowth:onHit(staff: any, attacker: any, defender: any, damage: number)
	local Terrain = J.Terrain
	local map = J.Dungeon.level.map
	--like pre-nerf vampiric enchantment, except with herbal healing buff, only in grass
	local grass = false
	local terr = map[attacker.pos]
	if terr == Terrain.GRASS or terr == Terrain.HIGH_GRASS or terr == Terrain.FURROWED_GRASS then
		grass = true
	end
	terr = map[defender.pos]
	if terr == Terrain.GRASS or terr == Terrain.HIGH_GRASS or terr == Terrain.FURROWED_GRASS then
		grass = true
	end

	if grass then
		local level = math.max(0, staff:buffedLvl())

		-- lvl 0 - 16%
		-- lvl 1 - 21%
		-- lvl 2 - 25%
		local healing = Jm.round(f32(f32(f32(damage * f32(level + 2)) / f32(level + 6)) / 2))
		healing = Jm.round(f32(healing * Wand.procChanceMultiplier(attacker)))
		J.Buff.affect(attacker, J.Sungrass.Health):boost(healing)
	end
end

function WandOfRegrowth:fx(bolt: any, callback: () -> ())
	local Ballistica = J.Ballistica
	local curUser = J.Item.curUser

	-- 4/6/8 distance
	local maxDist = 2 + 2 * self:chargesPerCast()

	self.cone = Class.make(
		J.ConeAOE,
		bolt,
		maxDist,
		20 + 10 * self:chargesPerCast(),
		bit32.bor(Ballistica.STOP_SOLID, Ballistica.STOP_TARGET)
	)

	local MagicMissile = J.MagicMissile
	--cast to cells at the tip, rather than all cells, better performance.
	local longestRay = nil
	for _, ray in self.cone.outerRays do
		if longestRay == nil or ray.dist > longestRay.dist then
			longestRay = ray
		end
		curUser.sprite.parent
			:recycle(MagicMissile)
			:reset(MagicMissile.FOLIAGE_CONE, curUser.sprite, ray.path:get(ray.dist), nil)
	end

	--final zap at half distance of the longest ray, for timing of the actual wand effect
	MagicMissile.boltFromChar(
		curUser.sprite.parent,
		MagicMissile.FOLIAGE_CONE,
		curUser.sprite,
		longestRay.path:get(longestRay.dist // 2),
		callback
	)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function WandOfRegrowth:chargesPerCast(): number
	local WildMagicTracker = J.WildMagic.WildMagicTracker
	if
		self.cursed
		or (
			self.charger ~= nil
			and self.charger.target ~= nil
			and WildMagicTracker ~= nil
			and self.charger.target:buff(WildMagicTracker) ~= nil
		)
	then
		return 1
	end
	--consumes 30% of current charges, rounded up, with a min of 1 and a max of 3.
	return Jm.toInt(J.GameMath.gate(1, math.ceil(f32(self.curCharges * f32(0.3))), 3))
end

function WandOfRegrowth:statsDesc(): string
	local Messages = J.Messages
	local desc = Messages.get(self, "stats_desc", self:chargesPerCast())
	if self:isIdentified() then
		local chargeLeft = self:chargeLimit(J.Dungeon.hero.lvl) - self.totChrgUsed
		if chargeLeft < 10000 then
			desc ..= " " .. Messages.get(self, "degradation", math.max(chargeLeft, 0))
		end
	end
	return desc
end

function WandOfRegrowth:upgradeStat1(level: number): string?
	return J.Messages.decimalFormat("#.##", f32(3 + f32((2 + level) / f32(3))))
end

function WandOfRegrowth:upgradeStat2(level: number): string?
	if level >= 10 then
		return "∞"
	else
		return tostring(self:chargeLimit(J.Dungeon.hero.lvl, level))
	end
end

function WandOfRegrowth:staffFx(particle: any)
	particle:color(J.ColorMath.random(0x004400, 0x88CC44))
	particle.am = 1
	particle:setLifespan(1)
	particle:setSize(1, f32(1.5))
	particle:shuffleXY(f32(0.5))
	local dst = J.Random.Float(11)
	particle.x = f32(particle.x - dst)
	particle.y = f32(particle.y + dst)
end

local TOTAL = "totChrgUsed"
local OVER = "chargesOverLimit"

function WandOfRegrowth:storeInBundle(bundle: any)
	Wand.storeInBundle(self, bundle)
	bundle:put(TOTAL, self.totChrgUsed)
	bundle:put(OVER, self.chargesOverLimit)
end

function WandOfRegrowth:restoreFromBundle(bundle: any)
	Wand.restoreFromBundle(self, bundle)
	self.totChrgUsed = bundle:getInt(TOTAL)
	self.chargesOverLimit = bundle:getInt(OVER)
end

-- the passable neighbours of a plant that are neither the entrance nor the exit
local function dropCandidates(pos: number): any
	local level = J.Dungeon.level
	local candidates = Class.make(J.ArrayList)
	for _, i in J.PathFinder.NEIGHBOURS8 do
		if level.passable[pos + i] and pos + i ~= level:entrance() and pos + i ~= level:exit() then
			candidates:add(pos + i)
		end
	end
	return candidates
end

-- ---------- Dewcatcher ----------

function Dewcatcher:init()
	Plant.init(self)
	self.image = 13
end

function Dewcatcher:activate(_ch: any)
	local Random = J.Random
	local level = J.Dungeon.level
	local pos = self.pos

	local nDrops = Random.NormalIntRange(3, 6)

	local candidates = dropCandidates(pos)

	local i = 0
	while i < nDrops and not candidates:isEmpty() do
		local c = Random.element(candidates)
		if level.heaps:get(c) == nil then
			level:drop(Class.make(J.Dewdrop), c).sprite:drop(pos)
		else
			level:drop(Class.make(J.Dewdrop), c).sprite:drop(c)
		end
		candidates:remove(c)
		i += 1
	end
end

--seed is never dropped, only care about plant class
function DewcatcherSeed:init()
	Plant.Seed.init(self)
	self.plantClass = Dewcatcher
end

-- ---------- Seedpod ----------

function Seedpod:init()
	Plant.init(self)
	self.image = 14
end

function Seedpod:activate(_ch: any)
	local Random = J.Random
	local Generator = J.Generator
	local level = J.Dungeon.level
	local pos = self.pos

	local nSeeds = Random.NormalIntRange(2, 4)

	local candidates = dropCandidates(pos)

	local i = 0
	while i < nSeeds and not candidates:isEmpty() do
		local c = Random.element(candidates)
		level:drop(Generator.randomUsingDefaults(Generator.Category.SEED), c).sprite:drop(pos)
		candidates:remove(c)
		i += 1
	end
end

--seed is never dropped, only care about plant class
function SeedpodSeed:init()
	Plant.Seed.init(self)
	self.plantClass = Seedpod
end

-- ---------- Lotus ----------

function Lotus:init()
	NPC.init(self)
	local Char = J.Char
	self.alignment = Char.Alignment.NEUTRAL
	self._properties:add(Char.Property.IMMOVABLE)
	self._properties:add(Char.Property.STATIC)

	self.spriteClass = J.LotusSprite

	self.viewDistance = 1

	self.wandLvl = 0

	self.immunities:add(J.Doom)
end

function Lotus:setLevel(lvl: number)
	self.wandLvl = lvl
	self.HT = 25 + 3 * lvl
	self.HP = self.HT
end

function Lotus:inRange(pos: number): boolean
	return J.Dungeon.level:trueDistance(self.pos, pos) <= self.wandLvl
end

function Lotus:seedPreservation(): number
	return math.min(1, f32(f32(0.40) + f32(f32(0.04) * self.wandLvl)))
end

function Lotus:canInteract(_c: any): boolean
	return false
end

function Lotus:act(): boolean
	NPC.act(self)

	self.HP -= 1
	if self.HP <= 0 then
		self:destroy()
		self.sprite:die()
	end

	return true
end

function Lotus:damage(_dmg: number, _src: any)
	--do nothing
end

function Lotus:add(_buff: any): boolean
	return false
end

function Lotus:destroy()
	NPC.destroy(self)
	J.Dungeon.observe()
	J.GameScene.updateFog(self.pos, self.viewDistance + 1)
end

function Lotus:isInvulnerable(_effect: any): boolean
	return true
end

function Lotus:description(): string
	local Messages = J.Messages
	local desc = Messages.get(self, "desc")
	if J.Actor.chars():contains(self) then
		local preservation = Jm.round(f32(self:seedPreservation() * 100))
		desc ..= "\n\n" .. Messages.get(self, "wand_info", self.wandLvl, preservation, preservation)
	end
	return desc
end

local WAND_LVL = "wand_lvl"

function Lotus:storeInBundle(bundle: any)
	NPC.storeInBundle(self, bundle)
	bundle:put(WAND_LVL, self.wandLvl)
end

function Lotus:restoreFromBundle(bundle: any)
	NPC.restoreFromBundle(self, bundle)
	self.wandLvl = bundle:getInt(WAND_LVL)
end

return WandOfRegrowth
