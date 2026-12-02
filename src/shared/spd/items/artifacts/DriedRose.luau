-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/DriedRose.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- roseRecharge is a non-static inner class (Artifact.ArtifactBuff); Petal, GhostHero and
-- GhostHero.NoRoseDamage are static. GhostHero's methods `weapon()` and `armor()` read the rose's
-- fields, which keep their names.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Artifact = J.Artifact
local DriedRose = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.DriedRose", Artifact)

DriedRose.AC_SUMMON = "SUMMON"
DriedRose.AC_DIRECT = "DIRECT"
DriedRose.AC_OUTFIT = "OUTFIT"

function DriedRose:init()
	Artifact.init(self)
	self._image = J.ItemSpriteSheet.ARTIFACT_ROSE1

	self.levelCap = 10

	self._charge = 100
	self.chargeCap = 100

	self._defaultAction = DriedRose.AC_SUMMON

	self.talkedTo = false
	self.firstSummon = false

	self.ghost = nil
	self.ghostID = 0

	self.weapon = nil
	self.armor = nil

	self.droppedPetals = 0

	local rose = self
	local Listener = J.CellSelector.Listener
	local director = Class.make(Listener)
	director.onSelect = function(_: any, cell: number?)
		if cell == nil then
			return
		end

		J.Sample.INSTANCE:play(J.Assets.Sounds.GHOST)

		rose.ghost:directTocell(cell)
	end
	director.prompt = function(_: any): string
		return '"' .. J.Messages.get(DriedRose.GhostHero, "direct_prompt") .. '"'
	end
	self.ghostDirector = director
end

function DriedRose:actions(hero: any): any
	local actions = Artifact.actions(self, hero)
	if not J.Ghost.Quest.completed() then
		return actions
	end
	if
		self:isEquipped(hero)
		and self._charge == self.chargeCap
		and not self.cursed
		and hero:buff(J.MagicImmune) == nil
		and self.ghostID == 0
	then
		actions:add(DriedRose.AC_SUMMON)
	end
	if self.ghostID ~= 0 then
		actions:add(DriedRose.AC_DIRECT)
	end
	--cannot outfit a rose that's cursed, unIDed, or in the vault to prevent smuggling exploits
	if self:isIdentified() and not self.cursed and not Class.isA(J.Dungeon.level, J.VaultLevel) then
		actions:add(DriedRose.AC_OUTFIT)
	end

	return actions
end

function DriedRose:defaultAction(): string?
	if self.ghost ~= nil then
		return DriedRose.AC_DIRECT
	else
		return DriedRose.AC_SUMMON
	end
end

