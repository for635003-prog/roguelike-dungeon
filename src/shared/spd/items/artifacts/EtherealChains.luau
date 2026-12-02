-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/EtherealChains.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- chainsRecharge is a non-static inner class (Artifact.ArtifactBuff).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Artifact = J.Artifact
local EtherealChains = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.EtherealChains", Artifact)

EtherealChains.AC_CAST = "CAST"

-- hero.sprite.parent.add(new Chains(from(), to(), ETHEREAL_CHAIN, callback))
local function chains(hero: any, from: () -> any, to: () -> any, callback: () -> ())
	hero.sprite.parent:add(Class.make(J.Chains, from(), to(), J.Effects.Type.ETHEREAL_CHAIN, callback))
end

function EtherealChains:init()
	Artifact.init(self)
	self._image = J.ItemSpriteSheet.ARTIFACT_CHAINS

	self.levelCap = 5
	self.exp = 0

	self._charge = 5

	self._defaultAction = EtherealChains.AC_CAST
	self.usesTargeting = true

	local chainsItem = self
	local Listener = J.CellSelector.Listener
	local caster = Class.make(Listener)
	caster.onSelect = function(_: any, target: number?)
		chainsItem:onCasterSelect(target)
	end
	caster.prompt = function(_: any): string
		return J.Messages.get(EtherealChains, "prompt")
	end
	self.caster = caster
end

function EtherealChains:actions(hero: any): any
	local actions = Artifact.actions(self, hero)
	if self:isEquipped(hero) and self._charge > 0 and not self.cursed and hero:buff(J.MagicImmune) == nil then
		actions:add(EtherealChains.AC_CAST)
	end
	return actions
end

function EtherealChains:targetingPos(_user: any, dst: number): number
	return dst
end

function EtherealChains:execute(hero: any, action: string?)
	if action == nil then
		Artifact.execute(self, hero)
		return
	end
	Artifact.execute(self, hero, action)

	if hero:buff(J.MagicImmune) ~= nil then
		return
	end

	if action == EtherealChains.AC_CAST then
		local GLog = J.GLog
		local Messages = J.Messages
		J.Item.curUser = hero

		if not self:isEquipped(hero) then
			GLog.i(Messages.get(Artifact, "need_to_equip"))
			self.usesTargeting = false
		elseif self._charge < 1 then
			GLog.i(Messages.get(self, "no_charge"))
			self.usesTargeting = false
		elseif self.cursed then
			GLog.w(Messages.get(self, "cursed"))
			self.usesTargeting = false
		else
			self.usesTargeting = true
			J.GameScene.selectCell(self.caster)
		end
	end
end

function EtherealChains:resetForTrinity(visibleLevel: number)
	Artifact.resetForTrinity(self, visibleLevel)
	self._charge = 5 + (self:level() * 2) --sets charge to soft cap
end

-- caster.onSelect(target)
function EtherealChains:onCasterSelect(target: number?)
	local Dungeon = J.Dungeon
	local curUser = J.Item.curUser
	if target ~= nil and (Dungeon.level.visited[target] or Dungeon.level.mapped[target]) then
		--chains cannot be used to go where it is impossible to walk to
		local PathFinder = J.PathFinder
		PathFinder.buildDistanceMap(target, J.BArray.or_(Dungeon.level.passable, Dungeon.level.avoid, nil))
		if not Class.isA(Dungeon.level, J.MiningLevel) and PathFinder.distance[curUser.pos] == Jm.INT_MAX then
			J.GLog.w(J.Messages.get(EtherealChains, "cant_reach"))
			return
		end

		local Ballistica = J.Ballistica
		local chain = Class.make(Ballistica, curUser.pos, target, Ballistica.STOP_TARGET)

		local Actor = J.Actor
		if Actor.findChar(chain.collisionPos) ~= nil then
			self:chainEnemy(chain, curUser, Actor.findChar(chain.collisionPos))
		else
			self:chainLocation(chain, curUser)
		end
	end
end

--pulls an enemy to a position along the chain's path, as close to the hero as possible
function EtherealChains:chainEnemy(chain: any, hero: any, enemy: any)
	local GLog = J.GLog
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	local Char = J.Char
	local Actor = J.Actor

	if enemy:properties():contains(Char.Property.IMMOVABLE) then
		GLog.w(Messages.get(self, "cant_pull"))
		return
	end

	local bestPos = -1
	for _, i in chain:subPath(1, chain.dist) do
		--prefer to the earliest point on the path
		if
			not Dungeon.level.solid[i]
			and Actor.findChar(i) == nil
			and (not Char.hasProp(enemy, Char.Property.LARGE) or Dungeon.level.openSpace[i])
		then
			bestPos = i
			break
		end
	end

	if bestPos == -1 then
		GLog.i(Messages.get(self, "does_nothing"))
		return
	end

	local pulledPos = bestPos

	local chargeUse = Dungeon.level:distance(enemy.pos, pulledPos)
	if chargeUse > self._charge then
		GLog.w(Messages.get(self, "no_charge"))
		return
	end

	hero:busy()
	self:throwSound()
	J.Sample.INSTANCE:play(J.Assets.Sounds.CHAINS)
	chains(hero, function()
		return hero.sprite:center()
	end, function()
		return enemy.sprite:center()
	end, function()
		J.WandOfBlastWave.pushActor(enemy, enemy.pos, pulledPos, function()
			enemy.pos = pulledPos

			self._charge -= chargeUse
			J.Invisibility.dispel(hero)
			J.Talent.onArtifactUsed(hero)
			J.Item.updateQuickslot()

			Dungeon.level:occupyCell(enemy)
			Dungeon.observe()
			J.GameScene.updateFog()
			hero:spendAndNext(1)

			Artifact.artifactProc(enemy, self:visiblyUpgraded(), chargeUse)
		end)
		hero:next()
	end)
