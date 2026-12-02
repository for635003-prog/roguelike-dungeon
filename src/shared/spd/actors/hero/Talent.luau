-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/Talent.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The enum's fields `icon` and `maxPoints` share their names with methods, so they are `_icon` and
-- `_maxPoints` (docs/PORTING.md section 3). Overloads that are one function here (section 9):
-- desc()/desc(metamorphed); initClassTalents(hero)/(cls, talents)/(cls, talents, replacements);
-- initSubclassTalents(hero)/(cls, talents); initArmorTalents(hero)/(abil, talents).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local PKG = "com.shatteredpixel.shatteredpixeldungeon.actors.hero.Talent"

local Talent = J.JEnum.new(PKG, {
	-- Warrior T1
	{ "HEARTY_MEAL", 0 },
	{ "VETERANS_INTUITION", 1 },
	{ "PROVOKED_ANGER", 2 },
	{ "IRON_WILL", 3 },
	-- Warrior T2
	{ "IRON_STOMACH", 4 },
	{ "LIQUID_WILLPOWER", 5 },
	{ "RUNIC_TRANSFERENCE", 6 },
	{ "LETHAL_MOMENTUM", 7 },
	{ "IMPROVISED_PROJECTILES", 8 },
	-- Warrior T3
	{ "HOLD_FAST", 9, 3 },
	{ "STRONGMAN", 10, 3 },
	-- Berserker T3
	{ "ENDLESS_RAGE", 11, 3 },
	{ "DEATHLESS_FURY", 12, 3 },
	{ "ENRAGED_CATALYST", 13, 3 },
	-- Gladiator T3
	{ "CLEAVE", 14, 3 },
	{ "LETHAL_DEFENSE", 15, 3 },
	{ "ENHANCED_COMBO", 16, 3 },
	-- Heroic Leap T4
	{ "BODY_SLAM", 17, 4 },
	{ "IMPACT_WAVE", 18, 4 },
	{ "DOUBLE_JUMP", 19, 4 },
	-- Shockwave T4
	{ "EXPANDING_WAVE", 20, 4 },
	{ "STRIKING_WAVE", 21, 4 },
	{ "SHOCK_FORCE", 22, 4 },
	-- Endure T4
	{ "SUSTAINED_RETRIBUTION", 23, 4 },
	{ "SHRUG_IT_OFF", 24, 4 },
	{ "EVEN_THE_ODDS", 25, 4 },

	-- Mage T1
	{ "EMPOWERING_MEAL", 32 },
	{ "SCHOLARS_INTUITION", 33 },
	{ "LINGERING_MAGIC", 34 },
	{ "BACKUP_BARRIER", 35 },
	-- Mage T2
	{ "ENERGIZING_MEAL", 36 },
	{ "INSCRIBED_POWER", 37 },
	{ "WAND_PRESERVATION", 38 },
	{ "ARCANE_VISION", 39 },
	{ "SHIELD_BATTERY", 40 },
	-- Mage T3
	{ "DESPERATE_POWER", 41, 3 },
	{ "ALLY_WARP", 42, 3 },
	-- Battlemage T3
	{ "EMPOWERED_STRIKE", 43, 3 },
	{ "MYSTICAL_CHARGE", 44, 3 },
	{ "EXCESS_CHARGE", 45, 3 },
	-- Warlock T3
	{ "SOUL_EATER", 46, 3 },
	{ "SOUL_SIPHON", 47, 3 },
	{ "NECROMANCERS_MINIONS", 48, 3 },
	-- Elemental Blast T4
	{ "BLAST_RADIUS", 49, 4 },
	{ "ELEMENTAL_POWER", 50, 4 },
	{ "REACTIVE_BARRIER", 51, 4 },
	-- Wild Magic T4
	{ "WILD_POWER", 52, 4 },
	{ "FIRE_EVERYTHING", 53, 4 },
	{ "CONSERVED_MAGIC", 54, 4 },
	-- Warp Beacon T4
	{ "TELEFRAG", 55, 4 },
	{ "REMOTE_BEACON", 56, 4 },
	{ "LONGRANGE_WARP", 57, 4 },

	-- Rogue T1
	{ "CACHED_RATIONS", 64 },
	{ "THIEFS_INTUITION", 65 },
	{ "SUCKER_PUNCH", 66 },
	{ "PROTECTIVE_SHADOWS", 67 },
	-- Rogue T2
	{ "MYSTICAL_MEAL", 68 },
	{ "INSCRIBED_STEALTH", 69 },
	{ "WIDE_SEARCH", 70 },
	{ "SILENT_STEPS", 71 },
	{ "ROGUES_FORESIGHT", 72 },
	-- Rogue T3
	{ "ENHANCED_RINGS", 73, 3 },
	{ "LIGHT_CLOAK", 74, 3 },
	-- Assassin T3
	{ "ENHANCED_LETHALITY", 75, 3 },
	{ "ASSASSINS_REACH", 76, 3 },
	{ "BOUNTY_HUNTER", 77, 3 },
	-- Freerunner T3
	{ "EVASIVE_ARMOR", 78, 3 },
	{ "PROJECTILE_MOMENTUM", 79, 3 },
	{ "SPEEDY_STEALTH", 80, 3 },
	-- Smoke Bomb T4
	{ "HASTY_RETREAT", 81, 4 },
	{ "BODY_REPLACEMENT", 82, 4 },
	{ "SHADOW_STEP", 83, 4 },
	-- Death Mark T4
	{ "FEAR_THE_REAPER", 84, 4 },
	{ "DEATHLY_DURABILITY", 85, 4 },
	{ "DOUBLE_MARK", 86, 4 },
	-- Shadow Clone T4
	{ "SHADOW_BLADE", 87, 4 },
	{ "CLONED_ARMOR", 88, 4 },
	{ "PERFECT_COPY", 89, 4 },

	-- Huntress T1
	{ "NATURES_BOUNTY", 96 },
	{ "SURVIVALISTS_INTUITION", 97 },
	{ "FOLLOWUP_STRIKE", 98 },
	{ "NATURES_AID", 99 },
	-- Huntress T2
	{ "INVIGORATING_MEAL", 100 },
	{ "LIQUID_NATURE", 101 },
	{ "REJUVENATING_STEPS", 102 },
	{ "HEIGHTENED_SENSES", 103 },
	{ "DURABLE_PROJECTILES", 104 },
	-- Huntress T3
	{ "POINT_BLANK", 105, 3 },
	{ "SEER_SHOT", 106, 3 },
	-- Sniper T3
	{ "FARSIGHT", 107, 3 },
	{ "SHARED_ENCHANTMENT", 108, 3 },
	{ "SHARED_UPGRADES", 109, 3 },
	-- Warden T3
	{ "DURABLE_TIPS", 110, 3 },
	{ "BARKSKIN", 111, 3 },
	{ "SHIELDING_DEW", 112, 3 },
	-- Spectral Blades T4
	{ "FAN_OF_BLADES", 113, 4 },
	{ "PROJECTING_BLADES", 114, 4 },
	{ "SPIRIT_BLADES", 115, 4 },
	-- Natures Power T4
	{ "GROWING_POWER", 116, 4 },
	{ "NATURES_WRATH", 117, 4 },
	{ "WILD_MOMENTUM", 118, 4 },
	-- Spirit Hawk T4
	{ "EAGLE_EYE", 119, 4 },
	{ "GO_FOR_THE_EYES", 120, 4 },
	{ "SWIFT_SPIRIT", 121, 4 },

	-- Duelist T1
	{ "STRENGTHENING_MEAL", 128 },
	{ "ADVENTURERS_INTUITION", 129 },
	{ "PATIENT_STRIKE", 130 },
	{ "AGGRESSIVE_BARRIER", 131 },
	-- Duelist T2
	{ "FOCUSED_MEAL", 132 },
	{ "LIQUID_AGILITY", 133 },
	{ "WEAPON_RECHARGING", 134 },
	{ "LETHAL_HASTE", 135 },
	{ "SWIFT_EQUIP", 136 },
	-- Duelist T3
	{ "PRECISE_ASSAULT", 137, 3 },
	{ "DEADLY_FOLLOWUP", 138, 3 },
	-- Champion T3
	{ "VARIED_CHARGE", 139, 3 },
	{ "TWIN_UPGRADES", 140, 3 },
	{ "COMBINED_LETHALITY", 141, 3 },
	-- Monk T3
	{ "UNENCUMBERED_SPIRIT", 142, 3 },
	{ "MONASTIC_VIGOR", 143, 3 },
	{ "COMBINED_ENERGY", 144, 3 },
	-- Challenge T4
	{ "CLOSE_THE_GAP", 145, 4 },
	{ "INVIGORATING_VICTORY", 146, 4 },
	{ "ELIMINATION_MATCH", 147, 4 },
	-- Elemental Strike T4
	{ "ELEMENTAL_REACH", 148, 4 },
	{ "STRIKING_FORCE", 149, 4 },
	{ "DIRECTED_POWER", 150, 4 },
	-- Feint T4
	{ "FEIGNED_RETREAT", 151, 4 },
	{ "EXPOSE_WEAKNESS", 152, 4 },
	{ "COUNTER_ABILITY", 153, 4 },

	-- Cleric T1
	{ "SATIATED_SPELLS", 160 },
	{ "HOLY_INTUITION", 161 },
	{ "SEARING_LIGHT", 162 },
	{ "SHIELD_OF_LIGHT", 163 },
	-- Cleric T2
	{ "ENLIGHTENING_MEAL", 164 },
	{ "RECALL_INSCRIPTION", 165 },
	{ "SUNRAY", 166 },
	{ "DIVINE_SENSE", 167 },
	{ "BLESS", 168 },
	-- Cleric T3
	{ "CLEANSE", 169, 3 },
	{ "LIGHT_READING", 170, 3 },
	-- Priest T3
	{ "HOLY_LANCE", 171, 3 },
	{ "HALLOWED_GROUND", 172, 3 },
	{ "MNEMONIC_PRAYER", 173, 3 },
	-- Paladin T3
	{ "LAY_ON_HANDS", 174, 3 },
	{ "AURA_OF_PROTECTION", 175, 3 },
	{ "WALL_OF_LIGHT", 176, 3 },
	-- Ascended Form T4
	{ "DIVINE_INTERVENTION", 177, 4 },
	{ "JUDGEMENT", 178, 4 },
	{ "FLASH", 179, 4 },
	-- Trinity T4
	{ "BODY_FORM", 180, 4 },
	{ "MIND_FORM", 181, 4 },
	{ "SPIRIT_FORM", 182, 4 },
	-- Power of Many T4
	{ "BEAMING_RAY", 183, 4 },
	{ "LIFE_LINK", 184, 4 },
	{ "STASIS", 185, 4 },

	-- universal T4
	{ "HEROIC_ENERGY", 26, 4 }, -- See icon() and title() for special logic for this one
	-- Ratmogrify T4
	{ "RATSISTANCE", 215, 4 },
	{ "RATLOMACY", 216, 4 },
	{ "RATFORCEMENTS", 217, 4 },
}, function(self: any, icon: number, maxPoints: number?)
	-- Talent( int icon ) is this(icon, 2)
	self._icon = icon
	self._maxPoints = maxPoints or 2
end)

