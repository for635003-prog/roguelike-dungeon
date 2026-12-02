-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/journal/Notes.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The run's journal: landmarks, the keys the hero holds (they live here, not in the backpack) and
-- custom notes, saved in game.dat.
--
-- Fields that share a method's name get a leading underscore (docs/PORTING.md section 3):
-- Record's depth is `_depth`, CustomRecord's ID and title are `_ID` and `_title`. Overloads are
-- one function each, told apart by their arguments: add/remove(Landmark[, depth]), add/remove(Key)
-- and add/remove(CustomRecord); getRecords(Class) and getRecords(depth); findCustomRecord(ID) and
-- findCustomRecord(Class); KeyRecord's quantity() and quantity(num); CustomRecord's constructors.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Notes = Class.new("com.shatteredpixel.shatteredpixeldungeon.journal.Notes")

-- ---------- Record ----------

local Record = Class.new("com.shatteredpixel.shatteredpixeldungeon.journal.Notes$Record")
Class.implements(Record, J.Bundlable)
Notes.Record = Record

function Record:init()
	--TODO currently notes can only relate to branch = 0, add branch support here if that changes
	self._depth = 0
end

function Record:depth(): number
	return self._depth
end

function Record:icon(): any
	return J.Icons.STAIRS:get()
end

function Record:secondIcon(): any
	return nil
end

function Record:quantity(): number
	return 1
end

-- protected abstract int order(); public abstract String title(); public abstract String desc();
-- public abstract boolean equals(Object obj);

function Record:compareTo(another: any): number
	return another:depth() - self:depth()
end

local DEPTH = "depth"

function Record:restoreFromBundle(bundle: any)
	self._depth = bundle:getInt(DEPTH)
end

function Record:storeInBundle(bundle: any)
	bundle:put(DEPTH, self._depth)
end

-- ---------- Landmark ----------

local Landmark = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.journal.Notes$Landmark", {
	"CHASM_FLOOR",
	"WATER_FLOOR",
	"GRASS_FLOOR",
	"DARK_FLOOR",
	"LARGE_FLOOR",
	"TRAPS_FLOOR",
	"SECRETS_FLOOR",

	"SHOP",
	"ALCHEMY",
	"GARDEN",
	"DISTANT_WELL",
	"WELL_OF_HEALTH",
	"WELL_OF_AWARENESS",
	"SACRIFICIAL_FIRE",
	"STATUE",

	"LOST_PACK",
	"BEACON_LOCATION",

	"GHOST",
	"RAT_KING",
	"WANDMAKER",
	"TROLL",
	"IMP",

	"DEMON_SPAWNER",
})
Notes.Landmark = Landmark

-- ---------- LandmarkRecord ----------

local LandmarkRecord = Class.new("com.shatteredpixel.shatteredpixeldungeon.journal.Notes$LandmarkRecord", Record)
Notes.LandmarkRecord = LandmarkRecord

-- LandmarkRecord() and LandmarkRecord(landmark, depth)
function LandmarkRecord:init(landmark: any?, depth: number?)
	Record.init(self)
	self.landmark = nil :: any
	if landmark ~= nil then
		self.landmark = landmark
		self._depth = depth
	end
end

-- new Image(new <sprite>()): the sprite's look as an image
local function imageOf(spriteName: string): any
	return Class.make(J.Image, Class.make(J[spriteName]))
end