end

--pulls the hero along the chain to the collisionPos, if possible.
function EtherealChains:chainLocation(chain: any, hero: any)
	local GLog = J.GLog
	local Messages = J.Messages
	local Dungeon = J.Dungeon

	--don't pull if rooted
	if hero.rooted then
		J.PixelScene.shake(1, 1)
		GLog.w(Messages.get(EtherealChains, "rooted"))
		return
	end

	--don't pull if the collision spot is in a wall
	if
		Dungeon.level.solid[chain.collisionPos]
		or not (Dungeon.level.passable[chain.collisionPos] or Dungeon.level.avoid[chain.collisionPos])
	then
		GLog.i(Messages.get(self, "inside_wall"))
		return
	end

	--don't pull if there are no solid objects next to the pull location
	local solidFound = false
	for _, i in J.PathFinder.NEIGHBOURS8 do
		if Dungeon.level.solid[chain.collisionPos + i] then
			solidFound = true
			break
		end
	end
	if not solidFound then
		GLog.i(Messages.get(EtherealChains, "nothing_to_grab"))
		return
	end

	local newHeroPos = chain.collisionPos

	local chargeUse = Dungeon.level:distance(hero.pos, newHeroPos)
	if chargeUse > self._charge then
		GLog.w(Messages.get(EtherealChains, "no_charge"))
		return
	end

	hero:busy()
	self:throwSound()
	J.Sample.INSTANCE:play(J.Assets.Sounds.CHAINS)
	chains(hero, function()
		return hero.sprite:center()
	end, function()
		return J.DungeonTilemap.raisedTileCenterToWorld(newHeroPos)
	end, function()
		J.WandOfBlastWave.pushActor(hero, hero.pos, newHeroPos, function()
			hero.pos = newHeroPos

			self._charge -= chargeUse
			J.Invisibility.dispel(hero)
			J.Talent.onArtifactUsed(hero)
			J.Item.updateQuickslot()

			Dungeon.level:occupyCell(hero)
			hero:spendAndNext(1)
			Dungeon.observe()
			J.GameScene.updateFog()
		end)
		hero:next()
	end)
end

function EtherealChains:passiveBuff(): any
	return Class.make(EtherealChains.chainsRecharge, self)
end

function EtherealChains:charge(target: any, amount: number)
	if self.cursed or target:buff(J.MagicImmune) ~= nil then
		return
	end
	local chargeTarget = 5 + (self:level() * 2)
	if self._charge < chargeTarget * 2 then
		self.partialCharge = f32(self.partialCharge + f32(f32(0.5) * amount))
		while self.partialCharge >= 1 do
			self.partialCharge = f32(self.partialCharge - 1)
			self._charge += 1
			J.Item.updateQuickslot()
		end
	end
end

function EtherealChains:desc(): string
	local Messages = J.Messages
	local desc = Artifact.desc(self)

	if self:isEquipped(J.Dungeon.hero) then
		desc ..= "\n\n"
		if self.cursed then
			desc ..= Messages.get(self, "desc_cursed")
		else
			desc ..= Messages.get(self, "desc_equipped")
		end
	end
	return desc
end

-- ---------- chainsRecharge ----------

local ArtifactBuff = Artifact.ArtifactBuff
local chainsRecharge = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.EtherealChains$chainsRecharge", ArtifactBuff)
)
EtherealChains.chainsRecharge = chainsRecharge

function chainsRecharge:act(): boolean
	local c = self._artifact
	local chargeTarget = 5 + (c:level() * 2)
	if
		c._charge < chargeTarget
		and not c.cursed
		and self.target:buff(J.MagicImmune) == nil
		and J.Regeneration.regenOn()
	then
		--gains a charge in 40 - 2*missingCharge turns
		local chargeGain = f32(1 / f32(40 - f32((chargeTarget - c._charge) * 2)))
		chargeGain = f32(chargeGain * Artifact.rechargeSpeedMultiplier(self.target))
		c.partialCharge = f32(c.partialCharge + chargeGain)
	elseif c.cursed and J.Random.Int(100) == 0 then
		J.Buff.prolong(self.target, J.Cripple, 10)
	end

	while c.partialCharge >= 1 do
		c.partialCharge = f32(c.partialCharge - 1)
		c._charge += 1
	end

	J.Item.updateQuickslot()

	self:spend(J.Actor.TICK)

	return true
end

function chainsRecharge:gainExp(levelPortion: number)
	local c = self._artifact
	if c.cursed or self.target:buff(J.MagicImmune) ~= nil or levelPortion == 0 then
		return
	end

	c.exp += Jm.round(f32(levelPortion * 100))

	--past the soft charge cap, gaining  charge from leveling is slowed.
	if c._charge > 5 + (c:level() * 2) then
		levelPortion = f32(levelPortion * f32(f32(5 + f32(c:level() * 2)) / c._charge))
	end
	c.partialCharge = f32(c.partialCharge + f32(levelPortion * 6))

	if c.exp > 100 + c:level() * 100 and c:level() < c.levelCap then
		c.exp -= 100 + c:level() * 100
		J.GLog.p(J.Messages.get(self, "levelup"))
		J.Catalog.countUses(EtherealChains, 2)
		c:upgrade()
	end
end

return EtherealChains
