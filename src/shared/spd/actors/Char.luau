-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/Char.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The base of the hero and every mob. Java's fields `buffs` and `properties` share their names
-- with methods, so the fields are `_buffs` and `_properties`; Property's `resistances` and
-- `immunities` are `_resistances` and `_immunities` (docs/PORTING.md section 3). Overloads that
-- are one function here (section 9): attack(enemy) and attack(enemy, dmgMulti, dmgBonus,
-- accMulti), move(step) and move(step, travelling), hit with `magic` or with an accuracy
-- multiplier, buffs() and buffs(cls), remove(buff) and remove(buffClass).
--
-- Property's class sets are looked up when asked for rather than when the enum is made, so making
-- the enum loads none of them.
--
-- Floats: Java's float arithmetic is rounded to float32 at every step (Jm.f32), float literals
-- included (0.67f is f32(0.67)), so damage rounds as the original's does.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Actor = J.Actor
local Char = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.Char", Actor)

-- ---------------- classes looked up when they are first needed ----------------

-- A class by its simple name, with nested names after it: classOf("Elemental", "FireElemental") is
-- Elemental.FireElemental.
local function classOf(name: string, ...: string): any
	local c = J[name]
	for i = 1, select("#", ...) do
		c = c[(select(i, ...))]
	end
	return c
end

-- actors.buffs.Corrosion: another class of the original shares its simple name
local function corrosion(): any
	return J.get("spd/actors/buffs/Corrosion")
end

-- ScrollOfPsionicBlast, in BOSS's resistances, looked up when the set is asked for
local function psionicBlast(): any
	return J.ScrollOfPsionicBlast
end

-- a class of the Property enum's sets, looked up when the set is asked for
local function ref(name: string, ...: string): () -> any
	local nested = table.pack(...)
	return function()
		return classOf(name, table.unpack(nested, 1, nested.n))
	end
end

-- ---------------- enums ----------------

-- these are relative to the hero
local Alignment = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.actors.Char$Alignment", {
	"ENEMY",
	"NEUTRAL",
	"ALLY",
})
Char.Alignment = Alignment

local Property = J.JEnum.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.Char$Property",
	{
		{
			"BOSS",
			{ ref("Grim"), ref("GrimTrap"), ref("ScrollOfRetribution"), psionicBlast },
			{ ref("AllyBuff"), ref("Dread") },
		},
		{ "MINIBOSS", {}, { ref("AllyBuff"), ref("Dread") } },
		"BOSS_MINION",
		"UNDEAD",
		"DEMONIC",
		{ "INORGANIC", {}, { ref("Bleeding"), ref("ToxicGas"), ref("Poison") } },
		{
			"FIERY",
			{ ref("WandOfFireblast"), ref("Elemental", "FireElemental") },
			{ ref("Burning"), ref("Blazing") },
		},
		{ "ICY", { ref("WandOfFrost"), ref("Elemental", "FrostElemental") }, { ref("Frost"), ref("Chill") } },
		{ "ACIDIC", { corrosion }, { ref("Ooze") } },
		{
			"ELECTRIC",
			{
				ref("WandOfLightning"),
				ref("Shocking"),
				ref("Potential"),
				ref("Electricity"),
				ref("ShockingDart"),
				ref("Elemental", "ShockElemental"),
			},
			{},
		},
		"LARGE",
		{ "IMMOVABLE", {}, { ref("Vertigo") } },
		-- A character that is functionally an interactable object or piece of scenery
		-- (or a mimic that is effectively pretending to be one with the help of a mimic tooth)
		"OBJECT",
		-- A character that acts in an unchanging manner. immune to AI state debuffs or stuns/slows
		{
			"STATIC",
			{},
			{
				ref("AllyBuff"),
				ref("Dread"),
				ref("Terror"),
				ref("Amok"),
				ref("Charm"),
				ref("Sleep"),
				ref("Paralysis"),
				ref("Frost"),
				ref("Chill"),
				ref("Slow"),
				ref("Speed"),
			},
		},
	},
	-- Property() is Property(new HashSet(), new HashSet())
	function(self: any, resistances: { () -> any }?, immunities: { () -> any }?)
		self._resistances = resistances or {}
		self._immunities = immunities or {}
	end
)
Char.Property = Property

local function classSet(refs: { () -> any }): any
	local set = Class.make(J.HashSet)
	for _, r in refs do
		set:add(r())
	end
	return set
end

function Property:resistances(): any
	return classSet(self._resistances)
end

function Property:immunities(): any
	return classSet(self._immunities)
end

-- ---------------- statics ----------------

Char.INFINITE_ACCURACY = 1000000
Char.INFINITE_EVASION = 1000000

local hitMissIcon = -1

-- these are misc. sources of physical damage which do not apply armor, they get a different icon
local NO_ARMOR_PHYSICAL_SOURCES: any = nil

function Char.__clinit()
	NO_ARMOR_PHYSICAL_SOURCES = Class.make(J.HashSet)
end

Char.POS = "pos"
Char.PREV_POS = "prev_pos"
Char.TAG_HP = "HP"
Char.TAG_HT = "HT"
Char.TAG_SHLD = "SHLD"
Char.BUFFS = "buffs"

-- ---------------- instance ----------------

function Char:init()
	Actor.init(self)
	self.pos = 0

	self.sprite = nil

	self.HT = 0
	self.HP = 0

	self.baseSpeed = 1
	self.path = nil

	self.paralysed = 0
	self.rooted = false
	self.flying = false
	self.invisible = 0

	self.alignment = nil

	self.viewDistance = 8

	self.fieldOfView = nil

	self._buffs = Class.make(J.LinkedHashSet)

	-- used so that buffs(Shieldbuff.class) isn't called every time unnecessarily
	self.cachedShield = 0
	self.needsShieldUpdate = true

	-- just as above, used to avoid excess calls to buffs()
	self.cachedIncomingDOT = 0
	self.needsIncomingDOTUpdate = true

	-- the original refills its static set in an instance initializer, on every construction
	NO_ARMOR_PHYSICAL_SOURCES:add(J.CrystalSpire.SpireSpike)
	NO_ARMOR_PHYSICAL_SOURCES:add(J.GnollGeomancer.Boulder)
	NO_ARMOR_PHYSICAL_SOURCES:add(J.GnollGeomancer.GnollRockFall)
	NO_ARMOR_PHYSICAL_SOURCES:add(J.GnollRockfallTrap)
	NO_ARMOR_PHYSICAL_SOURCES:add(J.DwarfKing.KingDamager)
	NO_ARMOR_PHYSICAL_SOURCES:add(J.DwarfKing.Summoning)
	NO_ARMOR_PHYSICAL_SOURCES:add(J.LifeLink)
	NO_ARMOR_PHYSICAL_SOURCES:add(J.Chasm)
	NO_ARMOR_PHYSICAL_SOURCES:add(J.WandOfBlastWave.Knockback)
	NO_ARMOR_PHYSICAL_SOURCES:add(J.Heap) -- damage from wraiths attempting to spawn from heaps
	NO_ARMOR_PHYSICAL_SOURCES:add(J.Necromancer.SummoningBlockDamage)
	NO_ARMOR_PHYSICAL_SOURCES:add(J.DriedRose.GhostHero.NoRoseDamage)

	-- we cache this info to prevent having to call buff(...) in isAlive.
	-- This is relevant because we call isAlive during drawing, which has both performance
	-- and thread coordination implications
	self.deathMarked = false

	-- used in various bits of gameplay logic to determine the direction of movement
	self.previousPos = -1

	self.resistances = Class.make(J.HashSet)
	self.immunities = Class.make(J.HashSet)
	self._properties = Class.make(J.HashSet)