function LandmarkRecord:icon(): any
	local Icons = J.Icons
	local l = self.landmark
	if l == Landmark.CHASM_FLOOR then
		return Icons.STAIRS_CHASM:get()
	elseif l == Landmark.WATER_FLOOR then
		return Icons.STAIRS_WATER:get()
	elseif l == Landmark.GRASS_FLOOR then
		return Icons.STAIRS_GRASS:get()
	elseif l == Landmark.DARK_FLOOR then
		return Icons.STAIRS_DARK:get()
	elseif l == Landmark.LARGE_FLOOR then
		return Icons.STAIRS_LARGE:get()
	elseif l == Landmark.TRAPS_FLOOR then
		return Icons.STAIRS_TRAPS:get()
	elseif l == Landmark.SECRETS_FLOOR then
		return Icons.STAIRS_SECRETS:get()
	elseif l == Landmark.SHOP then
		if self._depth == 20 then
			return imageOf("ImpSprite")
		else
			return imageOf("ShopkeeperSprite")
		end
	elseif l == Landmark.ALCHEMY then
		return Icons.get(Icons.ALCHEMY)
	elseif l == Landmark.GARDEN then
		return Icons.get(Icons.GRASS)
	elseif l == Landmark.DISTANT_WELL then
		return Icons.get(Icons.DISTANT_WELL)
	elseif l == Landmark.WELL_OF_HEALTH then
		return Icons.get(Icons.WELL_HEALTH)
	elseif l == Landmark.WELL_OF_AWARENESS then
		return Icons.get(Icons.WELL_AWARENESS)
	elseif l == Landmark.SACRIFICIAL_FIRE then
		return Icons.get(Icons.SACRIFICE_ALTAR)
	elseif l == Landmark.STATUE then
		return imageOf("StatueSprite")
	elseif l == Landmark.LOST_PACK then
		return Icons.get(Icons.BACKPACK_LRG)
	elseif l == Landmark.BEACON_LOCATION then
		return Class.make(J.ItemSprite, J.ItemSpriteSheet.RETURN_BEACON)
	elseif l == Landmark.GHOST then
		return imageOf("GhostSprite")
	elseif l == Landmark.RAT_KING then
		return imageOf("RatKingSprite")
	elseif l == Landmark.WANDMAKER then
		return imageOf("WandmakerSprite")
	elseif l == Landmark.TROLL then
		return imageOf("BlacksmithSprite")
	elseif l == Landmark.IMP then
		return imageOf("ImpSprite")
	elseif l == Landmark.DEMON_SPAWNER then
		return imageOf("SpawnerSprite")
	end
	return Icons.STAIRS:get()
end

-- Level.Feeling, the class whose text the floor landmarks use
local function feeling(): any
	return J.Level.Feeling
end

function LandmarkRecord:title(): string
	local Messages = J.Messages
	local l = self.landmark
	if l == Landmark.CHASM_FLOOR then
		return Messages.get(feeling(), "chasm_title")
	elseif l == Landmark.WATER_FLOOR then
		return Messages.get(feeling(), "water_title")
	elseif l == Landmark.GRASS_FLOOR then
		return Messages.get(feeling(), "grass_title")
	elseif l == Landmark.DARK_FLOOR then
		return Messages.get(feeling(), "dark_title")
	elseif l == Landmark.LARGE_FLOOR then
		return Messages.get(feeling(), "large_title")
	elseif l == Landmark.TRAPS_FLOOR then
		return Messages.get(feeling(), "traps_title")
	elseif l == Landmark.SECRETS_FLOOR then
		return Messages.get(feeling(), "secrets_title")
	elseif l == Landmark.LOST_PACK then
		return Messages.get(J.LostBackpack, "name")
	elseif l == Landmark.BEACON_LOCATION then
		return Messages.get(J.BeaconOfReturning, "name")
	end
	return Messages.get(Landmark, l:name())
end