-- ---------------- nested classes ----------------

local Buff = J.Buff
local FlavourBuff = J.FlavourBuff

local function nested(name: string, super: any): any
	local cls = Class.new(PKG .. "$" .. name, super)
	Talent[name] = cls
	return cls
end

-- icon(), tintIcon() and iconFadePercent() of the many trackers that share them
local function timeIcon(cls: any, r: number, g: number, b: number, fadeOver: number?)
	function cls:icon(): number
		return J.BuffIndicator.TIME
	end
	function cls:tintIcon(icon: any)
		icon:hardlight(r, g, b)
	end
	if fadeOver ~= nil then
		function cls:iconFadePercent(): number
			return math.max(0, f32(self:visualcooldown() / fadeOver))
		end
	end
end

-- the trackers that fade out over 5 turns: Math.max(0, 1f - (visualcooldown() / 5))
local function markIcon(cls: any, icon: string, r: number, g: number, b: number)
	function cls:icon(): number
		return J.BuffIndicator[icon]
	end
	function cls:tintIcon(img: any)
		img:hardlight(r, g, b)
	end
	function cls:iconFadePercent(): number
		return math.max(0, f32(1 - f32(self:visualcooldown() / 5)))
	end
end

-- a tracker with one int field saved under `key`
local function intField(cls: any, field: string, key: string)
	function cls:storeInBundle(bundle: any)
		cls.super.storeInBundle(self, bundle)
		bundle:put(key, self[field])
	end
	function cls:restoreFromBundle(bundle: any)
		cls.super.restoreFromBundle(self, bundle)
		self[field] = bundle:getInt(key)
	end
end

local ImprovisedProjectileCooldown = nested("ImprovisedProjectileCooldown", FlavourBuff)
timeIcon(ImprovisedProjectileCooldown, 0.15, 0.2, 0.5, 50)

nested("LethalMomentumTracker", FlavourBuff)
nested("StrikingWaveTracker", FlavourBuff)

-- the CounterBuff trackers
local function counter(name: string)
	local CounterBuff = J.CounterBuff
	local cls = nested(name, CounterBuff)
	function cls:init()
		CounterBuff.init(self)
		self.revivePersists = true
	end
end
counter("WandPreservationCounter")

local EmpoweredStrikeTracker = nested("EmpoweredStrikeTracker", FlavourBuff)
function EmpoweredStrikeTracker:init()
	FlavourBuff.init(self)
	--blast wave on-hit doesn't resolve instantly, so we delay detaching for it
	self.delayedDetach = false
end

local ProtectiveShadowsTracker = nested("ProtectiveShadowsTracker", Buff)
function ProtectiveShadowsTracker:init()
	Buff.init(self)
	self.barrierInc = 0.5
end

function ProtectiveShadowsTracker:act(): boolean
	local target = self.target
	--barrier every 2/1 turns, to a max of 3/5
	if target:hasTalent(Talent.PROTECTIVE_SHADOWS) and target.invisible > 0 then
		local barrier = J.Buff.affect(target, J.Barrier)
		if barrier ~= nil then
			if barrier:shielding() < 1 + 2 * target:pointsInTalent(Talent.PROTECTIVE_SHADOWS) then
				self.barrierInc = f32(self.barrierInc + f32(0.5 * target:pointsInTalent(Talent.PROTECTIVE_SHADOWS)))
			end
			if self.barrierInc >= 1 then
				self.barrierInc = 0
				barrier:incShield(1)
			else
				barrier:incShield(0) --resets barrier decay
			end
		end
	else
		self:detach()
	end
	self:spend(J.Actor.TICK)
	return true
