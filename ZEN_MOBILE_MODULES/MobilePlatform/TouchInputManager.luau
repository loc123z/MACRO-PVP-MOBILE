--!strict
--[[
	ZEN AUTO COMBO — Mobile Edition
	Module: MobilePlatform/TouchInputManager.luau
	Responsibility:
		Standard Roblox UserInputService touch manager with:
		- Strict activeInput multi-touch isolation
		- Tap-vs-drag threshold (>= 6px)
		- Anti-double-tap debounce
		- Automatic cleanup on InputEnded / TouchEnded / Cleanup
		No hover, no mouse cursor dependencies, no PC hotkeys.
]]

local UserInputService = game:GetService("UserInputService")

type DragTapOptions = {
	DragThresholdPx: number?,
	TapDebounceSec: number?,
	OnTap: (() -> ())?,
	OnDragStart: ((startPos: Vector2) -> ())?,
	OnDragMove: ((delta: Vector2, currentPos: Vector2) -> ())?,
	OnDragEnd: ((endPos: Vector2, wasDragged: boolean) -> ())?,
}

type SliderTouchOptions = {
	OnValuePosition: (screenPos: Vector2) -> (),
	OnDragEnd: (() -> ())?,
}

type TouchHandle = {
	Disconnect: () -> (),
	Reset: () -> (),
	IsActive: () -> boolean,
}

local MIN_DRAG_THRESHOLD_PX = 6

local TouchInputManager = {}