function DriedRose:execute(hero: any, action: string?)
	if action == nil then
		Artifact.execute(self, hero)
		return
	end
	Artifact.execute(self, hero, action)

	local Dungeon = J.Dungeon
	local GLog = J.GLog
	local Messages = J.Messages
	if action == DriedRose.AC_SUMMON then
		if hero:buff(J.MagicImmune) ~= nil then
			return
		end

		if not J.Ghost.Quest.completed() then
			J.GameScene.show(Class.make(J.WndUseItem, nil, self))
		elseif self.ghost ~= nil then
			GLog.i(Messages.get(self, "spawned"))
		elseif not self:isEquipped(hero) then
			GLog.i(Messages.get(Artifact, "need_to_equip"))
		elseif self._charge ~= self.chargeCap then
			GLog.i(Messages.get(self, "no_charge"))
		elseif self.cursed then
			GLog.i(Messages.get(self, "cursed"))
		else
			local Actor = J.Actor
			local NEIGHBOURS8 = J.PathFinder.NEIGHBOURS8
			local spawnPoints = Class.make(J.ArrayList)
			for i = 0, NEIGHBOURS8.length - 1 do
				local p = hero.pos + NEIGHBOURS8[i]
				if Actor.findChar(p) == nil and (Dungeon.level.passable[p] or Dungeon.level.avoid[p]) then
					spawnPoints:add(p)
				end
			end

			if spawnPoints:size() > 0 then
				self.ghost = Class.make(DriedRose.GhostHero, self)
				self.ghostID = self.ghost:id()
				self.ghost.pos = J.Random.element(spawnPoints)

				J.GameScene.add(self.ghost, 1)
				Dungeon.level:occupyCell(self.ghost)

				local CellEmitter = J.CellEmitter
				local Speck = J.Speck
				CellEmitter.get(self.ghost.pos):start(J.ShaftParticle.FACTORY, f32(0.3), 4)
				CellEmitter.get(self.ghost.pos):start(Speck.factory(Speck.LIGHT), f32(0.2), 3)

				hero:spend(1)
				hero:busy()
				hero.sprite:operate(hero.pos)

				if not self.firstSummon then
					self.ghost:yell(Messages.get(DriedRose.GhostHero, "hello", Messages.titleCase(Dungeon.hero:name())))
					J.Sample.INSTANCE:play(J.Assets.Sounds.GHOST)
					self.firstSummon = true
				else
					if J.BossHealthBar.isAssigned() then
						self.ghost:sayBoss()
					else
						self.ghost:sayAppeared()
					end
				end

				J.Invisibility.dispel(hero)
				J.Talent.onArtifactUsed(hero)
				self._charge = 0
				self.partialCharge = 0
				J.Item.updateQuickslot()
			else
				GLog.i(Messages.get(self, "no_space"))
			end
		end
	elseif action == DriedRose.AC_DIRECT then
		if self.ghost == nil and self.ghostID ~= 0 then
			self:findGhost()
		end
		if self.ghost ~= nil and self.ghost ~= J.Stasis.getStasisAlly() then
			J.GameScene.selectCell(self.ghostDirector)
		end
	elseif action == DriedRose.AC_OUTFIT then
		J.GameScene.show(Class.make(DriedRose.wndGhostHero(), self))
	end
end

function DriedRose:findGhost()
	local a = J.Actor.findById(self.ghostID)
	if a ~= nil then
		if not Class.isA(a, DriedRose.GhostHero) then
			J.Jm.throw("ClassCastException", tostring(Class.of(a)))
		end
		self.ghost = a
	else
		if Class.isA(J.Stasis.getStasisAlly(), DriedRose.GhostHero) then
			self.ghost = J.Stasis.getStasisAlly()
			self.ghostID = self.ghost:id()
		else
			self.ghostID = 0
		end
	end
end

function DriedRose:ghostStrength(): number
	return 13 + self:level() // 2
end

function DriedRose:desc(): string
	local Messages = J.Messages
	if not J.Ghost.Quest.completed() then
		local scene = J.ShatteredPixelDungeon.scene()
		if Class.isA(scene, J.GameScene) or Class.isA(scene, J.AlchemyScene) then
			return Messages.get(self, "desc_no_quest")
		end
	end

	local desc = Artifact.desc(self)

	if self:isEquipped(J.Dungeon.hero) then
		if not self.cursed then
			if self:level() < self.levelCap then
				desc ..= "\n\n" .. Messages.get(self, "desc_hint")
			end
		else
			desc ..= "\n\n" .. Messages.get(self, "desc_cursed")
		end
	end

	if self.weapon ~= nil or self.armor ~= nil then
		desc ..= "\n"

		if self.weapon ~= nil then
			desc ..= "\n" .. Messages.get(self, "desc_weapon", Messages.titleCase(self.weapon:title()))
		end

		if self.armor ~= nil then
			desc ..= "\n" .. Messages.get(self, "desc_armor", Messages.titleCase(self.armor:title()))
		end

		desc ..= "\n" .. Messages.get(self, "desc_strength", self:ghostStrength())
	end

	return desc
end

function DriedRose:value(): number
	if self.weapon ~= nil then
		return -1
	end
	if self.armor ~= nil then
		return -1
	end
	return Artifact.value(self)
end