end

local BARRIER_INC = "barrier_inc"
function ProtectiveShadowsTracker:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(BARRIER_INC, self.barrierInc)
end

function ProtectiveShadowsTracker:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.barrierInc = bundle:getFloat(BARRIER_INC)
end

nested("BountyHunterTracker", FlavourBuff)

local RejuvenatingStepsCooldown = nested("RejuvenatingStepsCooldown", FlavourBuff)
timeIcon(RejuvenatingStepsCooldown, 0, 0.35, 0.15)
function RejuvenatingStepsCooldown:iconFadePercent(): number
	return J.GameMath.gate(
		0,
		f32(self:visualcooldown() / (15 - 5 * J.Dungeon.hero:pointsInTalent(Talent.REJUVENATING_STEPS))),
		1
	)
end

counter("RejuvenatingStepsFurrow")

local SeerShotCooldown = nested("SeerShotCooldown", FlavourBuff)
timeIcon(SeerShotCooldown, 0.7, 0.4, 0.7, 20)
function SeerShotCooldown:icon(): number
	return if self.target:buff(J.RevealedArea) ~= nil then J.BuffIndicator.NONE else J.BuffIndicator.TIME
end

nested("SpiritBladesTracker", FlavourBuff)

local PatientStrikeTracker = nested("PatientStrikeTracker", Buff)
function PatientStrikeTracker:init()
	Buff.init(self)
	self.pos = 0
	self.type = Buff.buffType.POSITIVE
end
timeIcon(PatientStrikeTracker, 0.5, 0, 1)
function PatientStrikeTracker:act(): boolean
	if self.pos ~= self.target.pos then
		self:detach()
	else
		self:spend(J.Actor.TICK)
	end
	return true
end
intField(PatientStrikeTracker, "pos", "pos")

local AggressiveBarrierCooldown = nested("AggressiveBarrierCooldown", FlavourBuff)
timeIcon(AggressiveBarrierCooldown, 0.35, 0, 0.7, 50)

local LiquidAgilEVATracker = nested("LiquidAgilEVATracker", FlavourBuff)
function LiquidAgilEVATracker:init()
	FlavourBuff.init(self)
	--detaches after hero acts, not after mobs act
	self._actPriority = J.Actor.HERO_PRIO + 1
end

local LiquidAgilACCTracker = nested("LiquidAgilACCTracker", FlavourBuff)
function LiquidAgilACCTracker:init()
	FlavourBuff.init(self)
	self.uses = 0
	self.type = Buff.buffType.POSITIVE
end
markIcon(LiquidAgilACCTracker, "INVERT_MARK", 0.5, 0, 1)
intField(LiquidAgilACCTracker, "uses", "uses")

local LethalHasteCooldown = nested("LethalHasteCooldown", FlavourBuff)
timeIcon(LethalHasteCooldown, 0.35, 0, 0.7, 100)

local SwiftEquipCooldown = nested("SwiftEquipCooldown", FlavourBuff)
function SwiftEquipCooldown:init()
	FlavourBuff.init(self)
	self.secondUse = false
end
function SwiftEquipCooldown:hasSecondUse(): boolean
	return self.secondUse
end
function SwiftEquipCooldown:icon(): number
	return J.BuffIndicator.TIME
end
function SwiftEquipCooldown:tintIcon(icon: any)
	if self:hasSecondUse() then
		icon:hardlight(0.85, 0, 1.0)
	else
		icon:hardlight(0.35, 0, 0.7)
	end
end
function SwiftEquipCooldown:iconFadePercent(): number
	return J.GameMath.gate(0, f32(self:visualcooldown() / 20), 1)
end
local SECOND_USE = "second_use"
function SwiftEquipCooldown:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(SECOND_USE, self.secondUse)
end
function SwiftEquipCooldown:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.secondUse = bundle:getBoolean(SECOND_USE)
end

local DeadlyFollowupTracker = nested("DeadlyFollowupTracker", FlavourBuff)
function DeadlyFollowupTracker:init()
	FlavourBuff.init(self)
	self.object = 0
	self.type = Buff.buffType.POSITIVE
end
markIcon(DeadlyFollowupTracker, "INVERT_MARK", 0.5, 0, 1)
intField(DeadlyFollowupTracker, "object", "object")

local PreciseAssaultTracker = nested("PreciseAssaultTracker", FlavourBuff)
function PreciseAssaultTracker:init()
	FlavourBuff.init(self)
	self.type = Buff.buffType.POSITIVE
end
markIcon(PreciseAssaultTracker, "INVERT_MARK", 1, 1, 0.0)

local VariedChargeTracker = nested("VariedChargeTracker", Buff)
function VariedChargeTracker:init()
	Buff.init(self)
	self.weapon = nil
end
local WEAPON = "weapon"
function VariedChargeTracker:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(WEAPON, self.weapon)
end
function VariedChargeTracker:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.weapon = bundle:getClass(WEAPON)
end

local CombinedLethalityAbilityTracker = nested("CombinedLethalityAbilityTracker", FlavourBuff)
function CombinedLethalityAbilityTracker:init()
	FlavourBuff.init(self)
	self.weapon = nil
end

local CombinedEnergyAbilityTracker = nested("CombinedEnergyAbilityTracker", FlavourBuff)
function CombinedEnergyAbilityTracker:init()
	FlavourBuff.init(self)
	self.monkAbilused = false
	self.wepAbilUsed = false
end
local MONK_ABIL_USED = "monk_abil_used"
local WEP_ABIL_USED = "wep_abil_used"
function CombinedEnergyAbilityTracker:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(MONK_ABIL_USED, self.monkAbilused)
	bundle:put(WEP_ABIL_USED, self.wepAbilUsed)
end
function CombinedEnergyAbilityTracker:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.monkAbilused = bundle:getBoolean(MONK_ABIL_USED)
	self.wepAbilUsed = bundle:getBoolean(WEP_ABIL_USED)
end

nested("CounterAbilityTacker", FlavourBuff)

local SatiatedSpellsTracker = nested("SatiatedSpellsTracker", Buff)
function SatiatedSpellsTracker:icon(): number
	return J.BuffIndicator.SPELL_FOOD
end

--used for metamorphed searing light
local SearingLightCooldown = nested("SearingLightCooldown", FlavourBuff)
timeIcon(SearingLightCooldown, 0, 0, 1, 20)

-- tiers 1/2/3/4 start at levels 2/7/13/21
Talent.tierLevelThresholds = J.JArray.of(0, 2, 7, 13, 21, 31)

function Talent:icon(): number
	if self == Talent.HEROIC_ENERGY then
		if J.Ratmogrify.useRatroicEnergy then
			return 218
		end
		local Dungeon = J.Dungeon
		local HeroClass = J.HeroClass
		local cls = if Dungeon.hero ~= nil then Dungeon.hero.heroClass else J.GamesInProgress.selectedClass
		if cls == HeroClass.MAGE then
			return 58
		elseif cls == HeroClass.ROGUE then
			return 90
		elseif cls == HeroClass.HUNTRESS then
			return 122
		elseif cls == HeroClass.DUELIST then
			return 154
		elseif cls == HeroClass.CLERIC then
			return 186
		end
		-- case WARRIOR: default:
		return 26
	else
		return self._icon
	end
