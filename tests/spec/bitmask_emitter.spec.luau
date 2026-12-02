-- BitmaskEmitter emits where the original's does: tests/fixtures/bitmask_emitter.txt, printed by
-- tools/oracle/BitmaskEmitterOracle.java (bash tools/oracle/run-bitmask-emitter.sh). An image of a
-- sprite sheet, on one frame, placed and scaled, gets a BitmaskEmitter whose factory records the
-- points it is given; emit(i) runs twelve times under the seed, drawing until it lands on a pixel
-- that is not transparent, then the next Random.Int() of that generator must match too.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local E: { { string } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/bitmask_emitter.txt"), "[^\r\n]+") do
	local w = {}
	for t in string.gmatch(line, "%S+") do
		table.insert(w, t)
	end
	if w[1] == "E" then
		table.insert(E, w)
	end
end

-- the oracle's cases: asset, frame size, frame, x, y, scale x, scale y, seed
local CASES = {
	{ "rat", "sprites/rat.png", 16, 15, 0, 10, 20, 2, 3, 1 },
	{ "rat", "sprites/rat.png", 16, 15, 0, 10, 20, 2, 3, 2 },
	{ "rat_die", "sprites/rat.png", 16, 15, 12, -4.5, 7.25, 1, 1, 3 },
	{ "goo", "sprites/goo.png", 20, 14, 3, 100, 50, 0.5, 0.5, 4 },
	{ "spinner", "sprites/spinner.png", 16, 16, 5, 0, 0, 1.5, 1.5, 5 },
}

return {
	["BitmaskEmitter emits on the original's points"] = function()
		local Random = J.Random
		check(#E == #CASES, "cases")
		for i, c in CASES do
			local img = Class.make(J.Image, c[2])
			img:frame(Class.make(J.TextureFilm, img._texture, c[3], c[4]):get(c[5]))
			img.x = f32(c[6])
			img.y = f32(c[7])
			img.scale:set(f32(c[8]), f32(c[9]))
			local e = Class.make(J.BitmaskEmitter, img)
			local pts = {}
			local factory = Class.make(J.Emitter.Factory)
			factory.emit = function(_self: any, _emitter: any, index: number, px: number, py: number)
				table.insert(pts, `{index}:{Jm.dstr(px)},{Jm.dstr(py)}`)
			end
			e.factory = factory
			Random.pushGenerator(c[10])
			for k = 0, 11 do
				e:emit(k)
			end
			local next = Random.Int()
			Random.popGenerator()
			local w = E[i]
			local where = `{c[1]} seed {c[10]}`
			check(w[2] == c[1] and w[3] == tostring(c[10]), where .. ": fixture line")
			local got = table.concat(pts, ";")
			check(got == w[4], `{where}: points\n got  {got}\n want {w[4]}`)
			check(tostring(next) == w[5], `{where}: next draw {next}, want {w[5]}`)
		end
	end,
}
