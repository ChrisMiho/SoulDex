local _, ns = ...

local Named = {}
ns.Named = Named

local set

local function build()
	set = {}
	for _, name in ipairs(ns.NamedData or {}) do
		if type(name) == "string" then
			set[name] = true
		end
	end
end

function Named.reset()
	set = nil
end

function Named.listed(name)
	if type(name) ~= "string" then
		return false
	end
	if not set then
		build()
	end
	return set[name] == true
end

function Named.size()
	if not set then
		build()
	end
	local n = 0
	for _ in pairs(set) do
		n = n + 1
	end
	return n
end