end

function Talent:maxPoints(): number
	return self._maxPoints
end

function Talent:title(): string
	local Messages = J.Messages
	if self == Talent.HEROIC_ENERGY and J.Ratmogrify.useRatroicEnergy then
		return Messages.get(self, self:name() .. ".rat_title")
	end
	return Messages.get(self, self:name() .. ".title")
end

-- desc() and desc(metamorphed)
function Talent:desc(metamorphed: boolean?): string
	local Messages = J.Messages
	if metamorphed then
		local metaDesc = Messages.get(self, self:name() .. ".meta_desc")
		if metaDesc ~= Messages.NO_TEXT_FOUND then
			return Messages.get(self, self:name() .. ".desc") .. "\n\n" .. metaDesc
		end
	end
	return Messages.get(self, self:name() .. ".desc")
end

function Talent.onTalentUpgraded(hero: any, talent: any)
	local Dungeon = J.Dungeon
	local HeroClass = J.HeroClass
	local Ring = J.Ring

	--for metamorphosis
	if talent == Talent.IRON_WILL and hero.heroClass ~= HeroClass.WARRIOR then
		J.Buff.affect(hero, J.BrokenSeal.WarriorShield)
	end

	if talent == Talent.VETERANS_INTUITION and hero:pointsInTalent(Talent.VETERANS_INTUITION) == 2 then
		if hero.belongings:armor() ~= nil and not J.ShardOfOblivion.passiveIDDisabled() then
			hero.belongings._armor:identify()
		end
	end
	if talent == Talent.THIEFS_INTUITION and hero:pointsInTalent(Talent.THIEFS_INTUITION) == 2 then
		if Class.isA(hero.belongings._ring, Ring) and not J.ShardOfOblivion.passiveIDDisabled() then
			hero.belongings._ring:identify()
		end
		if Class.isA(hero.belongings._misc, Ring) and not J.ShardOfOblivion.passiveIDDisabled() then
			hero.belongings._misc:identify()
		end
		for _, item in Dungeon.hero.belongings do
			if Class.isA(item, Ring) then
				item:setKnown()
			end
		end
	end
	if talent == Talent.THIEFS_INTUITION and hero:pointsInTalent(Talent.THIEFS_INTUITION) == 1 then
		if Class.isA(hero.belongings._ring, Ring) then
			hero.belongings._ring:setKnown()
		end
		if Class.isA(hero.belongings._misc, Ring) then
			hero.belongings._misc:setKnown()
		end
	end
	if talent == Talent.ADVENTURERS_INTUITION and hero:pointsInTalent(Talent.ADVENTURERS_INTUITION) == 2 then
		if hero.belongings:weapon() ~= nil and not J.ShardOfOblivion.passiveIDDisabled() then
			hero.belongings:weapon():identify()
		end
		if hero.belongings:secondWep() ~= nil and not J.ShardOfOblivion.passiveIDDisabled() then
			hero.belongings:secondWep():identify()
		end
	end

	if talent == Talent.PROTECTIVE_SHADOWS and hero.invisible > 0 then
		J.Buff.affect(hero, Talent.ProtectiveShadowsTracker)
	end

	if talent == Talent.LIGHT_CLOAK and hero.heroClass == HeroClass.ROGUE then
		for _, item in Dungeon.hero.belongings.backpack do
			if Class.isA(item, J.CloakOfShadows) then
				if not hero.belongings:lostInventory() or item:keptThroughLostInventory() then
					item:activate(Dungeon.hero)
				end
			end
		end
	end

	if talent == Talent.HEIGHTENED_SENSES or talent == Talent.FARSIGHT or talent == Talent.DIVINE_SENSE then
		Dungeon.observe()
		Dungeon.hero:checkVisibleMobs()
	end

	if
		talent == Talent.TWIN_UPGRADES
		or talent == Talent.DESPERATE_POWER
		or talent == Talent.STRONGMAN
		or talent == Talent.DURABLE_PROJECTILES
	then
		J.Item.updateQuickslot()
	end

	if talent == Talent.UNENCUMBERED_SPIRIT and hero:pointsInTalent(talent) == 3 then
		local toGive = Class.make(J.ClothArmor):identify()
		if not toGive:collect() then
			Dungeon.level:drop(toGive, hero.pos).sprite:drop()
		end
		toGive = Class.make(J.Gloves)
		if toGive ~= nil then
			toGive = toGive:identify()
			if not toGive:collect() then
				Dungeon.level:drop(toGive, hero.pos).sprite:drop()
			end
		end
	end

	if talent == Talent.LIGHT_READING and hero.heroClass == HeroClass.CLERIC then
		for _, item in Dungeon.hero.belongings.backpack do
			if Class.isA(item, J.HolyTome) then
				if not hero.belongings:lostInventory() or item:keptThroughLostInventory() then
					item:activate(Dungeon.hero)
				end
			end
		end
	end

	--if we happen to have spirit form applied with a ring of might
	if talent == Talent.SPIRIT_FORM then
		Dungeon.hero:updateHT(false)
	end
end

counter("CachedRationsDropped")
counter("NatureBerriesDropped")

