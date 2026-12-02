-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Preparation.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The enum AttackLevel is Preparation.AttackLevel, its private static tables locals. The private
-- field `attack` holds the anonymous CellSelector.Listener, an instance of it with onSelect and
-- prompt assigned (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Buff = J.Buff
local Preparation = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Preparation", Buff)
Class.implements(Preparation, J.ActionIndicator.Action)

local function talentPoints(name: string): number
	return J.Dungeon.hero:pointsInTalent(J.Talent[name])
end

-- ---------------- AttackLevel ----------------

local AttackLevel = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Preparation$AttackLevel", {
	{ "LVL_1", 1, 0.10, 1 },
	{ "LVL_2", 3, 0.20, 1 },
	{ "LVL_3", 5, 0.35, 2 },
	{ "LVL_4", 9, 0.50, 3 },
}, function(self: any, turns: number, base: number, rolls: number)
	self.turnsReq = turns
	self.baseDmgBonus = f32(base)
	self.damageRolls = rolls
end)
Preparation.AttackLevel = AttackLevel

-- 1st index is prep level, 2nd is talent level
local KOThresholds = {
	{ f32(0.03), f32(0.04), f32(0.05), f32(0.06) },
	{ f32(0.10), f32(0.13), f32(0.17), f32(0.20) },
	{ f32(0.20), f32(0.27), f32(0.33), f32(0.40) },
	{ f32(0.50), f32(0.67), f32(0.83), f32(1.0) },
}

function AttackLevel:KOThreshold(): number
	return KOThresholds[self:ordinal() + 1][talentPoints("ENHANCED_LETHALITY") + 1]
end

-- 1st index is prep level, 2nd is talent level
local blinkRanges = {
	{ 1, 1, 2, 2 },
	{ 2, 3, 4, 5 },
	{ 3, 4, 6, 7 },
	{ 4, 6, 8, 10 },
}

function AttackLevel:blinkDistance(): number
	return blinkRanges[self:ordinal() + 1][talentPoints("ASSASSINS_REACH") + 1]
end

function AttackLevel:canKO(defender: any): boolean
	local Property = J.Char.Property
	if defender:properties():contains(Property.MINIBOSS) or defender:properties():contains(Property.BOSS) then
		return f32(defender.HP / defender.HT) < f32(self:KOThreshold() / 5)
	else
		return f32(defender.HP / defender.HT) < self:KOThreshold()
	end
end

function AttackLevel:damageRoll(attacker: any): number
	local dmg = attacker:damageRoll()
	for _ = 1, self.damageRolls - 1 do
		local newDmg = attacker:damageRoll()
		if newDmg > dmg then
			dmg = newDmg
		end
	end
	return Jm.round(f32(dmg * f32(1 + self.baseDmgBonus)))
end

function AttackLevel.getLvl(turnsInvis: number): any
	local values = AttackLevel.values()
	for i = values.length - 1, 0, -1 do
		local lvl = values[i]
		if turnsInvis >= lvl.turnsReq then
			return lvl
		end
	end
	return AttackLevel.LVL_1
end

-- ---------------- Preparation ----------------

local attackListener: (any) -> any

function Preparation:init()
	Buff.init(self)
	-- always acts after other buffs, so invisibility effects can process first
	self._actPriority = J.Actor.BUFF_PRIO - 1
	self.type = Buff.buffType.POSITIVE

	self.turnsInvis = 0

	self.attack = attackListener(self)
end

function Preparation:act(): boolean
	if self.target.invisible > 0 then
		self.turnsInvis += 1
		if AttackLevel.getLvl(self.turnsInvis):blinkDistance() > 0 and self.target == J.Dungeon.hero then
			J.ActionIndicator.setAction(self)
		end
		self:spend(J.Actor.TICK)
	else
		self:detach()
	end
	return true
end

function Preparation:detach()
	Buff.detach(self)
	J.ActionIndicator.clearAction(self)
end

function Preparation:attackLevel(): number
	return AttackLevel.getLvl(self.turnsInvis):ordinal() + 1
end

function Preparation:damageRoll(attacker: any): number
	return AttackLevel.getLvl(self.turnsInvis):damageRoll(attacker)
end

function Preparation:canKO(defender: any): boolean
	return not defender:isInvulnerable(Class.of(self.target)) and AttackLevel.getLvl(self.turnsInvis):canKO(defender)
end

function Preparation:icon(): number
	return J.BuffIndicator.PREPARATION
end

function Preparation:tintIcon(icon: any)
	local lvl = AttackLevel.getLvl(self.turnsInvis)
	if lvl == AttackLevel.LVL_1 then
		icon:hardlight(0, 1, 0)
	elseif lvl == AttackLevel.LVL_2 then
		icon:hardlight(1, 1, 0)
	elseif lvl == AttackLevel.LVL_3 then
		icon:hardlight(1, 0.6, 0)
	elseif lvl == AttackLevel.LVL_4 then
		icon:hardlight(1, 0, 0)
	end
end