function DriedRose:status(): string?
	if self.ghost == nil and self.ghostID ~= 0 then
		local ok, err = pcall(function()
			self:findGhost()
		end)
		if not ok then
			if Jm.catches(err, "ClassCastException") then
				if J.Game.reportException then
					J.Game.reportException(err)
				end
				self.ghostID = 0
			else
				error(err, 0)
			end
		end
	end
	if self.ghost == nil then
		return Artifact.status(self)
	else
		return Jm.idiv(self.ghost.HP * 100, self.ghost.HT) .. "%"
	end
end

function DriedRose:passiveBuff(): any
	return Class.make(DriedRose.roseRecharge, self)
end

function DriedRose:charge(target: any, amount: number)
	if self.cursed or target:buff(J.MagicImmune) ~= nil then
		return
	end

	if self.ghost == nil then
		if self._charge < self.chargeCap then
			self.partialCharge = f32(self.partialCharge + f32(4 * amount))
			while self.partialCharge >= 1 do
				self._charge += 1
				self.partialCharge = f32(self.partialCharge - 1)
			end
			if self._charge >= self.chargeCap then
				self._charge = self.chargeCap
				self.partialCharge = 0
				J.GLog.p(J.Messages.get(DriedRose, "charged"))
			end
			J.Item.updateQuickslot()
		end
	elseif self.ghost.HP < self.ghost.HT then
		local heal = Jm.round(f32(f32(1 + f32(self:level() / 3)) * amount))
		self.ghost.HP = math.min(self.ghost.HT, self.ghost.HP + heal)
		if self.ghost.sprite ~= nil then
			self.ghost.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(heal), J.FloatingText.HEALING)
		end
		J.Item.updateQuickslot()
	end
end

function DriedRose:upgrade(n: any?): any
	if n ~= nil then
		return Artifact.upgrade(self, n)
	end
	local ISS = J.ItemSpriteSheet
	if self:level() >= 9 then
		self._image = ISS.ARTIFACT_ROSE3
	elseif self:level() >= 4 then
		self._image = ISS.ARTIFACT_ROSE2
	end

	--For upgrade transferring via well of transmutation
	self.droppedPetals = math.max(self:level(), self.droppedPetals)

	if self.ghost ~= nil then
		self.ghost:updateRose()
		self.ghost.HP = math.min(self.ghost.HP + 8, self.ghost.HT)
	end

	return Artifact.upgrade(self)
end

function DriedRose:ghostWeapon(): any
	return self.weapon
end

function DriedRose:ghostArmor(): any
	return self.armor
end

local TALKEDTO = "talkedto"
local FIRSTSUMMON = "firstsummon"
local GHOSTID = "ghostID"
local PETALS = "petals"

local WEAPON = "weapon"
local ARMOR = "armor"

function DriedRose:storeInBundle(bundle: any)
	Artifact.storeInBundle(self, bundle)

	bundle:put(TALKEDTO, self.talkedTo)
	bundle:put(FIRSTSUMMON, self.firstSummon)
	bundle:put(GHOSTID, self.ghostID)
	bundle:put(PETALS, self.droppedPetals)

	if self.weapon ~= nil then
		bundle:put(WEAPON, self.weapon)
	end
	if self.armor ~= nil then
		bundle:put(ARMOR, self.armor)
	end
end

function DriedRose:restoreFromBundle(bundle: any)
	Artifact.restoreFromBundle(self, bundle)

	self.talkedTo = bundle:getBoolean(TALKEDTO)
	self.firstSummon = bundle:getBoolean(FIRSTSUMMON)
	self.ghostID = bundle:getInt(GHOSTID)
	self.droppedPetals = bundle:getInt(PETALS)

	if bundle:contains(WEAPON) then
		self.weapon = bundle:get(WEAPON)
	end
	if bundle:contains(ARMOR) then
		self.armor = bundle:get(ARMOR)
	end
end

-- ---------- roseRecharge ----------

