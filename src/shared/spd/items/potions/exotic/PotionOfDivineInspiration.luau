-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/exotic/PotionOfDivineInspiration.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The protected static identifiedByUse is PotionOfDivineInspiration.identifiedByUse. The
-- anonymous WndOptions overrides enabled, which its constructor calls, so it is made with
-- Class.makeWith (docs/PORTING.md section 3). The nested buff is
-- PotionOfDivineInspiration.DivineInspirationTracker.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticPotion = J.ExoticPotion
local PotionOfDivineInspiration =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.PotionOfDivineInspiration", ExoticPotion)

function PotionOfDivineInspiration:init()
	ExoticPotion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_DIVINE

	self.talentFactor = 2
end

PotionOfDivineInspiration.identifiedByUse = false

--need to override drink so that time isn't spent right away
function PotionOfDivineInspiration:drink(hero: any)
	local Item = J.Item
	if not self:isKnown() then
		self:identify()
		Item.curItem = self:detach(hero.belongings.backpack)
		PotionOfDivineInspiration.identifiedByUse = true
	else
		PotionOfDivineInspiration.identifiedByUse = false
	end

	local enabled = J.JArray.new(5, false)
	enabled[1], enabled[2], enabled[3], enabled[4] = true, true, true, true

	local tracker = hero:buff(PotionOfDivineInspiration.DivineInspirationTracker)

	local Messages = J.Messages
	if tracker ~= nil then
		local allBoosted = true
		for i = 1, 4 do
			if tracker:isBoosted(i) then
				enabled[i] = false
			else
				allBoosted = false
			end
		end

		if allBoosted then
			J.GLog.w(Messages.get(self, "no_more_points"))
			return
		end
	end

	local this = self
	local WndOptions = J.WndOptions
	local TalentsPane = J.TalentsPane
	local wnd = Class.makeWith(
		WndOptions,
		{
			enabled = function(_w: any, index: number): boolean
				return enabled[index + 1]
			end,
			onSelect = function(w: any, index: number)
				WndOptions.onSelect(w, index)

				if index ~= -1 then
					local curUser = Item.curUser
					J.Buff.affect(curUser, PotionOfDivineInspiration.DivineInspirationTracker):setBoosted(index + 1)

					if not PotionOfDivineInspiration.identifiedByUse then
						Item.curItem:detach(curUser.belongings.backpack)
					end
					PotionOfDivineInspiration.identifiedByUse = false

					curUser:busy()
					curUser.sprite:operate(curUser.pos)

					curUser:spendAndNext(1)

					local Dungeon = J.Dungeon
					local unspentTalents = false
					for i = 1, Dungeon.hero.talents:size() do
						if Dungeon.hero:talentPointsAvailable(i) > 0 then
							unspentTalents = true
							break
						end
					end
					if unspentTalents then
						J.StatusPane.talentBlink = 10
						J.WndHero.lastIdx = 1
					end

					J.GameScene.showlevelUpStars()

					local Sample = J.Sample
					local Sounds = J.Assets.Sounds
					Sample.INSTANCE:play(Sounds.DRINK)
					Sample.INSTANCE:playDelayed(Sounds.LEVELUP, 0.3, 0.7, 1.2)
					Sample.INSTANCE:playDelayed(Sounds.LEVELUP, 0.6, 0.7, 1.2)
					Class.make(J.Flare, 6, 32):color(0xFFFF00, true):show(curUser.sprite, 2)
					J.GLog.p(Messages.get(PotionOfDivineInspiration, "bonus"))

					if not this.anonymous then
						J.Catalog.countUse(PotionOfDivineInspiration)
						if J.Random.Float() < this.talentChance then
							J.Talent.onPotionUsed(curUser, curUser.pos, this.talentFactor)
						end
					end
				end
			end,
			onBackPressed = function(w: any)
				--window can be closed if potion is already IDed
				if not PotionOfDivineInspiration.identifiedByUse then
					WndOptions.onBackPressed(w)
				end
			end,
		},
		Class.make(J.ItemSprite, self),
		Messages.titleCase(self:trueName()),
		Messages.get(PotionOfDivineInspiration, "select_tier"),
		Messages.titleCase(Messages.get(TalentsPane, "tier", 1)),
		Messages.titleCase(Messages.get(TalentsPane, "tier", 2)),
		Messages.titleCase(Messages.get(TalentsPane, "tier", 3)),
		Messages.titleCase(Messages.get(TalentsPane, "tier", 4))
	)
	J.GameScene.show(wnd)
end

-- ---------- DivineInspirationTracker ----------

local Buff = J.Buff
local DivineInspirationTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.PotionOfDivineInspiration$DivineInspirationTracker",
	Buff
)
PotionOfDivineInspiration.DivineInspirationTracker = DivineInspirationTracker

local BOOSTED_TIERS = "boosted_tiers"

function DivineInspirationTracker:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE
	self.revivePersists = true

	self.boostedTiers = J.JArray.new(5, false)
end

function DivineInspirationTracker:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(BOOSTED_TIERS, self.boostedTiers)
end

function DivineInspirationTracker:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.boostedTiers = bundle:getBooleanArray(BOOSTED_TIERS)
end

function DivineInspirationTracker:setBoosted(tier: number)
	self.boostedTiers[tier] = true
end

function DivineInspirationTracker:isBoosted(tier: number): boolean
	return self.boostedTiers[tier]
end

return PotionOfDivineInspiration
