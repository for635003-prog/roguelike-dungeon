-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/HallowedGround.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- HallowedTerrain.evolve asks `plants.get(c)` with the terrain value, not the cell, as the original
-- does.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local TargetedClericSpell = J.TargetedClericSpell
local HallowedGround =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.HallowedGround", TargetedClericSpell)

local Blob = J.Blob
local HallowedTerrain =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.HallowedGround$HallowedTerrain", Blob)
HallowedGround.HallowedTerrain = HallowedTerrain

local CounterBuff = J.CounterBuff
local HallowedFurrowTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.HallowedGround$HallowedFurrowTracker",
	CounterBuff
)
HallowedGround.HallowedFurrowTracker = HallowedFurrowTracker

HallowedGround.INSTANCE = Class.make(HallowedGround)

function HallowedGround:icon(): number
	return J.HeroIcon.HALLOWED_GROUND
end

function HallowedGround:chargeUse(_hero: any): number
	return 2
end

function HallowedGround:targetingFlags(): number
	return J.Ballistica.STOP_TARGET
end

function HallowedGround:canCast(hero: any): boolean
	return TargetedClericSpell.canCast(self, hero) and hero:hasTalent(J.Talent.HALLOWED_GROUND)
end

-- private void affectChar(Char ch) of the spell
local function affectCharCast(ch: any)
	local Buff = J.Buff
	local CharSprite = J.CharSprite
	local FloatingText = J.FloatingText
	if ch.alignment == J.Char.Alignment.ALLY then
		if ch == J.Dungeon.hero or ch.HP == ch.HT then
			local barrierToGive = math.min(15, 30 - ch:shielding())
			Buff.affect(ch, J.Barrier):incShield(barrierToGive)
			ch.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(barrierToGive), FloatingText.SHIELDING)
		else
			local barrier = 15 - (ch.HT - ch.HP)
			barrier = math.max(barrier, 0)
			ch.HP += 15 - barrier
			ch.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(15 - barrier), FloatingText.HEALING)
			if barrier > 0 then
				Buff.affect(ch, J.Barrier):incShield(barrier)
				ch.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(barrier), FloatingText.SHIELDING)
			end
		end
	elseif not ch.flying then
		Buff.affect(ch, J.GuidingLight.Illuminated)
		Buff.affect(ch, J.Roots, 2)
	end
end