local ArtifactBuff = Artifact.ArtifactBuff
local roseRecharge = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.DriedRose$roseRecharge", ArtifactBuff)
)
DriedRose.roseRecharge = roseRecharge

function roseRecharge:act(): boolean
	local rose = self._artifact
	local target = self.target
	self:spend(J.Actor.TICK)

	if rose.ghost == nil and rose.ghostID ~= 0 then
		rose:findGhost()
	end

	if rose.ghost ~= nil and not rose.ghost:isAlive() then
		rose.ghost = nil
	end

	--rose does not charge while ghost hero is alive
	if rose.ghost ~= nil and not rose.cursed and target:buff(J.MagicImmune) == nil then
		local ghost = rose.ghost
		--heals to full over 500 turns
		if ghost.HP < ghost.HT and J.Regeneration.regenOn() then
			rose.partialCharge =
				f32(rose.partialCharge + f32(f32(ghost.HT / f32(500)) * Artifact.rechargeSpeedMultiplier(target)))
			J.Item.updateQuickslot()

			while rose.partialCharge > 1 do
				ghost.HP += 1
				rose.partialCharge = f32(rose.partialCharge - 1)
				if ghost.HP == ghost.HT then
					rose.partialCharge = 0
				end
			end
		else
			rose.partialCharge = 0
		end

		return true
	end

	if
		rose._charge < rose.chargeCap
		and not rose.cursed
		and target:buff(J.MagicImmune) == nil
		and J.Regeneration.regenOn()
	then
		--500 turns to a full charge
		rose.partialCharge = f32(rose.partialCharge + f32(f32(1 / f32(5)) * Artifact.rechargeSpeedMultiplier(target)))
		while rose.partialCharge > 1 do
			rose._charge += 1
			rose.partialCharge = f32(rose.partialCharge - 1)
			if rose._charge == rose.chargeCap then
				rose.partialCharge = 0
				J.GLog.p(J.Messages.get(DriedRose, "charged"))
			end
		end
	elseif rose.cursed and J.Random.Int(100) == 0 then
		local Actor = J.Actor
		local Dungeon = J.Dungeon
		local NEIGHBOURS8 = J.PathFinder.NEIGHBOURS8
		local spawnPoints = Class.make(J.ArrayList)

		for i = 0, NEIGHBOURS8.length - 1 do
			local p = target.pos + NEIGHBOURS8[i]
			if Actor.findChar(p) == nil and (Dungeon.level.passable[p] or Dungeon.level.avoid[p]) then
				spawnPoints:add(p)
			end
		end

		if spawnPoints:size() > 0 then
			J.Wraith.spawnAt(J.Random.element(spawnPoints), J.Wraith)
			J.Sample.INSTANCE:play(J.Assets.Sounds.CURSED)
		end
	end

	J.Item.updateQuickslot()

	return true
end

-- ---------- Petal ----------

local Item = J.Item
local Petal = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.DriedRose$Petal", Item)
DriedRose.Petal = Petal

function Petal:init()
	Item.init(self)
	self.stackable = true
	self.dropsDownHeap = true

	self._image = J.ItemSpriteSheet.PETAL
end

function Petal:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end
	local GLog = J.GLog
	local Messages = J.Messages
	J.Catalog.setSeen(Class.of(self))
	J.Statistics.itemTypesDiscovered:add(Class.of(self))
	local rose = hero.belongings:getItem(DriedRose)

	if rose == nil then
		GLog.w(Messages.get(self, "no_rose"))
		return false
	end
	if rose:level() >= rose.levelCap then
		GLog.i(Messages.get(self, "no_room"))
		hero:spendAndNext(self:pickupDelay())
		return true
	else
		rose:upgrade()
		J.Catalog.countUse(Class.of(rose))
		if rose:level() == rose.levelCap then
			GLog.p(Messages.get(self, "maxlevel"))
		else
			GLog.i(Messages.get(self, "levelup"))
		end

		J.Sample.INSTANCE:play(J.Assets.Sounds.DEWDROP)
		J.GameScene.pickUp(self, pos)
		hero:spendAndNext(self:pickupDelay())
		return true
	end
