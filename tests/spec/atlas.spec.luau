-- Atlas gives the original's frames: tests/fixtures/atlas.txt, printed by
-- tools/oracle/AtlasOracle.java (bash tools/oracle/run-atlas.sh). Over two textures: frames by index
-- after each of the three grid forms, named frames added by pixel bounds and by rect, a missing key,
-- and uvRect, each with Atlas.width and height.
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

local want: { string } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/atlas.txt"), "[^\r\n]+") do
	table.insert(want, line)
end

local function r(f: any): string
	if f == nil then
		return "null"
	end
	return `{Jm.dstr(f.left)},{Jm.dstr(f.top)},{Jm.dstr(f.right)},{Jm.dstr(f.bottom)}`
end

return {
	["Atlas gives the original's frames"] = function()
		local got: { string } = {}
		local function line(tex: string, name: string, a: any, f: any)
			table.insert(
				got,
				`A {tex} {name} {r(f)} {if f == nil then "-" else Jm.dstr(a:width(f))} {if f == nil
					then "-"
					else Jm.dstr(a:height(f))}`
			)
		end
		for _, tex in { "sprites/rat.png", "interfaces/chrome.png" } do
			local t = J.TextureCache.get(tex)
			local a = Class.make(J.Atlas, t)
			table.insert(got, `T {tex} {t.width} {t.height} {tostring(t.atlas == a)}`)
			a:grid(16)
			for i = 0, 11, 3 do
				line(tex, "g1_" .. i, a, a:get(i))
			end
			a:grid(16, 15)
			for i = 0, 11, 3 do
				line(tex, "g2_" .. i, a, a:get(i))
			end
			a:grid(3, 5, 10, 12, 7)
			for i = 0, 21, 3 do
				line(tex, "g5_" .. i, a, a:get(i))
			end
			a:add("a", 1, 2, 30, 40)
			a:add("b", Class.make(J.RectF, f32(0.25), f32(0.5), f32(0.75), 1))
			line(tex, "named_a", a, a:get("a"))
			line(tex, "named_b", a, a:get("b"))
			line(tex, "named_none", a, a:get("none"))
			line(tex, "uv", a, J.Atlas.uvRect(t, 7, 3, 21, 17))
		end
		check(#got == #want, `lines: {#got}, want {#want}`)
		for i, w in want do
			check(got[i] == w, `line {i}\n got  {got[i]}\n want {w}`)
		end
	end,
}
