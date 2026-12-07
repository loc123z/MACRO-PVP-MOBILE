--!strict
--[[
	ZEN AUTO COMBO — Mobile Edition
	Module: SharedCore/ConfigStore.luau
	Responsibility:
		Backwards-compatible configuration & profile store supporting:
		- autocombo (Sequence, StepDelay, EquipDelay, LoopEnabled)
		- cooldownhud (ConfigVersion, Enabled, PosX, PosY, Scale)
		- mobile_settings (ShowFloatingCombo, ShowMenuPill, CompactHUD, SafeAreaPadding)
		- profiles (CustomComboBuilder slots)
		Uses standard HttpService JSON encode/decode, in-memory persistence,
		and optional clean storage hooks (e.g. DataStore/Remote bridge) without exploit file I/O.
]]

local HttpService = game:GetService("HttpService")

type StorageBackend = {
	Read: (key: string) -> string?,
	Write: (key: string, jsonPayload: string) -> boolean,
}

type AutoComboConfig = {
	Sequence: string,
	StepDelay: number,
	EquipDelay: number,
	LoopEnabled: boolean,
	AutoEquip: boolean,
}

type CooldownHudConfig = {
	ConfigVersion: number,
	Enabled: boolean,
	PosX: number,
	PosY: number,
	Scale: number,
}

type MobileSettingsConfig = {
	ShowMenuPill: boolean,
	ShowComboPill: boolean,
	SafeAreaPadding: number,
	DragThresholdPx: number,
	TapDebounceSec: number,
}

type ConfigSchema = {
	SchemaVersion: number,
	autocombo: AutoComboConfig,
	cooldownhud: CooldownHudConfig,
	mobile_settings: MobileSettingsConfig,
	profiles: { [string]: any },
}

local ConfigStore = {}

local DEFAULT_CONFIG: ConfigSchema = {
	SchemaVersion = 2,
	autocombo = {
		Sequence = "Melee:Z, Melee:X, Sword:Z, Fruit:C(0.6s)",
		StepDelay = 0.12,
		EquipDelay = 0.08,
		LoopEnabled = false,
		AutoEquip = true,
	},
	cooldownhud = {
		ConfigVersion = 1,
		Enabled = true,
		PosX = 24,
		PosY = 120,
		Scale = 1.0,
	},
	mobile_settings = {
		ShowMenuPill = true,
		ShowComboPill = true,
		SafeAreaPadding = 12,
		DragThresholdPx = 8,
		TapDebounceSec = 0.18,
	},
	profiles = {},
}

local function deepCopy(val: any): any
	if type(val) ~= "table" then
		return val
	end
	local copy = {}
	for k, v in pairs(val) do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function mergeDefaults(target: { [string]: any }, defaults: { [string]: any })
	for k, defVal in pairs(defaults) do
		if target[k] == nil then
			target[k] = deepCopy(defVal)
		elseif type(defVal) == "table" and type(target[k]) == "table" then
			mergeDefaults(target[k], defVal)
		elseif type(target[k]) ~= type(defVal) then
			target[k] = deepCopy(defVal)
		end
	end
end

local currentConfig: ConfigSchema = deepCopy(DEFAULT_CONFIG)
local storageBackend: StorageBackend? = nil
local listeners: { (section: string, data: any) -> () } = {}

function ConfigStore.GetDefaults(): ConfigSchema
	return deepCopy(DEFAULT_CONFIG)
end

function ConfigStore.SetBackend(backend: StorageBackend?)
	storageBackend = backend
end

function ConfigStore.EncodeJson(tbl: any): (boolean, string)
	local ok, encoded = pcall(function(): any
		return HttpService:JSONEncode(tbl)
	end)
	if ok and type(encoded) == "string" then
		return true, encoded
	end
	return false, tostring(encoded)
end

function ConfigStore.DecodeJson(raw: string): (boolean, any)
	if type(raw) ~= "string" or #raw == 0 then
		return false, "Empty JSON input"
	end
	local ok, decoded = pcall(function(): any
		return HttpService:JSONDecode(raw)
	end)
	if ok and type(decoded) == "table" then
		return true, decoded
	end
	return false, tostring(decoded)
end

function ConfigStore.Load(storageKey: string?): ConfigSchema
	local key = storageKey or "zen_mobile_config"
	if storageBackend and type(storageBackend.Read) == "function" then
		local okRead, raw = pcall(storageBackend.Read, key)
		if okRead and type(raw) == "string" and #raw > 0 then
			local okDec, parsed = ConfigStore.DecodeJson(raw)
			if okDec and type(parsed) == "table" then
				mergeDefaults(parsed, DEFAULT_CONFIG :: any)
				currentConfig = parsed :: ConfigSchema
				return currentConfig
			end
		end
	end
	mergeDefaults(currentConfig :: any, DEFAULT_CONFIG :: any)
	return currentConfig
end

function ConfigStore.Save(storageKey: string?): boolean
	local key = storageKey or "zen_mobile_config"
	if not storageBackend or type(storageBackend.Write) ~= "function" then
		return true
	end
	local okEnc, payload = ConfigStore.EncodeJson(currentConfig)
	if not okEnc then
		return false
	end
	local okWrite, res = pcall(storageBackend.Write, key, payload)
	return okWrite and res ~= false
end

function ConfigStore.GetAll(): ConfigSchema
	return currentConfig
end

function ConfigStore.GetSection(sectionName: string): any
	local cfgAny = currentConfig :: any
	if cfgAny[sectionName] == nil then
		local defAny = DEFAULT_CONFIG :: any
		if defAny[sectionName] ~= nil then
			cfgAny[sectionName] = deepCopy(defAny[sectionName])
		else
			cfgAny[sectionName] = {}
		end
	end
	return cfgAny[sectionName]
end

function ConfigStore.UpdateSection(sectionName: string, patch: { [string]: any })
	if type(patch) ~= "table" then
		return
	end
	local sec = ConfigStore.GetSection(sectionName)
	if type(sec) ~= "table" then
		return
	end
	for k, v in pairs(patch) do
		sec[k] = v
	end
	for _, cb in ipairs(listeners) do
		pcall(cb, sectionName, sec)
	end
end

function ConfigStore.OnChanged(callback: (section: string, data: any) -> ()): () -> ()
	table.insert(listeners, callback)
	return function()
		for i = #listeners, 1, -1 do
			if listeners[i] == callback then
				table.remove(listeners, i)
				return
			end
		end
	end
end

function ConfigStore.Reset()
	currentConfig = deepCopy(DEFAULT_CONFIG)
	table.clear(listeners)
end

return ConfigStore
