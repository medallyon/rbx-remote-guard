-- Idempotent reward grants. `grants` is the set of grant ids stored in the player's
-- profile. Only safe when the profile is session-locked: two servers holding the
-- same profile each see their own copy of the set.
local Grants = {}

export type GrantSet = { [string]: number }

-- Runs `apply` once per `grantId` for the life of the profile. Returns false if
-- the id was already granted, so retries, rejoins and double clicks are harmless.
function Grants.grant(grants: GrantSet, grantId: string, apply: () -> (), now: number?): boolean
	if grants[grantId] then
		return false
	end
	-- Recorded before `apply` so an error in `apply` cannot lead to a second payout.
	grants[grantId] = now or os.time()
	apply()
	return true
end

function Grants.has(grants: GrantSet, grantId: string): boolean
	return grants[grantId] ~= nil
end

return Grants