function HallowedGround:onTargetSelected(tome: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local PathFinder = J.PathFinder
	local GameScene = J.GameScene
	local CellEmitter = J.CellEmitter

	if Dungeon.level.solid[target] or not Dungeon.level.heroFOV[target] then
		J.GLog.w(J.Messages.get(self, "invalid_target"))
		return
	end

	local affected = Class.make(J.ArrayList)

	PathFinder.buildDistanceMap(
		target,
		J.BArray.not_(Dungeon.level.solid, nil),
		hero:pointsInTalent(J.Talent.HALLOWED_GROUND)
	)
	for i = 0, Dungeon.level:length() - 1 do
		if PathFinder.distance[i] ~= Jm.INT_MAX then
			local c = Dungeon.level.map[i]
			if c == Terrain.EMPTY or c == Terrain.EMBERS or c == Terrain.EMPTY_DECO then
				J.Level.set(i, Terrain.GRASS)
				GameScene.updateMap(i)
				CellEmitter.get(i):burst(J.LeafParticle.LEVEL_SPECIFIC, 2)
			end
			GameScene.add(Blob.seed(i, 20, HallowedTerrain))
			CellEmitter.get(i):burst(J.ShaftParticle.FACTORY, 2)

			local ch = J.Actor.findChar(i)
			if ch ~= nil then
				affected:add(ch)
			end
		end
	end

	local ally = J.PowerOfMany.getPoweredAlly()
	if ally ~= nil and ally:buff(J.LifeLinkSpell.LifeLinkSpellBuff) ~= nil then
		if affected:contains(hero) and not affected:contains(ally) then
			affected:add(ally)
		elseif not affected:contains(hero) and affected:contains(ally) then
			affected:add(hero)
		end
	end

	for _, ch in affected do
		affectCharCast(ch)
	end

	J.Sample.INSTANCE:play(J.Assets.Sounds.MELD)
	hero.sprite:zap(target)
	hero:spendAndNext(1)

	self:onSpellCast(tome, hero)
end

function HallowedGround:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local area = 1 + 2 * Dungeon.hero:pointsInTalent(J.Talent.HALLOWED_GROUND)
	return Messages.get(self, "desc", area)
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

-- ---------- HallowedTerrain ----------

-- private void affectChar(Char ch) of the blob
local function affectCharTerrain(ch: any)
	local Buff = J.Buff
	local CharSprite = J.CharSprite
	local FloatingText = J.FloatingText
	if ch.alignment == J.Char.Alignment.ALLY then
		if ch == J.Dungeon.hero or ch.HP == ch.HT then
			Buff.affect(ch, J.Barrier):incShield(1)
			ch.sprite:showStatusWithIcon(CharSprite.POSITIVE, "1", FloatingText.SHIELDING)
		else
			ch.HP += 1
			ch.sprite:showStatusWithIcon(CharSprite.POSITIVE, "1", FloatingText.HEALING)
		end
	elseif not ch.flying and ch:buff(J.Roots) == nil then
		Buff.prolong(ch, J.Cripple, 1)
	end
end

function HallowedTerrain:evolve()
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local Random = J.Random
	local GameScene = J.GameScene
	local CellEmitter = J.CellEmitter

	local cell

	local fire = Dungeon.level.blobs:get(J.Fire)

	local affected = Class.make(J.ArrayList)

	-- on avg, hallowed ground produces 9/17/25 tiles of grass, 100/67/50% of total tiles
	local chance = 10 + 10 * Dungeon.hero:pointsInTalent(J.Talent.HALLOWED_GROUND)

	local area = self.area
	local cur, off = self.cur, self.off
	for i = area.left - 1, area.right do
		for j = area.top - 1, area.bottom do
			cell = i + j * Dungeon.level:width()
			if cur[cell] > 0 then
				--fire destroys hallowed terrain
				if fire ~= nil and fire.volume > 0 and fire.cur[cell] > 0 then
					cur[cell] = 0
					off[cell] = 0
					continue
				end

				local c = Dungeon.level.map[cell]
				if c == Terrain.GRASS and Dungeon.level.plants:get(c) == nil then
					if Random.Int(chance) == 0 then
						local furrow = Dungeon.hero:buff(HallowedFurrowTracker)
						if not J.Regeneration.regenOn() or (furrow ~= nil and furrow:count() > 100) then
							J.Level.set(cell, Terrain.FURROWED_GRASS)
						else
							J.Level.set(cell, Terrain.HIGH_GRASS)
						end
						GameScene.updateMap(cell)
						CellEmitter.get(cell):burst(J.LeafParticle.LEVEL_SPECIFIC, 5)
					end
				elseif c == Terrain.EMPTY or c == Terrain.EMBERS or c == Terrain.EMPTY_DECO then
					J.Level.set(cell, Terrain.GRASS)
					GameScene.updateMap(cell)
					CellEmitter.get(cell):burst(J.LeafParticle.LEVEL_SPECIFIC, 2)
				end

				local ch = J.Actor.findChar(cell)
				if ch ~= nil then
					affected:add(ch)
				end

				off[cell] = cur[cell] - 1
				self.volume += off[cell]
			else
				off[cell] = 0
			end
		end
	end

	--max of 100 turns of grass per hero level before it starts to furrow
	if self.volume > 0 then
		J.Buff.count(Dungeon.hero, HallowedFurrowTracker, 1)
	end

	local ally = J.PowerOfMany.getPoweredAlly()
	if ally ~= nil and ally:buff(J.LifeLinkSpell.LifeLinkSpellBuff) ~= nil then
		if affected:contains(Dungeon.hero) and not affected:contains(ally) then
			affected:add(ally)
		elseif not affected:contains(Dungeon.hero) and affected:contains(ally) then
			affected:add(Dungeon.hero)
		end
	end

	for _, ch in affected do
		affectCharTerrain(ch)
	end
end

function HallowedTerrain:use(emitter: any)
	Blob.use(self, emitter)
	emitter:pour(J.ShaftParticle.FACTORY, 1)
end

function HallowedTerrain:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

-- ---------- HallowedFurrowTracker ----------

function HallowedFurrowTracker:init()
	CounterBuff.init(self)
	self.revivePersists = true
end

return HallowedGround