end

function Petal:isUpgradable(): boolean
	return false
end

function Petal:isIdentified(): boolean
	return true
end

-- ---------- GhostHero ----------

local DirectableAlly = J.DirectableAlly
local GhostHero =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.DriedRose$GhostHero", DirectableAlly)
DriedRose.GhostHero = GhostHero

local NoRoseDamage =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.DriedRose$GhostHero$NoRoseDamage")
GhostHero.NoRoseDamage = NoRoseDamage

-- new GhostHero() and new GhostHero(rose)
function GhostHero:init(rose: any?)
	DirectableAlly.init(self)
	local Property = J.Char.Property
	self.spriteClass = J.GhostSprite

	self.flying = true

	self.state = self.HUNTING

	self._properties:add(Property.UNDEAD)
	self._properties:add(Property.INORGANIC)

	self.rose = nil

	self.immunities:add(J.CorrosiveGas)
	self.immunities:add(J.Burning)
	self.immunities:add(J.ScrollOfRetribution)
	self.immunities:add(J.ScrollOfPsionicBlast)
	self.immunities:add(J.AllyBuff)

	-- the constructor's body
	if rose ~= nil then
		self.rose = rose
		self:updateRose()
		self.HP = self.HT
	end
end

function GhostHero:defendPos(cell: number)
	self:yell(J.Messages.get(self, "directed_position_" .. J.Random.IntRange(1, 5)))
	DirectableAlly.defendPos(self, cell)
end

function GhostHero:followHero()
	self:yell(J.Messages.get(self, "directed_follow_" .. J.Random.IntRange(1, 5)))
	DirectableAlly.followHero(self)
end

function GhostHero:targetChar(ch: any)
	self:yell(J.Messages.get(self, "directed_attack_" .. J.Random.IntRange(1, 5)))
	DirectableAlly.targetChar(self, ch)
end

function GhostHero:updateRose()
	local Dungeon = J.Dungeon
	if self.rose == nil then
		self.rose = Dungeon.hero.belongings:getItem(DriedRose)
		if self.rose ~= nil then
			self.rose.ghost = self
			self.rose.ghostID = self:id()
		end
	end

	--same dodge as the hero
	self._defenseSkill = (Dungeon.hero.lvl + 4)
	if self.rose == nil then
		return
	end
	self.HT = 40 + 10 * self.rose:level()
end

function GhostHero:weapon(): any
	if self.rose ~= nil then
		return self.rose.weapon
	else
		return nil
	end
end

function GhostHero:armor(): any
	if self.rose ~= nil then
		return self.rose.armor
	else
		return nil
	end
end

function GhostHero:act(): boolean
	local Dungeon = J.Dungeon
	self:updateRose()
	if self.rose == nil or not self.rose:isEquipped(Dungeon.hero) or Dungeon.hero:buff(J.MagicImmune) ~= nil then
		self:damage(1, Class.make(NoRoseDamage))
	end

	if not self:isAlive() then
		return true
	end
	return DirectableAlly.act(self)
end

function GhostHero:attackSkill(target: any): number
	--same accuracy as the hero.
	local acc = J.Dungeon.hero.lvl + 9

	if self:weapon() ~= nil then
		-- an int *= float: the product is cast back to int
		acc = Jm.toInt(f32(acc * self:weapon():accuracyFactor(self, target)))
	end

	return acc
end

function GhostHero:attackDelay(): number
	local delay = DirectableAlly.attackDelay(self)
	if self:weapon() ~= nil then
		delay = f32(delay * self:weapon():delayFactor(self))
	end
	return delay
end

function GhostHero:canAttack(enemy: any): boolean
	return DirectableAlly.canAttack(self, enemy) or (self:weapon() ~= nil and self:weapon():canReach(self, enemy.pos))
end

