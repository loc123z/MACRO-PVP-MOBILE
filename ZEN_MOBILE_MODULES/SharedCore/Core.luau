--!strict
--[[
	ZEN AUTO COMBO — Mobile Edition
	Module: SharedCore/Core.luau
	Responsibility:
		Idempotent lifecycle management (Connect, Disconnect, SpawnTask, TrackInstance,
		OnCleanup, Cleanup with cleanedUp/disposed guard), SafeCall, LogError,
		standard PlayerGui helper, safe-area inset helper (GuiService:GetGuiInset()).
		Zero exploit globals, zero global-environment pollution.
]]

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")

type CleanupCallback = () -> ()

type SafeAreaInsets = {
	Top: number,
	Bottom: number,
	Left: number,
	Right: number,
}

type ErrorEntry = {
	Context: string,
	Message: string,
	Timestamp: number,
}

type CoreModule = {
	Version: string,
	Platform: string,
	State: {
		Disposed: boolean,
		CleanedUp: boolean,
		ErrorCount: number,
		Errors: { ErrorEntry },
		Connections: { RBXScriptConnection },
		Tasks: { thread },
		Instances: { Instance },
		CleanupCallbacks: { CleanupCallback },
	},
	Reset: () -> (),
	IsDisposed: () -> boolean,
	LogError: (context: string, err: any) -> (),
	SafeCall: (context: string, fn: (...any) -> ...any, ...any) -> (boolean, ...any),
	Connect: (signal: RBXScriptSignal, callback: (...any) -> ()) -> RBXScriptConnection?,
	Disconnect: (conn: RBXScriptConnection?) -> (),
	SpawnTask: (fn: () -> ()) -> thread?,
	CancelTask: (thr: thread?) -> (),
	TrackInstance: <T>(inst: T) -> T,
	UntrackInstance: (inst: Instance?) -> (),
	OnCleanup: (callback: CleanupCallback) -> (),
	Cleanup: () -> (),
	GetLocalPlayer: () -> Player?,
	GetPlayerGui: (timeoutSeconds: number?) -> PlayerGui?,
	GetSafeAreaInsets: () -> SafeAreaInsets,
	GetViewportSize: () -> Vector2,
	ClampToViewport: (x: number, y: number, width: number, height: number, padding: number?) -> (number, number),
}

local MAX_ERROR_LOG = 50

local Core = {} :: CoreModule
Core.Version = "2.0.0-mobile"
Core.Platform = "Mobile"

Core.State = {
	Disposed = false,
	CleanedUp = false,
	ErrorCount = 0,
	Errors = {},
	Connections = {},
	Tasks = {},
	Instances = {},
	CleanupCallbacks = {},
}

local function removeFromList<T>(list: { T }, item: T)
	for i = #list, 1, -1 do
		if list[i] == item then
			table.remove(list, i)
			return
		end
	end
end

function Core.Reset()
	Core.State.Disposed = false
	Core.State.CleanedUp = false
	Core.State.ErrorCount = 0
	table.clear(Core.State.Errors)
	table.clear(Core.State.Connections)
	table.clear(Core.State.Tasks)
	table.clear(Core.State.Instances)
	table.clear(Core.State.CleanupCallbacks)
end

function Core.IsDisposed(): boolean
	return Core.State.Disposed == true
end

function Core.LogError(context: string, err: any)
	Core.State.ErrorCount += 1
	local msg = tostring(err)
	local entry: ErrorEntry = {
		Context = tostring(context or "Unknown"),
		Message = msg,
		Timestamp = os.clock(),
	}
	table.insert(Core.State.Errors, entry)
	if #Core.State.Errors > MAX_ERROR_LOG then
		table.remove(Core.State.Errors, 1)
	end
	warn(string.format("[ZEN Mobile][%s] %s", entry.Context, entry.Message))
end

function Core.SafeCall(context: string, fn: (...any) -> ...any, ...: any): (boolean, ...any)
	if type(fn) ~= "function" then
		return false, "Invalid callback"
	end
	local results = table.pack(pcall(fn, ...))
	local ok = results[1] == true
	if not ok then
		Core.LogError(context, results[2])
		return false, results[2]
	end
	return true, table.unpack(results, 2, results.n)
end

function Core.Connect(signal: RBXScriptSignal, callback: (...any) -> ()): RBXScriptConnection?
	if Core.State.Disposed then
		return nil
	end
	if not signal or type(callback) ~= "function" then
		return nil
	end
	local conn = signal:Connect(function(...: any)
		if Core.State.Disposed then
			return
		end
		callback(...)
	end)
	table.insert(Core.State.Connections, conn)
	return conn
end

function Core.Disconnect(conn: RBXScriptConnection?)
	if not conn then
		return
	end
	removeFromList(Core.State.Connections, conn)
	if conn.Connected then
		pcall(function()
			conn:Disconnect()
		end)
	end
end