function Talent.onFoodEaten(hero: any, _foodVal: number, foodSource: any)
	local HeroClass = J.HeroClass
	local SpellSprite = J.SpellSprite

	if hero:hasTalent(Talent.HEARTY_MEAL) then
		--4/6 HP healed, when hero is below 33% health (with a little rounding up)
		if f32(hero.HP / hero.HT) < f32(0.334) then
			local healing = 2 + 2 * hero:pointsInTalent(Talent.HEARTY_MEAL)
			hero.HP = math.min(hero.HP + healing, hero.HT)
			hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(healing), J.FloatingText.HEALING)
		end
	end
	if hero:hasTalent(Talent.IRON_STOMACH) then
		if hero:cooldown() > 0 then
			J.Buff.affect(hero, Talent.WarriorFoodImmunity, hero:cooldown())
		end
	end
	if hero:hasTalent(Talent.EMPOWERING_MEAL) then
		--2/3 bonus wand damage for next 3 zaps
		J.Buff.affect(hero, J.WandEmpower):set(1 + hero:pointsInTalent(Talent.EMPOWERING_MEAL), 3)
		J.ScrollOfRecharging.charge(hero)
	end
	local wandChargeTurns = 0
	if hero:hasTalent(Talent.ENERGIZING_MEAL) then
		--5/8 turns of recharging
		wandChargeTurns += 2 + 3 * hero:pointsInTalent(Talent.ENERGIZING_MEAL)
	end
	local artifactChargeTurns = 0
	if hero:hasTalent(Talent.MYSTICAL_MEAL) then
		--3/5 turns of recharging
		artifactChargeTurns += 1 + 2 * hero:pointsInTalent(Talent.MYSTICAL_MEAL)
	end
	if hero:hasTalent(Talent.INVIGORATING_MEAL) then
		--effectively 1/2 turns of haste
		J.Buff.prolong(hero, J.Haste, f32(f32(0.67) + hero:pointsInTalent(Talent.INVIGORATING_MEAL)))
	end
	if hero:hasTalent(Talent.STRENGTHENING_MEAL) then
		--3 bonus physical damage for next 2/3 attacks
		J.Buff.affect(hero, J.PhysicalEmpower):set(3, 1 + hero:pointsInTalent(Talent.STRENGTHENING_MEAL))
	end
	if hero:hasTalent(Talent.FOCUSED_MEAL) then
		if hero.heroClass == HeroClass.DUELIST then
			--0.67/1 charge for the duelist
			J.Buff
				.affect(hero, J.MeleeWeapon.Charger)
				:gainCharge(f32((hero:pointsInTalent(Talent.FOCUSED_MEAL) + 1) / 3))
			J.ScrollOfRecharging.charge(hero)
		else
			-- lvl/3 / lvl/2 bonus dmg on next hit for other classes
			J.Buff
				.affect(hero, J.PhysicalEmpower)
				:set(Jm.round(f32(hero.lvl / (4 - hero:pointsInTalent(Talent.FOCUSED_MEAL)))), 1)
		end
	end
	if hero:hasTalent(Talent.SATIATED_SPELLS) then
		if hero.heroClass == HeroClass.CLERIC then
			J.Buff.affect(hero, Talent.SatiatedSpellsTracker)
		else
			--3/5 shielding, delayed up to 10 turns
			local amount = 1 + 2 * hero:pointsInTalent(Talent.SATIATED_SPELLS)
			local b = J.Buff.affect(hero, J.Barrier)
			if b ~= nil and b:shielding() <= amount then
				b:setShield(amount)
				b:delay(math.max(f32(10 - b:cooldown()), 0))
			end
		end
	end
	if hero:hasTalent(Talent.ENLIGHTENING_MEAL) then
		if hero.heroClass == HeroClass.CLERIC then
			local tome = hero.belongings:getItem(J.HolyTome)
			if tome ~= nil then
				-- 2/3 of a charge at +1, 1 full charge at +2
				tome:directCharge(f32((1 + hero:pointsInTalent(Talent.ENLIGHTENING_MEAL)) / 3))
				J.ScrollOfRecharging.charge(hero)
			end
		else
			--2/3 turns of recharging, both kinds
			wandChargeTurns += 1 + hero:pointsInTalent(Talent.ENLIGHTENING_MEAL)
			artifactChargeTurns += 1 + hero:pointsInTalent(Talent.ENLIGHTENING_MEAL)
		end
	end

	--we process these at the end as they can stack together from some talents
	if wandChargeTurns > 0 then
		J.Buff.prolong(hero, J.Recharging, wandChargeTurns)
		J.ScrollOfRecharging.charge(hero)
		SpellSprite.show(hero, SpellSprite.CHARGE)
	end
	if artifactChargeTurns > 0 then
		local buff = J.Buff.affect(hero, J.ArtifactRecharge)
		if buff ~= nil and buff:left() < artifactChargeTurns then
			buff:set(artifactChargeTurns).ignoreHornOfPlenty = Class.isA(foodSource, J.HornOfPlenty)
		end
		J.ScrollOfRecharging.charge(hero)
		SpellSprite.show(hero, SpellSprite.CHARGE, 0, 1, 1)
	end
end

local WarriorFoodImmunity = nested("WarriorFoodImmunity", FlavourBuff)
function WarriorFoodImmunity:init()
	FlavourBuff.init(self)
	self._actPriority = J.Actor.HERO_PRIO + 1
end

function Talent.itemIDSpeedFactor(hero: any, item: any): number
	local factor = 1

	-- Affected by both Warrior(1.75x/2.5x) and Duelist(2.5x/inst.) talents
	if Class.isA(item, J.MeleeWeapon) then
		factor = f32(factor * f32(1 + f32(1.5 * hero:pointsInTalent(Talent.ADVENTURERS_INTUITION)))) --instant at +2 (see onItemEquipped)
		factor = f32(factor * f32(1 + f32(0.75 * hero:pointsInTalent(Talent.VETERANS_INTUITION))))
	end
	-- Affected by both Warrior(2.5x/inst.) and Duelist(1.75x/2.5x) talents
	if Class.isA(item, J.Armor) then
		factor = f32(factor * f32(1 + f32(0.75 * hero:pointsInTalent(Talent.ADVENTURERS_INTUITION))))
		factor = f32(factor * (1 + hero:pointsInTalent(Talent.VETERANS_INTUITION))) --instant at +2 (see onItemEquipped)
	end
	-- 3x/instant for Mage (see Wand.wandUsed())
	if Class.isA(item, J.Wand) then
		factor = f32(factor * f32(1 + f32(2.0 * hero:pointsInTalent(Talent.SCHOLARS_INTUITION))))
	end
	-- 3x/instant speed with Huntress talent (see MissileWeapon.proc)
	if Class.isA(item, J.MissileWeapon) then
		factor = f32(factor * f32(1 + f32(2.0 * hero:pointsInTalent(Talent.SURVIVALISTS_INTUITION))))
	end
	-- 2x/instant for Rogue (see onItemEqupped), also id's type on equip/on pickup
	if Class.isA(item, J.Ring) then
		factor = f32(factor * (1 + hero:pointsInTalent(Talent.THIEFS_INTUITION)))
	end
	return factor
end

function Talent.onPotionUsed(hero: any, cell: number, factor: number)
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain

	if hero:hasTalent(Talent.LIQUID_WILLPOWER) then
		-- 6.5/10% of max HP
		local shieldToGive = Jm.round(
			f32(
				f32(factor * hero.HT) * f32(f32(0.030) + f32(f32(0.035) * hero:pointsInTalent(Talent.LIQUID_WILLPOWER)))
			)
		)
		hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(shieldToGive), J.FloatingText.SHIELDING)
		local barrier = J.Buff.affect(hero, J.Barrier)
		if barrier ~= nil then
			barrier:setShield(shieldToGive)
		end
	end
	if hero:hasTalent(Talent.LIQUID_NATURE) then
		local grassCells = Class.make(J.ArrayList)
		for _, i in J.PathFinder.NEIGHBOURS9 do
			grassCells:add(cell + i)
		end
		J.Random.shuffleList(grassCells)
		for _, grassCell in grassCells do
			local ch = J.Actor.findChar(grassCell)
			if ch ~= nil and ch.alignment == J.Char.Alignment.ENEMY then
				--1/2 turns of roots
				J.Buff.affect(ch, J.Roots, f32(factor * hero:pointsInTalent(Talent.LIQUID_NATURE)))
			end
			if
				Dungeon.level.map[grassCell] == Terrain.EMPTY
				or Dungeon.level.map[grassCell] == Terrain.EMBERS
				or Dungeon.level.map[grassCell] == Terrain.EMPTY_DECO
			then
				J.Level.set(grassCell, Terrain.GRASS)
				J.GameScene.updateMap(grassCell)
			end
			J.CellEmitter.get(grassCell):burst(J.LeafParticle.LEVEL_SPECIFIC, 4)
		end
		-- 4/6 cells total
		local totalGrassCells = Jm.toInt(f32(factor * (2 + 2 * hero:pointsInTalent(Talent.LIQUID_NATURE))))
		while grassCells:size() > totalGrassCells do
			grassCells:removeAt(0)
		end
		for _, grassCell in grassCells do
			local t = Dungeon.level.map[grassCell]
			if
				(
					t == Terrain.EMPTY
					or t == Terrain.EMPTY_DECO
					or t == Terrain.EMBERS
					or t == Terrain.GRASS
					or t == Terrain.FURROWED_GRASS
				) and Dungeon.level.plants:get(grassCell) == nil
			then
				J.Level.set(grassCell, Terrain.HIGH_GRASS)
				J.GameScene.updateMap(grassCell)
			end
		end
		Dungeon.observe()
	end
	if hero:hasTalent(Talent.LIQUID_AGILITY) then
		J.Buff.prolong(hero, Talent.LiquidAgilEVATracker, f32(hero:cooldown() + math.max(0, f32(factor - 1))))
		if factor >= 0.5 then
			J.Buff.prolong(hero, Talent.LiquidAgilACCTracker, 5).uses = Jm.round(factor)
		end
	end
