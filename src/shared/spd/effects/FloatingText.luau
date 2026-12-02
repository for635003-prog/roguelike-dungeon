-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/FloatingText.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- show(x, y, text, color), show(x, y, key, text, color) and show(x, y, key, text, color, iconIdx,
-- left) are one show, told apart by the third argument.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local RenderedTextBlock = J.RenderedTextBlock
local FloatingText = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.FloatingText", RenderedTextBlock)

local LIFESPAN = 1
local DISTANCE = J.DungeonTilemap.SIZE

FloatingText.ICON_WIDTH = 7
FloatingText.ICON_HEIGHT = 8

FloatingText.iconFilm = nil :: any

FloatingText.NO_ICON = -1

-- combat damage icons
FloatingText.PHYS_DMG = 0
FloatingText.PHYS_DMG_NO_BLOCK = 1
FloatingText.MAGIC_DMG = 2
FloatingText.PICK_DMG = 3

-- debuff/dot damage icons
FloatingText.HUNGER = 5
FloatingText.BURNING = 6
FloatingText.SHOCKING = 7
FloatingText.FROST = 8
FloatingText.WATER = 9
FloatingText.BLEEDING = 10
FloatingText.TOXIC = 11
FloatingText.CORROSION = 12
FloatingText.POISON = 13
FloatingText.OOZE = 14
FloatingText.DEFERRED = 15
FloatingText.CORRUPTION = 16
FloatingText.AMULET = 17

-- positive icons
FloatingText.HEALING = 18
FloatingText.SHIELDING = 19
FloatingText.EXPERIENCE = 20
FloatingText.STRENGTH = 21

-- currency icons
FloatingText.GOLD = 23
FloatingText.ENERGY = 24

-- hit reason icons
FloatingText.HIT_WEP = 36
FloatingText.HIT_ARM = 37
FloatingText.HIT_BLS = 38
FloatingText.HIT_HEX = 39
FloatingText.HIT_DAZE = 40
FloatingText.HIT_ACC = 41
FloatingText.HIT_EVA = 42
FloatingText.HIT_LIQ = 43
FloatingText.HIT_DANCE = 44
FloatingText.HIT_SUPR = 45
FloatingText.HIT_PRES = 46
FloatingText.HIT_MOMEN = 47

-- extra row for hit icons that are armor-piercing

-- miss reason icons
FloatingText.MISS_WEP = 72
FloatingText.MISS_ARM = 73
FloatingText.MISS_BLS = 74
FloatingText.MISS_HEX = 75
FloatingText.MISS_DAZE = 76
FloatingText.MISS_ACC = 77
FloatingText.MISS_EVA = 78
FloatingText.MISS_LIQ = 79
FloatingText.MISS_DEF = 80
FloatingText.MISS_TUFT = 81
FloatingText.MISS_RUN = 82

local stacks: any = nil

function FloatingText.__clinit()
	FloatingText.iconFilm =
		Class.make(J.TextureFilm, J.Assets.Effects.TEXT_ICONS, FloatingText.ICON_WIDTH, FloatingText.ICON_HEIGHT)
	stacks = Class.make(J.SparseArray)
end

function FloatingText:init()
	RenderedTextBlock.init(self, 9 * J.PixelScene.defaultZoom)
	self.icon = nil
	self.iconLeft = false
	self.timeLeft = 0
	self.key = -1
	self:setHightlighting(false)
end

function FloatingText:update()
	RenderedTextBlock.update(self)

	if self.timeLeft >= 0 then
		local elapsed = J.Game.elapsed
		self.timeLeft = f32(self.timeLeft - elapsed)
		if self.timeLeft <= 0 then
			self:kill()
		else
			local p = f32(self.timeLeft / LIFESPAN)
			self:alpha(if p > 0.5 then 1 else p * 2)

			local yMove = f32((DISTANCE / LIFESPAN) * elapsed)
			self.y = f32(self.y - yMove)
			for _, t in self.words do
				t.y = f32(t.y - yMove)
			end

			if self.icon ~= nil then
				self.icon:alpha(if p > 0.5 then 1 else p * 2)
				self.icon.y = f32(self.icon.y - yMove)
			end
		end
	end
end

function FloatingText:layout()
	RenderedTextBlock.layout(self)
	local icon = self.icon
	if icon ~= nil then
		if self.iconLeft then
			icon.x = self:left()
		else
			icon.x = self:left() + self:width() - icon:width()
		end
		local PixelScene, Camera = J.PixelScene, J.Camera
		icon.x = PixelScene.align(Camera.main, icon.x)
		icon.y = PixelScene.align(Camera.main, self:top())
	end
end