function TouchInputManager.Create(Core: any)
	local manager = {}
	local activeHandles: { TouchHandle } = {}
	local cleanedUp = false

	local function isValidTouch(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.Touch
	end

	function manager.AttachTapAndDrag(target: GuiObject, opts: DragTapOptions): TouchHandle
		local threshold = math.max(MIN_DRAG_THRESHOLD_PX, tonumber(opts.DragThresholdPx) or 8)
		local debounceSec = math.max(0.05, tonumber(opts.TapDebounceSec) or 0.18)

		local activeInput: InputObject? = nil
		local startPos = Vector2.zero
		local dragging = false
		local lastTapClock = 0
		local conns: { RBXScriptConnection } = {}

		local function resetState()
			activeInput = nil
			dragging = false
		end

		local function addConn(sig: RBXScriptSignal, fn: (...any) -> ())
			local c = Core.Connect(sig, fn)
			if c then
				table.insert(conns, c)
			end
		end

		addConn(target.InputBegan, function(input: InputObject)
			if cleanedUp or activeInput ~= nil then
				return
			end
			if not isValidTouch(input) then
				return
			end
			activeInput = input
			startPos = Vector2.new(input.Position.X, input.Position.Y)
			dragging = false
		end)

		addConn(UserInputService.InputChanged, function(input: InputObject)
			if cleanedUp or activeInput == nil or input ~= activeInput then
				return
			end
			local curPos = Vector2.new(input.Position.X, input.Position.Y)
			local delta = curPos - startPos
			if not dragging and delta.Magnitude >= threshold then
				dragging = true
				if opts.OnDragStart then
					Core.SafeCall("TouchInputManager.OnDragStart", opts.OnDragStart, startPos)
				end
			end
			if dragging and opts.OnDragMove then
				Core.SafeCall("TouchInputManager.OnDragMove", opts.OnDragMove, delta, curPos)
			end
		end)

		local function handleEnd(input: InputObject)
			if activeInput == nil or input ~= activeInput then
				return
			end
			local endPos = Vector2.new(input.Position.X, input.Position.Y)
			local wasDragged = dragging
			resetState()

			if wasDragged then
				if opts.OnDragEnd then
					Core.SafeCall("TouchInputManager.OnDragEnd", opts.OnDragEnd, endPos, true)
				end
			else
				local now = os.clock()
				if (now - lastTapClock) >= debounceSec then
					lastTapClock = now
					if opts.OnTap then
						Core.SafeCall("TouchInputManager.OnTap", opts.OnTap)
					end
				end
				if opts.OnDragEnd then
					Core.SafeCall("TouchInputManager.OnDragEnd", opts.OnDragEnd, endPos, false)
				end
			end
		end

		addConn(UserInputService.InputEnded, handleEnd)
		addConn(UserInputService.TouchEnded, function(input: InputObject)
			handleEnd(input)
		end)

		local handle: TouchHandle = {
			Disconnect = function()
				resetState()
				for _, c in ipairs(conns) do
					Core.Disconnect(c)
				end
				table.clear(conns)
			end,
			Reset = resetState,
			IsActive = function(): boolean
				return activeInput ~= nil
			end,
		}
		table.insert(activeHandles, handle)
		return handle
	end

	function manager.AttachSliderTouch(track: GuiObject, opts: SliderTouchOptions): TouchHandle
		local activeInput: InputObject? = nil
		local conns: { RBXScriptConnection } = {}

		local function resetState()
			activeInput = nil
		end

		local function addConn(sig: RBXScriptSignal, fn: (...any) -> ())
			local c = Core.Connect(sig, fn)
			if c then
				table.insert(conns, c)
			end
		end

		addConn(track.InputBegan, function(input: InputObject)
			if cleanedUp or activeInput ~= nil then
				return
			end
			if not isValidTouch(input) then
				return
			end
			activeInput = input
			local pos = Vector2.new(input.Position.X, input.Position.Y)
			Core.SafeCall("TouchInputManager.SliderBegin", opts.OnValuePosition, pos)
		end)

		addConn(UserInputService.InputChanged, function(input: InputObject)
			if cleanedUp or activeInput == nil or input ~= activeInput then
				return
			end
			local pos = Vector2.new(input.Position.X, input.Position.Y)
			Core.SafeCall("TouchInputManager.SliderMove", opts.OnValuePosition, pos)
		end)

		local function handleEnd(input: InputObject)
			if activeInput == nil or input ~= activeInput then
				return
			end
			resetState()
			if opts.OnDragEnd then
				Core.SafeCall("TouchInputManager.SliderEnd", opts.OnDragEnd)
			end
		end

		addConn(UserInputService.InputEnded, handleEnd)
		addConn(UserInputService.TouchEnded, function(input: InputObject)
			handleEnd(input)
		end)

		local handle: TouchHandle = {
			Disconnect = function()
				resetState()
				for _, c in ipairs(conns) do
					Core.Disconnect(c)
				end
				table.clear(conns)
			end,
			Reset = resetState,
			IsActive = function(): boolean
				return activeInput ~= nil
			end,
		}
		table.insert(activeHandles, handle)
		return handle
	end

	function manager.AttachTapButton(button: GuiButton, debounceSec: number?, onTap: () -> ()): TouchHandle
		local cooldown = math.max(0.05, tonumber(debounceSec) or 0.16)
		local lastTap = 0
		local conn = Core.Connect(button.Activated, function()
			if cleanedUp then
				return
			end
			local now = os.clock()
			if (now - lastTap) < cooldown then
				return
			end
			lastTap = now
			Core.SafeCall("TouchInputManager.ButtonTap", onTap)
		end)

		local handle: TouchHandle = {
			Disconnect = function()
				Core.Disconnect(conn)
				conn = nil
			end,
			Reset = function()
				lastTap = 0
			end,
			IsActive = function(): boolean
				return conn ~= nil and conn.Connected
			end,
		}
		table.insert(activeHandles, handle)
		return handle
	end

	function manager.Cleanup()
		if cleanedUp then
			return
		end
		cleanedUp = true
		local snapshot = table.clone(activeHandles)
		table.clear(activeHandles)
		for _, h in ipairs(snapshot) do
			pcall(h.Disconnect)
		end
	end

	Core.OnCleanup(function()
		manager.Cleanup()
	end)

	return manager
end

return TouchInputManager