end

function Char:act(): boolean
	local Dungeon = J.Dungeon
	if self.fieldOfView == nil or self.fieldOfView.length ~= Dungeon.level:length() then
		self.fieldOfView = J.JArray.new(Dungeon.level:length(), false)
	end
	Dungeon.level:updateFieldOfView(self, self.fieldOfView)

	-- throw any items that are on top of an immovable char
	if self:properties():contains(Property.IMMOVABLE) then
		self:throwItems()
	end
	return false
end

function Char:throwItems()
	local Dungeon = J.Dungeon
	local heap = Dungeon.level.heaps:get(self.pos)
	if
		heap ~= nil
		and heap.type == J.Heap.Type.HEAP
		and not Class.isA(heap:peek(), J.Tengu.BombAbility.BombItem)
		and not Class.isA(heap:peek(), J.Tengu.ShockerAbility.ShockerItem)
	then
		local candidates = Class.make(J.ArrayList)
		for _, n in J.PathFinder.NEIGHBOURS8 do
			if Dungeon.level.passable[self.pos + n] then
				candidates:add(self.pos + n)
			end
		end
		if not candidates:isEmpty() then
			local item = heap:pickUp()
			Dungeon.level:drop(item, J.Random.element(candidates)).sprite:drop(self.pos)
		end
	end
end

function Char:name(): string
	return J.Messages.get(self, "name")
end

function Char:canInteract(c: any): boolean
	local Dungeon = J.Dungeon
	if Dungeon.level:adjacent(self.pos, c.pos) then
		return true
	elseif
		Class.isA(c, J.Hero)
		and self.alignment == Alignment.ALLY
		and not Char.hasProp(self, Property.IMMOVABLE)
		and Dungeon.level:distance(self.pos, c.pos) <= 2 * Dungeon.hero:pointsInTalent(J.Talent.ALLY_WARP)
	then
		return true
	else
		return false
	end
end

-- swaps places by default
function Char:interact(c: any): boolean
	local Dungeon = J.Dungeon

	-- don't allow char to swap onto hazard unless they're flying
	-- you can swap onto a hazard though, as you're not the one instigating the swap
	if not Dungeon.level.passable[self.pos] and not c.flying then
		return true
	end

	-- can't swap into a space without room
	if
		self:properties():contains(Property.LARGE) and not Dungeon.level.openSpace[c.pos]
		or c:properties():contains(Property.LARGE) and not Dungeon.level.openSpace[self.pos]
	then
		return true
	end

	-- we do a little raw position shuffling here so that the characters are never
	-- on the same cell when logic such as occupyCell() is triggered
	local oldPos = self.pos
	local newPos = c.pos

	-- can't swap or ally warp if either char is immovable
	if Char.hasProp(self, Property.IMMOVABLE) or Char.hasProp(c, Property.IMMOVABLE) then
		return true
	end

	-- warp instantly with allies in this case
	if c == Dungeon.hero and Dungeon.hero:hasTalent(J.Talent.ALLY_WARP) then
		local PathFinder = J.PathFinder
		PathFinder.buildDistanceMap(c.pos, J.BArray.or_(Dungeon.level.passable, Dungeon.level.avoid, nil))
		if PathFinder.distance[self.pos] == Jm.INT_MAX then
			return true
		end
		self.pos = newPos
		c.pos = oldPos
		J.ScrollOfTeleportation.appear(self, newPos)
		J.ScrollOfTeleportation.appear(c, oldPos)
		Dungeon.observe()
		J.GameScene.updateFog()
		return true
	end

	-- can't swap places if one char has restricted movement
	if
		self.paralysed > 0
		or c.paralysed > 0
		or self.rooted
		or c.rooted
		or self:buff(J.Vertigo) ~= nil
		or c:buff(J.Vertigo) ~= nil
	then
		return true
	end

	c.pos = oldPos
	self:moveSprite(oldPos, newPos)
	self:move(newPos)

	c.pos = newPos
	c.sprite:move(newPos, oldPos)
	c:move(oldPos)

	c:spend(f32(1 / c:speed()))

	if c == Dungeon.hero then
		if Dungeon.hero.subClass == J.HeroSubClass.FREERUNNER then
			J.Buff.affect(Dungeon.hero, J.Momentum):gainStack()
		end

		Dungeon.hero:busy()
	end

	return true
end

function Char:moveSprite(from: number, to: number): boolean
	local Dungeon = J.Dungeon
	if
		self.sprite:isVisible()
		and self.sprite.parent ~= nil
		and (Dungeon.level.heroFOV[from] or Dungeon.level.heroFOV[to])
	then
		self.sprite:move(from, to)
		return true
	else
		self.sprite:turnTo(from, to)
		self.sprite:place(to)
		return true
	end
end

function Char:hitSound(pitch: number)
	J.Sample.INSTANCE:play(J.Assets.Sounds.HIT, 1, pitch)
end

function Char:blockSound(_pitch: number): boolean
	return false
end

function Char:storeInBundle(bundle: any)
	Actor.storeInBundle(self, bundle)

	bundle:put(Char.POS, self.pos)
	bundle:put(Char.PREV_POS, self.previousPos)
	bundle:put(Char.TAG_HP, self.HP)
	bundle:put(Char.TAG_HT, self.HT)
	bundle:put(Char.BUFFS, self._buffs)
end

function Char:restoreFromBundle(bundle: any)
	Actor.restoreFromBundle(self, bundle)

	self.pos = bundle:getInt(Char.POS)
	self.previousPos = bundle:getInt(Char.PREV_POS)
	self.HP = bundle:getInt(Char.TAG_HP)
	self.HT = bundle:getInt(Char.TAG_HT)

	for _, b in bundle:getCollection(Char.BUFFS) do
		if b ~= nil then
			b:attachTo(self)
		end
	end
end