function Preparation:desc(): string
	local Messages = J.Messages
	local desc = Messages.get(self, "desc")

	local lvl = AttackLevel.getLvl(self.turnsInvis)

	desc ..= "\n\n" .. Messages.get(
		self,
		"desc_dmg",
		Jm.toInt(f32(lvl.baseDmgBonus * 100)),
		Jm.toInt(f32(lvl:KOThreshold() * 100)),
		Jm.toInt(f32(lvl:KOThreshold() * 20))
	)

	if lvl.damageRolls > 1 then
		desc ..= " " .. Messages.get(self, "desc_dmg_likely")
	end

	if lvl:blinkDistance() > 0 then
		desc ..= "\n\n" .. Messages.get(self, "desc_blink", lvl:blinkDistance())
	end

	desc ..= "\n\n" .. Messages.get(self, "desc_invis_time", self.turnsInvis)

	if lvl:ordinal() ~= AttackLevel.values().length - 1 then
		local nxt = AttackLevel.values()[lvl:ordinal() + 1]
		desc ..= "\n" .. Messages.get(self, "desc_invis_next", nxt.turnsReq)
	end

	return desc
end

local TURNS = "turnsInvis"

function Preparation:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.turnsInvis = bundle:getInt(TURNS)
	J.ActionIndicator.setAction(self)
end

function Preparation:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(TURNS, self.turnsInvis)
end

function Preparation:actionName(): string
	return J.Messages.get(self, "action_name")
end

function Preparation:actionIcon(): number
	return J.HeroIcon.PREPARATION
end

function Preparation:primaryVisual(): any
	local actionIco = Class.make(J.HeroIcon, self)
	self:tintIcon(actionIco)
	return actionIco
end

function Preparation:secondaryVisual(): any
	local txt = Class.make(J.BitmapText, J.PixelScene.pixelFont)
	txt:text(tostring(math.min(9, self.turnsInvis)))
	txt:hardlight(J.CharSprite.POSITIVE)
	txt:measure()
	return txt
end

function Preparation:indicatorColor(): number
	return 0x444444
end

function Preparation:doAction()
	J.GameScene.selectCell(self.attack)
end

-- the anonymous CellSelector.Listener held in `attack`
attackListener = function(prep: any): any
	local listener = Class.make(J.CellSelector.Listener)

	listener.onSelect = function(_self: any, cell: number?)
		if cell == nil then
			return
		end
		local Dungeon = J.Dungeon
		local Actor = J.Actor
		local GLog = J.GLog
		local Messages = J.Messages
		local hero = Dungeon.hero
		local level = Dungeon.level
		local enemy = Actor.findChar(cell)
		if
			enemy == nil
			or hero:isCharmedBy(enemy)
			or Class.isA(enemy, J.NPC)
			or not level.heroFOV[cell]
			or enemy == hero
		then
			GLog.w(Messages.get(Preparation, "no_target"))
		else
			-- just attack them then!
			if hero:canAttack(enemy) then
				hero.curAction = Class.make(J.HeroAction.Attack, enemy)
				hero:next()
				return
			end

			local lvl = AttackLevel.getLvl(prep.turnsInvis)

			local PathFinder = J.PathFinder
			PathFinder.buildDistanceMap(hero.pos, J.BArray.or_(level.passable, level.avoid, nil), lvl:blinkDistance())
			local dest = -1
			for _, i in PathFinder.NEIGHBOURS8 do
				-- cannot blink into a cell that's occupied or impassable, only over them
				if Actor.findChar(cell + i) ~= nil then
					continue
				end
				if not level.passable[cell + i] and not (prep.target.flying and level.avoid[cell + i]) then
					continue
				end

				if dest == -1 or PathFinder.distance[dest] > PathFinder.distance[cell + i] then
					dest = cell + i
				-- if two cells have the same pathfinder distance, prioritize the one with the closest true distance to the hero
				elseif PathFinder.distance[dest] == PathFinder.distance[cell + i] then
					if level:trueDistance(hero.pos, dest) > level:trueDistance(hero.pos, cell + i) then
						dest = cell + i
					end
				end
			end

			if dest == -1 or PathFinder.distance[dest] == Jm.INT_MAX or hero.rooted then
				GLog.w(Messages.get(Preparation, "out_of_reach"))
				if hero.rooted then
					J.PixelScene.shake(1, 1)
				end
				return
			end

			hero.pos = dest
			level:occupyCell(hero)
			-- prevents the hero from being interrupted by seeing new enemies
			Dungeon.observe()
			J.GameScene.updateFog()
			hero:checkVisibleMobs()

			hero.sprite:place(hero.pos)
			hero.sprite:turnTo(hero.pos, cell)
			local Speck = J.Speck
			J.CellEmitter.get(hero.pos):burst(Speck.factory(Speck.WOOL), 6)
			J.Sample.INSTANCE:play(J.Assets.Sounds.PUFF)

			hero.curAction = Class.make(J.HeroAction.Attack, enemy)
			hero:next()
		end
	end

	listener.prompt = function(_self: any): string
		return J.Messages.get(Preparation, "prompt", AttackLevel.getLvl(prep.turnsInvis):blinkDistance())
	end

	return listener
end

return Preparation