function LandmarkRecord:desc(): string
	local Messages = J.Messages
	local l = self.landmark
	if l == Landmark.CHASM_FLOOR then
		return Messages.get(feeling(), "chasm_desc")
	elseif l == Landmark.WATER_FLOOR then
		return Messages.get(feeling(), "water_desc")
	elseif l == Landmark.GRASS_FLOOR then
		return Messages.get(feeling(), "grass_desc")
	elseif l == Landmark.DARK_FLOOR then
		return Messages.get(feeling(), "dark_desc")
	elseif l == Landmark.LARGE_FLOOR then
		return Messages.get(feeling(), "large_desc")
	elseif l == Landmark.TRAPS_FLOOR then
		return Messages.get(feeling(), "traps_desc")
	elseif l == Landmark.SECRETS_FLOOR then
		return Messages.get(feeling(), "secrets_desc")
	elseif l == Landmark.SHOP then
		if self._depth == 20 then
			return Messages.get(J.ImpShopkeeper, "desc")
		else
			return Messages.get(J.Shopkeeper, "desc")
		end
	elseif l == Landmark.ALCHEMY then
		return Messages.get(J.Level, "alchemy_desc")
	elseif l == Landmark.GARDEN then
		return Messages.get(J.Foliage, "desc")
	elseif l == Landmark.DISTANT_WELL then
		-- WeakFloorRoom.HiddenWell, made on first use
		return Messages.get(J.WeakFloorRoom.hiddenWell(), "desc")
	elseif l == Landmark.WELL_OF_HEALTH then
		return Messages.get(J.WaterOfHealth, "desc")
	elseif l == Landmark.WELL_OF_AWARENESS then
		return Messages.get(J.WaterOfAwareness, "desc")
	elseif l == Landmark.SACRIFICIAL_FIRE then
		return Messages.get(J.SacrificialFire, "desc")
	elseif l == Landmark.STATUE then
		return Messages.get(J.Statue, "desc")
	elseif l == Landmark.LOST_PACK then
		return Messages.get(J.LostBackpack, "desc")
	elseif l == Landmark.BEACON_LOCATION then
		return Messages.get(J.BeaconOfReturning, "desc")
	elseif l == Landmark.GHOST then
		return Messages.get(J.Ghost, "desc")
	elseif l == Landmark.RAT_KING then
		return Class.make(J.RatKing):description() --variable description based on holiday/run state
	elseif l == Landmark.WANDMAKER then
		return Messages.get(J.Wandmaker, "desc")
	elseif l == Landmark.TROLL then
		return Messages.get(J.Blacksmith, "desc")
	elseif l == Landmark.IMP then
		return Messages.get(J.Imp, "desc")
	elseif l == Landmark.DEMON_SPAWNER then
		return Messages.get(J.DemonSpawner, "desc")
	end
	return ""
end

function LandmarkRecord:order(): number
	return self.landmark:ordinal()
end

function LandmarkRecord:equals(obj: any): boolean
	return Class.isA(obj, LandmarkRecord) and self.landmark == obj.landmark and self:depth() == obj:depth()
end

local LANDMARK = "landmark"

function LandmarkRecord:restoreFromBundle(bundle: any)
	Record.restoreFromBundle(self, bundle)
	self.landmark = Landmark.valueOf(bundle:getString(LANDMARK))
end

function LandmarkRecord:storeInBundle(bundle: any)
	Record.storeInBundle(self, bundle)
	bundle:put(LANDMARK, self.landmark:name())
end

-- ---------- KeyRecord ----------

local KeyRecord = Class.new("com.shatteredpixel.shatteredpixeldungeon.journal.Notes$KeyRecord", Record)
Notes.KeyRecord = KeyRecord

-- KeyRecord() and KeyRecord(key)
function KeyRecord:init(key: any?)
	Record.init(self)
	self.key = key
end

function KeyRecord:depth(): number
	return self.key.depth
end

function KeyRecord:icon(): any
	return Class.make(J.ItemSprite, self.key)
end

function KeyRecord:secondIcon(): any
	if self:quantity() > 1 then
		local text = Class.make(J.BitmapText, tostring(self:quantity()), J.PixelScene.pixelFont)
		text:measure()
		return text
	else
		return nil
	end
end

function KeyRecord:title(): string
	return self.key:title()
end

function KeyRecord:desc(): string
	return self.key:desc()
end

function KeyRecord:type(): any
	return Class.of(self.key)
end

function KeyRecord:order(): number
	return 1000 + J.Generator.Category.order(self.key)
end

-- quantity() and quantity(num)
function KeyRecord:quantity(num: number?): number?
	if num == nil then
		return self.key:quantity()
	end
	self.key:quantity(num)
	return nil
end

function KeyRecord:equals(obj: any): boolean
	return Class.isA(obj, KeyRecord) and self.key:isSimilar(obj.key)
end

local KEY = "key"

function KeyRecord:restoreFromBundle(bundle: any)
	Record.restoreFromBundle(self, bundle)
	self.key = bundle:get(KEY)
end

function KeyRecord:storeInBundle(bundle: any)
	Record.storeInBundle(self, bundle)
	bundle:put(KEY, self.key)
end

-- ---------- CustomRecord ----------

local CustomType = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.journal.Notes$CustomType", {
	"TEXT",
	"DEPTH",
	"ITEM_TYPE",
	"SPECIFIC_ITEM",
})
Notes.CustomType = CustomType