-- attack(enemy), final in the original, is attack(enemy, 1, 0, 1): called with the enemy alone,
-- this dispatches again with those, so an override of the four-argument form always gets all four.
function Char:attack(enemy: any, dmgMulti: number?, dmgBonus: number?, accMulti: number?): boolean
	if dmgMulti == nil then
		return self:attack(enemy, 1, 0, 1)
	end
	local dmgM: number = dmgMulti :: number
	local dmgB: number = dmgBonus :: number
	local accM: number = accMulti :: number

	if enemy == nil then
		return false
	end

	local Dungeon = J.Dungeon
	local Random = J.Random
	local Messages = J.Messages
	local Buff = J.Buff

	local visibleFight = Dungeon.level.heroFOV[self.pos] or Dungeon.level.heroFOV[enemy.pos]

	if enemy:isInvulnerable(Class.of(self)) then
		if visibleFight then
			enemy.sprite:showStatus(J.CharSprite.POSITIVE, Messages.get(self, "invulnerable"))

			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_PARRY, 1, Random.Float(f32(0.96), f32(1.05)))
		end

		return false
	elseif Char.hit(self, enemy, accM, false) then
		local drRoll = enemy:drRoll()
		local dr = Jm.round(f32(drRoll * J.AscensionChallenge.statModifier(enemy)))

		if Class.isA(self, J.Hero) then
			local h = self
			if
				Class.isA(h.belongings:attackingWeapon(), J.MissileWeapon)
				and h.subClass == J.HeroSubClass.SNIPER
				and not Dungeon.level:adjacent(h.pos, enemy.pos)
			then
				dr = 0
			end

			if h:buff(J.MonkEnergy.MonkAbility.UnarmedAbilityTracker) ~= nil then
				dr = 0
			end
		end

		-- we use a float here briefly so that we don't have to constantly round while
		-- potentially applying various multiplier effects
		local dmg: number
		local prep = self:buff(J.Preparation)
		if prep ~= nil then
			dmg = prep:damageRoll(self)
			if self == Dungeon.hero and Dungeon.hero:hasTalent(J.Talent.BOUNTY_HUNTER) then
				Buff.affect(Dungeon.hero, J.Talent.BountyHunterTracker, 0.0)
			end
		else
			dmg = self:damageRoll()
		end

		dmg = f32(dmg * dmgM)

		-- flat damage bonus is affected by multipliers
		dmg = f32(dmg + dmgB)

		local Illuminated = J.GuidingLight.Illuminated
		if enemy:buff(Illuminated) ~= nil then
			enemy:buff(Illuminated):detach()
			if self == Dungeon.hero and Dungeon.hero:hasTalent(J.Talent.SEARING_LIGHT) then
				dmg = f32(dmg + (1 + 2 * Dungeon.hero:pointsInTalent(J.Talent.SEARING_LIGHT)))
			end
			if self ~= Dungeon.hero and Dungeon.hero.subClass == J.HeroSubClass.PRIEST then
				enemy:damage(5 + Dungeon.hero.lvl, J.GuidingLight.INSTANCE)
			end
		end

		local berserk = self:buff(J.Berserk)
		if berserk ~= nil then
			dmg = berserk:damageFactor(dmg)
		end

		if self:buff(J.Fury) ~= nil then
			dmg = f32(dmg * 1.5)
		end

		if self:buff(J.PowerOfMany.PowerBuff) ~= nil then
			local BeamingRayBoost = J.BeamingRay.BeamingRayBoost
			if self:buff(BeamingRayBoost) ~= nil and self:buff(BeamingRayBoost).object == enemy:id() then
				dmg = f32(dmg * f32(f32(1.3) + f32(f32(0.05) * Dungeon.hero:pointsInTalent(J.Talent.BEAMING_RAY))))
			else
				dmg = f32(dmg * 1.25)
			end
		end

		for _, buff in self:buffs(J.ChampionEnemy) do
			dmg = f32(dmg * buff:meleeDamageFactor())
		end

		dmg = f32(dmg * J.AscensionChallenge.statModifier(self))

		-- friendly endure
		local EndureTracker = J.Endure.EndureTracker
		local endure = self:buff(EndureTracker)
		if endure ~= nil then
			dmg = endure:damageFactor(dmg)
		end

		-- enemy endure
		endure = enemy:buff(EndureTracker)
		if endure ~= nil then
			dmg = endure:adjustDamageTaken(dmg)
		end

		if enemy:buff(J.ScrollOfChallenge.ChallengeArena) ~= nil then
			dmg = f32(dmg * f32(0.67))
		end

		if
			Dungeon.hero.alignment == enemy.alignment
			and Dungeon.hero:buff(J.AuraOfProtection.AuraBuff) ~= nil
			and (
				Dungeon.level:distance(enemy.pos, Dungeon.hero.pos) <= 2
				or enemy:buff(J.LifeLinkSpell.LifeLinkSpellBuff) ~= nil
			)
		then
			dmg = f32(dmg * f32(f32(0.9) - f32(f32(0.1) * Dungeon.hero:pointsInTalent(J.Talent.AURA_OF_PROTECTION))))
		end

		if enemy:buff(J.MonkEnergy.MonkAbility.Meditate.MeditateResistance) ~= nil then
			dmg = f32(dmg * f32(0.2))
		end

		if self:buff(J.Weakness) ~= nil then
			dmg = f32(dmg * f32(0.67))
		end

		local effectiveDamage = enemy:defenseProc(self, Jm.round(dmg))
		-- do not trigger on-hit logic if defenseProc returned a negative value
		if effectiveDamage >= 0 then
			effectiveDamage = math.max(effectiveDamage - dr, 0)

			local ViscosityTracker = J.Viscosity.ViscosityTracker
			if enemy:buff(ViscosityTracker) ~= nil then
				effectiveDamage = enemy:buff(ViscosityTracker):deferDamage(effectiveDamage)
				enemy:buff(ViscosityTracker):detach()
			end

			-- vulnerable specifically applies after armor reductions
			if enemy:buff(J.Vulnerable) ~= nil then
				effectiveDamage = Jm.toInt(f32(effectiveDamage * f32(1.33)))
			end

			effectiveDamage = self:attackProc(enemy, effectiveDamage)
		end
		if visibleFight then
			if effectiveDamage > 0 or not enemy:blockSound(Random.Float(f32(0.96), f32(1.05))) then
				self:hitSound(Random.Float(f32(0.87), f32(1.15)))
			end
		end

		-- If the enemy is already dead, interrupt the attack.
		-- This matters as defence procs can sometimes inflict self-damage, such as armor glyphs.
		if not enemy:isAlive() then
			return true
		end

		enemy:damage(effectiveDamage, self)

		if self:buff(J.FireImbue) ~= nil then
			self:buff(J.FireImbue):proc(enemy)
		end
		if self:buff(J.FrostImbue) ~= nil then
			self:buff(J.FrostImbue):proc(enemy)
		end

		if enemy:isAlive() and enemy.alignment ~= self.alignment and prep ~= nil and prep:canKO(enemy) then
			enemy.HP = 0
			for _, b in enemy:buffs(J.Brute.BruteRage) do
				b:detach()
			end
			if not enemy:isAlive() then
				enemy:die(self)
			else
				-- helps with triggering any on-damage effects that need to activate
				enemy:damage(-1, self)
				J.DeathMark.processFearTheReaper(enemy)
			end
			if enemy.sprite ~= nil then
				enemy.sprite:showStatus(J.CharSprite.NEGATIVE, Messages.get(J.Preparation, "assassinated"))
			end
		end

		local CombinedLethality = J.Talent.CombinedLethalityAbilityTracker
		local combinedLethality = self:buff(CombinedLethality)
		if
			combinedLethality ~= nil
			and Class.isA(self, J.Hero)
			and Class.isA(self.belongings:attackingWeapon(), J.MeleeWeapon)
			and combinedLethality.weapon ~= self.belongings:attackingWeapon()
		then
			if
				enemy:isAlive()
				and enemy.alignment ~= self.alignment
				and not Char.hasProp(enemy, Property.BOSS)
				and not Char.hasProp(enemy, Property.MINIBOSS)
				and f32(enemy.HP / enemy.HT)
					<= f32(f32(f32(0.4) * self:pointsInTalent(J.Talent.COMBINED_LETHALITY)) / 3)
			then
				enemy.HP = 0
				for _, b in enemy:buffs(J.Brute.BruteRage) do
					b:detach()
				end
				if not enemy:isAlive() then
					enemy:die(self)
				else
					-- helps with triggering any on-damage effects that need to activate
					enemy:damage(-1, self)
					J.DeathMark.processFearTheReaper(enemy)
				end
				if enemy.sprite ~= nil then
					enemy.sprite:showStatus(J.CharSprite.NEGATIVE, Messages.get(CombinedLethality, "executed"))
				end
			end
			combinedLethality:detach()
		end

		if enemy.sprite ~= nil then
			enemy.sprite:bloodBurstA(self.sprite:center(), effectiveDamage)
			enemy.sprite:flash()
		end

		if not enemy:isAlive() and visibleFight then
			if enemy == Dungeon.hero then
				if self == Dungeon.hero then
					return true
				end

				if
					Class.isA(self, J.WandOfLivingEarth.EarthGuardian)
					or Class.isA(self, J.MirrorImage)
					or Class.isA(self, J.PrismaticImage)
				then
					J.Badges.validateDeathFromFriendlyMagic()
				end
				Dungeon.fail(self)
				J.GLog.n(Messages.capitalize(Messages.get(Char, "kill", self:name())))
			elseif self == Dungeon.hero then
				J.GLog.i(Messages.capitalize(Messages.get(Char, "defeat", enemy:name())))
			end
		end

		return true
	elseif not Char.hasProp(enemy, Property.OBJECT) then
		if enemy.sprite ~= nil then
			if hitMissIcon ~= -1 then
				-- dooking is a playful sound Ferrets can make, like low pitched chirping
				-- I doubt this will translate, so it's only in English
				if
					hitMissIcon == J.FloatingText.MISS_TUFT
					and Messages.lang() == J.Languages.ENGLISH
					and Random.Int(10) == 0
				then
					enemy.sprite:showStatusWithIcon(J.CharSprite.NEUTRAL, "dooked", hitMissIcon)
				else
					enemy.sprite:showStatusWithIcon(J.CharSprite.NEUTRAL, enemy:defenseVerb(), hitMissIcon)
				end
				hitMissIcon = -1
			else
				enemy.sprite:showStatus(J.CharSprite.NEUTRAL, enemy:defenseVerb())
			end
		end
		if visibleFight then
			-- TODO enemy.defenseSound? currently miss plays for monks/crab even when they parry
			J.Sample.INSTANCE:play(J.Assets.Sounds.MISS)
		end

		return false
	else
		return false
	end