function FloatingText:width(): number
	local width = RenderedTextBlock.width(self)
	if self.icon ~= nil then
		width = f32(width + f32(self.icon:width() - f32(0.5)))
	end
	return width
end

function FloatingText:kill()
	if self.key ~= -1 then
		stacks:get(self.key):remove(self)
		self.key = -1
	end
	RenderedTextBlock.kill(self)
end

function FloatingText:destroy()
	self:kill()
	RenderedTextBlock.destroy(self)
end

function FloatingText:reset(x: number, y: number, text: string, color: number, iconIdx: number, left: boolean)
	local PixelScene, Camera = J.PixelScene, J.Camera
	self:revive()

	self:zoom(1 / PixelScene.defaultZoom)

	self:text(text)
	self:hardlight(color)

	if iconIdx ~= FloatingText.NO_ICON then
		self.icon = Class.make(J.Image, J.Assets.Effects.TEXT_ICONS)
		self.icon:frame(FloatingText.iconFilm:get(iconIdx))
		self:add(self.icon)
		self.iconLeft = left
		if self.iconLeft then
			self:align(RenderedTextBlock.RIGHT_ALIGN)
		end
	else
		self.icon = nil
	end

	self:setPos(PixelScene.align(Camera.main, x - self:width() / 2), PixelScene.align(Camera.main, y - self:height()))

	self.timeLeft = LIFESPAN
end

-- stacks the text over the ones of the same key, nudging those up
local function push(txt: any, key: number)
	txt.key = key

	local stack = stacks:get(key)
	if stack == nil then
		stack = Class.make(J.ArrayList)
		stacks:put(key, stack)
	end

	if stack:size() > 0 then
		local below = txt
		local aboveIndex = stack:size() - 1
		local numBelow = 0
		while aboveIndex >= 0 do
			numBelow += 1
			local above = stack:get(aboveIndex)
			if above:bottom() + 4 > below:top() then
				above:setPos(above:left(), below:top() - above:height() - 4)

				-- reduce remaining time on texts being nudged up, to prevent spam
				above.timeLeft = math.min(above.timeLeft, f32(LIFESPAN - f32(numBelow / 5)))
				above.timeLeft = math.max(above.timeLeft, 0)

				below = above
				aboveIndex -= 1
			else
				break
			end
		end
	end

	stack:add(txt)
end

function FloatingText.show(x: number, y: number, a: any, b: any, c: any?, d: number?, e: boolean?)
	local key, text, color, iconIdx, left
	if type(a) == "string" then
		key, text, color, iconIdx, left = -1, a, b, -1, false
	else
		key, text, color, iconIdx, left = a, b, c, d or -1, e or false
	end
	J.Game.runOnRenderThread(function()
		local txt = J.GameScene.status()
		if txt ~= nil then
			txt:reset(x, y, text, color, iconIdx, left)
			if key ~= -1 then
				push(txt, key)
			end
		end
	end)
end

-- *** These are for custom icons that show impact of effects on top of base acc/eve ***
-- This logic is honestly a mess. Rather than tracking these modifiers as we
-- perform acc/eva calculation, we check and 'unwind' the modifiers from the final rolls.
-- This results in a lot of duplicated logic/numbers and awkward workarounds.
-- It does work though... mostly.

local opt = J.opt

-- the weapon behind an attacker and the armor behind a defender, as both icons find them
local function weaponOf(attacker: any): any
	local Dungeon = J.Dungeon
	local wep = nil
	if Class.isA(attacker, J.Hero) then
		wep = attacker.belongings:attackingWeapon()
	end
	if Class.isA(attacker, J.MirrorImage) then
		wep = Dungeon.hero.belongings:weapon()
	end
	if Class.isA(attacker, J.Statue) then
		wep = attacker:weapon()
	end
	if Class.isA(attacker, J.DriedRose.GhostHero) then
		wep = attacker:weapon()
	end
	return wep
end

local function armorOf(defender: any): any
	local Dungeon = J.Dungeon
	local arm = nil
	if Class.isA(defender, J.Hero) then
		arm = defender.belongings:armor()
	end
	if Class.isA(defender, J.PrismaticImage) then
		arm = Dungeon.hero.belongings:armor()
	end
	if Class.isA(defender, J.ArmoredStatue) then
		arm = defender:armor()
	end
	if Class.isA(defender, J.DriedRose.GhostHero) then
		arm = defender:armor()
	end
	return arm
end

