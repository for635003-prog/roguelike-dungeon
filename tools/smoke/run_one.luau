-- One smoke run (tests/lib/smoke_run.luau) from the command line, from the repository root:
--   lune run tools/smoke/run_one CLASS SEED [FLOORS] [ITEMS] [FPS]
-- Prints the run's log, each finding with its stack, and a last line
--   @@RESULT <class> <seed> deepest=<n> amulet=<bool> won=<bool> findings=<n> frames=<n> seconds=<s>
local process = require("@lune/process")
local Smoke = require("../../tests/lib/smoke_run")

local r = Smoke.run({
	class = process.args[1] or "WARRIOR",
	seed = process.args[2] or "SMOKE-1",
	floors = tonumber(process.args[3]),
	items = tonumber(process.args[4]),
	dt = if process.args[5] then 1 / (tonumber(process.args[5]) :: number) else nil,
})
for _, f in r.findings do
	print(string.format("@@FINDING [%s] %s: %s\n%s", f.kind, f.at, f.msg, f.stack))
end
for _, n in r.notes do
	print("@@NOTE " .. n)
end
print(
	string.format(
		"@@RESULT %s %s deepest=%d amulet=%s won=%s findings=%d frames=%d seconds=%.0f",
		r.class,
		r.seed,
		r.deepest,
		tostring(r.amulet),
		tostring(r.won),
		#r.findings,
		r.frames,
		r.seconds
	)
)
process.exit(if #r.findings == 0 then 0 else 1)
