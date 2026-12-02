-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/rings/Ring.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's protected field `buff` shares its name with the method `buff()`, so the field is `_buff`
-- (docs/PORTING.md section 3). The static gems are made on first use (Ring.gems()), as Potion's
-- colours are. RingBuff is a non-static inner class: it is marked with Class.inner and keeps its
-- ring (Java's Ring.this) in `ring`; each ring's own buff class extends it and is made with the
-- ring.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local KindofMisc = J.KindofMisc
local Ring = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.Ring", KindofMisc)

local f32 = Jm.f32

local gems: any = nil
function Ring.gems(): any
	if gems == nil then
		local ItemSpriteSheet = J.ItemSpriteSheet
		gems = Class.make(J.LinkedHashMap)
		gems:put("garnet", ItemSpriteSheet.RING_GARNET or 0)
		gems:put("ruby", ItemSpriteSheet.RING_RUBY or 0)
		gems:put("topaz", ItemSpriteSheet.RING_TOPAZ or 0)
		gems:put("emerald", ItemSpriteSheet.RING_EMERALD or 0)
		gems:put("onyx", ItemSpriteSheet.RING_ONYX or 0)
		gems:put("opal", ItemSpriteSheet.RING_OPAL or 0)
		gems:put("tourmaline", ItemSpriteSheet.RING_TOURMALINE or 0)
		gems:put("sapphire", ItemSpriteSheet.RING_SAPPHIRE or 0)
		gems:put("amethyst", ItemSpriteSheet.RING_AMETHYST or 0)
		gems:put("quartz", ItemSpriteSheet.RING_QUARTZ or 0)
		gems:put("agate", ItemSpriteSheet.RING_AGATE or 0)
		gems:put("diamond", ItemSpriteSheet.RING_DIAMOND or 0)
	end
	return gems
end

Ring.handler = nil :: any

function Ring.initGems()
	Ring.handler = Class.make(J.ItemStatusHandler, J.Generator.Category.RING.classes, Ring.gems())
end

function Ring.clearGems()
	Ring.handler = nil
end

function Ring.save(bundle: any)
	Ring.handler:save(bundle)
end

function Ring.saveSelectively(bundle: any, items: any)
	Ring.handler:saveSelectively(bundle, items)
end

function Ring.restore(bundle: any)
	Ring.handler = Class.make(J.ItemStatusHandler, J.Generator.Category.RING.classes, Ring.gems(), bundle)
end

function Ring:init()
	KindofMisc.init(self)
	self._buff = nil
	self.buffClass = nil

	self.gem = nil

	--rings cannot be 'used' like other equipment, so they ID purely based on exp
	self.levelsToID = 1

	--anonymous rings are always IDed, do not affect ID status,
	--and their sprite is replaced by a placeholder if they are not known,
	--useful for items that appear in UIs, or which are only spawned for their effects
	self.anonymous = false

	self:reset()
end

function Ring:anonymize()
	if not self:isKnown() then
		self._image = J.ItemSpriteSheet.RING_HOLDER or 0
	end
	self.anonymous = true
end

function Ring:reset()
	KindofMisc.reset(self)
	self.levelsToID = 1
	local handler = Ring.handler
	if handler ~= nil and handler:contains(self) then
		self._image = handler:image(self)
		self.gem = handler:label(self)
	else
		self._image = J.ItemSpriteSheet.RING_GARNET or 0
		self.gem = "garnet"
	end
end

function Ring:activate(ch: any)
	if self._buff ~= nil then
		self._buff:detach()
		self._buff = nil
	end
	self._buff = self:buff()
	self._buff:attachTo(ch)
end

function Ring:doUnequip(hero: any, collect: boolean, single: boolean?): boolean
	if KindofMisc.doUnequip(self, hero, collect, single) then
		if self._buff ~= nil then
			self._buff:detach()
			self._buff = nil
		end

		return true
	else
		return false
	end
end

function Ring:isKnown(): boolean
	return self.anonymous or (Ring.handler ~= nil and Ring.handler:isKnown(self))
end

function Ring:setKnown()
	if not self.anonymous then
		if not self:isKnown() then
			Ring.handler:know(self)
		end

		if J.Dungeon.hero:isAlive() then
			J.Catalog.setSeen(Class.of(self))
			J.Statistics.itemTypesDiscovered:add(Class.of(self))
		end
	end
end

function Ring:name(): string
	return if self:isKnown() then KindofMisc.name(self) else J.Messages.get(Ring, self.gem)
end

function Ring:desc(): string
	return if self:isKnown() then KindofMisc.desc(self) else J.Messages.get(self, "unknown_desc")
end

function Ring:info(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon

	--skip custom notes if anonymized and un-Ided
	local desc
	if self.anonymous and (Ring.handler == nil or not Ring.handler:isKnown(self)) then
		desc = self:desc()
	else
		desc = KindofMisc.info(self)
	end

	if self.cursed and self:isEquipped(Dungeon.hero) then
		desc ..= "\n\n" .. Messages.get(Ring, "cursed_worn")
	elseif self.cursed and self.cursedKnown then
		desc ..= "\n\n" .. Messages.get(Ring, "curse_known")
	elseif not self:isIdentified() and self.cursedKnown then
		desc ..= "\n\n" .. Messages.get(Ring, "not_cursed")
	end

	if self:isKnown() then
		desc ..= "\n\n" .. self:statsInfo()
	end

	return desc
end

function Ring:statsInfo(): string
	return ""
end

function Ring:upgradeStat1(_level: number): string?
	return nil
end

function Ring:upgradeStat2(_level: number): string?
	return nil
end

function Ring:upgradeStat3(_level: number): string?
	return nil
end

-- upgrade(), and upgrade(n) for n upgrades (each through this override, as Item's loop calls it)
function Ring:upgrade(n: any?): any
	if type(n) == "number" then
		return KindofMisc.upgrade(self, n)
	end
	KindofMisc.upgrade(self)

	if J.Random.Int(3) == 0 then
		self.cursed = false
	end

	return self
end

function Ring:isIdentified(): boolean
	return KindofMisc.isIdentified(self) and self:isKnown()
end

function Ring:identify(byHero: boolean?): any
	self:setKnown()
	self.levelsToID = 0
	return KindofMisc.identify(self, byHero)
end

function Ring:setIDReady()
	self.levelsToID = -1
end

function Ring:readyToIdentify(): boolean
	return not self:isIdentified() and self.levelsToID <= 0
end

function Ring:random(): any
	local Random = J.Random
	--+0: 66.67% (2/3)
	--+1: 26.67% (4/15)
	--+2: 6.67%  (1/15)
	local n = 0
	if Random.Int(3) == 0 then
		n += 1
		if Random.Int(5) == 0 then
			n += 1
		end
	end
	self:level(n)

	--30% chance to be cursed
	if Random.Float() < f32(0.3) then
		self.cursed = true
	end

	return self
end

function Ring.getKnown(): any
	return Ring.handler:known()
end

function Ring.getUnknown(): any
	return Ring.handler:unknown()
end

function Ring.allKnown(): boolean
	return Ring.handler ~= nil and Ring.handler:known():size() == J.Generator.Category.RING.classes.length
end

function Ring:value(): number
	local price = 75
	if self.cursed and self.cursedKnown then
		price = price // 2
	end
	if self.levelKnown then
		if self:level() > 0 then
			price *= (self:level() + 1)
		elseif self:level() < 0 then
			price = price // (1 - self:level())
		end
	end
	if price < 1 then
		price = 1
	end
	return price
end

function Ring:buff(): any
	return nil
end

local LEVELS_TO_ID = "levels_to_ID"

function Ring:storeInBundle(bundle: any)
	KindofMisc.storeInBundle(self, bundle)
	bundle:put(LEVELS_TO_ID, self.levelsToID)
end

function Ring:restoreFromBundle(bundle: any)
	KindofMisc.restoreFromBundle(self, bundle)
	self.levelsToID = bundle:getFloat(LEVELS_TO_ID)
end

function Ring:onHeroGainExp(levelPercent: number, hero: any)
	if self:isIdentified() or not self:isEquipped(hero) then
		return
	end
	local Messages = J.Messages
	local GLog = J.GLog
	levelPercent = f32(levelPercent * J.Talent.itemIDSpeedFactor(hero, self))
	--becomes IDed after 1 level
	self.levelsToID = f32(self.levelsToID - levelPercent)
	if self.levelsToID <= 0 then
		if J.ShardOfOblivion.passiveIDDisabled() then
			if self.levelsToID > -1 then
				GLog.p(Messages.get(J.ShardOfOblivion, "identify_ready"), self:name())
			end
			self:setIDReady()
		else
			self:identify()
			GLog.p(Messages.get(Ring, "identify"))
			J.Badges.validateItemLevelAquired(self)
		end
	end
end

function Ring:buffedLvl(): number
	local lvl = KindofMisc.buffedLvl(self)
	if J.Dungeon.hero:buff(J.EnhancedRings) ~= nil then
		lvl += 1
	end
	return lvl
end

function Ring.getBonus(target: any, type: any): number
	if target:buff(J.MagicImmune) ~= nil then
		return 0
	end
	local bonus = 0
	for _, buff in target:buffs(type) do
		bonus += buff:level()
	end
	local spiritForm = target:buff(J.SpiritForm.SpiritFormBuff)
	if bonus == 0 and spiritForm ~= nil and spiritForm:ring() ~= nil and spiritForm:ring().buffClass == type then
		bonus += spiritForm:ring():soloBonus()
	end
	return bonus
end

function Ring.getBuffedBonus(target: any, type: any): number
	if target:buff(J.MagicImmune) ~= nil then
		return 0
	end
	local bonus = 0
	for _, buff in target:buffs(type) do
		bonus += buff:buffedLvl()
	end
	local SpiritFormBuff = J.SpiritForm.SpiritFormBuff
	if
		bonus == 0
		and target:buff(SpiritFormBuff) ~= nil
		and target:buff(SpiritFormBuff):ring() ~= nil
		and target:buff(SpiritFormBuff):ring().buffClass == type
	then
		bonus += target:buff(SpiritFormBuff):ring():soloBuffedBonus()
	end
	return bonus
end

--just used for ring descriptions
function Ring:soloBonus(): number
	if self.cursed then
		return math.min(0, self:level() - 2)
	else
		return self:level() + 1
	end
end

--just used for ring descriptions
function Ring:soloBuffedBonus(): number
	if self.cursed then
		return math.min(0, self:buffedLvl() - 2)
	else
		return self:buffedLvl() + 1
	end
end

--just used for ring descriptions
function Ring:combinedBonus(hero: any): number
	local bonus = 0
	if hero.belongings:ring() ~= nil and Class.of(hero.belongings:ring()) == Class.of(self) then
		bonus += hero.belongings:ring():soloBonus()
	end
	if hero.belongings:misc() ~= nil and Class.of(hero.belongings:misc()) == Class.of(self) then
		bonus += hero.belongings:misc():soloBonus()
	end
	return bonus
end

--just used for ring descriptions
function Ring:combinedBuffedBonus(hero: any): number
	local bonus = 0
	if hero.belongings:ring() ~= nil and Class.of(hero.belongings:ring()) == Class.of(self) then
		bonus += hero.belongings:ring():soloBuffedBonus()
	end
	if hero.belongings:misc() ~= nil and Class.of(hero.belongings:misc()) == Class.of(self) then
		bonus += hero.belongings:misc():soloBuffedBonus()
	end
	return bonus
end

-- ---------- RingBuff ----------

local Buff = J.Buff
local RingBuff = Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.Ring$RingBuff", Buff))
Ring.RingBuff = RingBuff

-- new RingBuff(): `ring` is Ring.this
function RingBuff:init(ring: any)
	Buff.init(self)
	self.ring = ring
end

function RingBuff:attachTo(target: any): boolean
	if Buff.attachTo(self, target) then
		--if we're loading in and the hero has partially spent a turn, delay for 1 turn
		if Class.isA(target, J.Hero) and J.Dungeon.hero == nil and self:cooldown() == 0 and target:cooldown() > 0 then
			self:spend(J.Actor.TICK)
		end
		return true
	end
	return false
end

function RingBuff:act(): boolean
	self:spend(J.Actor.TICK)
	return true
end

function RingBuff:level(): number
	return self.ring:soloBonus()
end

function RingBuff:buffedLvl(): number
	return self.ring:soloBuffedBonus()
end

return Ring