function GhostHero:damageRoll(): number
	local Random = J.Random
	local dmg = 0
	if self:weapon() ~= nil then
		dmg += self:weapon():damageRoll(self)
		if self.rose ~= nil then
			local excessStr = self.rose:ghostStrength() - self:weapon():STRReq()
			if excessStr > 0 then
				dmg += Random.NormalIntRange(0, excessStr)
			end
		end
	elseif self.rose ~= nil then
		--1-5 to 1-10
		dmg += Random.NormalIntRange(1, self.rose:ghostStrength() - 8)
	end

	return dmg
end

function GhostHero:attackProc(enemy: any, damage: number): number
	local Dungeon = J.Dungeon
	damage = DirectableAlly.attackProc(self, enemy, damage)

	if self:weapon() ~= nil then
		damage = self:weapon():proc(self, enemy, damage)
		if not enemy:isAlive() and enemy == Dungeon.hero then
			Dungeon.fail(self)
			J.GLog.n(J.Messages.capitalize(J.Messages.get(J.Char, "kill", self:name())))
		end
	end

	return damage
end

function GhostHero:defenseProc(enemy: any, damage: number): number
	if self:armor() ~= nil then
		damage = self:armor():proc(enemy, self, damage)
	end
	return DirectableAlly.defenseProc(self, enemy, damage)
end

function GhostHero:damage(dmg: number, src: any)
	DirectableAlly.damage(self, dmg, src)

	--for the rose status indicator
	J.Item.updateQuickslot()
end

function GhostHero:speed(): number
	local speed = DirectableAlly.speed(self)

	--moves 2 tiles at a time when returning to the hero
	if
		self.state == self.WANDERING
		and self.defendingPos == -1
		and J.Dungeon.level:distance(self.pos, J.Dungeon.hero.pos) > 1
	then
		speed = f32(speed * 2)
	end

	return speed
end

function GhostHero:defenseSkill(enemy: any): number
	local defense = DirectableAlly.defenseSkill(self, enemy)

	if defense ~= 0 and self:armor() ~= nil then
		defense = Jm.round(self:armor():evasionFactor(self, defense))
	end

	return defense
end

function GhostHero:drRoll(): number
	local Random = J.Random
	local dr = DirectableAlly.drRoll(self)
	if self:armor() ~= nil then
		dr += Random.NormalIntRange(self:armor():DRMin(), self:armor():DRMax())
	end
	if self:weapon() ~= nil then
		dr += Random.NormalIntRange(0, self:weapon():defenseFactor(self))
	end
	return dr
end

function GhostHero:glyphLevel(cls: any): number
	if self:armor() ~= nil and self:armor():hasGlyph(cls, self) then
		return math.max(DirectableAlly.glyphLevel(self, cls), self:armor():buffedLvl())
	else
		return DirectableAlly.glyphLevel(self, cls)
	end
end

function GhostHero:interact(c: any): boolean
	self:updateRose()
	if c == J.Dungeon.hero and self.rose ~= nil and not self.rose.talkedTo then
		self.rose.talkedTo = true
		J.Game.runOnRenderThread(function()
			J.GameScene.show(Class.make(J.WndQuest, self, J.Messages.get(self, "introduce")))
		end)
		return true
	else
		return DirectableAlly.interact(self, c)
	end
end

function GhostHero:die(cause: any)
	self:sayDefeated()
	DirectableAlly.die(self, cause)
end

function GhostHero:destroy()
	self:updateRose()
	--TODO stasis?
	if self.rose ~= nil then
		self.rose.ghost = nil
		self.rose._charge = 0
		self.rose.partialCharge = 0
		self.rose.ghostID = -1
	end
	DirectableAlly.destroy(self)
end

local function sampleGhost()
	J.Sample.INSTANCE:play(J.Assets.Sounds.GHOST)
end