end

-- hit(attacker, defender, magic), final in the original, is hit(attacker, defender, magic ? 2 : 1,
-- magic): a boolean third argument is that overload.
function Char.hit(attacker: any, defender: any, accMulti: any, _magic: boolean?): boolean
	if type(accMulti) == "boolean" then
		return Char.hit(attacker, defender, if accMulti then 2 else 1, accMulti)
	end
	local Dungeon = J.Dungeon
	local Random = J.Random

	local acuStat = attacker:attackSkill(defender)
	local defStat = defender:defenseSkill(attacker)

	if Class.isA(defender, J.Hero) and defender.damageInterrupt then
		defender:interrupt()
	end

	-- invisible chars always hit (for the hero this is surprise attacking)
	if attacker.invisible > 0 and attacker:canSurpriseAttack() then
		acuStat = Char.INFINITE_ACCURACY
	end

	if defender:buff(J.MonkEnergy.MonkAbility.Focus.FocusBuff) ~= nil then
		defStat = Char.INFINITE_EVASION
	end

	-- if accuracy or evasion are large enough, treat them as infinite.
	-- note that infinite evasion beats infinite accuracy
	if defStat >= Char.INFINITE_EVASION then
		hitMissIcon = J.FloatingText.getMissReasonIcon(attacker, acuStat, defender, Char.INFINITE_EVASION)
		return false
	elseif acuStat >= Char.INFINITE_ACCURACY then
		hitMissIcon = J.FloatingText.getHitReasonIcon(attacker, Char.INFINITE_ACCURACY, defender, defStat)
		return true
	end

	local Bless, Hex, Daze = J.Bless, J.Hex, J.Daze
	local ChampionEnemy = J.ChampionEnemy
	local BLESS = J.Talent.BLESS
	local CLERIC = J.HeroClass.CLERIC

	local acuRoll = Random.Float(acuStat)
	if attacker:buff(Bless) ~= nil then
		acuRoll = f32(acuRoll * 1.25)
	end
	if attacker:buff(Hex) ~= nil then
		acuRoll = f32(acuRoll * f32(0.8))
	end
	if attacker:buff(Daze) ~= nil then
		acuRoll = f32(acuRoll * 0.5)
	end
	for _, buff in attacker:buffs(ChampionEnemy) do
		acuRoll = f32(acuRoll * buff:evasionAndAccuracyFactor())
	end
	acuRoll = f32(acuRoll * J.AscensionChallenge.statModifier(attacker))
	if Dungeon.hero.heroClass ~= CLERIC and Dungeon.hero:hasTalent(BLESS) and attacker.alignment == Alignment.ALLY then
		-- + 3%/5%
		acuRoll = f32(acuRoll * f32(f32(1.01) + f32(f32(0.02) * Dungeon.hero:pointsInTalent(BLESS))))
	end
	acuRoll = f32(acuRoll * accMulti)

	local defRoll = Random.Float(defStat)
	if defender:buff(Bless) ~= nil then
		defRoll = f32(defRoll * 1.25)
	end
	if defender:buff(Hex) ~= nil then
		defRoll = f32(defRoll * f32(0.8))
	end
	if defender:buff(Daze) ~= nil then
		defRoll = f32(defRoll * 0.5)
	end
	for _, buff in defender:buffs(ChampionEnemy) do
		defRoll = f32(defRoll * buff:evasionAndAccuracyFactor())
	end
	defRoll = f32(defRoll * J.AscensionChallenge.statModifier(defender))
	if Dungeon.hero.heroClass ~= CLERIC and Dungeon.hero:hasTalent(BLESS) and defender.alignment == Alignment.ALLY then
		-- + 3%/5%
		defRoll = f32(defRoll * f32(f32(1.01) + f32(f32(0.02) * Dungeon.hero:pointsInTalent(BLESS))))
	end
	defRoll = f32(defRoll * J.FerretTuft.evasionMultiplier())

	if acuRoll >= defRoll then
		hitMissIcon = J.FloatingText.getHitReasonIcon(attacker, acuRoll, defender, defRoll)
		return true
	else
		hitMissIcon = J.FloatingText.getMissReasonIcon(attacker, acuRoll, defender, defRoll)
		return false
	end
