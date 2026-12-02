-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/journal/Journal.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- saveGlobal() and saveGlobal(force) are one function.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Journal = Class.new("com.shatteredpixel.shatteredpixeldungeon.journal.Journal")

Journal.JOURNAL_FILE = "journal.dat"

local loaded = false

function Journal.loadGlobal()
	if loaded then
		return
	end

	local bundle
	local ok, result = pcall(J.FileUtils.bundleFromFile, Journal.JOURNAL_FILE)
	if ok then
		bundle = result
	elseif Jm.catches(result, "IOException") then
		bundle = Class.make(J.Bundle)
	else
		error(result, 0)
	end

	J.Catalog.restore(bundle)
	J.Bestiary.restore(bundle)
	J.Document.restore(bundle)

	loaded = true
end

--clears all loaded data
function Journal.unload()
	J.Catalog.unload()
	J.Bestiary.unload()
	J.Document.unload()
	loaded = false
	Journal.saveNeeded = false
end

--package-private
Journal.saveNeeded = false

function Journal.saveGlobal(force: boolean?)
	if not force and not Journal.saveNeeded then
		return
	end

	local bundle = Class.make(J.Bundle)

	J.Catalog.store(bundle)
	J.Bestiary.store(bundle)
	J.Document.store(bundle)

	local ok, err = pcall(J.FileUtils.bundleToFile, Journal.JOURNAL_FILE, bundle)
	if ok then
		Journal.saveNeeded = false
	elseif Jm.catches(err, "IOException") then
		J.ShatteredPixelDungeon.reportException(err)
	else
		error(err, 0)
	end
end

return Journal