-- a few different sources contribute to the bless icon
local function blessBoostOf(ch: any): number
	local Dungeon, Talent = J.Dungeon, J.Talent
	local blessBoost = 1
	local champion = ch:buff(J.ChampionEnemy)
	if champion ~= nil and champion:evasionAndAccuracyFactor() > 1 then
		blessBoost = f32(blessBoost * ch:buff(J.ChampionEnemy):evasionAndAccuracyFactor())
	end
	if ch:buff(J.Bless) ~= nil then
		blessBoost = f32(blessBoost * f32(1.25))
	end
	if
		Dungeon.hero.heroClass ~= J.HeroClass.CLERIC
		and Dungeon.hero:hasTalent(Talent.BLESS)
		and ch.alignment == J.Char.Alignment.ALLY
	then
		-- + 3%/5%
		blessBoost = f32(blessBoost * f32(f32(1.01) + f32(f32(0.02) * Dungeon.hero:pointsInTalent(Talent.BLESS))))
	end
	return blessBoost
end

-- armor's normally flat evasion boost expressed as a %, yes this is very awkward
local function armorRatio(attacker: any, defender: any): number
	local Armor = J.Armor
	Armor.testingNoArmDefSkill = true
	local baseDef = defender:defenseSkill(attacker)
	Armor.testingNoArmDefSkill = false
	return f32(defender:defenseSkill(attacker) / baseDef)
end

-- sort from largest modifier to smallest one
local function sortedReasons(reasons: any): any
	local list = Class.make(J.ArrayList, reasons:keySet())
	J.Collections.sort(list, function(a: number, b: number): number
		local a1 = if reasons:get(a) >= 1 then reasons:get(a) else f32(1 / reasons:get(a))
		local b1 = if reasons:get(b) >= 1 then reasons:get(b) else f32(1 / reasons:get(b))
		local d = f32(b1 - a1)
		return if d > 0 then 1 elseif d < 0 then -1 else 0
	end)
	return list
end

function FloatingText.getHitReasonIcon(attacker: any, accRoll: number, defender: any, defRoll: number): number
	local F = FloatingText
	local Char, Dungeon, Talent = J.Char, J.Dungeon, J.Talent
	local hitReasons = Class.make(J.HashMap)

	-- go through some guaranteed hit interactions first
	if defRoll == 0 and defender:buff(opt("GuidingLight$Illuminated")) ~= nil then
		return F.HIT_BLS
	end
	if accRoll == Char.INFINITE_ACCURACY and attacker.invisible > 0 then
		return F.HIT_SUPR
	end
	if defRoll == 0 and Class.isA(defender, J.Mob) and defender:surprisedBy(attacker) then
		return F.HIT_SUPR
	end
	if accRoll == Char.INFINITE_ACCURACY and attacker:buff(Talent.PreciseAssaultTracker) ~= nil then
		return F.HIT_PRES
	end
	if accRoll == Char.INFINITE_ACCURACY and attacker:buff(Talent.LiquidAgilACCTracker) ~= nil then
		return F.HIT_LIQ
	end

	local wep = weaponOf(attacker)
	local arm = armorOf(defender)

	-- one last check
	if defRoll == 0 and arm ~= nil and arm:hasGlyph(J.Stone, defender) then
		return F.HIT_ARM
	end

	-- accuracy boosts (always > 1)
	if wep ~= nil and wep:accuracyFactor(attacker, defender) > 1 then
		hitReasons:put(F.HIT_WEP, wep:accuracyFactor(attacker, defender))
	end

	local blessBoost = blessBoostOf(attacker)
	if blessBoost > 1 then
		hitReasons:put(F.HIT_BLS, blessBoost)
	end

	local RingOfAccuracy = J.RingOfAccuracy
	if RingOfAccuracy.accuracyMultiplier(attacker) > 1 then
		hitReasons:put(F.HIT_ACC, RingOfAccuracy.accuracyMultiplier(attacker))
	end
	if attacker:buff(J.Scimitar.SwordDance) ~= nil then
		hitReasons:put(F.HIT_DANCE, f32(1.5))
	end

	local HeroClass, Hero = J.HeroClass, J.Hero
	if not Class.isA(wep, J.MissileWeapon) then
		if
			Class.isA(attacker, Hero)
			and attacker:hasTalent(Talent.PRECISE_ASSAULT)
			and attacker.heroClass ~= HeroClass.DUELIST
		then
			hitReasons:put(F.HIT_PRES, f32(f32(0.1) * Dungeon.hero:pointsInTalent(Talent.PRECISE_ASSAULT)))
		end
		if attacker:buff(Talent.PreciseAssaultTracker) ~= nil then
			hitReasons:put(F.HIT_PRES, if Dungeon.hero:pointsInTalent(Talent.PRECISE_ASSAULT) == 2 then 5 else 2)
		elseif attacker:buff(Talent.LiquidAgilACCTracker) ~= nil then
			hitReasons:put(F.HIT_LIQ, 3)
		end
	else
		local momentum = attacker:buff(J.Momentum)
		if momentum ~= nil and momentum:freerunning() and attacker:hasTalent(Talent.PROJECTILE_MOMENTUM) then
			hitReasons:put(F.HIT_MOMEN, f32(1 + attacker:pointsInTalent(Talent.PROJECTILE_MOMENTUM) / 2))
		end
	end

	-- evasion reductions (always < 1)
	if defender:buff(J.Hex) ~= nil then
		hitReasons:put(F.HIT_HEX, f32(0.8))
	end
	if defender:buff(J.Daze) ~= nil then
		hitReasons:put(F.HIT_DAZE, f32(0.5))
	end
	local RingOfEvasion = J.RingOfEvasion
	if RingOfEvasion.evasionMultiplier(defender) < 1 then
		hitReasons:put(F.HIT_EVA, RingOfEvasion.evasionMultiplier(defender))
	end
	if arm ~= nil and arm:evasionFactor(defender, 100) < 100 then
		hitReasons:put(F.HIT_ARM, armorRatio(attacker, defender))
	end

	-- hero specifically gets 1/2 eva when stunned, for mobs its a guaranteed hit
	if defender.paralysed > 0 then
		if Class.isA(defender, Hero) then
			hitReasons:put(F.HIT_SUPR, f32(0.5))
		else
			return F.HIT_SUPR
		end
	end

	for _, reason in sortedReasons(hitReasons) do
		if hitReasons:get(reason) >= 1 then
			accRoll = f32(accRoll / hitReasons:get(reason))
		else
			defRoll = f32(defRoll / hitReasons:get(reason))
		end

		if accRoll < defRoll then
			return reason
		end
	end

	return -1