end

function Char:attackSkill(_target: any): number
	return 0
end

function Char:defenseSkill(_enemy: any): number
	return 0
end

function Char:defenseVerb(): string
	return J.Messages.get(self, "def_verb")
end

function Char:drRoll(): number
	local dr = 0

	dr += J.Random.NormalIntRange(0, J.Barkskin.currentLevel(self))

	return dr
end

function Char:damageRoll(): number
	return 1
end

-- TODO it would be nice to have a pre-armor and post-armor proc.
-- atm attack is always post-armor and defence is already pre-armor

function Char:attackProc(enemy: any, damage: number): number
	for _, buff in self:buffs(J.ChampionEnemy) do
		buff:onAttackProc(enemy)
	end
	return damage
end

function Char:defenseProc(enemy: any, damage: number): number
	local Dungeon = J.Dungeon
	local Random = J.Random

	local armor = self:buff(J.Earthroot.Armor)
	if armor ~= nil then
		damage = armor:absorb(damage)
	end

	local SHIELD_OF_LIGHT = J.Talent.SHIELD_OF_LIGHT
	local shield = self:buff(J.ShieldOfLight.ShieldOfLightTracker)
	if shield ~= nil and shield.object == enemy:id() then
		local min = 1 + Dungeon.hero:pointsInTalent(SHIELD_OF_LIGHT)
		damage -= Random.NormalIntRange(min, 2 * min)
		damage = math.max(damage, 0)
	elseif
		self == Dungeon.hero
		and Dungeon.hero.heroClass ~= J.HeroClass.CLERIC
		and Dungeon.hero:hasTalent(SHIELD_OF_LIGHT)
		and J.TargetHealthIndicator.instance ~= nil
		and J.TargetHealthIndicator.instance:target() == enemy
	then
		-- 33/50%
		if Random.Int(6) < 1 + Dungeon.hero:pointsInTalent(SHIELD_OF_LIGHT) then
			damage -= 1
		end
	end

	-- hero and pris images skip this as they already benefit from hero's armor glyph proc
	if not (Class.isA(self, J.Hero) or Class.isA(self, J.PrismaticImage)) then
		if
			Dungeon.hero.alignment == self.alignment
			and Dungeon.hero.belongings:armor() ~= nil
			and Dungeon.hero:buff(J.AuraOfProtection.AuraBuff) ~= nil
			and (
				Dungeon.level:distance(self.pos, Dungeon.hero.pos) <= 2
				or self:buff(J.LifeLinkSpell.LifeLinkSpellBuff) ~= nil
			)
		then
			damage = Dungeon.hero.belongings:armor():proc(enemy, self, damage)
		end
	end

	return damage
end

-- Returns the level a glyph is at for a char, or -1 if they are not benefitting from that glyph
-- This function is needed as (unlike enchantments) many glyphs trigger in a variety of cases
function Char:glyphLevel(cls: any): number
	local Dungeon = J.Dungeon
	if
		Dungeon.hero ~= nil
		and Dungeon.level ~= nil
		and self ~= Dungeon.hero
		and Dungeon.hero.alignment == self.alignment
		and Dungeon.hero:buff(J.AuraOfProtection.AuraBuff) ~= nil
		and (
			Dungeon.level:distance(self.pos, Dungeon.hero.pos) <= 2
			or self:buff(J.LifeLinkSpell.LifeLinkSpellBuff) ~= nil
		)
	then
		return Dungeon.hero:glyphLevel(cls)
	else
		return -1
	end
end

function Char:speed(): number
	local speed = self.baseSpeed
	if self:buff(J.Cripple) ~= nil then
		speed = f32(speed / 2)
	end
	if self:buff(J.Stamina) ~= nil then
		speed = f32(speed * 1.5)
	end
	if self:buff(J.Adrenaline) ~= nil then
		speed = f32(speed * 2)
	end
	if self:buff(J.Haste) ~= nil then
		speed = f32(speed * 3)
	end
	if self:buff(J.Dread) ~= nil then
		speed = f32(speed * 2)
	end

	local Swiftness, Flow, Bulk = J.Swiftness, J.Flow, J.Bulk
	speed = f32(speed * Swiftness.speedBoost(self, self:glyphLevel(Swiftness)))
	speed = f32(speed * Flow.speedBoost(self, self:glyphLevel(Flow)))
	speed = f32(speed * Bulk.speedBoost(self, self:glyphLevel(Bulk)))

	return speed
end

-- currently only used by invisible chars, or by the hero
function Char:canSurpriseAttack(): boolean
	return true
end

function Char:shielding(): number
	if not self.needsShieldUpdate then
		return self.cachedShield
	end

	self.cachedShield = 0
	for _, s in self:buffs(J.ShieldBuff) do
		self.cachedShield += s:shielding()
	end
	self.needsShieldUpdate = false
	return self.cachedShield
end

function Char:incomingDOT(): number
	if not self.needsIncomingDOTUpdate then
		return self.cachedIncomingDOT
	end

	self.cachedIncomingDOT = 0
	for _, b in self:buffs() do
		if Class.isA(b, J.Buff.DOTbuff) then
			self.cachedIncomingDOT += Jm.round(f32(self:resist(Class.of(b)) * b:totalIncomingDMG()))
		end
	end
	for _, buff in self:buffs(J.ChampionEnemy) do
		self.cachedIncomingDOT = Jm.toInt(math.ceil(f32(self.cachedIncomingDOT * buff:damageTakenFactor())))
	end

	self.needsIncomingDOTUpdate = false
	return self.cachedIncomingDOT
end