local CustomRecord = Class.new("com.shatteredpixel.shatteredpixeldungeon.journal.Notes$CustomRecord", Record)
Notes.CustomRecord = CustomRecord

local nextCustomID = 0

local function isClass(x: any): boolean
	return type(x) == "table" and rawget(x, "__fullName") ~= nil
end

-- CustomRecord(), CustomRecord(title, desc), CustomRecord(depth, title, desc),
-- CustomRecord(Class itemCls, title, desc) and CustomRecord(Item item, title, desc)
function CustomRecord:init(...: any)
	Record.init(self)
	self.type = nil :: any

	self._ID = -1
	self.itemClass = nil :: any

	self._title = nil :: string?
	self.body = nil :: string?

	local n = select("#", ...)
	if n == 2 then
		local title, desc = ...
		self.type = CustomType.TEXT
		self._title = title
		self.body = desc
	elseif n == 3 then
		local first, title, desc = ...
		if type(first) == "number" then
			self.type = CustomType.DEPTH
			self._depth = first
		elseif isClass(first) then
			self.type = CustomType.ITEM_TYPE
			self.itemClass = first
		else
			self.type = CustomType.SPECIFIC_ITEM
			self.itemClass = Class.of(first)
		end
		self._title = title
		self.body = desc
	end
end

function CustomRecord:assignID()
	if self._ID == -1 then
		self._ID = nextCustomID
		nextCustomID += 1
	end
end

function CustomRecord:ID(): number
	return self._ID
end

function CustomRecord:depth(): number
	if self.type == CustomType.DEPTH then
		return self._depth
	else
		return 0
	end
end

function CustomRecord:icon(): any
	local t = self.type
	if t == CustomType.DEPTH then
		return J.Icons.STAIRS:get()
	elseif t == CustomType.ITEM_TYPE or t == CustomType.SPECIFIC_ITEM then
		local i = Class.instantiate(self.itemClass)
		return Class.make(J.ItemSprite, i)
	end
	-- TEXT, and the default
	return J.Icons.SCROLL_COLOR:get()
end

function CustomRecord:secondIcon(): any
	local t = self.type
	if t == CustomType.DEPTH then
		local text = Class.make(J.BitmapText, tostring(self:depth()), J.PixelScene.pixelFont)
		text:measure()
		return text
	elseif t == CustomType.ITEM_TYPE or t == CustomType.SPECIFIC_ITEM then
		local item = Class.instantiate(self.itemClass)
		if item:isIdentified() and item.icon ~= -1 then
			local secondIcon = Class.make(J.Image, J.Assets.Sprites.ITEM_ICONS)
			secondIcon:frame(J.ItemSpriteSheet.Icons.film:get(item.icon))
			return secondIcon
		end
		return nil
	end
	-- TEXT, and the default
	return nil
end

function CustomRecord:order(): number
	return 2000 + self._ID
end

function CustomRecord:editText(title: string, desc: string)
	self._title = title
	self.body = desc
end

function CustomRecord:title(): string
	return self._title :: string
end

function CustomRecord:desc(): string
	return self.body :: string
end

function CustomRecord:equals(obj: any): boolean
	return Class.isA(obj, CustomRecord) and obj._ID == self._ID
end

local TYPE = "type"
local ID_NUMBER = "id_number"

local ITEM_CLASS = "item_class"

local TITLE = "title"
local BODY = "body"

function CustomRecord:storeInBundle(bundle: any)
	Record.storeInBundle(self, bundle)
	bundle:put(TYPE, self.type)
	bundle:put(ID_NUMBER, self._ID)
	if self.itemClass ~= nil then
		bundle:put(ITEM_CLASS, self.itemClass)
	end
	bundle:put(TITLE, self._title)
	bundle:put(BODY, self.body)
end

function CustomRecord:restoreFromBundle(bundle: any)
	Record.restoreFromBundle(self, bundle)
	self.type = bundle:getEnum(TYPE, CustomType)
	self._ID = bundle:getInt(ID_NUMBER)

	if bundle:contains(ITEM_CLASS) then
		self.itemClass = bundle:getClass(ITEM_CLASS)
	end

	self._title = bundle:getString(TITLE)
	self.body = bundle:getString(BODY)
end

