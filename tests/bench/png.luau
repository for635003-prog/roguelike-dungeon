-- Decodes every original PNG and compares it with reference RGBA dumps (made by Pillow):
--   lune run tests/bench/png <dir with list.txt and .rgba files>
local fs = require("@lune/fs")
local process = require("@lune/process")
local L = require("../lib/load")
local Png = L.shared("Gfx/Png")

local dir = process.args[1]
local ROOT = "../spd-reference/core/src/main/assets/"
local bad, good, t = 0, 0, os.clock()
for rel in string.gmatch(fs.readFile(dir .. "/list.txt"), "[^\r\n]+") do
	local img = Png.decode(buffer.fromstring(fs.readFile(ROOT .. rel)))
	local ref = fs.readFile(dir .. "/" .. string.gsub(string.gsub(rel, "/", "_"), "%.png$", "") .. ".rgba")
	local got = buffer.tostring(img.buf)
	if got ~= ref then
		-- fully transparent pixels may differ only in colour: compare alpha-zero pixels as equal
		local diff = 0
		for i = 0, #ref // 4 - 1 do
			local a1 = string.byte(ref, i * 4 + 4)
			local a2 = buffer.readu8(img.buf, i * 4 + 3)
			if
				a1 ~= a2 or (a1 ~= 0 and string.sub(ref, i * 4 + 1, i * 4 + 3) ~= buffer.readstring(img.buf, i * 4, 3))
			then
				diff += 1
			end
		end
		if diff > 0 then
			bad += 1
			print("DIFF", rel, img.w, img.h, diff, "pixels")
		else
			good += 1
		end
	else
		good += 1
	end
end
print(string.format("%d match, %d differ, %.2f s", good, bad, os.clock() - t))