end

function Talent.onScrollUsed(hero: any, _pos: number, factor: number, cls: any)
	local HeroClass = J.HeroClass
	if hero:hasTalent(Talent.INSCRIBED_POWER) then
		-- 2/3 empowered wand zaps
		J.Buff
			.affect(hero, J.ScrollEmpower)
			:reset(Jm.toInt(f32(factor * (1 + hero:pointsInTalent(Talent.INSCRIBED_POWER)))))
	end
	if hero:hasTalent(Talent.INSCRIBED_STEALTH) then
		-- 3/5 turns of stealth
		J.Buff.affect(hero, J.Invisibility, f32(factor * (1 + 2 * hero:pointsInTalent(Talent.INSCRIBED_STEALTH))))
		J.Sample.INSTANCE:play(J.Assets.Sounds.MELD)
	end
	if hero:hasTalent(Talent.RECALL_INSCRIPTION) and Class.extends(cls, J.Scroll) and cls ~= J.ScrollOfUpgrade then
		if hero.heroClass == HeroClass.CLERIC then
			local tracker = J.Buff.prolong(
				hero,
				J.RecallInscription.UsedItemTracker,
				if hero:pointsInTalent(Talent.RECALL_INSCRIPTION) == 2 then 300 else 10
			)
			if tracker ~= nil then
				tracker.item = cls
			end
		else
			-- 10/15%
			if J.Random.Int(20) < 1 + hero:pointsInTalent(Talent.RECALL_INSCRIPTION) then
				J.Item.newInstance(cls):collect()
				J.GLog.p(J.Messages.get(Talent, Talent.RECALL_INSCRIPTION:name() .. ".refunded"))
			end
		end
	end
end

function Talent.onRunestoneUsed(hero: any, _pos: number, cls: any)
	local HeroClass = J.HeroClass
	if hero:hasTalent(Talent.RECALL_INSCRIPTION) and Class.extends(cls, J.Runestone) then
		if hero.heroClass == HeroClass.CLERIC then
			local tracker = J.Buff.prolong(
				hero,
				J.RecallInscription.UsedItemTracker,
				if hero:pointsInTalent(Talent.RECALL_INSCRIPTION) == 2 then 300 else 10
			)
			if tracker ~= nil then
				tracker.item = cls
			end
		else
			--don't trigger on 1st intuition use
			if cls == J.StoneOfIntuition and hero:buff(J.StoneOfIntuition.IntuitionUseTracker) ~= nil then
				return
			end
			-- 10/15%
			if J.Random.Int(20) < 1 + hero:pointsInTalent(Talent.RECALL_INSCRIPTION) then
				J.Item.newInstance(cls):collect()
				J.GLog.p(J.Messages.get(Talent, Talent.RECALL_INSCRIPTION:name() .. ".refunded"))
			end
		end
	end
end

function Talent.onArtifactUsed(hero: any)
	local Dungeon = J.Dungeon
	local HeroClass = J.HeroClass
	if hero:hasTalent(Talent.ENHANCED_RINGS) then
		J.Buff.prolong(hero, J.EnhancedRings, f32(3 * hero:pointsInTalent(Talent.ENHANCED_RINGS)))
	end

	if Dungeon.hero.heroClass ~= HeroClass.CLERIC and Dungeon.hero:hasTalent(Talent.DIVINE_SENSE) then
		J.Buff.prolong(Dungeon.hero, J.DivineSense.DivineSenseTracker, f32(Dungeon.hero:cooldown() + 1))
	end

	-- 10/20/30%
	if
		Dungeon.hero.heroClass ~= HeroClass.CLERIC
		and Dungeon.hero:hasTalent(Talent.CLEANSE)
		and J.Random.Int(10) < Dungeon.hero:pointsInTalent(Talent.CLEANSE)
	then
		local removed = false
		for _, b in Dungeon.hero:buffs() do
			if b.type == Buff.buffType.NEGATIVE and not Class.isA(b, J.LostInventory) then
				b:detach()
				removed = true
			end
		end
		if removed and Dungeon.hero.sprite ~= nil then
			local Flare = J.Flare
			Flare(6, 32):color(0xFF4CD2, true):show(Dungeon.hero.sprite, 2)
		end
	end
end

function Talent.onItemEquipped(hero: any, item: any)
	local identify = false
	if hero:pointsInTalent(Talent.VETERANS_INTUITION) == 2 and Class.isA(item, J.Armor) then
		identify = true
	end
	if hero:hasTalent(Talent.THIEFS_INTUITION) and Class.isA(item, J.Ring) then
		if hero:pointsInTalent(Talent.THIEFS_INTUITION) == 2 then
			identify = true
		end
		item:setKnown()
	end
	if hero:pointsInTalent(Talent.ADVENTURERS_INTUITION) == 2 and Class.isA(item, J.Weapon) then
		identify = true
	end

	if identify then
		if J.ShardOfOblivion.passiveIDDisabled() then
			-- selene: allow(if_same_then_else)
			if Class.isA(item, J.Weapon) then
				item:setIDReady()
			elseif Class.isA(item, J.Armor) then
				item:setIDReady()
			elseif Class.isA(item, J.Ring) then
				item:setIDReady()
			end
		else
			item:identify()
		end
	end
end

function Talent.onItemCollected(hero: any, item: any)
	if hero:pointsInTalent(Talent.THIEFS_INTUITION) == 2 then
		if Class.isA(item, J.Ring) then
			item:setKnown()
		end
	end
end