-- ---------- the notes ----------

local records: any = nil

function Notes.reset()
	records = Class.make(J.ArrayList)
end

local RECORDS = "records"
local NEXT_CUSTOM_ID = "next_custom_id"

local function comparator(r1: any, r2: any): number
	return r1:order() - r2:order()
end

function Notes.storeInBundle(bundle: any)
	bundle:put(RECORDS, records)
	bundle:put(NEXT_CUSTOM_ID, nextCustomID)
end

function Notes.restoreFromBundle(bundle: any)
	records = Class.make(J.ArrayList)
	nextCustomID = bundle:getInt(NEXT_CUSTOM_ID)
	for _, rec in bundle:getCollection(RECORDS) do
		records:add(rec)
	end
end

-- add(Landmark), add(Landmark, depth), add(Key) and add(CustomRecord)
function Notes.add(x: any, depth: number?): boolean
	if Class.isA(x, Landmark) then
		local l = Class.make(LandmarkRecord, x, if depth == nil then J.Dungeon.depth else depth)
		if not records:contains(l) then
			local result = records:add(l)
			J.Collections.sort(records, comparator)
			return result
		end
		return false
	elseif Class.isA(x, CustomRecord) then
		local rec = x
		rec:assignID()
		if not records:contains(rec) then
			local result = records:add(rec)
			J.Collections.sort(records, comparator)
			return result
		end
		return false
	end

	local key = x
	local k = Class.make(KeyRecord, key)
	if not records:contains(k) then
		local result = records:add(k)
		J.Collections.sort(records, comparator)
		return result
	else
		k = records:get(records:indexOf(k))
		k:quantity(k:quantity() + key:quantity())
		return true
	end
end

-- contains(landmark) and contains(landmark, depth)
function Notes.contains(landmark: any, depth: number?): boolean
	return records:contains(Class.make(LandmarkRecord, landmark, if depth == nil then J.Dungeon.depth else depth))
end

-- remove(Landmark), remove(Landmark, depth), remove(Key) and remove(CustomRecord). A nil is a
-- null Landmark: Java's callers pass `landmark()`, statically a Landmark, which may return null
function Notes.remove(x: any, depth: number?): boolean
	if x == nil or Class.isA(x, Landmark) then
		return records:remove(Class.make(LandmarkRecord, x, if depth == nil then J.Dungeon.depth else depth))
	elseif Class.isA(x, CustomRecord) then
		local rec = x
		if records:contains(rec) then
			records:remove(rec)
			return true
		end
		return false
	end

	local key = x
	local k = Class.make(KeyRecord, key)
	if records:contains(k) then
		J.Catalog.countUses(Class.of(key), key:quantity())
		k = records:get(records:indexOf(k))
		k:quantity(k:quantity() - key:quantity())
		if k:quantity() <= 0 then
			records:remove(k)
		end
		return true
	end
	return false
end

function Notes.keyCount(key: any): number
	local k = Class.make(KeyRecord, key)
	if records:contains(k) then
		k = records:get(records:indexOf(k))
		return k:quantity()
	else
		return 0
	end
end

-- getRecords(Class<T> recordType) and getRecords(int depth)
function Notes.getRecords(arg: any): any
	local filtered = Class.make(J.ArrayList)
	if type(arg) ~= "number" then
		local recordType = arg
		for _, rec in records do
			if Class.isA(rec, recordType) then
				filtered:add(rec)
			end
		end
		return filtered
	end

	local depth = arg
	for _, rec in records do
		if rec:depth() == depth and not Class.isA(rec, CustomRecord) then
			filtered:add(rec)
		end
	end

	J.Collections.sort(filtered, comparator)

	return filtered
end

-- findCustomRecord(int ID) and findCustomRecord(Class itemClass)
function Notes.findCustomRecord(arg: any): any
	if type(arg) == "number" then
		for _, rec in records do
			if Class.isA(rec, CustomRecord) and rec._ID == arg then
				return rec
			end
		end
		return nil
	end

	for _, rec in records do
		if Class.isA(rec, CustomRecord) and rec.type == CustomType.ITEM_TYPE and rec.itemClass == arg then
			return rec
		end
	end
	return nil
end

function Notes.customRecordLimit(): number
	return 5
end

return Notes
