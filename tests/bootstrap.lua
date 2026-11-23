-- Minimal test helpers for addon logic that does not touch the WoW API.
T = { passed = 0, failed = 0 }

local function show(v)
	if type(v) == "string" then return string.format("%q", v) end
	return tostring(v)
end

-- Loads an addon file the way WoW does: the chunk receives (addonName, ns).
function T.load(relPath, ns)
	local chunk, err = loadfile(PROJECT_ROOT .. "/DontBeFooled/" .. relPath)
	if not chunk then error(err, 2) end
	chunk("DontBeFooled", ns)
	return ns
end

-- Fresh namespace with the pure modules loaded, plus the English/Portuguese strings it needs.
function T.ns(files)
	local ns = { L = { MISSING = "faltam" } }
	for _, f in ipairs(files or {}) do T.load(f, ns) end
	return ns
end

function T.eq(actual, expected, msg)
	if actual ~= expected then
		error((msg and (msg .. ": ") or "") .. "expected " .. show(expected) .. ", got " .. show(actual), 2)
	end
end

function T.test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		T.passed = T.passed + 1
	else
		T.failed = T.failed + 1
		print("FAIL  " .. name .. "\n      " .. tostring(err))
	end
end