function GhostHero:sayAppeared()
	local Dungeon = J.Dungeon
	local Random = J.Random
	local Messages = J.Messages
	if Dungeon.hero:buff(J.AscensionChallenge) ~= nil then
		self:yell(Messages.get(self, "dialogue_ascension_" .. Random.IntRange(1, 6)))
	else
		local depth = (Dungeon.depth - 1) // 5

		--only some lines are said on the first floor of a depth
		local variant = if Dungeon.depth % 5 == 1 then Random.IntRange(1, 3) else Random.IntRange(1, 6)

		if depth == 0 then
			self:yell(Messages.get(self, "dialogue_sewers_" .. variant))
		elseif depth == 1 then
			self:yell(Messages.get(self, "dialogue_prison_" .. variant))
		elseif depth == 2 then
			self:yell(Messages.get(self, "dialogue_caves_" .. variant))
		elseif depth == 3 then
			self:yell(Messages.get(self, "dialogue_city_" .. variant))
		else
			self:yell(Messages.get(self, "dialogue_halls_" .. variant))
		end
	end
	if Class.isA(J.ShatteredPixelDungeon.scene(), J.GameScene) then
		sampleGhost()
	end
end

function GhostHero:sayBoss()
	local Random = J.Random
	local Messages = J.Messages
	local depth = (J.Dungeon.depth - 1) // 5

	if depth == 0 then
		self:yell(Messages.get(self, "seen_goo_" .. Random.IntRange(1, 3)))
	elseif depth == 1 then
		self:yell(Messages.get(self, "seen_tengu_" .. Random.IntRange(1, 3)))
	elseif depth == 2 then
		self:yell(Messages.get(self, "seen_dm300_" .. Random.IntRange(1, 3)))
	elseif depth == 3 then
		self:yell(Messages.get(self, "seen_king_" .. Random.IntRange(1, 3)))
	else
		self:yell(Messages.get(self, "seen_yog_" .. Random.IntRange(1, 3)))
	end
	sampleGhost()
end

function GhostHero:sayDefeated()
	local Random = J.Random
	local Messages = J.Messages
	if J.BossHealthBar.isAssigned() then
		self:yell(Messages.get(self, "defeated_by_boss_" .. Random.IntRange(1, 3)))
	else
		self:yell(Messages.get(self, "defeated_by_enemy_" .. Random.IntRange(1, 3)))
	end
	sampleGhost()
end

function GhostHero:sayHeroKilled()
	self:yell(J.Messages.get(self, "player_killed_" .. J.Random.IntRange(1, 3)))
	J.GLog.newLine()
	sampleGhost()
end

function GhostHero:sayAnhk()
	self:yell(J.Messages.get(self, "blessed_ankh_" .. J.Random.IntRange(1, 3)))
	sampleGhost()
end

-- ---------------- WndGhostHero ----------------

local WndGhostHero: any = nil

