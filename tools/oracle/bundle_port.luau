-- Writes the port's bundle for tools/oracle/BundleOracle.java to read back, from the repository root:
--   lune run tools/oracle/bundle_port
--   tools/oracle/run-bundle.sh > tests/fixtures/bundle.txt
local fs = require("@lune/fs")
local cases = require("../../tests/lib/bundle_cases")

local text, gz = cases.portFiles()
fs.writeFile("tests/fixtures/bundle_port.json", text)
fs.writeFile("tests/fixtures/bundle_port_gz.b64", cases.base64(gz) .. "\n")
print("wrote tests/fixtures/bundle_port.json and bundle_port_gz.b64")