function Talent.onAttackProc(hero: any, enemy: any, dmg: number): number
	local Random = J.Random
	local Alignment = J.Char.Alignment
	local MissileWeapon = J.MissileWeapon

	if hero:hasTalent(Talent.PROVOKED_ANGER) and hero:buff(Talent.ProvokedAngerTracker) ~= nil then
		dmg += 1 + 2 * hero:pointsInTalent(Talent.PROVOKED_ANGER)
		hero:buff(Talent.ProvokedAngerTracker):detach()
	end

	if hero:hasTalent(Talent.LINGERING_MAGIC) and hero:buff(Talent.LingeringMagicTracker) ~= nil then
		dmg += Random.IntRange(hero:pointsInTalent(Talent.LINGERING_MAGIC), 2)
		hero:buff(Talent.LingeringMagicTracker):detach()
	end

	if
		hero:hasTalent(Talent.SUCKER_PUNCH)
		and Class.isA(enemy, J.Mob)
		and enemy:surprisedBy(hero)
		and enemy:buff(Talent.SuckerPunchTracker) == nil
	then
		dmg += Random.IntRange(hero:pointsInTalent(Talent.SUCKER_PUNCH), 2)
		J.Buff.affect(enemy, Talent.SuckerPunchTracker)
	end

	if hero:hasTalent(Talent.FOLLOWUP_STRIKE) and enemy:isAlive() and enemy.alignment == Alignment.ENEMY then
		if Class.isA(hero.belongings:attackingWeapon(), MissileWeapon) then
			J.Buff.prolong(hero, Talent.FollowupStrikeTracker, 5).object = enemy:id()
		elseif
			hero:buff(Talent.FollowupStrikeTracker) ~= nil
			and hero:buff(Talent.FollowupStrikeTracker).object == enemy:id()
		then
			dmg += 1 + hero:pointsInTalent(Talent.FOLLOWUP_STRIKE)
			hero:buff(Talent.FollowupStrikeTracker):detach()
		end
	end

	if
		hero:buff(Talent.SpiritBladesTracker) ~= nil
		and Random.Int(10) < 3 * hero:pointsInTalent(Talent.SPIRIT_BLADES)
	then
		local bow = hero.belongings:getItem(J.SpiritBow)
		if bow ~= nil then
			dmg = bow:proc(hero, enemy, dmg)
		end
		hero:buff(Talent.SpiritBladesTracker):detach()
	end

	if hero:hasTalent(Talent.PATIENT_STRIKE) then
		if
			hero:buff(Talent.PatientStrikeTracker) ~= nil
			and not Class.isA(hero.belongings:attackingWeapon(), MissileWeapon)
		then
			hero:buff(Talent.PatientStrikeTracker):detach()
			dmg += Random.IntRange(hero:pointsInTalent(Talent.PATIENT_STRIKE), 2)
		end
	end

	if hero:hasTalent(Talent.DEADLY_FOLLOWUP) and enemy.alignment == Alignment.ENEMY then
		if Class.isA(hero.belongings:attackingWeapon(), MissileWeapon) then
			if not Class.isA(hero.belongings:attackingWeapon(), J.SpiritBow.SpiritArrow) then
				J.Buff.prolong(hero, Talent.DeadlyFollowupTracker, 5).object = enemy:id()
			end
		elseif
			hero:buff(Talent.DeadlyFollowupTracker) ~= nil
			and hero:buff(Talent.DeadlyFollowupTracker).object == enemy:id()
		then
			dmg = Jm.round(f32(dmg * f32(1.0 + f32(f32(0.1) * hero:pointsInTalent(Talent.DEADLY_FOLLOWUP)))))
		end
	end

	return dmg
end

local ProvokedAngerTracker = nested("ProvokedAngerTracker", FlavourBuff)
function ProvokedAngerTracker:init()
	FlavourBuff.init(self)
	self.type = Buff.buffType.POSITIVE
end
markIcon(ProvokedAngerTracker, "WEAPON", 1.43, 1.43, 1.43)

local LingeringMagicTracker = nested("LingeringMagicTracker", FlavourBuff)
function LingeringMagicTracker:init()
	FlavourBuff.init(self)
	self.type = Buff.buffType.POSITIVE
end
markIcon(LingeringMagicTracker, "WEAPON", 1.43, 1.43, 0)

nested("SuckerPunchTracker", Buff)

local FollowupStrikeTracker = nested("FollowupStrikeTracker", FlavourBuff)
function FollowupStrikeTracker:init()
	FlavourBuff.init(self)
	self.object = 0
	self.type = Buff.buffType.POSITIVE
end
markIcon(FollowupStrikeTracker, "INVERT_MARK", 0, 0.75, 1)
intField(FollowupStrikeTracker, "object", "object")

Talent.MAX_TALENT_TIERS = 4

-- the talents of one tier, as Collections.addAll(tierTalents, ...)
local function addAll(list: any, ...: string)
	for _, name in { ... } do
		list:add(Talent[name])
	end
end

-- initClassTalents(hero), (cls, talents) and (cls, talents, replacements)
function Talent.initClassTalents(cls: any, talents: any?, replacements: any?)
	if talents == nil then
		local hero = cls
		Talent.initClassTalents(hero.heroClass, hero.talents, hero.metamorphedTalents)
		return
	end
	local replacing: any = if replacements ~= nil then replacements else Class.make(J.LinkedHashMap)
	local HeroClass = J.HeroClass

	while talents:size() < Talent.MAX_TALENT_TIERS do
		talents:add(Class.make(J.LinkedHashMap))
	end

	local tierTalents = Class.make(J.ArrayList)

	local function fill(tier: number)
		for _, talent in tierTalents do
			if replacing:containsKey(talent) then
				talent = replacing:get(talent)
			end
			talents:get(tier):put(talent, 0)
		end
		tierTalents:clear()
	end

	--tier 1
	if cls == HeroClass.MAGE then
		addAll(tierTalents, "EMPOWERING_MEAL", "SCHOLARS_INTUITION", "LINGERING_MAGIC", "BACKUP_BARRIER")
	elseif cls == HeroClass.ROGUE then
		addAll(tierTalents, "CACHED_RATIONS", "THIEFS_INTUITION", "SUCKER_PUNCH", "PROTECTIVE_SHADOWS")
	elseif cls == HeroClass.HUNTRESS then
		addAll(tierTalents, "NATURES_BOUNTY", "SURVIVALISTS_INTUITION", "FOLLOWUP_STRIKE", "NATURES_AID")
	elseif cls == HeroClass.DUELIST then
		addAll(tierTalents, "STRENGTHENING_MEAL", "ADVENTURERS_INTUITION", "PATIENT_STRIKE", "AGGRESSIVE_BARRIER")
	elseif cls == HeroClass.CLERIC then
		addAll(tierTalents, "SATIATED_SPELLS", "HOLY_INTUITION", "SEARING_LIGHT", "SHIELD_OF_LIGHT")
	else -- case WARRIOR: default:
		addAll(tierTalents, "HEARTY_MEAL", "VETERANS_INTUITION", "PROVOKED_ANGER", "IRON_WILL")
	end
	fill(0)

	--tier 2
	if cls == HeroClass.MAGE then
		addAll(
			tierTalents,
			"ENERGIZING_MEAL",
			"INSCRIBED_POWER",
			"WAND_PRESERVATION",
			"ARCANE_VISION",
			"SHIELD_BATTERY"
		)
	elseif cls == HeroClass.ROGUE then
		addAll(tierTalents, "MYSTICAL_MEAL", "INSCRIBED_STEALTH", "WIDE_SEARCH", "SILENT_STEPS", "ROGUES_FORESIGHT")
	elseif cls == HeroClass.HUNTRESS then
		addAll(
			tierTalents,
			"INVIGORATING_MEAL",
			"LIQUID_NATURE",
			"REJUVENATING_STEPS",
			"HEIGHTENED_SENSES",
			"DURABLE_PROJECTILES"
		)
	elseif cls == HeroClass.DUELIST then
		addAll(tierTalents, "FOCUSED_MEAL", "LIQUID_AGILITY", "WEAPON_RECHARGING", "LETHAL_HASTE", "SWIFT_EQUIP")
	elseif cls == HeroClass.CLERIC then
		addAll(tierTalents, "ENLIGHTENING_MEAL", "RECALL_INSCRIPTION", "SUNRAY", "DIVINE_SENSE", "BLESS")
	else -- case WARRIOR: default:
		addAll(
			tierTalents,
			"IRON_STOMACH",
			"LIQUID_WILLPOWER",
			"RUNIC_TRANSFERENCE",
			"LETHAL_MOMENTUM",
			"IMPROVISED_PROJECTILES"
		)
	end
	fill(1)

	--tier 3
	if cls == HeroClass.MAGE then
		addAll(tierTalents, "DESPERATE_POWER", "ALLY_WARP")
	elseif cls == HeroClass.ROGUE then
		addAll(tierTalents, "ENHANCED_RINGS", "LIGHT_CLOAK")
	elseif cls == HeroClass.HUNTRESS then
		addAll(tierTalents, "POINT_BLANK", "SEER_SHOT")
	elseif cls == HeroClass.DUELIST then
		addAll(tierTalents, "PRECISE_ASSAULT", "DEADLY_FOLLOWUP")
	elseif cls == HeroClass.CLERIC then
		addAll(tierTalents, "CLEANSE", "LIGHT_READING")
	else -- case WARRIOR: default:
		addAll(tierTalents, "HOLD_FAST", "STRONGMAN")
	end
	fill(2)

	--tier4
	--TBD