function Char:damage(dmg: number, src: any)
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local Random = J.Random
	local Buff = J.Buff

	if not self:isAlive() or dmg < 0 then
		return
	end

	if self:isInvulnerable(Class.of(src)) then
		self.sprite:showStatus(J.CharSprite.POSITIVE, Messages.get(self, "invulnerable"))
		return
	end

	local LifeLink = J.LifeLink
	local Hunger = J.Hunger
	if not (Class.isA(src, LifeLink) or Class.isA(src, Hunger)) and self:buff(LifeLink) ~= nil then
		local links = self:buffs(LifeLink)
		for _, link in links:toArray() do
			if J.Actor.findById(link.object) == nil then
				links:remove(link)
				link:detach()
			end
		end
		dmg = Jm.toInt(math.ceil(f32(dmg / (links:size() + 1))))
		for _, link in links do
			local ch = J.Actor.findById(link.object)
			if ch ~= nil then
				ch:damage(dmg, link)
				if not ch:isAlive() then
					link:detach()
					if ch == Dungeon.hero then
						J.Badges.validateDeathFromFriendlyMagic()
						Dungeon.fail(src)
						J.GLog.n(Messages.get(LifeLink, "ondeath"))
					end
				end
			end
		end
	end

	-- temporarily assign to a float to avoid rounding a bunch
	local damage = dmg

	-- if dmg is from a character we already reduced it in Char.attack
	if not Class.isA(src, Char) then
		if
			Dungeon.hero.alignment == self.alignment
			and Dungeon.hero:buff(J.AuraOfProtection.AuraBuff) ~= nil
			and (
				Dungeon.level:distance(self.pos, Dungeon.hero.pos) <= 2
				or self:buff(J.LifeLinkSpell.LifeLinkSpellBuff) ~= nil
			)
		then
			damage =
				f32(damage * f32(f32(0.9) - f32(f32(0.1) * Dungeon.hero:pointsInTalent(J.Talent.AURA_OF_PROTECTION))))
		end
	end

	if self:buff(J.PowerOfMany.PowerBuff) ~= nil then
		if self:buff(J.LifeLinkSpell.LifeLinkSpellBuff) ~= nil then
			damage = f32(damage * f32(f32(0.70) - f32(f32(0.05) * Dungeon.hero:pointsInTalent(J.Talent.LIFE_LINK))))
		else
			damage = f32(damage * 0.75)
		end
	end

	local t = self:buff(J.Terror)
	if t ~= nil then
		t:recover()
	end
	local d = self:buff(J.Dread)
	if d ~= nil then
		d:recover()
	end
	local c = self:buff(J.Charm)
	if c ~= nil then
		c:recover(src)
	end
	if self:buff(J.Frost) ~= nil then
		Buff.detach(self, J.Frost)
	end
	if self:buff(J.MagicalSleep) ~= nil then
		Buff.detach(self, J.MagicalSleep)
	end
	if self:buff(J.Doom) ~= nil and not self:isImmune(J.Doom) then
		damage = f32(damage * f32(1.67))
	end
	local DeathMarkTracker = J.DeathMark.DeathMarkTracker
	if self.alignment ~= Alignment.ALLY and self:buff(DeathMarkTracker) ~= nil then
		damage = f32(damage * 1.25)
	end

	-- two separate things can convert dmg to bleed, we handle that here
	-- we do this before modifiers are applied back to dmg as we don't want to stack them twice (from this and bleed)
	local bleedAmt = 0
	local bleedSrc = nil
	local HarvestBleedTracker = J.Sickle.HarvestBleedTracker
	local VorpalTracker = J.Vorpal.VorpalTracker
	if Class.isA(src, Char) and src:buff(HarvestBleedTracker) ~= nil then
		if not self:isImmune(J.Bleeding) then
			bleedAmt = dmg
			bleedSrc = HarvestBleedTracker
		end
		src:buff(HarvestBleedTracker):detach()
	elseif Class.isA(src, Char) and src:buff(VorpalTracker) ~= nil then
		if not self:isImmune(J.Bleeding) then
			bleedAmt = f32(src:buff(VorpalTracker).powerMulti * f32(2 + f32(dmg / 2)))
			bleedSrc = J.Vorpal
		end
		src:buff(VorpalTracker):detach()
	end

	local srcClass = Class.of(src)
	if self:isImmune(srcClass) then
		damage = 0
	else
		damage = f32(damage * self:resist(srcClass))
	end

	dmg = Jm.round(damage)

	-- we ceil these specifically to favor the player vs. champ dmg reduction
	-- most important vs. giant champions in the earlygame
	for _, buff in self:buffs(J.ChampionEnemy) do
		dmg = Jm.toInt(math.ceil(f32(dmg * buff:damageTakenFactor())))
	end

	-- TODO improve this when I have proper damage source logic
	if J.AntiMagic.RESISTS:contains(Class.of(src)) then
		dmg -= J.AntiMagic.drRoll(self, self:glyphLevel(J.AntiMagic))
		if self:buff(J.ArcaneArmor) ~= nil then
			dmg -= Random.NormalIntRange(0, self:buff(J.ArcaneArmor):level())
		end
		if dmg < 0 then
			dmg = 0
		end
	end

	if self:buff(J.Paralysis) ~= nil then
		self:buff(J.Paralysis):processDamage(dmg)
	end

	local WarriorShield = J.BrokenSeal.WarriorShield
	local shield = self:buff(WarriorShield)
	if
		not Class.isA(src, Hunger)
		and dmg > 0
		-- either HP is already half or below (ignoring shield)
		-- or the hit will reduce it to half or below
		and (self.HP <= self.HT // 2 or self.HP + self:shielding() - dmg <= self.HT // 2)
		and shield ~= nil
		and not shield:coolingDown()
	then
		self.sprite:showStatusWithIcon(
			J.CharSprite.POSITIVE,
			tostring(self:buff(WarriorShield):maxShield()),
			J.FloatingText.SHIELDING
		)
		shield:activate()
	end

	-- cancel bleed if the vorpal hit is going to kill
	if bleedSrc == J.Vorpal and dmg > (self:shielding() + self.HP) then
		bleedAmt = 0
	end

	if bleedAmt > 0 then
		local Bleeding = J.Bleeding
		local b = self:buff(Bleeding)
		if b == nil then
			b = Class.make(Bleeding)
		end
		b.announced = false
		b:attachTo(self)
		b:set(bleedAmt, bleedSrc)
		self.sprite:showStatus(J.CharSprite.WARNING, Messages.titleCase(b:name()) .. " " .. tostring(dmg))
		local PointF = J.PointF
		J.Splash.at(self.sprite:center(), f32(-PointF.PI / 2), f32(PointF.PI / 6), self.sprite:blood(), 10)
		return
	end

	local shielded = dmg
	dmg = J.ShieldBuff.processDamage(self, dmg, src)
	shielded -= dmg
	self.HP -= dmg

	local GrimTracker = J.Grim.GrimTracker
	if self.HP > 0 and Class.isA(src, Char) and src:buff(GrimTracker) ~= nil then
		local finalChance = src:buff(GrimTracker).maxChance
		finalChance = f32(finalChance * f32(math.pow(f32((self.HT - self.HP) / self.HT), 2)))

		if Random.Float() < finalChance then
			local extraDmg = Jm.round(f32(self.HP * self:resist(J.Grim)))
			dmg += extraDmg
			self.HP -= extraDmg

			self.sprite:emitter():burst(J.ShadowParticle.UP, 5)
			if not self:isAlive() and src:buff(GrimTracker).qualifiesForBadge then
				J.Badges.validateGrimWeapon()
			end
		end
	end

	local KineticTracker = J.Kinetic.KineticTracker
	if Class.isA(src, Char) and src:buff(KineticTracker) ~= nil then
		local dmgToAdd = 0
		-- hitting an ally can spend conserved dmg, but not build it
		if self.HP < 0 and self.alignment ~= src.alignment then
			dmgToAdd = -self.HP
			dmgToAdd -= src:buff(KineticTracker).conservedDamage
			dmgToAdd = Jm.round(f32(dmgToAdd * J.Weapon.Enchantment.genericProcChanceMultiplier(src)))
		end
		local ConservedDamage = J.Kinetic.ConservedDamage
		if dmgToAdd > 0 then
			Buff.affect(src, ConservedDamage):setBonus(dmgToAdd)
		elseif src:buff(ConservedDamage) ~= nil then
			src:buff(ConservedDamage):detach()
		end
		src:buff(KineticTracker):detach()
	end

	if self.sprite ~= nil then
		local PHYS_DMG = J.FloatingText.PHYS_DMG
		local PHYS_DMG_NO_BLOCK = J.FloatingText.PHYS_DMG_NO_BLOCK
		-- defaults to normal damage icon if no other ones apply
		local icon = PHYS_DMG
		if NO_ARMOR_PHYSICAL_SOURCES:contains(Class.of(src)) then
			icon = PHYS_DMG_NO_BLOCK
		end
		if J.AntiMagic.RESISTS:contains(Class.of(src)) then
			icon = J.FloatingText.MAGIC_DMG
		end
		if Class.isA(src, J.Pickaxe) then
			icon = J.FloatingText.PICK_DMG
		end

		-- special case for sniper when using ranged attacks
		if
			src == Dungeon.hero
			and Dungeon.hero.subClass == J.HeroSubClass.SNIPER
			and not Dungeon.level:adjacent(Dungeon.hero.pos, self.pos)
			and Class.isA(Dungeon.hero.belongings:attackingWeapon(), J.MissileWeapon)
		then
			icon = PHYS_DMG_NO_BLOCK
		end

		-- special case for monk using unarmed abilities
		if src == Dungeon.hero and Dungeon.hero:buff(J.MonkEnergy.MonkAbility.UnarmedAbilityTracker) ~= nil then
			icon = PHYS_DMG_NO_BLOCK
		end

		if Class.isA(src, Hunger) then
			icon = J.FloatingText.HUNGER
		end
		if Class.isA(src, J.Burning) then
			icon = J.FloatingText.BURNING
		end
		if Class.isA(src, J.Electricity) then
			icon = J.FloatingText.SHOCKING
		end
		if Class.isA(src, J.Chill) or Class.isA(src, J.Frost) then
			icon = J.FloatingText.FROST
		end
		if Class.isA(src, J.GeyserTrap) or Class.isA(src, J.StormCloud) then
			icon = J.FloatingText.WATER
		end
		if Class.isA(src, J.Bleeding) then
			icon = J.FloatingText.BLEEDING
		end
		if Class.isA(src, J.ToxicGas) then
			icon = J.FloatingText.TOXIC
		end
		if Class.isA(src, corrosion()) then
			icon = J.FloatingText.CORROSION
		end
		if Class.isA(src, J.Poison) then
			icon = J.FloatingText.POISON
		end
		if Class.isA(src, J.Ooze) then
			icon = J.FloatingText.OOZE
		end
		if Class.isA(src, J.Viscosity.DeferedDamage) then
			icon = J.FloatingText.DEFERRED
		end
		if Class.isA(src, J.Corruption) then
			icon = J.FloatingText.CORRUPTION
		end
		if Class.isA(src, J.AscensionChallenge) then
			icon = J.FloatingText.AMULET
		end

		if (icon == PHYS_DMG or icon == PHYS_DMG_NO_BLOCK) and hitMissIcon ~= -1 then
			if icon == PHYS_DMG_NO_BLOCK then
				hitMissIcon += 18 -- extra row
			end
			icon = hitMissIcon
		end
		hitMissIcon = -1

		self.sprite:showStatusWithIcon(J.CharSprite.NEGATIVE, tostring(dmg + shielded), icon)
	end

	if self.HP < 0 then
		self.HP = 0
	end

	if not self:isAlive() then
		self:die(src)
	elseif self.HP == 0 and self:buff(DeathMarkTracker) ~= nil then
		J.DeathMark.processFearTheReaper(self)
	end
end

function Char:destroy()
	self.HP = 0
	J.Actor.remove(self)

	local Charm, Dread, Terror, SnipersMark = J.Charm, J.Dread, J.Terror, J.SnipersMark
	local FollowupStrike = J.Talent.FollowupStrikeTracker
	local DeadlyFollowup = J.Talent.DeadlyFollowupTracker
	for _, ch in J.Actor.chars():toArray() do
		if ch:buff(Charm) ~= nil and ch:buff(Charm).object == self:id() then
			ch:buff(Charm):detach()
		end
		if ch:buff(Dread) ~= nil and ch:buff(Dread).object == self:id() then
			ch:buff(Dread):detach()
		end
		if ch:buff(Terror) ~= nil and ch:buff(Terror).object == self:id() then
			ch:buff(Terror):detach()
		end
		if ch:buff(SnipersMark) ~= nil and ch:buff(SnipersMark).object == self:id() then
			ch:buff(SnipersMark):detach()
		end
		if ch:buff(FollowupStrike) ~= nil and ch:buff(FollowupStrike).object == self:id() then
			ch:buff(FollowupStrike):detach()
		end
		if ch:buff(DeadlyFollowup) ~= nil and ch:buff(DeadlyFollowup).object == self:id() then
			ch:buff(DeadlyFollowup):detach()
		end
	end
end

function Char:die(src: any)
	-- something else is forcing death, so remove death mark to prevent conflicts
	local DeathMarkTracker = J.DeathMark.DeathMarkTracker
	if self:buff(DeathMarkTracker) ~= nil then
		self:buff(DeathMarkTracker):detachOnDeath()
	end
	self:destroy()
	if src ~= J.Chasm then
		self.sprite:die()
		local Dungeon = J.Dungeon
		if
			not self.flying
			and Dungeon.level ~= nil
			and Class.isA(self.sprite, J.MobSprite)
			and Dungeon.level.map[self.pos] == J.Terrain.CHASM
		then
			self.sprite:fall()
		end
	end
end

function Char:isAlive(): boolean
	return self.HP > 0 or self.deathMarked
end

function Char:isActive(): boolean
	return self:isAlive()
end

function Char:spendConstant(time: number)
	local freeze = self:buff(J.TimekeepersHourglass.timeFreeze)
	if freeze ~= nil then
		freeze:processTime(time)
		return
	end

	local bubble = self:buff(J.Swiftthistle.TimeBubble)
	if bubble ~= nil then
		bubble:processTime(time)
		return
	end

	Actor.spendConstant(self, time)
end

function Char:spend(time: number)
	local timeScale = 1
	if self:buff(J.Slow) ~= nil then
		timeScale = f32(timeScale * 0.5)
		-- slowed and chilled do not stack
	elseif self:buff(J.Chill) ~= nil then
		timeScale = f32(timeScale * self:buff(J.Chill):speedFactor())
	end
	if self:buff(J.Speed) ~= nil then
		timeScale = f32(timeScale * 2)
	end

	Actor.spend(self, f32(time / timeScale))
end

-- buffs(): a copy of every buff, in the order they were added. buffs(c): every buff that is a c
-- (assignable from it), as a HashSet.
function Char:buffs(c: any?): any
	if c == nil then
		return Class.make(J.LinkedHashSet, self._buffs)
	end
	-- returns all buffs assignable from the given buff class
	local filtered = Class.make(J.HashSet)
	for _, b in self._buffs do
		if Class.isA(b, c) then
			filtered:add(b)
		end
	end
	return filtered
end

-- returns an instance of the specific buff class, if it exists. Not just assignable
function Char:buff(c: any): any
	for _, b in self._buffs do
		if Class.of(b) == c then
			return b
		end
	end
	return nil
end

function Char:isCharmedBy(ch: any): boolean
	local chID = ch:id()
	local Charm = J.Charm
	for _, b in self._buffs do
		if Class.isA(b, Charm) and b.object == chID then
			return true
		end
	end
	return false
end

function Char:add(buff: any): boolean
	local buffType = J.Buff.buffType
	if self:buff(J.PotionOfCleansing.Cleanse) ~= nil then -- cleansing buff
		if
			buff.type == buffType.NEGATIVE
			and not Class.isA(buff, J.AllyBuff)
			and not Class.isA(buff, J.LostInventory)
		then
			return false
		end
	end

	if self.sprite ~= nil and self:buff(J.Challenge.SpectatorFreeze) ~= nil then
		return false -- can't add buffs while frozen and game is loaded
	end

	self._buffs:add(buff)
	if J.Actor.chars():contains(self) then
		J.Actor.add(buff)
	end

	if self.sprite ~= nil and self.sprite.alive and buff.announced then
		local Messages = J.Messages
		if buff.type == buffType.POSITIVE then
			self.sprite:showStatus(J.CharSprite.POSITIVE, Messages.titleCase(buff:name()))
		elseif buff.type == buffType.NEGATIVE then
			self.sprite:showStatus(J.CharSprite.WARNING, Messages.titleCase(buff:name()))
		else
			self.sprite:showStatus(J.CharSprite.NEUTRAL, Messages.titleCase(buff:name()))
		end
	end

	return true
end

-- remove(Buff buff), or remove(Class<? extends Buff> buffClass) when given a class.
function Char:remove(x: any): boolean?
	-- remove(Buff) takes null as Java's does: the buff set and Actor.remove leave it alone
	if x ~= nil and rawget(x, "__fullName") ~= nil then
		for _, buff in self:buffs(x) do
			self:remove(buff)
		end
		return nil
	end

	self._buffs:remove(x)
	J.Actor.remove(x)

	return true
end

function Char:onRemove()
	for _, buff in self._buffs:toArray() do
		buff:detach()
	end
end

function Char:updateSpriteState()
	for _, buff in self._buffs do
		buff:fx(true)
	end
end

function Char:stealth(): number
	local stealth = 0

	local Obfuscation = J.Obfuscation
	stealth = f32(stealth + Obfuscation.stealthBoost(self, self:glyphLevel(Obfuscation)))

	return stealth
end

-- move(step), final in the original, is move(step, true): called with the step alone, this
-- dispatches again with it, so an override of the two-argument form always gets both.
-- travelling may be false when a character is moving instantaneously, such as via teleportation
function Char:move(step: number, travelling: boolean?)
	if travelling == nil then
		self:move(step, true)
		return
	end
	local Dungeon = J.Dungeon

	if travelling and Dungeon.level:adjacent(step, self.pos) and self:buff(J.Vertigo) ~= nil then
		local newPos = self.pos + J.PathFinder.NEIGHBOURS8[J.Random.Int(8)]
		if
			not (Dungeon.level.passable[newPos] or Dungeon.level.avoid[newPos])
			or (self:properties():contains(Property.LARGE) and not Dungeon.level.openSpace[newPos])
			or J.Actor.findChar(newPos) ~= nil
		then
			return -- don't move
		end
		step = newPos
	end

	if Dungeon.level.map[self.pos] == J.Terrain.OPEN_DOOR then
		J.Door.leave(self.pos)
	end

	if travelling then
		self.previousPos = self.pos
	else
		self.previousPos = -1
	end
	self.pos = step

	if self ~= Dungeon.hero then
		self.sprite.visible = Dungeon.level.heroFOV[self.pos]
	end

	Dungeon.level:occupyCell(self)
end

function Char:distance(other: any): number
	return J.Dungeon.level:distance(self.pos, other.pos)
end

function Char:modifyPassable(passable: any): any
	-- do nothing by default, but some chars can pass over terrain that others can't
	return passable
end

function Char:onMotionComplete()
	-- Does nothing by default
	-- The main actor thread already accounts for motion,
	-- so calling next() here isn't necessary (see Actor.process)
end

function Char:onAttackComplete()
	self:next()
end

function Char:onOperateComplete()
	self:next()
end

-- returns percent effectiveness after resistances
-- TODO currently resistances reduce effectiveness by a static 50%, and do not stack.
function Char:resist(effect: any): number
	local resists = Class.make(J.HashSet, self.resistances)
	for _, p in self:properties() do
		resists:addAll(p:resistances())
	end
	for _, b in self:buffs() do
		resists:addAll(b:resistances())
	end

	local result = 1
	for _, c in resists do
		if Class.extends(effect, c) then
			result *= 0.5
		end
	end
	return f32(result * J.RingOfElements.resist(self, effect))
end

function Char:isImmune(effect: any): boolean
	local immunes = Class.make(J.HashSet, self.immunities)
	for _, p in self:properties() do
		immunes:addAll(p:immunities())
	end
	for _, b in self:buffs() do
		immunes:addAll(b:immunities())
	end
	if self:glyphLevel(J.Brimstone) >= 0 then
		immunes:add(J.Burning)
	end

	for _, c in immunes do
		if Class.extends(effect, c) then
			return true
		end
	end
	return false
end

-- similar to isImmune, but only factors in damage.
-- Is used in AI decision-making
function Char:isInvulnerable(_effect: any): boolean
	return self:buff(J.Challenge.SpectatorFreeze) ~= nil or self:buff(J.Invulnerability) ~= nil
end

function Char:properties(): any
	local props = Class.make(J.HashSet, self._properties)
	-- TODO any more of these and we should make it a property of the buff, like with resistances/immunities
	if self:buff(J.ChampionEnemy.Giant) ~= nil then
		props:add(Property.LARGE)
	end
	return props
end

function Char.hasProp(ch: any, p: any): boolean
	return ch ~= nil and ch:properties():contains(p)
end

return Char