-- private static class WndGhostHero extends Window, made on first use (it loads the interface).
-- Its ItemButtons are anonymous: ItemButtons with onClick and onLongClick assigned; their
-- selectors are WndBag.ItemSelectors with their methods assigned (docs/PORTING.md section 3).
function DriedRose.wndGhostHero(): any
	if WndGhostHero ~= nil then
		return WndGhostHero
	end
	local Window = J.Window
	WndGhostHero = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.DriedRose$WndGhostHero", Window)
	DriedRose.WndGhostHero = WndGhostHero

	local BTN_SIZE = 32
	local GAP = 2
	local BTN_GAP = 12
	local WIDTH = 116

	-- `new ItemButton(){ onClick; onLongClick }` for the rose's weapon or armor slot
	local function slotButton(wnd: any, rose: any, field: string, holder: number, prompt: string, Kind: any): any
		local Dungeon, Messages, GLog = J.Dungeon, J.Messages, J.GLog
		local btn = Class.make(J.ItemButton)
		function btn.onClick(b: any)
			if rose[field] ~= nil then
				b:item(Class.make(J.WndBag.Placeholder, holder))
				if not rose[field]:doPickUp(Dungeon.hero) then
					Dungeon.level:drop(rose[field], Dungeon.hero.pos)
				end
				rose[field] = nil
			else
				local selector = Class.make(J.WndBag.ItemSelector)
				function selector.textPrompt(_s: any): string
					return Messages.get(WndGhostHero, prompt)
				end
				function selector.preferredBag(_s: any): any
					return J.Belongings.Backpack
				end
				function selector.itemSelectable(_s: any, item: any): boolean
					return Class.isA(item, Kind)
				end
				function selector.onSelect(_s: any, item: any)
					-- selene: allow(empty_if)
					if not Class.isA(item, Kind) then
						--do nothing, should only happen when window is cancelled
					elseif item.unique or (field == "armor" and item:checkSeal() ~= nil) then
						GLog.w(Messages.get(WndGhostHero, "cant_unique"))
						wnd:hide()
					elseif item.cursed or not item.cursedKnown then
						GLog.w(Messages.get(WndGhostHero, "cant_cursed"))
						wnd:hide()
					elseif not item.levelKnown and item:STRReq(0) > rose:ghostStrength() then
						GLog.w(Messages.get(WndGhostHero, "cant_strength_unknown"))
						wnd:hide()
					elseif item:STRReq() > rose:ghostStrength() then
						GLog.w(Messages.get(WndGhostHero, "cant_strength"))
						wnd:hide()
					else
						if item:isEquipped(Dungeon.hero) then
							item:doUnequip(Dungeon.hero, false, false)
						else
							item:detach(Dungeon.hero.belongings.backpack)
						end
						rose[field] = item
						b:item(rose[field])
					end
				end
				J.GameScene.selectItem(selector)
			end
		end
		function btn.onLongClick(b: any): boolean
			if b:item() ~= nil and b:item():name() ~= nil then
				J.GameScene.show(Class.make(J.WndInfoItem, b:item()))
				return true
			end
			return false
		end
		return btn
	end

	function WndGhostHero:init(rose: any)
		Window.init(self)
		local Messages, PixelScene, ItemSpriteSheet = J.Messages, J.PixelScene, J.ItemSpriteSheet

		local titlebar = Class.make(J.IconTitle)
		titlebar:icon(Class.make(J.ItemSprite, rose))
		titlebar:label(Messages.get(self, "title"))
		titlebar:setRect(0, 0, WIDTH, 0)
		self:add(titlebar)

		local message = PixelScene.renderTextBlock(Messages.get(self, "desc", rose:ghostStrength()), 6)
		message:maxWidth(WIDTH)
		message:setPos(0, f32(titlebar:bottom() + GAP))
		self:add(message)

		local btnWeapon =
			slotButton(self, rose, "weapon", ItemSpriteSheet.WEAPON_HOLDER, "weapon_prompt", J.MeleeWeapon)
		btnWeapon:setRect(
			f32((WIDTH - BTN_GAP) / 2 - BTN_SIZE),
			f32(f32(message:top() + message:height()) + GAP),
			BTN_SIZE,
			BTN_SIZE
		)
		if rose.weapon ~= nil then
			btnWeapon:item(rose.weapon)
		else
			btnWeapon:item(Class.make(J.WndBag.Placeholder, ItemSpriteSheet.WEAPON_HOLDER))
		end
		self:add(btnWeapon)
		self.btnWeapon = btnWeapon

		local btnArmor = slotButton(self, rose, "armor", ItemSpriteSheet.ARMOR_HOLDER, "armor_prompt", J.Armor)
		btnArmor:setRect(f32(btnWeapon:right() + BTN_GAP), btnWeapon:top(), BTN_SIZE, BTN_SIZE)
		if rose.armor ~= nil then
			btnArmor:item(rose.armor)
		else
			btnArmor:item(Class.make(J.WndBag.Placeholder, ItemSpriteSheet.ARMOR_HOLDER))
		end
		self:add(btnArmor)
		self.btnArmor = btnArmor

		self:resize(WIDTH, Jm.toInt(f32(btnArmor:bottom() + GAP)))
	end

	return WndGhostHero
end

return DriedRose