end

-- initSubclassTalents(hero) and (cls, talents)
function Talent.initSubclassTalents(cls: any, talents: any?)
	if talents == nil then
		local hero = cls
		Talent.initSubclassTalents(hero.subClass, hero.talents)
		return
	end
	local HeroSubClass = J.HeroSubClass
	if cls == HeroSubClass.NONE then
		return
	end

	while talents:size() < Talent.MAX_TALENT_TIERS do
		talents:add(Class.make(J.LinkedHashMap))
	end

	local tierTalents = Class.make(J.ArrayList)

	--tier 3
	if cls == HeroSubClass.GLADIATOR then
		addAll(tierTalents, "CLEAVE", "LETHAL_DEFENSE", "ENHANCED_COMBO")
	elseif cls == HeroSubClass.BATTLEMAGE then
		addAll(tierTalents, "EMPOWERED_STRIKE", "MYSTICAL_CHARGE", "EXCESS_CHARGE")
	elseif cls == HeroSubClass.WARLOCK then
		addAll(tierTalents, "SOUL_EATER", "SOUL_SIPHON", "NECROMANCERS_MINIONS")
	elseif cls == HeroSubClass.ASSASSIN then
		addAll(tierTalents, "ENHANCED_LETHALITY", "ASSASSINS_REACH", "BOUNTY_HUNTER")
	elseif cls == HeroSubClass.FREERUNNER then
		addAll(tierTalents, "EVASIVE_ARMOR", "PROJECTILE_MOMENTUM", "SPEEDY_STEALTH")
	elseif cls == HeroSubClass.SNIPER then
		addAll(tierTalents, "FARSIGHT", "SHARED_ENCHANTMENT", "SHARED_UPGRADES")
	elseif cls == HeroSubClass.WARDEN then
		addAll(tierTalents, "DURABLE_TIPS", "BARKSKIN", "SHIELDING_DEW")
	elseif cls == HeroSubClass.CHAMPION then
		addAll(tierTalents, "VARIED_CHARGE", "TWIN_UPGRADES", "COMBINED_LETHALITY")
	elseif cls == HeroSubClass.MONK then
		addAll(tierTalents, "UNENCUMBERED_SPIRIT", "MONASTIC_VIGOR", "COMBINED_ENERGY")
	elseif cls == HeroSubClass.PRIEST then
		addAll(tierTalents, "HOLY_LANCE", "HALLOWED_GROUND", "MNEMONIC_PRAYER")
	elseif cls == HeroSubClass.PALADIN then
		addAll(tierTalents, "LAY_ON_HANDS", "AURA_OF_PROTECTION", "WALL_OF_LIGHT")
	else -- case BERSERKER: default:
		addAll(tierTalents, "ENDLESS_RAGE", "DEATHLESS_FURY", "ENRAGED_CATALYST")
	end
	for _, talent in tierTalents do
		talents:get(2):put(talent, 0)
	end
	tierTalents:clear()
end

-- initArmorTalents(hero) and (abil, talents)
function Talent.initArmorTalents(abil: any, talents: any?)
	if talents == nil then
		local hero = abil
		Talent.initArmorTalents(hero.armorAbility, hero.talents)
		return
	end
	if abil == nil then
		return
	end

	while talents:size() < Talent.MAX_TALENT_TIERS do
		talents:add(Class.make(J.LinkedHashMap))
	end

	for _, t in abil:talents() do
		talents:get(3):put(t, 0)
	end
end

local TALENT_TIER = "talents_tier_"

function Talent.storeTalentsInBundle(bundle: any, hero: any)
	local Bundle = J.Bundle
	for i = 0, Talent.MAX_TALENT_TIERS - 1 do
		local tier = hero.talents:get(i)
		local tierBundle = Class.make(Bundle)

		for _, talent in tier:keySet():toArray() do
			if tier:get(talent) > 0 then
				tierBundle:put(talent:name(), tier:get(talent))
			end
			if tierBundle:contains(talent:name()) then
				tier:put(talent, math.min(tierBundle:getInt(talent:name()), talent:maxPoints()))
			end
		end
		bundle:put(TALENT_TIER .. (i + 1), tierBundle)
	end

	local replacementsBundle = Class.make(Bundle)
	for t, v in hero.metamorphedTalents do
		replacementsBundle:put(t:name(), v)
	end
	bundle:put("replacements", replacementsBundle)
end

local removedTalents = Class.make(J.HashSet)
--nothing atm

local renamedTalents = Class.make(J.HashMap)
--nothing atm

function Talent.restoreTalentsFromBundle(bundle: any, hero: any)
	if bundle:contains("replacements") then
		local replacements = bundle:getBundle("replacements")
		for _, key in replacements:getKeys() do
			local value = replacements:getString(key)
			if renamedTalents:containsKey(key) then
				key = renamedTalents:get(key)
			end
			if renamedTalents:containsKey(value) then
				value = renamedTalents:get(value)
			end
			if not removedTalents:contains(key) and not removedTalents:contains(value) then
				local ok, err = pcall(function()
					hero.metamorphedTalents:put(Talent.valueOf(key), Talent.valueOf(value))
				end)
				if not ok then
					if Jm.catches(err) then
						J.ShatteredPixelDungeon.reportException(err)
					else
						error(err, 0)
					end
				end
			end
		end
	end

	if hero.heroClass ~= nil then
		Talent.initClassTalents(hero)
	end
	if hero.subClass ~= nil then
		Talent.initSubclassTalents(hero)
	end
	if hero.armorAbility ~= nil then
		Talent.initArmorTalents(hero)
	end

	for i = 0, Talent.MAX_TALENT_TIERS - 1 do
		local tier = hero.talents:get(i)
		local tierBundle = if bundle:contains(TALENT_TIER .. (i + 1))
			then bundle:getBundle(TALENT_TIER .. (i + 1))
			else nil

		if tierBundle ~= nil then
			for _, tName in tierBundle:getKeys() do
				local points = tierBundle:getInt(tName)
				if renamedTalents:containsKey(tName) then
					tName = renamedTalents:get(tName)
				end
				if not removedTalents:contains(tName) then
					local ok, err = pcall(function()
						local talent = Talent.valueOf(tName)
						if tier:containsKey(talent) then
							tier:put(talent, math.min(points, talent:maxPoints()))
						end
					end)
					if not ok then
						if Jm.catches(err) then
							J.ShatteredPixelDungeon.reportException(err)
						else
							error(err, 0)
						end
					end
				end
			end
		end
	end
end

return Talent
