-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/VaultFlameTraps.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Overrides the instance seed(level, cell, amount), which is `seed_` here (see Blob). The private
-- static SFXLastPlayed is a local of this module.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local Blob = J.Blob

--contains both blob logic and logic for seeding itself
local VaultFlameTraps = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.VaultFlameTraps", Blob)

function VaultFlameTraps:init()
	Blob.init(self)

	self.afterTriggerCooldowns = nil :: any
	self.curCooldowns = nil :: any
	self.triggersAfterCooldown = nil :: any
end

--always gives a warning, via the blob

function VaultFlameTraps:act(): boolean
	Blob.act(self)

	local afterTriggerCooldowns = self.afterTriggerCooldowns
	if afterTriggerCooldowns ~= nil then
		local curCooldowns = self.curCooldowns
		for i = 0, afterTriggerCooldowns.length - 1 do
			if afterTriggerCooldowns[i] > -1 then
				if curCooldowns[i] <= 0 then
					curCooldowns[i] = afterTriggerCooldowns[i]
				end
				curCooldowns[i] -= 1
				if curCooldowns[i] <= 0 then
					self:seed_(J.Dungeon.level, i, self.triggersAfterCooldown[i])
				end
			end
		end
	end

	return true
end

--flame traps will collectively play a SFX at most every 80 ms
local SFXLastPlayed = 0

-- Imp.Quest.hazardFreebies
local function hazardFreebies(): number
	return J.Imp.Quest.hazardFreebies
end

function VaultFlameTraps:evolve()
	local cell

	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local Actor = J.Actor
	local Sample = J.Sample
	local Assets = J.Assets
	-- ShatteredPixelDungeon.realTime: Game's static, which it inherits
	local Game = J.Game

	local playSfx = false
	local width = level:width()
	local area = self.area
	local cur, off = self.cur, self.off
	local i = area.left
	while i < area.right do
		local j = area.top
		while j < area.bottom do
			cell = i + j * width
			if cur[cell] > 0 then
				local ch = Actor.findChar(cell)
				if ch ~= nil and not ch:isImmune(Class.of(self)) then
					if ch == Dungeon.hero then
						Sample.INSTANCE:play(Assets.Sounds.BURNING)
						SFXLastPlayed = Game.realTime
						if hazardFreebies() > 0 then
							J.Imp.Quest.hazardFreebies -= 1
						else
							local questScores = J.Statistics.questScores
							questScores[3] -= 100
						end
					end

					if not ch:isImmune(J.Fire) then
						J.Buff.affect(ch, J.Burning):reignite(ch, 4)
					end

					local heap = level.heaps:get(cell)
					if heap ~= nil then
						heap:burn()
					end

					local plant = level.plants:get(cell)
					if plant ~= nil then
						plant:wither()
					end
				end

				if level.heroFOV[cell] then
					J.CellEmitter.get(cell):start(J.ElmoParticle.FACTORY, 0.02, 10)
					playSfx = true
				end

				off[cell] = cur[cell] - 1
				self.volume += off[cell]
			else
				off[cell] = 0
			end
			j += 1
		end
		i += 1
	end

	if playSfx and SFXLastPlayed + 80 < Game.realTime then
		Sample.INSTANCE:play(Assets.Sounds.BURNING, 0.5)
		SFXLastPlayed = Game.realTime
	end
end

function VaultFlameTraps:seed_(level: any, cell: number, amount: number)
	Blob.seed_(self, level, cell, amount)
	if self.afterTriggerCooldowns == nil then
		self.afterTriggerCooldowns = JArray.new(level:length(), -1)
	end
	if self.curCooldowns == nil then
		self.curCooldowns = JArray.new(level:length(), 0)
	end
	if self.triggersAfterCooldown == nil then
		self.triggersAfterCooldown = JArray.new(level:length(), 0)
	end
end

local AFTER_TRIGGER_CDS = "after_trigger_cds"
local CUR_COOLDOWNS = "cur_cooldowns"
local TRIGGERS = "triggers"

function VaultFlameTraps:storeInBundle(bundle: any)
	Blob.storeInBundle(self, bundle)
	if self.afterTriggerCooldowns ~= nil then
		bundle:put(AFTER_TRIGGER_CDS, self.afterTriggerCooldowns)
		bundle:put(CUR_COOLDOWNS, self.curCooldowns)
		bundle:put(TRIGGERS, self.triggersAfterCooldown)
	end
end

function VaultFlameTraps:restoreFromBundle(bundle: any)
	Blob.restoreFromBundle(self, bundle)
	if bundle:contains(AFTER_TRIGGER_CDS) then
		self.afterTriggerCooldowns = bundle:getIntArray(AFTER_TRIGGER_CDS)
		self.curCooldowns = bundle:getIntArray(CUR_COOLDOWNS)
		self.triggersAfterCooldown = bundle:getIntArray(TRIGGERS)
	end
end

function VaultFlameTraps:use(emitter: any)
	Blob.use(self, emitter)
	emitter.bound:set(0.4, 0.4, 0.6, 0.6)
	emitter:pour(J.ElmoParticle.FACTORY, 0.3)
end

function VaultFlameTraps:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return VaultFlameTraps
