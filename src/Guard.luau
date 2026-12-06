-- Argument checks for RemoteEvent handlers. Every value a client sends is `unknown`
-- until one of these says otherwise.
local Guard = {}

-- Rejects NaN (NaN ~= NaN) and, with finite bounds, both infinities.
function Guard.number(value: unknown, min: number, max: number): boolean
	return type(value) == "number" and value == value and value >= min and value <= max
end

function Guard.integer(value: unknown, min: number, max: number): boolean
	return type(value) == "number" and Guard.number(value, min, max) and value % 1 == 0
end

function Guard.string(value: unknown, maxLength: number): boolean
	return type(value) == "string" and #value <= maxLength
end

-- `allowed` is a set: { arena = true, lobby = true }
function Guard.oneOf(value: unknown, allowed: { [string]: boolean }): boolean
	return type(value) == "string" and allowed[value] == true
end

-- A sequential array of at most `maxLength` entries. Stops counting early so a
-- huge table costs no more than a small one.
function Guard.array(value: unknown, maxLength: number): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for key in value do
		count += 1
		if count > maxLength or key ~= count then
			return false
		end
	end
	return true
end

-- Roblox only. Also rejects instances the client created locally, since those
-- never replicate and arrive as nil.
function Guard.instanceUnder(value: unknown, ancestor: Instance): boolean
	return typeof(value) == "Instance" and value:IsDescendantOf(ancestor)
end

return Guard
