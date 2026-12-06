-- Server-owned quest progress. Steps run in order and each has a minimum duration
-- measured on the server. Only server code calls `advance`; no remote should.
local StepMachine = {}
StepMachine.__index = StepMachine

export type Step = { id: string, minSeconds: number }
export type FlagReason = "not_started" | "out_of_order" | "too_fast"

export type Options = {
	clock: (() -> number)?,
	onFlag: ((key: any, reason: FlagReason, stepId: string) -> ())?,
	onComplete: ((key: any) -> ())?,
}

type Progress = { index: number, startedAt: number }

export type StepMachine = typeof(setmetatable(
	{} :: {
		steps: { Step },
		clock: () -> number,
		onFlag: (key: any, reason: FlagReason, stepId: string) -> (),
		onComplete: (key: any) -> (),
		progress: { [any]: Progress },
	},
	StepMachine
))

local function noop() end

function StepMachine.new(steps: { Step }, options: Options?): StepMachine
	assert(#steps > 0, "a quest needs at least one step")
	local opts: Options = options or {}
	return setmetatable({
		steps = steps,
		clock = opts.clock or os.clock,
		onFlag = opts.onFlag or noop,
		onComplete = opts.onComplete or noop,
		progress = {},
	}, StepMachine)
end

function StepMachine.start(self: StepMachine, key: any)
	self.progress[key] = { index = 1, startedAt = self.clock() }
end

-- Returns true if `stepId` was the current step and has lasted long enough.
function StepMachine.advance(self: StepMachine, key: any, stepId: string): boolean
	local state = self.progress[key]
	if not state then
		self.onFlag(key, "not_started", stepId)
		return false
	end
	local step = self.steps[state.index]
	if not step or step.id ~= stepId then
		self.onFlag(key, "out_of_order", stepId)
		return false
	end
	local now = self.clock()
	if now - state.startedAt < step.minSeconds then
		self.onFlag(key, "too_fast", stepId)
		return false
	end
	state.index += 1
	state.startedAt = now
	if state.index > #self.steps then
		self.onComplete(key)
	end
	return true
end

-- nil when not started or already complete.
function StepMachine.currentStep(self: StepMachine, key: any): string?
	local state = self.progress[key]
	local step = state and self.steps[state.index]
	return step and step.id
end

function StepMachine.isComplete(self: StepMachine, key: any): boolean
	local state = self.progress[key]
	return state ~= nil and state.index > #self.steps
end

function StepMachine.forget(self: StepMachine, key: any)
	self.progress[key] = nil
end

return StepMachine