function Core.SpawnTask(fn: () -> ()): thread?
	if Core.State.Disposed or type(fn) ~= "function" then
		return nil
	end
	local thr: thread? = nil
	thr = task.spawn(function()
		local ok, err = pcall(fn :: () -> any)
		if not ok and not Core.State.Disposed then
			Core.LogError("Core.SpawnTask", err)
		end
		if thr then
			removeFromList(Core.State.Tasks, thr)
		end
	end)
	if thr and coroutine.status(thr) ~= "dead" then
		table.insert(Core.State.Tasks, thr)
	end
	return thr
end

function Core.CancelTask(thr: thread?)
	if not thr then
		return
	end
	removeFromList(Core.State.Tasks, thr)
	if thr ~= coroutine.running() and coroutine.status(thr) ~= "dead" then
		pcall(task.cancel, thr)
	end
end

function Core.TrackInstance<T>(inst: T): T
	if inst ~= nil then
		table.insert(Core.State.Instances, inst :: any)
	end
	return inst
end

function Core.UntrackInstance(inst: Instance?)
	if inst ~= nil then
		removeFromList(Core.State.Instances, inst)
	end
end

function Core.OnCleanup(callback: CleanupCallback)
	if type(callback) ~= "function" then
		return
	end
	if Core.State.Disposed then
		Core.SafeCall("Core.OnCleanup(Late)", callback)
		return
	end
	table.insert(Core.State.CleanupCallbacks, callback)
end

function Core.Cleanup()
	-- Idempotent double-cleanup guard (Phase 0.7 RISK-01)
	if Core.State.CleanedUp or Core.State.Disposed then
		return
	end
	Core.State.CleanedUp = true
	Core.State.Disposed = true

	-- 1. Run registered cleanup callbacks in reverse registration order (LIFO)
	--    so adapters/runners release held actions before UI/Core teardown.
	local callbacks = table.clone(Core.State.CleanupCallbacks)
	table.clear(Core.State.CleanupCallbacks)
	for i = #callbacks, 1, -1 do
		Core.SafeCall("Core.CleanupCallback", callbacks[i])
	end

	-- 2. Disconnect all tracked signal connections
	local conns = table.clone(Core.State.Connections)
	table.clear(Core.State.Connections)
	for _, conn in ipairs(conns) do
		if conn and conn.Connected then
			pcall(function()
				conn:Disconnect()
			end)
		end
	end

	-- 3. Cancel all active tracked tasks (excluding running/dead threads)
	local current = coroutine.running()
	local tasksList = table.clone(Core.State.Tasks)
	table.clear(Core.State.Tasks)
	for _, thr in ipairs(tasksList) do
		if thr and thr ~= current and coroutine.status(thr) ~= "dead" then
			pcall(task.cancel, thr)
		end
	end

	-- 4. Destroy all tracked UI/workspace instances
	local instances = table.clone(Core.State.Instances)
	table.clear(Core.State.Instances)
	for i = #instances, 1, -1 do
		local inst = instances[i]
		if inst and inst.Parent ~= nil then
			pcall(function()
				inst:Destroy()
			end)
		end
	end
end

function Core.GetLocalPlayer(): Player?
	return Players.LocalPlayer
end

function Core.GetPlayerGui(timeoutSeconds: number?): PlayerGui?
	local player = Players.LocalPlayer
	if not player then
		return nil
	end
	local existing = player:FindFirstChildOfClass("PlayerGui")
	if existing then
		return existing
	end
	local waited = player:WaitForChild("PlayerGui", timeoutSeconds or 5)
	if waited and waited:IsA("PlayerGui") then
		return waited
	end
	return nil
end

function Core.GetSafeAreaInsets(): SafeAreaInsets
	local topLeft, bottomRight = Vector2.zero, Vector2.zero
	local ok, tl, br = pcall(function(): (any, any)
		return GuiService:GetGuiInset()
	end)
	if ok and typeof(tl) == "Vector2" then
		topLeft = tl
	end
	if ok and typeof(br) == "Vector2" then
		bottomRight = br
	end
	return {
		Top = math.max(0, topLeft.Y),
		Bottom = math.max(0, bottomRight.Y),
		Left = math.max(0, topLeft.X),
		Right = math.max(0, bottomRight.X),
	}
end

function Core.GetViewportSize(): Vector2
	local cam = workspace.CurrentCamera
	if cam then
		local vp = cam.ViewportSize
		if vp.X > 0 and vp.Y > 0 then
			return vp
		end
	end
	return Vector2.new(844, 390)
end

function Core.ClampToViewport(
	x: number,
	y: number,
	width: number,
	height: number,
	padding: number?
): (number, number)
	local vp = Core.GetViewportSize()
	local insets = Core.GetSafeAreaInsets()
	local pad = padding or 8

	local minX = insets.Left + pad
	local minY = insets.Top + pad
	local maxX = math.max(minX, vp.X - insets.Right - width - pad)
	local maxY = math.max(minY, vp.Y - insets.Bottom - height - pad)

	return math.clamp(math.floor(x + 0.5), minX, maxX), math.clamp(math.floor(y + 0.5), minY, maxY)
end

return Core
