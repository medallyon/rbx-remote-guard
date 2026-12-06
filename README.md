# rbx-remote-guard

Small server-side building blocks for Roblox remotes that should not trust the client. Companion code to the article "Hardening a Roblox hub experience" (link follows on publication).

The rule behind all of it: **the client sends intent, the server decides outcomes.**

| Module | What it stops |
|---|---|
| `Guard` | Bad arguments: wrong types, NaN, infinity, out-of-range numbers, oversized strings and tables, instances outside the expected folder |
| `RateLimiter` | Remote spam. Token bucket per player, one limiter per remote |
| `StepMachine` | Faked progress. Quest steps advance only from server code, in order, with a server-measured minimum duration per step |
| `Grants` | Duplicate payouts. Each reward id pays out once per profile |

## Install

Copy `src/` into your game as a ModuleScript named `RemoteGuard`, or sync it with Rojo using `default.project.json`.

## Use

```lua
local RemoteGuard = require(ReplicatedStorage.RemoteGuard)
local hitLimiter = RemoteGuard.RateLimiter.new(8) -- 8 per second

HitEnemy.OnServerEvent:Connect(function(player, target)
	if not hitLimiter:allow(player) then return end
	if not RemoteGuard.Guard.instanceUnder(target, workspace.Enemies) then return end
	-- distance and line-of-sight checks, then the server decides the outcome
end)
```

A full wiring sketch is in `examples/HitEnemy.server.luau`.

**`Grants` needs session locking.** It keeps the set of granted ids inside the player's profile, so it is only idempotent if one server at a time holds that profile. Use a session-locking data library (or `UpdateAsync` with your own lock) underneath it.

**Respond softly.** `StepMachine` reports violations through `onFlag` instead of kicking. A child on a bad connection can look like an exploiter for a second; log first, act on repeated flags.

## Tests

The modules have no Roblox dependency except `Guard.instanceUnder`, so the tests run in plain Luau:

```bash
luau tests/run.luau
# or
lune run tests/run.luau
```

## License

MIT