end

function FloatingText.getMissReasonIcon(attacker: any, accRoll: number, defender: any, defRoll: number): number
	local F = FloatingText
	local Char, Talent = J.Char, J.Talent
	local missReasons = Class.make(J.HashMap)

	-- some guaranteed dodged first
	if defRoll == Char.INFINITE_EVASION and defender:buff(Talent.LiquidAgilEVATracker) ~= nil then
		return F.MISS_LIQ
	end

	local wep = weaponOf(attacker)
	local arm = armorOf(defender)

	-- evasion boosts (always > 1)
	local blessBoost = blessBoostOf(defender)
	if blessBoost > 1 then
		missReasons:put(F.MISS_BLS, blessBoost)
	end
	local FerretTuft, RingOfEvasion = J.FerretTuft, J.RingOfEvasion
	if FerretTuft.evasionMultiplier() > 1 then
		missReasons:put(F.MISS_TUFT, FerretTuft.evasionMultiplier())
	end
	if RingOfEvasion.evasionMultiplier(defender) > 1 then
		missReasons:put(F.MISS_EVA, RingOfEvasion.evasionMultiplier(defender))
	end
	if defender:buff(J.Quarterstaff.DefensiveStance) ~= nil then
		missReasons:put(F.MISS_DEF, 3)
	end
	if arm ~= nil and arm:evasionFactor(defender, 100) > 100 then
		if defender:buff(J.Momentum) ~= nil then
			-- this is cheating a little, as evasion aug gets wrapped into this too
			missReasons:put(F.MISS_RUN, armorRatio(attacker, defender))
		else
			missReasons:put(F.MISS_ARM, armorRatio(attacker, defender))
		end
	end
	if defender:buff(Talent.LiquidAgilEVATracker) ~= nil then
		missReasons:put(F.MISS_LIQ, 3)
	end

	-- accuracy reductions (always < 1)
	if wep ~= nil and wep:accuracyFactor(attacker, defender) < 1 then
		missReasons:put(F.MISS_WEP, wep:accuracyFactor(attacker, defender))
	end
	if attacker:buff(J.Hex) ~= nil then
		missReasons:put(F.MISS_HEX, f32(0.8))
	end
	if attacker:buff(J.Daze) ~= nil then
		missReasons:put(F.MISS_DAZE, f32(0.5))
	end
	local RingOfAccuracy = J.RingOfAccuracy
	if RingOfAccuracy.accuracyMultiplier(attacker) < 1 then
		missReasons:put(F.MISS_ACC, RingOfAccuracy.accuracyMultiplier(attacker))
	end

	for _, reason in sortedReasons(missReasons) do
		if missReasons:get(reason) >= 1 then
			defRoll = f32(defRoll / missReasons:get(reason))
		else
			accRoll = f32(accRoll / missReasons:get(reason))
		end

		if defRoll < accRoll then
			return reason
		end
	end

	return -1
end

return FloatingText
