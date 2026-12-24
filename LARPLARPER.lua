--!nonstrict
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local GUI_NAME = "GlassUI"

local STYLE = {} -- the style currently picked for each animated item
local Theme = {
	Base = Color3.fromRGB(14, 15, 22),
	Surface = Color3.fromRGB(34, 37, 52),
	SurfaceHover = Color3.fromRGB(50, 54, 76),
	Accent = Color3.fromRGB(150, 165, 255),
	Text = Color3.fromRGB(236, 238, 248),
	SubText = Color3.fromRGB(145, 150, 176),
	White = Color3.new(1, 1, 1),
	Black = Color3.new(0, 0, 0),
	GlassAlpha = 0.04,
	SurfaceAlpha = 0.25,
	Width = 420,
	Height = 510,
	TitleHeight = 56,
	accented = {}, -- UI pieces that follow the accent colour
}

local function font(weight)
	local ok, result = pcall(Font.new, "rbxasset://fonts/families/BuilderSans.json", weight)
	return ok and result or Font.fromEnum(Enum.Font.Gotham)
end

-- Re-running the script unloads the previous copy first.
local previous = playerGui:FindFirstChild(GUI_NAME)
if previous then
	local cleanup = previous:FindFirstChild("Cleanup")
	-- Spawned so a dead or broken old copy cannot stall or stop this one.
	if cleanup then task.spawn(pcall, cleanup.Invoke, cleanup) end
end
-- Then sweep up anything a half-finished run left behind.
pcall(RunService.UnbindFromRenderStep, RunService, "GlassUI_Frame")
for _, container in ipairs({ playerGui, Lighting, workspace.CurrentCamera }) do
	for _, child in ipairs(container:GetChildren()) do
		if child.Name == GUI_NAME or child.Name:match("^GlassUI_") then child:Destroy() end
	end
end

local connections = {}
local function connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(connections, c)
	return c
end

-- One live tween per instance per property, so a new one never fights an old one.
local activeTweens = setmetatable({}, { __mode = "k" })
local function Tween(obj, duration, props, style, direction)
	local slot = activeTweens[obj]
	if not slot then slot = {}; activeTweens[obj] = slot end
	local info = TweenInfo.new(duration, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out)
	for prop, value in pairs(props) do
		if slot[prop] then slot[prop]:Cancel() end
		local tween = TweenService:Create(obj, info, { [prop] = value })
		slot[prop] = tween
		tween:Play()
	end
end

local function new(className, props, parent)
	local obj = Instance.new(className)
	for k, v in pairs(props) do obj[k] = v end
	obj.Parent = parent
	return obj
end

-- Sound engine: every sound is synthesised here and saved as a WAV. No asset IDs. ----
local SFX = { master = 0.7, muted = false }
do
	local RATE = 22050
	-- T = tone, N = filtered noise: (start, length, volume, from, to, shape, wobble rate)
	local function T(...) return { false, ... } end
	local function N(...) return { true, ... } end
	local function arp(out, notes, start, gap, length, volume)
		for i, hz in ipairs(notes) do
			table.insert(out, T(start + (i - 1) * gap, length, volume, hz, hz, "hit"))
			table.insert(out, T(start + (i - 1) * gap, length * 0.6, volume * 0.35, hz * 2.76, hz * 2.76, "hit"))
		end
		return out
	end
	local function loop(...) return { 2, loop = true, ... } end
	local R = {
		-- menu
		hover = { 0.05, T(0, 0.05, 0.25, 1500, 1800, "hit") },
		press = { 0.09, T(0, 0.08, 0.6, 520, 260, "hit"), N(0, 0.03, 0.4, 0.8, 0.8, "hit") },
		on = arp({ 0.25 }, { 660, 990 }, 0, 0.07, 0.17, 0.5),
		off = arp({ 0.25 }, { 660, 440 }, 0, 0.07, 0.17, 0.5),
		cycle = { 0.12, T(0, 0.05, 0.5, 900, 900, "hit"), T(0.05, 0.06, 0.5, 1200, 1200, "hit") },
		tick = { 0.03, T(0, 0.03, 0.35, 2200, 2000, "hit") },
		tab = { 0.22, N(0, 0.22, 0.5, 0.05, 0.4, "swell"), T(0, 0.15, 0.3, 500, 800, "hit") },
		open = { 0.35, N(0, 0.3, 0.5, 0.02, 0.35, "swell"), T(0, 0.3, 0.4, 220, 660, "swell") },
		close = { 0.3, N(0, 0.25, 0.5, 0.35, 0.02, "swell"), T(0, 0.25, 0.4, 660, 220, "swell") },
		fold = { 0.2, T(0, 0.2, 0.5, 700, 250, "swell") },
		unfold = { 0.2, T(0, 0.2, 0.5, 250, 700, "swell") },
		grab = { 0.08, T(0, 0.08, 0.7, 180, 140, "hit") },
		drop = { 0.12, T(0, 0.12, 0.8, 130, 70, "hit"), N(0, 0.05, 0.3, 0.3, 0.3, "hit") },
		type = { 0.04, N(0, 0.035, 0.6, 0.6, 0.6, "hit") },
		key = { 0.07, N(0, 0.04, 0.5, 0.4, 0.4, "hit"), T(0, 0.06, 0.4, 320, 240, "hit") },
		shutter = { 0.22, N(0, 0.04, 0.9, 0.9, 0.9, "hit"), N(0.11, 0.05, 0.9, 0.6, 0.6, "hit") },
		sky = { 0.8, N(0, 0.8, 0.5, 0.01, 0.12, "swell"), T(0, 0.8, 0.2, 196, 392, "swell") },
		-- cosmetics appearing
		Horns = { 0.6, N(0, 0.1, 0.9, 0.2, 0.2, "hit"), N(0.12, 0.1, 0.8, 0.25, 0.25, "hit"), T(0, 0.5, 0.5, 110, 55, "hit") },
		Halo = { 1.3, T(0, 1.3, 0.3, 523, 523, "swell", 6), T(0, 1.3, 0.25, 659, 659, "swell", 5), T(0, 1.3, 0.2, 784, 784, "swell", 4) },
		Ears = { 0.35, T(0, 0.12, 0.6, 300, 900, "hit"), T(0.13, 0.2, 0.5, 400, 1100, "hit", 14) },
		crown = arp({ 0.9 }, { 1047, 1319, 1568, 2093, 2637 }, 0, 0.09, 0.4, 0.3),
		wings = { 0.9, N(0, 0.4, 0.9, 0.03, 0.2, "swell"), N(0.3, 0.5, 0.7, 0.15, 0.02, "swell") },
		orbs = arp({ 0.7 }, { 440, 554, 740 }, 0, 0.12, 0.45, 0.4),
		cape = { 0.6, N(0, 0.6, 0.8, 0.05, 0.3, "swell", 11) },
		buddy = { 0.9, T(0, 0.8, 0.4, 150, 900, "swell", 18), N(0, 0.8, 0.3, 0.02, 0.3, "swell") },
		hands = { 0.8, T(0, 0.7, 0.4, 120, 600, "swell", 30), N(0.1, 0.6, 0.4, 0.1, 0.6, "swell") },
		aura = { 1.2, T(0, 1.1, 0.8, 90, 40, "hit"), N(0, 0.9, 0.5, 0.3, 0.02, "hit"), T(0.05, 1.0, 0.2, 392, 784, "swell") },
		trail = { 0.6, N(0, 0.15, 1, 1, 1, "hit"), N(0.08, 0.5, 0.6, 0.2, 0.03, "hit"), T(0, 0.3, 0.4, 1800, 100, "hit") },
		headless = { 1.0, T(0, 1.0, 0.3, 500, 900, "swell", 7), N(0, 1.0, 0.3, 0.03, 0.1, "swell") },
		korblox = { 0.9, T(0, 0.9, 0.3, 300, 90, "swell", 12), N(0, 0.8, 0.4, 0.5, 0.05, "hit") },
		rim = { 0.7, T(0, 0.7, 0.3, 880, 1320, "swell", 16) },
		scan = { 0.8, T(0, 0.8, 0.35, 1600, 300, "swell", 40) },
		glitch = { 0.5, N(0, 0.5, 0.6, 0.9, 0.9, "flat", 23), T(0, 0.5, 0.3, 90, 2000, "flat", 31) },
		-- movement
		step_Neon = { 0.2, T(0, 0.18, 0.5, 900, 450, "hit"), N(0, 0.05, 0.3, 0.5, 0.5, "hit") },
		step_Water = { 0.3, N(0, 0.25, 0.8, 0.25, 0.04, "hit"), T(0, 0.12, 0.3, 300, 800, "hit") },
		step_Ember = { 0.3, N(0, 0.25, 0.8, 0.12, 0.6, "hit", 37), T(0, 0.15, 0.4, 100, 60, "hit") },
		step_Frost = { 0.35, T(0, 0.3, 0.3, 2400, 2350, "hit"), N(0, 0.12, 0.5, 0.9, 0.9, "hit", 45) },
		bob = { 0.1, N(0, 0.1, 0.5, 0.07, 0.07, "hit"), T(0, 0.08, 0.3, 90, 60, "hit") },
		jump = { 0.25, N(0, 0.25, 0.6, 0.05, 0.3, "swell"), T(0, 0.15, 0.3, 200, 450, "hit") },
		land = { 0.3, T(0, 0.3, 0.8, 100, 45, "hit"), N(0, 0.15, 0.5, 0.15, 0.03, "hit") },
		-- cutscene cues
		whoosh = { 0.6, N(0, 0.6, 1, 0.03, 0.4, "swell") },
		rumble = { 3, N(0, 3, 1.2, 0.01, 0.03, "swell"), T(0, 3, 0.3, 40, 55, "swell") },
		riser = { 2.5, T(0, 2.5, 0.35, 80, 900, "swell", 9), N(0, 2.5, 0.4, 0.02, 0.5, "swell") },
		boom = { 2, T(0, 1.9, 1.4, 110, 28, "hit"), N(0, 1.2, 0.9, 0.5, 0.02, "hit") },
		choir = { 3.5, T(0, 3.5, 0.25, 262, 262, "swell", 5), T(0, 3.5, 0.22, 330, 330, "swell", 4), T(0, 3.5, 0.2, 392, 392, "swell", 6), T(0, 3.5, 0.15, 523, 523, "swell", 3) },
		chime = arp({ 1.4 }, { 784, 988, 1175, 1568 }, 0, 0.11, 1, 0.3),
		roar = { 1.8, T(0, 1.8, 0.5, 120, 60, "swell", 27), N(0, 1.8, 0.7, 0.08, 0.2, "swell", 19) },
		title = { 1.2, T(0, 1.0, 0.9, 80, 50, "hit"), T(0, 1.1, 0.3, 220, 220, "hit"), T(0, 1.1, 0.2, 330, 330, "hit") },
		thunder = { 2.2, N(0, 0.12, 1.2, 1, 1, "hit"), N(0.05, 2.1, 1.6, 0.08, 0.008, "hit", 6) },
		zap = { 0.18, N(0, 0.16, 0.9, 1, 0.5, "hit", 60), T(0, 0.08, 0.4, 2500, 300, "hit") },
		suck = { 1.8, N(0, 1.8, 0.9, 0.01, 0.6, "swell"), T(0, 1.8, 0.35, 600, 50, "swell", 13) },
		-- "The Corner" cutscene
		crn_room = { 3, N(0, 3, 2.2, 0.015, 0.015, "flat", 0.7), T(0, 3, 0.12, 58, 58, "flat", 0.4), T(0, 3, 0.05, 117, 116, "flat") },
		crn_heart = { 0.6, T(0, 0.3, 1.1, 68, 36, "hit"), T(0.21, 0.35, 0.7, 56, 30, "hit") },
		crn_click = { 0.3, N(0, 0.02, 1.4, 0.9, 0.9, "hit"), N(0.07, 0.015, 1, 0.7, 0.7, "hit"), T(0.075, 0.05, 0.5, 1700, 600, "hit"), N(0.19, 0.03, 1.2, 0.5, 0.5, "hit") },
		crn_scrape = { 1.1, N(0, 1.1, 1.3, 0.35, 0.12, "swell", 27), N(0.1, 0.8, 0.6, 0.08, 0.2, "swell", 43) },
		crn_drone = { 2.6, T(0, 2.6, 0.6, 31, 52, "swell", 11), T(0, 2.6, 0.4, 33, 49, "swell"), T(0.4, 2.2, 0.15, 97, 143, "swell", 23), N(0.8, 1.8, 0.5, 0.01, 0.08, "swell", 17) },
		crn_screech = { 1.1, N(0, 0.3, 2, 1, 0.3, "hit"), T(0, 1.0, 0.8, 2300, 70, "flat", 37), T(0, 0.9, 0.6, 1710, 45, "flat", 53), T(0, 0.8, 1.2, 90, 24, "hit") },
		crn_static = { 0.7, N(0, 0.7, 0.8, 0.95, 0.6, "swell", 31) },
		-- loops
		loop_crown = loop(T(0, 2, 0.12, 1568, 1568, "flat", 4), T(0, 2, 0.08, 2093, 2093, "flat", 6)),
		loop_halo = loop(T(0, 2, 0.12, 523, 523, "flat", 0.5), T(0, 2, 0.1, 784, 784, "flat", 1)),
		loop_wings = loop(N(0, 2, 1, 0.05, 0.05, "flat", 1)),
		loop_orbs = loop(T(0, 2, 0.18, 330, 330, "flat", 1.5), T(0, 2, 0.12, 495, 495, "flat", 2)),
		loop_runes = loop(T(0, 2, 0.2, 98, 98, "flat", 2), T(0, 2, 0.1, 147, 147, "flat", 0.5)),
		loop_buddy = loop(T(0, 2, 0.14, 700, 700, "flat", 7), N(0, 2, 0.2, 0.1, 0.1, "flat", 5)),
		loop_cape = loop(N(0, 2, 0.9, 0.12, 0.12, "flat", 3.5)),
		loop_rim = loop(T(0, 2, 0.1, 880, 880, "flat", 1), T(0, 2, 0.08, 882, 882, "flat")),
		loop_trail = loop(N(0, 2, 0.6, 0.7, 0.7, "flat", 17.5), T(0, 2, 0.15, 120, 120, "flat", 8)),
		loop_body = loop(T(0, 2, 0.1, 440, 440, "flat", 0.5), T(0, 2, 0.08, 660, 660, "flat", 1.5)),
		loop_menu = loop(T(0, 2, 0.06, 196, 196, "flat", 0.5), T(0, 2, 0.05, 294, 294, "flat", 1)),
		loop_hands_Flame = loop(N(0, 2, 1, 0.08, 0.08, "flat", 9.5)),
		loop_hands_Electric = loop(N(0, 2, 0.5, 1, 1, "flat", 23.5), T(0, 2, 0.15, 120, 120, "flat", 11)),
		loop_hands_Void = loop(T(0, 2, 0.4, 55, 55, "flat", 3), T(0, 2, 0.2, 58, 58, "flat")),
		loop_hands_Frost = loop(N(0, 2, 0.25, 0.95, 0.95, "flat", 2), T(0, 2, 0.08, 2400, 2400, "flat", 5)),
		loop_hands_Plasma = loop(T(0, 2, 0.25, 220, 220, "flat", 30), T(0, 2, 0.15, 331, 331, "flat", 13)),
		loop_aura_Divine = loop(T(0, 2, 0.14, 262, 262, "flat", 0.5), T(0, 2, 0.12, 330, 330, "flat", 1), T(0, 2, 0.1, 392, 392, "flat", 1.5)),
		loop_aura_Inferno = loop(N(0, 2, 1.4, 0.05, 0.05, "flat", 6.5), N(0, 2, 0.15, 0.8, 0.8, "flat", 13.5)),
		loop_aura_Spirit = loop(T(0, 2, 0.15, 587, 587, "flat", 1), T(0, 2, 0.1, 880, 880, "flat", 0.5), N(0, 2, 0.3, 0.03, 0.03, "flat", 1.5)),
		loop_aura_Void = loop(T(0, 2, 0.4, 41, 41, "flat", 1), N(0, 2, 0.7, 0.015, 0.015, "flat", 0.5)),
		loop_aura_Nightmxre = loop( -- heartbeat, a sour drone and breathy whispers
			T(0, 2, 0.16, 37, 37, "flat", 0.5), T(0, 2, 0.12, 39.5, 39.5, "flat", 1), T(0, 0.35, 0.9, 70, 38, "hit"), T(0.32, 0.35, 0.65, 62, 34, "hit"),
			N(0.7, 0.9, 0.5, 0.45, 0.7, "swell", 9), N(1.25, 0.6, 0.35, 0.8, 0.35, "swell", 13), T(0.9, 1, 0.025, 1244, 1180, "swell", 7)),
		loop_aura_Storm = loop(N(0, 2, 1.2, 0.02, 0.02, "flat", 2.5), N(0, 2, 0.15, 1, 1, "flat", 14.5)),
		loop_Rain = loop(N(0, 2, 0.5, 0.45, 0.45, "flat")),
		loop_Snow = loop(N(0, 2, 0.8, 0.04, 0.04, "flat", 0.5)),
		loop_Dust = loop(N(0, 2, 1.1, 0.09, 0.09, "flat", 1)),
		loop_cycle = loop(T(0, 2, 0.1, 147, 147, "flat", 0.5), T(0, 2, 0.08, 220.5, 220.5, "flat", 1)),
		loop_water = loop(N(0, 2, 0.9, 0.06, 0.06, "flat", 1.5)),
		loop_blur = loop(N(0, 2, 1, 0.1, 0.1, "flat")),
	}
	SFX.recipes = R

	function SFX.render(name)
		local recipe = R[name]
		local fade = recipe.loop and math.floor(RATE * 0.2) or 0
		local count = math.floor(RATE * recipe[1])
		local mix = table.create(count + fade, 0)
		for i = 2, #recipe do
			local noisy, start, length, volume, from, to, shape, rate = table.unpack(recipe[i])
			local first, n = math.floor(start * RATE), math.floor(length * RATE) + fade
			local phase, low = 0, 0
			for s = 0, n - 1 do
				local at = first + s + 1
				if at > count + fade then break end
				local k, t = s / n, s / RATE
				local value
				if noisy then
					low += (math.random() * 2 - 1 - low) * (from + (to - from) * k)
					value = low
				else
					phase += math.pi * 2 * (from + (to - from) * k) / RATE
					value = math.sin(phase)
				end
				local env = 1
				if shape == "hit" then env = math.exp(-5 * k) * math.min(s / 40, 1)
				elseif shape == "swell" then env = math.sin(math.pi * k) end
				if rate then env *= 0.6 + 0.4 * math.sin(math.pi * 2 * rate * t) end
				mix[at] += value * env * volume
			end
		end
		for s = 1, fade do -- blend the tail into the head so loops have no seam
			local k = s / fade
			mix[s] = mix[s] * k + mix[count + s] * (1 - k)
		end
		local chunks, chunk = {}, {}
		for s = 1, count do
			local v = mix[s]
			if not recipe.loop then v *= math.min((count - s) / 100, 1) end
			table.insert(chunk, string.pack("<i2", math.floor(v / (1 + math.abs(v)) * 30000)))
			if #chunk == 4096 or s == count then
				table.insert(chunks, table.concat(chunk))
				table.clear(chunk)
			end
		end
		local data = table.concat(chunks)
		return string.pack("<c4I4c4c4I4I2I2I4I4I2I2c4I4", "RIFF", 36 + #data, "WAVE", "fmt ", 16, 1, 1, RATE, RATE * 2, 2, 16, "data", #data) .. data
	end
end
do -- playback
	local assets, queue, loops, last = {}, {}, {}, {}
	local home, working, warned = nil, false, false
	-- Renders one queued sound at a time in the background, so nothing stalls the game.
	local function request(name)
		if assets[name] ~= nil or not SFX.recipes[name] then return end
		assets[name] = false
		table.insert(queue, name)
		if working then return end
		working = true
		task.spawn(function()
			while #queue > 0 do
				local nextName = table.remove(queue, 1)
				local ok, problem = pcall(function()
					local file = "GlassUI_sfx_" .. nextName .. ".wav"
					writefile(file, SFX.render(nextName))
					assets[nextName] = getcustomasset(file)
				end)
				if not ok and not warned then warned = true; warn("[GlassUI] no sound: " .. tostring(problem)) end
				task.wait()
			end
			working = false
		end)
	end
	function SFX.start(parent)
		home = parent
		for name in pairs(SFX.recipes) do request(name) end
	end
	function SFX.play(name, volume, pitch, parent)
		local id = assets[name]
		if SFX.muted or not (id and home and home.Parent) or os.clock() - (last[name] or 0) < 0.04 then return end
		last[name] = os.clock()
		local sound = new("Sound", { SoundId = id, Volume = SFX.master * (volume or 0.6), PlaybackSpeed = pitch or 1 }, parent or home)
		sound:Play()
		task.delay(SFX.recipes[name][1] / (pitch or 1) + 0.3, function() sound:Destroy() end)
	end
	-- Call every frame: fades a looping sound towards the wanted volume.
	function SFX.loop(key, name, volume, pitch, dt)
		local entry = loops[key]
		local id = assets[name]
		local goal = (SFX.muted or not id) and 0 or volume * SFX.master
		if not entry then
			if goal <= 0 or not (home and home.Parent) then return end
			entry = { sound = new("Sound", { Looped = true, Volume = 0 }, home) }
			loops[key] = entry
		end
		local sound = entry.sound
		if goal > 0 and entry.name ~= name then
			sound:Stop()
			entry.name, sound.SoundId = name, id
		end
		sound.Volume += (goal - sound.Volume) * math.min(dt * 6, 1)
		sound.PlaybackSpeed = pitch or 1
		if goal > 0 and not sound.IsPlaying then sound:Play()
		elseif goal <= 0 and sound.Volume < 0.005 and sound.IsPlaying then sound:Stop() end
	end
end


local function corner(parent, radius)
	return new("UICorner", { CornerRadius = UDim.new(0, math.min(radius, 18)) }, parent)
end

local glassEdges = {}
local function glassStroke(parent, transparency)
	local stroke = new("UIStroke", {
		Color = Theme.White,
		Thickness = 1,
		Transparency = transparency,
		-- Without Border mode, a stroke on a TextButton outlines the text instead.
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
	local gradient = new("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.35, 0.6),
			NumberSequenceKeypoint.new(1, 0.85),
		}),
	}, stroke)
	table.insert(glassEdges, { owner = parent, stroke = stroke, gradient = gradient, base = transparency })
	return stroke
end

local function label(parent, text, size, color, weight, props)
	local l = new("TextLabel", {
		BackgroundTransparency = 1,
		Text = text,
		TextSize = size,
		TextColor3 = color,
		FontFace = font(weight or Enum.FontWeight.Regular),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Size = UDim2.fromScale(1, 1),
	}, parent)
	for k, v in pairs(props or {}) do l[k] = v end
	return l
end

local function pad(parent, x, y)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, x), PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y), PaddingBottom = UDim.new(0, y),
	}, parent)
end

local function list(parent, gap, direction)
	return new("UIListLayout", {
		Padding = UDim.new(0, gap),
		FillDirection = direction or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, parent)
end

local function ripple(button, screenPos)
	-- ClipsDescendants on a Frame ignores UICorner; a CanvasGroup respects rounded corners.
	local clip = new("CanvasGroup", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
		ZIndex = button.ZIndex + 1,
	}, button)
	corner(clip, 12)

	local x, y = 0.5, 0.5
	if screenPos and button.AbsoluteSize.X > 0 then
		x = math.clamp((screenPos.X - button.AbsolutePosition.X) / button.AbsoluteSize.X, 0, 1)
		y = math.clamp((screenPos.Y - button.AbsolutePosition.Y) / button.AbsoluteSize.Y, 0, 1)
	end
	local dot = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(0, 0),
		SizeConstraint = Enum.SizeConstraint.RelativeXX,
		BackgroundColor3 = Theme.White,
		BackgroundTransparency = 0.72,
		BorderSizePixel = 0,
	}, clip)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	Tween(dot, 0.45, { Size = UDim2.fromScale(2.4, 2.4), BackgroundTransparency = 1 })
	task.delay(0.5, function() clip:Destroy() end)
end

-- Gives any GuiButton the hover, press, release and ripple behaviour.
local function animate(button, onActivate, quiet)
	local scale = new("UIScale", {}, button)
	local restPosition = button.Position
	local restColor = button.BackgroundColor3
	local hovering, pressed, lastClick = false, false, 0

	local function settle()
		Tween(scale, 0.18, { Scale = hovering and 1.015 or 1 }, Enum.EasingStyle.Back)
		Tween(button, 0.18, {
			Position = restPosition,
			BackgroundColor3 = hovering and not quiet and Theme.SurfaceHover or restColor,
		})
	end

	connect(button.MouseEnter, function()
		if UserInputService:GetLastInputType() == Enum.UserInputType.Touch then return end
		hovering = true
		SFX.play("hover", 0.2)
		if not pressed then settle() end
	end)
	connect(button.MouseLeave, function()
		hovering = false
		if not pressed then settle() end
	end)
	connect(button.InputBegan, function(input)
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then return end
		if pressed then return end
		pressed = true
		Tween(scale, 0.06, { Scale = 0.96 })
		Tween(button, 0.06, { Position = restPosition + UDim2.fromOffset(0, 2) })
		ripple(button, input.Position)
		SFX.play("press", 0.4)

		-- Listen globally so a release outside the button still resets it.
		local ended
		ended = UserInputService.InputEnded:Connect(function(other)
			local isSame = other == input
				or (t == Enum.UserInputType.MouseButton1 and other.UserInputType == t)
			if not isSame then return end
			ended:Disconnect()
			pressed = false
			if button.Parent then settle() end
		end)
		table.insert(connections, ended)
	end)
	connect(button.Activated, function()
		if os.clock() - lastClick < 0.18 then return end
		lastClick = os.clock()
		if onActivate then onActivate() end
	end)
end

-- One-line explanations for the help bar at the bottom of the menu.
Theme.kinds = {}
Theme.tips = {
	["Override time"] = "Lock the time of day to the slider below. Only you see it.",
	["Bloom"] = "Makes bright things glow. Turn on for stronger crown and aura glow.",
	["Sun rays"] = "Beams of light coming from the sun.",
	["Atmosphere"] = "Adds soft haze to the distance.",
	["Color preset"] = "Ready-made color looks for the whole screen.",
	["Color grading"] = "Changes how the game maps its colors.",
	["Disable global shadows"] = "Removes sun shadows. Can raise your frame rate.",
	["Custom field of view"] = "Lets the slider below control how wide the camera sees.",
	["Menu backdrop blur"] = "Blurs the game behind this menu.",
	["FPS and ping"] = "Shows your frame rate and connection delay.",
	["Crown"] = "Wear a glowing crown. Hidden while you are in first person.",
	["Crown style"] = "Pick which of the five crowns to wear.",
	["Crown glow"] = "How brightly the crown shines. 0 turns the glow off.",
	["Aura"] = "Pick an aura, then press Cutscene to watch its scene.",
	["Cutscene on aura pick"] = "Plays the scene automatically when you choose an aura.",
	["Reduce cutscene flashing"] = "Softer flashes and shaking. Recommended if lights bother you.",
	["Mute cutscene sounds"] = "Silences cutscenes only.",
	["Fake Headless"] = "Hides your head on your screen only.",
	["Fake Korblox leg"] = "Changes your leg on your screen only.",
	["Fog (turns Atmosphere off)"] = "Classic distance fog. Replaces Atmosphere while on.",
	["Shader"] = "All-in-one graphics look. Choose a preset below.",
	["WASD overlay"] = "Shows which keys you are pressing.",
	["Screenshot mode (8 seconds)"] = "Hides the menu so you can take a clean picture.",
	["Unload"] = "Removes the menu and undoes its effects. Press twice.",
}
Theme.fallback = {
	toggle = "Click to turn this on or off.",
	cycle = "Click for the next option, or use the arrows to go either way.",
	slider = "Drag the bar to adjust.",
	action = "Click to use.",
}
function Theme.help(name)
	if Theme.helpLabel then
		Theme.helpLabel.Text = Theme.tips[name] or Theme.fallback[Theme.kinds[name] or "action"]
	end
end

local function CreateGlassButton(parent, text, order, onActivate)
	local holder = new("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 44),
		LayoutOrder = order,
	}, parent)
	local button = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Surface,
		BackgroundTransparency = Theme.SurfaceAlpha,
		AutoButtonColor = false,
		Text = "",
	}, holder)
	corner(button, 12)
	glassStroke(button, 0.7)
	local caption = label(button, text, 16, Theme.Text, Enum.FontWeight.Medium, {
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -90, 1, 0),
	})
	local status = label(button, "", 14, Theme.SubText, Enum.FontWeight.Medium, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 0),
		Size = UDim2.new(0, 72, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	animate(button, onActivate)
	connect(button.MouseEnter, function() Theme.help(text) end)
	connect(button.Activated, function() Theme.help(text) end) -- touch has no hover
	return button, status, caption
end

local function CreateGlassCard(parent, title, body, order)
	local card = new("Frame", {
		BackgroundColor3 = Theme.Surface,
		BackgroundTransparency = Theme.SurfaceAlpha,
		Size = UDim2.new(1, 0, 0, 76),
		LayoutOrder = order,
	}, parent)
	corner(card, 14)
	glassStroke(card, 0.7)
	pad(card, 14, 10)
	list(card, 4)
	label(card, title, 16, Theme.Text, Enum.FontWeight.Bold, { Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 1 })
	label(card, body, 14, Theme.SubText, nil, { Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 2 })
	return card
end

-- Effects ------------------------------------------------------------------
local windowShown = true

local function lowGraphics()
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	-- 0 means Automatic, so only explicit levels 1 to 3 count as low.
	return ok and level >= 1 and level <= 3
end

-- Window -------------------------------------------------------------------
local gui = new("ScreenGui", {
	Name = GUI_NAME,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 50,
}, playerGui)

local root = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(Theme.Width, Theme.Height),
	BackgroundTransparency = 1,
}, gui)
local aspect = new("UIAspectRatioConstraint", { AspectRatio = Theme.Width / Theme.Height }, root)
local rootScale = new("UIScale", {}, root)

-- Stroke rings make a soft shadow without darkening the glass from behind.
local shadows = {}
for i, ring in ipairs({ { 3, 0.82 }, { 7, 0.9 }, { 12, 0.95 } }) do
	local s = new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 3 + i),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
	}, root)
	corner(s, 18)
	new("UIStroke", { Color = Theme.Black, Thickness = ring[1], Transparency = ring[2] }, s)
	shadows[i] = s
end

-- A Frame keeps text sharp. A CanvasGroup would fade as one layer but can render blurry.
local window = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Theme.Base,
	BackgroundTransparency = Theme.GlassAlpha,
	ClipsDescendants = true,
	Active = true,
	ZIndex = 2,
}, root)
corner(window, 18)
glassStroke(window, 0.35)
new("UIGradient", { Rotation = 60, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(165, 165, 195)) }, window)

local titleBar = new("Frame", {
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, Theme.TitleHeight),
	Active = true,
}, window)
do
	local mark = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 18, 0.5, 0), Size = UDim2.fromOffset(4, 22), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0 }, titleBar)
	corner(mark, 2)
	table.insert(Theme.accented, mark)
end
label(titleBar, "Visual Larp", 20, Theme.Text, Enum.FontWeight.Bold, {
	Position = UDim2.fromOffset(32, 0),
	Size = UDim2.new(1, -120, 1, 0),
})

local function titleButton(text, offset, onActivate)
	local b = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -offset, 0.5, 0),
		Size = UDim2.fromOffset(32, 32),
		BackgroundColor3 = Theme.Surface,
		BackgroundTransparency = Theme.SurfaceAlpha,
		AutoButtonColor = false,
		Text = text,
		TextSize = 18,
		TextColor3 = Theme.Text,
		FontFace = font(Enum.FontWeight.Bold),
	}, titleBar)
	corner(b, 12)
	glassStroke(b, 0.45)
	animate(b, onActivate)
	return b
end

local body = new("Frame", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(0, Theme.TitleHeight),
	Size = UDim2.fromOffset(Theme.Width, Theme.Height - Theme.TitleHeight),
}, window)
pad(body, 16, 4)

-- Tabs ---------------------------------------------------------------------
local TAB_NAMES = { "Lighting", "Camera", "World", "Avatar", "Nature", "Polish", "Skins" }
local COUNT = #TAB_NAMES
local tabBar = new("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = Theme.Black, BackgroundTransparency = 0.65 }, body)
corner(tabBar, 14)
pad(tabBar, 4, 4)
local pill = new("Frame", { Size = UDim2.fromScale(1 / COUNT, 1), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.7 }, tabBar)
corner(pill, 12)
table.insert(Theme.accented, pill)
glassStroke(pill, 0.3)
local tabRow = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, tabBar)
list(tabRow, 0, Enum.FillDirection.Horizontal)
local pageArea = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 1, -92) }, body)
do
	local bar = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -6), Size = UDim2.new(1, -10, 0, 34),
		BackgroundColor3 = Theme.Black, BackgroundTransparency = 0.6, BorderSizePixel = 0 }, body)
	corner(bar, 10)
	Theme.helpLabel = label(bar, "Point at or tap anything to see what it does.", 12, Theme.SubText, Enum.FontWeight.Medium,
		{ Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -20, 1, 0), TextWrapped = true })
end

local pages, groups, currentTab = {}, {}, 1
local function selectTab(index)
	if index == currentTab then return end
	SFX.play("tab", 0.4)
	currentTab = index
	if Theme.helpLabel then
		Theme.helpLabel.Text = ({ "Time of day, glow, haze and colors.", "Field of view and camera effects.", "Crosshair, sky and weather.",
			"Auras, cutscenes, crowns, wings and other cosmetics.", "Shaders, water, fog and ambient sound.",
			"Screen overlays, menu style and unload.", "Preview another player's avatar on yourself." })[index]
	end
	Tween(pill, 0.28, { Position = UDim2.fromScale((index - 1) / COUNT, 0) }, Enum.EasingStyle.Quint)
	for i, group in ipairs(groups) do
		if i == index then group.Visible = true end
		Tween(group, 0.22, { GroupTransparency = i == index and 0 or 1 })
		if i ~= index then
			task.delay(0.23, function()
				if currentTab ~= i then group.Visible = false end
			end)
		end
	end
end
for i, name in ipairs(TAB_NAMES) do
	local tab = new("TextButton", {
		Size = UDim2.fromScale(1 / COUNT, 1), BackgroundTransparency = 1, AutoButtonColor = false,
		Text = name, TextSize = 12, TextWrapped = true, TextColor3 = Theme.Text, FontFace = font(Enum.FontWeight.Medium), LayoutOrder = i,
	}, tabRow)
	corner(tab, 12)
	animate(tab, function() selectTab(i) end, true)
	local group = new("CanvasGroup", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = i == 1, GroupTransparency = i == 1 and 0 or 1 }, pageArea)
	groups[i] = group
	local page = new("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Accent, ScrollBarImageTransparency = 0.4,
	}, group)
	pad(page, 8, 6)
	list(page, 8)
	pages[i] = page
end

-- Controls -----------------------------------------------------------------
local orders = {}
local function nextOrder(page)
	orders[page] = (orders[page] or 0) + 1
	return orders[page]
end

local clickProfiles = {
	{ "Glass", "rbxasset://sounds/electronicpingshort.wav", 1.8 },
	{ "Soft Click", "rbxasset://sounds/clickfast.wav", 0.8 },
	{ "Muted" },
}
local clickProfile = 3
local clickSound = new("Sound", { Volume = 0.25 }, gui)
local function click()
	local p = clickProfiles[clickProfile]
	if p[2] then
		clickSound.SoundId, clickSound.PlaybackSpeed = p[2], p[3]
		clickSound:Play()
	end
end

local function action(page, name, fn)
	return CreateGlassButton(page, name, nextOrder(page), function() click(); fn() end)
end

local function toggle(page, name, fn)
	local on, knob, track, status = false, nil, nil, nil
	Theme.kinds[name] = "toggle"
	local function set(value)
		on = value
		if status then status.Text = on and "On" or "Off" end
		Tween(knob, 0.22, { Position = UDim2.new(0, on and 21 or 3, 0.5, 0) }, Enum.EasingStyle.Quint)
		Tween(track, 0.22, { BackgroundColor3 = on and Theme.Accent or Theme.Black, BackgroundTransparency = on and 0.05 or 0.45 })
		SFX.play(on and "on" or "off", 0.4)
		fn(on)
	end
	local button, label_ = action(page, name, function() set(not on) end)
	status = label_
	status.Position, status.Text = UDim2.new(1, -62, 0, 0), "Off"
	track = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(40, 22), BackgroundColor3 = Theme.Black, BackgroundTransparency = 0.45, BorderSizePixel = 0 }, button)
	corner(track, 11)
	knob = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Theme.White, BorderSizePixel = 0 }, track)
	corner(knob, 8)
	table.insert(Theme.accented, { track = track, on = function() return on end })
	return set
end

local function cycle(page, name, options, fn)
	local index, status, button, caption = 1, nil, nil, nil
	Theme.kinds[name] = "cycle"
	local function move(step)
		index = (index - 1 + step) % #options + 1
		status.Text = options[index]
		SFX.play("cycle", 0.4, 0.9 + index * 0.04)
		fn(options[index], index)
	end
	button, status, caption = action(page, name, function() move(1) end)
	caption.Size = UDim2.new(1, -170, 1, 0)
	status.Position, status.Size = UDim2.new(1, -34, 0, 0), UDim2.new(0, 100, 1, 0)
	status.TextXAlignment, status.TextColor3 = Enum.TextXAlignment.Center, Theme.Text
	status.TextTruncate = Enum.TextTruncate.AtEnd
	status.Text = options[1]
	for _, arrow in ipairs({ { "‹", -1, -134 }, { "›", 1, -8 } }) do
		local b = new("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, arrow[3], 0.5, 0), Size = UDim2.fromOffset(26, 30),
			BackgroundColor3 = Theme.Black, BackgroundTransparency = 0.55, AutoButtonColor = false,
			Text = arrow[1], TextSize = 20, TextColor3 = Theme.Text, FontFace = font(Enum.FontWeight.Bold),
		}, button)
		corner(b, 8)
		animate(b, function() click(); Theme.help(name); move(arrow[2]) end, true)
	end
	return button
end

local dragging -- { input, update, page }
local function slider(page, name, min, max, default, fn)
	Theme.kinds[name] = "slider"
	local row = new("Frame", { BackgroundColor3 = Theme.Surface, BackgroundTransparency = Theme.SurfaceAlpha, Size = UDim2.new(1, 0, 0, 52), LayoutOrder = nextOrder(page) }, page)
	corner(row, 12)
	glassStroke(row, 0.75)
	label(row, name, 14, Theme.Text, Enum.FontWeight.Medium, { Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -90, 0, 18) })
	local value = label(row, "", 13, Theme.SubText, nil, { Position = UDim2.new(1, -74, 0, 6), Size = UDim2.fromOffset(60, 18), TextXAlignment = Enum.TextXAlignment.Right })
	local hit = new("TextButton", { Text = "", BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 26), Size = UDim2.new(1, -28, 0, 24) }, row)
	local track = new("Frame", { BackgroundColor3 = Theme.Black, BackgroundTransparency = 0.5, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 6) }, hit)
	corner(track, 3)
	local fill = new("Frame", { BackgroundColor3 = Theme.Accent, BorderSizePixel = 0 }, track)
	corner(fill, 3)
	table.insert(Theme.accented, fill)
	local knob = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Theme.White, BorderSizePixel = 0, ZIndex = 2 }, fill)
	corner(knob, 7)

	connect(row.MouseEnter, function() Theme.help(name) end)
	connect(hit.InputBegan, function() Theme.help(name) end)

	local function set(v)
		v = math.clamp(v, min, max)
		local alpha = (v - min) / (max - min)
		fill.Size = UDim2.fromScale(alpha, 1)
		value.Text = max <= 4 and string.format("%.2f", v) or tostring(math.floor(v + 0.5))
		SFX.play("tick", 0.25, 0.7 + alpha * 0.8)
		fn(v)
	end
	local alphaDefault = (default - min) / (max - min)
	fill.Size = UDim2.fromScale(alphaDefault, 1)
	value.Text = max <= 4 and string.format("%.2f", default) or tostring(default)

	local function update(x)
		set(min + (max - min) * math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1))
	end
	connect(hit.InputBegan, function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			dragging = { input = input, update = update, page = row.Parent }
			row.Parent.ScrollingEnabled = false
			update(input.Position.X)
		end
	end)
	return set
end
connect(UserInputService.InputChanged, function(input)
	if dragging and (input == dragging.input or (input.UserInputType == Enum.UserInputType.MouseMovement and dragging.input.UserInputType == Enum.UserInputType.MouseButton1)) then
		dragging.update(input.Position.X)
	end
end)
connect(UserInputService.InputEnded, function(input)
	if dragging and (input == dragging.input or input.UserInputType == Enum.UserInputType.MouseButton1) then
		dragging.page.ScrollingEnabled = true
		dragging = nil
	end
end)

-- Saved originals ------------------------------------------------------------
local Terrain = workspace.Terrain
local camera = workspace.CurrentCamera
local function snapshot(obj, props)
	local t = {}
	for _, p in ipairs(props) do t[p] = obj[p] end
	return t
end
local function apply(obj, values)
	for k, v in pairs(values) do obj[k] = v end
end
local savedLight = snapshot(Lighting, { "ClockTime", "GlobalShadows", "FogStart", "FogEnd", "FogColor" })
local savedWater = snapshot(Terrain, { "WaterColor", "WaterTransparency", "WaterWaveSize", "WaterWaveSpeed" })
local savedFov = camera.FieldOfView

-- Detaches the game's own objects of one class and returns a function that puts them back.
local function stash(className)
	local held = {}
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA(className) and not child.Name:match("^GlassUI") then
			table.insert(held, child)
			child.Parent = nil
		end
	end
	return function()
		for _, child in ipairs(held) do child.Parent = Lighting end
		table.clear(held)
	end
end

local made = {}
local function effect(className, props)
	local e = Instance.new(className)
	e.Name = "GlassUI_" .. className
	apply(e, props or {})
	table.insert(made, e)
	return e
end

local state = { time = savedLight.ClockTime, cycleSpeed = 0.5, fov = 80, motion = 0.4 }

function Theme.section(page, text)
	label(page, text, 12, Theme.SubText, Enum.FontWeight.Bold, { Size = UDim2.new(1, 0, 0, 18), LayoutOrder = nextOrder(page) })
end

-- Lighting tab ---------------------------------------------------------------
local lightPage = pages[1]
Theme.section(lightPage, "TIME OF DAY")
local setOverride = toggle(lightPage, "Override time", function(on)
	state.override = on
	if not on then Lighting.ClockTime = savedLight.ClockTime end
end)
local setTime = slider(lightPage, "Time of day", 0, 24, math.floor(state.time), function(v) state.time = v end)
for _, preset in ipairs({ { "Sunrise", 6.3 }, { "Noon", 12 }, { "Sunset", 17.7 }, { "Night", 0 } }) do
	action(lightPage, preset[1] .. " preset", function() setOverride(true); setTime(preset[2]) end)
end

local bloom = effect("BloomEffect", { Intensity = 0.6, Size = 24, Threshold = 1.2 })
Theme.section(lightPage, "GLOW")
toggle(lightPage, "Bloom", function(on) bloom.Parent = on and Lighting or nil end)
slider(lightPage, "Bloom intensity", 0, 3, 1, function(v) bloom.Intensity = v end)
local rays = effect("SunRaysEffect", { Intensity = 0.15, Spread = 0.8 })
toggle(lightPage, "Sun rays", function(on) rays.Parent = on and Lighting or nil end)

local atmosphere = effect("Atmosphere", { Density = 0.3, Haze = 1, Color = Color3.fromRGB(199, 210, 225) })
local restoreAtmosphere
local function refreshAtmosphere()
	local want = state.atmosphere or state.fog
	if want and not restoreAtmosphere then
		restoreAtmosphere = stash("Atmosphere")
	elseif not want and restoreAtmosphere then
		restoreAtmosphere()
		restoreAtmosphere = nil
	end
	atmosphere.Parent = (state.atmosphere and not state.fog) and Lighting or nil
end
local setFog
Theme.section(lightPage, "HAZE")
local setAtmosphere = toggle(lightPage, "Atmosphere", function(on)
	state.atmosphere = on
	if on and state.fog then setFog(false) end
	refreshAtmosphere()
end)
slider(lightPage, "Density", 0, 1, 0.3, function(v) atmosphere.Density = v end)
slider(lightPage, "Haze", 0, 10, 1, function(v) atmosphere.Haze = v end)

local grade = effect("ColorCorrectionEffect")
local grades = {
	Clean = { TintColor = Color3.fromRGB(245, 249, 255), Saturation = 0.02, Contrast = 0.05, Brightness = 0.02 },
	Vibrant = { TintColor = Theme.White, Saturation = 0.35, Contrast = 0.12, Brightness = 0.02 },
	Cinema = { TintColor = Color3.fromRGB(255, 232, 210), Saturation = -0.15, Contrast = 0.2, Brightness = -0.03 },
}
Theme.section(lightPage, "COLOR AND SHADOWS")
cycle(lightPage, "Color preset", { "Off", "Clean", "Vibrant", "Cinema" }, function(name)
	grade.Parent = grades[name] and Lighting or nil
	if grades[name] then apply(grade, grades[name]) end
end)

local grading, restoreGrading
cycle(lightPage, "Color grading", { "Game", "Default", "Retro" }, function(name)
	if grading then grading:Destroy(); grading = nil end
	if restoreGrading then restoreGrading(); restoreGrading = nil end
	if name == "Game" then return end
	pcall(function()
		restoreGrading = stash("ColorGradingEffect")
		grading = effect("ColorGradingEffect", { TonemapperPreset = Enum.TonemapperPreset[name], Parent = Lighting })
	end)
end)
toggle(lightPage, "Disable global shadows", function(on)
	Lighting.GlobalShadows = not on and savedLight.GlobalShadows
end)

-- Camera tab -----------------------------------------------------------------
local camPage = pages[2]
Theme.section(camPage, "VIEW")
toggle(camPage, "Custom field of view", function(on)
	state.fovOn = on
	if not on then camera.FieldOfView = savedFov end
end)
slider(camPage, "Field of view", 40, 120, state.fov, function(v) state.fov = v end)
local motionBlur = effect("BlurEffect", { Size = 0 })
Theme.section(camPage, "BLUR AND FOCUS")
toggle(camPage, "Motion blur", function(on) motionBlur.Parent = on and Lighting or nil end)
slider(camPage, "Blur strength", 0, 1, state.motion, function(v) state.motion = v end)
local dof = effect("DepthOfFieldEffect", { FocusDistance = 18, InFocusRadius = 12, FarIntensity = 0.6, NearIntensity = 0.3 })
toggle(camPage, "Depth of field", function(on) dof.Parent = on and Lighting or nil end)

local blur = effect("BlurEffect", { Size = 0, Parent = Lighting })
local function refreshBlur()
	Tween(blur, 0.25, { Size = (state.menuBlur and windowShown and not lowGraphics()) and 12 or 0 })
end
toggle(camPage, "Menu backdrop blur", function(on) state.menuBlur = on; refreshBlur() end)

-- HUD overlays ---------------------------------------------------------------
local hud = new("ScreenGui", { Name = "GlassUI_HUD", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 49, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)

local function box(parent, props)
	local f = new("Frame", { BorderSizePixel = 0, BackgroundColor3 = Theme.Black }, parent)
	apply(f, props)
	return f
end

local cross = box(hud, { BackgroundTransparency = 1, Position = UDim2.fromScale(0.5, 0.5), Visible = false, ZIndex = 3 })
local arms = {}
for i = 1, 4 do arms[i] = box(cross, { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Theme.White }) end
local crossSize, crossGap = 8, 4
local function drawCross()
	local d = crossGap + crossSize / 2
	for i, dir in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
		arms[i].Position = UDim2.fromOffset(dir[1] * d, dir[2] * d)
		arms[i].Size = dir[1] ~= 0 and UDim2.fromOffset(crossSize, 2) or UDim2.fromOffset(2, crossSize)
	end
end
drawCross()

local stats = new("TextLabel", {
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -12), Size = UDim2.fromOffset(150, 32),
	BackgroundColor3 = Theme.Base, BackgroundTransparency = Theme.GlassAlpha, Text = "", TextSize = 14,
	TextColor3 = Theme.Text, FontFace = font(Enum.FontWeight.Medium), Visible = false, ZIndex = 3,
}, hud)
corner(stats, 16)
glassStroke(stats, 0.3)

local keys = box(hud, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -16), Size = UDim2.fromOffset(128, 84), Visible = false, ZIndex = 3 })
local keyFrames = {}
for _, k in ipairs({ { "W", 44, 0 }, { "A", 0, 44 }, { "S", 44, 44 }, { "D", 88, 44 } }) do
	local f = box(keys, { Position = UDim2.fromOffset(k[2], k[3]), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Theme.Base, BackgroundTransparency = 0.4 })
	corner(f, 10)
	glassStroke(f, 0.3)
	label(f, k[1], 16, Theme.Text, Enum.FontWeight.Bold, { TextXAlignment = Enum.TextXAlignment.Center })
	keyFrames[Enum.KeyCode[k[1]]] = f
end
local function paintKey(input, down)
	local f = keyFrames[input.KeyCode]
	if f and down and keys.Visible then SFX.play("key", 0.35) end
	if f then Tween(f, 0.08, { BackgroundColor3 = down and Theme.Accent or Theme.Base, BackgroundTransparency = down and 0.15 or 0.4 }) end
end
connect(UserInputService.InputBegan, function(input, processed)
	if not UserInputService:GetFocusedTextBox() then paintKey(input, true) end
end)
connect(UserInputService.InputEnded, function(input) paintKey(input, false) end)

local topBar = box(hud, { Size = UDim2.fromScale(1, 0), ZIndex = 2 })
local bottomBar = box(hud, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), ZIndex = 2 })

local edges = {}
for _, e in ipairs({
	{ UDim2.fromScale(0, 0), Vector2.new(0, 0), UDim2.fromScale(1, 0.25), 90 },
	{ UDim2.fromScale(0, 1), Vector2.new(0, 1), UDim2.fromScale(1, 0.25), -90 },
	{ UDim2.fromScale(0, 0), Vector2.new(0, 0), UDim2.fromScale(0.2, 1), 0 },
	{ UDim2.fromScale(1, 0), Vector2.new(1, 0), UDim2.fromScale(0.2, 1), 180 },
}) do
	local f = box(hud, { Position = e[1], AnchorPoint = e[2], Size = e[3], BackgroundTransparency = 1 })
	new("UIGradient", { Rotation = e[4], Transparency = NumberSequence.new(0, 1) }, f)
	table.insert(edges, f)
end

-- World tab ------------------------------------------------------------------
local worldPage = pages[3]
Theme.section(worldPage, "CROSSHAIR")
toggle(worldPage, "Crosshair", function(on) cross.Visible = on end)
slider(worldPage, "Crosshair size", 2, 24, crossSize, function(v) crossSize = v; drawCross() end)
slider(worldPage, "Crosshair gap", 0, 20, crossGap, function(v) crossGap = v; drawCross() end)
local crossColors = { White = Theme.White, Cyan = Color3.fromRGB(0, 255, 255), Lime = Color3.fromRGB(120, 255, 80), Pink = Color3.fromRGB(255, 90, 190) }
cycle(worldPage, "Crosshair color", { "White", "Cyan", "Lime", "Pink" }, function(name)
	for _, arm in ipairs(arms) do arm.BackgroundColor3 = crossColors[name] end
end)
Theme.section(worldPage, "INFO")
toggle(worldPage, "FPS and ping", function(on) stats.Visible = on end)

local sky, restoreSky
local skies = {
	["Clear"] = { CelestialBodiesShown = false, StarCount = 0 },
	["Starry"] = { StarCount = 5000, MoonAngularSize = 11 },
	["Big moon"] = { StarCount = 3000, MoonAngularSize = 35 },
}
Theme.section(worldPage, "SKY AND WEATHER")
cycle(worldPage, "Sky", { "Game", "Clear", "Starry", "Big moon" }, function(name)
	SFX.play("sky", 0.4)
	if sky then sky:Destroy(); sky = nil end
	if name == "Game" then
		if restoreSky then restoreSky(); restoreSky = nil end
		return
	end
	restoreSky = restoreSky or stash("Sky")
	sky = effect("Sky", skies[name])
	sky.Parent = Lighting
end)

local weatherPart = new("Part", { Name = "GlassUI_Weather", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(80, 1, 80) }, camera)
local emitter = new("ParticleEmitter", { Enabled = false, EmissionDirection = Enum.NormalId.Bottom, LightInfluence = 0.3 }, weatherPart)
local weathers = {
	Rain = { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 600, Speed = NumberRange.new(70), Lifetime = NumberRange.new(0.8), Size = NumberSequence.new(0.5), Squash = NumberSequence.new(2.5), Orientation = Enum.ParticleOrientation.FacingCameraWorldUp, Color = ColorSequence.new(Color3.fromRGB(170, 200, 255)), SpreadAngle = Vector2.new(2, 2) },
	Snow = { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 160, Speed = NumberRange.new(7), Lifetime = NumberRange.new(5), Size = NumberSequence.new(0.3), Squash = NumberSequence.new(0), Orientation = Enum.ParticleOrientation.FacingCamera, Color = ColorSequence.new(Theme.White), SpreadAngle = Vector2.new(20, 20) },
	Dust = { Texture = "rbxasset://textures/particles/smoke_main.dds", Rate = 40, Speed = NumberRange.new(2), Lifetime = NumberRange.new(8), Size = NumberSequence.new(0.25), Squash = NumberSequence.new(0), Orientation = Enum.ParticleOrientation.FacingCamera, Color = ColorSequence.new(Color3.fromRGB(215, 190, 150)), SpreadAngle = Vector2.new(180, 180) },
}
cycle(worldPage, "Weather", { "Off", "Rain", "Snow", "Dust" }, function(name)
	emitter.Enabled = weathers[name] ~= nil
	state.weather = name
	emitter:Clear()
	if weathers[name] then apply(emitter, weathers[name]) end
end)

-- Crowns -------------------------------------------------------------------
local crowns = { glow = 1 } -- also the namespace for the current model
do
	local RADIUS = 0.64
	local M = Enum.Material
	local V, rgb, C, A, rad = Vector3.new, Color3.fromRGB, CFrame.new, CFrame.Angles, math.rad
	local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
	local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
	local model
	local glows = {} -- one updater per glowing thing in the current crown
	local lamp -- the light the current crown casts

	local function part(size, cf, color, material, transparency, className, reflect)
		return new(className or "Part", {
			Size = size, CFrame = cf, Color = color, Material = material, Transparency = transparency or 0,
			Reflectance = reflect or (material == M.Metal and 0.22 or 0),
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Massless = true,
			TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth,
		}, model)
	end
	-- A frame on the ring: X runs along the band and -Z points outward. 0 degrees is the front.
	local function at(deg, y, r)
		return A(0, rad(deg), 0) * C(0, y, -(r or RADIUS))
	end
	local function oval(size, cf, color, material, transparency, reflect)
		local p = part(size, cf, color, material, transparency, nil, reflect)
		new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p)
		return p
	end
	local function band(y, height, color, material, segments, thick, transparency, r)
		segments = segments or 48
		r = r or RADIUS
		local width = 2 * math.pi * r / segments * 1.08
		for i = 1, segments do
			part(V(width, height, thick or 0.07), at(i * 360 / segments, y, r), color, material, transparency)
		end
	end
	-- A row of tiny beads: the rounded, hand-worked edge of real jewellery.
	local function beads(y, count, size, color, r, material)
		for i = 1, count do
			oval(V(size, size, size), at(i * 360 / count, y, r), color, material or M.Metal, 0, 0.3)
		end
	end
	-- Two wedges back to back make a pointed tip.
	local function point(cf, width, height, color, material, transparency)
		for _, side in ipairs({ -1, 1 }) do
			part(V(0.06, height, width / 2), cf * C(side * width / 4, height / 2, 0) * A(0, rad(-90 * side), 0), color, material, transparency, "WedgePart")
		end
	end

	-- Glow ---------------------------------------------------------------------
	local function sequence(a, b, c)
		return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(0.5, b), NumberSequenceKeypoint.new(1, c) })
	end
	local function emitter(host, rate, props)
		local base = { LightEmission = 1, LightInfluence = 0, LockedToPart = true, Speed = NumberRange.new(0),
			Rotation = NumberRange.new(-180, 180) }
		for k, v in pairs(props) do base[k] = v end
		local e = new("ParticleEmitter", base, host)
		table.insert(glows, function(g) e.Rate = rate * g; e.Enabled = g > 0 and not lowGraphics() end)
	end
	-- A see-through neon shell that reads as bloom even with Bloom switched off.
	local function shell(p, alpha)
		table.insert(glows, function(g) p.Transparency = math.clamp(1 - (1 - alpha) * g, 0.35, 1) end)
		return p
	end
	local function halo(y, height, color, alpha, r)
		local width = 2 * math.pi * r / 32 * 1.02
		for i = 1, 32 do
			shell(part(V(width, height, 0.02), at(i * 11.25, y, r), color, M.Neon, alpha), alpha)
		end
	end
	-- A cut stone: metal bezel, glass body, lit heart, soft corona and a passing glint.
	local function gem(cf, w, h, color, glint)
		oval(V(w * 1.45, h * 1.4, 0.05), cf, rgb(255, 214, 120), M.Metal, 0, 0.3)
		local stone = oval(V(w, h, 0.09), cf * C(0, 0, -0.025), color, M.Glass, 0.15, 0.25)
		oval(V(w * 0.55, h * 0.55, 0.05), cf * C(0, 0, -0.055), color:Lerp(rgb(255, 255, 255), 0.25), M.Neon, 0.1)
		shell(oval(V(w * 1.9, h * 1.8, 0.14), cf * C(0, 0, -0.04), color, M.Neon, 0.82), 0.82)
		if glint then
			emitter(stone, 0.8, { Texture = SPARK, Color = ColorSequence.new(rgb(255, 255, 255), color), Lifetime = NumberRange.new(0.3, 0.6),
				Size = sequence(0, 0.32, 0), Transparency = sequence(0.4, 0, 1), ZOffset = 0.3 })
		end
	end
	-- Light on your hair and shoulders, a soft aura and rising motes.
	local function radiance(color, y)
		local core = part(V(1.3, 0.08, 1.3), C(0, y, 0), color, M.SmoothPlastic, 1)
		local light = new("PointLight", { Color = color, Range = 9, Shadows = false }, core)
		lamp = light
		table.insert(glows, function(g) light.Brightness = 1.8 * g; light.Enabled = g > 0 end)
		emitter(core, 5, { Texture = SMOKE, Color = ColorSequence.new(color), Lifetime = NumberRange.new(1.1, 1.6),
			Size = sequence(1.6, 2.4, 2.8), Transparency = sequence(1, 0.9, 1), ZOffset = -0.6 })
		emitter(core, 7, { Texture = SPARK, Color = ColorSequence.new(rgb(255, 255, 255), color), Lifetime = NumberRange.new(0.8, 1.4),
			Speed = NumberRange.new(0.25, 0.6), LockedToPart = false, Size = sequence(0, 0.14, 0), Transparency = sequence(1, 0.1, 1) })
	end

	local styles = {}
	styles["Royal gold"] = function()
		local gold, deep, bright = rgb(232, 180, 62), rgb(150, 104, 28), rgb(255, 222, 130)
		local pearl, diamond = rgb(246, 240, 226), rgb(232, 242, 255)
		local emerald, ruby, sapphire = rgb(8, 128, 82), rgb(170, 12, 36), rgb(24, 52, 150)
		local navy = rgb(20, 24, 78)

		local function dot(cf, size, color, material, reflect)
			return oval(V(size, size, size), cf, color, material or M.Metal, 0, reflect or 0.3)
		end
		local function pearlAt(cf, size) dot(cf, size, pearl, M.SmoothPlastic, 0.18) end
		-- A square-cut stone: stepped gold mount, deep glass body, bright table facet.
		local function cut(cf, w, h, color, glint)
			part(V(w + 0.04, h + 0.04, 0.03), cf, gold, M.Metal)
			local stone = part(V(w, h, 0.05), cf * C(0, 0, -0.022), color, M.Glass, 0.05, nil, 0.3)
			part(V(w * 0.6, h * 0.55, 0.012), cf * C(0, 0, -0.052), color:Lerp(rgb(255, 255, 255), 0.22), M.SmoothPlastic, 0.2, nil, 0.4)
			for _, x in ipairs({ -1, 1 }) do -- claws
				for _, y in ipairs({ -1, 1 }) do dot(cf * C(x * w / 2, y * h / 2, -0.045), 0.028, bright) end
			end
			shell(part(V(w * 1.25, h * 1.3, 0.02), cf * C(0, 0, -0.03), color, M.Neon, 0.92), 0.92)
			if glint then
				emitter(stone, 0.45, { Texture = SPARK, Color = ColorSequence.new(rgb(255, 255, 255), color), Lifetime = NumberRange.new(0.25, 0.55),
					Size = sequence(0, 0.26, 0), Transparency = sequence(0.4, 0, 1), ZOffset = 0.3 })
			end
		end
		-- A domed cabochon in a beaded collar.
		local function cabochon(cf, w, h, color)
			oval(V(w + 0.05, h + 0.05, 0.035), cf, gold, M.Metal, 0, 0.3)
			oval(V(w, h, 0.075), cf * C(0, 0, -0.02), color, M.Glass, 0.05, 0.3)
			for i = 1, 8 do
				local a = i / 8 * math.pi * 2
				dot(cf * C(math.cos(a) * (w / 2 + 0.015), math.sin(a) * (h / 2 + 0.015), -0.02), 0.022, bright)
			end
		end
		-- A curled gold wire, the building block of the openwork.
		local function scroll(cf, side, reach)
			for i = 0, 4 do
				local a = i / 4 * math.pi * 1.6
				local r = reach * (1 - i / 6)
				dot(cf * C(side * (reach - math.cos(a) * r), math.sin(a) * r, 0), 0.034 - i * 0.002, i % 3 == 0 and bright or gold)
			end
		end

		-- velvet cap, puffed out between the arches
		oval(V(1.18, 0.6, 1.18), C(0, 0.3, 0), navy, M.Fabric)
		for i = 0, 3 do
			oval(V(0.72, 0.66, 0.72), A(0, rad(i * 90 + 45), 0) * C(0, 0.38, -0.21), navy, M.Fabric)
		end

		-- base: a row of pearls, then the jewelled band between two diamond-set rims
		for i = 1, 44 do pearlAt(at(i * 360 / 44, -0.02, RADIUS + 0.04), 0.089) end
		band(0.115, 0.17, gold, M.Metal, 28, 0.06)
		band(0.115, 0.11, rgb(58, 34, 10), M.Metal, 28, 0.012, 0, RADIUS + 0.032)
		for _, y in ipairs({ 0.038, 0.196 }) do
			band(y, 0.028, deep, M.Metal, 28, 0.025, 0, RADIUS + 0.038)
			for i = 1, 32 do dot(at(i * 11.25 + 5.6, y, RADIUS + 0.055), 0.03, diamond, M.Glass, 0.45) end
		end
		local stones = { emerald, ruby, emerald, diamond, emerald, ruby, emerald, diamond }
		for i = 0, 7 do
			local deg = i * 45
			cut(at(deg, 0.117, RADIUS + 0.05), i % 2 == 0 and 0.15 or 0.12, 0.095, stones[i + 1], i % 2 == 0)
			local mid = at(deg + 22.5, 0.117, RADIUS + 0.048)
			cut(mid, 0.065, 0.06, i % 2 == 0 and sapphire or emerald)
			scroll(mid * C(0.035, 0, -0.01), 1, 0.038)
			scroll(mid * C(-0.035, 0, -0.01), -1, 0.038)
		end

		-- openwork tier: paired scrolls, set stones and pearls on short stalks
		for i = 0, 15 do
			local deg = i * 22.5
			local base = at(deg, 0.262, RADIUS + 0.035)
			if i % 4 == 0 then
				cabochon(base * C(0, 0.012, -0.02), 0.13, 0.1, sapphire)
			elseif i % 2 == 0 then
				cut(base, 0.05, 0.085, i % 8 == 2 and ruby or emerald)
			else
				scroll(base, 1, 0.052)
				scroll(base, -1, 0.052)
				part(V(0.022, 0.1, 0.022), at(deg, 0.29, RADIUS + 0.025), gold, M.Metal)
				pearlAt(at(deg, 0.355, RADIUS + 0.025), 0.07)
			end
		end

		-- jewelled clusters standing against the velvet
		for i = 0, 3 do
			local cf = at(i * 90 + 45, 0.42, RADIUS + 0.015)
			part(V(0.035, 0.13, 0.025), cf * C(0, -0.1, 0), gold, M.Metal)
			cut(cf, 0.07, 0.12, emerald, i == 0 or i == 3)
			for k = 0, 7 do
				local a = k / 8 * math.pi * 2
				local p = cf * C(math.cos(a) * 0.092, math.sin(a) * 0.118, 0)
				dot(p, 0.052, gold)
				dot(p * C(0, 0, -0.025), 0.033, k % 2 == 0 and ruby or (k % 4 == 1 and sapphire or diamond), M.Glass)
			end
		end

		-- four broad arches, rising from the band and dipping where they meet
		local function curve(deg, t)
			local a = t * math.pi / 2
			local r = (RADIUS + 0.015) * math.max(math.cos(a), 0) ^ 0.62
			local y = 0.23 + 0.6 * math.sin(a) ^ 0.85 - 0.085 * t ^ 5
			return (A(0, rad(deg), 0) * C(0, y, -r)).Position
		end
		for i = 0, 3 do
			local deg = i * 90
			local across = A(0, rad(deg), 0).RightVector
			local function seat(t, lift)
				local a, b = curve(deg, t), curve(deg, math.min(t + 0.04, 1))
				local back = (a - b).Unit
				local cf = CFrame.fromMatrix(a, across, across:Cross(back))
				return cf * C(0, lift or 0, 0) -- +Y is out of the arch
			end
			for s = 0, 9 do
				local t = (s + 0.5) / 10
				local length = (curve(deg, (s + 1) / 10) - curve(deg, s / 10)).Magnitude * 1.12
				part(V(0.13, 0.032, length), seat(t), gold, M.Metal)
				for _, x in ipairs({ -0.066, 0.066 }) do dot(seat(t) * C(x, 0.012, 0), 0.032, bright) end
				local face = seat(t, 0.02) * A(rad(90), 0, 0) -- faces outward
				if s % 3 == 1 then
					oval(V(0.062, 0.085, 0.05), face, emerald, M.Glass, 0.05, 0.3)
				else
					dot(face, 0.04, diamond, M.Glass, 0.45)
				end
				if s % 3 == 2 and s < 9 then pearlAt(seat((s + 1) / 10, 0.06), 0.068) end
			end
			cut(at(deg, 0.385, RADIUS + 0.045), 0.11, 0.13, i % 2 == 0 and sapphire or ruby, i == 0)
			pearlAt(at(deg, 0.485, RADIUS + 0.03), 0.078)
			for _, side in ipairs({ -1, 1 }) do
				dot(at(deg + side * 9, 0.39, RADIUS + 0.025), 0.085, gold)
				dot(at(deg + side * 9, 0.39, RADIUS + 0.07), 0.035, diamond, M.Glass, 0.45)
			end
		end

		-- the orb and jewelled cross
		oval(V(0.23, 0.22, 0.23), C(0, 0.85, 0), gold, M.Metal, 0, 0.35)
		band(0.85, 0.035, deep, M.Metal, 20, 0.02, 0, 0.116)
		for i = 1, 10 do
			dot(at(i * 36, 0.85, 0.128), 0.032, i % 2 == 0 and emerald or diamond, M.Glass, 0.4)
			dot(at(i * 36 + 18, 0.915, 0.092), 0.026, diamond, M.Glass, 0.45)
		end
		part(V(0.045, 0.3, 0.045), C(0, 1.09, 0), gold, M.Metal)
		part(V(0.24, 0.045, 0.045), C(0, 1.13, 0), gold, M.Metal)
		for _, arm in ipairs({ { 0, 1.25 }, { -0.13, 1.13 }, { 0.13, 1.13 } }) do
			for _, o in ipairs({ { -0.033, 0 }, { 0.033, 0 }, { 0, 0.033 } }) do
				dot(C(arm[1] + o[1], arm[2] + o[2], 0), 0.048, gold)
			end
			pearlAt(C(arm[1], arm[2], -0.035), 0.045)
		end
		cabochon(C(0, 1.13, -0.035), 0.07, 0.07, ruby)

		radiance(rgb(255, 200, 100), 0.35)
	end
	styles["Diamond tiara"] = function()
		local silver, ice = rgb(232, 238, 248), rgb(190, 232, 255)
		band(0.07, 0.07, silver, M.Metal, 56, 0.05)
		beads(0.025, 64, 0.038, silver, RADIUS + 0.02)
		beads(0.118, 64, 0.038, silver, RADIUS + 0.02)
		for i = -4, 4 do
			local deg, h = i * 17, 0.48 - math.abs(i) * 0.077
			point(at(deg, 0.11), 0.11, h, silver, M.Metal)
			for _, side in ipairs({ -1, 1 }) do -- scrolled filigree between the peaks
				for s = 1, 4 do
					oval(V(0.038, 0.038, 0.038), at(deg + side * (2 + s * 1.5), 0.12 + h * 0.5 * (1 - s / 4) ^ 1.6, RADIUS + 0.01), silver, M.Metal, 0, 0.35)
				end
			end
			gem(at(deg, 0.14 + h, RADIUS + 0.01), 0.075, 0.11, ice, i % 2 == 0)
			oval(V(0.06, 0.06, 0.05), at(deg + 8.5, 0.072, RADIUS + 0.045), rgb(255, 255, 255), M.Neon, 0.1)
		end
		gem(at(0, 0.27, RADIUS + 0.05), 0.15, 0.22, rgb(80, 170, 255), true)
		halo(0.07, 0.18, rgb(160, 215, 255), 0.9, RADIUS + 0.07)
		radiance(rgb(165, 215, 255), 0.25)
	end
	styles["Frost shards"] = function()
		local rng = Random.new(7)
		band(0.1, 0.11, rgb(175, 215, 240), M.Ice, 40, 0.1, 0.15)
		beads(0.045, 40, 0.06, rgb(225, 245, 255), RADIUS + 0.03, M.Ice)
		for i = 0, 13 do
			local h, w = rng:NextNumber(0.22, 0.66), rng:NextNumber(0.11, 0.2)
			local base = at(i * 360 / 14 + rng:NextNumber(-7, 7), 0.12) * A(rad(rng:NextNumber(-20, 2)), 0, rad(rng:NextNumber(-14, 14)))
			local color = rgb(200, 236, 255):Lerp(rgb(105, 165, 255), rng:NextNumber())
			part(V(w, h * 0.5, 0.07), base * C(0, h * 0.25, 0), color, M.Glass, 0.3, nil, 0.3)
			point(base * C(0, h * 0.5, 0), w, h * 0.5, color, M.Glass, 0.3)
			shell(part(V(0.03, h * 0.75, 0.025), base * C(0, h * 0.38, 0), rgb(150, 225, 255), M.Neon, 0.25), 0.25) -- lit vein
			point(base * C(rng:NextNumber(-0.09, 0.09), 0, -0.04) * A(0, 0, rad(rng:NextNumber(-35, 35))), w * 0.5, h * 0.35, color, M.Ice, 0.2)
			if i % 3 == 0 then gem(base * C(0, 0, -0.07), 0.07, 0.09, rgb(120, 220, 255), true) end
		end
		halo(0.1, 0.24, rgb(130, 210, 255), 0.86, RADIUS + 0.09)
		radiance(rgb(125, 205, 255), 0.35)
	end
	styles["Iron king"] = function()
		local rng = Random.new(3)
		local iron, dark, ember = rgb(74, 72, 76), rgb(42, 40, 42), rgb(255, 92, 24)
		band(0.14, 0.24, iron, M.CorrodedMetal, 40, 0.09)
		band(0.028, 0.055, dark, M.Metal, 48, 0.12)
		band(0.26, 0.04, dark, M.Metal, 48, 0.12)
		for i = 0, 9 do
			local base = at(i * 36, 0.27) * A(rad(rng:NextNumber(-6, 6)), 0, rad(rng:NextNumber(-6, 6)))
			local h = i % 2 == 0 and rng:NextNumber(0.36, 0.48) or 0.18
			point(base, 0.17, h, iron, M.CorrodedMetal)
			part(V(0.025, h * 0.55, 0.07), base * C(0, h * 0.28, 0), dark, M.Metal) -- forged ridge
			oval(V(0.075, 0.075, 0.075), at(i * 36 + 18, 0.215, RADIUS + 0.055), rgb(140, 134, 122), M.Metal)
			oval(V(0.075, 0.075, 0.075), at(i * 36 + 18, 0.07, RADIUS + 0.065), rgb(140, 134, 122), M.Metal)
			-- embers still burning in the cracks of the band
			local crack = at(i * 36 + 9, 0.14, RADIUS + 0.048) * A(0, 0, rad(rng:NextNumber(-40, 40)))
			shell(part(V(0.016, 0.13, 0.012), crack, ember, M.Neon), 0)
			shell(part(V(0.014, 0.07, 0.012), crack * C(0.025, 0.04, 0) * A(0, 0, rad(55)), ember, M.Neon), 0)
		end
		gem(at(0, 0.15, RADIUS + 0.06), 0.13, 0.16, rgb(215, 20, 25), true)
		halo(0.14, 0.2, ember, 0.93, RADIUS + 0.07)
		radiance(rgb(255, 105, 35), 0.25)
	end
	styles["Laurel wreath"] = function()
		local rng = Random.new(11)
		local gold = rgb(232, 196, 92)
		band(0.08, 0.04, rgb(150, 112, 40), M.Metal, 48, 0.04)
		for _, side in ipairs({ -1, 1 }) do
			for i = 0, 13 do -- open at the front, gilded leaves sweep forward
				local base = at(side * (18 + i * 11.7), 0.09)
				for _, row in ipairs({ -1, 1 }) do
					local color = rgb(196, 160, 60):Lerp(rgb(250, 222, 130), rng:NextNumber())
					local leaf = base * C(0, row * 0.065, -0.035 - rng:NextNumber(0, 0.02)) * A(0, 0, rad(side * row * rng:NextNumber(20, 42)))
					oval(V(0.25, 0.105, 0.03), leaf, color, M.Metal, 0, 0.25)
					oval(V(0.2, 0.014, 0.012), leaf * C(0, 0, -0.018), rgb(130, 95, 30), M.Metal) -- midrib
				end
				if i % 4 == 1 then gem(base * C(0, 0, -0.08), 0.06, 0.06, rgb(215, 40, 60), i % 8 == 1) end
			end
		end
		beads(0.08, 40, 0.042, gold, RADIUS + 0.025)
		halo(0.09, 0.3, rgb(255, 214, 110), 0.92, RADIUS + 0.09)
		radiance(rgb(255, 214, 120), 0.18)
	end

	crowns.names = { "Royal gold", "Diamond tiara", "Frost shards", "Iron king", "Laurel wreath" }
	function crowns.setGlow(value)
		crowns.glow = value
		for _, update in ipairs(glows) do update(value) end
	end
	function crowns.pulse(t)
		if lamp then lamp.Brightness = 1.8 * crowns.glow * (1 + 0.14 * math.sin(t * 2.1) + 0.06 * math.sin(t * 5.3)) end
	end
	function crowns.build(name)
		STYLE.crown = name
		if model then model:Destroy() end
		table.clear(glows)
		model = new("Model", { Name = "Crown" }, nil)
		styles[name]()
		crowns.setGlow(crowns.glow)
		model.WorldPivot = CFrame.identity
		crowns.model = model
		crowns.parts, crowns.offsets, crowns.frames = {}, {}, {}
		for _, d in ipairs(model:GetChildren()) do
			table.insert(crowns.parts, d)
			table.insert(crowns.offsets, d.CFrame)
		end
	end
	crowns.build(crowns.names[1])
end

-- Avatar tab -----------------------------------------------------------------
local avatarPage = pages[4]
local worldFx = new("Folder", { Name = "GlassUI_Fx" }, camera)
local highlight = new("Highlight", { FillTransparency = 1, OutlineColor = Theme.Accent, DepthMode = Enum.HighlightDepthMode.Occluded, Enabled = false }, worldFx)
local trail = new("Trail", { Lifetime = 0.6, Enabled = false, LightEmission = 0.6, Color = ColorSequence.new(Theme.Accent), Transparency = NumberSequence.new(0.2, 1) }, worldFx)
local a0, a1, boundCharacter, savedCameraOffset

local function bind(character)
	local root2 = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (root2 and humanoid) then return end
	if character == boundCharacter then return root2, humanoid end
	boundCharacter, savedCameraOffset = character, humanoid.CameraOffset
	if a0 then a0:Destroy(); a1:Destroy() end
	a0 = new("Attachment", { Position = Vector3.new(0, 0.9, 0) }, root2)
	a1 = new("Attachment", { Position = Vector3.new(0, -0.9, 0) }, root2)
	trail.Attachment0, trail.Attachment1 = a0, a1
	highlight.Adornee = character
	return root2, humanoid
end

-- On/off animations ------------------------------------------------------------
local FX = {}
do
	local states, sizes, dirty = {}, setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
	local function get(key)
		states[key] = states[key] or { p = 0, on = false }
		return states[key]
	end
	function FX.p(key) return get(key).p end
	function FX.on(key) return get(key).on end
	-- Overshoots slightly, so things pop in and wind up before shrinking away.
	function FX.ease(t)
		if t <= 0 then return 0 elseif t >= 1 then return 1 end
		local u = t - 1
		return 1 + 2.70158 * u ^ 3 + 1.70158 * u ^ 2
	end

	local rgb = Color3.fromRGB
	local V = Vector3.new
	local FLAT = CFrame.Angles(math.rad(90), 0, 0)
	local function step(p, delay, span) return math.clamp((p - delay) / span, 0, 1) end
	local function smooth(t) return t * t * (3 - 2 * t) end

	local function spawnFx(className, props, goal, duration, style)
		props.Adornee = workspace.Terrain
		local a = new(className, props, worldFx)
		Tween(a, duration, goal, style or Enum.EasingStyle.Sine)
		task.delay(duration + 0.05, function() a:Destroy() end)
	end
	local function ball(from, to, radius, color, duration)
		spawnFx("SphereHandleAdornment", { CFrame = from, Radius = radius, Color3 = color },
			{ CFrame = to, Radius = 0.01, Transparency = 1 }, duration)
	end
	local function ring(cf, r0, r1, color, duration, goalCf)
		spawnFx("CylinderHandleAdornment", { CFrame = cf, Radius = r0, InnerRadius = math.max(r0 - 0.08, 0), Height = 0.04, Color3 = color, Transparency = 0.1 },
			{ CFrame = goalCf or cf, Radius = r1, InnerRadius = math.max(r1 - 0.02, 0), Transparency = 1 }, duration)
	end
	local function beam(a, b, width, color, duration)
		spawnFx("BoxHandleAdornment", { CFrame = CFrame.lookAt((a + b) / 2, b), Size = V(width, width, (b - a).Magnitude), Color3 = color },
			{ Size = V(0.01, 0.01, (b - a).Magnitude), Transparency = 1 }, duration)
	end
	local function scatter(n) return V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * n end

	-- One flourish per visual. r is the root CFrame, h the top of the head.
	local bursts = {
		Horns = function(on, r, h) -- chips of bone break away from the temples
			for i = 1, 16 do
				local from = h * CFrame.new(i % 2 == 0 and 0.45 or -0.45, -0.15, -0.2)
				ball(from, from * CFrame.new(scatter(1.8) - V(0, 0.8, 0)), 0.07, i % 3 == 0 and rgb(150, 30, 30) or rgb(120, 105, 90), 0.8)
			end
		end,
		Halo = function(on) -- each style brings its own, see the halo section
			if FX.haloBurst then FX.haloBurst(on, ball, ring, spawnFx) end
		end,
		Ears = function(on, r, h) -- two soft puffs
			for i = 1, 14 do
				local from = h * CFrame.new(i % 2 == 0 and 0.4 or -0.4, 0.1, 0)
				ball(from, from * CFrame.new(scatter(1.2)), 0.17, i % 3 == 0 and rgb(255, 180, 200) or rgb(255, 250, 245), 0.5)
			end
		end,
		crown = function(on, r, h) -- golden glitter showers down
			for i = 1, 22 do
				local from = CFrame.new(h.Position + V(0, 1.8, 0) + scatter(1.6))
				ball(from, from * CFrame.new(0, -2.2 - math.random(), 0), 0.055, i % 3 == 0 and rgb(255, 255, 210) or rgb(255, 195, 60), 0.9)
			end
		end,
		wings = function(on, r) -- loose feathers drift from the back
			for i = 1, 18 do
				local from = r * CFrame.new((math.random() - 0.5) * 4, math.random() * 1.8, 0.9)
				spawnFx("BoxHandleAdornment", { CFrame = from * CFrame.Angles(0, 0, math.random() * 6), Size = V(0.1, 0.45, 0.03), Color3 = rgb(245, 245, 255) },
					{ CFrame = from * CFrame.new(scatter(1.5) - V(0, 2.4, 0)) * CFrame.Angles(1, 2, math.random() * 6), Transparency = 1 }, 1.4)
			end
		end,
		orbs = function(on, r) -- chest pulse
			local at = CFrame.new(r.Position) * FLAT
			ring(at, on and 0.2 or 3, on and 3 or 0.2, rgb(210, 180, 255), 0.6)
		end,
		cape = function(on, r) -- a bright seam runs down the back
			for i = 0, 8 do
				task.delay((on and i or 8 - i) * 0.05, function()
					if not worldFx.Parent then return end
					local y = 0.8 - i * 0.32
					beam((r * CFrame.new(-0.9, y, 0.8)).Position, (r * CFrame.new(0.9, y, 0.8)).Position, 0.06, rgb(255, 240, 210), 0.3)
				end)
			end
		end,
		buddy = function(on, r) -- a portal opens where the companion lives
			local at = r * CFrame.new(2.4, 1.6, 0.8)
			for i, color in ipairs({ rgb(160, 90, 255), rgb(90, 220, 255), rgb(255, 255, 255) }) do
				ring(at, 0.15, 1.5 - i * 0.3, color, 0.5 + i * 0.15, at * CFrame.Angles(0, 0, i * 2))
			end
			for i = 1, 12 do
				local rim = at * CFrame.Angles(0, 0, i / 12 * math.pi * 2) * CFrame.new(0, 1.2, 0)
				ball(on and at or rim, on and rim or at, 0.08, rgb(180, 140, 255), 0.6)
			end
		end,
		hands = function(on, r) -- energy rushes into (or out of) both hands
			local character = player.Character
			for _, names in ipairs({ { "RightHand", "Right Arm" }, { "LeftHand", "Left Arm" } }) do
				local hand = character:FindFirstChild(names[1]) or character:FindFirstChild(names[2])
				if not hand then continue end
				for i = 1, 12 do
					local near, far = CFrame.new(hand.Position), CFrame.new(hand.Position + scatter(3.5))
					ball(on and far or near, on and near or far, 0.1, rgb(255, 200, 90), 0.45)
				end
			end
		end,
		aura = function(on, r) -- ground shockwave and a rising column
			local ground = CFrame.new(r.Position - V(0, 2.8, 0)) * FLAT
			for i = 0, 2 do ring(ground, 0.3, 6 - i * 1.5, rgb(255, 240, 200), 0.7 + i * 0.15) end
			for i = 1, 24 do
				local from = CFrame.new(r.Position) * CFrame.Angles(0, i, 0) * CFrame.new(0, -2.8, -1.4)
				ball(from, from * CFrame.new(0, 3 + math.random() * 3, 0), 0.11, rgb(255, 235, 180), 0.8)
			end
		end,
		trail = function(on, r) -- lightning strikes the character
			for b = 1, 3 do
				local previous = r.Position + V((b - 2) * 2, 12, 0)
				for i = 1, 8 do
					local point = previous:Lerp(r.Position, 1 / (9 - i)) + (i < 8 and scatter(1.6) or V(0, 0, 0))
					beam(previous, point, 0.22, i % 2 == 0 and rgb(255, 235, 110) or rgb(255, 255, 255), 0.35)
					previous = point
				end
			end
		end,
		headless = function(on, r, h) -- spirit wisps curl up from the neck
			for i = 1, 22 do
				local turn = h * CFrame.new(0, -0.7, 0) * CFrame.Angles(0, i * 0.8, 0)
				ball(turn * CFrame.new(0, 0, -0.55), turn * CFrame.Angles(0, 2.5, 0) * CFrame.new(0, 0.8 + i * 0.07, -0.1), 0.14, i % 2 == 0 and rgb(170, 255, 220) or rgb(235, 255, 250), 0.9)
			end
		end,
		korblox = function(on, r) -- cold embers fall from the hip
			for i = 1, 22 do
				local from = r * CFrame.new(0.45 + (math.random() - 0.5) * 0.6, -1 - math.random() * 1.6, 0)
				ball(from, from * CFrame.new(scatter(1) - V(0, 1.4, 0)), 0.09, i % 2 == 0 and rgb(70, 220, 220) or rgb(40, 110, 120), 0.9)
			end
		end,
	}
	function FX.burst(key, on)
		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		local head = character and character:FindFirstChild("Head")
		if bursts[key] and rootPart and head then
			bursts[key](on, rootPart.CFrame, head.CFrame * CFrame.new(0, head.Size.Y / 2, 0))
		end
	end

	-- Plays the equip animation again, for when a style is swapped while worn.
	function FX.replay(key)
		local state_ = get(key)
		if not state_.on then return end
		state_.p = 0
		SFX.play(key, 0.5)
		FX.burst(key, true)
	end

	function FX.set(key, on)
		local state_ = get(key)
		if state_.on == on then return end
		state_.on = on
		SFX.play(key, 0.5, on and 1 or 0.7)
		FX.burst(key, on)
	end

	-- How each visual assembles. Returns the part's place relative to the pivot,
	-- its size multiplier and how visible it is. far is 0 (at pivot) to 1.
	local motions = {
		Horns = function(p, loc, far) -- grow from root to tip
			local t = step(p, far * 0.65, 0.35)
			return loc.Rotation + loc.Position * (0.75 + 0.25 * t), FX.ease(t), math.min(t * 3, 1)
		end,
		Halo = function(p, loc, far, i) -- one sequence per style
			return FX.haloIntro(p, loc, i)
		end,
		Ears = function(p, loc) -- spring up and wobble
			local k = p >= 1 and 1 or 1 - math.exp(-5 * p) * math.cos(16 * p)
			return CFrame.Angles(0, 0, math.sin(p * 18) * (1 - p) * 0.35) * (loc.Rotation + loc.Position * V(1, 0.5 + 0.5 * k, 1)), math.clamp(k, 0, 1.25), math.min(p * 4, 1)
		end,
		crown = function(p, loc) -- lowered onto the head, turning
			local t = smooth(p)
			return CFrame.new(0, (1 - t) * 3, 0) * CFrame.Angles(0, (1 - t) ^ 2 * 7, 0) * loc, 1, step(p, 0, 0.4)
		end,
		wings = function(p, loc, far) -- unfold from against the back
			local side = loc.X < 0 and -1 or 1
			local fold = 1 - FX.ease(p)
			return CFrame.Angles(0, -side * fold * 1.3, -side * fold * 1.15) * loc, 0.35 + 0.65 * smooth(p), step(p, far * 0.35, 0.3)
		end,
		cape = function(p, loc) -- unrolls from the shoulders
			local down = math.clamp(-loc.Y / 2.6, 0, 1)
			local t = smooth(step(p, down * 0.7, 0.3))
			local position = V(loc.X, loc.Y * (0.4 + 0.6 * t), loc.Z + math.sin((1 - t) * math.pi) * 0.45)
			return CFrame.new(position) * CFrame.Angles((1 - t) * 2.8, 0, 0) * loc.Rotation, 1, math.min(t * 4, 1)
		end,
		buddy = function(p, loc, far, i, n) -- swirls together out of a vortex
			local t = smooth(step(p, (i - 1) / n * 0.4, 0.6))
			local spin = CFrame.Angles(0, (1 - t) * 8, (1 - t) * 3)
			return spin * (loc.Rotation + loc.Position * (1 + (1 - t) * 4)), t, math.min(t * 3, 1)
		end,
	}
	-- Call before BulkMoveTo.
	-- Signature motion for every style. Each gets the part's place (p) relative to its anchor and
	-- returns a small transform in that space, applied before the part is moved.
	local MOVES
	do
		local C, A, sin, abs, max = CFrame.new, CFrame.Angles, math.sin, math.abs, math.max
		local function sign(x) return x < 0 and -1 or 1 end
		local function spike(t, every, length) local k = (t % every) / length return k < 1 and sin(k * math.pi) or 0 end
		local function noise(a, b) return math.noise(a, b, 0.37) end
		local function cloth(p) return math.clamp(-p.Y / 2.6, 0, 1) end -- 0 at the shoulders, 1 at the hem

		MOVES = {
			wings = {
				Angel = function(p, i, t) return C(0, sin(t * 1.6 - abs(p.X) * 0.45) * 0.07 * abs(p.X), 0) end,
				Raven = function(p, i, t) local s = spike(t, 2.3, 0.45); return C(0, s * sin(t * 45 + i) * 0.09, s * noise(i, t * 9) * 0.3) end,
				Phoenix = function(p, i, t) local x = abs(p.X); return C(0, sin(t * 11 - x * 2 + i * 0.7) * 0.05 * x, sin(t * 8 - p.Y * 2) * 0.12) end,
				Celestial = function(p, i, t) local s = 0.5 + 0.5 * sin(t * 1.3); return C(sign(p.X) * s * abs(p.X) * 0.12, sin(t * 2 + i * 1.7) * 0.14 * s, 0) end,
				Shadow = function(p, i, t) return C(noise(i * 0.13, t * 1.4) * 0.35, noise(t * 1.4, i * 0.21) * 0.45, noise(i * 0.31, t) * 0.3) end,
				Rose = function(p, i, t) local x = abs(p.X); return A(sin(t * 1.8 - x * 0.7) * 0.05 * x, 0, sign(p.X) * sin(t * 0.9) * 0.08) end,
			},
			cape = {
				Emerald = function(p, i, t) return C(0, 0, sin(t * 4 + p.Y * 2.6) * 0.22 * cloth(p)) end,
				Sunset = function(p, i, t) return C(sin(t * 1.5 + p.Y * 1.4) * 0.28 * cloth(p), 0, 0) end,
				Galaxy = function(p, i, t) local a = t * 2.4 + p.X * 2 + p.Y * 2; return C(math.cos(a) * 0.07 * cloth(p), sin(a) * 0.07 * cloth(p), sin(a) * 0.18 * cloth(p)) end,
				Blade = function(p, i, t) local s = spike(t, 1.8, 0.35); return C(0, 0, (s * 0.7 * sin(p.X * 3) + sin(t * 3 + p.Y * 2) * 0.06) * cloth(p)) end,
				Bolt = function(p, i, t) local zig = abs((p.Y * 1.7 + t * 6) % 2 - 1) - 0.5; return C(zig * 0.16 * cloth(p), 0, noise(p.Y * 4, t * 14) * 0.3 * cloth(p)) end,
				Moonlight = function(p, i, t) return C(0, 0, (0.5 + 0.5 * sin(t * 1.2 + p.Y)) * (1 - (p.X / 0.95) ^ 2) * 0.5 * cloth(p)) end,
				Sakura = function(p, i, t) return C(sin(t * 3 + p.Y * 3) * 0.05 * cloth(p), 0, sin(t * 6 + p.X * 4 + p.Y * 3) * 0.14 * cloth(p)) end,
			},
			crown = {
				["Royal gold"] = function(p, i, t) return C(0, sin(t * 2) * 0.07, 0) end,
				["Diamond tiara"] = function(p, i, t) return A(sin(t * 2.2) * 0.09, 0, math.cos(t * 2.2) * 0.09) end,
				["Frost shards"] = function(p, i, t) return C(p.X * sin(t * 1.5) * 0.18, max(sin(t * 2.5 + i * 1.9), 0) * 0.2, p.Z * sin(t * 1.5) * 0.18) end,
				["Iron king"] = function(p, i, t) local k = t % 3; return C(0, k < 2.4 and k * 0.11 or max(0.264 - (k - 2.4) * 2.6, 0), 0) end,
				["Laurel wreath"] = function(p, i, t) return C(p.X * sin(t * 5 + i) * 0.05, sin(t * 4 + i * 0.8) * 0.025, p.Z * sin(t * 5 + i) * 0.05) end,
			},
			Horns = {
				Demon = function(p, i, t) local beat = spike(t, 1.2, 0.18) + spike(t - 0.25, 1.2, 0.18); return C(sign(p.X) * beat * 0.07, beat * 0.05, 0) end,
				Ram = function(p, i, t) return A(sin(t * 1.4) * 0.09, 0, 0) end,
				Dragon = function(p, i, t) local b = sin(t * 1.8); return A(-max(b, 0) * 0.14, 0, 0) * C(0, b * 0.03, 0) end,
				Antlers = function(p, i, t) return A(0, 0, sin(t * 1.1 + sign(p.X)) * 0.06 * max(p.Y, 0)) end,
				Unicorn = function(p, i, t) return A(0, t * 2.5, 0) end,
			},
			Ears = {
				Cat = function(p, i, t) local side = sign(p.X); local s = spike(t + (side > 0 and 1.3 or 0), 3.1, 0.3); return A(0, 0, side * s * sin(t * 40) * 0.09) end,
				Fox = function(p, i, t) return A(0, sign(p.X) * sin(t * 1.5) * 0.14, 0) end,
				Bunny = function(p, i, t) local high = max(p.Y - 0.2, 0); return A(sin(t * 3 + sign(p.X)) * 0.16 * high, 0, 0) * C(0, abs(sin(t * 3)) * 0.03, 0) end,
			},
			buddy = {
				Angel = function(p, i, t) return C(math.cos(t * 1.5) * 0.7, sin(t * 3) * 0.35, sin(t * 1.5) * 0.7) end,
			},
		}
	end

	function FX.shape(key, parts, frames, pivot)
		local move = MOVES[key] and MOVES[key][STYLE[key]]
		local together = key == "crown" and (STYLE.crown == "Royal gold" or STYLE.crown == "Diamond tiara" or STYLE.crown == "Iron king")
		if move and together then
			local shift = pivot * move(Vector3.zero, 1, os.clock()) * pivot:Inverse()
			for i = 1, #parts do frames[i] = shift * frames[i] end
		elseif move then
			local t = os.clock()
			for i = 1, #parts do
				local loc = pivot:ToObjectSpace(frames[i])
				frames[i] = pivot * move(loc.Position, i, t) * loc
			end
		end
		local progress = get(key).p
		if progress >= 1 and not dirty[parts] then return end
		dirty[parts] = progress < 1 or nil
		local locals, reach = {}, 0.01
		for i = 1, #parts do
			locals[i] = pivot:ToObjectSpace(frames[i])
			reach = math.max(reach, locals[i].Position.Magnitude)
		end
		for i, part in ipairs(parts) do
			local loc, scale, visible = locals[i], 1, 1
			if progress < 1 then
				loc, scale, visible = motions[key](progress, loc, loc.Position.Magnitude / reach, i, #parts)
			end
			sizes[part] = sizes[part] or part.Size
			part.Size = sizes[part] * math.max(scale, 0.02)
			part.LocalTransparencyModifier = 1 - visible
			frames[i] = pivot * loc
		end
	end

	-- Fades the body out, swaps what it is wearing, then fades it back in.
	local version, pending, level = 0, nil, 0
	local function paint(value, mode)
		level = value
		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		if not rootPart then return end
		for _, d in ipairs(character:GetDescendants()) do
			if d:IsA("BasePart") then
				local amount
				if mode == "scan" then
					local order = math.clamp((2.5 - (d.Position.Y - rootPart.Position.Y)) / 5, 0, 1)
					amount = math.clamp(value * 2 - order, 0, 1)
				else
					amount = (value > 0 and math.random() < value) and 1 or value * 0.4
				end
				d.LocalTransparencyModifier = amount
				for _, c in ipairs(d:GetChildren()) do
					if c:IsA("Decal") then c.LocalTransparencyModifier = amount end
				end
			end
		end
	end
	local function flourish(mode)
		local rootPart = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not rootPart then return end
		if mode == "scan" then
			local at = CFrame.new(rootPart.Position)
			ring(at * CFrame.new(0, 2.8, 0) * FLAT, 2, 1.8, rgb(130, 230, 255), 0.65, at * CFrame.new(0, -3, 0) * FLAT)
		else
			for i = 1, 22 do
				local from = rootPart.CFrame * CFrame.new(0, math.random() * 5 - 2.6, 0)
				spawnFx("BoxHandleAdornment", { CFrame = from, Size = V(2.4, 0.08, 1.2), Color3 = i % 2 == 0 and rgb(0, 240, 255) or rgb(255, 40, 190), Transparency = 0.25 },
					{ CFrame = from * CFrame.new((math.random() - 0.5) * 4, 0, 0), Size = V(0.1, 0.02, 1.2), Transparency = 1 }, 0.25 + math.random() * 0.4)
			end
		end
	end
	function FX.dissolve(swap, mode)
		version += 1
		local mine = version
		if pending then pending() end
		pending = swap
		SFX.play(mode == "scan" and "scan" or "glitch", 0.5)
		flourish(mode)
		task.spawn(function()
			local function run(goal, duration)
				local start, elapsed = level, 0
				while elapsed < duration and mine == version and worldFx.Parent do
					elapsed += RunService.RenderStepped:Wait()
					paint(start + (goal - start) * math.min(elapsed / duration, 1), mode)
				end
			end
			run(1, 0.4)
			if mine ~= version then return end
			pending = nil
			if not worldFx.Parent then paint(0, mode); return end
			swap()
			run(0, 0.4)
			if not worldFx.Parent then paint(0, mode) end
		end)
	end

	connect(RunService.RenderStepped, function(dt)
		for key, state_ in pairs(states) do
			local duration = (key == "Halo" and state_.on) and 1.8 or 0.7
			state_.p = math.clamp(state_.p + (state_.on and dt or -dt) / duration, 0, 1)
		end
		local glow, path = get("rim").p, get("trail").p
		highlight.Enabled = glow > 0
		highlight.OutlineTransparency = (glow < 1 and math.sin(glow * glow * 60) < 0) and 1 or 1 - glow
		trail.Enabled = path > 0 and not state.trailStyle
		trail.WidthScale = NumberSequence.new(path)
	end)
end

Theme.section(avatarPage, "GLOW AND CROWN")
toggle(avatarPage, "Rim glow", function(on) FX.set("rim", on) end)
toggle(avatarPage, "Crown", function(on) FX.set("crown", on) end)
cycle(avatarPage, "Crown style", crowns.names, function(name) crowns.build(name) end)
state.crownSpin, state.crownLift, state.spin = 0, 0, 0
slider(avatarPage, "Crown spin speed", 0, 4, state.crownSpin, function(v) state.crownSpin = v end)
slider(avatarPage, "Crown height", -0.5, 1, state.crownLift, function(v) state.crownLift = v end)
slider(avatarPage, "Crown glow", 0, 2, crowns.glow, crowns.setGlow)
toggle(avatarPage, "Movement trail", function(on)
	FX.set("trail", on)
end)
cycle(avatarPage, "Trail style", { "Classic", "Flash", "Reverse-Flash", "Zoom", "Kid Flash", "Jesse Quick", "XS", "Savitar", "Godspeed", "Black Flash", "Red Death", "Cobalt Blue" }, function(name)
	state.trailStyle = name ~= "Classic" and name or nil
end)
toggle(avatarPage, "Footstep ripples", function(on)
	state.ripples = on
	local rootPart = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if rootPart then task.defer(function() state.stomp(rootPart, on) end) end
end)
toggle(avatarPage, "Camera bob and sway", function(on)
	state.bob = on
	local humanoid = boundCharacter and boundCharacter:FindFirstChildOfClass("Humanoid")
	if not on and humanoid then humanoid.CameraOffset = savedCameraOffset end
end)

local rippleStyles = { -- core, edge, sparks, spark lift, lifetime
	Neon = { Color3.fromRGB(200, 250, 255), Color3.fromRGB(60, 160, 255), 10, 0.3, 0.7 },
	Water = { Color3.fromRGB(220, 245, 255), Color3.fromRGB(70, 180, 220), 8, 1.1, 0.9 },
	Ember = { Color3.fromRGB(255, 220, 110), Color3.fromRGB(255, 70, 20), 12, 2.4, 0.9 },
	Frost = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 210, 255), 6, 0.2, 1.3 },
}
local rippleStyle, leftFoot = rippleStyles.Neon, false
local FLATTEN = CFrame.Angles(math.rad(90), 0, 0)

local function footstep(rootPart, landing)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { boundCharacter, camera }
	leftFoot = not leftFoot
	local side = landing and 0 or (leftFoot and -0.45 or 0.45)
	local hit = workspace:Raycast(rootPart.Position + rootPart.CFrame.RightVector * side, Vector3.new(0, -8, 0), params)
	if not hit then return end

	local core, edge, count, lift, life = table.unpack(rippleStyle)
	for name, style in pairs(rippleStyles) do
		if style == rippleStyle then SFX.play("step_" .. name, landing and 0.6 or 0.3, (landing and 0.75 or 0.93) + math.random() * 0.14) end
	end
	local scale = landing and 2 or 1
	local origin = CFrame.new(hit.Position + Vector3.new(0, 0.06, 0))
	local function spawnFx(className, props, goal, duration, style)
		local a = new(className, { Adornee = Terrain }, nil)
		apply(a, props)
		a.Parent = worldFx
		Tween(a, duration, goal, style or Enum.EasingStyle.Quint)
		task.delay(duration + 0.05, function() a:Destroy() end)
	end
	local function ring(radius, width, color, alpha, duration, delay)
		task.delay(delay, function()
			if not worldFx.Parent then return end
			spawnFx("CylinderHandleAdornment",
				{ CFrame = origin * FLATTEN, Height = 0.02, Radius = 0.3, InnerRadius = math.max(0.3 - width, 0), Color3 = color, Transparency = alpha },
				{ Radius = radius * scale, InnerRadius = radius * scale - 0.02, Transparency = 1 }, duration)
		end)
	end

	-- footprint flash, soft shockwave, then two crisp rings
	spawnFx("CylinderHandleAdornment", { CFrame = origin * FLATTEN, Height = 0.01, Radius = 0.55 * scale, Color3 = core, Transparency = 0.35 }, { Radius = 0.15, Transparency = 1 }, life * 0.6)
	ring(2.6, 0.3, edge, 0.55, life, 0)
	ring(2.2, 0.14, core, 0, life * 0.85, 0)
	ring(1.5, 0.08, edge, 0.1, life * 0.8, 0.09)

	local turn = math.random() * math.pi
	for i = 1, count do
		local heading = origin * CFrame.Angles(0, turn + i / count * math.pi * 2, 0)
		local reach = (1.4 + math.random() * 0.9) * scale
		spawnFx("BoxHandleAdornment",
			{ CFrame = heading * CFrame.new(0, 0, -0.4), Size = Vector3.new(0.07, 0.03, 0.7 * scale), Color3 = core, Transparency = 0.05 },
			{ CFrame = heading * CFrame.new(0, lift * 0.25, -reach), Size = Vector3.new(0.01, 0.01, 0.05), Transparency = 0.9 }, life * 0.7)
		if lift > 0.25 then
			spawnFx("SphereHandleAdornment",
				{ CFrame = heading * CFrame.new(0, 0.1, -0.5), Radius = 0.09, Color3 = i % 2 == 0 and core or edge },
				{ CFrame = heading * CFrame.new(0, lift * (0.5 + math.random() * 0.5) * scale, -reach * 0.7), Radius = 0.01, Transparency = 1 }, life, Enum.EasingStyle.Quad)
		end
	end
	if rippleStyle == rippleStyles.Frost then -- a snowflake that lingers
		for i = 0, 5 do
			local arm = origin * CFrame.Angles(0, turn + i * math.pi / 3, 0)
			for _, piece in ipairs({ { 0, -0.6, 0, 1.2 }, { 0.14, -0.85, -0.8, 0.4 }, { -0.14, -0.85, 0.8, 0.4 } }) do
				spawnFx("BoxHandleAdornment",
					{ CFrame = arm * CFrame.new(piece[1] * scale, 0, piece[2] * scale) * CFrame.Angles(0, piece[3], 0), Size = Vector3.new(0.05, 0.02, piece[4] * scale), Color3 = core, Transparency = 0.1 },
					{ Transparency = 1 }, life * 1.4, Enum.EasingStyle.Sine)
			end
		end
	end
end
state.stomp = footstep
cycle(avatarPage, "Ripple style", { "Neon", "Water", "Ember", "Frost" }, function(name) rippleStyle = rippleStyles[name] end)

-- Speedster lightning trails -------------------------------------------------
do
	local rgb = Color3.fromRGB
	local styles = { -- main bolt, second bolt, thickness, jitter
		["Flash"] = { rgb(255, 205, 40), rgb(255, 250, 190), 0.11, 0.55 },
		["Reverse-Flash"] = { rgb(235, 20, 20), rgb(255, 110, 70), 0.11, 0.8 },
		["Zoom"] = { rgb(30, 110, 255), rgb(130, 210, 255), 0.14, 0.9 },
		["Kid Flash"] = { rgb(255, 165, 20), rgb(255, 235, 90), 0.09, 0.5 },
		["Jesse Quick"] = { rgb(255, 190, 60), rgb(255, 120, 30), 0.08, 0.45 },
		["XS"] = { rgb(170, 70, 255), rgb(255, 215, 70), 0.1, 0.6 },
		["Savitar"] = { rgb(235, 245, 255), rgb(120, 180, 255), 0.13, 0.75 },
		["Godspeed"] = { rgb(255, 255, 255), rgb(255, 240, 170), 0.12, 0.65 },
		["Black Flash"] = { rgb(10, 8, 10), rgb(170, 0, 15), 0.16, 1 },
		["Red Death"] = { rgb(150, 0, 10), rgb(15, 5, 5), 0.14, 0.9 },
		["Cobalt Blue"] = { rgb(0, 70, 210), rgb(90, 160, 255), 0.11, 0.6 },
	}
	local SEGMENTS, LIFE, SPARKS = 26, 0.55, 3
	-- One bolt per body part. The names cover both R15 and R6 characters.
	local LIMBS = {
		{ names = { "Head" }, width = 0.8 },
		{ names = { "UpperTorso", "Torso" }, width = 1.25 },
		{ names = { "LeftLowerArm", "Left Arm" }, width = 0.65 },
		{ names = { "RightLowerArm", "Right Arm" }, width = 0.65 },
		{ names = { "LeftLowerLeg", "Left Leg" }, width = 0.8 },
		{ names = { "RightLowerLeg", "Right Leg" }, width = 0.8 },
	}

	local folder = new("Folder", { Name = "Bolts" }, worldFx)
	local function bolt()
		return new("BoxHandleAdornment", { Adornee = workspace.Terrain, Visible = false }, folder)
	end
	local cores, glows, sparks, branches = {}, {}, {}, {}
	for i = 1, #LIMBS * SEGMENTS do cores[i], glows[i] = bolt(), bolt() end
	for i = 1, #LIMBS * SPARKS do sparks[i] = bolt() end
	for i = 1, 30 do branches[i] = bolt() end

	local function draw(b, from, to, thickness, color, alpha)
		b.Visible = (to - from).Magnitude > 0.01
		if not b.Visible then return end
		b.CFrame = CFrame.lookAt((from + to) / 2, to)
		b.Size = Vector3.new(thickness, thickness, (to - from).Magnitude)
		b.Color3, b.Transparency = color, alpha
	end

	local function findLimb(character, limb)
		for _, name in ipairs(limb.names) do
			local part = character:FindFirstChild(name)
			if part then return part end
		end
	end

	local history, clock, redraw = {}, 0, 0
	local rng = Random.new()
	local function jitter(amount)
		return Vector3.new(rng:NextNumber(-amount, amount), rng:NextNumber(-amount, amount), rng:NextNumber(-amount, amount))
	end

	connect(RunService.RenderStepped, function(dt)
		clock += dt
		redraw += dt
		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		local style = FX.p("trail") > 0 and state.trailStyle and styles[state.trailStyle]
		if not (rootPart and style) then
			table.clear(history)
			folder.Parent = nil
			return
		end
		folder.Parent = worldFx

		local parts = {}
		for l, limb in ipairs(LIMBS) do parts[l] = findLimb(character, limb) end

		local position, last = rootPart.Position, history[1]
		if last and (position - last.position).Magnitude > 20 then table.clear(history); last = nil end -- teleport
		if not last or (position - last.position).Magnitude > 0.9 then
			local points = {}
			for l, part in pairs(parts) do points[l] = part.Position end
			table.insert(history, 1, { position = position, born = clock, points = points })
		end
		while #history > 0 and (clock - history[#history].born > LIFE or #history > SEGMENTS) do
			table.remove(history)
		end
		if redraw < 0.045 then return end -- redrawn in steps so it crackles
		redraw = 0

		local main, second, thickness, spread = table.unpack(style)
		thickness *= FX.p("trail")
		-- Bright styles get a white-hot core; dark ones keep their own colour.
		local dark = main.R * 0.3 + main.G * 0.6 + main.B * 0.1 < 0.25
		local core = dark and main or main:Lerp(Color3.new(1, 1, 1), 0.55)
		local aura = dark and second or main

		-- Hidden around the head in first person so it never blocks the view.
		local head = parts[1]
		local firstPerson = head and (workspace.CurrentCamera.CFrame.Position - head.Position).Magnitude < 1.5

		local fork = 0
		for l, limb in ipairs(LIMBS) do
			local part = parts[l]
			local shown = part ~= nil and not firstPerson
			local width = thickness * limb.width * 0.75

			local previous = shown and part.Position
			for i = 1, SEGMENTS do
				local index = (l - 1) * SEGMENTS + i
				local node = history[i]
				local target = node and node.points[l]
				if not (shown and target) then
					cores[index].Visible, glows[index].Visible = false, false
					continue
				end
				local age = math.clamp((clock - node.born) / LIFE, 0, 1)
				local point = target + jitter(spread * 0.35)
				local size = width * (1 - age * 0.7)
				draw(cores[index], previous, point, size, core, age ^ 1.5)
				draw(glows[index], previous, point, size * 3, aura, 0.65 + age * 0.35)
				if fork < #branches and i < 14 and rng:NextNumber() < 0.1 then
					fork += 1
					draw(branches[fork], point, point + jitter(spread * 1.6), size * 0.45, second, age)
				end
				previous = point
			end

			-- Short arcs crawling over the body part, even while standing still.
			local previousSpark = shown and part.CFrame:PointToWorldSpace(jitter(0.5) * part.Size)
			local live = shown and rng:NextNumber() < (#history > 1 and 0.9 or 0.45)
			for i = 1, SPARKS do
				local spark = sparks[(l - 1) * SPARKS + i]
				if not live then
					spark.Visible = false
					continue
				end
				local point = part.CFrame:PointToWorldSpace(jitter(0.5) * part.Size + jitter(0.25))
				draw(spark, previousSpark, point, width * 0.4, i == 2 and second or core, 0.1)
				previousSpark = point
			end
		end
		for i = fork + 1, #branches do branches[i].Visible = false end
	end)
end

-- Extra avatar modules -------------------------------------------------------
do
	local function ghost(parent, size, color, material, transparency)
		return new("Part", {
			Size = size, Color = color, Material = material or Enum.Material.Neon, Transparency = transparency or 0,
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		}, parent)
	end
	local function oval(parent, size, color, material, transparency)
		local p = ghost(parent, size, color, material, transparency)
		new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p)
		return p
	end
	local on = {}

	-- Wings: an arm and a hand joint per side, each carrying layered feathers.
	local rgb = Color3.fromRGB
	local wingStyles = { -- root colour, tip colour, vane material, transparency
		Shadow = { rgb(8, 4, 14), rgb(115, 40, 185), Enum.Material.SmoothPlastic, 0.08 },
		Rose = { rgb(255, 238, 240), rgb(225, 80, 125), Enum.Material.SmoothPlastic, 0 },
		Angel = { rgb(255, 253, 248), rgb(196, 208, 232), Enum.Material.SmoothPlastic, 0 },
		Raven = { rgb(14, 14, 18), rgb(42, 52, 92), Enum.Material.Metal, 0 },
		Phoenix = { rgb(150, 20, 10), rgb(255, 205, 60), Enum.Material.Neon, 0.1 },
		Celestial = { rgb(120, 225, 255), rgb(190, 130, 255), Enum.Material.Neon, 0.35 },
	}
	local ELBOW, WRIST = Vector3.new(1.5, 0.85, 0), Vector3.new(1.7, 0.15, 0)
	local wingParts, wingInfo, wingCFrames = {}, {}, {}
	local wingModel = new("Model", { Name = "Wings" }, nil)

	local function addPart(side, joint, offset, size, shade, shaft, phase)
		local p = oval(wingModel, size, wingStyles.Angel[1], Enum.Material.SmoothPlastic)
		table.insert(wingParts, p)
		table.insert(wingInfo, { side = side, joint = joint, offset = offset, shade = shade, shaft = shaft, phase = phase })
	end
	-- angle 0 hangs straight down; 90 points straight out.
	local function row(side, joint, to, count, len0, len1, ang0, ang1, width, z, shaft)
		for i = 0, count - 1 do
			local t = i / (count - 1)
			local length = len0 + (len1 - len0) * t
			local angle = math.rad(ang0 + (ang1 - ang0) * t)
			local anchor = to * (t * 0.96)
			local cf = CFrame.new(side * anchor.X, anchor.Y + math.sin(t * math.pi) * 0.12, z + i * 0.002)
				* CFrame.Angles(0, 0, side * angle) * CFrame.new(0, -length * 0.45, 0)
			local shade = joint == 2 and 0.45 + t * 0.55 or t * 0.45
			addPart(side, joint, cf, Vector3.new(width, length, 0.035), shade, false, i * 0.45 + joint)
			if shaft then
				addPart(side, joint, cf * CFrame.new(0, length * 0.08, 0.025), Vector3.new(0.035, length * 0.82, 0.02), shade, true, i * 0.45 + joint)
			end
		end
	end
	for _, side in ipairs({ -1, 1 }) do
		row(side, 1, ELBOW, 13, 1.25, 1.75, -4, 24, 0.3, 0, true) -- secondaries
		row(side, 2, WRIST, 12, 1.8, 1.65, 26, 102, 0.27, 0.01, true) -- primaries
		row(side, 1, ELBOW, 12, 0.75, 0.95, -2, 24, 0.27, 0.07) -- middle coverts
		row(side, 2, WRIST, 11, 0.95, 0.6, 30, 88, 0.23, 0.08)
		row(side, 1, ELBOW, 14, 0.4, 0.45, 8, 34, 0.2, 0.13) -- small coverts
		row(side, 2, WRIST, 13, 0.42, 0.25, 40, 86, 0.17, 0.14)
		for joint, to in ipairs({ ELBOW, WRIST }) do -- leading edge
			local mid = to / 2
			addPart(side, joint, CFrame.new(side * mid.X, mid.Y, 0.14) * CFrame.Angles(0, 0, side * math.atan2(to.Y, to.X)),
				Vector3.new(to.Magnitude * 1.12, joint == 1 and 0.26 or 0.17, 0.15), joint == 1 and 0.1 or 0.45, false, 0)
		end
	end
	local function paintWings(name)
		STYLE.wings = name
		local style = wingStyles[name]
		for i, p in ipairs(wingParts) do
			local info = wingInfo[i]
			local color = style[1]:Lerp(style[2], info.shade)
			p.Color = info.shaft and color:Lerp(Color3.new(1, 1, 1), 0.25) or color
			p.Material, p.Transparency = style[3], style[4]
		end
	end
	paintWings("Angel")

	local flapPhase, flapPower = 0, 0.2
	local function moveWings(dt, base, rootPart, humanoid)
		wingModel.Parent = FX.p("wings") > 0 and worldFx or nil
		if not wingModel.Parent then return end
		local airborne = humanoid.FloorMaterial == Enum.Material.Air
		local moving = rootPart.AssemblyLinearVelocity.Magnitude > 2
		local power = airborne and 0.55 or moving and 0.3 or 0.12
		flapPower += (power - flapPower) * math.min(dt * 4, 1)
		flapPhase += dt * (2 + flapPower * 11)

		local joints = {}
		for _, side in ipairs({ -1, 1 }) do
			local beat, late = math.sin(flapPhase), math.sin(flapPhase - 0.9)
			local shoulder = base * CFrame.new(side * 0.2, 0.45, 0.6)
				* CFrame.Angles(0, -side * (0.4 + beat * flapPower), side * beat * flapPower * 0.5)
			-- The hand trails the arm, which gives the whip of a real wingbeat.
			local hand = shoulder * CFrame.new(side * ELBOW.X, ELBOW.Y, 0)
				* CFrame.Angles(0, -side * (0.1 + late * flapPower * 0.9), side * (late * flapPower * 0.8 - 0.08))
			joints[side] = { shoulder, hand }
		end
		for i, info in ipairs(wingInfo) do
			local flutter = info.side * math.sin(flapPhase * 1.6 - info.phase) * 0.025
			wingCFrames[i] = joints[info.side][info.joint] * info.offset * CFrame.Angles(0, 0, flutter)
		end
		FX.shape("wings", wingParts, wingCFrames, base * CFrame.new(0, 0.45, 0.6))
		workspace:BulkMoveTo(wingParts, wingCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	local orbs = {}
	for i = 1, 4 do orbs[i] = oval(nil, Vector3.one * 0.3, Color3.fromHSV(i / 4, 0.45, 1)) end

	-- Rune circle: flat line art in counter-rotating layers, adorned to Terrain (world space).
	local runeColors = { Azure = Color3.fromRGB(90, 190, 255), Gold = Color3.fromRGB(255, 195, 80), Violet = Color3.fromRGB(180, 120, 255), Crimson = Color3.fromRGB(255, 70, 90) }
	local runes, pulse = {}, nil
	local SPINS = { 0.18, -0.3, 0.45, -0.7 }
	local FLAT = CFrame.Angles(math.rad(90), 0, 0)

	local function add(className, layer, cf, info)
		info.layer, info.cf = layer, cf
		info.obj = new(className, { Adornee = workspace.Terrain, Visible = false }, worldFx)
		table.insert(runes, info)
		return info
	end
	local function circle(layer, center, radius, width, alpha, angle, turn)
		local info = add("CylinderHandleAdornment", layer, CFrame.new(center) * CFrame.Angles(0, turn or 0, 0) * FLAT, { radius = radius, width = width, alpha = alpha })
		info.obj.Height = 0.015
		info.obj.Angle = angle or 360
		return info
	end
	local function line(layer, a, b, width, alpha)
		add("BoxHandleAdornment", layer, CFrame.lookAt((a + b) / 2, b), { length = (b - a).Magnitude, width = width, alpha = alpha })
	end
	local function polar(deg, r)
		local a = math.rad(deg)
		return Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
	end

	-- 1: crisp double rim with a soft halo and tick marks
	circle(1, Vector3.zero, 3.25, 0.3, 0.88)
	circle(1, Vector3.zero, 3.1, 0.06, 0.05)
	circle(1, Vector3.zero, 2.94, 0.02, 0.25)
	for i = 0, 47 do
		local long = i % 4 == 0
		line(1, polar(i * 7.5, long and 2.72 or 2.82), polar(i * 7.5, 2.9), long and 0.045 or 0.02, long and 0.05 or 0.35)
	end
	-- 2: band of glyphs, each a short path across a 3x3 grid
	circle(2, Vector3.zero, 2.62, 0.025, 0.15)
	circle(2, Vector3.zero, 2.14, 0.025, 0.15)
	local rng = Random.new(21)
	for g = 0, 15 do
		local deg = g * 22.5
		local out, across = polar(deg, 1), polar(deg + 90, 1)
		local function node(col, row)
			return out * (2.38 + row * 0.14) + across * (col * 0.1)
		end
		local previous = node(rng:NextInteger(-1, 1), -1)
		for _, nextRow in ipairs({ 0, 1, rng:NextInteger(-1, 0) }) do
			local point = node(rng:NextInteger(-1, 1), nextRow)
			if (point - previous).Magnitude > 0.05 then line(2, previous, point, 0.035, 0.05) end
			previous = point
		end
	end
	-- 3: six-point star with a node on every tip
	for i = 0, 5 do
		line(3, polar(i * 60, 2.05), polar(i * 60 + 120, 2.05), 0.035, 0.1)
		circle(3, polar(i * 60, 2.05), 0.2, 0.035, 0.05)
		circle(3, polar(i * 60, 2.05), 0.07, 0.07, 0.1)
	end
	-- 4: inner seal
	circle(4, Vector3.zero, 1.18, 0.03, 0.15)
	circle(4, Vector3.zero, 0.72, 0.02, 0.3)
	for i = 0, 2 do
		circle(4, Vector3.zero, 1.02, 0.09, 0.15, 70, math.rad(i * 120))
		line(4, polar(i * 120, 0.72), polar(i * 120 + 120, 0.72), 0.025, 0.2)
	end
	pulse = circle(1, Vector3.zero, 3.1, 0.05, 0.4)

	local function paintRunes(name)
		for _, info in ipairs(runes) do
			info.obj.Color3 = runeColors[name]:Lerp(Color3.new(1, 1, 1), info.width < 0.05 and 0.45 or 0)
		end
	end
	paintRunes("Azure")

	local fade, runeClock, ground = 0, 0, nil
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local function moveRunes(dt, rootPart)
		runeClock += dt
		fade = math.clamp(fade + (on.rings and dt or -dt) * 0.9, 0, 1)
		rayParams.FilterDescendantsInstances = { player.Character, workspace.CurrentCamera }
		local hit = fade > 0 and workspace:Raycast(rootPart.Position, Vector3.new(0, -30, 0), rayParams)
		if hit then ground = Vector3.new(rootPart.Position.X, hit.Position.Y + 0.06, rootPart.Position.Z) end

		local ease = 1 - (1 - fade) ^ 3
		local wave = (runeClock * 0.55) % 1
		for _, info in ipairs(runes) do
			local obj = info.obj
			obj.Visible = hit ~= nil and hit ~= false
			if not obj.Visible then continue end
			local drawn = math.clamp(fade * 1.9 - (4 - info.layer) * 0.3, 0, 1)
			local k, alpha = 0.3 + 0.7 * drawn, info.alpha
			if info == pulse then
				k *= 0.25 + wave * 0.9
				alpha = 0.35 + wave * 0.65
			end
			local spin = CFrame.Angles(0, runeClock * SPINS[info.layer] + (1 - ease) * 2, 0)
			obj.CFrame = CFrame.new(ground) * spin * (info.cf.Rotation + info.cf.Position * k)
			obj.Transparency = 1 - (1 - alpha) * drawn * (0.9 + 0.1 * math.sin(runeClock * 2 + info.layer))
			if info.radius then
				obj.Radius = info.radius * k
				obj.InnerRadius = math.max(info.radius - info.width, 0) * k
			else
				obj.Size = Vector3.new(info.width * k, 0.015, info.length * k)
			end
		end
	end

	-- Mini companions: chibi figures built from parts, with swinging limbs.
	local M = Enum.Material
	local SKIN = rgb(255, 214, 180)
	local buddyParts, buddyInfo, buddyCFrames = {}, {}, {}
	local buddyModel = new("Model", { Name = "Companion" }, nil)
	local buddyLight = new("PointLight", { Range = 8, Brightness = 0.8 }, nil)
	local joints = { body = Vector3.zero, armL = Vector3.new(-0.34, 0.05, 0), armR = Vector3.new(0.34, 0.05, 0), wingL = Vector3.new(-0.15, 0.05, 0.22), wingR = Vector3.new(0.15, 0.05, 0.22) }

	local function add(group, x, y, z, sx, sy, sz, color, material, round, tilt, transparency)
		local make = round and oval or ghost
		local p = make(buddyModel, Vector3.new(sx, sy, sz), color, material or M.SmoothPlastic, transparency)
		table.insert(buddyParts, p)
		table.insert(buddyInfo, { group = group, offset = CFrame.new(Vector3.new(x, y, z) - joints[group]) * CFrame.Angles(0, 0, math.rad(tilt or 0)) })
		return p
	end
	local function figure(suit, trim, head, eyes, eyeMaterial)
		add("body", 0, -0.15, 0, 0.5, 0.52, 0.34, suit, nil, true)
		add("body", 0, -0.2, 0, 0.47, 0.08, 0.33, trim)
		add("body", 0, 0.36, 0, 0.66, 0.6, 0.6, head, nil, true)
		for _, s in ipairs({ -1, 1 }) do
			local arm = s < 0 and "armL" or "armR"
			add("body", s * 0.14, 0.36, -0.29, 0.09, 0.13, 0.05, eyes, eyeMaterial, true)
			add(arm, s * 0.34, -0.12, 0, 0.15, 0.36, 0.16, suit, nil, true)
			add(arm, s * 0.34, -0.3, 0, 0.13, 0.13, 0.13, head, nil, true)
			add("body", s * 0.13, -0.46, 0, 0.17, 0.26, 0.19, suit, nil, true)
			add("body", s * 0.13, -0.57, -0.04, 0.19, 0.11, 0.26, trim, nil, true)
		end
	end
	local function wingPair(color, material, transparency)
		for _, s in ipairs({ -1, 1 }) do
			local group = s < 0 and "wingL" or "wingR"
			for i = 0, 3 do
				add(group, s * (0.34 + i * 0.07), 0.14 - i * 0.12, 0.24, 0.52 - i * 0.07, 0.13, 0.04, color, material, true, s * (28 - i * 16), transparency)
			end
		end
	end

	local buddies = {
		Angel = function()
			local white, gold = rgb(250, 248, 240), rgb(255, 215, 100)
			figure(white, gold, SKIN, rgb(60, 110, 200))
			add("body", 0, 0.55, 0.05, 0.72, 0.34, 0.66, gold, nil, true)
			for i = 0, 15 do
				local a = i / 16 * math.pi * 2
				add("body", math.cos(a) * 0.25, 0.9, math.sin(a) * 0.25, 0.11, 0.05, 0.11, gold, M.Neon, true)
			end
			wingPair(white)
		end,
	}
	;(function() -- Bible cast: "Name:robe,hair,head,item" (capital hair letter = beard, + = long hair)
		local skin, dark, wood, gold = rgb(205, 150, 112), rgb(45, 30, 25), rgb(115, 80, 45), rgb(245, 200, 75)
		local robes = {
			white = rgb(240, 236, 224), grey = rgb(130, 130, 135), black = rgb(28, 24, 30), brown = rgb(125, 85, 55),
			tan = rgb(195, 165, 120), camel = rgb(175, 130, 75), sack = rgb(115, 100, 80), olive = rgb(125, 135, 70),
			green = rgb(55, 130, 75), teal = rgb(35, 135, 140), blue = rgb(50, 85, 165), sky = rgb(125, 175, 230),
			purple = rgb(110, 60, 140), pink = rgb(205, 110, 140), red = rgb(165, 45, 50), gold = rgb(215, 170, 60),
			bronze = rgb(165, 115, 60), rainbow = rgb(200, 60, 70),
		}
		local hairs = { k = rgb(35, 28, 26), b = rgb(95, 60, 38), r = rgb(165, 75, 35), g = rgb(150, 148, 145), w = rgb(238, 238, 235) }

		local function hold(x, y, sx, sy, sz, color, material, round, tilt) -- right hand
			add("armR", x, y, -0.12, sx, sy, sz, color, material, round, tilt)
		end
		local function rod(height, color) hold(0.42, -0.02, 0.05, height, 0.05, color or wood, M.Wood) end
		local items = {
			staff = function() rod(0.95); hold(0.37, 0.46, 0.14, 0.05, 0.05, wood, M.Wood) end,
			spear = function() rod(1.15); hold(0.42, 0.6, 0.11, 0.2, 0.05, rgb(200, 205, 215), M.Metal, true) end,
			fork = function() rod(0.9, dark); for i = -1, 1 do hold(0.42 + i * 0.09, 0.5, 0.04, 0.2, 0.04, rgb(190, 40, 40), M.Metal) end end,
			sword = function() hold(0.42, 0.04, 0.07, 0.52, 0.03, rgb(225, 235, 250), M.Metal); hold(0.42, -0.24, 0.22, 0.05, 0.07, gold, M.Metal) end,
			hammer = function() rod(0.45); hold(0.42, 0.2, 0.24, 0.13, 0.13, rgb(90, 90, 98), M.Metal) end,
			shears = function() for s = -1, 1, 2 do hold(0.42, -0.1, 0.04, 0.34, 0.03, rgb(210, 215, 225), M.Metal, false, s * 18) end end,
			bow = function() for s = -1, 1, 2 do hold(0.45, -0.1 + s * 0.2, 0.05, 0.44, 0.05, wood, M.Wood, false, s * 25) end; hold(0.36, -0.1, 0.015, 0.76, 0.015, rgb(235, 230, 215)) end,
			harp = function() rod(0.55, gold); hold(0.54, 0.22, 0.3, 0.05, 0.05, gold, M.Metal, false, -15); for i = 1, 3 do hold(0.43 + i * 0.07, -0.03, 0.012, 0.44, 0.012, rgb(245, 245, 235)) end end,
			scroll = function() hold(0.42, -0.2, 0.3, 0.2, 0.04, rgb(238, 222, 180)); for s = -1, 1, 2 do hold(0.42 + s * 0.16, -0.2, 0.06, 0.28, 0.06, wood, M.Wood, true) end end,
			tablets = function() for s = 0, 1 do hold(0.34 + s * 0.2, -0.08, 0.18, 0.36, 0.08, rgb(160, 158, 150), M.Slate); hold(0.34 + s * 0.2, 0.1, 0.18, 0.12, 0.08, rgb(160, 158, 150), M.Slate, true) end end,
			jar = function() hold(0.42, -0.2, 0.25, 0.3, 0.25, rgb(185, 105, 65), nil, true); hold(0.42, -0.02, 0.12, 0.12, 0.12, rgb(185, 105, 65)) end,
			cup = function() hold(0.42, -0.14, 0.18, 0.13, 0.18, gold, M.Metal, true); hold(0.42, -0.24, 0.05, 0.13, 0.05, gold, M.Metal); hold(0.42, -0.31, 0.14, 0.03, 0.14, gold, M.Metal) end,
			lamp = function() hold(0.42, -0.22, 0.28, 0.12, 0.16, rgb(185, 120, 70), nil, true); hold(0.52, -0.11, 0.07, 0.14, 0.07, rgb(255, 180, 60), M.Neon, true) end,
			fire = function() for i = 0, 2 do hold(0.42 + (i - 1) * 0.06, -0.12 + (i % 2) * 0.1, 0.14 - i * 0.02, 0.28, 0.12, i == 1 and rgb(255, 220, 80) or rgb(255, 120, 40), M.Neon, true) end end,
			bread = function() hold(0.42, -0.2, 0.32, 0.18, 0.2, rgb(195, 135, 65), nil, true) end,
			basket = function() hold(0.42, -0.24, 0.34, 0.22, 0.28, rgb(165, 120, 65), M.Fabric, true); hold(0.42, -0.08, 0.3, 0.03, 0.03, wood, M.Wood) end,
			wheat = function() for i = -1, 1 do hold(0.42 + i * 0.05, 0, 0.025, 0.55, 0.025, rgb(215, 180, 80), nil, false, -i * 14); hold(0.42 + i * 0.12, 0.3, 0.08, 0.18, 0.08, rgb(235, 200, 90), nil, true, -i * 14) end end,
			fruit = function() hold(0.42, -0.2, 0.2, 0.2, 0.2, rgb(200, 35, 45), nil, true); hold(0.42, -0.07, 0.04, 0.09, 0.04, wood) end,
			lamb = function() hold(0.42, -0.14, 0.34, 0.24, 0.24, rgb(245, 242, 232), M.Fabric, true); hold(0.57, 0, 0.16, 0.16, 0.16, rgb(245, 242, 232), M.Fabric, true); hold(0.62, 0, 0.07, 0.07, 0.07, dark, nil, true) end,
			fish = function() hold(0.42, -0.14, 0.44, 0.22, 0.12, rgb(120, 170, 200), M.Metal, true); hold(0.16, -0.14, 0.12, 0.2, 0.05, rgb(100, 145, 180), M.Metal, true) end,
			net = function() for i = -2, 2 do hold(0.45 + i * 0.07, -0.3, 0.012, 0.34, 0.012, rgb(200, 190, 160)); hold(0.45, -0.3 + i * 0.07, 0.34, 0.012, 0.012, rgb(200, 190, 160)) end end,
			coins = function() hold(0.42, -0.22, 0.24, 0.24, 0.22, rgb(130, 90, 55), M.Fabric, true); hold(0.42, -0.06, 0.14, 0.05, 0.14, gold, M.Metal, true) end,
			horn = function() for i = 0, 3 do hold(0.36 + i * 0.09, -0.2 + i * i * 0.025, 0.09 + i * 0.035, 0.09 + i * 0.035, 0.09 + i * 0.035, rgb(225, 205, 160), nil, true) end end,
			stone = function() hold(0.42, -0.2, 0.24, 0.2, 0.22, rgb(125, 125, 125), M.Slate, true) end,
			pillar = function() hold(0.5, -0.05, 0.22, 0.9, 0.22, rgb(205, 195, 170), M.Marble); for s = -1, 1, 2 do hold(0.5, -0.05 + s * 0.48, 0.34, 0.08, 0.3, rgb(205, 195, 170), M.Marble) end end,
			key = function() rod(0.45, gold); hold(0.42, 0.24, 0.2, 0.2, 0.06, gold, M.Metal, true); hold(0.5, -0.18, 0.13, 0.06, 0.05, gold, M.Metal) end,
			palm = function() rod(0.6); for i = -2, 2 do hold(0.42 + i * 0.08, 0.42, 0.09, 0.4, 0.03, rgb(70, 160, 70), nil, true, -i * 30) end end,
			rope = function() for i = 0, 7 do local a = i / 8 * math.pi * 2; hold(0.42 + math.cos(a) * 0.12, -0.24 + math.sin(a) * 0.12, 0.08, 0.08, 0.06, rgb(185, 155, 105), M.Fabric, true) end end,
			cross = function() rod(1.1); hold(0.42, 0.3, 0.46, 0.07, 0.07, wood, M.Wood) end,
		}

		local function headwear(kind, robe, long)
			if kind == "v" or kind == "h" then
				local cloth = kind == "v" and robe:Lerp(Color3.new(1, 1, 1), 0.45) or robe:Lerp(Color3.new(), 0.25)
				add("body", 0, 0.52, 0.07, 0.76, 0.42, 0.7, cloth, M.Fabric, true)
				add("body", 0, 0.24, 0.22, 0.72, 0.76, 0.34, cloth, M.Fabric, true)
			elseif kind == "c" then
				add("body", 0, 0.69, 0, 0.44, 0.08, 0.44, gold, M.Metal)
				for i = 0, 5 do
					local a = i / 6 * math.pi * 2
					add("body", math.cos(a) * 0.19, 0.78, math.sin(a) * 0.19, 0.07, 0.14, 0.07, gold, M.Metal, true)
				end
			elseif kind == "t" then
				add("body", 0, 0.62, 0.02, 0.72, 0.28, 0.68, rgb(232, 222, 200), M.Fabric, true)
				add("body", 0, 0.62, -0.31, 0.1, 0.1, 0.05, robe, nil, true)
			elseif kind == "m" then
				add("body", 0, 0.6, 0.02, 0.72, 0.34, 0.66, rgb(175, 140, 85), M.Metal, true)
				add("body", 0, 0.83, 0.02, 0.08, 0.22, 0.34, rgb(175, 40, 40), M.Fabric, true)
			elseif kind == "o" then
				for i = 0, 15 do
					local a = i / 16 * math.pi * 2
					add("body", math.cos(a) * 0.25, 0.9, math.sin(a) * 0.25, 0.11, 0.05, 0.11, gold, M.Neon, true)
				end
			elseif kind == "d" then
				add("body", 0, 0.52, 0, 0.69, 0.08, 0.63, gold, M.Metal, true)
			elseif kind == "i" then
				add("body", 0, 0.72, 0, 0.46, 0.34, 0.42, rgb(245, 242, 232), M.Fabric, true)
				add("body", 0, 0.66, -0.23, 0.2, 0.07, 0.03, gold, M.Metal)
				for i = 0, 3 do add("body", -0.12 + i * 0.08, -0.04, -0.18, 0.06, 0.06, 0.03, Color3.fromHSV(i / 4, 0.8, 0.95), M.Neon, true) end
			end
		end

		local function person(name, robeName, hairCode, head, item)
			local robe = robes[robeName]
			local hair = hairs[string.lower(string.sub(hairCode, 1, 1))]
			local long = string.find(hairCode, "+", 1, true) ~= nil
			local beard = string.find(hairCode, "%u") ~= nil
			local trim = (robeName == "white" and (name == "Jesus" and robes.red or gold)) or robe:Lerp(Color3.new(), 0.4)
			figure(robe, trim, skin, dark)
			if robeName == "rainbow" then
				for i = 0, 4 do add("body", -0.18 + i * 0.09, -0.12, -0.17, 0.08, 0.36, 0.04, Color3.fromHSV(i / 5, 0.85, 0.95)) end
			end
			if hair then
				if head ~= "v" and head ~= "h" then
					add("body", 0, 0.5, 0.06, 0.72, 0.4, 0.66, hair, M.Fabric, true)
					if long then add("body", 0, 0.22, 0.2, 0.7, 0.72, 0.32, hair, M.Fabric, true) end
				end
				if beard then add("body", 0, 0.14, -0.24, 0.4, long and 0.38 or 0.26, 0.14, hair, M.Fabric, true) end
			end
			headwear(head, robe, long)
			if items[item] then items[item]() end
			if head == "o" and name ~= "Jesus" and name ~= "Stephen" and name ~= "Enoch" then wingPair(rgb(250, 248, 240)) end
			if name == "Satan" then wingPair(rgb(45, 25, 35)) end
		end

		local groups = {}
		for _, entry in ipairs({
		{ "Genesis", [[Adam:green,b,-,fruit Eve:green,b+,-,fruit Cain:brown,k,-,wheat Abel:tan,b,-,lamb Seth:olive,b,-,staff Enoch:white,G,o,scroll
Methuselah:grey,W,-,staff Lamech:olive,K,-,- Noah:brown,G,-,hammer Shem:blue,K,-,- Ham:red,K,-,- Japheth:green,B,-,- Nimrod:red,K,c,bow
Terah:grey,G,t,- Abraham:red,W,t,staff Sarah:purple,g+,v,bread Lot:olive,B,t,- Hagar:brown,k+,v,jar Ishmael:tan,k,d,bow Melchizedek:white,G,i,cup
Isaac:blue,B,t,- Rebekah:red,b+,v,jar Esau:brown,R,-,bow Jacob:olive,B,t,staff Laban:purple,G,t,coins Leah:teal,b+,v,- Rachel:pink,k+,v,lamb
Reuben:red,K,-,- Simeon:brown,K,-,sword Levi:white,B,-,scroll Judah:purple,K,-,staff Dan:teal,B,-,- Naphtali:olive,B,-,- Gad:grey,K,-,spear
Asher:tan,B,-,bread Issachar:brown,B,-,basket Zebulun:blue,B,-,net Joseph:rainbow,b,d,wheat Benjamin:green,b,-,cup Dinah:pink,b+,v,- Tamar:red,k+,v,staff
Potiphar:gold,k,d,spear]] },
		{ "Exodus and Judges", [[Pharaoh:gold,k,c,staff Jochebed:blue,k+,v,basket Miriam:teal,k+,v,harp Moses:red,G,-,tablets Aaron:white,G,i,staff Zipporah:olive,k+,v,jar
Jethro:brown,W,t,- Bezalel:blue,B,d,hammer Korah:purple,K,t,- Balaam:grey,G,h,staff Balak:red,K,c,- Joshua:blue,B,m,horn Caleb:green,G,m,sword
Rahab:red,k+,v,rope Achan:brown,K,h,coins Othniel:blue,B,m,sword Ehud:brown,B,d,sword Shamgar:olive,K,-,staff Deborah:purple,b+,v,palm
Barak:grey,K,m,spear Jael:olive,b+,v,hammer Sisera:red,K,m,spear Gideon:tan,B,-,horn Abimelech:red,K,c,stone Tola:grey,G,t,- Jair:olive,G,t,-
Jephthah:brown,K,m,sword Ibzan:tan,G,t,- Elon:blue,G,t,- Abdon:teal,G,t,- Samson:tan,k+,d,pillar Delilah:pink,k+,v,shears Naomi:grey,g+,v,-
Ruth:olive,b+,v,wheat Orpah:brown,k+,v,- Boaz:blue,B,t,wheat]] },
		{ "Kings", [[Hannah:teal,b+,v,- Eli:white,W,i,- Samuel:white,G,h,horn Saul:red,K,c,spear Jonathan:blue,b,m,bow Michal:purple,b+,c,- David:blue,r,c,harp
Goliath:bronze,K,m,spear Jesse:brown,G,t,- Abigail:pink,b+,v,bread Nabal:purple,K,t,cup Joab:grey,K,m,sword Abner:green,K,m,sword Nathan:brown,G,h,scroll
Bathsheba:teal,k+,v,- Uriah:olive,K,m,sword Absalom:red,k+,d,- Mephibosheth:tan,b,-,bread Solomon:gold,B,c,scroll Queen_of_Sheba:purple,k+,c,coins
Rehoboam:red,B,c,- Jeroboam:olive,B,c,- Asa:blue,B,c,sword Jehoshaphat:teal,B,c,- Ahab:purple,K,c,bow Jezebel:red,k+,c,- Jehu:brown,K,c,bow
Athaliah:purple,g+,c,- Joash:blue,b,c,scroll Uzziah:teal,B,c,- Ahaz:red,K,c,- Hezekiah:gold,B,c,scroll Manasseh:grey,K,c,- Josiah:blue,b,c,scroll
Zedekiah:brown,K,c,-]] },
		{ "Prophets and Exile", [[Elijah:brown,G,h,fire Elisha:olive,B,n,staff Naaman:bronze,K,m,sword Gehazi:tan,b,-,coins Isaiah:purple,W,h,scroll Jeremiah:brown,B,h,jar
Baruch:tan,b,-,scroll Ezekiel:grey,G,h,scroll Daniel:blue,B,t,scroll Shadrach:red,k,t,fire Meshach:gold,k,t,fire Abednego:teal,k,t,fire
Nebuchadnezzar:gold,K,c,- Belshazzar:purple,K,c,cup Darius:red,B,c,scroll Cyrus:teal,B,c,scroll Hosea:olive,B,h,- Gomer:pink,k+,v,-
Joel:green,B,h,horn Amos:brown,K,h,staff Obadiah:grey,B,h,scroll Jonah:blue,B,h,fish Micah:olive,G,h,scroll Nahum:teal,G,h,scroll
Habakkuk:brown,B,h,scroll Zephaniah:tan,B,h,scroll Haggai:red,G,h,hammer Zechariah:purple,B,h,lamp Malachi:grey,G,h,scroll
Ezra:white,G,t,scroll Nehemiah:brown,B,t,hammer Zerubbabel:blue,B,t,stone Esther:purple,k+,c,- Mordecai:blue,B,t,scroll Haman:red,K,t,rope
Xerxes:gold,K,c,staff Vashti:teal,k+,c,- Job:sack,G,-,- Elihu:olive,b,-,-]] },
		{ "Gospels", [[Jesus:white,b+B,o,lamb Mary:sky,b+,v,- Joseph_of_Nazareth:brown,B,-,hammer Zacharias:white,W,i,lamp Elizabeth:teal,g+,v,-
John_the_Baptist:camel,k+K,-,staff Simeon_at_the_Temple:white,W,h,- Anna:grey,w+,v,- Melchior:purple,W,c,coins Caspar:green,R,c,lamp Balthazar:red,K,c,jar
Shepherd:tan,B,h,lamb Herod:purple,K,c,- Herodias:red,k+,c,- Mary_Magdalene:red,b+,v,jar Martha:olive,b+,v,bread Mary_of_Bethany:pink,k+,v,jar
Lazarus:white,B,h,- Nicodemus:blue,G,t,scroll Zacchaeus:gold,B,t,coins Bartimaeus:sack,B,h,staff Jairus:teal,B,t,- Samaritan_Woman:olive,k+,v,jar
Good_Samaritan:green,B,t,jar Prodigal_Son:sack,b,-,coins Caiaphas:white,G,i,- Annas:blue,W,i,- Pilate:white,k,d,scroll Barabbas:sack,K,h,rope
Simon_of_Cyrene:brown,K,h,cross Joseph_of_Arimathea:purple,G,t,lamp Centurion:red,k,m,spear]] },
		{ "Apostles and Church", [[Peter:blue,G,-,key Andrew:teal,B,-,net James_son_of_Zebedee:red,B,-,staff John:green,b,-,cup Philip:olive,B,-,bread Bartholomew:tan,B,-,scroll
Matthew:purple,K,-,coins Thomas:grey,K,-,- James_son_of_Alphaeus:brown,B,-,- Thaddaeus:sky,B,-,- Simon_the_Zealot:red,K,d,sword Judas_Iscariot:gold,K,h,coins
Matthias:olive,B,-,- Paul:red,B,-,scroll Barnabas:green,G,-,coins Stephen:white,b,o,stone James_the_Just:white,G,-,scroll Jude:tan,B,-,scroll
Mark:blue,k,-,scroll Luke:teal,B,-,scroll Timothy:sky,b,-,scroll Titus:olive,b,-,scroll Silas:brown,B,-,rope Philip_the_Evangelist:grey,B,-,scroll
Cornelius:red,k,m,spear Lydia:purple,b+,v,coins Priscilla:teal,b+,v,hammer Aquila:brown,B,-,hammer Apollos:blue,k,-,scroll Phoebe:pink,b+,v,scroll
Dorcas:olive,g+,v,basket Ananias:white,G,h,lamp Sapphira:gold,k+,v,coins Philemon:green,B,-,- Onesimus:tan,k,-,scroll Gamaliel:blue,W,t,scroll]] },
		{ "Heaven and Foes", [[Gabriel:white,b+,o,horn Michael:bronze,b,o,sword Raphael_(Tobit):green,b,o,staff Cherub:gold,r,o,fire Seraph:red,r+,o,fire
Satan:black,k,-,fork Serpent_Tempter:green,n,h,fruit Legion:sack,k+K,-,rope]] },
		}) do
			local names = {}
			for token in string.gmatch(entry[2], "%S+") do
				local raw, robe, hair, head, item = string.match(token, "^([^:]+):([^,]+),([^,]+),([^,]+),([^,]+)$")
				if raw then
					local name = string.gsub(raw, "_", " ")
					buddies[name] = function() person(name, robe, hair, head, item) end
					table.insert(names, name)
				end
			end
			table.insert(groups, { title = entry[1], names = names })
		end
		table.insert(groups[#groups].names, 1, "Angel")
		state.buddyGroups = groups
	end)()

	local function buildBuddy(name)
		for _, p in ipairs(buddyParts) do p:Destroy() end
		table.clear(buddyParts)
		table.clear(buddyInfo)
		table.clear(buddyCFrames)
		buddies[name]()
		buddyLight.Color = buddyParts[1].Color
		buddyLight.Parent = buddyParts[1]
	end
	-- The light is detached first so rebuilding does not destroy it.
	local function chooseBuddy(name)
		STYLE.buddy = name
		buddyLight.Parent = nil
		buildBuddy(name)
	end
	chooseBuddy("Jesus")

	local buddyPos, buddyFacing, buddyClock = nil, nil, 0
	local function moveBuddy(dt, base)
		buddyModel.Parent = FX.p("buddy") > 0 and worldFx or nil
		if not buddyModel.Parent then buddyPos = nil; return end
		buddyClock += dt
		local goal = (base * CFrame.new(2.4, 1.6, 0.8)).Position
		if not buddyPos or (buddyPos - goal).Magnitude > 30 then buddyPos, buddyFacing = goal, base.Rotation end
		local before = buddyPos
		buddyPos = buddyPos:Lerp(goal, 1 - math.exp(-4 * dt))
		buddyFacing = buddyFacing:Lerp(base.Rotation, 1 - math.exp(-6 * dt))
		local speed = (buddyPos - before).Magnitude / math.max(dt, 1e-3)
		local moving = math.clamp(speed / 16, 0, 1)

		local root2 = CFrame.new(buddyPos + Vector3.new(0, math.sin(buddyClock * 2.4) * 0.18, 0)) * buddyFacing
			* CFrame.Angles(-moving * 0.35, 0, math.sin(buddyClock * 1.2) * 0.06)
		local swing = math.sin(buddyClock * 3) * 0.2
		-- Every few seconds the right arm lifts and waves.
		local wave = (buddyClock % 7 > 5.5 and moving < 0.1) and (2.3 + math.sin(buddyClock * 12) * 0.35) or (0.2 + swing)
		local flap = math.sin(buddyClock * (6 + moving * 8)) * 0.45
		local poses = {
			body = CFrame.identity,
			armL = CFrame.Angles(swing, 0, -0.2), armR = CFrame.Angles(0, 0, wave),
			wingL = CFrame.Angles(0, flap, 0), wingR = CFrame.Angles(0, -flap, 0),
		}
		for i, info in ipairs(buddyInfo) do
			buddyCFrames[i] = root2 * CFrame.new(joints[info.group]) * poses[info.group] * info.offset
		end
		FX.shape("buddy", buddyParts, buddyCFrames, root2)
		workspace:BulkMoveTo(buddyParts, buddyCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end

-- Feathered wings: shared by the Divine aura and its cutscene ----------------
do
	-- Wing anatomy in its own flat plane: x outward from the spine, y up.
	-- open: 0 folded .. 1 spread.  beat: -1 .. 1 wingbeat.  lag: the hand trails the shoulder.
	local function wingFeathers(open, beat, lag, emit)
		local rad, cos, sin = math.rad, math.cos, math.sin
		local function mix(a, b, k) return a + (b - a) * k end
		local upper = rad(mix(-62, 52, open) + beat * 9)
		local fore = rad(mix(112, 33, open) + beat * 13 + lag * 5)
		local hand = rad(mix(-82, -4, open) + beat * 16 + lag * 14)
		local sx, sy = 0.28, 0.55
		local ex, ey = sx + cos(upper) * 0.85, sy + sin(upper) * 0.85
		local wx, wy = ex + cos(fore) * 1.15, ey + sin(fore) * 1.15
		local hx, hy = wx + cos(hand) * 0.8, wy + sin(hand) * 0.8
		local function bone(u) -- 0 shoulder, 1 elbow, 2 wrist, 3 fingertip
			if u <= 1 then return mix(sx, ex, u), mix(sy, ey, u) end
			if u <= 2 then return mix(ex, wx, u - 1), mix(ey, wy, u - 1) end
			return mix(wx, hx, u - 2), mix(wy, hy, u - 2)
		end
		local function hang(u) -- which way a feather rooted at u points
			local folded = mix(-88, -70, u / 3)
			local spread
			if u <= 1 then spread = mix(-104, -94, u)
			elseif u <= 2 then spread = mix(-94, -74, u - 1)
			else spread = mix(-74, -6, (u - 2) ^ 1.25) end
			return rad(mix(folded, spread, open) + beat * 4 * u)
		end
		local function length(u) -- outline of the trailing edge
			if u <= 1 then return mix(0.85, 1.35, u) end
			if u <= 2 then return mix(1.35, 1.7, u - 1) end
			local k = u - 2
			return 1.7 + math.sin(k * math.pi * 0.72) * 0.8 - k * 0.3
		end
		local function feather(u, scale, width, thickness, layer, index)
			local x, y = bone(u)
			local angle, long = hang(u), length(u) * scale
			emit(x, y, x + cos(angle) * long, y + sin(angle) * long, width, thickness, layer, index, u)
		end
		-- flight feathers: tertials, secondaries, then fanned primaries
		for i = 0, 27 do
			local u = i < 6 and i / 6 or i < 17 and 1 + (i - 6) / 11 or 2 + (i - 17) / 10
			feather(u, 1, u > 2 and mix(0.33, 0.21, u - 2) or 0.34, 0.035, 1, i)
		end
		-- three rows of coverts, each shorter and thicker, shingled over the row before
		for i = 0, 23 do feather((i + 0.5) / 24 * 2.85, 0.56, 0.3, 0.07, 2, i) end
		for i = 0, 21 do feather((i + 0.2) / 22 * 2.8, 0.34, 0.27, 0.11, 3, i) end
		for i = 0, 21 do feather((i + 0.6) / 22 * 2.75, 0.19, 0.23, 0.15, 4, i) end
	end

	function state.makeWings(folder, palette, raise)
		local rgb, V = Color3.fromRGB, Vector3.new
		local shades = palette or { rgb(228, 214, 182), rgb(240, 231, 207), rgb(250, 244, 228), rgb(255, 253, 246) }
		local cosR, sinR = math.cos(raise or 0), math.sin(raise or 0)
		local gold = rgb(226, 188, 112)
		local parts, frames, sides = {}, {}, {}
		local function make(color, rounded)
			local p = new("Part", { Color = color, Material = Enum.Material.SmoothPlastic, Anchored = true, CanCollide = false,
				CanQuery = false, CanTouch = false, CastShadow = false, Size = V(0.1, 0.1, 0.1) }, folder)
			if rounded then new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p) end
			table.insert(parts, p)
			return p
		end
		for _, side in ipairs({ -1, 1 }) do
			local list = {}
			wingFeathers(1, 0, 0, function(_, _, _, _, _, _, layer, index, u)
				local color = shades[layer]
				if layer == 1 and u > 2 then color = color:Lerp(gold, (u - 2) * 0.55) end
				if index % 2 == 1 then color = color:Lerp(Color3.new(), 0.07) end -- keeps neighbours distinct
				table.insert(list, { vane = make(color, true), shaft = layer == 1 and make(gold, false) or nil })
			end)
			sides[side] = list
		end
		local function resize(p, size)
			if (p.Size - size).Magnitude > 0.004 then p.Size = size end
		end

		-- frame sits between the shoulder blades, facing the way the body faces
		return function(frame, open, beat, lag, scale, alpha)
			if not folder.Parent then return end
			local moved = 0
			for _, p in ipairs(parts) do p.Transparency = alpha end
			if alpha >= 1 then return end
			for _, side in ipairs({ -1, 1 }) do
				local list, n = sides[side], 0
				wingFeathers(open, beat, lag, function(x0, y0, x1, y1, width, thickness, layer, index)
					n += 1
					local function turn(x, y) -- lift the whole wing about the shoulder
						local dx, dy = x - 0.28, y - 0.55
						return 0.28 + dx * cosR - dy * sinR, 0.55 + dx * sinR + dy * cosR
					end
					x0, y0 = turn(x0, y0)
					x1, y1 = turn(x1, y1)
					local function point(x, y)
						-- the wing curves backwards towards its tip
						return frame:PointToWorldSpace(V(side * x, y, 0.055 * x * x + index * 0.0016 + layer * 0.003) * scale)
					end
					local from, to = point(x0, y0), point(x1, y1)
					local length = (to - from).Magnitude
					local along = (to - from).Unit
					local normal = frame.LookVector * -1
					normal = (normal - along * normal:Dot(along)).Unit
					local across = along:Cross(normal)
					local item = list[n]
					local middle = from:Lerp(to, 0.5)
					resize(item.vane, V(width * scale, length * 1.08, thickness * scale))
					moved += 1
					frames[moved] = CFrame.fromMatrix(middle, across, along, normal)
					if item.shaft then
						resize(item.shaft, V(0.018 * scale, length * 0.8, (thickness + 0.012) * scale))
					end
				end)
			end
			-- place vanes and shafts in one batch
			local moving, places, i = {}, {}, 0
			for _, side in ipairs({ -1, 1 }) do
				for _, item in ipairs(sides[side]) do
					i += 1
					table.insert(moving, item.vane); table.insert(places, frames[i])
					if item.shaft then
						table.insert(moving, item.shaft)
						table.insert(places, frames[i] * CFrame.new(0, -item.vane.Size.Y * 0.08, 0))
					end
				end
			end
			workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

-- Archangel Michael: the figure you become during the Divine cutscene ------
do
	-- Archangel Michael: coordinates are studs from the root, facing -Z (+X is his right).
	local function michaelFigure(ball, rod)
		local skin, skinD = {224,170,128}, {196,138,100}
		local hair, hairL = {92,52,24}, {146,92,40}
		local steel, steelD, gold, goldD = {176,166,140}, {118,108,88}, {214,170,74}, {142,104,40}
		local red, redD, redL = {168,42,24}, {108,24,16}, {198,62,32}
		local function mirror(fn) fn(1) fn(-1) end
		local function lerp(a, b, k) return a + (b - a) * k end
	
		-- cape: folds of cloth from the shoulders, swept toward his right
		for i = 0, 13 do
			local k = i / 13
			local x0 = lerp(-0.7, 0.75, k)
			local mx = x0 * 1.5 + 0.25 + math.sin(i * 2.1) * 0.12
			local ex = lerp(-0.8, 2.15, k)
			local ey = -2.25 - math.sin(k * math.pi) * 0.3 + (i % 3) * 0.14
			local c = i % 3 == 0 and redD or i % 3 == 1 and red or redL
			rod(x0, 1.05, 0.34, mx, -0.45, 0.55 + (i % 2) * 0.08, 0.15, c, "cape")
			rod(mx, -0.45, 0.55 + (i % 2) * 0.08, ex, ey, 0.5 + (i % 3) * 0.07, 0.19, c, "cape")
			ball(ex, ey, 0.5 + (i % 3) * 0.07, 0.46, 0.3, 0.3, (k - 0.4) * 60, c, "cape")
		end
	
		-- legs: contrapposto, one knee forward
		mirror(function(s)
			local kx, kz = s * 0.34, s < 0 and -0.24 or 0
			rod(s * 0.27, -0.75, 0, kx, -1.72, kz, 0.23, skin)
			ball(kx, -1.74, kz - 0.02, 0.36, 0.36, 0.36, 0, skin)
			rod(kx, -1.82, kz, s * 0.42, -2.72, kz * 0.4, 0.17, steelD, "metal")
			rod(kx, -1.95, kz - 0.09, s * 0.415, -2.55, kz * 0.5 - 0.09, 0.11, steel, "metal")
			ball(kx, -1.77, kz - 0.17, 0.3, 0.34, 0.16, 0, gold, "metal")
			rod(s * 0.42, -2.72, kz * 0.4, s * 0.43, -2.86, kz * 0.4, 0.11, skin)
			rod(s * 0.385, -2.66, kz * 0.4, s * 0.465, -2.66, kz * 0.4, 0.125, gold, "metal")
			ball(s * 0.45, -2.92, kz * 0.4 - 0.16, 0.27, 0.17, 0.52, 0, skin)
			for t = -1, 1 do ball(s * 0.45 + t * 0.07, -2.95, kz * 0.4 - 0.4, 0.08, 0.08, 0.12, 0, skinD) end
		end)
	
		-- torso: muscled cuirass
		rod(0, -0.55, 0, 0, 0.05, 0, 0.29, steelD, "metal")
		ball(0, 0.55, 0, 1.3, 1.15, 0.82, 0, steel, "metal")
		ball(0, 0.02, -0.02, 0.92, 0.95, 0.68, 0, steel, "metal")
		mirror(function(s)
			ball(s * 0.29, 0.72, -0.3, 0.56, 0.42, 0.3, -s * 10, steel, "metal")
			for r = 0, 2 do ball(s * 0.13, 0.28 - r * 0.21, -0.32, 0.23, 0.18, 0.14, 0, steel, "metal") end
			rod(s * 0.5, 1.02, -0.22, s * 0.08, 0.9, -0.43, 0.035, gold, "metal")
			rod(s * 0.54, 0.62, -0.32, s * 0.08, 0.48, -0.46, 0.028, goldD, "metal")
		end)
		ball(0, 0.72, -0.45, 0.22, 0.26, 0.1, 0, gold, "metal")
		ball(0, 0.72, -0.5, 0.09, 0.11, 0.06, 0, red, "metal")
		for i = -6, 6 do ball(i * 0.085, -0.42, -0.34 + i * i * 0.006, 0.12, 0.17, 0.12, 0, gold, "metal") end
	
		-- skirt: overlapping rows of engraved leaf plates
		for row = 0, 3 do
			local n = 16 + row * 2
			for i = 0, n - 1 do
				local a = (i + row * 0.5) / n * math.pi * 2
				local rx, rz = 0.5 + row * 0.13, 0.35 + row * 0.08
				local x, z = math.sin(a) * rx, -math.cos(a) * rz
				local y = -0.62 - row * 0.23
				ball(x, y, z, 0.23, 0.42, 0.09, -x * 22, (i + row) % 2 == 0 and steel or steelD, "metal", math.deg(-a))
				ball(x * 1.04, y - 0.18, z * 1.05, 0.11, 0.11, 0.07, 0, gold, "metal", math.deg(-a))
			end
		end
	
		-- shoulders and arms
		mirror(function(s)
			for r = 0, 2 do
				ball(s * (0.7 + r * 0.09), 0.98 - r * 0.15, -0.02, 0.56 - r * 0.04, 0.27, 0.66 - r * 0.04, -s * (22 + r * 9), r % 2 == 0 and steel or steelD, "metal")
				ball(s * (0.74 + r * 0.1), 0.89 - r * 0.15, -0.27, 0.36, 0.06, 0.12, -s * (22 + r * 9), gold, "metal")
			end
			local ex, ey, ez = s * 1.28, s > 0 and 0.12 or 0.3, -0.08
			local hx, hy, hz = s * 1.82, s > 0 and -0.42 or -0.08, -0.34
			rod(s * 0.72, 0.82, 0, ex, ey, ez, 0.18, skin)
			for i = -1, 1 do ball(s * 0.9 + i * 0.09 * s, 0.55 + (i == 0 and -0.05 or 0), -0.17, 0.14, 0.42, 0.09, s * 42, gold, "metal") end
			ball(ex, ey, ez, 0.32, 0.32, 0.32, 0, skin)
			rod(ex, ey, ez, hx, hy, hz, 0.135, skin)
			rod(lerp(ex, hx, 0.45), lerp(ey, hy, 0.45), lerp(ez, hz, 0.45), lerp(ex, hx, 0.85), lerp(ey, hy, 0.85), lerp(ez, hz, 0.85), 0.16, steelD, "metal")
			for _, k in ipairs({ 0.46, 0.84 }) do
				rod(lerp(ex, hx, k), lerp(ey, hy, k), lerp(ez, hz, k), lerp(ex, hx, k + 0.04), lerp(ey, hy, k + 0.04), lerp(ez, hz, k + 0.04), 0.175, gold, "metal")
			end
			ball(hx + s * 0.07, hy - 0.05, hz, 0.25, 0.27, 0.22, 0, skin)
			for f = 0, 3 do rod(hx + s * 0.04, hy + 0.04 - f * 0.065, hz - 0.11, hx + s * 0.17, hy - f * 0.065, hz - 0.06, 0.033, skinD) end
		end)
	
		-- long sword in his left hand, pointed out and down
		do
			local hx, hy, hz = -1.89, -0.13, -0.36
			local dx, dy = -0.9, -0.436
			local function p(d, o) return hx + dx * d - dy * o, hy + dy * d + dx * o end
			local function bar(d1, o1, d2, o2, r, c, tag)
				local ax, ay = p(d1, o1) local bx, by = p(d2, o2)
				rod(ax, ay, hz, bx, by, hz, r, c, tag or "metal")
			end
			bar(-0.3, 0, 0.14, 0, 0.055, goldD)
			local px, py = p(-0.38, 0) ball(px, py, hz, 0.19, 0.19, 0.19, 0, gold, "metal")
			bar(0.17, -0.36, 0.17, 0.36, 0.05, gold)
			bar(0.2, 0, 2.55, 0, 0.042, {226,230,236}, "blade")
			bar(2.55, 0, 2.78, 0, 0.022, {226,230,236}, "blade")
			bar(0.25, 0, 1.9, 0, 0.012, {150,160,176}, "blade")
		end
		-- second hilt and hanging strap in his right hand
		rod(1.86, -0.16, -0.36, 1.93, -0.66, -0.36, 0.055, goldD, "metal")
		ball(1.85, -0.09, -0.36, 0.18, 0.18, 0.18, 0, gold, "metal")
		rod(1.66, -0.62, -0.36, 2.16, -0.56, -0.36, 0.045, gold, "metal")
		rod(1.93, -0.68, -0.36, 2.02, -1.6, -0.3, 0.05, goldD, "cape")
		rod(2.02, -1.6, -0.3, 1.92, -2.5, -0.26, 0.042, goldD, "cape")
	
		-- head, bowed slightly
		rod(0, 1.0, 0, 0, 1.38, -0.05, 0.17, skin)
		ball(0, 1.69, -0.06, 0.6, 0.74, 0.62, 0, skin)
		ball(0, 1.46, -0.17, 0.36, 0.24, 0.34, 0, skin)
		mirror(function(s)
			ball(s * 0.125, 1.72, -0.35, 0.12, 0.045, 0.05, 0, {240,230,218})
			ball(s * 0.12, 1.718, -0.373, 0.045, 0.042, 0.03, 0, {66,42,26})
			rod(s * 0.06, 1.752, -0.37, s * 0.19, 1.748, -0.35, 0.014, skinD)
			rod(s * 0.05, 1.805, -0.365, s * 0.2, 1.815, -0.335, 0.018, hair)
			ball(s * 0.17, 1.62, -0.29, 0.17, 0.12, 0.1, 0, {226,156,122})
		end)
		rod(0, 1.76, -0.355, 0, 1.6, -0.41, 0.028, skin)
		ball(0, 1.585, -0.395, 0.09, 0.06, 0.07, 0, skin)
		ball(0, 1.505, -0.365, 0.15, 0.035, 0.05, 0, {168,84,70})
		ball(0, 1.475, -0.355, 0.12, 0.04, 0.05, 0, {186,100,82})
		-- hair: crown, side waves and loose curls
		ball(0, 1.9, 0.04, 0.7, 0.52, 0.7, 0, hair)
		ball(0, 1.68, 0.17, 0.72, 0.72, 0.5, 0, hair)
		mirror(function(s)
			for i = 0, 5 do
				local w = math.sin(i * 2.2) * 0.07
				local y = 1.96 - i * 0.14
				local x = s * (0.24 + i * 0.033) + w
				rod(x, y, -0.2 + i * 0.05, x + s * 0.11 - w, y - 0.2, -0.1 + i * 0.05, 0.085, i % 2 == 0 and hair or hairL)
				ball(x + s * 0.12, y - 0.2, 0.02 + i * 0.04, 0.19, 0.2, 0.2, 0, i % 2 == 0 and hairL or hair)
			end
			rod(s * 0.02, 2.11, -0.2, s * 0.27, 1.95, -0.28, 0.08, hairL)
		end)
	end

	function state.makeMichael(folder, scale)
		local V, rgb = Vector3.new, Color3.fromRGB
		local parts = {} -- { part, offset, resting transparency, sways }
		local function add(shape, size, offset, color, tag)
			local p = new("Part", { Color = rgb(color[1], color[2], color[3]), Anchored = true, CanCollide = false, CanQuery = false,
				CanTouch = false, CastShadow = false, Transparency = 1,
				Material = (tag == "metal" or tag == "blade") and Enum.Material.Metal or tag == "cape" and Enum.Material.Fabric
					or tag == "light" and Enum.Material.Neon or Enum.Material.SmoothPlastic,
				Reflectance = tag == "blade" and 0.25 or tag == "metal" and 0.08 or 0 }, folder)
			if shape == "mesh" then new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p)
			else p.Shape = shape end
			p.Size = size * scale
			local place = CFrame.new(offset.Position * scale) * offset.Rotation
			table.insert(parts, { p, place, 0, tag == "cape" })
			return p
		end
		local function ball(x, y, z, sx, sy, sz, roll, color, tag, yaw)
			add("mesh", V(sx, sy, sz), CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0) * CFrame.Angles(0, 0, math.rad(roll)), color, tag)
		end
		local function rod(ax, ay, az, bx, by, bz, radius, color, tag)
			local a, b = V(ax, ay, az), V(bx, by, bz)
			local length, middle = (b - a).Magnitude, (a + b) / 2
			if tag == "cape" then -- a flat, tapered fold of cloth instead of a tube
				local up = (b - a).Unit
				local across = up:Cross(V(0, 0, -1)).Unit
				add("mesh", V(radius * 3, length * 1.22, radius * 0.8), CFrame.fromMatrix(middle, across, up), color, tag)
				return
			end
			add(Enum.PartType.Cylinder, V(length, radius * 2, radius * 2), CFrame.lookAt(middle, b) * CFrame.Angles(0, math.rad(90), 0), color, tag)
			for _, point in ipairs({ a, b }) do
				add(Enum.PartType.Ball, V(radius * 2, radius * 2, radius * 2), CFrame.new(point), color, tag)
			end
		end
		michaelFigure(ball, rod)
		-- halo and its rays, behind the head
		local centre = V(0, 1.86, 0.3)
		for i = 0, 47 do
			local a, b = i / 48 * math.pi * 2, (i + 1) / 48 * math.pi * 2
			local p, q = centre + V(math.cos(a), math.sin(a), 0) * 0.62, centre + V(math.cos(b), math.sin(b), 0) * 0.62
			add(Enum.PartType.Block, V(0.035, 0.035, (q - p).Magnitude * 1.1), CFrame.lookAt((p + q) / 2, q), { 255, 224, 140 }, "light")
		end
		for i = 0, 35 do
			local a = i / 36 * math.pi * 2
			local out = V(math.cos(a), math.sin(a), 0)
			local from, to = centre + out * 0.66, centre + out * (i % 2 == 0 and 1.25 or 0.95)
			add(Enum.PartType.Block, V(0.014, 0.014, (to - from).Magnitude), CFrame.lookAt((from + to) / 2, to), { 255, 236, 180 }, "light")
			parts[#parts][3] = 0.45
		end
		new("PointLight", { Color = rgb(255, 214, 140), Range = 12, Brightness = 0.8 }, parts[#parts][1])

		-- alpha: 0 solid .. 1 gone
		return function(frame, t, alpha)
			local moving, places = {}, {}
			local sway = CFrame.Angles(math.sin(t * 2.2) * 0.05, 0, math.sin(t * 1.7) * 0.035)
			for i, item in ipairs(parts) do
				item[1].Transparency = item[3] + (1 - item[3]) * alpha
				moving[i] = item[1]
				places[i] = frame * (item[4] and sway * item[2] or item[2])
			end
			workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end


-- Mother Mary: the figure you become during the Spirit cutscene -------------
do
	-- Mother Mary, after a classical devotional painting. Studs from the root, facing -Z (+X is her right).
	-- blob(x, y, z, sx, sy, sz, colour, roll, pitch, yaw); fold(ax, ay, az, bx, by, bz, width, depth, colour)
	local function maryFigure(blob, fold, ray)
		local skin, blush, lip = {238,198,170}, {236,176,158}, {176,82,76}
		local hair, hairL = {112,72,40}, {150,104,60}
		local robe, robeD, robeL = {234,224,200}, {204,190,162}, {246,240,222}
		local blue, blueD, blueL = {66,112,146}, {42,78,110}, {102,148,176}
		local veil, veilD = {240,234,218}, {210,200,180}
		local sash, gold = {124,62,42}, {255,218,128}
		local function lerp(a, b, k) return a + (b - a) * k end

		-- gown: a solid core, then long falling folds
		blob(0, 0.45, 0.02, 1.08, 1.2, 0.7, robe)
		blob(0, -1.1, 0.04, 1.06, 2.1, 0.76, robe)
		blob(0, -2.1, 0.06, 1.36, 1.3, 0.98, robe)
		for i = 0, 17 do
			local a = i / 18 * math.pi * 2
			local s, c = math.sin(a), -math.cos(a)
			local shade = i % 3 == 0 and robeD or i % 3 == 1 and robe or robeL
			fold(s * 0.38, -0.05, c * 0.27, s * 0.82, -2.82, c * 0.6, 0.34, 0.17, shade)
		end
		-- sash and its hanging end
		for i = 0, 19 do
			local a = i / 20 * math.pi * 2
			blob(math.sin(a) * 0.46, -0.02, -math.cos(a) * 0.33, 0.2, 0.2, 0.12, sash, 0, 0, -math.deg(a))
		end
		fold(0.1, -0.05, -0.36, 0.2, -0.85, -0.45, 0.14, 0.06, sash)

		-- mantle: falls from the shoulders down her back and sides, open at the front
		for i = 0, 14 do
			local a = math.rad(lerp(-108, 108, i / 14))
			local s, c = math.sin(a), math.cos(a)
			local shade = i % 3 == 0 and blueD or i % 3 == 1 and blue or blueL
			fold(s * 0.6, 1.08, c * 0.3 + 0.04, s * 1.02, -0.5, c * 0.62 + 0.08, 0.42, 0.14, shade)
			fold(s * 1.02, -0.3, c * 0.62 + 0.08, s * 1.22, -2.65 + (i % 2) * 0.14, c * 0.78 + 0.08, 0.5, 0.16, shade)
		end
		for _, s in ipairs({ -1, 1 }) do
			blob(s * 0.53, 0.94, 0.02, 0.6, 0.46, 0.68, blue, -s * 28)
			fold(s * 0.42, 1.14, -0.2, s * 0.86, 0.1, -0.3, 0.34, 0.2, blueL)
			fold(s * 0.86, 0.2, -0.28, s * 0.92, -1.6, -0.22, 0.38, 0.18, blue)
		end

		-- arms in wide cream sleeves, meeting in prayer
		for _, s in ipairs({ -1, 1 }) do
			fold(s * 0.6, 0.96, -0.05, s * 0.78, 0.08, -0.24, 0.36, 0.34, robe)
			fold(s * 0.8, 0.1, -0.26, s * 0.24, 0.34, -0.6, 0.38, 0.36, robeL)
			blob(s * 0.29, 0.33, -0.6, 0.22, 0.4, 0.4, veil, s * 62)
			fold(s * 0.27, 0.32, -0.6, s * 0.07, 0.54, -0.66, 0.15, 0.14, skin)
			blob(s * 0.058, 0.63, -0.67, 0.12, 0.27, 0.19, skin, s * 8)
			for f = 0, 2 do
				fold(s * 0.055, 0.68, -0.73 + f * 0.055, s * 0.016, 0.98 - f * 0.035, -0.69 + f * 0.05, 0.062, 0.062, skin)
			end
			fold(s * 0.06, 0.58, -0.74, s * 0.03, 0.77, -0.76, 0.06, 0.06, skin)
		end

		-- neck and collar
		fold(0, 0.92, 0, 0.03, 1.5, -0.04, 0.27, 0.27, skin)
		for i = -5, 5 do
			blob(i * 0.063, 1.04 + i * i * 0.006, -0.31 + i * i * 0.004, 0.1, 0.07, 0.07, veilD)
		end
	end

	-- the head is separate, so it can be lifted and turned towards heaven
	local function maryHead(blob, fold)
		local skin, blush, lip = {238,198,170}, {236,176,158}, {176,82,76}
		local hair, hairL = {112,72,40}, {150,104,60}
		local veil, veilD, veilL = {240,234,218}, {214,205,186}, {250,246,234}
		-- face
		blob(0, 1.72, -0.06, 0.56, 0.72, 0.58, skin)
		blob(0, 1.52, -0.15, 0.34, 0.28, 0.34, skin)
		for _, s in ipairs({ -1, 1 }) do
			blob(s * 0.115, 1.755, -0.326, 0.11, 0.056, 0.04, {244,238,230})
			blob(s * 0.115, 1.768, -0.346, 0.048, 0.048, 0.026, {92,66,48})
			fold(s * 0.055, 1.79, -0.345, s * 0.175, 1.787, -0.325, 0.022, 0.022, {150,98,76})
			fold(s * 0.05, 1.855, -0.345, s * 0.19, 1.85, -0.31, 0.022, 0.022, hair)
			blob(s * 0.15, 1.63, -0.295, 0.11, 0.08, 0.05, blush)
		end
		fold(0, 1.77, -0.345, 0, 1.64, -0.375, 0.055, 0.06, skin)
		blob(0, 1.628, -0.36, 0.085, 0.055, 0.06, skin)
		blob(0, 1.545, -0.352, 0.13, 0.038, 0.05, lip)
		blob(0, 1.512, -0.345, 0.1, 0.042, 0.05, lip)
		-- hair, parted in the middle
		for _, s in ipairs({ -1, 1 }) do
			fold(s * 0.01, 2.06, -0.24, s * 0.27, 1.82, -0.24, 0.14, 0.12, hair)
			fold(s * 0.27, 1.86, -0.22, s * 0.3, 1.45, -0.18, 0.12, 0.14, hairL)
			fold(s * 0.3, 1.5, -0.18, s * 0.33, 1.08, -0.24, 0.11, 0.1, hair)
		end
		-- veil: crown, back and two falls to the shoulders
		blob(0, 1.96, 0.08, 0.74, 0.54, 0.68, veil)
		blob(0, 1.7, 0.16, 0.74, 0.86, 0.5, veil)
		blob(0, 1.3, 0.2, 0.86, 0.9, 0.4, veilD)
		for _, s in ipairs({ -1, 1 }) do
			fold(0, 2.2, -0.14, s * 0.34, 1.97, -0.17, 0.17, 0.2, veilL)
			fold(s * 0.32, 2.03, -0.1, s * 0.4, 1.5, -0.06, 0.2, 0.34, veil)
			fold(s * 0.39, 1.6, -0.04, s * 0.54, 0.98, -0.12, 0.26, 0.3, veilL)
			fold(s * 0.36, 1.7, 0.14, s * 0.62, 0.55, 0.16, 0.34, 0.24, veilD)
		end
	end

	function state.makeMary(folder, scale)
		local V, rgb = Vector3.new, Color3.fromRGB
		local parts, head = {}, false -- { part, offset, resting transparency }
		-- the head tips back and turns up to her right, as in the painting
		local pivot = CFrame.new(0, 1.4, 0)
		local tilt = pivot * CFrame.Angles(0, math.rad(-16), 0) * CFrame.Angles(math.rad(16), 0, 0) * CFrame.Angles(0, 0, math.rad(-4)) * pivot:Inverse()
		local function add(size, offset, color, material, rest, block)
			local p = new("Part", { Color = rgb(color[1], color[2], color[3]), Material = material or Enum.Material.SmoothPlastic, Anchored = true,
				CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1 }, folder)
			if not block then new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p) end
			p.Size = size * scale
			if head then offset = tilt * offset end
			table.insert(parts, { p, CFrame.new(offset.Position * scale) * offset.Rotation, rest or 0 })
			return p
		end
		local function blob(x, y, z, sx, sy, sz, color, roll, pitch, yaw, material, rest)
			add(V(sx, sy, sz), CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0) * CFrame.Angles(math.rad(pitch or 0), 0, 0)
				* CFrame.Angles(0, 0, math.rad(roll or 0)), color, material, rest)
		end
		local function fold(ax, ay, az, bx, by, bz, width, depth, color)
			local a, b = V(ax, ay, az), V(bx, by, bz)
			local up = (b - a).Unit
			local across = up:Cross(V(0, 0, -1))
			if across.Magnitude < 1e-3 then across = up:Cross(V(1, 0, 0)) end
			add(V(width, (b - a).Magnitude * 1.22, depth), CFrame.fromMatrix((a + b) / 2, across.Unit, up), color)
		end
		maryFigure(blob, fold)
		head = true
		maryHead(blob, fold)

		-- a crown of twelve gold stars around the veil
		local centre = V(0, 1.86, 0.3)
		for i = 0, 11 do
			local a = i / 12 * math.pi * 2
			local at = centre + V(math.cos(a), math.sin(a), 0) * 0.74
			for k = 0, 3 do
				add(V(0.022, k % 2 == 0 and 0.22 or 0.13, 0.022), CFrame.new(at) * CFrame.Angles(0, 0, math.rad(k * 45)),
					{ 255, 218, 128 }, Enum.Material.Neon, 0, true)
			end
		end
		for i = 0, 47 do -- the thin ring the stars sit on
			local a, b = i / 48 * math.pi * 2, (i + 1) / 48 * math.pi * 2
			local p, q = centre + V(math.cos(a), math.sin(a), 0) * 0.74, centre + V(math.cos(b), math.sin(b), 0) * 0.74
			add(V(0.012, 0.012, (q - p).Magnitude * 1.1), CFrame.lookAt((p + q) / 2, q), { 255, 232, 170 }, Enum.Material.Neon, 0.35, true)
		end
		head = false

		-- the cloud she rests on, with roses and blue blossoms at her left side
		for i = 0, 25 do
			local a = i * 2.39996
			local r = 0.35 + (i % 5) * 0.27
			local size = 0.75 + (i * 0.37) % 0.6
			local shade = i % 3 == 0 and { 214, 202, 188 } or i % 3 == 1 and { 240, 232, 218 } or { 255, 248, 236 }
			blob(math.cos(a) * r, -2.95 - (i % 3) * 0.14, math.sin(a) * r * 0.7, size * 1.3, size * 0.7, size, shade, 0, 0, 0, nil, 0.08)
		end
		local petals = { { 232, 190, 112 }, { 214, 128, 134 }, { 128, 164, 204 }, { 240, 214, 170 } }
		for i = 0, 8 do
			local x, y, z = -0.72 - (i % 3) * 0.3 - (i % 2) * 0.1, -2.58 + math.floor(i / 3) * 0.17 - (i % 3) * 0.07, -0.62 + (i % 4) * 0.09
			local color = petals[i % #petals + 1]
			for k = 0, 5 do
				local a = k / 6 * math.pi * 2
				blob(x + math.cos(a) * 0.09, y + math.sin(a) * 0.09, z, 0.14, 0.14, 0.07, color)
			end
			blob(x, y, z - 0.04, 0.1, 0.1, 0.08, { 252, 226, 150 })
			blob(x - 0.13, y - 0.12, z + 0.04, 0.24, 0.1, 0.07, { 96, 124, 74 }, 35)
		end
		new("PointLight", { Color = rgb(255, 232, 196), Range = 12, Brightness = 0.6 }, parts[1][1])

		-- alpha: 0 solid .. 1 gone
		return function(frame, alpha)
			local moving, places = {}, {}
			for i, item in ipairs(parts) do
				item[1].Transparency = item[3] + (1 - item[3]) * alpha
				moving[i] = item[1]
				places[i] = frame * item[2]
			end
			workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

-- Lucifer: the figure you become during the Inferno cutscene ---------------
do
	-- Lucifer, after the reference painting. Studs from the root, facing -Z (+X is his right).
	local function luciferFigure(blob, fold)
		local skin, skinL, skinD = {172,102,68}, {196,124,82}, {122,66,46}
		local hair, gold, dark = {22,14,14}, {196,146,62}, {44,26,22}
		local red, redD, redL = {150,20,14}, {88,10,10}, {200,44,18}
		local horn, hornL = {18,12,12}, {54,32,26}
		local function lerp(a, b, k) return a + (b - a) * k end

		-- torso: broad shoulders tapering to the waist
		blob(0, 0.5, 0.02, 0.98, 1.2, 0.54, skin)
		blob(0, -0.05, 0, 0.76, 0.8, 0.46, skin)
		for _, s in ipairs({ -1, 1 }) do
			blob(s * 0.28, 0.72, -0.2, 0.56, 0.4, 0.26, skinL, -s * 8)
			fold(s * 0.12, 1.12, -0.04, s * 0.68, 0.94, 0, 0.3, 0.3, skin) -- trapezius
			fold(s * 0.06, 0.93, -0.28, s * 0.5, 1.0, -0.2, 0.05, 0.05, skinL) -- collar bone
			for r = 0, 2 do blob(s * 0.11, 0.34 - r * 0.2, -0.235 + r * 0.004, 0.2, 0.17, 0.11, skinL) end
			fold(s * 0.4, 0.3, -0.12, s * 0.2, -0.3, -0.21, 0.09, 0.09, skinD)
		end
		-- arms held out and low, palms open
		for _, s in ipairs({ -1, 1 }) do
			blob(s * 0.73, 0.86, 0, 0.5, 0.48, 0.46, skinL, -s * 30)
			fold(s * 0.76, 0.84, 0, s * 1.22, 0.3, -0.04, 0.34, 0.32, skin)
			blob(s * 0.98, 0.57, -0.08, 0.28, 0.46, 0.24, skinL, s * 40)
			fold(s * 1.19, 0.33, -0.04, s * 1.74, -0.12, -0.26, 0.26, 0.25, skin)
			fold(s * 1.42, 0.14, -0.13, s * 1.69, -0.08, -0.24, 0.3, 0.29, dark) -- bracer
			for _, k in ipairs({ 0, 1 }) do blob(s * (1.42 + k * 0.27), 0.14 - k * 0.22, -0.13 - k * 0.11, 0.33, 0.08, 0.32, gold, s * 50) end
			blob(s * 1.86, -0.19, -0.3, 0.24, 0.26, 0.13, skin, s * 45)
			for f = 0, 3 do
				fold(s * (1.88 + f * 0.025), -0.2 + f * 0.035 - 0.06, -0.31, s * (2.02 + f * 0.085), -0.5 + f * 0.11, -0.38, 0.06, 0.06, skin)
			end
			fold(s * 1.82, -0.13, -0.33, s * 1.9, 0.08, -0.4, 0.07, 0.07, skin) -- thumb
		end

		-- ornate belt and hanging panel
		for i = 0, 21 do
			local a = i / 22 * math.pi * 2
			blob(math.sin(a) * 0.4, -0.4, -math.cos(a) * 0.27, 0.19, 0.27, 0.1, i % 2 == 0 and dark or gold, 0, 0, -math.deg(a))
		end
		blob(0, -0.4, -0.31, 0.34, 0.34, 0.1, gold)
		blob(0, -0.4, -0.36, 0.14, 0.14, 0.07, red)
		fold(0, -0.45, -0.36, 0, -1.85, -0.56, 0.36, 0.06, dark)
		for _, s in ipairs({ -1, 1 }) do fold(s * 0.17, -0.5, -0.39, s * 0.12, -1.8, -0.59, 0.05, 0.05, gold) end
		for r = 0, 3 do blob(0, -0.72 - r * 0.28, -0.43 - r * 0.042, 0.14, 0.2, 0.05, gold) end

		-- long red cloth, flaring at the hem and parted around the front
		blob(0, -0.9, 0.06, 0.82, 1.1, 0.5, redD)
		for i = 0, 23 do
			local a = i / 24 * math.pi * 2 + math.pi / 24
			local s, c = math.sin(a), -math.cos(a)
			local front = c < -0.9
			local shade = i % 3 == 0 and redD or i % 3 == 1 and red or redL
			fold(s * 0.38, -0.45, c * 0.26, s * 0.62, -1.75, c * 0.43, 0.24, 0.12, shade)
			if not front then
				fold(s * 0.6, -1.6, c * 0.42, s * 1.12, -2.9 + (i % 2) * 0.12, c * 0.76, 0.32, 0.12, shade)
			end
		end
		for _, s in ipairs({ -1, 1 }) do -- trailing ends swept out by the heat
			fold(s * 0.45, -0.6, 0.1, s * 1.15, -1.9, 0.3, 0.34, 0.08, red)
			fold(s * 1.1, -1.8, 0.3, s * 2.05, -2.75, 0.45, 0.3, 0.06, redL)
			-- legs and bare feet
			fold(s * 0.22, -0.8, -0.04, s * 0.27, -2.1, -0.16, 0.34, 0.32, redD)
			fold(s * 0.27, -2.0, -0.16, s * 0.34, -2.9, -0.2, 0.19, 0.19, skinD)
			blob(s * 0.36, -2.93, -0.36, 0.23, 0.15, 0.48, skin)
		end

		-- neck and head
		fold(0, 0.95, 0.02, 0, 1.52, -0.04, 0.33, 0.33, skin)
		blob(0, 1.72, -0.06, 0.54, 0.68, 0.56, skin)
		blob(0, 1.54, -0.14, 0.42, 0.3, 0.38, skin)
		for _, s in ipairs({ -1, 1 }) do
			blob(s * 0.115, 1.745, -0.322, 0.11, 0.045, 0.04, {255,214,150})
			blob(s * 0.112, 1.745, -0.342, 0.045, 0.043, 0.025, {190,60,10})
			fold(s * 0.035, 1.79, -0.355, s * 0.21, 1.845, -0.31, 0.04, 0.04, hair) -- arched brow
			fold(0, 1.565, -0.372, s * 0.14, 1.585, -0.33, 0.035, 0.035, hair) -- moustache
			fold(s * 0.14, 1.585, -0.33, s * 0.06, 1.41, -0.31, 0.03, 0.03, hair) -- goatee sides
			fold(s * 0.27, 1.9, -0.08, s * 0.25, 1.58, -0.08, 0.07, 0.14, hair)
			fold(s * 0.05, 2.08, -0.24, s * 0.28, 1.95, -0.1, 0.17, 0.2, hair)
		end
		fold(0, 1.76, -0.34, 0, 1.63, -0.375, 0.055, 0.06, skin)
		blob(0, 1.622, -0.355, 0.1, 0.06, 0.06, skin)
		blob(0, 1.528, -0.355, 0.17, 0.052, 0.04, {96,30,24}) -- the grin
		blob(0, 1.538, -0.37, 0.14, 0.024, 0.025, {244,232,214})
		blob(0, 1.43, -0.3, 0.19, 0.14, 0.12, hair)
		blob(0, 2.04, 0.02, 0.62, 0.36, 0.64, hair)
		blob(0, 2.1, -0.13, 0.4, 0.26, 0.42, hair, 0, -18)
		blob(0, 1.8, 0.14, 0.6, 0.66, 0.42, hair)

		-- crescent horns that almost close above him
		local path = { { 0.2, 2.06 }, { 0.46, 2.18 }, { 0.65, 2.4 }, { 0.72, 2.66 }, { 0.66, 2.92 }, { 0.5, 3.12 }, { 0.3, 3.24 } }
		for _, s in ipairs({ -1, 1 }) do
			for i = 1, #path - 1 do
				local a, b = path[i], path[i + 1]
				local w = lerp(0.25, 0.045, (i - 1) / (#path - 2))
				fold(s * a[1], a[2], -0.02, s * b[1], b[2], -0.02, w, w, horn)
				blob(s * a[1], a[2], -0.02, w, w, w, horn)
			end
		end

		-- the basalt ledge he stands on
		for i = 0, 17 do
			local a = i * 2.39996
			local r = 0.25 + (i % 4) * 0.33
			blob(math.cos(a) * r, -3.24 - (i % 3) * 0.1, math.sin(a) * r * 0.7, 1.05, 0.5, 0.85, i % 2 == 0 and {30,20,18} or {48,30,24}, (i * 37) % 30 - 15)
		end
	end

	function state.makeLucifer(folder, scale)
		local V, rgb = Vector3.new, Color3.fromRGB
		local parts = {} -- { part, offset }
		local function add(size, offset, color)
			local p = new("Part", { Color = rgb(color[1], color[2], color[3]), Material = Enum.Material.SmoothPlastic, Anchored = true,
				CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1 }, folder)
			new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p)
			p.Size = size * scale
			table.insert(parts, { p, CFrame.new(offset.Position * scale) * offset.Rotation })
		end
		local function blob(x, y, z, sx, sy, sz, color, roll, pitch, yaw)
			add(V(sx, sy, sz), CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0) * CFrame.Angles(math.rad(pitch or 0), 0, 0)
				* CFrame.Angles(0, 0, math.rad(roll or 0)), color)
		end
		local function fold(ax, ay, az, bx, by, bz, width, depth, color)
			local a, b = V(ax, ay, az), V(bx, by, bz)
			local up = (b - a).Unit
			local across = up:Cross(V(0, 0, -1))
			if across.Magnitude < 1e-3 then across = up:Cross(V(1, 0, 0)) end
			add(V(width, (b - a).Magnitude * 1.22, depth), CFrame.fromMatrix((a + b) / 2, across.Unit, up), color)
		end
		luciferFigure(blob, fold)
		new("PointLight", { Color = rgb(255, 150, 70), Range = 14, Brightness = 1.4 }, parts[1][1])
		local wingFolder = new("Folder", { Name = "LuciferWings" }, folder)
		local wings = state.makeWings(wingFolder, { rgb(112, 12, 8), rgb(172, 32, 10), rgb(226, 72, 14), rgb(255, 128, 28) }, math.rad(18))

		-- alpha: 0 solid .. 1 gone.  open: 0 folded .. 1 spread.  beat: -1 .. 1
		return function(frame, alpha, open, beat)
			local moving, places = {}, {}
			for i, item in ipairs(parts) do
				item[1].Transparency = alpha
				moving[i] = item[1]
				places[i] = frame * item[2]
			end
			workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
			wings(frame * CFrame.new(V(0, 0.45, 0.55) * scale), open, beat, -beat * 0.5, scale * 1.7, alpha)
		end
	end
end

-- Jesus: the figure you become during the Storm cutscene, the flood --------
do
	-- Jesus walking on the sea, after the reference painting. Studs from the root, facing -Z (+X is his right).
	-- The last argument names what moves: 1 / -1 a leg, 2 / -2 an arm.
	local function jesusFigure(blob, fold)
		local skin, skinD, lip = {200,146,108}, {162,108,78}, {150,86,74}
		local hair, hairL = {84,50,28}, {122,78,44}
		local robe, robeD, robeL = {236,234,226}, {200,200,196}, {252,250,242}

		-- long white robe
		blob(0, 0.48, 0.02, 1.04, 1.2, 0.62, robe)
		blob(0, -0.2, 0.02, 0.84, 0.8, 0.54, robe)
		blob(0, -1.15, 0.08, 0.92, 1.9, 0.52, robeD)
		for i = 0, 19 do
			local a = i / 20 * math.pi * 2
			local s, c = math.sin(a), -math.cos(a)
			local shade = i % 3 == 0 and robeD or i % 3 == 1 and robe or robeL
			fold(s * 0.37, -0.08, c * 0.26, s * 0.66, -2.62, c * 0.46, 0.27, 0.14, shade, c < 0 and (s >= 0 and 1 or -1) * 0.35 or 0)
		end
		for i = 0, 19 do -- the white girdle
			local a = i / 20 * math.pi * 2
			blob(math.sin(a) * 0.43, -0.08, -math.cos(a) * 0.31, 0.2, 0.2, 0.12, robeL, 0, 0, -math.deg(a))
		end
		fold(-0.08, -0.1, -0.36, -0.14, -1.0, -0.47, 0.15, 0.06, robeL)
		-- mantle over his left shoulder, falling down that side
		fold(-0.56, 1.06, -0.2, 0.02, 0.1, -0.37, 0.22, 0.12, robeL)
		fold(-0.6, 1.06, -0.18, -0.52, -0.2, -0.38, 0.34, 0.14, robeL)
		for i = 0, 3 do
			fold(-0.55 - i * 0.07, 1.02, 0.02 + i * 0.09, -0.72 - i * 0.08, -1.75 + i * 0.1, -0.1 + i * 0.14, 0.3, 0.12, i % 2 == 0 and robeL or robe)
		end

		-- arms open low, wide sleeves, palms towards you
		for _, s in ipairs({ -1, 1 }) do
			blob(s * 0.55, 0.93, 0, 0.5, 0.42, 0.54, robe, -s * 26)
			fold(s * 0.58, 0.95, 0, s * 1.04, 0.3, -0.06, 0.4, 0.38, robe, s * 2)
			fold(s * 1.0, 0.36, -0.05, s * 1.46, 0.02, -0.3, 0.42, 0.36, robeL, s * 2)
			fold(s * 1.22, 0.14, -0.14, s * 1.3, -0.62, -0.1, 0.38, 0.16, robe, s * 2)
			fold(s * 1.42, 0.05, -0.28, s * 1.66, -0.08, -0.42, 0.16, 0.15, skin, s * 2)
			blob(s * 1.73, -0.13, -0.46, 0.24, 0.25, 0.11, skin, s * 40, 0, 0, s * 2)
			for f = 0, 3 do
				fold(s * (1.76 + f * 0.03), -0.21 + f * 0.05, -0.47, s * (1.9 + f * 0.07), -0.42 + f * 0.1, -0.53, 0.055, 0.055, skin, s * 2)
			end
			fold(s * 1.68, -0.07, -0.49, s * 1.73, 0.13, -0.55, 0.065, 0.065, skin, s * 2)
			-- bare legs and feet
			fold(s * 0.19, -1.5, -0.02, s * 0.2, -2.86, -0.08, 0.2, 0.2, skinD, s)
			blob(s * 0.21, -2.93, -0.27, 0.23, 0.15, 0.5, skin, 0, 0, 0, s)
		end

		-- neck, face and beard
		fold(0, 0.94, 0.02, 0, 1.5, -0.03, 0.25, 0.25, skin)
		blob(0, 1.72, -0.06, 0.5, 0.68, 0.54, skin)
		for _, s in ipairs({ -1, 1 }) do
			blob(s * 0.105, 1.755, -0.312, 0.095, 0.042, 0.038, {240,230,218})
			blob(s * 0.105, 1.755, -0.33, 0.042, 0.04, 0.025, {74,48,30})
			fold(s * 0.045, 1.815, -0.325, s * 0.18, 1.82, -0.29, 0.028, 0.028, hair)
			fold(0, 1.565, -0.345, s * 0.13, 1.55, -0.31, 0.045, 0.045, hair)
			fold(s * 0.23, 1.68, -0.14, s * 0.07, 1.4, -0.29, 0.11, 0.12, hair)
		end
		fold(0, 1.77, -0.32, 0, 1.625, -0.355, 0.055, 0.06, skin)
		blob(0, 1.618, -0.335, 0.095, 0.055, 0.06, skin)
		blob(0, 1.522, -0.32, 0.12, 0.035, 0.04, lip)
		blob(0, 1.42, -0.25, 0.27, 0.24, 0.2, hair)
		-- long hair, parted in the middle
		blob(0, 1.99, 0.05, 0.6, 0.38, 0.62, hair)
		blob(0, 1.65, 0.16, 0.66, 0.86, 0.42, hair)
		for _, s in ipairs({ -1, 1 }) do
			fold(s * 0.015, 2.14, -0.16, s * 0.28, 1.86, -0.2, 0.17, 0.18, hair)
			fold(s * 0.28, 1.95, -0.12, s * 0.33, 1.5, -0.08, 0.17, 0.3, hair)
			fold(s * 0.32, 1.6, -0.06, s * 0.46, 1.14, -0.1, 0.22, 0.26, hairL)
			fold(s * 0.42, 1.25, -0.08, s * 0.34, 0.9, -0.24, 0.19, 0.2, hair)
		end
	end

	function state.makeJesus(folder, scale)
		local V, rgb = Vector3.new, Color3.fromRGB
		local parts = {} -- { part, offset, what moves }
		local function add(size, offset, color, move)
			local p = new("Part", { Color = rgb(color[1], color[2], color[3]), Material = Enum.Material.SmoothPlastic, Anchored = true,
				CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1 }, folder)
			new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p)
			p.Size = size * scale
			table.insert(parts, { p, CFrame.new(offset.Position * scale) * offset.Rotation, move or 0 })
		end
		local function blob(x, y, z, sx, sy, sz, color, roll, pitch, yaw, move)
			add(V(sx, sy, sz), CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0) * CFrame.Angles(math.rad(pitch or 0), 0, 0)
				* CFrame.Angles(0, 0, math.rad(roll or 0)), color, move)
		end
		local function fold(ax, ay, az, bx, by, bz, width, depth, color, move)
			local a, b = V(ax, ay, az), V(bx, by, bz)
			local up = (b - a).Unit
			local across = up:Cross(V(0, 0, -1))
			if across.Magnitude < 1e-3 then across = up:Cross(V(1, 0, 0)) end
			add(V(width, (b - a).Magnitude * 1.22, depth), CFrame.fromMatrix((a + b) / 2, across.Unit, up), color, move)
		end
		jesusFigure(blob, fold)
		new("PointLight", { Color = rgb(255, 236, 200), Range = 14, Brightness = 0.9 }, parts[1][1])

		-- alpha: 0 solid .. 1 gone.  stride: walk phase in radians.  walking: 0 still .. 1 walking
		return function(frame, alpha, stride, walking)
			local moving, places = {}, {}
			local step = math.sin(stride) * walking
			for i, item in ipairs(parts) do
				local offset, move = item[2], item[3]
				if move ~= 0 then
					local side = move > 0 and 1 or -1
					local amount = math.abs(move)
					if amount <= 1 then -- legs and the front of the robe swing and lift
						offset = CFrame.new(0, math.max(side * step, 0) * 0.14 * amount * scale, -side * step * 0.42 * amount * scale) * offset
					else -- arms drift gently
						offset = CFrame.new(0, math.sin(stride * 0.5 + side) * 0.03 * scale, side * step * 0.07 * scale) * offset
					end
				end
				item[1].Transparency = alpha
				moving[i] = item[1]
				places[i] = frame * offset
			end
			workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

-- The Grim Reaper: the figure you become during the Void cutscene ----------
do
	-- The Grim Reaper. Studs from the root, facing -Z (+X is his right).
	-- blob(x, y, z, sx, sy, sz, colour, roll, kind); limb(ax, ay, az, bx, by, bz, width, depth, colour, kind, tx, tz, sway, phase)
	-- kind: "cloth", "bone", "wood", "steel", "glow"; tx, tz turn a flat piece to face outwards.
	local function reaperFigure(blob, limb)
		local bone, boneD, boneS = {188,176,152}, {140,126,104}, {86,74,62}
		local void = {3,2,5}
		local cloth = { {24,21,30}, {15,13,20}, {34,29,43}, {19,16,25} }
		local wood, woodD = {62,44,32}, {40,28,22}
		local steel, edge, iron = {126,128,138}, {204,208,220}, {52,50,58}
		local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi

		-- robe: overlapping panels that fall into real folds and end in rags
		local profile = { {1.2, 0.5, 0.34}, {0.45, 0.66, 0.45}, {-0.45, 0.6, 0.44}, {-1.5, 0.83, 0.62}, {-2.5, 1.12, 0.84}, {-3.3, 1.38, 1.02} }
		for i = 0, 43 do
			local a = i / 44 * pi * 2
			local x, z = sin(a), -cos(a)
			local fold = 1 + sin(a * 11) * 0.13 + sin(a * 5 + 1.7) * 0.07
			local hem = -2.7 - ((i * 0.618) % 1) * 0.85
			local front = math.cos(a) > 0.86 -- left open over the ribs
			for j = 1, #profile - 1 do
				local p, q = profile[j], profile[j + 1]
				if not (front and j < 3) and p[1] > hem then
					local f1, f2 = j == 1 and 1 or fold, fold
					local y2 = math.max(q[1], hem)
					local narrow = q[1] <= hem and 0.6 or 1
					limb(x * p[2] * f1, p[1], z * p[3] * f1, x * q[2] * f2, y2, z * q[3] * f2,
						(0.1 + j * 0.033) * narrow, 0.05, cloth[(i + (j > 3 and 1 or 0)) % 4 + 1], "cloth", x, z, (j / 5) ^ 2, i)
				end
			end
		end
		-- mantle over the shoulders
		for i = 0, 29 do
			local a = i / 30 * pi * 2
			local x, z = sin(a), -cos(a)
			if math.cos(a) < 0.8 then
				local hem = 0.35 - ((i * 0.618) % 1) * 0.45
				limb(x * 0.24, 1.55, z * 0.22 + 0.04, x * 0.94, 1.02, z * 0.55, 0.22, 0.07, cloth[i % 4 + 1], "cloth", x, z)
				limb(x * 0.93, 1.08, z * 0.55, x * 1.05, hem, z * 0.63, 0.22, 0.05, cloth[(i + 2) % 4 + 1], "cloth", x, z, 0.12, i)
			end
		end

		-- hood: a deep hollow shell, open at the front
		for row = 0, 8 do
			local v = row / 8
			local zc = -0.4 + v * 0.98
			local rx = 0.53 * (1 - math.max(v - 0.55, 0) ^ 2 * 2.6)
			local ry = 0.63 * (1 - math.max(v - 0.55, 0) ^ 2 * 2.4)
			local cy = 1.98 - v * 0.14
			for i = 0, 19 do
				local a1, a2 = rad(-142 + i * 14.2), rad(-142 + (i + 1) * 14.2)
				local peak = row == 0 and math.max(cos((a1 + a2) / 2), 0) ^ 3 * 0.09 or 0
				local m = (a1 + a2) / 2
				limb(sin(a1) * rx, cy + cos(a1) * ry + peak, zc - peak, sin(a2) * rx, cy + cos(a2) * ry + peak, zc - peak,
					0.23, 0.06, cloth[(row % 2) * 2 + 1], "hood", sin(m), cos(m))
			end
		end
		blob(0, 1.86, 0.55, 0.62, 0.74, 0.3, cloth[2], 0, "cloth")
		blob(0, 1.9, 0.22, 0.82, 0.98, 0.3, void, 0, "cloth") -- darkness inside
		for _, s in ipairs({ -1, 1 }) do
			limb(s * 0.34, 1.56, -0.32, s * 0.2, 0.9, -0.42, 0.2, 0.07, cloth[2], "cloth", s * 0.4, -1)
		end

		-- skull
		blob(0, 2.02, -0.1, 0.5, 0.5, 0.56, bone, 0, "bone")
		blob(0, 1.83, -0.24, 0.39, 0.3, 0.3, bone, 0, "bone")
		for _, s in ipairs({ -1, 1 }) do
			limb(s * 0.015, 1.99, -0.385, s * 0.19, 1.975, -0.335, 0.07, 0.09, boneD, "bone")
			blob(s * 0.1, 1.893, -0.362, 0.155, 0.135, 0.07, void, s * 14, "bone")
			blob(s * 0.1, 1.885, -0.398, 0.026, 0.026, 0.016, {190,120,255}, 0, "glow")
			limb(s * 0.2, 1.95, -0.33, s * 0.19, 1.8, -0.35, 0.055, 0.07, bone, "bone")
			limb(s * 0.19, 1.81, -0.35, s * 0.08, 1.77, -0.385, 0.07, 0.07, bone, "bone")
			blob(s * 0.17, 1.72, -0.26, 0.09, 0.14, 0.14, void, 0, "bone") -- hollow cheek
			blob(s * 0.022, 1.79, -0.39, 0.038, 0.09, 0.035, void, s * -22, "bone")
			limb(s * 0.19, 1.74, -0.15, s * 0.14, 1.55, -0.24, 0.055, 0.07, boneD, "bone")
			limb(s * 0.14, 1.55, -0.24, 0, 1.5, -0.36, 0.085, 0.08, bone, "bone")
		end
		blob(0, 1.655, -0.3, 0.27, 0.12, 0.14, void, 0, "bone")
		for i = -4, 4 do
			local x, z = i * 0.029, -0.385 + i * i * 0.0042
			blob(x, 1.69, z, 0.025, 0.062 - math.abs(i) * 0.003, 0.03, bone, 0, "bone")
			blob(x, 1.615, z + 0.006, 0.025, 0.052, 0.03, boneD, 0, "bone")
		end

		-- neck, spine and ribs under the open robe
		blob(0, 0.45, 0.04, 0.82, 1.5, 0.4, void, 0, "cloth")
		for i = 0, 15 do
			local y = 1.55 - i * 0.125
			blob(0, y, -0.1, 0.13, 0.085, 0.13, i % 2 == 0 and boneD or boneS, 0, "bone")
		end
		for _, s in ipairs({ -1, 1 }) do
			limb(0, 1.24, -0.3, s * 0.5, 1.3, -0.1, 0.06, 0.06, boneD, "bone") -- collar bone
			for r = 0, 5 do
				local y, w = 1.1 - r * 0.14, 0.4 - (r - 2) ^ 2 * 0.012
				limb(s * 0.04, y - 0.03, -0.32, s * w * 0.65, y + 0.02, -0.3, 0.048, 0.048, bone, "bone")
				limb(s * w * 0.65, y + 0.02, -0.3, s * w, y + 0.09, -0.08, 0.048, 0.048, boneD, "bone")
			end
		end
		limb(0, 1.18, -0.33, 0, 0.62, -0.34, 0.08, 0.05, boneD, "bone")
		for i = 0, 25 do -- rope belt
			local a1, a2 = i / 26 * pi * 2, (i + 1) / 26 * pi * 2
			limb(sin(a1) * 0.6, -0.42, -cos(a1) * 0.45, sin(a2) * 0.6, -0.42, -cos(a2) * 0.45, 0.08, 0.08, {86,72,54}, "wood")
		end
		limb(0.1, -0.45, -0.47, 0.2, -1.5, -0.66, 0.06, 0.06, {86,72,54}, "wood")

		-- arms in wide torn sleeves, ending in bare bone
		local function sleeve(ax, ay, az, bx, by, bz, r1, r2)
			for i = 0, 9 do
				local a = i / 10 * pi * 2
				local x, z = sin(a), cos(a)
				local drop = math.max(-z, 0) * 0.2 + ((i * 0.618) % 1) * 0.18
				limb(ax + x * r1, ay, az + z * r1, bx + x * r2, by, bz + z * r2, 0.17, 0.05, cloth[i % 4 + 1], "cloth", x, z)
				limb(bx + x * r2, by, bz + z * r2, bx + x * r2 * 1.1, by - drop - 0.08, bz + z * r2, 0.09, 0.03, cloth[(i + 1) % 4 + 1], "cloth", x, z, 0.1, i)
			end
		end
		local function joint(x, y, z, s) blob(x, y, z, s, s, s, boneD, 0, "bone") end
		-- right hand grips the scythe
		sleeve(0.66, 1.05, 0, 1.0, 0.42, -0.1, 0.17, 0.19)
		sleeve(1.0, 0.42, -0.1, 1.08, 0.5, -0.52, 0.19, 0.23)
		limb(1.0, 0.45, -0.2, 1.13, 0.55, -0.72, 0.075, 0.075, boneD, "bone")
		blob(1.16, 0.57, -0.74, 0.14, 0.24, 0.13, bone, 0, "bone")
		for f = 0, 3 do
			local y = 0.67 - f * 0.068
			limb(1.16, y, -0.79, 1.28, y, -0.86, 0.045, 0.045, bone, "bone")
			limb(1.28, y, -0.86, 1.34, y - 0.01, -0.73, 0.04, 0.04, boneD, "bone")
			limb(1.34, y - 0.01, -0.73, 1.26, y - 0.02, -0.66, 0.033, 0.033, bone, "bone")
			joint(1.28, y, -0.86, 0.055)
		end
		-- left hand held out, fingers curled around the singularity
		sleeve(-0.66, 1.05, 0, -0.92, 0.4, -0.18, 0.17, 0.19)
		sleeve(-0.92, 0.4, -0.18, -0.74, 0.42, -0.7, 0.19, 0.23)
		limb(-0.85, 0.42, -0.35, -0.6, 0.45, -1.02, 0.07, 0.07, boneD, "bone")
		blob(-0.58, 0.45, -1.06, 0.2, 0.09, 0.2, bone, 0, "bone")
		for f = 0, 3 do
			local x = -0.69 + f * 0.072
			local k = x + (f - 1.5) * 0.035
			limb(x, 0.45, -1.1, k, 0.47, -1.29, 0.042, 0.042, bone, "bone")
			limb(k, 0.47, -1.29, k + (f - 1.5) * 0.02, 0.6, -1.38, 0.037, 0.037, boneD, "bone")
			limb(k + (f - 1.5) * 0.02, 0.6, -1.38, k + (f - 1.5) * 0.02, 0.72, -1.34, 0.029, 0.029, bone, "bone")
			joint(k, 0.47, -1.29, 0.05)
		end
		limb(-0.5, 0.45, -1.04, -0.38, 0.56, -1.16, 0.045, 0.045, bone, "bone")
		limb(-0.38, 0.56, -1.16, -0.39, 0.69, -1.23, 0.036, 0.036, boneD, "bone")

		-- scythe: a gnarled snath and a long, thin, curved blade
		local staff = { {1.36, -3.25}, {1.3, -2.2}, {1.23, -1.1}, {1.2, -0.1}, {1.23, 0.7}, {1.31, 1.7}, {1.3, 2.5}, {1.2, 3.3} }
		for i = 1, #staff - 1 do
			local a, b = staff[i], staff[i + 1]
			limb(a[1], a[2], -0.74, b[1], b[2], -0.74, 0.125, 0.125, i % 2 == 0 and wood or woodD, "wood")
			blob(b[1], b[2], -0.74, 0.135, 0.16, 0.135, woodD, 0, "wood")
		end
		for _, y in ipairs({ 3.02, 3.14, 3.26 }) do blob(1.22, y, -0.74, 0.22, 0.09, 0.22, iron, 0, "steel") end
		local function arc(k)
			return 1.2 - k * 3.3, 3.22 + sin(k * pi * 0.62) * 0.62 - k * k * 1.15
		end
		for i = 0, 23 do
			local k, n = i / 24, (i + 1) / 24
			local x1, y1 = arc(k)
			local x2, y2 = arc(n)
			local wide = 0.44 * (1 - k) ^ 0.7 + 0.035
			limb(x1, y1 - wide * 0.45, -0.74, x2, y2 - wide * 0.45, -0.74, wide, 0.035, steel, "steel")
			limb(x1, y1, -0.74, x2, y2, -0.74, 0.065, 0.065, iron, "steel")
			limb(x1, y1 - wide * 0.92, -0.74, x2, y2 - wide * 0.9, -0.74, 0.045, 0.02, edge, "steel")
		end
		limb(1.2, 3.22, -0.74, 1.62, 3.08, -0.74, 0.14, 0.05, iron, "steel")
	end

	function state.makeReaper(folder, scale)
		local V, rgb = Vector3.new, Color3.fromRGB
		local Material = Enum.Material
		local looks = { cloth = Material.Fabric, hood = Material.Fabric, bone = Material.SmoothPlastic, wood = Material.Wood, steel = Material.Metal, glow = Material.Neon }
		local parts = {} -- { part, offset, how far it sways, phase }
		local function add(size, offset, color, kind, sway, phase)
			local p = new("Part", { Color = rgb(color[1], color[2], color[3]), Material = looks[kind or "bone"], Anchored = true,
				CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = kind ~= "glow", Transparency = 1,
				Reflectance = kind == "steel" and 0.22 or 0 }, folder)
			new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p)
			p.Size = size * scale
			table.insert(parts, { p, CFrame.new(offset.Position * scale) * offset.Rotation, sway or 0, phase or 0 })
		end
		local function blob(x, y, z, sx, sy, sz, color, roll, kind)
			add(V(sx, sy, sz), CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(roll or 0)), color, kind)
		end
		local function limb(ax, ay, az, bx, by, bz, width, depth, color, kind, tx, tz, sway, phase)
			local a, b = V(ax, ay, az), V(bx, by, bz)
			local up = (b - a).Unit
			local out = V(0, 0, -1)
			if kind == "hood" then out = V(tx, tz, 0) elseif tx then out = V(tx, 0, tz) end
			local across = up:Cross(out)
			if across.Magnitude < 1e-3 then across = up:Cross(V(1, 0, 0)) end
			add(V(width, (b - a).Magnitude * 1.22, depth), CFrame.fromMatrix((a + b) / 2, across.Unit, up), color, kind, sway, phase)
		end
		reaperFigure(blob, limb)

		-- alpha: 0 solid .. 1 gone.  wind: how hard the rags are blown
		return function(frame, t, alpha, wind)
			local moving, places = {}, {}
			for i, item in ipairs(parts) do
				local offset, k = item[2], item[3]
				if k > 0 then -- the cloth ripples, more towards its torn ends
					local a = item[4]
					offset = CFrame.new(math.sin(t * 2.3 + a * 0.7) * 0.16 * k * wind * scale, math.sin(t * 3.1 + a) * 0.05 * k * wind * scale,
						(math.cos(t * 1.8 + a * 0.45) * 0.16 + 0.2 * wind) * k * wind * scale) * offset
				end
				item[1].Transparency = alpha
				moving[i] = item[1]
				places[i] = frame * offset
			end
			workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

	-- Auras: layered particles, a ground sigil, shockwaves, ribbons and a centrepiece per style.
	local auraStyles = { -- main, accent, deep, body texture, body size, rise speed, ribbon count
		Divine = { main = rgb(255, 208, 90), accent = rgb(255, 250, 225), deep = rgb(255, 160, 40), tex = "smoke", size = 1.6, rise = 3.5, ribbons = 3 },
		Inferno = { main = rgb(255, 80, 10), accent = rgb(255, 225, 90), deep = rgb(190, 15, 0), tex = "fire", size = 2.4, rise = 7, ribbons = 3 },
		Spirit = { main = rgb(50, 195, 255), accent = rgb(215, 255, 250), deep = rgb(20, 90, 220), tex = "fire", size = 1.8, rise = 4, ribbons = 2 },
		Void = { main = rgb(130, 30, 225), accent = rgb(240, 110, 255), deep = rgb(25, 0, 50), tex = "smoke", size = 2.5, rise = 2, ribbons = 4 },
		Storm = { main = rgb(90, 140, 255), accent = rgb(230, 244, 255), deep = rgb(45, 70, 200), tex = "smoke", size = 1.6, rise = 2.5, ribbons = 0 },
	}
	local paintLayers, moveLayers = (function()
		local V, TAU = Vector3.new, math.pi * 2
		local FLAT = CFrame.Angles(math.rad(90), 0, 0)
		local TEX = { fire = "rbxasset://textures/particles/fire_main.dds", smoke = "rbxasset://textures/particles/smoke_main.dds", spark = "rbxasset://textures/particles/sparkles_main.dds" }

		local auraPart = ghost(worldFx, V(2.4, 3.6, 1.6), Color3.new(), nil, 1)
		local feetPart = ghost(worldFx, V(5, 0.1, 5), Color3.new(), nil, 1)
		local function emitter(parent, rate, life, extra)
			local e = new("ParticleEmitter", { Enabled = false, Rate = rate, Lifetime = NumberRange.new(life * 0.7, life), LightEmission = 1, LightInfluence = 0, Rotation = NumberRange.new(-180, 180) }, parent)
			for k, v in pairs(extra) do e[k] = v end
			return e
		end
		local core = emitter(auraPart, 45, 0.9, { LockedToPart = true, RotSpeed = NumberRange.new(-60, 60), ZOffset = -1.8 })
		local wisps = emitter(auraPart, 14, 1.3, { LockedToPart = true, RotSpeed = NumberRange.new(-90, 90), ZOffset = -2.5 })
		local motes = emitter(auraPart, 40, 1.7, { Texture = TEX.spark, SpreadAngle = Vector2.new(25, 25) })
		local streaks = emitter(feetPart, 24, 0.7, { Texture = TEX.spark, Orientation = Enum.ParticleOrientation.VelocityParallel })
		local floorFx = emitter(feetPart, 40, 1, { Texture = TEX.spark, Speed = NumberRange.new(0.5, 2), SpreadAngle = Vector2.new(75, 75) })
		local emitters = { core, wisps, motes, streaks, floorFx }
		local light = new("PointLight", { Range = 18, Brightness = 0, Shadows = false }, auraPart)
		local floorLight = new("PointLight", { Range = 10, Brightness = 0, Shadows = false }, feetPart)

		local function adorn(className, folder, color)
			return new(className, { Adornee = workspace.Terrain, Visible = false, Color3 = color }, folder)
		end
		local function lay(a, from, to, width, see)
			if width <= 0.004 or (to - from).Magnitude < 0.001 then a.Visible = false return end
			a.CFrame = CFrame.lookAt((from + to) / 2, to)
			a.Size = V(width, width, (to - from).Magnitude)
			a.Transparency, a.Visible = see, true
		end
		local function dot(a, at, radius, see)
			a.CFrame = CFrame.new(at)
			a.Radius, a.Transparency, a.Visible = math.max(radius, 0), see, radius > 0.004
		end
		local function ring(a, cf, radius, width, see, angle)
			a.CFrame = cf
			a.Radius, a.InnerRadius, a.Height = radius, math.max(radius - width, 0), 0.02
			a.Angle, a.Transparency, a.Visible = angle or 360, see, radius > 0.01
		end
		local function around(a, radius, y) return V(math.cos(a) * radius, y or 0, math.sin(a) * radius) end

		-- Each builder makes its pieces once and returns folder, floor folder and an update function.
		local builders = {}

		function builders.Divine(s, body, ground)
			local gold, white = s.main, s.accent
			local halo, inner = adorn("CylinderHandleAdornment", body, gold), adorn("CylinderHandleAdornment", body, white)
			local wings, motes = state.makeWings(body), {}
			for i = 1, 6 do motes[i] = adorn("SphereHandleAdornment", body, i % 2 == 0 and white or gold) end

			return function(t, at, floor, cf, g)
				-- A slim halo just above the head.
				local top = CFrame.new(at + V(0, 2.55 + math.sin(t * 2) * 0.05, 0)) * FLAT
				ring(halo, top, 0.62 * g, 0.055, 0.05)
				ring(inner, top, 0.48 * g, 0.018, 0.25)
				-- One pair of feathered wings, kept behind the shoulders.
				wings(cf * CFrame.new(0, 0, 0.62), 1, math.sin(t * 1.7) * 0.65, math.sin(t * 1.7 - 0.9) * 0.65, 0.72 * math.max(g, 0.05), 0)
				for i, m in ipairs(motes) do
					local k = (t * 0.25 + i / 6) % 1
					dot(m, floor + around(i * 2.4 + t * 0.5, 1.5, k * 4.5), 0.05 * g, 1 - math.sin(k * math.pi) * 0.8)
				end
			end
		end

		function builders.Inferno(s, body, ground)
			local tongues, cracks, balls = {}, {}, {}
			for i = 1, 20 do
				tongues[i] = {}
				for j = 1, 4 do tongues[i][j] = adorn("BoxHandleAdornment", ground, s.deep:Lerp(s.accent, (j - 1) / 3)) end
			end
			for i = 1, 8 do
				local angle, previous = i / 8 * TAU, V(0, 0, 0)
				for j = 1, 5 do
					local point = around(angle + (math.random() - 0.5) * 0.45, j * 1.05)
					table.insert(cracks, { a = adorn("BoxHandleAdornment", ground, s.main), from = previous, to = point, far = j / 5 })
					previous = point
				end
			end
			for i = 1, 3 do
				balls[i] = {}
				for j = 1, 12 do balls[i][j] = adorn("SphereHandleAdornment", body, s.accent:Lerp(s.deep, (j - 1) / 11)) end
			end
			return function(t, at, floor, cf, g)
				for i, tongue in ipairs(tongues) do -- wall of licking flames
					local a = i / 20 * TAU + t * 0.6
					local height = (1.4 + math.abs(math.sin(t * 5 + i * 2.1)) * 1.8 + (i % 4 == 0 and 1 or 0)) * g
					local previous = floor + around(a, 3 * g)
					for j, seg in ipairs(tongue) do
						local k = j / 4
						local point = floor + around(a + math.sin(t * 7 + i + j) * 0.09 * j, (3 - k * 0.8) * g, height * k)
						lay(seg, previous, point, 0.34 * (1.15 - k) * g, 0.15 + k * 0.45)
						previous = point
					end
				end
				for i, c in ipairs(cracks) do -- glowing fissures pulsing outwards
					local heat = (math.sin(t * 4 - c.far * 7) + 1) / 2
					lay(c.a, floor + c.from * g, floor + c.to * g, (0.2 - c.far * 0.13) * g, 0.6 - heat * 0.6)
				end
				for i, chain in ipairs(balls) do -- three comets
					for j, b in ipairs(chain) do
						local u = t * 2.6 + i * TAU / 3 - j * 0.11
						dot(b, at + around(u, 2.7 * g, math.sin(u * 1.3 + i * 2) * 1.8), 0.34 * (1 - j / 14) * g, (j - 1) / 13)
					end
				end
			end
		end

		function builders.Spirit(s, body, ground)
			local dragons, petals, orbs = {}, {}, {}
			for i = 1, 3 do
				dragons[i] = {}
				for j = 1, 28 do dragons[i][j] = adorn("SphereHandleAdornment", body, s.accent:Lerp(s.deep, (j - 1) / 27)) end
			end
			for i = 1, 16 do petals[i] = { adorn("BoxHandleAdornment", ground, s.accent), adorn("BoxHandleAdornment", ground, s.main) } end
			for i = 1, 14 do orbs[i] = { adorn("SphereHandleAdornment", body, s.accent), adorn("SphereHandleAdornment", body, s.main) } end
			return function(t, at, floor, cf, g)
				for i, chain in ipairs(dragons) do -- serpents weaving around you
					for j, b in ipairs(chain) do
						local u = t * 1.9 + i * TAU / 3 - j * 0.075
						local radius = (2.3 + math.sin(u * 2 + i) * 0.6) * g
						local size = (j == 1 and 0.42 or 0.29 * (1 - j / 32)) * g
						dot(b, at + around(u, radius, math.sin(u * 0.9 + i * 2.1) * 2.6 + math.sin(u * 5) * 0.2), size, (j - 1) / 30)
					end
				end
				for i, p in ipairs(petals) do -- lotus opening under your feet
					local a = i / 16 * TAU + t * (i % 2 == 0 and 0.3 or -0.3)
					local reach, lift = (i % 2 == 0 and 4 or 2.8) * g, (0.35 + math.sin(t * 2) * 0.25) * g
					local tip = floor + around(a, reach, lift * (i % 2 == 0 and 1 or 2.2))
					lay(p[1], floor + around(a - 0.19, reach * 0.55, 0.05), tip, 0.06 * g, 0.15)
					lay(p[2], floor + around(a + 0.19, reach * 0.55, 0.05), tip, 0.06 * g, 0.15)
				end
				for i, o in ipairs(orbs) do
					local k = (i * 0.618 + t * 0.22) % 1
					local point = floor + around(i * 2.4 + k * 3, 1.4 + (i % 4) * 0.7, k * 7)
					local radius = math.sin(k * math.pi) * g
					dot(o[1], point, 0.09 * radius, 0)
					dot(o[2], point, 0.26 * radius, 0.75)
				end
			end
		end

		function builders.Void(s, body, ground)
			local hole = adorn("SphereHandleAdornment", body, Color3.new())
			local shell = adorn("SphereHandleAdornment", body, s.main)
			local discs, shards, pulled, tendrils = {}, {}, {}, {}
			for i = 1, 7 do discs[i] = adorn("CylinderHandleAdornment", body, s.accent:Lerp(s.main, (i - 1) / 6)) end
			for i = 1, 22 do shards[i] = { adorn("BoxHandleAdornment", ground, s.deep), adorn("BoxHandleAdornment", ground, s.accent) } end
			for i = 1, 36 do pulled[i] = adorn("BoxHandleAdornment", body, i % 3 == 0 and s.accent or s.main) end
			for i = 1, 6 do
				tendrils[i] = {}
				for j = 1, 9 do tendrils[i][j] = adorn("BoxHandleAdornment", ground, j % 3 == 0 and s.main or s.deep) end
			end
			local sway, swayClock = {}, nil
			for i = 1, 6 do sway[i] = {} end
			return function(t, at, floor, cf, g)
				local centre = cf:PointToWorldSpace(V(0, 2.1, 2.4))
				dot(hole, centre, 1.15 * g, 0)
				dot(shell, centre, 1.34 * g, 0.72 + math.sin(t * 3) * 0.08)
				for i, d in ipairs(discs) do -- tilted accretion disc
					local spin = CFrame.new(centre) * cf.Rotation * CFrame.Angles(0.25, 0, -0.3) * FLAT * CFrame.Angles(0, 0, t * (3.4 - i * 0.35))
					ring(d, spin, (1.45 + i * 0.27) * g, 0.13, 0.1 + i * 0.09, 320 - i * 18)
				end
				for i, p in ipairs(pulled) do -- light being dragged in
					local k = (i * 0.618 + t * 0.55) % 1
					local function along(u)
						return centre + around(i * 2.4 + u * 5, (1 - u) * 5.5 * g, math.sin(i * 1.7) * 3 * (1 - u))
					end
					lay(p, along(k), along(math.min(k + 0.05, 1)), 0.07 * g, 1 - k)
				end
				for i, shard in ipairs(shards) do -- broken ground floating up
					local point = floor + around(i * 2.4 + t * 0.35, 2.4 + (i % 5) * 0.6, (0.4 + (i % 7) * 0.45 + math.sin(t * 1.5 + i) * 0.35) * g)
					local tilt = CFrame.new(point) * CFrame.Angles(t + i, t * 0.7 + i * 2, i)
					local length = (0.3 + (i % 3) * 0.17) * g
					lay(shard[1], point, tilt:PointToWorldSpace(V(0, length, 0)), 0.2 * g, 0)
					lay(shard[2], point, tilt:PointToWorldSpace(V(0, -length * 0.7, 0)), 0.09 * g, 0.2)
				end
				-- Physics: every joint is a damped spring in the world, looser towards the tip,
				-- so the tentacles drag behind whichever way you move and swing back when you stop.
				local dt = math.clamp(t - (swayClock or t), 0, 0.1)
				swayClock = t
				local steps = math.max(math.ceil(dt * 120), 1)
				local h = dt / steps
				for i, chain in ipairs(tendrils) do
					local a = i / 6 * TAU - t * 0.2
					local previous = floor + around(a, 3.8 * g)
					local rest = previous
					local joints = sway[i]
					for j, seg in ipairs(chain) do
						local k = j / 9
						local target = floor + around(a + math.sin(t * 2.5 + i + k * 5) * 0.5 * k, (3.8 - k * 2.2) * g, math.sin(k * 2.4) * 3.6 * g)
						local joint = joints[j]
						if not joint or (joint.p - target).Magnitude > 14 then -- first frame, respawn or teleport
							joint = { p = target, v = V(0, 0, 0) }
							joints[j] = joint
						end
						local stiff = 22 - k * 15
						for _ = 1, steps do
							joint.v += ((target - joint.p) * (stiff * stiff) - joint.v * (stiff * 1.1)) * h
							joint.p += joint.v * h
						end
						-- Keep each segment from stretching, and keep it above the floor.
						local link = joint.p - previous
						local longest = (target - rest).Magnitude * 1.25
						if link.Magnitude > longest then joint.p = previous + link.Unit * longest end
						if joint.p.Y < floor.Y then joint.p = V(joint.p.X, floor.Y, joint.p.Z) end
						lay(seg, previous, joint.p, 0.3 * (1.08 - k) * g, 0.05 + k * 0.3)
						previous, rest = joint.p, target
					end
				end
			end
		end

		function builders.Storm(s, body, ground) -- extra ball lightning on top of the thunderstorm
			local balls = {}
			for i = 1, 4 do
				balls[i] = { core = adorn("SphereHandleAdornment", body, s.accent), glow = adorn("SphereHandleAdornment", body, s.main) }
				for j = 1, 8 do balls[i][j] = adorn("BoxHandleAdornment", body, j % 2 == 0 and s.accent or s.main) end
			end
			return function(t, at, floor, cf, g)
				for i, b in ipairs(balls) do
					local point = at + around(t * 2.2 + i * TAU / 4, 3.1 * g, math.sin(t * 3 + i * 1.6) * 1.5)
					dot(b.core, point, 0.2 * g, 0)
					dot(b.glow, point, (0.42 + math.random() * 0.14) * g, 0.7)
					for j, spark in ipairs(b) do
						local dir = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2
						lay(spark, point, point + dir * g, 0.03 * g, 0.1)
					end
				end
			end
		end

		-- Shared by every style: ground sigil, shockwaves and helix ribbons.
		local shared = new("Folder", { Name = "AuraShared" }, nil)
		local rings, spokes, waves, ribbons = {}, {}, {}, {}
		for i = 1, 5 do rings[i] = adorn("CylinderHandleAdornment", shared) end
		for i = 1, 48 do spokes[i] = adorn("BoxHandleAdornment", shared) end
		for i = 1, 3 do waves[i] = adorn("CylinderHandleAdornment", shared) end
		for i = 1, 96 do ribbons[i] = adorn("BoxHandleAdornment", shared) end

		local style, current, built, clock = nil, nil, {}, 0

		local function fade(peak)
			return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, peak), NumberSequenceKeypoint.new(1, 1) })
		end

		local function paint(name)
			local s = auraStyles[name]
			for _, e in ipairs(emitters) do e.Enabled = s ~= nil and (name ~= "Divine" or e == motes) end
			motes.Rate = name == "Divine" and 7 or 40
			-- When switching off, the old style stays until it has shrunk away.
			if not s then return end
			if current then current.body.Parent, current.ground.Parent = nil, nil end
			if not built[name] then
				local body = new("Folder", { Name = name .. "Body" }, nil)
				local ground = new("Folder", { Name = name .. "Ground" }, nil)
				built[name] = { body = body, ground = ground, update = builders[name](s, body, ground) }
			end
			style, current = s, built[name]
			local shift = ColorSequence.new(s.accent, s.main)
			local faint = name == "Storm" and 0.3 or 0
			core.Texture, core.Color, core.Transparency = TEX[s.tex], shift, fade(0.5 + faint)
			core.Size, core.Speed = NumberSequence.new(s.size, 0.2), NumberRange.new(s.rise * 0.3, s.rise * 0.7)
			wisps.Texture, wisps.Color, wisps.Transparency = TEX.smoke, ColorSequence.new(s.main, s.deep), fade(0.7 + faint * 0.5)
			wisps.Size, wisps.Speed = NumberSequence.new(s.size * 1.2, s.size * 2.2), NumberRange.new(s.rise * 0.2, s.rise * 0.4)
			motes.Color, motes.Transparency, motes.Size = shift, fade(0), NumberSequence.new(0.34, 0)
			motes.Speed = NumberRange.new(s.rise * 0.6, s.rise * 1.2)
			streaks.Color, streaks.Transparency = shift, fade(0.15)
			streaks.Size, streaks.Speed = NumberSequence.new(0.55, 0.1), NumberRange.new(s.rise + 4, s.rise + 9)
			floorFx.Color, floorFx.Transparency, floorFx.Size = shift, fade(0.1), NumberSequence.new(0.4, 0)
			light.Color, floorLight.Color = s.main, s.accent
			for i, r in ipairs(rings) do r.Color3 = i % 2 == 0 and s.accent or s.main end
			for i, p in ipairs(spokes) do p.Color3 = i % 3 == 0 and s.accent or s.main end
			for _, w in ipairs(waves) do w.Color3 = s.accent end
		end

		local function move(dt, base, rootPart, grow, flash)
			clock += dt
			local at = base.Position
			auraPart.CFrame = CFrame.new(at - V(0, 0.5, 0))
			feetPart.CFrame = CFrame.new(rootPart.Position - V(0, 2.8, 0))
			if not style or grow <= 0 then
				shared.Parent, light.Brightness, floorLight.Brightness = nil, 0, 0
				if current then current.body.Parent, current.ground.Parent = nil, nil end
				if not FX.on("aura") then style, current = nil, nil end
				return
			end
			local g = FX.ease(grow)
			local t = clock
			local floor = rootPart.Position - V(0, 2.9, 0)
			local head = rootPart.Parent:FindFirstChild("Head")
			local close = head and (workspace.CurrentCamera.CFrame.Position - head.Position).Magnitude < 1.5
			shared.Parent, current.ground.Parent = worldFx, worldFx
			current.body.Parent = not close and worldFx or nil -- keeps first person clear

			local flat = CFrame.new(floor) * FLAT
			local compact = style == auraStyles.Divine -- Divine keeps the avatar clear
			for i, r in ipairs(rings) do
				if compact then
					if i <= 2 then ring(r, flat, ({ 1.55, 1.75 })[i] * g, 0.03, 0.3) else r.Visible = false end
					continue
				end
				local radius = ({ 1.5, 2.1, 3.5, 3.75, 4.6 })[i] * g
				local turn = CFrame.Angles(0, 0, t * (i % 2 == 0 and 1.2 or -0.8))
				ring(r, flat * turn * CFrame.new(0, 0, -i * 0.004), radius, i == 4 and 0.14 or 0.06, 0.1 + math.sin(t * 2 + i) * 0.1, i == 5 and 270 or 360)
			end
			for i = 1, 24 do -- two counter-rotating bands of glyphs
				if compact then spokes[i].Visible, spokes[i + 24].Visible = false, false; continue end
				local a = i / 24 * TAU + t * 0.5
				lay(spokes[i], floor + around(a, 2.15 * g), floor + around(a + 0.16, (i % 2 == 0 and 3.45 or 2.8) * g), 0.05 * g, 0.2)
				local b = i / 24 * TAU - t * 0.35
				lay(spokes[i + 24], floor + around(b, 3.8 * g), floor + around(b + (i % 3) * 0.05, (4.15 + (i % 3) * 0.16) * g), 0.09 * g, 0.15)
			end
			for i, w in ipairs(waves) do
				if compact then w.Visible = false; continue end
				local k = (t * 0.6 + i / 3) % 1
				ring(w, flat, (1 + k * 6.5) * g, 0.35 * (1 - k), 0.25 + k * 0.75)
			end

			local count = compact and 0 or style.ribbons
			local per = count > 0 and math.floor(#ribbons / count) or 0
			for i, seg in ipairs(ribbons) do
				local index = i - 1
				if per == 0 or index >= per * count then seg.Visible = false continue end
				local r, step = math.floor(index / per), index % per
				local k = (t * 0.4 + r / count - step * 0.011) % 1
				local tail = 1 - step / per
				local function point(u)
					return floor + around(t * 2.5 + r * TAU / count + u * 9, (2.5 - u * 1.4) * g, u * 6.5 * g)
				end
				lay(seg, point(k), point(math.max(k - 0.016, 0)), 0.16 * tail * g, 1 - tail * math.sin(k * math.pi))
				seg.Color3 = style.main:Lerp(style.accent, tail)
			end

			current.update(t, at, floor, base, g)
			light.Brightness = (2 + math.sin(t * 4) * 0.5 + flash * 4) * grow * (compact and 0.35 or 1)
			floorLight.Brightness = (1.5 + math.sin(t * 6) * 0.4) * grow * (compact and 0.4 or 1)
		end

		return paint, move
	end)()

	local style = nil
	local function paintAura(name)
		local chosen = auraStyles[name]
		FX.set("aura", chosen ~= nil)
		paintLayers(name)
		if chosen then style = chosen end
	end

	-- Storm aura: a thundercloud overhead, rain, strikes, and current over the body -
	local moveStorm = (function()
		local rgb = Color3.fromRGB
		local V = Vector3.new
		local CORE, BLUE, DEEP = rgb(240, 250, 255), rgb(110, 175, 255), rgb(55, 90, 230)
		local folder = new("Folder", { Name = "StormAura" }, nil)

		local function adorn(className, props)
			props.Adornee, props.Visible = workspace.Terrain, false
			return new(className, props, folder)
		end
		local function lay(a, from, to, width)
			a.CFrame = CFrame.lookAt((from + to) / 2, to)
			a.Size = V(width, width, (to - from).Magnitude)
			a.Visible = width > 0.003
		end
		local function jitter(n) return V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * n end

		-- Lightning is pooled. Points are relative to you, so a bolt moves when you do.
		local pool, cursor = {}, 0
		for i = 1, 240 do
			pool[i] = { core = adorn("BoxHandleAdornment", { Color3 = CORE }), glow = adorn("BoxHandleAdornment", { Color3 = BLUE }), life = 0, max = 1 }
		end
		local function segment(from, to, width, life)
			cursor = cursor % #pool + 1
			local s = pool[cursor]
			s.from, s.to, s.width, s.life, s.max = from, to, width, life, life
		end
		local function bolt(from, to, steps, wild, width, life, forks)
			local previous = from
			for i = 1, steps do
				local point = from:Lerp(to, i / steps)
				if i < steps then point += jitter(wild) end
				segment(previous, point, width * (1 - i / steps * 0.45), life)
				if forks and i < steps and math.random() < 0.35 then
					bolt(point, point + jitter(wild * 3) - V(0, wild, 0), 3, wild * 0.6, width * 0.45, life * 0.7)
				end
				previous = point
			end
		end

		-- The cloud: soft puffs that churn and light up from inside.
		local puffs = {}
		for i = 1, 16 do
			local anchor = new("Part", {
				Size = V(0.1, 0.1, 0.1), Transparency = 1, Anchored = true,
				CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			}, folder)
			local board = new("BillboardGui", { LightInfluence = 0 }, anchor)
			local image = new("ImageLabel", {
				BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
				Image = "rbxasset://textures/particles/smoke_main.dds", ImageTransparency = 1,
			}, board)
			local k = i / 16
			puffs[i] = {
				part = anchor, board = board, image = image, angle = i * 2.39996, r = math.sqrt(k) * 2.3,
				size = 2.9 - k * 1.1, shade = rgb(35, 42, 62):Lerp(rgb(92, 104, 138), math.random()),
			}
		end

		local drops, arcs, gusts = {}, {}, {}
		for i = 1, 45 do
			drops[i] = { a = adorn("BoxHandleAdornment", { Color3 = rgb(170, 205, 255) }), phase = math.random(), angle = math.random() * 6.3, r = math.sqrt(math.random()) * 2.6 }
		end
		for i = 1, 24 do arcs[i] = adorn("BoxHandleAdornment", { Color3 = i % 2 == 0 and CORE or BLUE }) end
		for i = 1, 5 do gusts[i] = adorn("CylinderHandleAdornment", { Color3 = i % 2 == 0 and BLUE or DEEP, Height = 0.04 }) end
		local halo = adorn("CylinderHandleAdornment", { Color3 = DEEP, Height = 0.02 })

		local clock, crackle, ringClock, strikeIn, flash = 0, 0, 0, 0.4, 0

		return function(dt, rootPart, grow, active)
			if not active or grow <= 0 then
				folder.Parent = nil
				for _, s in ipairs(pool) do s.life = 0; s.core.Visible, s.glow.Visible = false, false end
				strikeIn, flash = 0.4, 0
				return 0
			end
			folder.Parent = worldFx
			clock += dt
			crackle += dt
			ringClock += dt
			strikeIn -= dt
			flash = math.max(flash - dt * 4, 0)

			local at = rootPart.Position
			local character = rootPart.Parent
			local head = character:FindFirstChild("Head")
			local close = head and (workspace.CurrentCamera.CFrame.Position - head.Position).Magnitude < 1.5
			local sky = at + V(0, 5.4, 0)
			local flicker = flash * (math.random() < 0.7 and 1 or 0.3)

			for i, p in ipairs(puffs) do
				local a = p.angle + clock * (0.5 - p.r * 0.12)
				p.part.Position = sky + V(math.cos(a) * p.r, math.sin(clock * 1.3 + i) * 0.2 - p.r * 0.1, math.sin(a) * p.r) * grow
				p.board.Size = UDim2.fromScale(p.size * grow, p.size * grow * 0.75)
				p.image.ImageColor3 = p.shade:Lerp(rgb(195, 220, 255), flicker * (i % 3 == 0 and 1 or 0.45))
				p.image.ImageTransparency = close and 1 or 1 - 0.72 * grow
				p.image.Rotation = i * 47 + clock * (i % 2 == 0 and 14 or -11)
			end

			for _, d in ipairs(drops) do
				local fall = (d.phase + clock * 1.5) % 1
				local top = sky + V(math.cos(d.angle) * d.r - fall * 0.7, -0.5 - fall * 7.3, math.sin(d.angle) * d.r)
				lay(d.a, top, top + V(0.06, 0.55, 0), 0.022 * grow)
				d.a.Transparency = 0.35 + fall * 0.45
			end

			-- A strike every second or two, sometimes a double.
			if strikeIn <= 0 and grow > 0.6 then
				strikeIn = math.random() < 0.25 and 0.14 or 0.9 + math.random() * 1.5
				local a = math.random() * math.pi * 2
				local reach = 1.8 + math.random() * 2.6
				local ground = V(math.cos(a) * reach, -2.85, math.sin(a) * reach)
				bolt(V(math.cos(a) * 1.2, 5, math.sin(a) * 1.2), ground, 10, 1.25, 0.15, 0.3, true)
				for i = 0, 5 do -- current skitters away along the floor
					local b = i / 6 * math.pi * 2 + math.random()
					bolt(ground, ground + V(math.cos(b), 0, math.sin(b)) * (0.8 + math.random() * 1.3), 4, 0.35, 0.06, 0.22)
				end
				flash = 1
			end

			-- Current jumping between points on your body.
			if crackle > 0.06 then
				crackle = 0
				local limbs = {}
				for _, child in ipairs(character:GetChildren()) do
					if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then table.insert(limbs, child) end
				end
				local function skin(part)
					local s = part.Size
					return part.CFrame:PointToWorldSpace(V((math.random() - 0.5) * s.X * 1.3, (math.random() - 0.5) * s.Y, (math.random() - 0.5) * s.Z * 1.5))
				end
				for n = 0, 3 do
					local first = #limbs > 0 and not close and limbs[math.random(#limbs)]
					local previous = first and skin(first)
					local goal = first and skin(limbs[math.random(#limbs)])
					local show = first and math.random() < 0.7 * grow
					for step = 1, 6 do
						local arc = arcs[n * 6 + step]
						if show then
							local point = previous:Lerp(goal, 1 / (7 - step)) + (step < 6 and jitter(0.55) or V(0, 0, 0))
							lay(arc, previous, point, 0.035)
							previous = point
						else
							arc.Visible = false
						end
					end
				end
			end

			-- A broken ring of electricity on the floor.
			if ringClock > 0.08 then
				ringClock = 0
				local function rim(i) local a = i / 20 * math.pi * 2 + clock * 1.4; return V(math.cos(a), 0, math.sin(a)) * (2.6 * grow + (math.random() - 0.5) * 0.45) + V(0, -2.85 + math.random() * 0.18, 0) end
				local previous = rim(0)
				for i = 1, 20 do
					local point = rim(i)
					if math.random() < 0.8 then segment(previous, point, 0.055, 0.1) end
					previous = point
				end
			end

			for i, gust in ipairs(gusts) do -- wind wrapping round you
				local k = (i / 5 + clock * 0.35) % 1
				local radius = (1.5 + k * 1.3) * grow
				gust.CFrame = CFrame.new(at + V(0, -2.6 + k * 4.8, 0)) * CFrame.Angles(0, clock * (5 + i), 0) * CFrame.Angles(math.rad(90) + math.sin(clock + i) * 0.2, 0, 0)
				gust.Radius, gust.InnerRadius, gust.Angle = radius, math.max(radius - 0.07, 0), 110
				gust.Transparency = 1 - math.sin(k * math.pi) * 0.65 * grow
				gust.Visible = true
			end
			halo.CFrame = CFrame.new(at + V(0, -2.9, 0)) * CFrame.Angles(math.rad(90), 0, 0)
			halo.Radius, halo.Transparency, halo.Visible = 2.7 * grow, 0.82 - flicker * 0.3, true

			for _, s in ipairs(pool) do
				if s.life > 0 then
					s.life -= dt
					local k = math.clamp(s.life / s.max, 0, 1)
					lay(s.core, at + s.from, at + s.to, s.width * k * grow)
					lay(s.glow, at + s.from, at + s.to, s.width * 3.6 * k * grow)
					s.core.Transparency = math.random() < 0.15 and 0.6 or 0
					s.glow.Transparency = 1 - k * 0.38
				else
					s.core.Visible, s.glow.Visible = false, false
				end
			end
			return flicker
		end
	end)()

	local function moveAura(dt, base, rootPart)
		local grow = FX.p("aura")
		if grow == 0 and not FX.on("aura") then style = nil end
		local flash = moveStorm(dt, rootPart, grow, style == auraStyles.Storm)
		moveLayers(dt, base, rootPart, grow, flash)
	end

	toggle(avatarPage, "Wings", function(v) FX.set("wings", v) end)
	cycle(avatarPage, "Wing style", { "Angel", "Raven", "Phoenix", "Celestial", "Shadow", "Rose" }, paintWings)
	toggle(avatarPage, "Orbiting orbs", function(v) FX.set("orbs", v) end)
	toggle(avatarPage, "Rune circle", function(v) on.rings, state.rings = v, v end)
	cycle(avatarPage, "Rune color", { "Azure", "Gold", "Violet", "Crimson" }, paintRunes)
	toggle(avatarPage, "Mini companion", function(v) FX.set("buddy", v) end)
	;(function() -- companion picker: choose a group, then step through it
		local groupIndex, nameIndex, shown = 1, 1, nil
		local function pick(step)
			local names = state.buddyGroups[groupIndex].names
			nameIndex = (nameIndex - 1 + step) % #names + 1
			shown.Text = names[nameIndex]
			chooseBuddy(names[nameIndex])
		end
		local titles = {}
		for i, group in ipairs(state.buddyGroups) do titles[i] = group.title end
		cycle(avatarPage, "Companion group", titles, function(_, index)
			groupIndex, nameIndex = index, 1
			pick(0)
		end)
		local _
		_, shown = action(avatarPage, "Next companion", function() pick(1) end)
		action(avatarPage, "Previous companion", function() pick(-1) end)
		shown.Text = "Jesus"
	end)()
	state.paintAura = paintAura
	state.auraButton = cycle(avatarPage, "Aura", { "Off", "Divine", "Inferno", "Spirit", "Void", "Storm", "Nightmxre" }, function(name)
		if state.stopCutscene then state.stopCutscene() end
		state.auraName = name
		paintAura(name)
		if state.onAura then state.onAura(name) end
	end)
	state.auraSlot = orders[avatarPage]
	orders[avatarPage] += 3 -- reserved for the cutscene switches

	local clock = 0
	connect(RunService.RenderStepped, function(dt)
		clock += dt
		local character = state.voidBody or player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (rootPart and humanoid) then return end
		local base = rootPart.CFrame + Vector3.new(0, state.lift or 0, 0) -- follows cutscene levitation

		moveWings(dt, base, rootPart, humanoid)
		for i, orb in ipairs(orbs) do
			orb.Parent = FX.p("orbs") > 0 and worldFx or nil
			local k = FX.p("orbs")
			local a = clock * 1.8 + i * math.pi / 2 + (1 - k) * 9
			orb.Position = rootPart.Position + Vector3.new(math.cos(a) * 2.4, math.sin(clock * 2 + i) * 0.8, math.sin(a) * 2.4) * FX.ease(k)
			orb.Size = Vector3.one * 0.3 * (k < 1 and math.max(k, 0.05) * (1 + math.sin(k * math.pi) * 1.5) or 1)
		end
		moveRunes(dt, rootPart)
		moveBuddy(dt, base)
		moveAura(dt, base, rootPart)
	end)
end

-- Body looks, energy hands and capes -----------------------------------------
do
	local rgb = Color3.fromRGB
	local function heading(text)
		label(avatarPage, text, 12, Theme.SubText, Enum.FontWeight.Bold, { Size = UDim2.new(1, 0, 0, 18), LayoutOrder = nextOrder(avatarPage) })
	end
	local function findPart(character, names)
		for _, name in ipairs(names) do
			local p = character:FindFirstChild(name)
			if p then return p end
		end
	end
	local function ghost(size, color, material, transparency, parent)
		return new("Part", {
			Size = size, Color = color, Material = material, Transparency = transparency,
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		}, parent)
	end

	-- Body looks ----------------------------------------------------------------
	local looks = { -- material, reflectance, see-through, outline transparency, fill transparency
		Glassmorph = { Enum.Material.Glass, 0.12, 0.65, 0.15, 0.85 },
		Hologram = { Enum.Material.ForceField, 0, 0.1, 0.2, 0.9 },
		Chrome = { Enum.Material.Metal, 0.65, 0, 1, 1 },
		Ice = { Enum.Material.Ice, 0.2, 0.3, 0.45, 0.92 },
		Galaxy = { Enum.Material.Neon, 0, 0.45, 0.1, 0.6 },
		Ghost = { Enum.Material.SmoothPlastic, 0, 0.75, 0.5, 0.9 },
	}
	local tints = { Frost = rgb(225, 238, 255), Sky = rgb(120, 195, 255), Lavender = rgb(185, 150, 255), Mint = rgb(140, 240, 200), Rose = rgb(255, 160, 195), Smoke = rgb(70, 75, 90) }
	local lookName, tintName, seeThrough, lookOn = "Glassmorph", "Frost", 0.65, false
	local saved, detached = {}, {}
	local shine = new("Highlight", { Enabled = false, DepthMode = Enum.HighlightDepthMode.Occluded }, worldFx)

	local function set(obj, prop, value)
		local original = saved[obj]
		if not original then original = {}; saved[obj] = original end
		if original[prop] == nil then original[prop] = obj[prop] end
		obj[prop] = value
	end
	local function restoreBody()
		for obj, props in pairs(saved) do
			for prop, value in pairs(props) do pcall(function() obj[prop] = value end) end
		end
		for obj, parent in pairs(detached) do pcall(function() obj.Parent = parent end) end
		table.clear(saved)
		table.clear(detached)
		shine.Enabled = false
	end
	state.restoreBody = function() lookOn = false; restoreBody() end

	local lastCharacter
	local function paintBody()
		local character = player.Character
		if character ~= lastCharacter then restoreBody(); lastCharacter = character end
		if not (lookOn and character) then return end
		local look = looks[lookName]
		for _, obj in ipairs(character:GetDescendants()) do
			if obj:FindFirstAncestorOfClass("Tool") then continue end
			-- Clothing and textures would cover the material, so they are set aside.
			if obj:IsA("Shirt") or obj:IsA("Pants") or obj:IsA("ShirtGraphic") or obj:IsA("SurfaceAppearance") then
				detached[obj] = obj.Parent
				obj.Parent = nil
			elseif obj:IsA("BasePart") then
				local original = saved[obj] and saved[obj].Transparency or obj.Transparency
				if original >= 1 then continue end -- leave hitboxes invisible
				set(obj, "Material", look[1])
				set(obj, "Color", tints[tintName])
				set(obj, "Reflectance", look[2])
				set(obj, "Transparency", seeThrough)
				if obj:IsA("MeshPart") then set(obj, "TextureID", "") end
			elseif obj:IsA("SpecialMesh") then
				set(obj, "TextureId", "")
			elseif obj:IsA("Decal") then
				set(obj, "Transparency", math.max(seeThrough, 0.3))
			end
		end
		shine.Adornee = character
		shine.OutlineColor = tints[tintName]:Lerp(Color3.new(1, 1, 1), 0.5)
		shine.FillColor = tints[tintName]
		shine.OutlineTransparency, shine.FillTransparency = look[4], look[5]
		shine.Enabled = look[4] < 1
	end

	heading("BODY")
	toggle(avatarPage, "Body recolor", function(on)
		state.recolor = on
		FX.dissolve(function()
			lookOn = on
			if on then paintBody() else restoreBody() end
		end, "scan")
	end)
	local setSeeThrough
	cycle(avatarPage, "Body look", { "Glassmorph", "Hologram", "Chrome", "Ice", "Galaxy", "Ghost" }, function(name)
		lookName = name
		setSeeThrough(looks[name][3])
	end)
	cycle(avatarPage, "Body tint", { "Frost", "Sky", "Lavender", "Mint", "Rose", "Smoke" }, function(name) tintName = name; paintBody() end)
	setSeeThrough = slider(avatarPage, "Body see-through", 0, 0.95, seeThrough, function(value) seeThrough = value; paintBody() end)

	-- Energy hands --------------------------------------------------------------
	local FIRE = "rbxasset://textures/particles/fire_main.dds"
	local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
	local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
	local energies = { -- main, accent, flame texture, rise, arcs
		Flame = { rgb(255, 85, 15), rgb(255, 215, 80), FIRE, 4, 0 },
		Electric = { rgb(50, 140, 255), rgb(210, 245, 255), SPARK, 1, 5 },
		Void = { rgb(110, 25, 210), rgb(240, 100, 255), SMOKE, 1.5, 3 },
		Frost = { rgb(110, 210, 255), rgb(245, 253, 255), SMOKE, -1.5, 0 },
		Plasma = { rgb(30, 255, 160), rgb(220, 255, 240), FIRE, 2, 3 },
	}
	local energy, energyOn, energySize = energies.Flame, false, 1
	local energyFolder = new("Folder", { Name = "Hands" }, nil)

	local hands = {}
	for _, names in ipairs({ { "LeftHand", "Left Arm" }, { "RightHand", "Right Arm" } }) do
		local anchor = ghost(Vector3.new(0.5, 0.5, 0.5), Color3.new(), Enum.Material.SmoothPlastic, 1, energyFolder)
		local function emitter(props)
			local e = new("ParticleEmitter", { LightEmission = 1, LightInfluence = 0, Rotation = NumberRange.new(-180, 180), RotSpeed = NumberRange.new(-120, 120) }, anchor)
			apply(e, props)
			return e
		end
		local a = new("Attachment", { Position = Vector3.new(0, 0.3, 0) }, anchor)
		local b = new("Attachment", { Position = Vector3.new(0, -0.3, 0) }, anchor)
		local hand = {
			names = names,
			anchor = anchor,
			flame = emitter({ Rate = 45, Lifetime = NumberRange.new(0.25, 0.45), LockedToPart = true }),
			motes = emitter({ Rate = 22, Lifetime = NumberRange.new(0.5, 1), Texture = SPARK, SpreadAngle = Vector2.new(180, 180) }),
			trail = new("Trail", { Attachment0 = a, Attachment1 = b, Lifetime = 0.35, LightEmission = 1, Transparency = NumberSequence.new(0.3, 1), WidthScale = NumberSequence.new(1, 0) }, anchor),
			light = new("PointLight", { Range = 9, Brightness = 2 }, anchor),
			core = ghost(Vector3.one, Color3.new(), Enum.Material.Neon, 0.25, energyFolder),
			halo = new("SphereHandleAdornment", { Adornee = anchor, Transparency = 0.75 }, energyFolder),
			rings = {}, orbs = {}, arcs = {},
		}
		new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, hand.core)
		for i = 1, 2 do hand.rings[i] = new("CylinderHandleAdornment", { Adornee = anchor, Height = 0.03, Angle = 290, Transparency = 0.15 }, energyFolder) end
		for i = 1, 3 do
			hand.orbs[i] = new("SphereHandleAdornment", { Adornee = anchor, Radius = 0.08 }, energyFolder)
		end
		for i = 1, 5 do hand.arcs[i] = new("BoxHandleAdornment", { Adornee = workspace.Terrain, Visible = false }, energyFolder) end
		table.insert(hands, hand)
	end

	local function paintEnergy()
		local main, accent = energy[1], energy[2]
		local shift = ColorSequence.new(accent, main)
		for _, h in ipairs(hands) do
			h.flame.Texture, h.flame.Color = energy[3], shift
			h.flame.Size = NumberSequence.new(0.9 * energySize, 0.1)
			h.flame.Transparency = NumberSequence.new(0.35, 1)
			h.flame.Speed = NumberRange.new(math.abs(energy[4]) * 0.3, math.abs(energy[4]))
			h.flame.EmissionDirection = energy[4] < 0 and Enum.NormalId.Bottom or Enum.NormalId.Top
			h.motes.Color, h.motes.Size = shift, NumberSequence.new(0.22 * energySize, 0)
			h.motes.Speed = NumberRange.new(1, 3)
			h.trail.Color, h.light.Color = shift, main
			h.core.Color, h.halo.Color3 = accent, main
			for i, ring in ipairs(h.rings) do ring.Color3 = i == 1 and main or accent end
			for _, orb in ipairs(h.orbs) do orb.Color3 = accent end
		end
	end
	paintEnergy()

	local energyClock, arcClock = 0, 0
	local rng = Random.new()
	local function moveEnergy(dt, character)
		local grow = FX.ease(FX.p("hands"))
		local energySize = energySize * math.max(grow, 0.02)
		energyClock += dt
		arcClock += dt
		local redraw = arcClock > 0.07
		if redraw then arcClock = 0 end
		for n, h in ipairs(hands) do
			local part = findPart(character, h.names)
			if not part then continue end
			-- R6 has no hands, so use the bottom of the arm.
			local cf = part.CFrame * CFrame.new(0, part.Name:match("Arm") and -part.Size.Y / 2 + 0.2 or -0.1, 0)
			h.anchor.CFrame = CFrame.new(cf.Position)
			local lit = FX.on("hands")
			h.flame.Enabled, h.motes.Enabled, h.trail.Enabled = lit, lit, lit
			h.light.Brightness = 2 * FX.p("hands")
			local pulse = 1 + math.sin(energyClock * 9 + n) * 0.08
			h.core.CFrame = h.anchor.CFrame
			h.core.Size = Vector3.one * 0.45 * energySize * pulse
			h.halo.Radius = 0.48 * energySize * pulse
			for i, ring in ipairs(h.rings) do
				local turn = energyClock * (i == 1 and 4 or -5.5) + n
				ring.CFrame = CFrame.Angles(turn * 0.6 + i, turn, i * 0.9)
				ring.Radius = (0.55 + i * 0.12) * energySize
				ring.InnerRadius = ring.Radius - 0.045
			end
			for i, orb in ipairs(h.orbs) do
				local angle = energyClock * 5 + i * math.pi * 2 / 3
				orb.CFrame = CFrame.new(Vector3.new(math.cos(angle), math.sin(angle * 0.7 + i) * 0.5, math.sin(angle)) * 0.75 * energySize)
			end
			if redraw then
				for i, arc in ipairs(h.arcs) do
					arc.Visible = i <= energy[5]
					if not arc.Visible then continue end
					local from = cf.Position + rng:NextUnitVector() * 0.2 * energySize
					local to = cf.Position + rng:NextUnitVector() * rng:NextNumber(0.6, 1.2) * energySize
					arc.CFrame = CFrame.lookAt((from + to) / 2, to)
					arc.Size = Vector3.new(0.035, 0.035, (to - from).Magnitude)
					arc.Color3 = i % 2 == 0 and energy[1] or energy[2]
				end
			end
		end
	end

	heading("ENERGY HANDS")
	toggle(avatarPage, "Energy hands", function(on) FX.set("hands", on) end)
	cycle(avatarPage, "Energy style", { "Flame", "Electric", "Void", "Frost", "Plasma" }, function(name) energy, state.energyName = energies[name], name; paintEnergy() end)
	slider(avatarPage, "Energy size", 0.5, 2, energySize, function(value) energySize = value; paintEnergy() end)

	-- Capes: 10 x 16 pixel art, like a Minecraft cape ---------------------------
	local PX = 0.165
	local capes = { -- palette, then 16 rows of 10 pixels
		Emerald = { { a = rgb(16, 84, 58), b = rgb(30, 130, 84), c = rgb(70, 220, 130), d = rgb(190, 255, 215) }, {
			"bbbbbbbbbb", "baaaaaaaab", "baaaaaaaab", "baaaccaaab", "baacddcaab", "bacddccaab", "bacdccccab", "baccccccab",
			"baaccccaab", "baaaccaaab", "baaaaaaaab", "baaaaaaaab", "baabaabaab", "baaaaaaaab", "baaaaaaaab", "bbbbbbbbbb" } },
		Sunset = { { a = rgb(55, 30, 90), b = rgb(135, 50, 110), c = rgb(225, 85, 80), d = rgb(255, 165, 60), e = rgb(255, 230, 120), f = rgb(30, 18, 45) }, {
			"aaaaaaaaaa", "aaaaaaaaaa", "aaaaaaaaaa", "bbbbbbbbbb", "bbbbbbbbbb", "cccceecccc", "ccceeeeccc", "cceeeeeecc",
			"ddeeeeeedd", "dddddddddd", "ffffffffff", "fdddffdddf", "ffffffffff", "ffdddddfff", "ffffffffff", "ffffffffff" } },
		Galaxy = { { a = rgb(14, 12, 40), b = rgb(52, 30, 100), c = rgb(115, 60, 170), w = rgb(240, 240, 255) }, {
			"aaaaaaaaaa", "awaaaaaaaa", "aaaaaabbaa", "aaaaabbbaw", "aaaabbcbaa", "aaabbccbaa", "aabbccbbaa", "abbcwcbaaa",
			"abcccbbaaa", "abccbbaaaa", "abbbbaaawa", "aabbaaaaaa", "aaaaaaaaaa", "awaaaawaaa", "aaaaaaaaaa", "aaaaaaaaaa" } },
		Blade = { { a = rgb(120, 22, 30), b = rgb(80, 12, 20), s = rgb(215, 222, 235), g = rgb(240, 185, 60), h = rgb(95, 60, 35) }, {
			"bbbbbbbbbb", "baaaaaaaab", "baaaasaaab", "baaassaaab", "baaassaaab", "baaassaaab", "baaassaaab", "baaassaaab",
			"baaassaaab", "baaassaaab", "baggggggab", "baaahhaaab", "baaahhaaab", "baaaggaaab", "baaaaaaaab", "bbbbbbbbbb" } },
		Moonlight = { { a = rgb(12, 18, 42), b = rgb(24, 36, 74), m = rgb(235, 238, 215), s = rgb(160, 195, 255), t = rgb(5, 8, 20) }, {
			"aaaaaaaaaa", "asaaaaaasa", "aaammmaaaa", "aammmaaaaa", "ammmaaaasa", "ammmaaaaaa", "ammmaaaaaa", "aammmaaaaa",
			"aaammmaaaa", "bbbbbbbbbb", "bbsbbbbbbb", "bbbbbtbbbb", "btbbtttbbb", "tttbtttbtb", "tttttttttt", "tttttttttt" } },
		Sakura = { { a = rgb(250, 225, 232), b = rgb(240, 200, 214), p = rgb(232, 105, 150), l = rgb(255, 165, 195), y = rgb(255, 215, 110), w = rgb(88, 54, 48) }, {
			"wwwaaaaaaa", "aawwwalaaa", "alaawwaaaa", "lylaawaapa", "alaawwalyl", "aaapwaaala", "aalylwaaaa", "aaalawwaaa",
			"aaaaaawaaa", "apaaaaaaaa", "aaaalaaapa", "aaaaaaaaaa", "bbpbbbblbb", "bbbbbpbbbb", "blbbbbbbpb", "bbbbbbbbbb" } },
		Bolt = { { a = rgb(22, 24, 34), b = rgb(45, 50, 70), y = rgb(255, 215, 40), w = rgb(255, 248, 180) }, {
			"bbbbbbbbbb", "baaaaaaaab", "baaaaayyab", "baaaayyaab", "baaayywaab", "baayywaaab", "bayyyyyaab", "baaaayyaab",
			"baaayyaaab", "baayyaaaab", "baayaaaaab", "bayaaaaaab", "baaaaaaaab", "baaaaaaaab", "baaaaaaaab", "bbbbbbbbbb" } },
	}
	local capeModel = new("Model", { Name = "Cape" }, nil)
	local capeParts, capeOffsets, capeCFrames = {}, {}, {}
	local function buildCape(name)
		STYLE.cape = name
		capeModel:ClearAllChildren()
		table.clear(capeParts); table.clear(capeOffsets); table.clear(capeCFrames)
		local palette, rows = capes[name][1], capes[name][2]
		for r, line in ipairs(rows) do
			local start = 1
			for c = 1, #line do
				-- Neighbouring pixels of one colour share a part.
				local key = line:sub(c, c)
				if line:sub(c + 1, c + 1) == key then continue end
				local width = c - start + 1
				table.insert(capeParts, ghost(Vector3.new(width * PX, PX, PX * 0.6), palette[key], Enum.Material.SmoothPlastic, 0, capeModel))
				table.insert(capeOffsets, CFrame.new(((start + c) / 2 - 5.5) * PX, -(r - 0.5) * PX, 0))
				start = c + 1
			end
		end
	end
	buildCape("Emerald")

	local capeOn, capeAngle, capeClock = false, 0.1, 0
	local function moveCape(dt, character, rootPart)
		local torso = findPart(character, { "UpperTorso", "Torso" })
		local head = character:FindFirstChild("Head")
		local firstPerson = head and (workspace.CurrentCamera.CFrame.Position - head.Position).Magnitude < 1.5
		capeModel.Parent = (FX.p("cape") > 0 and torso and not firstPerson) and worldFx or nil
		if not capeModel.Parent then return end
		capeClock += dt
		local velocity = rootPart.AssemblyLinearVelocity
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		local goal = 0.1 + math.min(speed / 16, 1) * 0.9 + math.clamp(-velocity.Y / 80, 0, 0.6)
		capeAngle += (goal - capeAngle) * math.min(dt * 7, 1)
		local flutter = math.sin(capeClock * (3 + speed * 0.5)) * (0.02 + math.min(speed, 24) * 0.003)
		local top = torso.CFrame * CFrame.new(0, torso.Size.Y / 2, torso.Size.Z / 2 + 0.1) * CFrame.Angles(-(capeAngle + flutter), 0, 0)
		for i, offset in ipairs(capeOffsets) do capeCFrames[i] = top * offset end
		FX.shape("cape", capeParts, capeCFrames, top)
		workspace:BulkMoveTo(capeParts, capeCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	heading("CAPE")
	toggle(avatarPage, "Cape", function(on) FX.set("cape", on) end)
	cycle(avatarPage, "Cape design", { "Emerald", "Sunset", "Galaxy", "Blade", "Bolt", "Moonlight", "Sakura" }, buildCape)

	local since = 0
	connect(RunService.RenderStepped, function(dt)
		since += dt
		if since > 0.5 then since = 0; paintBody() end -- catches respawns and late-loading parts
		local character = (state.voidBody or player.Character)
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		energyFolder.Parent = (FX.p("hands") > 0 and rootPart) and worldFx or nil
		if not rootPart then capeModel.Parent = nil; return end
		if FX.p("hands") > 0 then moveEnergy(dt, character) end
		moveCape(dt, character, rootPart)
	end)
end

-- Head cosmetics: horns, halos and ears ---------------------------------------
do
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local V = Vector3.new

	-- A set is one model plus each part's offset from the top of the head.
	local function newSet(name)
		return { model = new("Model", { Name = name }, nil), parts = {}, offsets = {}, frames = {}, on = false }
	end
	local function add(set, size, offset, color, material, transparency, shape)
		local p = new(shape == "Wedge" and "WedgePart" or "Part", {
			Size = size, Color = color, Material = material or M.SmoothPlastic, Transparency = transparency or 0,
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		}, set.model)
		if shape == "Oval" then new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p) end
		table.insert(set.parts, p)
		table.insert(set.offsets, offset)
		return p
	end
	local function clear(set)
		set.model:ClearAllChildren()
		table.clear(set.parts); table.clear(set.offsets); table.clear(set.frames)
	end

	local function bezier(a, b, c, d, t)
		local u = 1 - t
		return a * u ^ 3 + b * (3 * u * u * t) + c * (3 * u * t * t) + d * t ^ 3
	end
	-- Overlapping stretched spheres give a smooth, tapered curve. Ridges add growth rings.
	local function curve(set, p, r0, r1, c0, c1, material, ridges, steps)
		steps = steps or 20
		for i = 0, steps - 1 do
			local t0, t1 = i / steps, (i + 1) / steps
			local a, b = bezier(p[1], p[2], p[3], p[4], t0), bezier(p[1], p[2], p[3], p[4], t1)
			local d = r0 + (r1 - r0) * t0
			local cf = CFrame.lookAt((a + b) / 2, b)
			local color = c0:Lerp(c1, t0)
			add(set, V(d, d, (b - a).Magnitude * 2.2), cf, color, material, 0, "Oval")
			if ridges and i % 2 == 0 and t0 < 0.7 then
				add(set, V(d * 1.09, d * 1.09, d * 0.22), cf, color:Lerp(Color3.new(), 0.3), material, 0, "Oval")
			end
		end
	end

	-- Horns ---------------------------------------------------------------------
	local horns = newSet("Horns")
	local hornStyles = {
		Demon = function(s)
			curve(horns, { V(s * 0.3, -0.12, -0.25), V(s * 0.62, 0.12, -0.34), V(s * 0.7, 0.55, -0.22), V(s * 0.45, 0.82, -0.12) },
				0.24, 0.025, rgb(70, 8, 12), rgb(18, 12, 14), M.SmoothPlastic, true)
		end,
		Ram = function(s)
			local previous = { V(s * 0.3, -0.02, -0.15), V(s * 0.55, 0.42, 0.05), V(s * 0.75, 0.25, 0.55), V(s * 0.72, -0.2, 0.42) }
			curve(horns, previous, 0.3, 0.17, rgb(105, 86, 62), rgb(160, 138, 102), M.Slate, true)
			curve(horns, { previous[4], V(s * 0.69, -0.62, 0.3), V(s * 0.78, -0.55, -0.25), V(s * 0.95, -0.28, -0.22) },
				0.17, 0.03, rgb(160, 138, 102), rgb(215, 200, 165), M.Slate, true)
		end,
		Dragon = function(s)
			curve(horns, { V(s * 0.28, -0.08, -0.2), V(s * 0.45, 0.35, 0.1), V(s * 0.55, 0.45, 0.65), V(s * 0.62, 0.72, 1.05) },
				0.25, 0.02, rgb(38, 40, 48), rgb(190, 180, 160), M.Slate, true)
			curve(horns, { V(s * 0.45, -0.25, -0.05), V(s * 0.65, -0.1, 0.15), V(s * 0.75, -0.05, 0.4), V(s * 0.85, 0.12, 0.6) },
				0.13, 0.015, rgb(38, 40, 48), rgb(190, 180, 160), M.Slate, false, 12)
		end,
		Antlers = function(s)
			local dark, pale = rgb(92, 62, 38), rgb(190, 162, 122)
			local main = { V(s * 0.25, -0.05, -0.05), V(s * 0.55, 0.45, 0), V(s * 0.95, 0.65, 0.15), V(s * 0.85, 1.3, -0.05) }
			curve(horns, main, 0.13, 0.03, dark, pale, M.Wood, false, 24)
			for _, tine in ipairs({ { 0.28, V(s * 0.02, 0.3, -0.3) }, { 0.52, V(s * 0.08, 0.45, -0.12) }, { 0.7, V(s * 0.4, 0.22, 0.12) } }) do
				local from = bezier(main[1], main[2], main[3], main[4], tine[1])
				local tip = from + tine[2]
				curve(horns, { from, from:Lerp(tip, 0.4) + V(s * 0.08, 0, 0), tip - V(0, 0.12, 0), tip }, 0.08, 0.018, dark:Lerp(pale, 0.4), pale, M.Wood, false, 12)
			end
		end,
	}
	local function buildHorns(name)
		STYLE.Horns = name
		clear(horns)
		if name == "Unicorn" then
			local from, to = V(0, -0.02, -0.38), V(0, 0.95, -0.68)
			local axis = CFrame.lookAt(from, to)
			for i = 0, 23 do
				local t = i / 24
				local d = 0.19 * (1 - t) + 0.02
				local at = axis * CFrame.new(0, 0, -(to - from).Magnitude * t) * CFrame.Angles(0, 0, i * 0.7)
				add(horns, V(d, d * 0.8, 0.11), at, rgb(255, 250, 240):Lerp(rgb(255, 205, 230), t), M.Glass, 0.05, "Oval")
				add(horns, V(0.025, 0.025, 0.07), at * CFrame.new(d / 2, 0, 0), rgb(255, 215, 120), M.Metal, 0, "Oval")
			end
			return
		end
		for _, s in ipairs({ -1, 1 }) do hornStyles[name](s) end
	end
	buildHorns("Demon")

	-- Halos ---------------------------------------------------------------------
	-- Parts are built around the halo's own centre and belong to a group. Each group
	-- moves as one rigid piece, so rings never come apart.
	local halo = newSet("Halo")
	halo.groups, halo.motions, halo.current = {}, {}, {}
	local rainbow = {}
	local A, C, sin, cos, TAU = CFrame.Angles, CFrame.new, math.sin, math.cos, math.pi * 2

	local function piece(group, size, offset, color, material, transparency, shape)
		local p = add(halo, size, offset, color, material, transparency, shape ~= "Cyl" and shape or nil)
		if shape == "Cyl" then p.Shape = Enum.PartType.Cylinder; p.Size = size end
		table.insert(halo.groups, group)
		return p
	end
	-- Short straight cylinders joined end to end read as one clean tube.
	local function arc(group, radius, thickness, color, material, from, to, count, each)
		local step = (to - from) / count
		local length = 2 * radius * sin(step / 2) + thickness * 0.15
		for i = 0, count - 1 do
			local at = A(0, from + (i + 0.5) * step, 0) * C(0, 0, -radius)
			local p = piece(group, V(length, thickness, thickness), at, color, material, 0, "Cyl")
			if each then each(p, i / count) end
		end
	end
	local function ring(group, radius, thickness, color, material, count, each)
		arc(group, radius, thickness, color, material or M.Neon, 0, TAU, count or 72, each)
	end
	local function spoke(angle, radius, y) return A(0, angle, 0) * C(0, y or 0, -radius) end

	local haloStyles = {
		Angel = function(m)
			local gold, pale = rgb(255, 196, 70), rgb(255, 244, 200)
			m[1] = function(t) return A(sin(t * 1.3) * 0.07, 0, cos(t * 1.3) * 0.07) end
			m[2] = function(t) return m[1](t) * A(0, t * 0.5, 0) end
			m[3] = function(t) return m[1](t) * A(0, -t * 1.6, 0) end
			ring(1, 0.62, 0.075, gold)
			ring(1, 0.53, 0.022, pale)
			for i = 0, 15 do -- sun rays
				local long = i % 2 == 0
				local length = long and 0.2 or 0.1
				piece(2, V(0.028, 0.02, length), spoke(i * TAU / 16, 0.68 + length / 2), long and pale or gold, M.Neon, 0, "Oval")
			end
			for i = 0, 2 do
				piece(3, V(0.065, 0.065, 0.065), spoke(i * TAU / 3, 0.62, 0.075), rgb(255, 255, 255), M.Neon, 0, "Oval")
			end
			for i = 0, 31 do -- fine outer circle of light
				local size = i % 4 == 0 and 0.038 or 0.02
				piece(3, V(size, size, size), spoke(i * TAU / 32, 0.95), pale, M.Neon, 0, "Oval")
			end
			return rgb(255, 215, 130)
		end,
		Celestial = function(m)
			local ice, violet, white = rgb(175, 228, 255), rgb(190, 145, 255), rgb(255, 255, 255)
			-- two rings precessing like a gyroscope, inside an orbit of stars
			m[1] = function(t) return A(0, t * 0.9, 0) * A(0.28, 0, 0) end
			m[2] = function(t) return A(0, -t * 1.3, 0) * A(0.42, 0, 0) end
			m[3] = function(t) return C(0, sin(t * 2) * 0.03, 0) * A(0, t * 0.4, 0) end
			ring(1, 0.64, 0.045, ice)
			ring(2, 0.5, 0.032, violet)
			piece(1, V(0.085, 0.085, 0.085), spoke(0, 0.64), white, M.Neon, 0, "Oval")
			piece(2, V(0.07, 0.07, 0.07), spoke(math.pi, 0.5), white, M.Neon, 0, "Oval")
			for i = 0, 7 do
				local at = spoke(i * TAU / 8, 0.84)
				if i % 2 == 0 then -- four-point star
					piece(3, V(0.026, 0.24, 0.026), at, white, M.Neon, 0, "Oval")
					piece(3, V(0.16, 0.026, 0.026), at, white, M.Neon, 0, "Oval")
					piece(3, V(0.055, 0.055, 0.055), at, ice, M.Neon, 0, "Oval")
				else
					piece(3, V(0.04, 0.04, 0.04), at, violet, M.Neon, 0, "Oval")
				end
			end
			m[4] = function(t) return A(0, t * 2.4, 0.16) end
			for c = 0, 2 do -- comets with fading tails
				for k = 0, 7 do
					local size = 0.06 * (1 - k / 9)
					piece(4, V(size, size, size), spoke(c * TAU / 3 - k * 0.075, 0.73), ice:Lerp(violet, k / 7), M.Neon, k * 0.09, "Oval")
				end
			end
			return rgb(170, 200, 255)
		end,
		Fallen = function(m)
			local iron, red = rgb(28, 20, 26), rgb(255, 30, 50)
			local arcs = { { 0.1, 2.35, 0 }, { 2.6, 4.2, -0.06 }, { 4.45, 6.05, 0.035 } } -- a shattered ring
			for g, span in ipairs(arcs) do
				local from, to, drop = span[1], span[2], span[3]
				local middle = (from + to) / 2
				local out = A(0, middle, 0).LookVector
				m[g] = function(t)
					local drift = 0.025 + sin(t * 1.1 + g * 2) * 0.02
					return A(0.1, 0, 0.14) * C(out * drift + V(0, drop + sin(t * 1.7 + g * 2.1) * 0.025, 0))
				end
				local count = math.ceil((to - from) * 12)
				arc(g, 0.62, 0.085, iron, M.Metal, from, to, count)
				arc(g, 0.55, 0.026, red, M.Neon, from, to, count)
				for k = 1, 3 do -- thorns, pointing up and out
					local at = spoke(from + (to - from) * k / 4, 0.65, 0.07) * A(-0.6, 0, 0)
					local height = k == 2 and 0.3 or 0.17
					piece(g, V(0.05, height, 0.05), at * C(0, height * 0.3, 0), iron, M.Metal, 0, "Oval")
				end
				for _, a in ipairs({ from, to }) do -- glowing broken ends
					piece(g, V(0.07, 0.07, 0.07), spoke(a, 0.62), red, M.Neon, 0, "Oval")
				end
			end
			m[4] = function(t) return A(0, -t * 0.7, 0) * C(0, sin(t * 2.3) * 0.04, 0) end
			for i = 0, 8 do -- splinters circling below the break
				local at = spoke(i * TAU / 9, 0.72 + (i % 3) * 0.07, -0.08 - (i % 2) * 0.08) * A(i * 1.3, i * 0.7, i * 2.1)
				piece(4, V(0.035, 0.11 + (i % 3) * 0.03, 0.035), at, i % 3 == 0 and red or iron, i % 3 == 0 and M.Neon or M.Metal, 0, "Oval")
			end
			return red
		end,
		Rainbow = function(m)
			m[1] = function(t) return A(sin(t * 1.6) * 0.1, 0, cos(t * 1.6) * 0.1) end
			m[2] = function(t) return A(sin(t * 1.6 + 1.2) * 0.14, 0, cos(t * 1.6 + 1.2) * 0.14) end
			local function paint(shift, saturation)
				return function(p, around) table.insert(rainbow, { p, around + shift, saturation }) end
			end
			ring(1, 0.64, 0.08, rgb(255, 255, 255), M.Neon, 90, paint(0, 0.7))
			ring(2, 0.52, 0.028, rgb(255, 255, 255), M.Neon, 64, paint(0.5, 0.45))
			m[3] = function(t) return A(0, t * 1.1, 0) end
			for i = 0, 7 do -- prisms in orbit
				local gem = piece(3, V(0.06, 0.15, 0.06), spoke(i * TAU / 8, 0.83), rgb(255, 255, 255), M.Neon, 0, "Oval")
				paint(0, 0.6)(gem, i / 8)
			end
			return rgb(255, 255, 255)
		end,
	}

	local function buildHalo(name)
		STYLE.Halo = name
		clear(halo)
		table.clear(rainbow)
		table.clear(halo.groups)
		table.clear(halo.motions)
		table.clear(halo.current)
		local light = haloStyles[name](halo.motions)
		local anchor = piece(1, V(1.2, 0.05, 1.2), CFrame.identity, light, M.SmoothPlastic, 1)
		new("PointLight", { Color = light, Range = 7, Brightness = 0.7 }, anchor)
		local embers = name == "Fallen"
		new("ParticleEmitter", {
			Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(light), Rate = embers and 9 or 5,
			Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(0.05, 0.2), LightEmission = 1,
			Acceleration = V(0, embers and -1.5 or 0.25, 0),
			Size = NumberSequence.new(0.11, 0), SpreadAngle = Vector2.new(180, 180),
		}, anchor)
		FX.replay("Halo")
	end
	buildHalo("Angel")

	-- Ears ----------------------------------------------------------------------
	local ears = newSet("Ears")
	-- Two wedges back to back make a crisp triangle.
	local function triangle(cf, width, height, depth, color, material)
		for _, side in ipairs({ -1, 1 }) do
			add(ears, V(depth, height, width / 2), cf * CFrame.new(side * width / 4, height / 2, 0) * CFrame.Angles(0, math.rad(-90 * side), 0), color, material, 0, "Wedge")
		end
	end
	local function buildEars(name)
		STYLE.Ears = name
		clear(ears)
		for _, s in ipairs({ -1, 1 }) do
			local base = CFrame.new(s * 0.36, -0.13, -0.05) * CFrame.Angles(0, -s * 0.18, -s * 0.32)
			if name == "Bunny" then
				local white, pink = rgb(244, 240, 236), rgb(240, 165, 180)
				local root = CFrame.new(s * 0.24, -0.08, 0) * CFrame.Angles(0.08, 0, -s * 0.16)
				add(ears, V(0.32, 0.8, 0.17), root * CFrame.new(0, 0.38, 0), white, M.Fabric, 0, "Oval")
				add(ears, V(0.17, 0.58, 0.05), root * CFrame.new(0, 0.38, -0.075), pink, M.Fabric, 0, "Oval")
				local bent = root * CFrame.new(0, 0.7, 0) * CFrame.Angles(s > 0 and -0.9 or -0.1, 0, 0)
				add(ears, V(0.27, 0.6, 0.14), bent * CFrame.new(0, 0.23, 0), white, M.Fabric, 0, "Oval")
				add(ears, V(0.13, 0.4, 0.05), bent * CFrame.new(0, 0.2, -0.06), pink, M.Fabric, 0, "Oval")
			else
				local fox = name == "Fox"
				local fur = fox and rgb(212, 100, 30) or rgb(32, 30, 34)
				local inner = fox and rgb(250, 232, 212) or rgb(232, 145, 165)
				local width, height = 0.46, fox and 0.66 or 0.48
				triangle(base, width, height, 0.13, fur, M.Fabric)
				triangle(base * CFrame.new(0, 0.05, -0.065), width * 0.62, height * 0.68, 0.03, inner, M.Fabric)
				if fox then triangle(base * CFrame.new(0, height * 0.66, 0), width * 0.36, height * 0.36, 0.15, rgb(35, 22, 18), M.Fabric) end
				for i = -1, 1 do -- tufts
					add(ears, V(0.045, 0.2, 0.04), base * CFrame.new(i * 0.07, 0.12, -0.09) * CFrame.Angles(0, 0, -i * 0.45), rgb(255, 246, 236), M.Fabric, 0, "Oval")
				end
			end
		end
	end
	buildEars("Cat")

	local haloHeight = 0

	-- Equip sequences. p runs 0 to 1 and every piece is exactly in place at 1.
	local function out3(t) return 1 - (1 - t) ^ 3 end
	local function span(p, delay, length) return math.clamp((p - delay) / length, 0, 1) end
	local intros = {
		Angel = function(p, loc, g, around, i) -- falls from heaven, draws itself, then bursts into rays
			if g == 2 then
				local q = FX.ease(span(p, 0.62 + around * 0.22, 0.16))
				return loc.Rotation + loc.Position * (0.65 + 0.35 * q), q, q > 0 and 1 or 0
			elseif g == 3 then
				local t = out3(span(p, 0.35, 0.65))
				return A(0, (1 - t) * 9, 0) * (loc.Rotation + loc.Position * (1 + (1 - t) * 1.6)), 1, span(p, 0.35 + around * 0.2, 0.1)
			end
			local fall = out3(span(p, 0, 0.62))
			local flash = math.max(0, 1 - math.abs(p - 0.66) / 0.12)
			return C(0, (1 - fall) * 2.8, 0) * loc, 1 + flash * 0.9, span(p, math.abs(around - 0.5) * 0.8, 0.1)
		end,
		Celestial = function(p, loc, g, around) -- stars streak in, then the gyroscope spins up
			if g >= 3 then
				local delay = around * 0.3
				local q = out3(span(p, delay, 0.45))
				local from = loc.Position * (1 + (1 - q) * 3.5) + V(0, math.sin(around * 17) * (1 - q) * 1.8, 0)
				return A(0, (1 - q) * 2.5, 0) * (loc.Rotation + from), 1 + (1 - q) * 1.4, span(p, delay, 0.05)
			end
			local delay = g == 1 and 0.4 or 0.52
			local left = 1 - out3(span(p, delay, 1 - delay))
			local way = g == 1 and 1 or -1
			return A(left * 5 * way, 0, left * 3) * loc, 1, span(p, delay + around * 0.18, 0.06)
		end,
		Fallen = function(p, loc, g, around, i) -- shards rise tumbling and slam back together
			local a, b, c = (i * 0.618) % 1, (i * 0.371) % 1, (i * 0.733) % 1
			local delay = ((g - 1) % 3) * 0.1
			local t = span(p, delay + a * 0.08, 0.66 - delay * 0.5) ^ 3
			local left = 1 - t
			local away = V((a - 0.5) * 2.4, -1.4 - b * 1.2, (c - 0.5) * 2.4) * left
			local hit = span(p, 0.82, 0.18)
			local jolt = math.sin(hit * math.pi * 4) * (1 - hit) * 0.09
			return C(away + V(0, jolt, 0)) * loc * A(left * 9 * a, left * 6, left * 7 * (b - 0.5)), 1, span(p, delay, 0.1)
		end,
		Rainbow = function(p, loc, g, around) -- ripples open from one point with a springy spin
			local t = span(p, (g - 1) * 0.12, 0.76)
			local spring = t >= 1 and 1 or 1 - math.exp(-6 * t) * math.cos(14 * t)
			local left = 1 - t
			local turned = A(0, left * left * 12, 0) * (loc.Rotation + loc.Position * math.max(spring, 0))
			return C(0, -left * 0.6, 0) * turned, 1 + left * 1.6, math.min(t * 5, 1)
		end,
	}
	function FX.haloIntro(p, loc, i)
		local home = halo.offsets[i].Position
		local around = (math.atan2(home.X, home.Z) / TAU) % 1
		return intros[STYLE.Halo](p, loc, halo.groups[i], around, i)
	end

	local burstToken = 0
	function FX.haloBurst(on, ball, shockwave, spawnFx)
		burstToken += 1
		local token, style = burstToken, STYLE.Halo
		local flat = A(math.rad(90), 0, 0)
		local function centre()
			local character = state.voidBody or player.Character
			local head = character and character:FindFirstChild("Head")
			return head and head.CFrame * C(0, head.Size.Y / 2 + 0.58 + haloHeight, 0)
		end
		local function later(seconds, fn)
			task.delay(seconds, function()
				local at = token == burstToken and FX.on("Halo") and centre()
				if at then fn(at) end
			end)
		end
		local function scatter(n) return V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * n end
		local function sparks(at, count, from, to, colorA, colorB, duration, fall)
			for i = 1, count do
				local turn = at * A(0, i / count * TAU, 0)
				ball(turn * C(0, 0, -from), turn * C(0, -(fall or 0) * math.random(), -to), 0.05, i % 2 == 0 and colorA or colorB, duration)
			end
		end
		local start = centre()
		if not start then return end
		if not on then
			shockwave(start * flat, 0.9, 0.05, rgb(255, 255, 255), 0.45)
			return
		end

		if style == "Angel" then
			local gold, pale = rgb(255, 205, 90), rgb(255, 246, 210)
			for i, width in ipairs({ 0.62, 0.2 }) do -- shaft of light
				spawnFx("CylinderHandleAdornment", { CFrame = start * C(0, 3.5, 0) * flat, Radius = width, Height = 7, Color3 = pale, Transparency = 0.6 + i * 0.1 },
					{ Radius = 0.02, Transparency = 1 }, 1.3)
			end
			later(1.15, function(at)
				shockwave(at * flat, 0.65, 2.2, gold, 0.7)
				shockwave(at * flat, 0.6, 1.4, pale, 0.45)
				sparks(at, 20, 0.65, 1.7, gold, pale, 0.8, 0.5)
				SFX.play("chime", 0.45)
			end)
		elseif style == "Celestial" then
			local ice, violet = rgb(175, 228, 255), rgb(190, 145, 255)
			SFX.play("sky", 0.35, 1.4)
			for i = 1, 30 do -- stardust drawn inwards
				local from = start * C(scatter(5))
				ball(from, start * A(0, i / 30 * TAU, 0) * C(0, 0, -0.64), 0.04, i % 2 == 0 and ice or violet, 0.6 + math.random() * 0.6)
			end
			later(1.35, function(at)
				shockwave(at * flat, 0.2, 1.5, ice, 0.6)
				shockwave(at * A(0, 0, 0.5) * flat, 0.2, 1.2, violet, 0.6)
				SFX.play("chime", 0.4, 1.3)
			end)
		elseif style == "Fallen" then
			local red, dark = rgb(255, 30, 50), rgb(70, 8, 16)
			SFX.play("suck", 0.3, 1.2)
			shockwave(start * C(0, -1.6, 0) * flat, 1.6, 0.3, red, 1.2)
			later(1.48, function(at)
				shockwave(at * flat, 0.6, 2.4, red, 0.55)
				sparks(at, 24, 0.6, 1.6, red, dark, 0.9, 1.8)
				SFX.play("boom", 0.45, 1.5)
			end)
		else
			SFX.play("unfold", 0.45, 1.3)
			for k = 0, 4 do
				later(k * 0.12, function(at) shockwave(at * flat, 0.1, 1.9 - k * 0.15, Color3.fromHSV(k / 5, 0.7, 1), 0.6) end)
			end
			later(0.55, function(at)
				for i = 1, 30 do
					ball(at, at * C(scatter(3.4)), 0.055, Color3.fromHSV(i / 30, 0.65, 1), 0.9)
				end
				SFX.play("chime", 0.35, 1.5)
			end)
		end
	end

	label(avatarPage, "HEAD", 12, Theme.SubText, Enum.FontWeight.Bold, { Size = UDim2.new(1, 0, 0, 18), LayoutOrder = nextOrder(avatarPage) })
	toggle(avatarPage, "Horns", function(v) FX.set("Horns", v) end)
	cycle(avatarPage, "Horn style", { "Demon", "Ram", "Dragon", "Antlers", "Unicorn" }, buildHorns)
	toggle(avatarPage, "Halo", function(v) FX.set("Halo", v) end)
	cycle(avatarPage, "Halo style", { "Angel", "Celestial", "Fallen", "Rainbow" }, buildHalo)
	slider(avatarPage, "Halo height", -0.3, 1, 0, function(v) haloHeight = v end)
	toggle(avatarPage, "Animal ears", function(v) FX.set("Ears", v) end)
	cycle(avatarPage, "Ear style", { "Cat", "Fox", "Bunny" }, buildEars)

	local function place(set, head, base)
		local key = set.model.Name
		set.model.Parent = (FX.p(key) > 0 and head) and worldFx or nil
		if not set.model.Parent then return end
		if set.motions then
			local t = os.clock()
			for group, motion in pairs(set.motions) do set.current[group] = motion(t) end
			for i, offset in ipairs(set.offsets) do set.frames[i] = base * set.current[set.groups[i]] * offset end
		else
			for i, offset in ipairs(set.offsets) do set.frames[i] = base * offset end
		end
		FX.shape(key, set.parts, set.frames, base)
		workspace:BulkMoveTo(set.parts, set.frames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	local clock = 0
	connect(RunService.RenderStepped, function(dt)
		clock += dt
		local character = state.voidBody or player.Character
		local head = character and character:FindFirstChild("Head")
		-- Hidden in first person so nothing blocks the view.
		if head and (workspace.CurrentCamera.CFrame.Position - head.Position).Magnitude < 1.5 then head = nil end
		local top = head and head.CFrame * CFrame.new(0, head.Size.Y / 2, 0)
		place(horns, head, top)
		place(ears, head, top)
		place(halo, head, head and top * CFrame.new(0, 0.58 + haloHeight + math.sin(clock * 2) * 0.05, 0))
		for _, r in ipairs(rainbow) do r[1].Color = Color3.fromHSV((r[2] + clock * 0.2 + (1 - FX.p("Halo")) * 2) % 1, r[3], 1) end
	end)
end

-- Fake Headless and Korblox-style leg -----------------------------------------
do
	local rgb = Color3.fromRGB
	local hidden, faces = {}, {}

	-- LocalTransparencyModifier only affects what this player sees, and does not
	-- clash with Body recolor, which changes Transparency.
	local function hide(part, amount)
		hidden[part] = true
		part.LocalTransparencyModifier = amount
	end
	local function show(match)
		for part in pairs(hidden) do
			if match(part) then part.LocalTransparencyModifier = 0; hidden[part] = nil end
		end
	end
	local function isHead(part) return part.Name == "Head" end
	local function showFaces()
		for decal, head in pairs(faces) do pcall(function() decal.Parent = head end) end
		table.clear(faces)
	end

	-- A thin tapered spike under the hip: dark at the top, teal towards a pale tip.
	local model = new("Model", { Name = "KorbloxSpike" }, nil)
	local dark, teal, pale = rgb(32, 24, 22), rgb(30, 130, 135), rgb(130, 205, 225)
	local SLICES, pieces = 48, {}
	for i = 1, SLICES do
		local t = (i - 0.5) / SLICES -- 0 at the hip, 1 at the point
		local color = t < 0.75 and dark:Lerp(teal, math.clamp((t - 0.3) / 0.45, 0, 1)) or teal:Lerp(pale, (t - 0.75) / 0.25)
		-- narrows gently, then closes to a sharp point over the last stretch
		local width = t < 0.76 and 1 - t * 0.45 or 0.66 * (1 - t) / 0.24
		local p = new("Part", {
			Shape = Enum.PartType.Cylinder, Color = color, Material = Enum.Material.SmoothPlastic, Anchored = true,
			CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		}, model)
		pieces[i] = { part = p, t = t, width = math.max(width, 0.03) }
	end

	-- Returns the right leg's parts, its hip frame, its width and full length.
	local function rightLeg(character)
		local upper = character:FindFirstChild("RightUpperLeg")
		local lower = character:FindFirstChild("RightLowerLeg")
		local foot = character:FindFirstChild("RightFoot")
		if upper and lower and foot then
			local length = upper.Size.Y + lower.Size.Y + foot.Size.Y
			return { upper, lower, foot }, upper.CFrame * CFrame.new(0, upper.Size.Y / 2, 0), upper.Size.X, length
		end
		local leg = character:FindFirstChild("Right Leg")
		if not leg then return end
		return { leg }, leg.CFrame * CFrame.new(0, leg.Size.Y / 2, 0), leg.Size.X, leg.Size.Y
	end

	local function update()
		local character = state.voidBody or player.Character
		if not character then model.Parent = nil; return end

		local head = character:FindFirstChild("Head")
		local gone, bone = FX.p("headless"), FX.p("korblox")
		if gone > 0 and head then
			hide(head, gone)
			if gone > 0.5 then
				for _, child in ipairs(head:GetChildren()) do
					if child:IsA("Decal") then faces[child] = head; child.Parent = nil end
				end
			else
				showFaces()
			end
		elseif next(faces) or gone == 0 then
			showFaces()
			show(isHead)
		end
		if bone == 0 then show(function(part) return not isHead(part) end) end

		local parts, hip, legWidth, legLength
		if bone > 0 then parts, hip, legWidth, legLength = rightLeg(character) end
		local firstPerson = head and (workspace.CurrentCamera.CFrame.Position - head.Position).Magnitude < 1.5
		model.Parent = (parts and not firstPerson) and worldFx or nil
		if not parts then return end
		for _, part in ipairs(parts) do hide(part, bone) end
		-- Pin the top to the underside of the torso, so it cannot drift off as the
		-- leg swings. Only the angle comes from the leg.
		local torso = character:FindFirstChild("LowerTorso") or character:FindFirstChild("Torso")
		if torso then
			local socket = torso.CFrame:PointToWorldSpace(Vector3.new(torso.Size.X * 0.4, -torso.Size.Y / 2 + 0.08, 0))
			hip = CFrame.new(socket) * hip.Rotation
		end
		local length = legLength * 0.35 * math.max(FX.ease(bone), 0.02)
		hip *= CFrame.Angles(0, 0, math.rad(14)) -- tip leans outward
		for _, p in ipairs(pieces) do
			local diameter = legWidth * 0.22 * p.width
			p.part.Size = Vector3.new(length / SLICES * 1.15, diameter, diameter)
			-- a cylinder's long axis is X, so turn it upright
			p.part.CFrame = hip * CFrame.new(0, -length * p.t, 0) * CFrame.Angles(0, 0, math.rad(90))
			p.part.LocalTransparencyModifier = 1 - bone
		end
	end
	RunService:BindToRenderStep("GlassUI_Fakes", Enum.RenderPriority.Last.Value, update)

	state.restoreFakes = function()
		RunService:UnbindFromRenderStep("GlassUI_Fakes")
		show(function() return true end)
		showFaces()
		model:Destroy()
	end

	label(avatarPage, "FAKE ITEMS", 12, Theme.SubText, Enum.FontWeight.Bold, { Size = UDim2.new(1, 0, 0, 18), LayoutOrder = nextOrder(avatarPage) })
	toggle(avatarPage, "Fake Headless", function(on)
		FX.set("headless", on)
	end)
	toggle(avatarPage, "Fake Korblox leg", function(on)
		FX.set("korblox", on)
	end)
end

-- Character changer (only you see it) -----------------------------------------
do
	local page = pages[7]
	local added, detached, colors = {}, {}, {}
	local current, token = nil, 0

	local function restore()
		for _, obj in ipairs(added) do obj:Destroy() end
		for obj, parent in pairs(detached) do pcall(function() obj.Parent = parent end) end
		for part, color in pairs(colors) do part.Color = color end
		table.clear(added); table.clear(detached); table.clear(colors)
	end

	local function set(obj, parent)
		obj.Parent = parent
		table.insert(added, obj)
	end
	local function remove(obj)
		detached[obj] = obj.Parent
		obj.Parent = nil
	end

	-- Client-side accessories do not weld themselves, so match the attachments.
	local function wear(accessory, character)
		local handle = accessory:FindFirstChild("Handle")
		local mine = handle and handle:FindFirstChildOfClass("Attachment")
		if not mine then return end
		local theirs
		for _, d in ipairs(character:GetDescendants()) do
			if d:IsA("Attachment") and d.Name == mine.Name and d.Parent.Parent == character then theirs = d; break end
		end
		if not theirs then return end
		for _, w in ipairs(handle:GetChildren()) do
			if w:IsA("Weld") then w:Destroy() end
		end
		handle.Anchored, handle.CanCollide, handle.Massless = false, false, true
		handle.CFrame = theirs.WorldCFrame * mine.CFrame:Inverse()
		new("Weld", { Part0 = theirs.Parent, Part1 = handle, C0 = theirs.CFrame, C1 = mine.CFrame }, handle)
		set(accessory, character)
	end

	local function become(username)
		token += 1
		local mine = token
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid then return "No character yet" end
		local ok, model = pcall(function()
			local id = Players:GetUserIdFromNameAsync(username)
			local description = Players:GetHumanoidDescriptionFromUserId(id)
			return Players:CreateHumanoidModelFromDescription(description, humanoid.RigType)
		end)
		if mine ~= token then if ok then model:Destroy() end return end
		if not ok then warn("Character changer: " .. tostring(model)); return "Could not load " .. username end

		-- Fade out, then wait here while the old look is swapped for the new one.
		local swapped = false
		FX.dissolve(function() swapped = true end)
		while not swapped and mine == token and worldFx.Parent do task.wait() end
		if mine ~= token or not worldFx.Parent then model:Destroy() return end
		restore()
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("Accessory") or child:IsA("Shirt") or child:IsA("Pants") or child:IsA("ShirtGraphic")
				or child:IsA("BodyColors") or child:IsA("CharacterMesh") then
				remove(child)
			end
		end
		for _, child in ipairs(model:GetChildren()) do
			if child:IsA("Accessory") then
				wear(child, character)
			elseif child:IsA("Shirt") or child:IsA("Pants") or child:IsA("ShirtGraphic") then
				set(child, character)
			elseif child:IsA("BasePart") then
				local part = character:FindFirstChild(child.Name)
				if part and child.Name ~= "HumanoidRootPart" then
					colors[part] = part.Color
					part.Color = child.Color
				end
			end
		end
		local head, newHead = character:FindFirstChild("Head"), model:FindFirstChild("Head")
		local face = newHead and newHead:FindFirstChildOfClass("Decal")
		if head and face then
			local old = head:FindFirstChildOfClass("Decal")
			if old then remove(old) end
			set(face, head)
		end
		model:Destroy()
		return "Now wearing " .. username
	end

	local input = new("TextBox", {
		Size = UDim2.new(1, 0, 0, 36), LayoutOrder = nextOrder(page), BackgroundColor3 = Theme.Black, BackgroundTransparency = 0.6,
		PlaceholderText = "Any Roblox username", Text = "", TextColor3 = Theme.Text, PlaceholderColor3 = Theme.SubText,
		TextSize = 14, FontFace = font(Enum.FontWeight.Regular), ClearTextOnFocus = false,
	}, page)
	corner(input, 10)

	local message
	local function choose(username)
		current = username
		message.Text = "Loading..."
		task.spawn(function()
			local result = become(username)
			if result then message.Text = result end
		end)
	end
	-- Search first, so you can see who you found before wearing them.
	local found, searches = nil, 0
	local card = new("Frame", { BackgroundColor3 = Theme.Surface, BackgroundTransparency = Theme.SurfaceAlpha, Size = UDim2.new(1, 0, 0, 72), LayoutOrder = nextOrder(page) }, page)
	corner(card, 10)
	glassStroke(card, 0.45)
	local picture = new("ImageLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(56, 56) }, card)
	corner(picture, 10)
	local who = label(card, "Search a player to preview them", 14, Theme.Text, Enum.FontWeight.Medium, { Position = UDim2.fromOffset(74, 0), Size = UDim2.new(1, -82, 1, 0) })

	local function search()
		local username = input.Text:match("^%s*@?([%w_]+)%s*$")
		searches += 1
		local mine = searches
		found, picture.Image = nil, ""
		if not username then who.Text = "Type a username first"; return end
		who.Text = "Searching..."
		task.spawn(function()
			local ok, name, display, image = pcall(function()
				local id = Players:GetUserIdFromNameAsync(username)
				local info = game:GetService("UserService"):GetUserInfosByUserIdsAsync({ id })[1]
				local thumbnail = Players:GetUserThumbnailAsync(id, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
				return info and info.Username or username, info and info.DisplayName or username, thumbnail
			end)
			if mine ~= searches then return end -- a newer search replaced this one
			if not ok then who.Text = "No player found for " .. username; return end
			found, picture.Image, who.Text = name, image, display .. "\n@" .. name
		end)
	end
	connect(input.FocusLost, function(enterPressed)
		if enterPressed then search() end
	end)
	action(page, "Search player", search)
	action(page, "Wear this skin", function()
		if found then choose(found) else message.Text = "Search for a player first" end
	end)
	-- Editing the box clears the preview, so it never wears the wrong person.
	connect(input:GetPropertyChangedSignal("Text"), function()
		searches += 1
		found, picture.Image, who.Text = nil, "", "Search a player to preview them"
	end)
	action(page, "Restore my avatar", function()
		token += 1
		current = nil
		FX.dissolve(restore)
		message.Text = "Your own avatar"
	end)
	message = label(page, "Your own avatar", 13, Theme.SubText, nil, { Size = UDim2.new(1, 0, 0, 20), LayoutOrder = nextOrder(page) })

	for _, preset in ipairs({
		{ "KreekCraft", "KreekCraft" }, { "Flamingo", "mrflimflam" }, { "InquisitorMaster", "inquisitormaster" },
		{ "Tofuu", "forstaken" }, { "Denis", "DenisDaily" }, { "PrestonPlayz", "PrestonPlayz" },
		{ "Thinknoodles", "ImNotThinknoodles" }, { "IShowSpeed", "TheRealShowSpeedy" }, { "Tubbo", "UndercoverTubbo" },
		{ "Quackity", "QuackityHQ" }, { "Sapnap", "sapnapisreallycool" }, { "GeorgeNotFound", "Gorgington" },
	}) do
		action(page, preset[1], function() choose(preset[2]) end)
	end

	connect(player.CharacterAppearanceLoaded, function()
		if current then choose(current) end
	end)
	state.restoreChanger = function() token += 1; current = nil; restore() end
end

-- Nature tab -----------------------------------------------------------------
local naturePage = pages[5]

-- Shader module ---------------------------------------------------------------
-- Roblox has no custom GPU shaders, so this layers its post-processing effects.
do
	local grade = effect("ColorCorrectionEffect")
	local bloom = effect("BloomEffect")
	local rays = effect("SunRaysEffect")
	local soft = effect("BlurEffect", { Size = 0 })
	local dof = effect("DepthOfFieldEffect")

	-- { key, label, min, max }; a string on its own is a section heading.
	local controls = {
		"COLOR",
		{ "exposure", "Exposure", -2, 2 },
		{ "brightness", "Brightness", -0.5, 0.5 },
		{ "contrast", "Contrast", -0.5, 1 },
		{ "saturation", "Saturation", -1, 1 },
		{ "warmth", "Warmth (cool / warm)", -1, 1 },
		{ "tint", "Tint (green / magenta)", -1, 1 },
		"GLOW",
		{ "bloom", "Glow strength", 0, 3 },
		{ "bloomSize", "Glow size", 0, 56 },
		{ "threshold", "Glow threshold", 0, 3 },
		{ "rays", "Sun ray strength", 0, 1 },
		{ "spread", "Sun ray spread", 0, 1 },
		"LENS",
		{ "soft", "Softness", 0, 24 },
		{ "dof", "Background blur", 0, 1 },
		{ "focus", "Focus distance", 0, 100 },
		{ "range", "Focus range", 0, 50 },
	}
	local order = { "exposure", "brightness", "contrast", "saturation", "warmth", "tint", "bloom", "bloomSize", "threshold", "rays", "spread", "soft", "dof", "focus", "range" }
	local presetNames = { "Natural", "Cinematic", "Vivid", "Golden hour", "Arctic", "Dreamy", "Noir", "Neutral" }
	local presets = { -- values follow "order"
		["Natural"] = { 0, 0.01, 0.08, 0.1, 0.08, 0, 0.4, 24, 1.6, 0.08, 0.7, 0, 0, 25, 20 },
		["Cinematic"] = { -0.1, -0.02, 0.22, -0.12, 0.18, 0, 0.6, 30, 1.4, 0.1, 0.8, 0, 0.25, 25, 20 },
		["Vivid"] = { 0.05, 0.02, 0.18, 0.4, 0.03, 0, 0.7, 28, 1.3, 0.12, 0.8, 0, 0, 25, 20 },
		["Golden hour"] = { 0.05, 0.02, 0.12, 0.15, 0.6, 0.08, 0.9, 40, 1.2, 0.25, 0.9, 0, 0.1, 30, 25 },
		["Arctic"] = { 0.05, 0.03, 0.12, -0.08, -0.55, 0, 0.6, 32, 1.4, 0.08, 0.7, 0, 0, 25, 20 },
		["Dreamy"] = { 0.15, 0.04, -0.05, 0.12, 0.15, 0.15, 1.3, 48, 0.9, 0.15, 1, 2, 0.35, 20, 15 },
		["Noir"] = { -0.05, 0, 0.4, -1, 0, 0, 0.35, 20, 1.5, 0.05, 0.6, 0, 0.2, 25, 20 },
		["Neutral"] = { 0, 0, 0, 0, 0, 0, 0, 24, 2, 0, 0.7, 0, 0, 25, 20 },
	}

	local v, setters = {}, {}
	for i, key in ipairs(order) do v[key] = presets.Natural[i] end
	local enabled, savedExposure = false, nil

	local function refresh()
		if not enabled then
			for _, e in ipairs({ grade, bloom, rays, soft, dof }) do e.Parent = nil end
			if savedExposure then Lighting.ExposureCompensation = savedExposure; savedExposure = nil end
			return
		end
		savedExposure = savedExposure or Lighting.ExposureCompensation
		Lighting.ExposureCompensation = savedExposure + v.exposure

		local w, t = v.warmth, v.tint
		apply(grade, {
			Brightness = v.brightness, Contrast = v.contrast, Saturation = v.saturation,
			TintColor = Color3.new(
				1 - 0.2 * math.max(-w, 0) - 0.15 * math.max(-t, 0),
				1 - 0.08 * math.abs(w) - 0.15 * math.max(t, 0),
				1 - 0.25 * math.max(w, 0) - 0.15 * math.max(-t, 0)),
		})
		apply(bloom, { Intensity = v.bloom, Size = v.bloomSize, Threshold = v.threshold })
		apply(rays, { Intensity = v.rays, Spread = v.spread })
		soft.Size = v.soft
		apply(dof, { FarIntensity = v.dof, NearIntensity = v.dof * 0.4, FocusDistance = v.focus, InFocusRadius = v.range })

		grade.Parent = Lighting
		bloom.Parent = v.bloom > 0 and Lighting or nil
		rays.Parent = v.rays > 0 and Lighting or nil
		soft.Parent = v.soft > 0 and Lighting or nil
		dof.Parent = v.dof > 0 and Lighting or nil
	end

	state.restoreShader = function() enabled = false; refresh() end

	local setEnabled = toggle(naturePage, "Shader", function(on) enabled = on; refresh() end)

	local presetIndex, presetStatus, applying = 1, nil, false
	local function usePreset(index)
		presetIndex = index
		applying = true
		for i, key in ipairs(order) do setters[key](presets[presetNames[index]][i]) end
		applying = false
		presetStatus.Text = presetNames[index]
	end
	local _
	_, presetStatus = action(naturePage, "Shader preset", function()
		usePreset(presetIndex % #presetNames + 1)
		setEnabled(true)
	end)
	presetStatus.Text = presetNames[1]

	local open, rows, settingsStatus = false, {}, nil
	_, settingsStatus = action(naturePage, "Shader settings", function()
		open = not open
		settingsStatus.Text = open and "Hide" or "Show"
		for _, row in ipairs(rows) do
			row:SetAttribute("Collapsed", not open)
			if row.Parent == naturePage then row.Visible = open end
		end
	end)
	settingsStatus.Text = "Show"
	local first = orders[naturePage]

	for _, c in ipairs(controls) do
		if type(c) == "string" then
			label(naturePage, c, 12, Theme.SubText, Enum.FontWeight.Bold, { Size = UDim2.new(1, 0, 0, 18), LayoutOrder = nextOrder(naturePage) })
		else
			local key = c[1]
			setters[key] = slider(naturePage, c[2], c[3], c[4], v[key], function(value)
				v[key] = value
				if not applying then presetStatus.Text = "Custom" end
				refresh()
			end)
		end
	end
	action(naturePage, "Reset shader", function() usePreset(1) end)

	-- Everything created after the settings button starts collapsed.
	for _, child in ipairs(naturePage:GetChildren()) do
		if child:IsA("GuiObject") and child.LayoutOrder > first then
			table.insert(rows, child)
			child.Visible = false
			child:SetAttribute("Collapsed", true)
		end
	end
end

local water = snapshot(Terrain, { "WaterColor", "WaterTransparency", "WaterWaveSize", "WaterWaveSpeed" })
local function refreshWater() apply(Terrain, state.water and water or savedWater) end
toggle(naturePage, "Custom water", function(on) state.water = on; refreshWater() end)
local waterColors = { Teal = Color3.fromRGB(20, 140, 150), Deep = Color3.fromRGB(12, 40, 90), Crystal = Color3.fromRGB(110, 210, 240) }
water.WaterColor = waterColors.Teal
cycle(naturePage, "Water color", { "Teal", "Deep", "Crystal" }, function(name) water.WaterColor = waterColors[name]; refreshWater() end)
slider(naturePage, "Water transparency", 0, 1, water.WaterTransparency, function(v) water.WaterTransparency = v; refreshWater() end)
slider(naturePage, "Wave size", 0, 1, water.WaterWaveSize, function(v) water.WaterWaveSize = v; refreshWater() end)
slider(naturePage, "Wave speed", 0, 100, math.floor(water.WaterWaveSpeed), function(v) water.WaterWaveSpeed = v; refreshWater() end)
toggle(naturePage, "Auto day-night cycle", function(on)
	state.cycle = on
	if on then setOverride(true) elseif not state.override then Lighting.ClockTime = savedLight.ClockTime end
end)
slider(naturePage, "Cycle hours per second", 0, 4, state.cycleSpeed, function(v) state.cycleSpeed = v end)

local fogStart, fogEnd = 20, 400
local function refreshFog()
	if state.fog then
		apply(Lighting, { FogStart = fogStart, FogEnd = math.max(fogEnd, fogStart + 1), FogColor = Color3.fromRGB(180, 195, 215) })
	else
		apply(Lighting, { FogStart = savedLight.FogStart, FogEnd = savedLight.FogEnd, FogColor = savedLight.FogColor })
	end
end
setFog = toggle(naturePage, "Fog (turns Atmosphere off)", function(on)
	state.fog = on
	if on and state.atmosphere then setAtmosphere(false) end
	refreshAtmosphere()
	refreshFog()
end)
slider(naturePage, "Fog start", 0, 500, fogStart, function(v) fogStart = v; refreshFog() end)
slider(naturePage, "Fog end", 50, 2000, fogEnd, function(v) fogEnd = v; refreshFog() end)

-- Paste audio asset IDs here, or type them into the boxes in the panel.
local SOUND_IDS = { Rain = "", Wind = "", Crickets = "" }
for _, name in ipairs({ "Rain", "Wind", "Crickets" }) do
	local sound = new("Sound", { Looped = true, Volume = 0 }, gui)
	local input = new("TextBox", {
		Size = UDim2.new(1, 0, 0, 34), LayoutOrder = nextOrder(naturePage), BackgroundColor3 = Theme.Black, BackgroundTransparency = 0.6,
		PlaceholderText = name .. " audio asset ID", Text = SOUND_IDS[name], TextColor3 = Theme.Text, PlaceholderColor3 = Theme.SubText,
		TextSize = 14, FontFace = font(Enum.FontWeight.Regular), ClearTextOnFocus = false,
	}, naturePage)
	corner(input, 12)
	local function load()
		local id = input.Text:match("%d+")
		sound.SoundId = id and ("rbxassetid://" .. id) or ""
		if id and sound.Volume > 0 then sound:Play() else sound:Stop() end
	end
	connect(input.FocusLost, load)
	slider(naturePage, name .. " volume", 0, 1, 0, function(v)
		sound.Volume = v
		if v == 0 then sound:Stop() elseif sound.SoundId ~= "" and not sound.IsPlaying then sound:Play() end
	end)
	load()
end

-- Polish tab -----------------------------------------------------------------
local polishPage = pages[6]
Theme.section(polishPage, "SCREEN")
toggle(polishPage, "WASD overlay", function(on) keys.Visible = on end)
slider(polishPage, "Letterbox height", 0, 0.2, 0, function(v)
	topBar.Size, bottomBar.Size = UDim2.fromScale(1, v), UDim2.fromScale(1, v)
end)
slider(polishPage, "Vignette", 0, 1, 0, function(v)
	for _, f in ipairs(edges) do f.BackgroundTransparency = 1 - v end
end)
Theme.section(polishPage, "MENU STYLE")
cycle(polishPage, "Click sound", { "Muted", "Glass", "Soft Click" }, function(name)
	clickProfile = name == "Glass" and 1 or name == "Soft Click" and 2 or 3
	click()
end)
cycle(polishPage, "Glass opacity", { "Frosted", "Clear", "Solid" }, function(_, i)
	Tween(window, 0.25, { BackgroundTransparency = ({ Theme.GlassAlpha, 0.25, 0 })[i] })
end)
local accents = { Violet = Theme.Accent, Silver = Color3.fromRGB(200, 200, 210), Mint = Color3.fromRGB(110, 231, 190), Rose = Color3.fromRGB(255, 150, 180) }
cycle(polishPage, "Accent color", { "Violet", "Silver", "Mint", "Rose" }, function(name)
	Theme.Accent = accents[name]
	for _, item in ipairs(Theme.accented) do
		if typeof(item) == "Instance" then
			Tween(item, 0.25, { BackgroundColor3 = Theme.Accent })
		elseif item.on() then
			Tween(item.track, 0.25, { BackgroundColor3 = Theme.Accent })
		end
	end
end)

local StarterGui = game:GetService("StarterGui")
local endShot
local function screenshotMode()
	if endShot then return end
	local hidden, core = {}, {}
	for _, g in ipairs(playerGui:GetChildren()) do
		if g:IsA("ScreenGui") and g ~= hud and g.Enabled then
			g.Enabled = false
			table.insert(hidden, g)
		end
	end
	for _, t in ipairs({ Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Chat, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu }) do
		pcall(function()
			core[t] = StarterGui:GetCoreGuiEnabled(t)
			StarterGui:SetCoreGuiEnabled(t, false)
		end)
	end
	local overlays = { cross.Visible, stats.Visible, keys.Visible }
	cross.Visible, stats.Visible, keys.Visible = false, false, false
	local finish
	finish = function()
		if endShot ~= finish then return end
		endShot = nil
		for _, g in ipairs(hidden) do g.Enabled = true end
		for t, on in pairs(core) do pcall(StarterGui.SetCoreGuiEnabled, StarterGui, t, on) end
		cross.Visible, stats.Visible, keys.Visible = overlays[1], overlays[2], overlays[3]
	end
	endShot = finish
	task.delay(8, finish)
end
action(polishPage, "Screenshot mode (8 seconds)", function() SFX.play("shutter", 0.6); screenshotMode() end)
connect(UserInputService.InputBegan, function(input)
	if endShot and (input.KeyCode == Enum.KeyCode.RightShift or input.UserInputType == Enum.UserInputType.Touch) then
		task.defer(endShot)
	end
end)
CreateGlassCard(polishPage, "Controls", "Drag the title bar to move. Right Shift hides the panel or ends screenshot mode.", nextOrder(polishPage))

-- Per-frame updates ----------------------------------------------------------
local lastLook, blurSize, frames, elapsed, stride, clock = camera.CFrame.LookVector, 0, 0, 0, 0, 0
RunService:BindToRenderStep("GlassUI_Frame", Enum.RenderPriority.Camera.Value + 1, function(dt)
	camera = workspace.CurrentCamera
	clock += dt
	if state.cycle then state.time = (state.time + dt * state.cycleSpeed) % 24 end
	if state.override then Lighting.ClockTime = state.time end
	if state.fovOn then camera.FieldOfView = state.fov end
	weatherPart.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 30, 0))

	local rootPart, humanoid = bind(player.Character)
	local speed = rootPart and rootPart.AssemblyLinearVelocity.Magnitude or 0
	local turn = math.acos(math.clamp(lastLook:Dot(camera.CFrame.LookVector), -1, 1)) / math.max(dt, 1e-3)
	lastLook = camera.CFrame.LookVector
	local goal = state.motion * math.clamp(turn * 4 + math.max(speed - 16, 0) * 0.3, 0, 24)
	blurSize += (goal - blurSize) * math.min(dt * 12, 1)
	motionBlur.Size = blurSize

	if rootPart then
		state.spin += dt * state.crownSpin
		local head = (state.voidBody or player.Character):FindFirstChild("Head")
		-- Hidden in first person so it never blocks the view.
		local show = FX.p("crown") > 0 and head and (camera.CFrame.Position - head.Position).Magnitude > 1.5
		if show then
			local seat = head.CFrame * CFrame.new(0, head.Size.Y / 2 - 0.08 + state.crownLift, 0) * CFrame.Angles(0, state.spin, 0)
			for i, offset in ipairs(crowns.offsets) do crowns.frames[i] = seat * offset end
			FX.shape("crown", crowns.parts, crowns.frames, seat)
			crowns.pulse(clock)
			workspace:BulkMoveTo(crowns.parts, crowns.frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
		crowns.model.Parent = show and worldFx or nil
		local walking = humanoid.MoveDirection.Magnitude > 0.1 and humanoid.FloorMaterial ~= Enum.Material.Air
		if state.bob then
			local offsetGoal = walking and Vector3.new(math.sin(clock * 5) * 0.08, math.abs(math.sin(clock * 10)) * 0.12, 0) or Vector3.zero
			humanoid.CameraOffset = humanoid.CameraOffset:Lerp(savedCameraOffset + offsetGoal, math.min(dt * 10, 1))
		end
		stride = walking and stride + dt or 0
		local airborne = humanoid.FloorMaterial == Enum.Material.Air
		if state.ripples then
			if state.airborne and not airborne then
				footstep(rootPart, true) -- bigger burst on landing
			elseif stride > 0.32 then
				stride = 0
				footstep(rootPart)
			end
		end
		state.airborne = airborne
	end

	frames += 1
	elapsed += dt
	if elapsed >= 0.5 then
		stats.Text = string.format("%d FPS   %d ms", math.floor(frames / elapsed + 0.5), math.floor(player:GetNetworkPing() * 1000 + 0.5))
		frames, elapsed = 0, 0
	end
end)

local function restoreAll()
	RunService:UnbindFromRenderStep("GlassUI_Frame")
	if endShot then endShot() end
	for _, e in ipairs(made) do e:Destroy() end
	if restoreAtmosphere then restoreAtmosphere() end
	if restoreGrading then restoreGrading() end
	if restoreSky then restoreSky() end
	if state.restoreBody then state.restoreBody() end
	if state.restoreFakes then state.restoreFakes() end
	if state.restoreChanger then state.restoreChanger() end
	if state.restoreShader then state.restoreShader() end
	-- Only undo values this script actually changed.
	if state.override then Lighting.ClockTime = savedLight.ClockTime end
	Lighting.GlobalShadows = savedLight.GlobalShadows
	if state.fog then state.fog = false; refreshFog() end
	if state.water then apply(Terrain, savedWater) end
	if state.fovOn then camera.FieldOfView = savedFov end
	local humanoid = boundCharacter and boundCharacter:FindFirstChildOfClass("Humanoid")
	if state.bob and humanoid then humanoid.CameraOffset = savedCameraOffset end
	if a0 then a0:Destroy(); a1:Destroy() end
	weatherPart:Destroy()
	crowns.model:Destroy()
	worldFx:Destroy()
	hud:Destroy()
end

-- Background ---------------------------------------------------------------
do
	-- Only a CanvasGroup clips children to rounded corners.
	local backdrop = new("CanvasGroup", { Name = "Backdrop", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, ZIndex = 0 }, window)
	corner(backdrop, 10)

	-- Roblox has no radial gradient, so faint concentric circles stand in for one.
	local function glow(diameter, layers, alpha, z)
		local holder = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(diameter, diameter), BackgroundTransparency = 1, ZIndex = z }, backdrop)
		for i = 1, layers do
			local size = 1 - (i - 1) / layers
			local c = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(size, size), BackgroundColor3 = Theme.White, BackgroundTransparency = alpha, BorderSizePixel = 0 }, holder)
			new("UICorner", { CornerRadius = UDim.new(1, 0) }, c)
		end
		return holder
	end
	local drift = {
		{ glow(460, 9, 0.993, 1), 0.5, 0.4, 0.17, 0 },
		{ glow(300, 7, 0.993, 1), 0.2, 0.75, 0.23, 2 },
		{ glow(260, 7, 0.994, 1), 0.85, 0.2, 0.29, 4 },
	}
	local spot = glow(220, 10, 0.993, 2)

	local SPACING, dots = 18, {}
	for x = 9, Theme.Width, SPACING do
		for y = 9, Theme.Height, SPACING do
			local dot = new("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(2, 2), BackgroundColor3 = Theme.White, BorderSizePixel = 0, BackgroundTransparency = 1, ZIndex = 3 }, backdrop)
			table.insert(dots, { dot, x, y })
		end
	end

	local GuiService = game:GetService("GuiService")
	local spotPos, clock, sinceDots = Vector2.new(Theme.Width / 2, Theme.Height / 2), 0, 1
	connect(RunService.RenderStepped, function(dt)
		if not root.Visible then return end
		clock += dt
		sinceDots += dt
		-- GetMouseLocation includes the topbar inset; AbsolutePosition does not.
		local inset = GuiService:GetGuiInset()
		local mouse = UserInputService:GetMouseLocation() - inset
		local scale = math.max(rootScale.Scale, 0.01)
		local alpha = 1 - math.exp(-10 * dt)

		for _, g in ipairs(drift) do
			local t = clock * g[4] + g[5]
			g[1].Position = UDim2.new(g[2], math.sin(t) * 40, g[3], math.cos(t * 0.8) * 30)
		end
		spotPos = spotPos:Lerp((mouse - window.AbsolutePosition) / scale, alpha)
		spot.Position = UDim2.fromOffset(spotPos.X, spotPos.Y)

		-- Dots form slowly moving clumps; 30 updates a second is plenty.
		if sinceDots >= 1 / 30 then
			sinceDots = 0
			for _, d in ipairs(dots) do
				local n = math.noise(d[2] / 85 + clock * 0.09, d[3] / 85, clock * 0.12)
				local near = math.max(0, 1 - (Vector2.new(d[2], d[3]) - spotPos).Magnitude / 90)
				d[1].BackgroundTransparency = math.clamp(0.95 - n * 0.3 - near * 0.25, 0.72, 1)
			end
		end

		for i = #glassEdges, 1, -1 do
			local e = glassEdges[i]
			local owner = e.owner
			if not owner:IsDescendantOf(playerGui) then
				table.remove(glassEdges, i)
				continue
			end
			local shown, node = true, owner
			while node and node:IsA("GuiObject") do
				if not node.Visible then shown = false; break end
				node = node.Parent
			end
			if not shown then continue end
			local pos, size = owner.AbsolutePosition, owner.AbsoluteSize
			local dx = math.max(pos.X - mouse.X, 0, mouse.X - pos.X - size.X)
			local dy = math.max(pos.Y - mouse.Y, 0, mouse.Y - pos.Y - size.Y)
			local light = math.max(0, 1 - math.sqrt(dx * dx + dy * dy) / 80)
			local toward = mouse - (pos + size / 2)
			local goal = Vector2.zero
			if light > 0 then
				goal = Vector2.new(math.clamp(toward.X / math.max(size.X, 1), -0.5, 0.5), math.clamp(toward.Y / math.max(size.Y, 1), -0.5, 0.5)) * 0.5
				e.gradient.Rotation = math.deg(math.atan2(-toward.Y, -toward.X))
			else
				e.gradient.Rotation = 90
			end
			e.gradient.Offset = e.gradient.Offset:Lerp(goal, alpha)
			e.stroke.Transparency += (e.base * (1 - light * 0.85) - e.stroke.Transparency) * alpha
		end
	end)
end

-- Show, hide, minimize -----------------------------------------------------
local reopen = new("TextButton", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12, 0.5, 0),
	Size = UDim2.fromOffset(72, 40),
	BackgroundColor3 = Theme.Base,
	BackgroundTransparency = Theme.GlassAlpha,
	AutoButtonColor = false,
	Text = "Open",
	TextSize = 15,
	TextColor3 = Theme.Text,
	FontFace = font(Enum.FontWeight.Medium),
	Visible = false,
}, gui)
corner(reopen, 12)
glassStroke(reopen, 0.3)

local fit, visibilityToken = 1, 0
local userScale = 1
local function setShown(shown)
	windowShown = shown
	SFX.play(shown and "open" or "close", 0.5)
	visibilityToken += 1
	local token = visibilityToken
	refreshBlur()
	gui.Enabled = true
	if shown then
		reopen.Visible = false
		root.Visible = true
		rootScale.Scale = fit * 0.92
		Tween(rootScale, 0.22, { Scale = fit }, Enum.EasingStyle.Back)
	else
		Tween(rootScale, 0.14, { Scale = fit * 0.92 })
		task.delay(0.14, function()
			if token ~= visibilityToken then return end
			root.Visible = false
			reopen.Visible = true
		end)
	end
end
-- Touch devices have no Right Shift, so they need this button.
animate(reopen, function() setShown(true) end)

local minimized, minimizeToken = false, 0
local minimizeButton
minimizeButton = titleButton("–", 68, function()
	minimized = not minimized
	SFX.play(minimized and "fold" or "unfold", 0.5)
	minimizeToken += 1
	local token = minimizeToken
	minimizeButton.Text = minimized and "+" or "–"
	local height = minimized and Theme.TitleHeight or Theme.Height
	body.Visible = true
	-- The aspect constraint would override the new height, so update its ratio in step.
	Tween(aspect, 0.25, { AspectRatio = Theme.Width / height })
	Tween(root, 0.25, { Size = UDim2.fromOffset(Theme.Width, height) })
	task.delay(0.26, function()
		if token == minimizeToken then body.Visible = not minimized end
	end)
end)
titleButton("×", 28, function() setShown(false) end)

connect(UserInputService.InputBegan, function(input)
	-- gameProcessed is not checked: shift lock marks Right Shift as processed.
	if input.KeyCode == Enum.KeyCode.RightShift and not UserInputService:GetFocusedTextBox() and not endShot then
		setShown(not windowShown)
	end
end)

-- Damped dragging ----------------------------------------------------------
local offset, target = Vector2.zero, Vector2.zero
local dragInput, dragStart, startOffset

connect(titleBar.InputBegan, function(input)
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
		dragInput, dragStart, startOffset = input, input.Position, target
		SFX.play("grab", 0.4)
	end
end)
connect(UserInputService.InputChanged, function(input)
	if not dragInput then return end
	local mouse = dragInput.UserInputType == Enum.UserInputType.MouseButton1
		and input.UserInputType == Enum.UserInputType.MouseMovement
	if mouse or input == dragInput then
		local delta = input.Position - dragStart
		local limit = gui.AbsoluteSize / 2
		local goal = startOffset + Vector2.new(delta.X, delta.Y)
		target = Vector2.new(math.clamp(goal.X, -limit.X, limit.X), math.clamp(goal.Y, -limit.Y, limit.Y))
	end
end)
connect(UserInputService.InputEnded, function(input)
	if dragInput and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1) then
		dragInput = nil
		SFX.play("drop", 0.4)
	end
end)
connect(RunService.RenderStepped, function(dt)
	offset = offset:Lerp(target, 1 - math.exp(-18 * dt))
	root.Position = UDim2.new(0.5, offset.X, 0.5, offset.Y)
end)

-- Responsive fit -----------------------------------------------------------
local function refit()
	local size = gui.AbsoluteSize
	if size.X <= 0 then return end
	fit = math.min(userScale, (size.X - 32) / Theme.Width, (size.Y - 32) / Theme.Height)
	if windowShown then Tween(rootScale, 0.15, { Scale = fit }) end
end
connect(gui:GetPropertyChangedSignal("AbsoluteSize"), refit)

-- Resizing: drag the bottom-right corner ------------------------------------
do
	-- A child of body, so it hides while the window is minimized.
	local grip = new("TextButton", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 14, 1, 2), Size = UDim2.fromOffset(22, 22),
		BackgroundTransparency = 1, AutoButtonColor = false, Text = "◢", TextSize = 14,
		TextColor3 = Theme.SubText, ZIndex = 5,
	}, body)
	local resizeInput, startDistance, startScale
	local function distance(position)
		local centre = root.AbsolutePosition + root.AbsoluteSize / 2
		return (Vector2.new(position.X, position.Y) - centre).Magnitude
	end
	connect(grip.InputBegan, function(input)
		SFX.play("grab", 0.4, 1.3)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			resizeInput, startDistance, startScale = input, math.max(distance(input.Position), 1), rootScale.Scale
		end
	end)
	connect(UserInputService.InputChanged, function(input)
		if not resizeInput then return end
		local mouse = resizeInput.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		if mouse or input == resizeInput then
			userScale = math.clamp(startScale * distance(input.Position) / startDistance, 0.6, 1.8)
			local size = gui.AbsoluteSize
			fit = math.min(userScale, (size.X - 32) / Theme.Width, (size.Y - 32) / Theme.Height)
			rootScale.Scale = fit
		end
	end)
	connect(UserInputService.InputEnded, function(input)
		if resizeInput and (input == resizeInput or input.UserInputType == Enum.UserInputType.MouseButton1) then
			resizeInput = nil
		end
	end)
end

-- Void form: shadowed eyes, living darkness and shards --------------------------
;(function()
	local V = Vector3.new
	local rgb = Color3.fromRGB
	local folder = new("Folder", { Name = "VoidForm" }, nil)
	local function ghost(size, color, alpha, sphere)
		local p = new("Part", {
			Size = size, Color = color, Material = Enum.Material.Neon, Transparency = alpha,
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		}, folder)
		if sphere then new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p) end
		return p
	end

	-- A curved band of shadow across the eyes, solid at the brow and fading downwards.
	local BLACK = rgb(0, 0, 0)
	local rows = { { 0.34, 0 }, { 0.27, 0 }, { 0.2, 0 }, { 0.13, 0.03 }, { 0.06, 0.12 }, { -0.005, 0.35 }, { -0.06, 0.62 }, { -0.11, 0.83 } }
	local mask = {}
	for _, row in ipairs(rows) do
		for i = -9, 9 do
			local edge = math.max(math.abs(i) - 6, 0) / 4 -- fades out towards the ears
			table.insert(mask, { part = ghost(V(0.12, 0.072, 0.025), BLACK, 1), y = row[1], angle = math.rad(i * 9), alpha = row[2] + (1 - row[2]) * edge })
		end
	end
	local eyes = {}
	for _, side in ipairs({ -1, 1 }) do
		table.insert(eyes, { side = side, core = ghost(V(0.15, 0.035, 0.02), rgb(245, 215, 255), 1, true), glow = ghost(V(0.27, 0.085, 0.015), rgb(165, 50, 255), 1, true) })
	end
	local mist = ghost(V(0.9, 0.2, 0.2), BLACK, 1)
	local smoke = new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(rgb(12, 0, 22)), LightInfluence = 0,
		Rate = 14, Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(0.2, 0.5), Size = NumberSequence.new(0.28, 0.05),
		Transparency = NumberSequence.new(0.35, 1), LockedToPart = true, Enabled = false,
	}, mist)

	-- Tendrils of shadow curling out of the back.
	local tendrils = {}
	for i = 1, 8 do
		local chain = { side = i % 2 == 0 and 1 or -1, tier = math.ceil(i / 2), bits = {} }
		for s = 1, 16 do
			chain.bits[s] = ghost(Vector3.one, s > 12 and rgb(150, 40, 235) or rgb(14, 2, 26), s > 12 and 0.2 or 0.08, true)
		end
		tendrils[i] = chain
	end
	local shards = {}
	for i = 1, 14 do
		shards[i] = { part = ghost(V(0.16, 0.7, 0.12), rgb(8, 0, 16), 0, true), edge = ghost(V(0.05, 0.8, 0.14), rgb(190, 90, 255), 0.35, true), k = i / 14 }
	end
	local pool = {}
	for i = 1, 4 do
		pool[i] = new("CylinderHandleAdornment", { Adornee = workspace.Terrain, Height = 0.02, Color3 = i == 1 and BLACK or rgb(120 + i * 25, 30, 220), Visible = false }, folder)
	end

	local form, shade, clock = 0, 0, 0
	connect(RunService.RenderStepped, function(dt)
		clock += dt
		local character = state.voidBody or player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local head = character and character:FindFirstChild("Head")
		local torso = character and (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso"))
		local worn = state.auraName == "Void" and FX.on("aura")
		form = math.clamp(form + (worn and dt or -dt) * 1.4, 0, 1)
		shade = math.clamp(shade + ((worn or state.voidScene) and dt or -dt) * 2, 0, 1)
		if not (root and head and torso) or shade == 0 and form == 0 then folder.Parent = nil; return end
		folder.Parent = worldFx

		local close = (workspace.CurrentCamera.CFrame.Position - head.Position).Magnitude < 1.5
		local mesh = head:FindFirstChildOfClass("SpecialMesh")
		local radius = (mesh and head.Size.Z * 0.63 or head.Size.Z * 0.5) + 0.025
		local tall = head.Size.Y / 1.2
		for _, m in ipairs(mask) do
			m.part.Transparency = close and 1 or 1 - (1 - m.alpha) * shade
			m.part.Size = V(radius * 0.175, 0.072 * tall, 0.025)
			m.part.CFrame = head.CFrame * CFrame.new(0, m.y * tall, 0) * CFrame.Angles(0, m.angle, 0) * CFrame.new(0, 0, -radius)
		end
		local lit = math.max(state.voidEyes or 0, form * 0.8)
		for _, e in ipairs(eyes) do
			local at = head.CFrame * CFrame.new(0, 0.1 * tall, 0) * CFrame.Angles(0, -e.side * 0.34, 0) * CFrame.new(0, 0, -radius - 0.025) * CFrame.Angles(0, 0, e.side * 0.16)
			e.core.CFrame, e.glow.CFrame = at, at * CFrame.new(0, 0, 0.004)
			e.core.Transparency = close and 1 or 1 - lit
			e.glow.Transparency = close and 1 or 1 - lit * (0.45 + math.sin(clock * 5) * 0.1)
		end
		mist.CFrame = head.CFrame * CFrame.new(0, 0.2 * tall, -radius)
		smoke.Enabled = shade > 0.5 and not close

		local grow = FX.ease(form)
		for _, chain in ipairs(tendrils) do
			local previous = torso.CFrame:PointToWorldSpace(V(chain.side * 0.3, 0.2, 0.55))
			for s, bit in ipairs(chain.bits) do
				local k = s / 16
				local sway = math.sin(clock * 2.2 - s * 0.45 + chain.tier * 1.7)
				local point = torso.CFrame:PointToWorldSpace(V(
					chain.side * (0.3 + k * (1.6 + chain.tier * 0.75) + sway * k * 0.6),
					0.2 + math.sin(k * math.pi * 0.9) * (3.4 - chain.tier * 0.95) - k * k * (chain.tier - 2) + math.cos(clock * 1.7 - s * 0.4 + chain.tier) * k * 0.5,
					0.55 + k * 1.1 + sway * k * 0.4))
				local d = math.max((0.34 * (1 - k) + 0.05) * grow, 0.001)
				local from = previous
				previous = point
				bit.Size = V(d, d, (point - from).Magnitude * 1.9 * grow + 0.001)
				bit.CFrame = CFrame.lookAt((from + point) / 2, point)
				bit.LocalTransparencyModifier = form > 0 and 0 or 1
			end
		end
		for i, shard in ipairs(shards) do
			local a = clock * (i % 2 == 0 and 0.8 or -0.55) + shard.k * math.pi * 2
			local r = 3 + (i % 3) * 0.7
			local at = CFrame.new(root.Position + V(math.cos(a) * r, math.sin(clock * 1.5 + i) * 0.9 + (i % 4) * 0.6 - 0.8, math.sin(a) * r))
				* CFrame.Angles(math.sin(clock + i) * 0.5, -a, 0.4)
			shard.part.Size, shard.edge.Size = V(0.16, 0.7, 0.12) * math.max(grow, 0.01), V(0.05, 0.8, 0.14) * math.max(grow, 0.01)
			shard.part.CFrame, shard.edge.CFrame = at, at
			shard.part.LocalTransparencyModifier = form > 0 and 0 or 1
			shard.edge.LocalTransparencyModifier = form > 0 and 0 or 1
		end
		for i, disc in ipairs(pool) do
			local size = (i == 1 and 3.3 or 3.5 - (i - 2) * 0.9) * grow
			disc.Visible = form > 0
			disc.CFrame = CFrame.new(root.Position - V(0, 2.95 - i * 0.015, 0)) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, 0, clock * i)
			disc.Radius, disc.InnerRadius = size, i == 1 and 0 or math.max(size - 0.09, 0)
			disc.Angle = i == 1 and 360 or 300 - i * 30
			disc.Transparency = i == 1 and 0.25 or 0.15
		end
	end)
end)()

-- Aura cutscenes (camera, pose and effects are all local) ----------------------
;(function()
	local rgb = Color3.fromRGB
	local V = Vector3.new
	local rad = math.rad
	local FLAT = CFrame.Angles(rad(90), 0, 0)

	local screen = new("ScreenGui", { Name = "GlassUI_Cutscene", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 60, Enabled = false }, playerGui)
	local function panel(props)
		props.BorderSizePixel = 0
		return new("Frame", props, screen)
	end
	local top = panel({ BackgroundColor3 = Theme.Black, Size = UDim2.fromScale(1, 0) })
	local bottom = panel({ BackgroundColor3 = Theme.Black, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0) })
	local flash = panel({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local function text(y, size, weight)
		return label(screen, "", size, Theme.White, weight, {
			Position = UDim2.fromScale(0, y), Size = UDim2.new(1, 0, 0, size + 8), TextXAlignment = Enum.TextXAlignment.Center,
			TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 3,
		})
	end
	local title, subtitle = text(0.7, 46, Enum.FontWeight.Bold), text(0.78, 18)
	local titleScale = new("UIScale", {}, title)
	local underline = panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.775, 0), Size = UDim2.fromOffset(0, 3), ZIndex = 3 })
	local skip = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 48), Size = UDim2.fromOffset(90, 32), Text = "Skip",
		BackgroundColor3 = Theme.Base, BackgroundTransparency = 0.3, TextColor3 = Theme.Text, TextSize = 14, ZIndex = 4,
	}, screen)
	corner(skip, 10)
	local grade = effect("ColorCorrectionEffect")

	local active -- everything about the running cutscene
	local folder

	-- Effects -----------------------------------------------------------------
	local function fx(className, props, goal, duration, style)
		if not (folder and folder.Parent) then return end
		props.Adornee = workspace.Terrain
		local a = new(className, props, folder)
		Tween(a, duration, goal, style or Enum.EasingStyle.Sine)
		task.delay(duration + 0.05, function() a:Destroy() end)
	end
	local function orb(from, to, radius, endRadius, color, duration, alpha)
		fx("SphereHandleAdornment", { CFrame = CFrame.new(from), Radius = radius, Color3 = color, Transparency = alpha or 0 },
			{ CFrame = CFrame.new(to), Radius = endRadius, Transparency = 1 }, duration)
	end
	local function line(a, b, width, color, duration)
		local length = (b - a).Magnitude
		fx("BoxHandleAdornment", { CFrame = CFrame.lookAt((a + b) / 2, b), Size = V(width, width, length), Color3 = color },
			{ Size = V(0.01, 0.01, length), Transparency = 1 }, duration)
	end
	local function shock(at, size, color, duration)
		fx("CylinderHandleAdornment", { CFrame = CFrame.new(at) * FLAT, Radius = 0.3, InnerRadius = 0.1, Height = 0.06, Color3 = color },
			{ Radius = size, InnerRadius = size - 0.05, Transparency = 1 }, duration, Enum.EasingStyle.Quint)
	end
	local function pillar(at, radius, color, duration)
		fx("CylinderHandleAdornment", { CFrame = CFrame.new(at + V(0, 15, 0)) * FLAT, Radius = radius, Height = 36, Color3 = color, Transparency = 0.45 },
			{ Radius = 0.02, Transparency = 1 }, duration)
	end
	local function around(centre, distance, y)
		local a = math.random() * math.pi * 2
		return centre + V(math.cos(a) * distance, y, math.sin(a) * distance)
	end
	local muted = false -- cutscene sounds
	local function zap(from, to, color, width)
		if not muted then SFX.play("zap", 0.3, 0.8 + math.random() * 0.5, folder) end
		local previous = from
		for i = 1, 9 do
			local point = from:Lerp(to, i / 9)
			if i < 9 then point += V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2.4 end
			line(previous, point, width, color, 0.25)
			line(previous, point, width * 3, rgb(110, 160, 255), 0.18)
			previous = point
		end
	end
	local function blink(color, strength)
		flash.BackgroundColor3, flash.BackgroundTransparency = color, 1 - strength
		Tween(flash, 0.5, { BackgroundTransparency = 1 })
	end

	-- Scripts. Camera keys are { time, position, look at, fov, cut }, relative to
	-- the character (-Z is in front). Poses are in degrees.
	-- arms/legs: { forward, outward }. head: positive looks up. lean: positive leans back.
	local scenes = {
		Divine = {
			length = 13, ignite = 4.2, subtitle = "Michael, Prince of Heaven", color = rgb(255, 222, 130),
			grade = { TintColor = rgb(255, 236, 196), Saturation = 0.12, Contrast = 0.2, Brightness = 0.01 },
			camera = {
				{ 0, V(3, -2, -7), V(0, 0.5, 0), 55 }, { 2, V(1.2, -2.3, -6), V(0, 5, 10), 68 },
				{ 4.1, V(0, 0.8, -4), V(0, 1.4, 0), 38 }, { 4.3, V(0, -1.5, -15), V(0, 4, 0), 68, true },
				{ 6.6, V(0, -2, -23), V(0, 5.5, 0), 68 }, { 6.7, V(9, 5, -6), V(4, 3.5, 1), 55, true },
				{ 8.4, V(4, 6, -8), V(7, 4, 1), 50 }, { 8.5, V(-6, 4, 14), V(0, 4, 0), 72, true },
				{ 10.3, V(-17, 2, -10), V(0, 4, 0), 68 }, { 13, V(0, -0.5, -22), V(0, 5, 0), 66 },
			},
			pose = {
				{ 0, head = -5, lean = 0, right = { 30, 5 }, left = { 30, 5 }, elbows = { 50, 50 }, turn = 0, lift = 0, legs = 0 },
				{ 1.2, head = -38, lean = -18, right = { 55, -20 }, left = { 55, -30 }, elbows = { 70, 95 }, turn = 0, lift = -0.6, legs = 20 },
				{ 3.2, head = -42, lean = -22, right = { 60, -22 }, left = { 60, -32 }, elbows = { 75, 105 }, turn = 0, lift = -0.7, legs = 24 },
				{ 3.9, head = -30, lean = -12, right = { 40, 0 }, left = { 20, 0 }, elbows = { 60, 40 }, turn = 0, lift = 0.3, legs = 0 },
				{ 4.5, head = 30, lean = 14, right = { 165, 10 }, left = { 10, 55 }, elbows = { 5, 15 }, turn = 0, lift = 3.2, legs = -14 },
				{ 6.4, head = 24, lean = 10, right = { 165, 12 }, left = { 15, 50 }, elbows = { 5, 20 }, turn = 0, lift = 3.5, legs = -10 },
				{ 7.2, head = 8, lean = 4, right = { 60, 80 }, left = { 30, 30 }, elbows = { 10, 40 }, turn = -30, lift = 3.6, legs = -10 },
				{ 8.4, head = 5, lean = 0, right = { 110, -20 }, left = { 20, 45 }, elbows = { 25, 30 }, turn = 30, lift = 3.6, legs = -10 },
				{ 9.4, head = 15, lean = 8, right = { 170, 5 }, left = { 80, 10 }, elbows = { 5, 10 }, turn = 0, lift = 3.8, legs = -10 },
				{ 10.2, head = -22, lean = -16, right = { 70, 5 }, left = { 20, 50 }, elbows = { 5, 25 }, turn = 0, lift = 2.6, legs = -6 },
				{ 13, head = 8, lean = 4, right = { 85, 15 }, left = { 20, 35 }, elbows = { 70, 20 }, turn = 0, lift = 2.4, legs = -6 },
			},
			during = function(c, t)
				orb(around(c, 1 + math.random() * 4, 8), around(c, 1 + math.random() * 4, -2), 0.1, 0.02, rgb(255, 245, 205), 1.6)
			end,
			strike = function(c)
				pillar(c, 3.2, rgb(255, 230, 150), 2.5)
				pillar(c, 1.2, rgb(255, 255, 235), 1.8)
				for i = 1, 3 do shock(c - V(0, 2.8, 0), 5 + i * 3, rgb(255, 225, 140), 0.7 + i * 0.3) end
				for i = 0, 5 do
					local a = i / 6 * math.pi * 2
					pillar(c + V(math.cos(a) * 8, 0, math.sin(a) * 8), 0.35, rgb(255, 235, 170), 2.2)
				end
			end,
		},
		Inferno = {
			length = 11, ignite = 4.2, title = "LUCIFER", subtitle = "The Morning Star", color = rgb(255, 94, 26), snap = true,
			handback = 0.9, whiteHot = true, -- glide back to your camera; flash white, then orange
			grade = {},
			camera = {},
			pose = { -- lift sinks you into the rift, then you claw your way out
				{ 0, head = 5, lean = -38, right = { 160, 15 }, left = { 70, 20 }, elbows = { 25, 80 }, turn = 8, lift = -4.3, legs = 25 },
				{ 0.55, head = 15, lean = -34, right = { 75, 20 }, left = { 165, 12 }, elbows = { 85, 20 }, turn = -10, lift = -3.5, legs = 10 },
				{ 1.1, head = 5, lean = -36, right = { 160, 10 }, left = { 80, 28 }, elbows = { 20, 85 }, turn = 9, lift = -2.6, legs = 30 },
				{ 1.65, head = -10, lean = -28, right = { 95, 30 }, left = { 100, 30 }, elbows = { 75, 75 }, turn = -4, lift = -1.2, legs = 40 },
				{ 2.2, head = -30, lean = -22, right = { 45, 25 }, left = { 45, 25 }, elbows = { 45, 45 }, turn = 0, lift = -0.3, legs = 24 },
				{ 3.2, head = 25, lean = 14, right = { 15, 50 }, left = { 15, 50 }, elbows = { 25, 25 }, turn = 0, lift = 0.9, legs = -6 },
				{ 4.15, head = 45, lean = 28, right = { 25, 75 }, left = { 25, 75 }, elbows = { 60, 60 }, turn = 0, lift = 1.9, legs = -18 },
				{ 4.45, head = 30, lean = 16, right = { 8, 115 }, left = { 8, 115 }, elbows = { 0, 0 }, turn = 0, lift = 2.2, legs = -10 },
				{ 5.2, head = -22, lean = -18, right = { 35, 30 }, left = { 35, 30 }, elbows = { 70, 70 }, turn = 0, lift = -0.4, legs = 30 },
				{ 6.4, head = 20, lean = 10, right = { 20, 80 }, left = { 20, 80 }, elbows = { 30, 30 }, turn = 0, lift = 3.2, legs = -12 },
				{ 7.5, head = 10, lean = 4, right = { 90, 10 }, left = { 10, 30 }, elbows = { 45, 25 }, turn = -18, lift = 3.6, legs = -10 },
				{ 8.4, head = 35, lean = 16, right = { 170, 14 }, left = { 15, 55 }, elbows = { 10, 25 }, turn = 12, lift = 3.9, legs = -14 },
				{ 9.6, head = 4, lean = 0, right = { 12, 22 }, left = { 12, 22 }, elbows = { 20, 20 }, turn = 0, lift = 0, legs = 18 },
				{ 11, head = 0, lean = 0, right = { 0, 8 }, left = { 0, 8 }, elbows = { 5, 5 }, turn = 0, lift = 0, legs = 0 },
			},
			during = function() end,
			strike = function() end,
		},
		Spirit = {
			length = 11, ignite = 4.2, title = "MOTHER MARY", subtitle = "Our Lady of Grace", color = rgb(255, 224, 160), gentle = true, handback = 0.9,
			grade = {},
			camera = {},
			pose = { -- arms drift outward, head tips up as if listening; lift is studs off the ground
				{ 0, head = 0, lean = 0, right = { 0, 6 }, left = { 0, 6 }, elbows = { 5, 5 }, turn = 0, lift = 0, legs = 0 },
				{ 1.0, head = 10, lean = 2, right = { 4, 16 }, left = { 4, 16 }, elbows = { 10, 10 }, turn = -4, lift = 0.9, legs = -3 },
				{ 2.2, head = 20, lean = 4, right = { 8, 28 }, left = { 8, 28 }, elbows = { 15, 15 }, turn = 3, lift = 2.6, legs = -6 },
				{ 3.3, head = 26, lean = 6, right = { 12, 38 }, left = { 12, 38 }, elbows = { 18, 18 }, turn = -3, lift = 3.0, legs = -8 },
				{ 4.2, head = 32, lean = 10, right = { 6, 48 }, left = { 6, 48 }, elbows = { 8, 8 }, turn = 0, lift = 3.3, legs = -10 },
				{ 4.8, head = 16, lean = 5, right = { 10, 55 }, left = { 10, 55 }, elbows = { 10, 10 }, turn = 0, lift = 2.8, legs = -8 },
				{ 6.4, head = 22, lean = 6, right = { 15, 45 }, left = { 15, 45 }, elbows = { 15, 15 }, turn = -8, lift = 3.4, legs = -8 },
				{ 7.8, head = 14, lean = 3, right = { 85, 15 }, left = { 10, 30 }, elbows = { 15, 25 }, turn = 14, lift = 3.1, legs = -7 },
				{ 9.4, head = 6, lean = 0, right = { 25, 25 }, left = { 25, 25 }, elbows = { 35, 35 }, turn = 0, lift = 1.4, legs = -4 },
				{ 10.4, head = 0, lean = 0, right = { 6, 14 }, left = { 6, 14 }, elbows = { 10, 10 }, turn = 0, lift = 0, legs = 0 },
				{ 11, head = 0, lean = 0, right = { 0, 8 }, left = { 0, 8 }, elbows = { 5, 5 }, turn = 0, lift = 0, legs = 0 },
			},
			during = function() end,
			strike = function() end,
		},
		Void = {
			length = 18, ignite = 10, title = "THE GRIM REAPER", subtitle = "Nothing escapes", color = rgb(190, 100, 255), shake = 0.5,
			grade = { TintColor = rgb(228, 214, 255), Saturation = -0.12, Contrast = 0.28, Brightness = -0.04 },
			-- A key flagged true is a cut, and the key before it is where the last shot ends.
			camera = {
				{ 0, V(0, -2.3, -10), V(0, -1, 0), 58 }, { 1.6, V(5, -1.8, -6.5), V(0, -0.5, 0), 50 }, { 2.95, V(2, -2.4, -4.8), V(0, 0, 0), 44 },
				{ 3, V(6, -2.3, -11), V(0, 0, 0), 68, true }, { 4.55, V(6, -1.5, -13), V(0, 0, 0), 92 },
				{ 4.6, V(3, 2.4, -7), V(0, 3, 20), 62, true }, { 7.55, V(-13, -4, -32), V(0, 7, 40), 74 },
				{ 7.6, V(2.5, 2.2, -7.5), V(0, 1.5, 0), 46, true }, { 8.9, V(0.4, 2.3, -4.8), V(0, 2.4, 0), 33 },
				{ 8.95, V(10, 1, -6), V(0, 0.8, 0), 55, true }, { 9.95, V(6, 0, -7), V(0, 0.8, 0), 40 },
				{ 10, V(0, -5, -24), V(0, 3, 0), 78, true }, { 11.9, V(0, -9, -42), V(0, 7, 25), 82 },
				{ 11.95, V(-18, 2, -17), V(0, 3, 10), 70, true }, { 14, V(15, 5, -19), V(0, 4, 12), 66 },
				{ 14.05, V(3, -4, -10), V(0, 1.5, 0), 62, true }, { 15.95, V(0, -2, -14), V(0, 3, 10), 58 },
				{ 16, V(7, -2.2, -13), V(0, 0, 0), 68, true }, { 16.9, V(4, -2.3, -9), V(0, -0.5, 0), 55 }, { 18, V(0, -1, -10), V(0, 0, 0), 62 },
			},
			pose = {
				{ 0, head = -30, lean = -8, right = { 0, 8 }, left = { 0, 8 }, elbows = { 0, 0 }, turn = 0, lift = 0, legs = 0 },
				{ 1.4, head = -42, lean = -18, right = { 20, 22 }, left = { 20, 22 }, elbows = { 65, 65 }, turn = 0, lift = 0, legs = 8 },
				{ 2.9, head = -30, lean = -36, right = { -35, 28 }, left = { -35, 28 }, elbows = { 40, 40 }, turn = 0, lift = 0, legs = 40 },
				{ 3.15, head = 40, lean = 8, right = { 176, 8 }, left = { -15, 18 }, elbows = { 0, 10 }, turn = 0, lift = 0, legs = -6 },
				{ 4.6, head = 40, lean = 8, right = { 176, 8 }, left = { -15, 18 }, elbows = { 0, 10 }, turn = 0, lift = 0, legs = -6 },
				{ 6, head = 8, lean = 12, right = { 25, 55 }, left = { 38, 38 }, elbows = { 30, 48 }, turn = 18, lift = 0, legs = 10 },
				{ 7.55, head = 22, lean = 14, right = { 12, 70 }, left = { 20, 60 }, elbows = { 20, 30 }, turn = -12, lift = 0, legs = 6 },
				{ 8.4, head = -32, lean = -16, right = { 70, -38 }, left = { 70, -38 }, elbows = { 120, 120 }, turn = 0, lift = 0, legs = 24 },
				{ 9.9, head = -46, lean = -30, right = { 78, -45 }, left = { 78, -45 }, elbows = { 138, 138 }, turn = 0, lift = 0, legs = 40 },
				{ 10.2, head = 46, lean = 34, right = { -18, 98 }, left = { -18, 98 }, elbows = { 0, 0 }, turn = 0, lift = 0, legs = -15 },
				{ 11.95, head = 30, lean = 18, right = { 5, 92 }, left = { 5, 92 }, elbows = { 15, 15 }, turn = 0, lift = 0, legs = -10 },
				{ 14, head = -8, lean = 0, right = { 112, 22 }, left = { 5, 34 }, elbows = { 12, 25 }, turn = -22, lift = 0, legs = -6 },
				{ 15.95, head = -14, lean = -4, right = { 20, 42 }, left = { 20, 42 }, elbows = { 30, 30 }, turn = 0, lift = 0, legs = -6 },
				{ 16.35, head = -28, lean = -26, right = { 35, 28 }, left = { -25, 62 }, elbows = { 25, 35 }, turn = 0, lift = 0, legs = 40 },
				{ 17, head = -20, lean = -20, right = { 30, 25 }, left = { -20, 50 }, elbows = { 25, 30 }, turn = 0, lift = 0, legs = 32 },
				{ 18, head = 0, lean = 0, right = { 0, 8 }, left = { 0, 8 }, elbows = { 0, 0 }, turn = 0, lift = 0, legs = 0 },
			},
			during = function() end,
			strike = function() end,
		},
		Storm = {
			length = 11, ignite = 4.2, title = "Our One and Only Saviour", subtitle = "Walking on the Water",
			color = rgb(255, 226, 168), gentle = true, handback = 0.9,
			grade = {},
			camera = {},
			pose = { -- you look up as the water climbs, arms opening
				{ 0, head = 0, lean = 0, right = { 0, 8 }, left = { 0, 8 }, elbows = { 5, 5 }, turn = 0, lift = 0, legs = 0 },
				{ 2.2, head = 15, lean = 3, right = { 10, 25 }, left = { 10, 25 }, elbows = { 15, 15 }, turn = 0, lift = 0.3, legs = 0 },
				{ 4.2, head = 30, lean = 8, right = { 15, 50 }, left = { 15, 50 }, elbows = { 10, 10 }, turn = 0, lift = 1.2, legs = -6 },
				{ 10, head = 0, lean = 0, right = { 0, 8 }, left = { 0, 8 }, elbows = { 5, 5 }, turn = 0, lift = 0, legs = 0 },
				{ 11, head = 0, lean = 0, right = { 0, 8 }, left = { 0, 8 }, elbows = { 5, 5 }, turn = 0, lift = 0, legs = 0 },
			},
			during = function() end,
			strike = function() end,
		},
	}

	-- Set pieces: big shapes that live for the whole cutscene ---------------------
	local function smooth(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
	local function punch(x) -- shoots out, overshoots, settles
		x = math.clamp(x, 0, 1)
		local u = x - 1
		return x <= 0 and 0 or 1 + 2.7 * u ^ 3 + 1.7 * u ^ 2
	end
	local function make(className, color, alpha)
		return new(className, { Adornee = workspace.Terrain, Color3 = color, Transparency = alpha or 0, Visible = false }, folder)
	end
	local function ball(a, pos, radius)
		a.Visible = radius > 0.01
		a.CFrame, a.Radius = CFrame.new(pos), radius
	end
	local function bar(a, from, to, width)
		local length = (to - from).Magnitude
		a.Visible = width > 0.005 and length > 0.01
		if not a.Visible then return end
		a.CFrame, a.Size = CFrame.lookAt((from + to) / 2, to), V(width, width, length)
	end
	local function disc(a, cf, radius, width)
		a.Visible = radius > 0.05
		a.CFrame, a.Radius, a.InnerRadius, a.Height = cf, radius, math.max(radius - width, 0), 0.05
	end

	-- A magic circle: rings, a star and ticks. Works on the floor or in the sky.
	local function sigil(color, accent, size)
		local rings, lines = {}, {}
		for i = 1, 4 do rings[i] = make("CylinderHandleAdornment", i % 2 == 0 and accent or color, 0.1) end
		for i = 1, 36 do lines[i] = make("BoxHandleAdornment", i <= 12 and accent or color, 0.15) end
		return function(centre, spin, grow)
			for i, ratio in ipairs({ 1, 0.9, 0.55, 0.25 }) do
				disc(rings[i], CFrame.new(centre) * FLAT, size * ratio * grow, size * 0.025)
			end
			local function point(a, r) return centre + V(math.cos(a) * r, 0, math.sin(a) * r) * grow end
			for i = 0, 11 do
				local a = i / 12 * math.pi * 2 + spin
				bar(lines[i + 1], point(a, size * 0.9), point(a + math.pi * 5 / 6, size * 0.9), size * 0.012 * grow)
			end
			for i = 0, 23 do
				local a = i / 24 * math.pi * 2 - spin * 1.7
				bar(lines[i + 13], point(a, size * 0.91), point(a, size * (i % 3 == 0 and 1.15 or 1.02)), size * 0.02 * grow)
			end
		end
	end

	-- Jagged glowing fractures that race outwards along the floor.
	local function cracks(color, core)
		local pieces = {}
		for arm = 1, 9 do
			local angle = arm / 9 * math.pi * 2 + math.random() * 0.4
			local previous = V(0, 0, 0)
			for step = 1, 6 do
				local a = angle + (math.random() - 0.5) * 0.9
				local point = previous + V(math.cos(a), 0, math.sin(a)) * (1.3 + math.random())
				table.insert(pieces, { from = previous, to = point, step = step, glow = make("BoxHandleAdornment", color, 0.35), line = make("BoxHandleAdornment", core) })
				previous = point
			end
		end
		return function(floor, progress, pulse)
			for _, p in ipairs(pieces) do
				local k = math.clamp(progress * 6 - p.step + 1, 0, 1)
				local width = 0.34 * (1 - p.step / 8) * pulse
				local from, to = floor + p.from, floor + p.from:Lerp(p.to, k)
				bar(p.glow, from, to, k > 0 and width or 0)
				bar(p.line, from + V(0, 0.08, 0), to + V(0, 0.08, 0), k > 0 and width * 0.35 or 0)
			end
		end
	end

	-- Chunks of ground that break loose, float and tumble. Real parts, never solid.
	local function rubble(count, material, color)
		local rocks = {}
		for i = 1, count do
			local size = 0.3 + math.random() * 0.8
			local rock = new("Part", {
				Size = V(size, size * 0.7, size * 0.9), Material = material, Color = color, Transparency = 1,
				Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			}, folder)
			rocks[i] = { part = rock, angle = math.random() * math.pi * 2, radius = 3 + math.random() * 7, height = 1 + math.random() * 5, speed = math.random() - 0.5 }
		end
		return function(floor, t, rise, scatter)
			for _, r in ipairs(rocks) do
				local a = r.angle + t * r.speed * 0.8
				local radius = r.radius + scatter * 9
				r.part.Transparency = rise > 0.02 and 0 or 1
				r.part.CFrame = CFrame.new(floor + V(math.cos(a) * radius, r.height * rise + math.sin(t * 2 + r.angle) * 0.25, math.sin(a) * radius))
					* CFrame.Angles(t * r.speed * 3, a, t * r.speed * 2)
			end
		end
	end

	-- A pair of huge feathered wings behind the character.
	local function greatWings(inner, outer, pairsOf)
		local feathers = {}
		for tier = 1, pairsOf do
			for _, side in ipairs({ -1, 1 }) do
				for i = 1, 14 do
					local k = (i - 1) / 13
					table.insert(feathers, { side = side, tier = tier, k = k, bar = make("BoxHandleAdornment", inner:Lerp(outer, k), 0.12), glow = make("BoxHandleAdornment", outer, 0.7) })
				end
			end
		end
		return function(o, t, open, lift)
			for _, f in ipairs(feathers) do
				local show = punch(open * 1.6 - f.k * 0.5 - (f.tier - 1) * 0.1)
				local beat = math.sin(t * 2.6 - f.k * 1.4 - f.tier) * 0.12
				local angle = rad(62 - (f.tier - 1) * 48) + beat - f.k * 0.35
				local reach = (1 + f.k * 6.5) * (1 - (f.tier - 1) * 0.18) * show
				local root = V(f.side * 0.4, 0.8 + lift, 0.9)
				local joint = root + V(f.side * math.cos(angle) * reach, math.sin(angle) * reach, f.k * 0.8)
				local length = (2 + math.sin(f.k * math.pi * 0.8) * 3) * show
				local tip = joint + V(f.side * f.k * 0.7, -1, 0.1).Unit * length
				bar(f.bar, o:PointToWorldSpace(joint), o:PointToWorldSpace(tip), 0.2 * show)
				bar(f.glow, o:PointToWorldSpace(joint), o:PointToWorldSpace(tip), 0.55 * show)
			end
		end
	end

	local sets = {}


	sets.Inferno = function() -- all of Inferno's scenery lives in AuraCutscenes.Inferno
		return function() end
	end

	sets.Spirit = function() -- all of Spirit's scenery lives in AuraCutscenes.Spirit
		return function() end
	end

	sets.Storm = function() -- all of the flood lives in AuraCutscenes.Storm
		return function() end
	end

	-- Manga-style streaks bursting from the middle of the screen.
	local function speedLines(color)
		for i = 1, 36 do
			local a = i / 36 * math.pi * 2 + math.random() * 0.15
			local dir = Vector2.new(math.cos(a), math.sin(a))
			local from = 0.2 + math.random() * 0.15
			local streak = panel({
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + dir.X * from, 0.5 + dir.Y * from),
				Size = UDim2.new(0, 60 + math.random() * 180, 0, 2 + math.random() * 4), Rotation = math.deg(a),
				BackgroundColor3 = i % 3 == 0 and color or Theme.White, BackgroundTransparency = 0.1, ZIndex = 2,
			})
			Tween(streak, 0.45, { Position = UDim2.fromScale(0.5 + dir.X * 0.75, 0.5 + dir.Y * 0.75), BackgroundTransparency = 1 })
			task.delay(0.5, function() streak:Destroy() end)
		end
	end

	-- Void: leap into space, draw in the black hole, then let it all out -----------
	-- You are never moved. A local copy of your character performs, so nothing replicates.
	local VOID = { launch = 3, space = 4.6, ignite = 10, back = 16 }

	local function hiddenPart(size, color, material, parent, cf)
		return new("Part", {
			Size = size, Color = color, Material = material, CFrame = cf or CFrame.new(),
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		}, parent)
	end

	local function copyCharacter(character, parent)
		local was = character.Archivable
		character.Archivable = true
		local body = character:Clone()
		character.Archivable = was
		for _, d in ipairs(body:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("Animator") or d:IsA("Tool") or d:IsA("ForceField") or d:IsA("BillboardGui") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = d.Name == "HumanoidRootPart", false, false, false
			end
		end
		local humanoid = body:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.EvaluateStateMachine = false
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
		local head = body:FindFirstChild("Head")
		if head and FX.on("headless") then head.Transparency = 1 end
		body.Parent = parent
		return body
	end

	-- A black box, stars and nebula clouds. Built unparented, shown on arrival.
	local function deepSpace(stage)
		local sky = new("Folder", { Name = "Space" }, nil)
		for _, axis in ipairs({ V(1, 0, 0), V(-1, 0, 0), V(0, 1, 0), V(0, -1, 0), V(0, 0, 1), V(0, 0, -1) }) do
			local size = V(1004, 1004, 1004) - V(math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z)) * 1000
			hiddenPart(size, Theme.Black, Enum.Material.Neon, sky, CFrame.new(stage + axis * 500))
		end
		local tints = { rgb(255, 255, 255), rgb(190, 170, 255), rgb(150, 200, 255), rgb(255, 215, 235) }
		for i = 1, 650 do
			local dir = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
			if i % 3 == 0 then dir = V(dir.X, dir.Y * 0.15 + dir.X * 0.35, dir.Z).Unit end -- a galactic band
			local s = i % 41 == 0 and 3 or 0.5 + math.random() * 1.1
			local star = hiddenPart(V(s, s, s), tints[i % #tints + 1], Enum.Material.Neon, sky, CFrame.new(stage + dir * (420 + math.random() * 50)))
			star.Shape = Enum.PartType.Ball
		end
		local function cloud(at, size, color, alpha)
			local anchor = hiddenPart(V(1, 1, 1), color, Enum.Material.SmoothPlastic, sky, CFrame.new(at))
			anchor.Transparency = 1
			local gui_ = new("BillboardGui", { Size = UDim2.fromScale(size, size), LightInfluence = 0 }, anchor)
			return new("ImageLabel", {
				BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = "rbxasset://textures/particles/smoke_main.dds",
				ImageColor3 = color, ImageTransparency = alpha, Rotation = math.random(0, 359),
			}, gui_)
		end
		for i = 1, 22 do
			local at = stage + V((math.random() - 0.5) * 520, (math.random() - 0.4) * 260, 190 + math.random() * 170)
			cloud(at, 110 + math.random() * 130, ({ rgb(90, 20, 170), rgb(35, 40, 140), rgb(150, 30, 130) })[i % 3 + 1], 0.82)
		end
		return sky
	end

	-- Event horizon, photon ring, accretion disc, the lensed halo, jets and doomed rocks.
	local function blackHole(o, at, R, sky)
		local HOT, MID, COLD = rgb(255, 235, 255), rgb(190, 85, 255), rgb(55, 5, 125)
		local function heat(k) return k < 0.4 and HOT:Lerp(MID, k / 0.4) or MID:Lerp(COLD, (k - 0.4) / 0.6) end
		local core = hiddenPart(V(R, R, R) * 2, Theme.Black, Enum.Material.Neon, sky, CFrame.new(at))
		core.Shape = Enum.PartType.Ball

		local photon, matter, lens, jets, rocks = {}, {}, {}, {}, {}
		for i = 1, 7 do photon[i] = make("CylinderHandleAdornment", HOT:Lerp(MID, (i - 1) / 6), i == 1 and 0 or 0.35 + i * 0.08) end
		for i = 1, 340 do
			local k = (i / 340) ^ 0.85
			matter[i] = { a = make("BoxHandleAdornment", heat(math.clamp(k + (math.random() - 0.5) * 0.2, 0, 1))), k = k, angle = i * 2.39996, r = R * (1.35 + k * 2.4) }
		end
		for i = 1, 130 do
			local k = math.random()
			lens[i] = { a = make("BoxHandleAdornment", heat(k)), k = k, phase = math.random(), top = i % 3 ~= 0 }
		end
		for i = 1, 4 do jets[i] = make("BoxHandleAdornment", i <= 2 and HOT or MID, i <= 2 and 0.25 or 0.75) end
		for i = 1, 45 do
			local s = 0.6 + math.random() * 1.8
			rocks[i] = { part = hiddenPart(V(s, s, s), rgb(45, 25, 70), Enum.Material.Slate, sky), size = s, phase = math.random(), angle = math.random() * 6.3 }
		end
		local plane = CFrame.new(at) * o.Rotation * CFrame.Angles(0, 0, rad(13)) * CFrame.Angles(rad(81), 0, 0)

		return function(t, shown, flare, push)
			core.Size = V(R, R, R) * 2
			local face = CFrame.lookAt(at, workspace.CurrentCamera.CFrame.Position) * CFrame.Angles(0, 0, rad(-13))
			for i, ring_ in ipairs(photon) do
				disc(ring_, face, shown and R * (1.015 + (i - 1) * 0.028 * (1 + flare)) or 0, R * (i == 1 and 0.035 or 0.05))
			end
			for i, m in ipairs(matter) do
				local r = m.r * (1 + push * math.sin(m.k * 9 - t * 7) * 0.12 + push * 0.15)
				local a = m.angle + t * 2.6 / (m.r / R) ^ 1.5
				local arc = 0.16 + (1 - m.k) * 0.3
				local function point(x) return plane * V(math.cos(x) * r, math.sin(x) * r, 0) end
				bar(m.a, point(a), point(a + arc), shown and R * (0.012 + (i % 5) * 0.006) * (1 + flare * 0.6) or 0)
				-- the side rushing towards you burns brighter
				m.a.Transparency = math.clamp(0.05 + m.k * 0.35 + (1 + math.cos(a)) * 0.2 - flare * 0.3, 0, 0.9)
			end
			-- Light from the far side of the disc, bent up and over the hole.
			for _, l in ipairs(lens) do
				local turn = (l.phase + t * (0.22 - l.k * 0.1)) % 1
				local a = turn * math.pi + (l.top and 0 or math.pi)
				local r = R * (1.12 + l.k * (l.top and 0.75 or 0.3))
				local function point(x) return face * V(math.cos(x) * r, math.sin(x) * r, 0) end
				bar(l.a, point(a), point(a + 0.2), shown and R * 0.022 * (1 + flare) or 0)
				l.a.Transparency = math.clamp(0.15 + l.k * 0.55 + (1 - math.sin(turn * math.pi)) * 0.4, 0, 1)
			end
			local normal = plane.LookVector
			for i, jet in ipairs(jets) do
				local dir = i % 2 == 0 and normal or -normal
				local length = R * (3.5 + math.sin(t * 11 + i) * 0.3 + flare * 3)
				bar(jet, at + dir * R, at + dir * length, shown and R * (i <= 2 and 0.05 or 0.2) * (1 + flare) or 0)
			end
			for _, r in ipairs(rocks) do
				local life = (r.phase + t * 0.09) % 1
				local radius = R * (1 + (1 - life) ^ 1.5 * 4)
				local a = r.angle + life ^ 2 * 9
				local pos = plane * V(math.cos(a) * radius, math.sin(a) * radius, 0)
				local tangent = plane:VectorToWorldSpace(V(-math.sin(a), math.cos(a), 0))
				local stretch = 1 + life ^ 4 * 6 -- spaghettification
				r.part.Size = V(r.size / stretch ^ 0.5, r.size / stretch ^ 0.5, r.size * stretch) * (1 - life ^ 6 * 0.8)
				r.part.CFrame = CFrame.lookAt(pos, pos + tangent)
			end
		end, plane
	end

	sets.Void = function(o, floor, ignite, character)
		local BLACK, PURPLE, PALE = rgb(0, 0, 0), rgb(135, 35, 225), rgb(235, 180, 255)
		local root = character:FindFirstChild("HumanoidRootPart")
		local body = copyCharacter(character, folder)
		local bodyRoot = body:FindFirstChild("HumanoidRootPart")
		local start = root.CFrame
		local stage = start.Position + V(0, 3000, 0)
		local stageFrame = CFrame.new(stage) * o.Rotation
		local holeAt = stageFrame:PointToWorldSpace(V(0, 16, 105))

		local sky = deepSpace(stage)
		local hole, holePlane = blackHole(o, holeAt, 15, sky)

		-- Takeoff and landing pieces.
		local fracture = cracks(PURPLE, PALE)
		local rocks = rubble(34, Enum.Material.Slate, rgb(22, 14, 32))
		local sea = make("CylinderHandleAdornment", BLACK, 0.1)
		local ripples = {}
		for i = 1, 5 do ripples[i] = make("CylinderHandleAdornment", PURPLE, 0.2) end

		-- Space pieces.
		local stream, flames = {}, {}
		for i = 1, 70 do
			stream[i] = { a = make("BoxHandleAdornment", i % 3 == 0 and PALE or PURPLE, 0.1), phase = math.random(), angle = math.random() * 6.3, r = 20 + math.random() * 30 }
		end
		for i = 1, 130 do
			local dir = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
			flames[i] = { a = make("SphereHandleAdornment", i % 4 == 0 and PALE or (i % 2 == 0 and PURPLE or BLACK)), dir = dir, phase = math.random() }
		end
		local point_, pointGlow = make("SphereHandleAdornment", BLACK), make("SphereHandleAdornment", PURPLE, 0.55)
		local veil = make("SphereHandleAdornment", BLACK, 0.8)
		local shell = hiddenPart(V(1, 1, 1), PURPLE, Enum.Material.ForceField, folder)
		shell.Shape, shell.Transparency = Enum.PartType.Ball, 1
		local rimPart = hiddenPart(V(1, 1, 1), PURPLE, Enum.Material.SmoothPlastic, folder)
		rimPart.Transparency = 1
		local rim = new("PointLight", { Color = rgb(175, 80, 255), Range = 16, Brightness = 0 }, rimPart)

		-- The Grim Reaper takes your place in space, with his own cold lighting.
		local reaper = state.makeReaper(folder, 1.25)
		local function lamp(color, range)
			local host = hiddenPart(V(0.2, 0.2, 0.2), color, Enum.Material.SmoothPlastic, folder)
			host.Transparency = 1
			return host, new("PointLight", { Color = color, Range = range, Brightness = 0, Shadows = false }, host)
		end
		local keyHost, keyLight = lamp(rgb(214, 206, 255), 14)
		local backHost, backLight = lamp(rgb(150, 70, 255), 16)
		local soul = hiddenPart(V(0.34, 0.34, 0.34), rgb(196, 140, 255), Enum.Material.Neon, folder)
		soul.Shape, soul.Transparency = Enum.PartType.Ball, 1
		local soulLight = new("PointLight", { Color = rgb(170, 100, 255), Range = 8, Brightness = 0 }, soul)

		-- Your real character is hidden on your screen only, then put back exactly.
		local hidden, detached, fog = {}, {}, nil
		local function hideReal()
			for _, d in ipairs(character:GetDescendants()) do
				if d:IsA("BasePart") or d:IsA("Decal") then
					if hidden[d] == nil then hidden[d] = d.LocalTransparencyModifier end
					d.LocalTransparencyModifier = 1
				end
			end
		end
		local function leaveSpace()
			sky.Parent = nil
			for obj, parent in pairs(detached) do pcall(function() obj.Parent = parent end) end
			table.clear(detached)
			if fog then Lighting.FogStart, Lighting.FogEnd, fog = fog[1], fog[2], nil end
		end
		local function enterSpace()
			for _, child in ipairs(Lighting:GetChildren()) do
				if child:IsA("Sky") or child:IsA("Atmosphere") or child:IsA("DepthOfFieldEffect") or child:IsA("SunRaysEffect") then
					detached[child] = Lighting
					child.Parent = nil
				end
			end
			fog = { Lighting.FogStart, Lighting.FogEnd }
			Lighting.FogStart, Lighting.FogEnd = 1e5, 1e5
			sky.Parent = folder
		end

		local done = {}
		local function once(key, at, t, fn)
			if t >= at and not done[key] then done[key] = true; fn() end
		end

		-- Where the copy is at time t.
		local function place(t)
			if t < VOID.launch then
				local crouch = smooth((t - 1.4) / 1.4)
				return start + V(0, -0.9 * crouch, 0)
			elseif t < VOID.space then
				local k = (t - VOID.launch) / (VOID.space - VOID.launch)
				return start + V(0, k ^ 2.2 * 320, 0)
			elseif t < VOID.back then
				local arrive = 1 - (1 - math.clamp((t - VOID.space) / 2.4, 0, 1)) ^ 3
				local recoil = t > ignite and (1 - math.exp(-(t - ignite) * 3)) * 2.5 or 0
				return CFrame.new(stage + V(0, -22 * (1 - arrive) + math.sin(t * 1.4) * 0.3 + recoil, 0)) * start.Rotation
			end
			local fall = math.clamp((t - VOID.back) / 0.35, 0, 1)
			local crouch = fall * (1 - smooth((t - VOID.back - 0.8) / 0.8))
			return start + V(0, 70 * (1 - fall ^ 2) - crouch, 0)
		end

		local function animate(t)
			local tau = t - ignite
			local inSpace = t >= VOID.space and t < VOID.back
			bodyRoot.CFrame = place(t)
			hideReal()
			local at = bodyRoot.Position
			local chest = at + V(0, 0.5, 0)

			once("launch", VOID.launch, t, function()
				speedLines(PALE)
				blink(PURPLE, 0.7)
				for i = 1, 4 do shock(floor + V(0, i * 0.15, 0), 6 + i * 5, i % 2 == 0 and PALE or PURPLE, 0.5 + i * 0.2) end
				for i = 1, 50 do
					local a = i / 50 * math.pi * 2
					local out = V(math.cos(a), 0, math.sin(a))
					orb(floor + out, floor + out * (8 + math.random() * 8) + V(0, math.random() * 4, 0), 0.6, 0.05, i % 2 == 0 and BLACK or PURPLE, 0.9)
				end
			end)
			once("space", VOID.space, t, function()
				enterSpace()
				flash.BackgroundColor3, flash.BackgroundTransparency = BLACK, 0
				Tween(flash, 0.9, { BackgroundTransparency = 1 })
			end)
			once("release", ignite, t, function()
				for i = 1, 60 do
					local dir = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
					line(chest + dir * 3, chest + dir * (14 + math.random() * 26), 0.2, i % 2 == 0 and PURPLE or PALE, 0.8)
				end
			end)
			once("return", VOID.back, t, function()
				leaveSpace()
				blink(BLACK, 1)
			end)
			once("land", VOID.back + 0.35, t, function()
				blink(PALE, 0.6)
				speedLines(PURPLE)
				for i = 1, 3 do shock(floor, 5 + i * 5, PURPLE:Lerp(PALE, i / 4), 0.5 + i * 0.25) end
			end)

			-- Ground: a pool of darkness, then the earth breaking apart.
			local grounded = t < VOID.space or t >= VOID.back
			local spread = grounded and (t < VOID.space and smooth(t / 2.5) * 15 or smooth((t - VOID.back - 0.35) / 0.5) * 12) or 0
			disc(sea, CFrame.new(floor + V(0, 0.03, 0)) * FLAT, spread, spread)
			for i, ripple_ in ipairs(ripples) do
				local life = (t * 0.6 + i / 5) % 1
				disc(ripple_, CFrame.new(floor + V(0, 0.07, 0)) * FLAT, spread * (t < VOID.launch and 1 - life or life), 0.14)
			end
			local landed = t >= VOID.back + 0.35
			fracture(floor, grounded and (landed and math.clamp((t - VOID.back - 0.35) * 4, 0, 1) or math.clamp((t - 1) / 2, 0, 1)) or 0, 1 + math.sin(t * 9) * 0.3)
			rocks(floor, t, grounded and (landed and 0.35 or smooth((t - 0.6) / 2.2) * 0.6) or 0, landed and smooth((t - VOID.back - 0.35) * 2) * 0.4 or 0)

			-- Warp streaks while climbing.
			if t > VOID.launch and t < VOID.space then
				for _ = 1, 4 do
					local from = at + V((math.random() - 0.5) * 16, math.random() * 14, (math.random() - 0.5) * 16)
					line(from, from - V(0, 10 + math.random() * 14, 0), 0.09, PALE, 0.25)
				end
				orb(at - V(0, 2, 0), at - V(0, 9, 0), 1.3, 0.05, PURPLE, 0.45, 0.2)
			end

			local released = inSpace and tau >= 0
			hole(t, inSpace, released and math.exp(-tau * 1.2) or 0, released and math.exp(-tau * 0.5) or 0)
			rimPart.CFrame = CFrame.new(at + o:VectorToWorldSpace(V(0, 1.5, 3)))
			rim.Brightness = inSpace and (released and 3 or 1.2) or 0

			-- Matter torn off the disc and pulled into your chest.
			local pull = inSpace and tau < 0 and smooth((t - 6.6) / 1.4) or 0
			for i, s in ipairs(stream) do
				local life = (s.phase + t * (0.45 + smooth((t - 8) / 2) * 0.5)) % 1
				local from = holePlane * V(math.cos(s.angle) * s.r, math.sin(s.angle) * s.r, 0)
				local bend = from:Lerp(chest, 0.6) + V(math.cos(i), math.sin(i * 1.7), 0) * 12
				local function curve(k) return from:Lerp(bend, k):Lerp(bend:Lerp(chest, k), k) end
				local k = life ^ 1.6
				bar(s.a, curve(k), curve(math.min(k + 0.06, 1)), pull * (0.08 + life * 0.22))
			end

			-- The singularity held between your hands, just before it goes.
			local held = inSpace and tau < 0 and smooth((t - 8) / 1.6) or 0
			local tight = 1 - smooth((t - (ignite - 0.25)) / 0.2)
			local front = (CFrame.new(at) * o.Rotation):PointToWorldSpace(V(-0.75, 1.0, -1.6)) -- his open hand

			local appear = smooth((t - VOID.space + 0.02) / 0.05) * (1 - smooth((t - 17.2) / 0.4))
			local stand = CFrame.new(at + V(0, 0.2, 0)) * o.Rotation
			reaper(stand, t, 1 - appear, 1 + (released and math.exp(-tau * 0.7) * 2.5 or 0))
			if appear > 0.05 then
				for _, d in ipairs(body:GetDescendants()) do
					if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = 1 end
				end
			else
				for _, d in ipairs(body:GetDescendants()) do
					if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = 0 end
				end
			end
			keyHost.CFrame = stand * CFrame.new(-3, 3.5, -4)
			backHost.CFrame = stand * CFrame.new(2.2, 3, 2.6)
			keyLight.Brightness, backLight.Brightness = 1.7 * appear, 4 * appear
			soul.CFrame = CFrame.new(front)
			soul.Transparency = 1 - appear * (tau < 0 and 1 or 0)
			soulLight.Brightness = appear * (1.5 + held * 3)
			ball(point_, front, held * tight * 0.75)
			ball(pointGlow, front, held * tight * (1.05 + math.random() * 0.25))

			-- The release: a dark field, a rim of light, black fire and rolling waves.
			local open = released and punch(tau / 0.7) or 0
			local breathe = 1 + math.sin(t * 4) * 0.04
			ball(veil, chest, 0) -- nothing dims him
			shell.Size = V(1, 1, 1) * math.max(open * 17 * breathe, 0.05)
			shell.CFrame = CFrame.new(chest)
			shell.Transparency = released and 0 or 1
			for i, f in ipairs(flames) do
				local life = (f.phase + t * 0.75) % 1
				local swirl = CFrame.Angles(0, life * 2.2, life * 0.8)
				local pos = chest + swirl:VectorToWorldSpace(f.dir) * (4.5 + life * 7 * open)
				f.a.Transparency = life
				ball(f.a, pos, released and (1 - life) * (i % 2 == 0 and 0.55 or 0.85) * math.min(open, 1) or 0)
			end
			if released then
				done.wave = done.wave or ignite
				if t >= done.wave then
					done.wave = t + 0.7
					local size = 16 + math.min(1 / (tau + 0.2), 3) * 14
					for _, turn in ipairs({ CFrame.identity, CFrame.Angles(rad(65), 0, rad(30)) }) do
						fx("CylinderHandleAdornment", { CFrame = CFrame.new(chest) * turn * FLAT, Radius = 2, InnerRadius = 1.5, Height = 0.08, Color3 = PALE },
							{ Radius = size, InnerRadius = size - 0.1, Transparency = 1 }, 1.4, Enum.EasingStyle.Quint)
					end
					fx("SphereHandleAdornment", { CFrame = CFrame.new(chest), Radius = 3, Color3 = PURPLE, Transparency = 0.6 },
						{ Radius = size * 0.7, Transparency = 1 }, 1.1, Enum.EasingStyle.Quint)
				end
				if math.random() < 0.55 then -- purple lightning crawling off the field
					local previous = chest
					local dir = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
					for s = 1, 6 do
						local next_ = chest + dir * s * 1.9 + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2.4
						line(previous, next_, 0.14, s % 2 == 0 and PALE or PURPLE, 0.18)
						previous = next_
					end
				end
			end
			state.voidEyes = 0 -- his own eyes glow instead
		end

		return animate, {
			body = body,
			frame = function(t) return (t >= VOID.space and t < VOID.back) and stageFrame or o end,
			track = function(t, look) -- follow the copy up, and down again
				if (t >= VOID.launch and t < VOID.space) or (t >= VOID.back and t < VOID.back + 0.35) then return bodyRoot.Position end
				return look
			end,
			shake = function(t)
				if t < VOID.launch then return smooth((t - 1) / 2) * 0.16 end
				if t < VOID.space then return 0.3 end
				if t > ignite - 1.2 and t < ignite - 0.2 then return (t - ignite + 1.2) * 0.12 end
				if t > VOID.back + 0.35 then return 0.7 * math.max(1 - (t - VOID.back - 0.35) * 1.6, 0) end
				return 0
			end,
			cleanup = function()
				leaveSpace()
				for part, value in pairs(hidden) do part.LocalTransparencyModifier = value end
				table.clear(hidden)
			end,
		}
	end

	-- Interpolates between the pose keys that surround time t.
	-- Showpieces layered over the other four cutscenes. Each returns an update(t, centre) function.
	do
		local TAU, UP = math.pi * 2, V(0, 1, 0)
		local function upgrade(name, build)
			local original = sets[name]
			sets[name] = function(o, floor, ignite, character)
				local animate, rig = original(o, floor, ignite, character)
				local extra = build(o, floor, ignite)
				return function(t, centre, lift)
					animate(t, centre, lift)
					extra(t, rig and rig.body.HumanoidRootPart.Position or centre)
				end, rig
			end
		end
		local function many(count, className, color, alpha)
			local list = {}
			for i = 1, count do list[i] = make(className, type(color) == "function" and color(i) or color, alpha) end
			return list
		end
		local function around(a, r, y) return V(math.cos(a) * r, y or 0, math.sin(a) * r) end
		local function jitter(n) return V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * n end

		-- Divine: heaven opens. Gate, stairway, living wheels, an angel choir and a burst of glory.

		-- Inferno finale: wings of fire, a burning crown, a ring of flame and falling meteors.
		upgrade("Inferno", function(o, floor, ignite)
			local RED, ORANGE, GOLD = rgb(190, 15, 0), rgb(255, 95, 15), rgb(255, 215, 90)
			local function heat(i) return i % 3 == 0 and GOLD or i % 3 == 1 and ORANGE or RED end
			local wall = many(72, "BoxHandleAdornment", heat, 0.3)
			local meteors = {}
			for i = 1, 14 do meteors[i] = { make("SphereHandleAdornment", GOLD, 0), make("BoxHandleAdornment", ORANGE, 0.35) } end
			return function(t, at)
				local since = t - ignite
				local power = smooth((since - 0.5) / 1.2) * (1 - smooth((t - 9.4) / 0.9))
				for i, flame in ipairs(wall) do
					local a = i / 72 * TAU - t * 0.5
					local base = floor + around(a, 11)
					local height = (2 + math.abs(math.noise(i * 0.6, t * 4)) * 9) * power
					bar(flame, base, base + around(a, -0.8, height), 0.5 * power)
				end
				for i, m in ipairs(meteors) do
					local k = (t * 0.7 + i * 0.618) % 1
					local land = floor + around(i * 2.4, 13 + (i % 5) * 3)
					local dir = V(0.5, 1, 0.25).Unit
					local head = land + dir * (1 - k) * 45
					ball(m[1], head, 0.55 * power)
					bar(m[2], head, head + dir * 6, 0.45 * power)
				end
			end
		end)

		-- Spirit: a painted sky of soft clouds, parting around a warm glory.
		upgrade("Spirit", function(o, floor, ignite)
			local function puff(color, size, image)
				local anchor = new("Part", { Size = V(0.2, 0.2, 0.2), Transparency = 1, Anchored = true, CanCollide = false,
					CanQuery = false, CanTouch = false, CastShadow = false }, folder)
				local board = new("BillboardGui", { LightInfluence = 0, Size = UDim2.fromScale(size, size) }, anchor)
				return anchor, new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ImageColor3 = color, ImageTransparency = 1,
					Image = image or "rbxasset://textures/particles/smoke_main.dds", Rotation = math.random(0, 359) }, board)
			end
			local tones = { rgb(250, 238, 218), rgb(214, 190, 164), rgb(170, 156, 146), rgb(120, 146, 176) }
			local clouds = {}
			for i = 1, 60 do
				local side = i % 2 == 0 and 1 or -1
				local x = side * (3 + (i * 5.3) % 15)
				local y = -0.5 + (i * 3.7) % 15
				local z = 6 + (i * 7.1) % 12
				if i > 46 then x, y, z = ((i * 4.9) % 18) - 9, 0.4 + i % 2, 2 + (i * 1.3) % 6 end -- the bank underneath
				local anchor, image = puff(tones[i % #tones + 1], 6 + (i * 1.9) % 5)
				clouds[i] = { anchor, image, V(x, y, z), side }
			end
			local glory, light = puff(rgb(255, 236, 190), 13)
			local heart, core = puff(rgb(255, 250, 232), 7)
			return function(t)
				local shown = smooth(t / 1.6) * (1 - smooth((t - 9.8) / 1))
				local parted = smooth((t - 2.2) / 2.4)
				for i, c in ipairs(clouds) do
					local drift = V(c[4] * (parted * 2 - 2) + math.sin(t * 0.3 + i) * 0.5, math.sin(t * 0.5 + i * 2) * 0.25, 0)
					c[1].Position = floor + o:VectorToWorldSpace(c[3] + drift)
					c[2].ImageTransparency = 1 - shown * 0.7
				end
				local lit = smooth((t - 2.6) / 1.8) * shown
				local behind = floor + o:VectorToWorldSpace(V(0, 6.6, 4))
				glory.Position, heart.Position = behind, behind
				light.ImageTransparency, core.ImageTransparency = 1 - lit * 0.55, 1 - lit * 0.6
			end
		end)

		-- Void: a dying planet, an asteroid field and ancient monoliths, all dragged into the black hole.
		upgrade("Void", function(o, floor, ignite)
			local VIOLET, MAGENTA = rgb(130, 45, 235), rgb(240, 100, 255)
			local stage = CFrame.new(floor + V(0, 3003, 0)) * o.Rotation
			local hole, planetAt, R = V(0, 16, 105), V(-68, 34, 112), 24
			local parts = {}
			local function solid(size, color, material, alpha, ball)
				local p = new("Part", { Size = size, Color = color, Material = material, Transparency = 1,
					Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }, folder)
				if ball then p.Shape = Enum.PartType.Ball end
				table.insert(parts, { p, alpha or 0 })
				return p
			end
			local function spot(i, n) -- even points over a sphere
				local y = 1 - (i - 0.5) / n * 2
				local r = math.sqrt(1 - y * y)
				return V(math.cos(i * 2.39996) * r, y, math.sin(i * 2.39996) * r)
			end

			local planet = solid(V(R, R, R) * 2, rgb(46, 38, 52), Enum.Material.Slate, 0, true)
			local air = solid(V(R, R, R) * 2.12, VIOLET, Enum.Material.ForceField, 0, true)
			local cracks_ = {}
			for i = 1, 70 do
				local dir = spot(i, 70)
				local side = dir:Cross(V(0.3, 1, 0.2)).Unit
				local turn = (side * math.cos(i * 1.7) + dir:Cross(side) * math.sin(i * 1.7))
				cracks_[i] = { solid(V(0.35, 0.35, 6 + i % 5 * 2), i % 3 == 0 and MAGENTA or VIOLET, Enum.Material.Neon), dir, turn }
			end
			local chunks = {}
			for i = 1, 90 do
				local size = 4 + (i * 1.7) % 6
				chunks[i] = { solid(V(size, size * 0.8, size * 1.1), rgb(46, 38, 52), Enum.Material.Slate), spot(i, 90), 20 + (i * 13) % 40 }
			end
			local stream, field, monoliths = {}, {}, {}
			for i = 1, 70 do stream[i] = solid(V(1, 1, 1), rgb(70, 55, 78), Enum.Material.Basalt) end
			for i = 1, 80 do
				local size = 0.8 + (i * 0.73) % 3.2
				field[i] = { solid(V(size, size * 0.7, size * 1.3), rgb(38, 34, 46), Enum.Material.Basalt),
					V((i % 2 == 0 and 1 or -1) * (22 + (i * 7.7) % 40), -18 + (i * 5.9) % 46, 22 + (i * 11.3) % 75) }
			end
			for i = 1, 8 do
				local side = i % 2 == 0 and 1 or -1
				local tier = math.ceil(i / 2)
				monoliths[i] = {
					solid(V(3.2, 19, 2.2), rgb(14, 11, 20), Enum.Material.Basalt), solid(V(0.22, 14, 2.3), VIOLET, Enum.Material.Neon),
					V(side * (17 + tier * 8), -2 + tier * 2.5, 30 + tier * 11),
				}
			end

			return function(t)
				local inSpace = t >= 4.6 and t < 16
				for _, p in ipairs(parts) do p[1].Transparency = inSpace and p[2] or 1 end
				if not inSpace then return end
				local since = t - ignite
				local spin = CFrame.Angles(0.2, t * 0.12, 0.1)
				local centre = planetAt:Lerp(hole, smooth((t - 4.6) / 9) * 0.16)
				planet.CFrame = stage * CFrame.new(centre) * spin
				air.CFrame = planet.CFrame
				for i, c in ipairs(cracks_) do
					local from = centre + spin:VectorToWorldSpace(c[2]) * (R + 0.1)
					c[1].CFrame = stage * CFrame.lookAt(from, from + spin:VectorToWorldSpace(c[3]))
				end
				-- The release shatters the planet.
				if since >= 0 then
					planet.Transparency, air.Transparency = 1, 1
					for _, c in ipairs(cracks_) do c[1].Transparency = 1 end
				end
				local blast = since > 0 and 1 - math.exp(-since * 1.4) or 0
				for i, c in ipairs(chunks) do
					local p = centre + c[2] * (R * 0.8 + blast * c[3])
					p = p:Lerp(hole, smooth((since - 1.5 - i % 7 * 0.2) / 4))
					c[1].CFrame = stage * CFrame.new(p) * CFrame.Angles(t * 0.7 + i, t * 0.5, i)
					c[1].Transparency = since < 0 and 1 or (p - hole).Magnitude < 14 and 1 or 0
				end
				local toward = (hole - centre).Unit
				for i, rock in ipairs(stream) do
					local k = (i * 0.618 + t * 0.16) % 1
					local bend = V(math.sin(k * 7 + i) * 3, math.sin(k * math.pi) * 22, 0) * (1 - k * 0.5)
					local p = (centre + toward * R):Lerp(hole, k ^ 1.4) + bend
					local size = (1.6 + i % 4 * 0.6) * (1 - k * 0.8)
					rock.Size = V(size, size * 0.7, size * (1 + k * 3))
					rock.CFrame = stage * CFrame.lookAt(p, hole) * CFrame.Angles(0, 0, t * 3 + i)
					if since >= 0 then rock.Transparency = 1 end
				end
				local drag = smooth((t - 7) / 6) * 0.35
				for i, rock in ipairs(field) do
					local p = rock[2]:Lerp(hole, drag) + V(0, math.sin(t * 0.6 + i) * 0.8, 0)
					rock[1].CFrame = stage * CFrame.new(p) * CFrame.Angles(t * 0.2 + i, t * 0.15 + i * 2, i)
				end
				for i, m in ipairs(monoliths) do
					local rise = smooth((t - 4.8 - i * 0.18) / 2)
					local p = m[3] + V(0, (rise - 1) * 45 + math.sin(t * 0.8 + i) * 0.7, 0)
					local cf = stage * CFrame.lookAt(p, V(0, p.Y, 0)) * CFrame.Angles(0, 0, math.sin(t * 0.3 + i) * 0.08 + blast * (i % 2 == 0 and 0.5 or -0.5))
					m[1].CFrame, m[2].CFrame = cf, cf
				end
			end
		end)
	end

	local function poseAt(keys, t)
		local a, b = keys[1], keys[#keys]
		for i = 1, #keys - 1 do
			if t >= keys[i][1] and t <= keys[i + 1][1] then a, b = keys[i], keys[i + 1]; break end
		end
		local k = math.clamp((t - a[1]) / math.max(b[1] - a[1], 1e-3), 0, 1)
		k = k * k * (3 - 2 * k)
		local function mix(name, index)
			local x, y = a[name] or 0, b[name] or 0
			if index then x, y = (a[name] or { 0, 0 })[index], (b[name] or { 0, 0 })[index] end
			return x + (y - x) * k
		end
		local right, left = { mix("right", 1), mix("right", 2) }, { mix("left", 1), mix("left", 2) }
		local legs, lift = mix("legs"), mix("lift")
		return {
			Root = CFrame.Angles(0, rad(mix("turn")), 0) * CFrame.Angles(rad(mix("lean")), 0, 0), Neck = CFrame.Angles(rad(mix("head")), 0, 0),
			RightShoulder = CFrame.Angles(rad(right[1]), 0, rad(right[2])), LeftShoulder = CFrame.Angles(rad(left[1]), 0, rad(-left[2])),
			RightHip = CFrame.Angles(rad(math.max(legs, 0) * 1.6), 0, rad(4)), LeftHip = CFrame.Angles(rad(legs), 0, rad(-4)),
			RightKnee = CFrame.Angles(rad(-math.abs(legs) * 1.8), 0, 0), LeftKnee = CFrame.Angles(rad(-math.abs(legs)), 0, 0),
			RightElbow = CFrame.Angles(rad(mix("elbows", 1)), 0, 0), LeftElbow = CFrame.Angles(rad(mix("elbows", 2)), 0, 0),
		}, lift
	end

	local function cameraAt(keys, t)
		local a, b = keys[1], keys[#keys]
		for i = 1, #keys - 1 do
			if t >= keys[i][1] and t < keys[i + 1][1] then a, b = keys[i], keys[i + 1]; break end
		end
		if t >= keys[#keys][1] then a = keys[#keys] end
		local k = math.clamp((t - a[1]) / math.max(b[1] - a[1], 1e-3), 0, 1)
		k = b[5] and 0 or k * k * (3 - 2 * k) -- hold, then cut
		return a[2]:Lerp(b[2], k), a[3]:Lerp(b[3], k), a[4] + (b[4] - a[4]) * k
	end

	-- R15 and R6 name their joints differently.
	local ALIAS = { RootJoint = "Root", ["Right Shoulder"] = "RightShoulder", ["Left Shoulder"] = "LeftShoulder", ["Right Hip"] = "RightHip", ["Left Hip"] = "LeftHip" }

	-- AuraCutscenes: camera, lighting and effects for the three beats of every cutscene:
	-- anticipation (t < ignite), impact (hit-stop and punch) and settle (ease back out).
	local AuraCutscenes = {}
	local calm = false -- "Reduce flashing"
	local direct
	do
		local Lighting_ = game:GetService("Lighting")
		local clamp, exp, sin, cos, noise, TAU = math.clamp, math.exp, math.sin, math.cos, math.noise, math.pi * 2
		local abs = math.abs
		local WHITE = rgb(255, 255, 255)
		local SPARK, SMOKE, FIRE = "rbxasset://textures/particles/sparkles_main.dds", "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/fire_main.dds"

		local function ease(x) x = clamp(x, 0, 1); return x * x * (3 - 2 * x) end
		local function out5(x) x = 1 - clamp(x, 0, 1); return 1 - x ^ 5 end
		local function around(a, r, y) return V(cos(a) * r, y or 0, sin(a) * r) end
		local function seq(...) -- evenly spaced NumberSequence
			local values, keys = { ... }, {}
			for i, v in ipairs(values) do keys[i] = NumberSequenceKeypoint.new((i - 1) / (#values - 1), v) end
			return NumberSequence.new(keys)
		end

		-- Building blocks. Everything lives in one folder or one GUI frame, so cleanup is total.
		local function part(ctx, color, size, material, alpha, ball)
			local p = new("Part", { Size = size or V(0.2, 0.2, 0.2), Color = color, Material = material or Enum.Material.Neon, Transparency = alpha or 0,
				Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }, ctx.folder)
			if ball then new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p) end
			return p
		end
		local function emitter(ctx, host, props)
			local base = { Texture = SPARK, LightEmission = 1, LightInfluence = 0, Rate = 0, Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(1, 3),
				Size = seq(0, 0.5, 0), Transparency = seq(1, 0.1, 1), Rotation = NumberRange.new(-180, 180) }
			for k, v in pairs(props) do base[k] = v end
			local e = new("ParticleEmitter", base, host)
			table.insert(ctx.emitters, e)
			return e
		end
		local function glow(ctx, color, texture)
			local host = part(ctx, color, nil, nil, 1)
			local board = new("BillboardGui", { LightInfluence = 0, Size = UDim2.fromScale(1, 1), AlwaysOnTop = false }, host)
			local image = new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = texture or SMOKE, ImageColor3 = color, ImageTransparency = 1 }, board)
			return function(at, size, alpha, turn)
				host.Position = at
				board.Size = UDim2.fromScale(size, size)
				image.ImageTransparency, image.Rotation = alpha, turn or 0
			end
		end
		local function beam(ctx, color, width, props)
			local a, b = part(ctx, color, nil, nil, 1), part(ctx, color, nil, nil, 1)
			local from, to = new("Attachment", {}, a), new("Attachment", {}, b)
			local base = { Attachment0 = from, Attachment1 = to, Color = ColorSequence.new(WHITE, color), Width0 = width, Width1 = width,
				LightEmission = 1, LightInfluence = 0, FaceCamera = true, Segments = 1, Transparency = seq(0.3, 0.1, 0.3) }
			for k, v in pairs(props or {}) do base[k] = v end
			local object = new("Beam", base, a)
			return function(p, q, w, on)
				a.Position, b.Position = p, q
				object.Width0, object.Width1, object.Enabled = w, w, on and w > 0.01
			end
		end
		local function rays(ctx, color, count)
			local list = {}
			for i = 1, count do list[i] = make("BoxHandleAdornment", color, 0.2) end
			return list
		end

		-- Divine: a pillar of light descends, tilted halos turn and runes spiral upwards.

		-- Inferno, "Ascension from the Abyss": crawl out of the pit (0-2.2s), drink the devil's
		-- power (2.2-4.2s), then shatter the sigil and erupt (4.2-5.8s).
		AuraCutscenes.Inferno = {
			settleAt = 9.4,
			colors = { rgb(255, 94, 26), rgb(175, 8, 20), rgb(28, 18, 16) },
			ambient = rgb(85, 18, 10), top = rgb(255, 100, 20), dim = -0.75, spike = 1.7, density = 0.5, hitstop = 0.08, shake = 1.1,
			clock = 0.3, glare = 2.5, heartbeat = 0.28, onset = 0.55,
			grade = { TintColor = rgb(255, 185, 150), Saturation = 0.25, Contrast = 0.55, Brightness = 0.22 },
			camera = { -- time, position, look at, fov, roll
				{ 0, V(1.4, -2.7, -6), V(0, -2.7, 0), 58, 7 }, { 1.1, V(0.7, -2.65, -5.6), V(0, -1.7, 0), 58, 5 }, { 2.2, V(-1.2, -2.5, -8.5), V(0, 0.8, 1), 64, -3 },
				{ 3.2, V(-1.6, -1.2, -10), V(0, 2.4, 2), 56, -5 }, { 4.2, V(0, -0.2, -6.5), V(0, 1.6, 0), 38, 2 }, { 4.8, V(0, -1.2, -17), V(0, 2, 0), 60, 0 }, { 5.8, V(-4, -1.6, -16), V(0, 2, 0), 56, -2 }, { 7.1, V(0, 3, -8.5), V(0, 3.6, 0), 42, 0 },
				{ 8.4, V(4, -2, -15), V(0, 2, 0), 58, 2 }, { 9.6, V(0, -1, -17), V(0, 1.8, 0), 58, 0 }, { 11, V(3, 1.5, -10), V(0, 1.2, 0), 52, 0 } },
			build = function(ctx, s)
				local orange, crimson, coal = table.unpack(s.colors)
				local gold, black = rgb(255, 196, 60), rgb(12, 6, 6)
				local body = ctx.body
				local root = body:FindFirstChild("HumanoidRootPart")
				local humanoid = body:FindFirstChildOfClass("Humanoid")

				-- Hold the character in place, and put everything back exactly as it was.
				local wasAnchored, wasSpeed = root.Anchored, humanoid.WalkSpeed
				local start = root.CFrame
				root.Anchored, humanoid.WalkSpeed = true, 0
				-- Characters with no posable joints rise by moving the anchored root instead.
				local posable = false
				for _, d in ipairs(body:GetDescendants()) do
					if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then posable = true break end
				end
				table.insert(ctx.cleanups, function()
					if not posable then root.CFrame = start end
					root.Anchored, humanoid.WalkSpeed = wasAnchored, wasSpeed
				end)

				-- The rift: a magma core, a broken basalt rim and fissures.
				local core = part(ctx, orange, V(0.15, 1, 1))
				core.Shape = Enum.PartType.Cylinder
				local heart = part(ctx, gold, V(0.17, 1, 1))
				heart.Shape = Enum.PartType.Cylinder
				local under = new("PointLight", { Color = orange, Range = 26, Brightness = 0, Shadows = true }, core)
				local slabs = {}
				for i = 1, 44 do -- 26 outer slabs, then a lower, tighter inner layer
					local slab = new("WedgePart", { Size = V(1 + math.random() * 0.8, 0.7 + math.random() * 1.6, 1.2 + math.random()), Color = coal:Lerp(black, math.random()),
						Material = Enum.Material.Basalt, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false }, ctx.folder)
					local inner = i > 26
					if inner then slab.Size *= 0.6 end
					slabs[i] = { part = slab, angle = i / (inner and 18 or 26) * TAU + math.random() * 0.2, radius = inner and 3.1 + math.random() * 0.3 or 3.9 + math.random() * 0.9,
						tilt = inner and -0.2 - math.random() * 0.4 or 0.25 + math.random() * 0.6, rise = math.random() * 0.4, sink = inner and -0.35 or 0 }
				end
				local flares = {}
				for i = 1, 3 do flares[i] = make("CylinderHandleAdornment", i == 2 and gold or orange, 0.2) end

				-- Molten veins that spread from the chest out to every limb (R6 and R15).
				local veins = {}
				for _, limb in ipairs(body:GetChildren()) do
					if limb:IsA("BasePart") and limb ~= root and limb.Transparency < 1 then
						local delay = (limb.Position - root.Position).Magnitude * 0.3
						local x, y, z = limb.Size.X, limb.Size.Y, -limb.Size.Z / 2 - 0.02
						local points = { V(-x * 0.25, y * 0.45, z), V(x * 0.18, y * 0.05, z), V(-x * 0.12, -y * 0.45, z) }
						for i = 1, 2 do
							table.insert(veins, { limb = limb, a = points[i], b = points[i + 1], start = 2.35 + delay, part = part(ctx, orange, nil, nil, 1) })
						end
					end
				end

				-- Ember flecks drifting right past the lens.
				local lens = part(ctx, coal, V(5, 0.2, 2), nil, 1)
				local flecks = emitter(ctx, lens, { Color = ColorSequence.new(gold, crimson), Size = seq(0, 0.07, 0), Speed = NumberRange.new(0.8, 2), Lifetime = NumberRange.new(0.8, 1.5), SpreadAngle = Vector2.new(25, 25) })
				local fissures = {}
				for i = 1, 30 do
					local arm, step = (i - 1) % 10, math.floor((i - 1) / 10)
					local a = arm / 10 * TAU
					local bend = (step % 2 == 0 and 0.16 or -0.16)
					fissures[i] = { part = part(ctx, orange), from = around(a - bend, 3.6 + step * 1.6), to = around(a + bend, 5.2 + step * 1.6), far = step / 3 }
				end
				local function span(p, a, b, width)
					p.Size = V(width, width, math.max((b - a).Magnitude, 0.05))
					p.CFrame = CFrame.lookAt((a + b) / 2, b)
				end

				-- The devil: a looming silhouette with horns, eyes, a burning pentagram and two rings.
				local head = part(ctx, black, V(4.2, 4.8, 3), Enum.Material.SmoothPlastic, 1, true)
				local chest = part(ctx, black, V(11, 6, 2.5), Enum.Material.SmoothPlastic, 1, true)
				local eyes = { part(ctx, rgb(255, 20, 10), V(0.9, 0.34, 0.3), nil, 1, true), part(ctx, rgb(255, 20, 10), V(0.9, 0.34, 0.3), nil, 1, true) }
				local eyeLight = new("PointLight", { Color = rgb(255, 30, 10), Range = 22, Brightness = 0 }, eyes[1])
				local horns, crown, star, ringA, ringB = {}, {}, {}, {}, {}
				for i = 1, 16 do horns[i] = part(ctx, black, nil, Enum.Material.Glass, 1) end
				for i = 1, 11 do crown[i] = part(ctx, black, nil, Enum.Material.Basalt, 1) end
				for i = 1, 5 do star[i] = beam(ctx, crimson, 0.35, { Color = ColorSequence.new(gold, crimson), Transparency = seq(0, 0) }) end
				for i = 1, 36 do ringA[i] = part(ctx, orange, nil, nil, 1) end
				for i = 1, 24 do ringB[i] = part(ctx, crimson, nil, nil, 1) end
				local shatter = {}
				for i = 1, 36 do shatter[i] = part(ctx, i % 2 == 0 and crimson or orange, V(0.2, 1, 0.1), nil, 1) end

				-- Siphon: jagged crimson tendrils with gold cores, and embers drawn into the chest.
				local tendrils = {}
				for i = 1, 6 do
					tendrils[i] = { points = {} }
					for j = 1, 8 do tendrils[i][j] = { beam(ctx, crimson, 0.8, { Color = ColorSequence.new(crimson), Transparency = seq(0.25, 0.25) }), beam(ctx, gold, 0.2) } end
				end
				local well = part(ctx, orange, V(12, 12, 12), nil, 1, false)
				local siphon = emitter(ctx, well, { Shape = Enum.ParticleEmitterShape.Sphere, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
					LockedToPart = true, Color = ColorSequence.new(gold, crimson), Size = seq(0.1, 0.5, 0), Speed = NumberRange.new(9, 9), Lifetime = NumberRange.new(0.66, 0.66) })

				local rim = new("Highlight", { FillColor = orange, OutlineColor = gold, FillTransparency = 1, OutlineTransparency = 1, DepthMode = Enum.HighlightDepthMode.Occluded }, ctx.folder)
				rim.Adornee = body

				-- Ash past the lens, the eruption's vortex, shockwaves and twin flame pillars.
				local bed = part(ctx, coal, V(10, 0.2, 10), nil, 1)
				local embers = emitter(ctx, bed, { Color = ColorSequence.new(gold, crimson), Size = seq(0.05, 0.22, 0), Speed = NumberRange.new(1.5, 5), Lifetime = NumberRange.new(1.2, 2.2), SpreadAngle = Vector2.new(30, 30) })
				local ash = emitter(ctx, bed, { Texture = SMOKE, LightEmission = 0, Color = ColorSequence.new(orange, black), Size = seq(0.1, 0.3, 0.12), Transparency = seq(0.2, 0.2, 1), Speed = NumberRange.new(1, 3), Lifetime = NumberRange.new(2, 3), SpreadAngle = Vector2.new(40, 40) })
				local waves = {}
				for i = 1, 3 do waves[i] = make("CylinderHandleAdornment", i == 2 and gold or orange, 0.1) end
				local vortex = {}
				for i = 1, 70 do vortex[i] = part(ctx, i % 4 == 0 and coal or orange:Lerp(crimson, (i % 6) / 5), V(0.18, 0.8, 0.18), nil, 1) end
				local pillars = {}
				for i = 1, 2 do
					local foot = part(ctx, orange, V(2, 0.2, 2), nil, 1)
					pillars[i] = { foot = foot,
						fire = emitter(ctx, foot, { Texture = FIRE, Color = ColorSequence.new(gold, crimson), Size = seq(1.5, 3, 0), Speed = NumberRange.new(20, 34), Lifetime = NumberRange.new(0.5, 0.9), SpreadAngle = Vector2.new(5, 5) }),
						outer = beam(ctx, crimson, 3, { Color = ColorSequence.new(orange, crimson), Transparency = seq(0.2, 0.5, 1) }),
						inner = beam(ctx, gold, 1, { Transparency = seq(0, 0.2, 1) }),
						light = new("PointLight", { Color = orange, Range = 30, Brightness = 0 }, foot) }
				end

				-- You rise as Lucifer: your own character is hidden on your screen only.
				local lucifer = state.makeLucifer(ctx.folder, 1.3)
				local faded = {}
				local function showAvatar(visible)
					if visible then
						for d, value in pairs(faded) do d.LocalTransparencyModifier = value end
						table.clear(faded)
						return
					end
					for _, d in ipairs(body:GetDescendants()) do
						if d:IsA("BasePart") or d:IsA("Decal") then
							if faded[d] == nil then faded[d] = d.LocalTransparencyModifier end
							d.LocalTransparencyModifier = 1
						end
					end
				end
				table.insert(ctx.cleanups, function() showAvatar(true) end)
				-- the burning sun behind his horns, and the fire at his feet
				local halo = { glow(ctx, rgb(255, 130, 30)), glow(ctx, rgb(255, 224, 130)) }
				local hearth = part(ctx, orange, V(6, 0.2, 3), nil, 1)
				local blaze = emitter(ctx, hearth, { Texture = FIRE, Color = ColorSequence.new(gold, crimson), Size = seq(1.2, 1.8, 0),
					Transparency = seq(0.3, 0.45, 1), Speed = NumberRange.new(2, 5), Lifetime = NumberRange.new(0.6, 1.1) })

				local jagClock = 1
				return function(t, f)
					local floor, frame = f.floor, ctx.origin
					local function world(x, y, z) return floor + frame:VectorToWorldSpace(V(x, y, z)) end
					local open = out5(t / 0.7)
					local close = ease((t - 9.5) / 1) -- the rift seals as you stand
					local since = f.since
					local beat = sin(t * TAU * 1.7) ^ 8

					if not posable then
						local rise = -4.5 * (1 - ease(t / 2.2))
						root.CFrame = start * CFrame.new(0, rise, 0) * CFrame.Angles(rad(-35 * (1 - ease((t - 0.4) / 1.8))), 0, 0)
					end

					local width = 7.4 * open * (1 - close)
					core.Size, heart.Size = V(0.15, width, width), V(0.17, width * 0.5, width * 0.5)
					core.CFrame = CFrame.new(floor + V(0, 0.02, 0)) * CFrame.Angles(0, 0, rad(90))
					heart.CFrame = core.CFrame + V(0, 0.03 + sin(t * 9) * 0.01, 0)
					core.Color = crimson:Lerp(orange, 0.5 + noise(t * 4, 0.5))
					core.Transparency, heart.Transparency = close, 0.25 + noise(t * 6, 2.5) * 0.3 + close
					under.Brightness = (3 + noise(t * 11, 0.7) * 3 + f.impact * 8) * (1 - close)
					for _, b in ipairs(slabs) do
						local up = out5((t - b.rise) / 0.5) * (1 - close)
						local pos = floor + around(b.angle, b.radius * open + f.impact * 0.8, -1.2 + up * 1.4 + b.sink * up)
						b.part.CFrame = CFrame.lookAt(pos, V(floor.X, pos.Y, floor.Z)) * CFrame.Angles(-b.tilt * up, 0, 0)
						b.part.Transparency = close
					end
					for i, c in ipairs(fissures) do
						local reach = ease((t - 0.2 - c.far) / 0.5)
						span(c.part, floor + c.from + V(0, 0.05, 0), floor + c.from:Lerp(c.to, reach) + V(0, 0.05, 0), 0.22 * (1 - c.far * 0.6))
						c.part.Transparency = reach <= 0 and 1 or math.max(close, 0.35 - sin(t * 7 - c.far * 6) * 0.35)
					end

					for i, ring_ in ipairs(flares) do -- molten rings flaring off the rim
						local life = (t * 1.1 + i / 3) % 1
						local fade = 1 - ease((t - 2.1) / 0.5)
						disc(ring_, CFrame.new(floor + V(0, 0.1 + i * 0.03, 0)) * FLAT, (3.7 + life * 3) * open * (fade > 0 and 1 or 0), 0.5 * (1 - life) * fade + 0.02)
						ring_.Transparency = life
					end
					for _, v in ipairs(veins) do
						local reach = ease((t - v.start) / 0.45)
						local alive = reach > 0 and f.settle < 0.98 and v.limb.Parent ~= nil
						if alive then
							local from = v.limb.CFrame:PointToWorldSpace(v.a)
							span(v.part, from, from:Lerp(v.limb.CFrame:PointToWorldSpace(v.b), reach), 0.07 + beat * 0.05)
						end
						v.part.Color = orange:Lerp(gold, beat)
						v.part.Transparency = alive and since < 0 and f.settle or 1
					end
					lens.CFrame = workspace.CurrentCamera.CFrame * CFrame.new(0, -2, -4)
					flecks.Rate = since < 0 and 22 or 30 * (1 - f.settle)

					-- Act II: the devil rises behind you, then collapses into your chest at 4.2s.
					local arrive = out5((t - 2.2) / 0.9)
					local collapse = ease((t - 3.95) / 0.25)
					local shown = since < 0 and arrive or 0
					local size = shown * (1 - collapse)
					local chestAt = f.centre + V(0, 0.4, 0)
					local hub = world(0, 3 + 7 * arrive, 7):Lerp(chestAt, collapse)
					local function sigil(x, y, z) return hub + frame:VectorToWorldSpace(V(x, y, z or 0)) * size end
					head.CFrame = CFrame.new(sigil(0, 1.2, 1.2), sigil(0, 1.2, -5) + V(0, 0, 0.001))
					chest.CFrame = CFrame.new(sigil(0, -3.4, 2), sigil(0, -3.4, -5) + V(0, 0, 0.001))
					head.Size, chest.Size = V(4.2, 4.8, 3) * math.max(size, 0.05), V(11, 6, 2.5) * math.max(size, 0.05)
					head.Transparency, chest.Transparency = 1 - size * 0.85, 1 - size * 0.7
					for i, e in ipairs(eyes) do
						local sign = i == 1 and -1 or 1
						e.CFrame = CFrame.lookAt(sigil(sign, 1.6, -0.4), sigil(sign * 1.6, 1.9, -5))
						e.Transparency = size > 0.1 and 0 or 1
					end
					eyeLight.Brightness = size * (5 + beat * 5)
					for i, h in ipairs(horns) do
						local sign, j = i <= 8 and 1 or -1, (i - 1) % 8
						local function curve(k) return sigil(sign * (1.5 + sin(k * 2.4) * 3.4), 2.8 + k * k * 4.6, 1) end
						span(h, curve(j / 8), curve((j + 1) / 8), math.max((1.2 - j * 0.13) * size, 0.05))
						h.Transparency = size > 0.1 and 0 or 1
					end
					for i, spike in ipairs(crown) do
						local a = i / 11 * TAU + t * 0.8
						local function ringPoint(r, y) return sigil(cos(a) * r, y, 1 + sin(a) * r * 0.5) end
						span(spike, ringPoint(2.2, 4.3), ringPoint(2.9, i % 2 == 0 and 6.2 or 5.4), math.max(0.3 * size, 0.05))
						spike.Transparency = size > 0.1 and 0 or 1
					end
					local function circle(a, r) return sigil(cos(a) * r, sin(a) * r - 0.5, 2.8) end
					for i, line in ipairs(star) do
						local a = (i - 1) / 5 * TAU - math.pi / 2 + t * 1.3
						line(circle(a, 6.2), circle(a + TAU * 2 / 5, 6.2), (0.3 + beat * 0.25) * size, size > 0.05)
					end
					for i, p in ipairs(ringA) do
						local a = i / 36 * TAU + t * 1.3
						span(p, circle(a, 6.4), circle(a + 0.14, 6.4), math.max(0.22 * size, 0.05))
						p.Transparency = size > 0.05 and 0 or 1
					end
					for i, p in ipairs(ringB) do
						local a = i / 24 * TAU - t * 2
						span(p, circle(a, 7.6), circle(a + 0.13, i % 3 == 0 and 8.6 or 7.6), math.max(0.16 * size, 0.05))
						p.Transparency = size > 0.05 and 0 or 1
					end
					for i, p in ipairs(shatter) do
						local inward = since < 0 and collapse > 0
						local reach = since > 0 and out5(since / 1.2) * (9 + i % 7 * 2) or (1 - collapse) * 8
						local dir = V(cos(i * 2.4), sin(i * 1.7), sin(i * 2.4)).Unit
						p.CFrame = CFrame.new(chestAt + dir * reach) * CFrame.Angles(t * 5 + i, i, t * 3)
						p.Transparency = inward and 0 or (since > 0 and clamp(since / 1.2, 0, 1) or 1)
					end

					local drain = ease((t - 2.5) / 0.4) * (since < 0 and 1 or 0)
					jagClock += f.dt
					local redraw = jagClock > 0.07
					if redraw then jagClock = 0 end
					for i, tendril in ipairs(tendrils) do
						local from = circle(i / 6 * TAU + t * 1.3, 6.2)
						if redraw or not tendril.points[8] then
							for j = 1, 8 do
								tendril.points[j] = j < 8 and V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.5 or V(0, 0, 0)
							end
						end
						local previous = from
						for j = 1, 8 do
							local point = from:Lerp(chestAt, j / 8) + tendril.points[j]
							local pulse = 1 + sin(t * 18 - j * 1.4 + i) * 0.4
							tendril[j][1](previous, point, 0.75 * drain * pulse, drain > 0.02)
							tendril[j][2](previous, point, 0.22 * drain * pulse, drain > 0.02)
							previous = point
						end
					end
					well.Position = chestAt
					siphon.Rate = 180 * drain
					local molten = ease((t - 2.4) / 1.7) * (1 - f.settle)
					rim.FillTransparency = 1 - molten * (0.35 + beat * 0.15)
					rim.OutlineTransparency = 1 - molten

					local appear = ease((since + 0.05) / 0.25) * (1 - ease((t - 9.9) / 0.6))
					local shown = appear > 0.05
					showAvatar(not shown)
					rim.Enabled = not shown
					local rise = 4.7 + out5(since / 1.4) * 0.5 + sin(t * 1.6) * 0.1
					lucifer(CFrame.new(floor + V(0, rise, 0)) * frame.Rotation, 1 - appear, out5((since - 0.1) / 1.1), sin(t * 2.2) * 0.4)
					local sunAt = world(0, rise + 3, 3)
					halo[1](sunAt, 13, 1 - appear * 0.6, t * 12)
					halo[2](sunAt, 7, 1 - appear * 0.75, -t * 18)
					hearth.Position = world(0, 0.4, 1.2)
					blaze.Rate = 45 * appear

					-- Act III: shockwaves, vortex, flame pillars, then drifting ash.
					bed.Position = floor + V(0, 0.3, 0)
					embers.Rate = since < 0 and 35 + f.charge * 60 or 90 * (1 - f.settle)
					ash.Rate = since < 0 and 12 or 110
					for i, w in ipairs(waves) do
						local k = since < 5 and clamp((math.max(since - (i - 1) * 0.16, 0) % 1.4) / 1.1, 0, 1) or 0
						disc(w, CFrame.new(floor + V(0, 0.15 * i, 0)) * FLAT, (k > 0 and k < 1) and out5(k) * (18 + i * 7) or 0, 1.6 * (1 - k) + 0.1)
						w.Transparency = k
					end
					for i, p in ipairs(vortex) do
						local k = (i * 0.618 + t * 0.8) % 1
						p.CFrame = CFrame.new(floor + around(i * 2.4 + t * 5, 2.5 + k * 4 + f.impact * 4, k * 15)) * CFrame.Angles(t * 4 + i, i, t * 3)
						p.Transparency = since > 0 and 1 - sin(k * math.pi) * (1 - f.settle) * (1 - ease((since - 0.8) / 0.8)) or 1
					end
					local tall = since > 0 and out5(since / 0.35) * (1 - ease((since - 4.8) / 0.8)) or 0
					for i, p in ipairs(pillars) do
						local foot = world(i == 1 and -6 or 6, 0.2, 1.5)
						p.foot.Position = foot
						p.fire.Rate = 90 * tall
						p.outer(foot, foot + V(0, 24 * tall + 0.1, 0), (3.2 + noise(t * 9, i) * 1.2) * tall, tall > 0.02)
						p.inner(foot, foot + V(0, 20 * tall + 0.1, 0), 1.1 * tall, tall > 0.02)
						p.light.Brightness = 7 * tall
					end
				end
			end,
		}

		-- Spirit, "Our Lady of Grace": clouds part (0-2.2s), gather the lights (2.2-4.2s),
		-- then Mary appears in a shower of rose petals (4.2s onwards).
		AuraCutscenes.Spirit = {
			settleAt = 9.5,
			colors = { rgb(255, 222, 160), rgb(120, 160, 200), rgb(255, 248, 232) },
			ambient = rgb(128, 116, 108), top = rgb(255, 228, 184), dim = -0.15, spike = 0.3, density = 0.34, hitstop = 0.06, shake = 0,
			breathe = 0.16, dof = true, onset = 1.1, clock = 16.8, glare = 0.8,
			grade = { TintColor = rgb(255, 242, 222), Saturation = -0.08, Contrast = 0.08, Brightness = 0.03 },
			camera = { -- time, position, look at, fov, roll
				{ 0, V(5, 1.5, 9), V(0, 0.8, 0), 58, 0 }, { 1.1, V(8, 1.7, 6), V(0, 1.6, 0), 55, 1 }, { 2.2, V(10, 2, 0), V(0, 2.7, 0), 52, 0 },
				{ 3.2, V(7, 3, -8), V(0, 3.8, 0), 48, -1 }, { 4.2, V(0, 3.5, -11), V(0, 4.6, 0), 46, 0 }, { 4.8, V(-1, 3.2, -15), V(0, 4.2, 0), 50, 0 },
				{ 5.8, V(-6, 2.6, -12), V(0, 4.3, 0), 50, -1 }, { 7.2, V(-1, 5.4, -7.5), V(0, 5.3, 0), 42, 0 }, { 8.6, V(4, 2.2, -13), V(0, 4.4, 0), 52, 0 },
				{ 9.8, V(5, 2.5, -11), V(0, 3, 0), 52, 0 }, { 11, V(3, 1.5, -10), V(0, 1.2, 0), 52, 0 } },
			build = function(ctx, s)
				local mint, teal, pale = table.unpack(s.colors)
				local body = ctx.body
				local root = body:FindFirstChild("HumanoidRootPart")
				local humanoid = body:FindFirstChildOfClass("Humanoid")

				-- Hold the character still; everything is put back exactly afterwards.
				local wasAnchored, wasSpeed, start = root.Anchored, humanoid.WalkSpeed, root.CFrame
				local posable = false
				for _, d in ipairs(body:GetDescendants()) do
					if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then posable = true break end
				end
				table.insert(ctx.cleanups, function()
					if not posable then root.CFrame = start end
					root.Anchored, humanoid.WalkSpeed = wasAnchored, wasSpeed
				end)
				root.Anchored, humanoid.WalkSpeed = true, 0

				-- Other depth of field effects would fight ours, so rest them until the end.
				for _, holder in ipairs({ game:GetService("Lighting"), workspace.CurrentCamera }) do
					for _, e in ipairs(holder:GetChildren()) do
						if e:IsA("DepthOfFieldEffect") and e.Name ~= "GlassUI_CutsceneDof" and e.Enabled then
							e.Enabled = false
							table.insert(ctx.cleanups, function() e.Enabled = true end)
						end
					end
				end

				-- You become Mary: your own character is hidden on your screen only.
				local mary = state.makeMary(ctx.folder, 1.2)
				local faded = {}
				local function showAvatar(visible)
					if visible then
						for d, value in pairs(faded) do d.LocalTransparencyModifier = value end
						table.clear(faded)
						return
					end
					for _, d in ipairs(body:GetDescendants()) do
						if d:IsA("BasePart") or d:IsA("Decal") then
							if faded[d] == nil then faded[d] = d.LocalTransparencyModifier end
							d.LocalTransparencyModifier = 1
						end
					end
				end
				table.insert(ctx.cleanups, function() showAvatar(true) end)

				local function trail(host, height, life, color)
					local a, b = new("Attachment", { Position = V(0, height, 0) }, host), new("Attachment", { Position = V(0, -height, 0) }, host)
					return new("Trail", { Attachment0 = a, Attachment1 = b, Lifetime = life, LightEmission = 1, LightInfluence = 0, FaceCamera = true,
						Color = ColorSequence.new(pale, color), Transparency = seq(0.2, 0.55, 1), WidthScale = seq(1, 0.55, 0) }, host)
				end

				-- The mirror pool: layered ForceField and Glass discs, with ripples.
				local pool = {}
				for i, layer in ipairs({ { 13, Enum.Material.ForceField, teal, 0.2 }, { 10, Enum.Material.Glass, pale, 0.65 }, { 6.5, Enum.Material.Glass, mint, 0.55 } }) do
					local disk = part(ctx, layer[3], V(0.05, 0.1, 0.1), layer[2], 1)
					disk.Shape = Enum.PartType.Cylinder
					pool[i] = { part = disk, width = layer[1], alpha = layer[4] }
				end
				local ripples = {}
				for i = 1, 5 do ripples[i] = make("CylinderHandleAdornment", i % 2 == 0 and pale or mint, 0.3) end

				-- Six wisps: neon core, soft halo, serpentine ribbon.
				local wisps = {}
				for i = 1, 6 do
					local core = part(ctx, pale, V(0.3, 0.3, 0.3), nil, 1, true)
					wisps[i] = { core = core, halo = glow(ctx, i % 2 == 0 and mint or teal), ribbon = trail(core, 0.22, 0.8, i % 2 == 0 and mint or teal) }
					wisps[i].ribbon.Enabled = false
				end

				-- A crescent halo of three spinning arcs, and floating soul lanterns.
				local arcs = {}
				for ring_ = 1, 3 do
					arcs[ring_] = {}
					for i = 1, 12 do arcs[ring_][i] = beam(ctx, ring_ == 2 and pale or teal, 0.14, { Transparency = seq(0.3, 0.3) }) end
				end
				local rim = new("Highlight", { FillColor = mint, OutlineColor = pale, FillTransparency = 1, OutlineTransparency = 1, DepthMode = Enum.HighlightDepthMode.Occluded }, ctx.folder)
				rim.Adornee = body

				-- Release: petals, rising motes, shockwaves and two misty ribbons.
				local waves = { make("CylinderHandleAdornment", pale, 0.5), make("CylinderHandleAdornment", mint, 0.6) }
				local petals = {}
				local roses = { rgb(226, 140, 150), rgb(248, 214, 196), rgb(240, 200, 120), rgb(140, 176, 214) }
				for i = 1, 48 do petals[i] = part(ctx, roses[i % #roses + 1], V(0.22, 0.34, 0.06), Enum.Material.SmoothPlastic, 1, true) end
				local bed = part(ctx, teal, V(10, 0.2, 10), nil, 1)
				local mist = emitter(ctx, bed, { Texture = SMOKE, LightEmission = 0.6, Color = ColorSequence.new(pale, teal), Size = seq(1.2, 3, 3.6),
					Transparency = seq(1, 0.82, 1), Speed = NumberRange.new(0.2, 0.8), Lifetime = NumberRange.new(2, 3), SpreadAngle = Vector2.new(70, 70) })
				local motes = emitter(ctx, bed, { Color = ColorSequence.new(pale, mint), Size = seq(0, 0.25, 0), Speed = NumberRange.new(1, 3), Lifetime = NumberRange.new(1.5, 2.5) })
				local ribbons = {}
				for i = 1, 2 do
					local head = part(ctx, pale, V(0.2, 0.2, 0.2), nil, 1, true)
					ribbons[i] = { head = head, ribbon = trail(head, 0.7, 1.4, mint) }
					ribbons[i].ribbon.Enabled = false
				end

				return function(t, f)
					local floor, frame, since = f.floor, ctx.origin, f.since
					local lift = state.lift or 0
					if not posable then root.CFrame = start * CFrame.new(0, lift, 0) end
					local chest = f.centre + V(0, lift + 0.5, 0)
					local function world(x, y, z) return floor + frame:VectorToWorldSpace(V(x, y, z)) end
					local open = ease(t / 1.4)
					local gone = ease((t - 9.8) / 0.9)

					for i, p in ipairs(pool) do
						local width = p.width * open * (1 + sin(t * 1.3 + i) * 0.02)
						p.part.Size = V(0.05, width, width)
						p.part.CFrame = CFrame.new(floor + V(0, 0.02 + i * 0.025, 0)) * CFrame.Angles(0, t * 0.15 * i, rad(90))
						p.part.Transparency = p.alpha + (1 - p.alpha) * gone
					end
					for i, ring_ in ipairs(ripples) do
						local life = (t * 0.42 + i / 5) % 1
						disc(ring_, CFrame.new(floor + V(0, 0.14, 0)) * FLAT, (0.4 + life * 7) * open, 0.09)
						ring_.Transparency = math.min(0.25 + life * 0.75 + gone, 1)
					end

					-- Act II: lazy orbits that tighten, then stream into chest and shoulders.
					local tau = math.max(t - 2.2, 0)
					local tighten = ease((t - 2.7) / 1.1)
					local merge = ease((t - 3.55) / 0.6)
					for i, w in ipairs(wisps) do
						local born = ease((t - 2.2 - i * 0.09) / 0.4)
						local angle = i / 6 * TAU + tau * 1.3 + tau ^ 3 * 1.1
						local radius = 4.8 - tighten * 2.9
						local orbit = chest + around(angle, radius, sin(tau * 2.2 + i * 1.7) * 1.6 * (1 - tighten * 0.5))
						local target = chest + frame.RightVector * (((i % 3) - 1) * 0.9) + V(0, i % 3 == 1 and 0 or 0.35, 0)
						local at = orbit:Lerp(target, merge * merge)
						local alive = since < 0 and born > 0 and merge < 0.99
						w.core.CFrame = CFrame.new(at)
						w.core.Transparency = alive and 1 - born or 1
						w.ribbon.Enabled = alive
						w.halo(at, 1.7 * born, alive and 0.35 + merge * 0.5 or 1, t * 40 + i * 60)
					end

					local haloShown = ease((t - 2.4) / 0.8) * (1 - ease((t - 9.4) / 0.8))
					local hub = world(0, 3.6 + lift, 2.6)
					for ring_, segments in ipairs(arcs) do
						local radius = (2.7 + ring_ * 0.65) * (0.7 + haloShown * 0.3)
						local spin = t * (ring_ == 2 and -0.8 or 0.55) + ring_
						for i, draw in ipairs(segments) do
							local function point(k)
								local a = spin + k / 12 * rad(255)
								return hub + frame:VectorToWorldSpace(V(cos(a) * radius, sin(a) * radius, ring_ * 0.15))
							end
							draw(point(i - 1), point(i), 0.2 * sin(i / 13 * math.pi) * haloShown, haloShown > 0.02)
						end
					end
					local lit = ease((t - 3.5) / 0.7)
					rim.FillTransparency = 1 - lit * 0.3 * (1 - f.settle * 0.8) - (since >= 0 and f.impact * 0.3 or 0)
					rim.OutlineTransparency = 1 - lit * (1 - gone)

					-- She takes shape as the lights meet, and hands you back before the end.
					local appear = ease((t - 3.7) / 0.5) * (1 - ease((t - 9.9) / 0.6))
					local shown = appear > 0.05
					showAvatar(not shown)
					rim.Enabled = not shown
					mary(CFrame.new(f.centre + V(0, lift + 0.6 + sin(t * 1.4) * 0.08, 0)) * frame.Rotation, 1 - appear)

					-- Act III: the exhale.
					for i, wave in ipairs(waves) do
						local k = clamp((since - (i - 1) * 0.22) / 1.5, 0, 1)
						disc(wave, CFrame.new((i == 1 and floor + V(0, 0.2, 0) or chest)) * FLAT, (k > 0 and k < 1) and out5(k) * (10 + i * 4) or 0, 0.7 * (1 - k) + 0.05)
						wave.Transparency = 0.45 + k * 0.55
					end
					for i, p in ipairs(petals) do
						local age = since - (i % 12) * 0.045
						local rise = math.max(age, 0)
						local a = i * 2.4 + rise * 0.7
						local r = 1 + out5(rise / 1.6) * (2 + (i % 7))
						p.CFrame = CFrame.new(floor + around(a, r, 0.5 + (i % 5) * 0.4 + rise * (1.4 + (i % 4) * 0.5) + sin(t * 2 + i) * 0.25))
							* CFrame.Angles(sin(t * 1.5 + i) * 0.7, a, sin(t + i) * 0.9)
						p.Transparency = age > 0 and clamp(0.15 + gone, 0, 1) or 1
					end
					for i, r in ipairs(ribbons) do
						local side = i == 1 and -1 or 1
						local k = clamp(since / 1.7, 0, 1)
						r.head.CFrame = CFrame.new(world(side * (0.8 + k * 5 + sin(k * 9) * 0.8), lift + 2.5 + k * 4 + sin(k * 11 + i) * 0.7, 1 + k * 3))
						r.ribbon.Enabled = since > 0 and since < 1.7
					end
					bed.Position = floor + V(0, 0.35, 0)
					mist.Rate = 9 * open * (1 - gone)
					motes.Rate = since < 0 and 6 or 45 * (1 - gone)
				end
			end,
		}

		-- Void: everything is dragged into a dark core, then thrown back out.
		AuraCutscenes.Void = {
			colors = { rgb(7, 5, 13), rgb(107, 43, 255), rgb(255, 40, 200) },
			ambient = rgb(20, 8, 45), top = rgb(107, 43, 255), dim = -0.35, spike = 0.9, density = 0.35, hitstop = 0.1, shake = 0.9, squeeze = false,
			grade = { TintColor = rgb(205, 170, 255), Saturation = 0.02, Contrast = 0.28, Brightness = 0.02 },
			build = function(ctx, s) -- keeps its own space-flight camera
				local black, violet, magenta = table.unpack(s.colors)
				local rim = new("Highlight", { FillTransparency = 1, OutlineColor = magenta, OutlineTransparency = 1, DepthMode = Enum.HighlightDepthMode.Occluded }, ctx.folder)
				rim.Adornee = ctx.body
				return function(t, f)
					local wind = ease((t - (s.ignite - 3)) / 3)
					rim.OutlineTransparency = 1 - clamp(wind + f.impact, 0, 1) * (1 - f.settle)
					rim.Enabled = t < 4.6 or t > 17.2
				end
			end,
		}

		-- Storm, "the Flood": the waters rise (0-4.2s), a light breaks over them, and
		-- Jesus walks across the sea towards you (4.8-9.8s).
		AuraCutscenes.Storm = {
			settleAt = 9.8,
			colors = { rgb(226, 196, 150), rgb(92, 118, 140), rgb(255, 244, 220) },
			ambient = rgb(112, 108, 112), top = rgb(255, 222, 170), dim = -0.2, spike = 0.35, density = 0.33, hitstop = 0.06, shake = 0,
			breathe = 0.1, onset = 1.4, clock = 17.3, glare = 0.8,
			grade = { TintColor = rgb(255, 240, 220), Saturation = -0.1, Contrast = 0.12, Brightness = 0.03 },
			camera = { -- time, position, look at, fov, roll
				{ 0, V(7, 0.5, -11), V(0, 0, 0), 62, 2 }, { 2.2, V(3, 1.6, -13), V(0, 0, 0), 58, 0 }, { 4.2, V(0, 0.4, -13), V(0, 2, 0), 50, 0 },
				{ 4.8, V(0, -0.2, -25), V(0, 2, -1), 46, 0 }, { 7.2, V(0, -0.4, -23), V(0, 1.8, -4), 46, 0 }, { 9.8, V(0, 0.8, -18), V(0, 2.4, -9), 46, 0 },
				{ 11, V(3, 1.5, -10), V(0, 1.2, 0), 52, 0 } },
			build = function(ctx, s)
				local body = ctx.body
				local root = body:FindFirstChild("HumanoidRootPart")
				local humanoid = body:FindFirstChildOfClass("Humanoid")
				local wasAnchored, wasSpeed = root.Anchored, humanoid.WalkSpeed
				table.insert(ctx.cleanups, function() root.Anchored, humanoid.WalkSpeed = wasAnchored, wasSpeed end)
				root.Anchored, humanoid.WalkSpeed = true, 0

				local jesus = state.makeJesus(ctx.folder, 1.3)
				local faded = {}
				local function showAvatar(visible)
					if visible then
						for d, value in pairs(faded) do d.LocalTransparencyModifier = value end
						table.clear(faded)
						return
					end
					for _, d in ipairs(body:GetDescendants()) do
						if d:IsA("BasePart") or d:IsA("Decal") then
							if faded[d] == nil then faded[d] = d.LocalTransparencyModifier end
							d.LocalTransparencyModifier = 1
						end
					end
				end
				table.insert(ctx.cleanups, function() showAvatar(true) end)

				local function water(color, size, material, alpha, ball)
					local p = part(ctx, color, size, material or Enum.Material.SmoothPlastic, alpha or 0, ball)
					p.Reflectance = 0.12
					return p
				end
				local sea = water(rgb(44, 74, 98), V(260, 0.3, 260), Enum.Material.Glass, 1)
				local tones = { rgb(52, 86, 110), rgb(70, 106, 128), rgb(40, 68, 92) }
				local waves = {}
				for row = 0, 8 do
					for column = -4, 4 do
						local i = #waves + 1
						local x = column * 8.5 + (row % 2) * 4.2 + (i * 1.7) % 3 - 1.5
						local calmer = math.abs(x) < 5 and 0.3 or 1 -- a quiet path where he walks
						waves[i] = { x = x, row = row, phase = i * 2.4, height = (1.1 + (i * 0.37) % 1.4) * calmer,
							width = 6 + (i * 1.3) % 4, body = water(tones[i % 3 + 1], nil, nil, 1, true), foam = water(rgb(206, 222, 228), nil, nil, 1, true) }
					end
				end
				local glints = {}
				for i = 1, 34 do glints[i] = part(ctx, i % 2 == 0 and rgb(255, 224, 160) or rgb(255, 244, 214), V(1, 0.04, 0.14), nil, 1, true) end

				-- the burst of light that travels behind him
				local outer, inner = glow(ctx, rgb(255, 196, 104)), glow(ctx, rgb(255, 242, 206))
				local beams = {}
				for i = 1, 22 do beams[i] = beam(ctx, rgb(255, 214, 140), 1, { Transparency = seq(0.55, 0.8, 1) }) end
				local clouds = {}
				for i = 1, 40 do
					local tone = ({ rgb(196, 160, 126), rgb(128, 108, 104), rgb(96, 88, 96), rgb(226, 196, 156) })[i % 4 + 1]
					clouds[i] = { draw = glow(ctx, tone), at = V((i * 13.7) % 100 - 50, 4 + (i * 3.1) % 17, 34 + (i * 5.3) % 14), size = 13 + (i * 1.9) % 9 }
				end
				local spray = part(ctx, rgb(255, 255, 255), V(14, 0.2, 4), nil, 1)
				local drops = emitter(ctx, spray, { Color = ColorSequence.new(rgb(225, 238, 244)), Size = seq(0.05, 0.2, 0), Speed = NumberRange.new(3, 8),
					Lifetime = NumberRange.new(0.6, 1.1), SpreadAngle = Vector2.new(50, 50), Acceleration = V(0, -14, 0), LightEmission = 0.4 })

				return function(t, f)
					local floor, frame = f.floor, ctx.origin
					local gone = ease((t - 10.2) / 0.7)
					local level = -0.3 + 1.5 * ease((t - 0.3) / 3.2) -- the flood rises
					local function world(x, y, z) return floor + frame:VectorToWorldSpace(V(x, y, z)) end
					local shown = ease(t / 0.8) * (1 - gone)

					sea.CFrame = CFrame.new(world(0, level - 0.15, 0)) * frame.Rotation
					sea.Transparency = 1 - shown * 0.88
					for _, w in ipairs(waves) do
						local travel = (w.row / 9 - t * 0.045) % 1 -- rows roll towards the camera
						local z = -30 + travel * 66
						local swell = sin(t * 2.1 + w.phase)
						local high = w.height * (0.75 + swell * 0.25) * ease((t - 0.4) / 2) * sin(travel * math.pi)
						local x = w.x + sin(t * 0.7 + w.phase) * 0.7
						local tilt = frame.Rotation * CFrame.Angles(0, sin(w.phase) * 0.2, sin(t + w.phase) * 0.05)
						local size = V(w.width, math.max(high * 1.1, 0.06), 2.6 + high * 0.5)
						w.body.Size, w.body.CFrame = size, CFrame.new(world(x, level, z)) * tilt
						w.foam.Size = V(size.X * 0.55, math.max(high * 0.16, 0.05), size.Z * 0.28)
						w.foam.CFrame = w.body.CFrame * CFrame.new(sin(w.phase) * 0.8, size.Y * 0.47, -0.2)
						w.body.Transparency = 1 - shown
						w.foam.Transparency = 1 - shown * clamp((high - 0.4) * 1.5, 0, 0.75)
					end

					-- The change, then the walk. You are only hidden on your own screen.
					local appear = ease((f.since + 0.05) / 0.3) * (1 - ease((t - 10) / 0.6))
					showAvatar(appear <= 0.05)
					local walk = clamp((t - 4.8) / 5, 0, 1)
					local z = -9 * walk
					local walking = ease((t - 4.8) / 0.4) * (1 - ease((t - 9.6) / 0.4))
					local stride = walk * 9 / 1.5 * math.pi
					local height = level + 3.9 + abs(sin(stride)) * 0.08 * walking
					jesus(CFrame.new(world(0, height, z)) * frame.Rotation, 1 - appear, stride, walking)

					local lit = ease((t - 2.4) / 1.8) * (1 - gone)
					local sun = world(0, level + 6.4, z + 4)
					outer(sun, 19, 1 - lit * 0.55, t * 6)
					inner(sun, 8, 1 - lit * 0.7, -t * 10)
					for i, draw in ipairs(beams) do
						local a = i / 22 * TAU + t * 0.06
						local length = (9 + (i % 4) * 3.5) * lit
						draw(sun, sun + frame:VectorToWorldSpace(V(cos(a) * length, sin(a) * length, 1)), 0.5 + (i % 3) * 0.45, lit > 0.05)
					end
					for i, c in ipairs(clouds) do
						c.draw(world(c.at.X + sin(t * 0.2 + i) * 2, c.at.Y, c.at.Z), c.size, 1 - shown * 0.7, i * 47 + t * 2)
					end
					for i, g in ipairs(glints) do
						local along = (i * 0.618 + t * 0.08) % 1
						local gz = z + 3 - along * 17
						g.Size = V(0.4 + (i % 4) * 0.35, 0.04, 0.12)
						g.CFrame = CFrame.new(world(sin(i * 2.4) * (0.6 + along * 2), level + 0.06, gz)) * frame.Rotation
						g.Transparency = 1 - lit * (0.35 + 0.35 * sin(t * 4 + i))
					end
					spray.CFrame = CFrame.new(world(0, level, z + 1)) * frame.Rotation
					drops.Rate = t > 0.5 and t < 4.2 and 70 or 6 * shown
				end
			end,
		}

		-- Catmull-Rom through the camera keys, so there are no cuts or corners.
		local function spline(keys, t)
			local n, i = #keys, 1
			while i < n - 1 and t >= keys[i + 1][1] do i += 1 end
			local a, b, c, d = keys[math.max(i - 1, 1)], keys[i], keys[i + 1], keys[math.min(i + 2, n)]
			local u = ease((t - b[1]) / (c[1] - b[1])) * 0.5 + clamp((t - b[1]) / (c[1] - b[1]), 0, 1) * 0.5
			local function at(j)
				local p0, p1, p2, p3 = a[j], b[j], c[j], d[j]
				return (p1 * 2 + (p2 - p0) * u + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * (u * u) + (p1 * 3 - p0 - p2 * 3 + p3) * (u * u * u)) * 0.5
			end
			return at(2), at(3), at(4), at(5)
		end

		local LIGHT_PROPS = { "Ambient", "OutdoorAmbient", "ColorShift_Top", "ExposureCompensation" }
		local AIR_PROPS = { "Density", "Haze", "Color", "Decay", "Glare" }

		-- Starts the director for one cutscene. Returns update and cleanup.
		function direct(name, scene, origin, floor, body)
			local s = AuraCutscenes[name]
			s.ignite = scene.ignite
			local ctx = { folder = folder, emitters = {}, cleanups = {}, origin = origin, body = body, jolt = 0 }
			if s.clock then
				local before = Lighting_.ClockTime
				table.insert(ctx.cleanups, function() Lighting_.ClockTime = before end)
			end
			local saved, savedAir = {}, {}
			for _, p in ipairs(LIGHT_PROPS) do saved[p] = Lighting_[p] end
			local air = Lighting_:FindFirstChildOfClass("Atmosphere")
			local ownAir = not air
			if ownAir then air = new("Atmosphere", { Name = "GlassUI_CutsceneAir", Density = 0, Haze = 0 }, Lighting_) end
			for _, p in ipairs(AIR_PROPS) do savedAir[p] = air[p] end
			local dof = s.dof and new("DepthOfFieldEffect", { Name = "GlassUI_CutsceneDof", FarIntensity = 0, InFocusRadius = 12, NearIntensity = 0 }, Lighting_)
			local vignette = {}
			for i, info in ipairs({ { 0, 90 }, { 0.7, 270 } }) do
				vignette[i] = new("Frame", { BorderSizePixel = 0, BackgroundColor3 = s.colors[3]:Lerp(Theme.Black, 0.85), Position = UDim2.fromScale(0, info[1]), Size = UDim2.fromScale(1, 0.3), BackgroundTransparency = 1, ZIndex = 0 }, screen)
				new("UIGradient", { Rotation = info[2], Transparency = seq(0, 1) }, vignette[i])
			end
			local built, animate = pcall(s.build, ctx, s)
			local director = {}

			function director.update(t, dt, centre, frozen)
				local since = t - scene.ignite
				local f = {
					dt = dt, since = since, centre = centre, floor = name == "Void" and centre - V(0, 3, 0) or floor,
					charge = ease(t / scene.ignite),
					impact = since >= 0 and exp(-since * 3) or 0,
					settle = s.settleAt and ease((t - s.settleAt) / 1.3) or out5((since - 1) / (scene.length - scene.ignite - 1.2)),
				}
				animate(t, f)
				for _, e in ipairs(ctx.emitters) do e.TimeScale = frozen and 0 or 1 end

				-- Lighting: dim during the charge, spike on impact, ease home afterwards.
				local charge = s.onset and ease(t / s.onset) or f.charge
				local weight = charge * (1 - f.settle)
				Lighting_.Ambient = saved.Ambient:Lerp(s.ambient, weight)
				Lighting_.OutdoorAmbient = saved.OutdoorAmbient:Lerp(s.ambient, weight)
				Lighting_.ColorShift_Top = saved.ColorShift_Top:Lerp(s.top, weight)
				local dim = since < 0 and s.dim * charge or s.dim * 0.25 * (1 - f.settle)
				if s.squeeze and since < 0 then dim -= 1.2 * ease((t - scene.ignite + 0.8) / 0.8) end
				Lighting_.ExposureCompensation = saved.ExposureCompensation + dim + f.impact * s.spike * (calm and 0.3 or 1)
				local pulse = weight * 0.6 + f.impact * 0.4
				air.Density = savedAir.Density + (s.density - savedAir.Density) * pulse
				air.Haze = savedAir.Haze + (2 - savedAir.Haze) * pulse
				air.Color = savedAir.Color:Lerp(s.colors[1], weight * 0.8)
				air.Decay = savedAir.Decay:Lerp(s.colors[2], weight * 0.8)
				if s.clock then
					if scene.gentle then
						ctx.clockBefore = ctx.clockBefore or Lighting_.ClockTime
						Lighting_.ClockTime = ctx.clockBefore + (s.clock - ctx.clockBefore) * weight
					else
						Lighting_.ClockTime = s.clock
					end
				end
				if s.glare then air.Glare = savedAir.Glare + (s.glare - savedAir.Glare) * pulse end
				if dof then dof.FarIntensity, dof.FocusDistance = 0.55 * weight, (workspace.CurrentCamera.CFrame.Position - centre).Magnitude end
				local burst = since >= 0 and exp(-since * 7) * (calm and 0.25 or 1) or 0
				grade.TintColor = Theme.White:Lerp(s.grade.TintColor, weight)
				grade.Saturation = s.grade.Saturation * weight
				grade.Contrast = s.grade.Contrast * (weight * 0.5 + burst * 0.5)
				grade.Brightness = s.grade.Brightness * burst * 2
				if scene.whiteHot and since >= 0 then
					local hot = exp(-since * 12) * (calm and 0.2 or 1)
					grade.TintColor = grade.TintColor:Lerp(rgb(255, 250, 235), hot)
					grade.Brightness += 0.3 * hot
				end
				if scene.gentle and since >= 0 then
					local exhale = ease(since / 0.12) * exp(-since * 2.6) * (calm and 0.3 or 1)
					grade.TintColor = grade.TintColor:Lerp(rgb(255, 248, 232), exhale)
					grade.Brightness = 0.16 * exhale
				end
				for _, v in ipairs(vignette) do v.BackgroundTransparency = 1 - weight * 0.85 end
				return f
			end

			-- Takes the scripted framing and returns the final camera CFrame and field of view.
			function director.camera(t, f, position, look, fov, roll)
				local since = f.since
				if scene.gentle then -- the camera keys do all the gliding
					local drift = V(sin(t * 0.9), sin(t * 1.3), 0) * s.breathe
					return CFrame.lookAt(position + drift, look + drift * 0.4) * CFrame.Angles(0, 0, rad(roll)), clamp(fov, 18, 110)
				end
				local kick = since >= 0 and exp(-since * 5) or 0
				local amp = since >= 0 and s.shake * exp(-since * 2.2) or s.shake * 0.04 * f.charge
				ctx.jolt = math.max(ctx.jolt - f.dt * 7, 0)
				amp += ctx.jolt * 0.18
				if s.heartbeat and since < 0 and t > 2.2 then amp += s.heartbeat * sin(t * TAU * 1.7) ^ 8 end
				local shake = V(noise(t * 17, 1.3), noise(t * 19, 4.7), noise(t * 13, 8.1)) * amp * 1.6
				if s.breathe then shake += V(sin(t * 0.9), sin(t * 1.3), 0) * s.breathe end
				position += (position - look).Unit * kick * 3 -- pull back with the blow
				if s.squeeze and since < 0 then fov -= s.squeeze * ease((t - scene.ignite + 0.9) / 0.9) end
				fov += kick * 24 - (since < 0 and ease((since + 0.45) / 0.45) * 9 or 0)
				local tilt = roll + noise(t * 11, 2.2) * amp * 5 + sin(t * 0.7) * 1.2
				return CFrame.lookAt(position + shake, look + shake * 0.6) * CFrame.Angles(0, 0, rad(tilt)), clamp(fov, 18, 110)
			end
			director.spline = s.camera and function(t)
				local position, target, fov, roll = spline(s.camera, t)
				if s.orbit and t > 4.8 then
					local from, aim, lens, tilt = spline(s.camera, 4.8)
					local at, k = s.orbit(t, from)
					return at, aim:Lerp(V(0, 1.1, 0), k), lens + (52 - lens) * k, tilt * (1 - k)
				end
				return position, target, fov, roll
			end

			function director.cleanup()
				for _, undo in ipairs(ctx.cleanups) do undo() end
				for p, v in pairs(saved) do Lighting_[p] = v end
				if ownAir then air:Destroy() else for p, v in pairs(savedAir) do air[p] = v end end
				if dof then dof:Destroy() end
				for _, v in ipairs(vignette) do v:Destroy() end
			end
			if not built then
				director.cleanup()
				error(animate, 0)
			end
			return director
		end
	end

	-- Inferno's soundtrack: one voice for every animated element, mixed into a WAV. No asset IDs.
	local function infernoWave(pause)
		local RATE, LENGTH = 22050, 6.3
		local pi, sin, exp, random, floor, clamp, abs = math.pi, math.sin, math.exp, math.random, math.floor, math.clamp, math.abs
		local TAU = pi * 2
		local total = floor(RATE * LENGTH)
		local mix = table.create(total, 0)

		-- A voice gets (seconds since it began, progress 0..1) and returns one sample.
		local function voice(start, length, volume, make)
			local first, count = floor(start * RATE), floor(length * RATE)
			for i = 0, count - 1 do
				local index = first + i + 1
				if index > total then break end
				local edge = math.min(i / 110, (count - i) / 220, 1) -- no clicks
				mix[index] += make(i / RATE, i / count) * volume * edge
			end
			if pause then pause() end
		end
		local function noise(amount) -- low-passed noise: small amount = dark, 1 = hiss
			local v = 0
			return function(a) v += (random() * 2 - 1 - v) * (a or amount); return v end
		end
		local function tone() -- an oscillator whose pitch may change
			local phase = 0
			return function(hz) phase += TAU * hz / RATE; return sin(phase) end
		end
		local function arc(k) return sin(pi * k) end
		local function whoosh(start, length, volume, from, to)
			local n = noise()
			voice(start, length, volume, function(_, k) return n(from + (to - from) * k) * arc(k) end)
		end
		local function thud(start, volume, hz, decay)
			local o, n = tone(), noise(0.12)
			voice(start, 0.45, volume, function(t) return (o(hz * (1 + exp(-t * 30))) + n() * exp(-t * 20)) * exp(-t * decay) end)
		end
		local function ping(start, volume, hz, length)
			local a, b = tone(), tone()
			voice(start, length, volume, function(t) return (a(hz) + b(hz * 2.76) * 0.4) * exp(-t * 5 / length) end)
		end

		-- Screen: letterbox bars in, the world darkening.
		whoosh(0, 0.6, 0.6, 0.02, 0.15)
		local dusk = tone()
		voice(0, 0.9, 0.3, function(_, k) return dusk(180 - 140 * k) * arc(k) end)

		-- The rift opening, its magma bubbling, the basalt grinding up, fissures cracking outwards.
		thud(0, 0.9, 45, 6)
		local magma, glug = noise(0.015), tone()
		voice(0.1, 4.0, 0.7, function(t) return magma() * 3 + glug(70 + 40 * sin(t * 23) * sin(t * 7)) * clamp(sin(t * 11) * sin(t * 4.3), 0, 1) * 0.4 end)
		for i = 0, 7 do
			local stone = noise(0.08)
			voice(i * 0.06, 0.4, 0.55, function(t) return stone() * (sin(t * 190 + i) > 0 and 2.2 or 0.4) * exp(-t * 7) end)
		end
		for i = 0, 8 do
			local snap = noise(0.9)
			voice(0.2 + i * 0.13, 0.09, 0.45, function(t) return snap() * exp(-t * 55) end)
		end
		for i = 0, 5 do whoosh(0.1 + i * 0.36, 0.35, 0.5, 0.03, 0.3) end -- molten rim flares

		-- Your crawl: a hand slaps down and drags on every pull.
		for i, at in ipairs({ 0.05, 0.55, 1.1, 1.65, 2.1 }) do
			thud(at, 0.55, 90 + i * 6, 22)
			local scrape = noise(0.35)
			voice(at + 0.08, 0.32, 0.3, function(t, k) return scrape() * arc(k) * (0.6 + 0.4 * sin(t * 140)) end)
		end
		for i = 1, 26 do ping(random() * 4, 0.05, 1800 + random() * 2200, 0.08) end -- embers past the lens

		-- The devil: body rising, eyes igniting, horns, spinning crown.
		local rise, growl = tone(), tone()
		voice(2.2, 1.95, 0.5, function(t, k) return (rise(38 + 25 * k) + growl(57 + 30 * k) * 0.6 * sin(t * 31)) * math.min(k * 3, 1) end)
		ping(2.45, 0.3, 660, 0.7)
		ping(2.52, 0.3, 698, 0.7)
		thud(2.7, 0.5, 130, 14)
		thud(2.82, 0.5, 112, 14)
		local crown = tone()
		voice(2.5, 1.65, 0.14, function(t, k) return crown(520 + 60 * sin(t * 5)) * (0.5 + 0.5 * sin(t * TAU * 8)) * math.min(k * 4, 1) end)
		-- Pentagram hum, the inner ring's chime and the fast outer ring's whir.
		local star, star2, inner, outer = tone(), tone(), tone(), noise(0.45)
		voice(2.35, 1.8, 0.16, function(_, k) return (star(146.8) + star2(207.7)) * math.min(k * 4, 1) end)
		voice(2.4, 1.75, 0.09, function(t) return inner(880) * clamp(sin(t * TAU * 3.7), 0, 1) end)
		voice(2.45, 1.7, 0.22, function(t) return outer() * clamp(sin(t * TAU * 6.4), 0, 1) end)

		-- Siphon: crackling tendrils, embers sucked in, veins spreading, glow and heartbeat.
		local zap, gate = noise(1), 0
		voice(2.5, 1.62, 0.28, function() if random() < 0.004 then gate = 1 end; gate *= 0.992; return zap() * gate end)
		local suck = noise()
		voice(2.5, 1.62, 0.55, function(t, k) return suck(0.04 + 0.5 * ((t * 1.5) % 1)) * ((t * 1.5) % 1) * math.min(k * 4, 1) end)
		for i = 0, 11 do ping(2.4 + i * 0.13, 0.1, 300 * 1.09 ^ i, 0.2) end
		local shine = tone()
		voice(2.4, 1.7, 0.14, function(t, k) return shine(230 + 460 * k * k) * k * (0.75 + 0.25 * sin(t * 40)) end)
		for n = 0, 20 do
			local at = (0.25 + n * 0.5) / 1.7 -- the same pulse the screen shakes to
			if at > 2.2 and at < 4.05 then thud(at, 0.9, 55, 16) end
		end

		-- The sigil collapsing inward (ends in a sliver of silence), then shattering.
		local pull, air = tone(), noise()
		voice(3.95, 0.17, 0.8, function(_, k) return (pull(200 + 1400 * k * k) * 0.6 + air(0.1 + 0.8 * k)) * k end)
		for i = 1, 22 do ping(4.2 + random() * 0.35, 0.1, 1400 + random() * 3600, 0.18 + random() * 0.3) end

		-- Eruption: flash, speed lines, blast, three shockwaves, vortex, twin pillars, ash.
		local flash = noise(1)
		voice(4.2, 0.25, 0.6, function(t) return flash() * exp(-t * 16) end)
		whoosh(4.2, 0.45, 0.7, 0.9, 0.2)
		local boom, rubble = tone(), noise(0.2)
		voice(4.2, 1.8, 1.7, function(t) return boom(30 + 80 * exp(-t * 4)) * exp(-t * 2) + rubble() * exp(-t * 7) end)
		for i = 0, 2 do
			local wave = tone()
			voice(4.2 + i * 0.16, 0.8, 0.45, function(t, k) return wave(260 - i * 55 - 180 * k) * exp(-t * 3.5) end)
		end
		local wind = noise()
		voice(4.25, 1.8, 0.8, function(t, k) return wind(0.08 + 0.06 * sin(t * TAU * 3)) * (1 - k) end)
		for i = 0, 1 do
			local fire = noise(0.06)
			voice(4.22 + i * 0.04, 1.45, 0.9, function(_, k) return (fire() * 2.5 + (random() < 0.002 and random() * 2 - 1 or 0)) * (1 - k * k) end)
		end
		local ash = noise(0.7)
		voice(4.6, 1.7, 0.09, function(_, k) return ash() * arc(k) end)

		-- Title slam, underline sweep, aftershock, the rift sealing, camera and bars leaving.
		thud(4.62, 0.8, 75, 9)
		ping(4.62, 0.25, 220, 0.9)
		local sweep = tone()
		voice(4.65, 0.65, 0.12, function(_, k) return sweep(500 + 900 * k) * arc(k) end)
		thud(5.3, 0.75, 48, 8)
		local seal = noise(0.06)
		voice(4.9, 0.9, 0.7, function(t, k) return seal() * (sin(t * 130) > 0 and 2 or 0.5) * arc(k) end)
		thud(5.75, 0.7, 60, 12)
		whoosh(5.8, 0.5, 0.6, 0.15, 0.02)

		local chunks, chunk = {}, {}
		for i = 1, total do
			local v = mix[i]
			table.insert(chunk, string.pack("<i2", floor(v / (1 + abs(v)) * 30000)))
			if #chunk == 4096 or i == total then
				table.insert(chunks, table.concat(chunk))
				table.clear(chunk)
			end
		end
		local data = table.concat(chunks)
		return string.pack("<c4I4c4c4I4I2I2I4I4I2I2c4I4", "RIFF", 36 + #data, "WAVE", "fmt ", 16, 1, 1, RATE, RATE * 2, 2, 16, "data", #data) .. data
	end

	-- getcustomasset and writefile come from the executor; without them the scene stays silent.
	local soundtrack = nil
	task.defer(function()
		local ok, problem = pcall(function()
			writefile("GlassUI_inferno.wav", infernoWave(task.wait))
			soundtrack = getcustomasset("GlassUI_inferno.wav")
		end)
		if not ok then warn("[GlassUI] no cutscene sound: " .. tostring(problem)) end
	end)

	-- Rapture trumpets for the walking-on-water scene: synthesised brass with a far-off echo.
	;(function()
		local function trumpetWave(pause)
			local RATE, LENGTH = 22050, 11
			local sin, floor, min, max, abs, TAU = math.sin, math.floor, math.min, math.max, math.abs, math.pi * 2
			local total = floor(RATE * LENGTH)
			local mix = table.create(total, 0)

			local function horn(start, length, volume, hz, bend) -- bend: pitch ratio reached by the end
				local first, count, phase = floor(start * RATE), floor(length * RATE), 0
				for i = 0, count - 1 do
					local index = first + i + 1
					if index > total then break end
					local t = i / RATE
					local attack, release = min(t / 0.45, 1), min((length - t) / 0.6, 1)
					local scoop = (1 - 0.09 * max(1 - t / 0.5, 0)) * (1 + ((bend or 1) - 1) * (t / length) ^ 2) -- groans up into the note
					local vibrato = 1 + 0.009 * sin(TAU * 3.8 * t + hz) * min(max(t - 0.25, 0) * 3, 1)
					phase += TAU * hz * scoop * vibrato / RATE
					local value, bright, gain = 0, 0.4 + 0.52 * attack * (0.85 + 0.15 * sin(TAU * 0.7 * t)), 1
					for h = 1, 9 do -- louder attack = more upper harmonics = brassier
						value += sin(phase * h) * gain / h ^ 0.4
						gain *= bright
					end
					mix[index] += value * volume * attack * release
				end
				if pause then pause() end
			end

			local D2, D3, A3, Bb3, D4, Eb4, F4, A4, D5 = 73.42, 146.83, 220, 233.08, 293.66, 311.13, 349.23, 440, 587.33
			local function blast(start, length, volume, hz, bend) -- two horns slightly out of tune: huge and uneasy
				horn(start, length, volume, hz * 0.994, bend)
				horn(start, length, volume * 0.8, hz * 1.007, bend)
			end

			-- the sky groaning underneath everything
			horn(0, 10.8, 0.07, D2); horn(0.4, 10.4, 0.04, D2 * 1.012)
			-- one far-off blast, then another from somewhere else
			blast(0.3, 1.9, 0.07, D3, 1.06)
			blast(1.9, 2.1, 0.09, A3, 1.03)
			blast(2.9, 1.3, 0.08, Bb3) -- a half step of dread before the sky opens
			-- the last trumpet, 4.2s
			for _, hz in ipairs({ D3, A3, D4, F4 }) do blast(4.2, 3.2, 0.085, hz) end
			blast(5.4, 2.2, 0.06, A4, 1.02)
			-- it sounds again, higher and wrong, then resolves into one vast wail
			blast(7.0, 1.9, 0.09, Eb4, 1.06); blast(7.0, 1.9, 0.07, Bb3)
			for _, hz in ipairs({ D3, A3, D4, A4 }) do blast(8.4, 2.6, 0.085, hz) end
			blast(8.8, 2.2, 0.055, D5, 1.04)

			-- low thunder that swells with the last trumpet
			local low, lower = 0, 0
			for i = 1, total do
				local t = i / RATE
				low += (math.random() * 2 - 1 - low) * 0.02
				lower += (low - lower) * 0.02
				mix[i] += lower * (1.2 + 3 * math.exp(-abs(t - 4.5)))
				if pause and i % 20000 == 0 then pause() end
			end

			for _, echo in ipairs({ { 0.293, 0.42 }, { 0.467, 0.34 }, { 0.731, 0.27 } }) do -- the whole sky as an echo chamber
				local gap = floor(echo[1] * RATE)
				for i = gap + 1, total do mix[i] += mix[i - gap] * echo[2] end
				if pause then pause() end
			end

			local peak = 0
			for i = 1, total do peak = max(peak, abs(mix[i])) end
			for i = 1, total do mix[i] *= 2.2 / max(peak, 1e-3) end

			local chunks, chunk = {}, {}
			for i = 1, total do
				local v = mix[i] * min((total - i) / RATE, 1) -- fade out over the last second
				table.insert(chunk, string.pack("<i2", floor(v / (1 + abs(v)) * 30000)))
				if #chunk == 4096 or i == total then
					table.insert(chunks, table.concat(chunk))
					table.clear(chunk)
					if pause then pause() end
				end
			end
			local data = table.concat(chunks)
			return string.pack("<c4I4c4c4I4I2I2I4I4I2I2c4I4", "RIFF", 36 + #data, "WAVE", "fmt ", 16, 1, 1, RATE, RATE * 2, 2, 16, "data", #data) .. data
		end

		task.defer(function()
			local ok, problem = pcall(function()
				writefile("GlassUI_trumpets.wav", trumpetWave(task.wait))
				state.trumpets = getcustomasset("GlassUI_trumpets.wav")
			end)
			if not ok then warn("[GlassUI] no trumpet sound: " .. tostring(problem)) end
		end)
	end)()

	-- Cue sheets for the other cutscenes: { scene time, sound, volume, pitch }
	local scores = {
		Spirit = {
			{ 0, "sky", 0.6, 0.8 }, { 0.6, "choir", 0.4, 0.75 }, { 2.2, "chime", 0.35 }, { 2.38, "chime", 0.3, 1.12 },
			{ 2.56, "chime", 0.3, 1.26 }, { 2.5, "Halo", 0.45, 0.8 }, { 4.2, "chime", 0.7, 0.75 }, { 4.22, "choir", 0.7, 1 },
			{ 4.6, "Halo", 0.45, 1.2 }, { 5.2, "sky", 0.45, 0.7 },
		},
		Void = {
			{ 0, "rumble", 0.6 }, { 1.4, "suck", 0.6 }, { 3, "boom", 0.8, 1.2 }, { 3.02, "riser", 0.7, 1.6 }, { 4.6, "whoosh", 0.8, 0.5 },
			{ 4.7, "rumble", 0.7, 0.7 }, { 6.6, "suck", 0.7, 0.8 }, { 7.6, "rumble", 0.6, 1.2 }, { 7.9, "riser", 0.8 }, { 8.4, "rim", 0.7, 0.6 },
			{ 9.2, "suck", 0.8, 2 }, { 10, "boom", 1, 0.7 }, { 10.02, "thunder", 0.7, 0.7 }, { 10.4, "title", 0.6 }, { 10.7, "boom", 0.4, 1.4 },
			{ 11.4, "boom", 0.35, 1.5 }, { 12.1, "boom", 0.3, 1.6 }, { 14, "whoosh", 0.6, 0.7 }, { 16, "whoosh", 0.9, 0.6 }, { 16.35, "boom", 0.9 },
		},
		Storm = {
			{ 0, "rumble", 0.45 }, { 0.1, "loop_Rain", 0.45 }, { 1.4, "rumble", 0.35, 0.8 }, { 2.1, "loop_Rain", 0.35 },
			{ 2.6, "sky", 0.5, 0.8 }, { 4.2, "choir", 0.4, 0.65 },
			{ 7, "choir", 0.3, 0.7 }, { 8.4, "rumble", 0.5, 0.7 },
		},
	}

	-- "Judgment of the Celestial Throne": the Divine cutscene, self-contained ----
	local playDivine = (function()
		local T = { seal = 0.15, descent = 2.2, align = 3.3, snap = 4.3, still = 0.07, wings = 4.35, fade = 7, handback = 8.4, finish = 9.1 }
		local GOLD, WHITE, IVORY = rgb(255, 216, 107), rgb(255, 255, 255), rgb(255, 244, 214)
		local INTENSITY = { pillar = 1, bloom = 1.6, sunRays = 0.22, flare = 0.22, fovPulse = 9 }
		-- time, orbit angle (0 = in front of you), distance, height, look height, fov
		local CAMERA = {
			{ 0, 165, 9, -2.2, 26, 70 }, { 1.1, 128, 10.5, -1.6, 15, 68 }, { 2.2, 55, 11.5, 0.8, 2, 60 }, { 3.2, 26, 10.5, 1.3, 2, 52 },
			{ 4.3, 8, 8.5, 1.1, 1.8, 40 }, { 4.9, 3, 13, 0.2, 2, 54 }, { 6, -10, 15.5, -0.4, 2.4, 52 }, { 7.2, 12, 11, 0.6, 2.6, 46 }, { 8.2, -6, 14, -1, 2.2, 52 }, { 9.1, -20, 12, -1, 2, 52 },
		}
		local TAU, FLAT = math.pi * 2, CFrame.Angles(0, 0, math.rad(90))
		local sin, cos, exp, clamp, floor_ = math.sin, math.cos, math.exp, math.clamp, math.floor

		local function span(t, a, b) return clamp((t - a) / (b - a), 0, 1) end
		local function smooth(x) return x * x * (3 - 2 * x) end
		local function out3(x) return 1 - (1 - x) ^ 3 end
		local function lerp(a, b, k) return a + (b - a) * k end
		local function around(a, r, y) return V(sin(a) * r, y or 0, -cos(a) * r) end
		local function catmull(t, column)
			local i = 1
			while i < #CAMERA - 1 and t >= CAMERA[i + 1][1] do i += 1 end
			local a, b, c, d = CAMERA[math.max(i - 1, 1)][column], CAMERA[i][column], CAMERA[i + 1][column], CAMERA[math.min(i + 2, #CAMERA)][column]
			local u = span(t, CAMERA[i][1], CAMERA[i + 1][1])
			return 0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u * u * u)
		end

		return function(character, root, humanoid, silent, reduced, finished)
			local camera = workspace.CurrentCamera
			local undo, folder = {}, new("Folder", { Name = "GlassUI_Divine" }, camera)
			local stepped, done = nil, false
			local function cleanup()
				if done then return end
				done = true
				RunService:UnbindFromRenderStep("GlassUI_Cutscene")
				if stepped then stepped:Disconnect() end
				for i = #undo, 1, -1 do pcall(undo[i]) end
				folder:Destroy()
			end

			local ok, problem = pcall(function()
				-- Saved state ----------------------------------------------------
				local cameraType, fov, startView = camera.CameraType, camera.FieldOfView, camera.CFrame
				table.insert(undo, function() camera.CameraType, camera.FieldOfView = cameraType, fov end)
				local anchored, walkSpeed, startRoot = root.Anchored, humanoid.WalkSpeed, root.CFrame
				table.insert(undo, function() root.Anchored, humanoid.WalkSpeed = anchored, walkSpeed end)

				local look = startRoot.LookVector
				local origin = CFrame.lookAt(startRoot.Position, startRoot.Position + V(look.X, 0, look.Z))
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { character, camera }
				local hit = workspace:Raycast(root.Position, V(0, -12, 0), params)
				local ground = V(root.Position.X, hit and hit.Position.Y + 0.08 or root.Position.Y - 3, root.Position.Z)
				local sky = ground + V(0, 55, 0)

				-- Lighting -------------------------------------------------------
				local lit = {}
				for _, p in ipairs({ "Ambient", "OutdoorAmbient", "ColorShift_Top" }) do lit[p] = Lighting[p] end
				table.insert(undo, function() for p, v in pairs(lit) do Lighting[p] = v end end)
				local air, aired = Lighting:FindFirstChildOfClass("Atmosphere"), {}
				if air then
					for _, p in ipairs({ "Density", "Haze", "Glare", "Color" }) do aired[p] = air[p] end
					table.insert(undo, function() for p, v in pairs(aired) do air[p] = v end end)
				else
					air = new("Atmosphere", { Name = "GlassUI_DivineAir", Density = 0, Haze = 0 }, Lighting)
					aired = { Density = 0, Haze = 0, Glare = 0, Color = IVORY }
					table.insert(undo, function() air:Destroy() end)
				end
				local function post(className, props)
					props.Name = "GlassUI_Divine" .. className
					local e = new(className, props, Lighting)
					table.insert(undo, function() e:Destroy() end)
					return e
				end
				local bloom = post("BloomEffect", { Intensity = 0, Size = 30, Threshold = 1.4 })
				local grade = post("ColorCorrectionEffect", {})
				local rays = post("SunRaysEffect", { Intensity = 0, Spread = 0.7 })

				-- Building blocks ------------------------------------------------
				local function part(color, size, transparency, material, shape)
					local p = new("Part", { Color = color, Material = material or Enum.Material.Neon, Transparency = transparency or 0,
						Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }, folder)
					if shape then p.Shape = shape end
					p.Size = size
					return p
				end
				local host = part(WHITE, V(0.1, 0.1, 0.1), 1)
				host.CFrame = CFrame.new(ground)
				local function beam(color, transparency)
					local a0, a1 = new("Attachment", {}, host), new("Attachment", {}, host)
					local b = new("Beam", { Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(WHITE, color), LightEmission = 1,
						LightInfluence = 0, FaceCamera = true, Segments = 20, Transparency = NumberSequence.new(transparency) }, host)
					return b, a0, a1
				end
				local function segment(p, from, to, width)
					local length = (to - from).Magnitude
					if length < 0.001 then p.Transparency = 1 return end
					p.Size = V(width, width, length)
					p.CFrame = CFrame.lookAt((from + to) / 2, to)
				end
				local function makeRing(count, color, width)
					local list = {}
					for i = 1, count do list[i] = part(color, V(width, width, 1), 1) end
					return list
				end
				-- shown: 0..1 of the ring drawn; gaps: leave three openings so spinning is visible
				local function placeRing(list, frame, radius, width, transparency, shown, gaps)
					local n = #list
					for i, p in ipairs(list) do
						local visible = (i - 1) / n < shown and not (gaps and (i % floor_(n / 3)) < 2)
						local a, b = (i - 1) / n * TAU, i / n * TAU
						segment(p, frame:PointToWorldSpace(around(a, radius)), frame:PointToWorldSpace(around(b, radius)), width)
						p.Transparency = visible and transparency or 1
					end
				end

				-- Act I: the sky break and the judgment seal ----------------------
				local skyInner, skyOuter = makeRing(56, WHITE, 0.6), makeRing(64, GOLD, 1.1)
				local clouds = {}
				for i = 1, 30 do
					local c = part(IVORY, V(9, 2.4, 6), 1, Enum.Material.SmoothPlastic)
					new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, c)
					clouds[i] = c
				end
				local seal = {
					{ parts = makeRing(48, GOLD, 0.1), radius = 2.3, at = T.seal, spin = 2.5 },
					{ parts = makeRing(56, WHITE, 0.06), radius = 3.5, at = T.seal + 0.4, spin = -2 },
					{ parts = makeRing(72, GOLD, 0.12), radius = 5, at = T.seal + 0.8, spin = 1.6 },
				}
				local star = {}
				for i = 1, 6 do star[i] = part(WHITE, V(0.05, 0.05, 1), 1) end
				local ticks = {}
				for i = 1, 24 do ticks[i] = part(i % 2 == 0 and GOLD or WHITE, V(0.07, 0.05, 1), 1) end
				local glow = part(GOLD, V(0.05, 10, 10), 1, nil, Enum.PartType.Cylinder)
				glow.CFrame = CFrame.new(ground - V(0, 0.04, 0)) * FLAT

				-- Act II: pillar, motes, feathers, crown rings --------------------
				local shaft, shaftA, shaftB = beam(GOLD, 0.82)
				local core, coreA, coreB = beam(WHITE, 0.86)
				local outer = part(GOLD, V(1, 5, 5), 1, nil, Enum.PartType.Cylinder)
				local inner = part(IVORY, V(1, 3, 3), 1, Enum.Material.ForceField, Enum.PartType.Cylinder)
				local motes, feathers = {}, {}
				for i = 1, 70 do motes[i] = part(i % 3 == 0 and WHITE or GOLD, V(0.09, 0.09, 0.09), 1, nil, Enum.PartType.Ball) end
				for i = 1, 36 do
					local f = part(i % 2 == 0 and WHITE or GOLD, V(0.13, 0.38, 0.03), 1)
					new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, f)
					feathers[i] = f
				end
				local crown = {
					{ parts = makeRing(42, GOLD, 0.06), radius = 1.5, lock = 1.05, speed = 2.1, tilt = V(1.1, 0, 0.4) },
					{ parts = makeRing(36, WHITE, 0.045), radius = 1.15, lock = 0.82, speed = -3.2, tilt = V(-0.5, 0, 1.2) },
					{ parts = makeRing(30, GOLD, 0.05), radius = 0.85, lock = 0.6, speed = 4.4, tilt = V(0.7, 0, -1) },
				}
				for _, c in ipairs(crown) do
					c.edges = {}
					for i = 1, 4 do c.edges[i] = { beam(GOLD, 0.7) } end
				end
				local points = {}
				for i = 1, 10 do points[i] = part(i % 2 == 0 and WHITE or GOLD, V(0.06, 0.06, 1), 1) end

				-- Glow that fills the body from the head downwards
				local glows = {}
				for _, p in ipairs(character:GetChildren()) do
					if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
						local h = new("Highlight", { Adornee = p, FillColor = IVORY, OutlineColor = GOLD, FillTransparency = 1,
							OutlineTransparency = 1, DepthMode = Enum.HighlightDepthMode.Occluded }, folder)
						table.insert(glows, { h, clamp((2 - (p.Position.Y - root.Position.Y)) / 5, 0, 1) })
					end
				end

				-- Act III: shockwave and wings ------------------------------------
				local wave, wave2 = makeRing(72, WHITE, 0.14), makeRing(72, GOLD, 0.07)
				local wings = state.makeWings(folder, { rgb(150, 108, 40), rgb(182, 138, 56), rgb(212, 170, 80), rgb(236, 200, 112) }, math.rad(31))
				local michael = state.makeMichael(folder, 1.2)
				local decals = {}
				for _, d in ipairs(character:GetDescendants()) do
					if d:IsA("Decal") then decals[d] = d.Transparency end
				end
				local function showAvatar(visible)
					for _, d in ipairs(character:GetDescendants()) do
						if d:IsA("BasePart") then d.LocalTransparencyModifier = visible and 0 or 1
						elseif decals[d] then d.Transparency = visible and decals[d] or 1 end
					end
				end
				table.insert(undo, function() showAvatar(true) end)
				local loose = {}
				for i = 1, 22 do
					local f = part(i % 3 == 0 and GOLD or WHITE, V(0.16, 0.6, 0.025), 1, Enum.Material.SmoothPlastic)
					new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, f)
					loose[i] = f
				end

				-- Pose: R6 and R15, every joint optional --------------------------
				local joints = {}
				local KEYS = { Neck = "neck", RootJoint = "root", Root = "root", ["Right Shoulder"] = "right", RightShoulder = "right", ["Left Shoulder"] = "left", LeftShoulder = "left" }
				for _, d in ipairs(character:GetDescendants()) do
					local key = KEYS[d.Name]
					if key and d:IsA("Motor6D") then
						table.insert(joints, { d, key, d.C0.Rotation })
					elseif key and d:IsA("AnimationConstraint") and d.Attachment0 then
						table.insert(joints, { d, key, d.Attachment0.CFrame.Rotation })
					end
				end
				local hasRoot = false
				for _, j in ipairs(joints) do hasRoot = hasRoot or j[2] == "root" end
				table.insert(undo, function()
					for _, j in ipairs(joints) do j[1].Transform = CFrame.identity end
					if not hasRoot then root.CFrame = startRoot end
				end)
				root.Anchored, humanoid.WalkSpeed = true, 0

				local t, hold, held, cue = 0, 0, false, 1
				local function lift()
					if t < T.snap then return 2.2 * smooth(span(t, 2.7, T.snap)) end
					return (2.2 + 0.7 * out3(span(t, T.snap, 5.2))) * (1 - smooth(span(t, 7.4, 8.5)))
				end
				stepped = RunService.Stepped:Connect(function()
					local weight = smooth(span(t, 0, 0.6)) * (1 - smooth(span(t, T.handback, T.finish)))
					local open = smooth(span(t, T.snap, T.snap + 0.35))
					local pose = {
						neck = CFrame.Angles(0.34 + 0.14 * open, 0, 0),
						right = CFrame.Angles(0.05 + 0.15 * open, 0, 0.16 + 0.55 * open),
						left = CFrame.Angles(0.05 + 0.15 * open, 0, -0.16 - 0.55 * open),
						root = CFrame.new(0, lift(), 0),
					}
					for _, j in ipairs(joints) do
						local r = j[3]
						j[1].Transform = CFrame.identity:Lerp(r:Inverse() * pose[j[2]] * r, j[2] == "root" and 1 or weight)
					end
				end)

				local score = { { 0, "whoosh", 0.5 }, { 0.05, "choir", 0.45 }, { T.seal + 0.55, "chime", 0.3, 0.8 }, { T.seal + 0.95, "chime", 0.3, 1 }, { T.seal + 1.35, "chime", 0.35, 1.2 },
					{ T.descent, "boom", 0.35, 1.4 }, { 2.3, "choir", 0.6, 1.25 }, { 2.7, "riser", 0.45 }, { T.snap, "boom", 0.7 }, { T.snap + 0.02, "title", 0.4 }, { T.wings, "wings", 0.6 }, { 5.3, "wings", 0.35, 0.8 }, { 5.9, "chime", 0.4, 0.75 } }

				camera.CameraType = Enum.CameraType.Scriptable

				local function draw()
					local height = lift()
					local at = origin.Position + V(0, height, 0)
					if not hasRoot then root.CFrame = startRoot + V(0, height, 0) end
					local head = character:FindFirstChild("Head")
					local headTop = (head and head.Position or at + V(0, 1.5, 0)) + V(0, 0.6 + (head and hasRoot and 0 or 0.1), 0)
					local act = smooth(span(t, 0, 1.3))
					local leave = smooth(span(t, T.handback, T.finish))
					local weight = act * (1 - leave)
					local since = t - T.snap
					local burst = since >= 0 and exp(-since * 4) * (reduced and 0.3 or 1) or 0

					-- lighting
					Lighting.Ambient = lit.Ambient:Lerp(rgb(150, 132, 96), weight)
					Lighting.OutdoorAmbient = lit.OutdoorAmbient:Lerp(rgb(160, 142, 105), weight)
					Lighting.ColorShift_Top = lit.ColorShift_Top:Lerp(rgb(255, 226, 150), weight)
					air.Density = lerp(aired.Density, aired.Density * 0.6, weight)
					air.Haze = lerp(aired.Haze, aired.Haze * 0.3, weight)
					air.Glare = lerp(aired.Glare, math.max(aired.Glare, 0.6), weight)
					air.Color = aired.Color:Lerp(IVORY, weight)
					grade.TintColor = WHITE:Lerp(rgb(255, 243, 216), weight)
					grade.Saturation, grade.Contrast = 0.08 * weight, 0.1 * weight
					grade.Brightness = INTENSITY.flare * burst
					bloom.Intensity = 0.35 * weight + INTENSITY.bloom * burst
					rays.Intensity = 0.06 * weight + INTENSITY.sunRays * burst

					-- sky break: rings open and clouds part
					local open = out3(span(t, 0, 1.6))
					placeRing(skyInner, CFrame.new(sky) * CFrame.Angles(0, t * 0.15, 0), 4 + 12 * open, 0.6, 1 - 0.55 * weight, 1)
					placeRing(skyOuter, CFrame.new(sky + V(0, 0.8, 0)) * CFrame.Angles(0, -t * 0.1, 0), 7 + 17 * open, 1.1, 1 - 0.3 * weight, 1)
					for i, c in ipairs(clouds) do
						local a = i / #clouds * TAU + t * 0.04
						c.CFrame = CFrame.lookAt(sky + around(a, 14 + 16 * open + (i % 3) * 3, (i % 4) * 0.7), sky)
						c.Transparency = 1 - 0.3 * weight
					end

					-- seal: each ring draws itself, spins down and locks
					local front = since >= 0 and out3(span(since, 0, 0.6)) * 14 or 0
					for _, r in ipairs(seal) do
						local k = span(t, r.at, r.at + 0.55)
						local flash = exp(-((t - r.at - 0.55) * 9) ^ 2)
						local turn = r.spin * (1 - out3(k))
						placeRing(r.parts, CFrame.new(ground) * CFrame.Angles(0, turn, 0), r.radius, 0.05 + 0.04 * (r.radius > 4 and 1 or 0) + 0.12 * flash,
							front > r.radius and 1 or 0.05, k)
					end
					local drawn = span(t, T.seal + 1.05, T.seal + 1.6)
					for i, line in ipairs(star) do
						local a = (i - 1) * TAU / 6 + (1 - out3(drawn)) * 1.5
						local from, to = ground + around(a, 3.5), ground + around(a + TAU / 3, 3.5)
						segment(line, from, from:Lerp(to, math.max(drawn, 0.01)), 0.06)
						line.Transparency = (drawn <= 0 or front > 2.5) and 1 or 0.15
					end
					for i, tick in ipairs(ticks) do
						local a = i / 24 * TAU + t * 0.12
						segment(tick, ground + around(a, 3.85), ground + around(a, i % 2 == 0 and 4.65 or 4.25), 0.07)
						tick.Transparency = (t < T.seal + 1.1 + i * 0.012 or front > 4.2) and 1 or 0.2
					end
					glow.Transparency = 1 - 0.14 * span(t, T.seal, 1.8) * (1 - span(t, T.snap, 5))

					-- pillar: drops from the break, later fades from the bottom up
					local down = out3(span(t, T.descent, T.descent + 0.3))
					local rise = smooth(span(t, T.fade, T.finish - 0.1))
					local bottom = sky:Lerp(ground, down):Lerp(sky, rise)
					local shown = t > T.descent and rise < 0.99
					shaftA.WorldPosition, shaftB.WorldPosition = sky, bottom
					coreA.WorldPosition, coreB.WorldPosition = sky, bottom
					shaft.Width0, shaft.Width1, shaft.Enabled = 9 * INTENSITY.pillar, 4.4 * INTENSITY.pillar, shown
					core.Width0, core.Width1, core.Enabled = 3 * INTENSITY.pillar, 1.3 * INTENSITY.pillar, shown
					local length = math.max((sky - bottom).Magnitude, 0.1)
					for _, c in ipairs({ { outer, 4.8, 0.93 }, { inner, 3, 0.5 } }) do
						c[1].Size = V(length, c[2] * INTENSITY.pillar, c[2] * INTENSITY.pillar)
						c[1].CFrame = CFrame.new((sky + bottom) / 2) * FLAT
						c[1].Transparency = shown and c[3] or 1
					end
					for i, m in ipairs(motes) do
						local k = (i * 0.618 + (t - T.descent) * 0.32) % 1
						local y = 1 + 22 * (1 - k) ^ 2.4 -- falls fast, then drifts
						m.CFrame = CFrame.new(ground + around(i * 2.4 + t * 0.3, 1.3 + (i % 5) * 0.3, y))
						m.Transparency = shown and 1 - sin(k * math.pi) * (1 - rise) or 1
					end
					for i, f in ipairs(feathers) do
						local k = (t - 2.45 - (i % 12) * 0.09) / 2.2
						local alive = k > 0 and k < 1
						f.CFrame = CFrame.new(ground + around(i * 0.72 + t * 1.5, 2.5 - k * 0.6, k * 8 + (i % 3) * 0.2)) * CFrame.Angles(sin(t * 2 + i) * 0.6, t * 2 + i, 0.6)
						f.Transparency = alive and 1 - sin(k * math.pi) * 0.9 or 1
					end

					-- three gyroscope rings that align into one crown
					local born = out3(span(t, T.descent + 0.1, T.descent + 0.6))
					local align = smooth(span(t, T.align, T.snap))
					local spinTime = t + 0.35 * span(t, T.descent, T.snap) ^ 2 * 3
					local back = origin:VectorToWorldSpace(V(0, 0, 0.55))
					local frames = {}
					for index, c in ipairs(crown) do
						local free = 1 - align
						local bob = since >= 0 and sin(t * 3) * 0.03 or 0
						local centre = headTop + V(0, 0.45 + 0.5 * free + (index - 1) * 0.11 * align + bob, 0) + back * free
						local frame = CFrame.new(centre) * CFrame.Angles(c.tilt.X * free, 0, c.tilt.Z * free) * CFrame.Angles(0, spinTime * c.speed * (1 - align * 0.85), 0)
						local radius = lerp(c.radius, c.lock, align) * born
						frames[index] = frame
						local see = lerp(0.05, 1, leave)
						placeRing(c.parts, frame, radius, 0.05, born > 0 and see or 1, 1, since < 0)
						for i, edge in ipairs(c.edges) do
							local b, a0, a1 = edge[1], edge[2], edge[3]
							local from, to = (i - 1) * TAU / 4, i * TAU / 4
							local function place(attachment, angle)
								local forward = frame:VectorToWorldSpace(V(cos(angle), 0, sin(angle)))
								attachment.WorldCFrame = CFrame.fromMatrix(frame:PointToWorldSpace(around(angle, radius + 0.07)), forward, frame.UpVector)
							end
							place(a0, from); place(a1, to)
							b.CurveSize0, b.CurveSize1 = radius * 0.55, radius * 0.55
							b.Width0, b.Width1, b.Enabled = 0.09, 0.09, born > 0 and leave < 0.6
						end
					end
					for i, p in ipairs(points) do
						local a = i / 10 * TAU + t * 0.4
						local from = frames[1]:PointToWorldSpace(around(a, 1.05))
						local k = FX.ease(span(t, T.snap, T.snap + 0.25))
						segment(p, from, from + V(0, (i % 2 == 0 and 0.42 or 0.22) * k + 0.01, 0) + around(a, 0.08), 0.06)
						p.Transparency = since >= 0 and lerp(0, 1, leave) or 1
					end

					-- body glow, head first
					for _, g in ipairs(glows) do
						local k = smooth(span(t, 2.6 + g[2] * 1.2, 3.1 + g[2] * 1.2)) * (1 - smooth(span(t, 7.8, T.finish)))
						g[1].FillTransparency = 1 - (0.18 + 0.3 * burst) * k
						g[1].OutlineTransparency = 1 - 0.8 * k
					end

					-- shockwave
					local fade = span(since, 0, 0.75)
					local live = since >= 0 and fade < 1
					placeRing(wave, CFrame.new(ground + V(0, 0.1, 0)), 0.5 + front, 0.16 * (1 - fade) + 0.02, live and fade or 1, 1)
					placeRing(wave2, CFrame.new(ground + V(0, 0.3, 0)), 0.3 + front * 0.82, 0.08, live and 0.3 + 0.7 * fade or 1, 1)

					-- wings: unfold from the back with a heavy downbeat, then slow flaps
					local open = FX.ease(span(t, T.wings, T.wings + 0.8))
					local flying = math.max(t - T.wings - 0.5, 0)
					local beat = math.sin(flying * 3.4) * math.min(flying * 2, 1)
					local lag = math.sin(flying * 3.4 - 0.9) * math.min(flying * 2, 1)
					local reverting = smooth(span(t, T.handback, T.handback + 0.35))
					local gone = since < 0 and 1 or reverting
					-- raised 0.6 so the larger body still stands on the same floor
					local body = origin * CFrame.new(0, height + 0.6, 0)
					michael(body, t, since < 0 and 1 or math.max(1 - span(since, 0, 0.3), reverting))
					wings(body * CFrame.new(0, 0.15, 0.55), math.max(open, 0), beat * 0.55, lag * 0.55, 1.35, gone)
					local transformed = since >= 0 and reverting < 0.5
					showAvatar(not transformed)
					for _, g in ipairs(glows) do g[1].Enabled = not transformed end
					if transformed then -- his own halo replaces the crown
						for _, c in ipairs(crown) do
							for _, p in ipairs(c.parts) do p.Transparency = 1 end
							for _, edge in ipairs(c.edges) do edge[1].Enabled = false end
						end
						for _, p in ipairs(points) do p.Transparency = 1 end
					end

					-- feathers shaken loose by the first beat
					for i, f in ipairs(loose) do
						local age = t - T.wings - 0.35 - (i % 6) * 0.1
						local side = i % 2 == 0 and 1 or -1
						local out = 1.2 + (i * 0.618) % 1 * 3.2
						local drift = out3(span(age, 0, 1.2))
						local at_ = origin:PointToWorldSpace(V(side * (0.6 + out * drift) + sin(age * 3 + i) * 0.3,
							height + 1.6 - math.max(age, 0) * (0.8 + (i % 4) * 0.2), 0.7 + (i % 3 - 1) * 0.9 * drift))
						f.CFrame = CFrame.new(at_) * CFrame.Angles(sin(age * 2.6 + i) * 0.7, i, side * 1.2 + sin(age * 3.3 + i) * 0.6)
						f.Transparency = age > 0 and math.min(1, span(age, 1.4, 2.4) + leave) or 1
					end

					-- camera
					local angle, radius, eye, aim, lens = math.rad(catmull(t, 2)), catmull(t, 3), catmull(t, 4), catmull(t, 5), catmull(t, 6)
					local centre = origin.Position + V(0, height * 0.7, 0)
					local position = origin:PointToWorldSpace(around(angle, radius, eye)) + V(0, height * 0.4, 0)
					local view = CFrame.lookAt(position, centre + V(0, aim, 0))
					if since >= 0 then lens += INTENSITY.fovPulse * (reduced and 0.4 or 1) * span(since, 0, 0.08) * exp(-since * 4) end
					local hand = smooth(span(t, T.handback, T.finish))
					camera.CFrame, camera.FieldOfView = view:Lerp(startView, hand), lerp(lens, fov, hand)
				end

				RunService:BindToRenderStep("GlassUI_Cutscene", Enum.RenderPriority.Camera.Value + 2, function(dt)
					local ran, err = pcall(function()
						-- hit-stop: everything hangs for a moment as the rings lock
						if not held and t + dt >= T.snap then
							held, hold, t = true, T.still, T.snap - 0.001
							dt = 0
						elseif hold > 0 then
							hold -= dt
							dt = 0
						end
						t += dt
						while score[cue] and t >= score[cue][1] do
							local c = score[cue]
							cue += 1
							if not silent() then SFX.play(c[2], c[3], c[4], folder) end
						end
						if t >= T.finish or player.Character ~= character or humanoid.Health <= 0 or (t > 0.3 and humanoid.MoveDirection.Magnitude > 0.1) then
							finished()
							return
						end
						draw()
					end)
					if not ran then
						warn("[GlassUI] Divine cutscene stopped: " .. tostring(err))
						finished()
					end
				end)
			end)
			if not ok then
				warn("[GlassUI] Divine cutscene setup failed: " .. tostring(problem))
				cleanup()
				return nil
			end
			return cleanup
		end
	end)()

	local lastEnd = 0
	local function stop()
		local c = active
		if not c then return end
		active = nil
		state.inCutscene = false
		if c.custom then
			c.custom()
			lastEnd = os.clock()
			gui.Enabled, screen.Enabled = c.guiEnabled, false
			title.TextTransparency, title.TextStrokeTransparency, subtitle.TextTransparency = 1, 1, 1
			if state.paintAura then state.paintAura(c.name) end
			return
		end
		RunService:UnbindFromRenderStep("GlassUI_Cutscene")
		c.stepped:Disconnect()
		c.bloom:Destroy()
		if c.director then c.director.cleanup() end
		c.ended = os.clock()
		lastEnd = c.ended
		for _, joint in ipairs(c.joints) do joint.object.Transform = CFrame.identity end
		state.lift, state.voidScene, state.voidEyes, state.voidBody = 0, false, 0, nil
		if c.rig then c.rig.cleanup() end
		local camera_ = workspace.CurrentCamera
		camera_.CameraType, camera_.FieldOfView = c.cameraType, c.fov
		gui.Enabled, screen.Enabled = c.guiEnabled, false
		grade.Parent = nil
		folder:Destroy()
		if (not c.ignited or c.name == "Spirit" or c.name == "Inferno" or c.name == "Storm" or c.name == "Void") and state.paintAura then state.paintAura(c.name) end
	end
	state.stopCutscene = stop

	local function play(name)
		local scene = scenes[name] or (name == "Nightmxre" and {})
		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if active or os.clock() - lastEnd < 0.3 or not (scene and rootPart and humanoid and humanoid.Health > 0) then return end

		if name == "Nightmxre" then
			if not state.playNightmare then return end
			local c = { name = name, guiEnabled = gui.Enabled }
			state.paintAura("Off")
			active, state.inCutscene = c, true
			gui.Enabled, screen.Enabled = false, true
			flash.BackgroundTransparency = 1
			title.Text, subtitle.Text, title.TextColor3 = "NIGHTMXRE", "it never left", rgb(170, 12, 18)
			titleScale.Scale, underline.BackgroundTransparency = 1, 1
			title.TextTransparency, title.TextStrokeTransparency, subtitle.TextTransparency = 1, 1, 1
			top.Size, bottom.Size = UDim2.fromScale(1, 0), UDim2.fromScale(1, 0)
			local cancel = nil
			local quiet = muted or SFX.muted
			local function main()
				Tween(top, 1.2, { Size = UDim2.fromScale(1, 0.12) })
				Tween(bottom, 1.2, { Size = UDim2.fromScale(1, 0.12) })
				cancel = state.playNightmare(character, rootPart, humanoid, quiet, function() if active == c then stop() end end)
				for _, step in ipairs({ { 14, 0 }, { 16.4, 0.12 } }) do
					task.delay(step[1], function()
						if active ~= c then return end
						top.Size, bottom.Size = UDim2.fromScale(1, step[2]), UDim2.fromScale(1, step[2])
					end)
				end
				task.delay(17.8, function()
					if active ~= c then return end
					Tween(title, 0.15, { TextTransparency = 0 })
					task.delay(0.9, function()
						if active == c then Tween(subtitle, 0.8, { TextTransparency = 0 }) end
					end)
				end)
			end
			c.custom = function()
				if cancel then cancel() end
			end
			cancel = state.playPrologue and state.playPrologue(function(finished)
				if active ~= c then return end
				if finished then main() else stop() end
			end, quiet, calm)
			if not cancel then main() end
			return
		end

		if name == "Divine" then
			local c = { name = name, guiEnabled = gui.Enabled }
			state.paintAura("Off")
			c.custom = playDivine(character, rootPart, humanoid, function() return muted end, calm, function() if active == c then stop() end end)
			if not c.custom then state.paintAura(name) return end
			active, state.inCutscene = c, true
			gui.Enabled, screen.Enabled = false, true
			flash.BackgroundTransparency = 1
			top.Size, bottom.Size = UDim2.fromScale(1, 0), UDim2.fromScale(1, 0)
			Tween(top, 0.6, { Size = UDim2.fromScale(1, 0.09) })
			Tween(bottom, 0.6, { Size = UDim2.fromScale(1, 0.09) })
			title.Text, subtitle.Text, title.TextColor3 = "ARCHANGEL MICHAEL", scene.subtitle, scene.color
			titleScale.Scale, underline.BackgroundTransparency = 1, 1
			title.TextTransparency, title.TextStrokeTransparency, subtitle.TextTransparency = 1, 1, 1
			task.delay(4.6, function()
				if active ~= c then return end
				Tween(title, 0.4, { TextTransparency = 0, TextStrokeTransparency = 0.5 })
				Tween(subtitle, 0.4, { TextTransparency = 0 })
				task.delay(3, function()
					if active ~= c then return end
					Tween(title, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
					Tween(subtitle, 0.4, { TextTransparency = 1 })
					Tween(top, 0.5, { Size = UDim2.fromScale(1, 0) })
					Tween(bottom, 0.5, { Size = UDim2.fromScale(1, 0) })
				end)
			end)
			return
		end

		local camera_ = workspace.CurrentCamera
		local c = { name = name, joints = {}, cameraType = camera_.CameraType, fov = camera_.FieldOfView, cframe = camera_.CFrame, guiEnabled = gui.Enabled, t = 0, ignited = false }
		active = c
		c.cue, state.inCutscene = 1, true
		folder = new("Folder", { Name = "GlassUI_CutsceneFx" }, camera_)
		local look = rootPart.CFrame.LookVector
		local origin = CFrame.lookAt(rootPart.Position, rootPart.Position + V(look.X, 0, look.Z))

		state.paintAura("Off")
		state.voidScene = name == "Void"
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character, camera_ }
		local hit = workspace:Raycast(rootPart.Position, V(0, -12, 0), params)
		local floor = V(rootPart.Position.X, hit and hit.Position.Y + 0.08 or rootPart.Position.Y - 3, rootPart.Position.Z)
		local animateSet, rig = sets[name](origin, floor, scene.ignite, character)
		c.rig = rig
		state.voidBody = rig and rig.body
		local joints = {}
		for _, d in ipairs((state.voidBody or character):GetDescendants()) do
			local key = ALIAS[d.Name] or d.Name
			if d:IsA("Motor6D") then
				table.insert(joints, { object = d, key = key, rotation = d.C0.Rotation })
			elseif d:IsA("AnimationConstraint") and d.Attachment0 then
				table.insert(joints, { object = d, key = key, rotation = d.Attachment0.CFrame.Rotation })
			end
		end

		c.joints = joints
		c.bloom = effect("BloomEffect", { Intensity = 0.5, Size = 28, Threshold = 1.3, Parent = Lighting })
		gui.Enabled, screen.Enabled = false, true
		grade.Parent = Lighting
		apply(grade, { TintColor = Theme.White, Saturation = 0, Contrast = 0, Brightness = 0 })
		top.Size, bottom.Size = UDim2.fromScale(1, 0), UDim2.fromScale(1, 0)
		Tween(top, 0.6, { Size = UDim2.fromScale(1, 0.11) })
		Tween(bottom, 0.6, { Size = UDim2.fromScale(1, 0.11) })
		title.Text, subtitle.Text = scene.title or name:upper(), scene.subtitle
		title.TextColor3 = scene.color
		title.TextTransparency, title.TextStrokeTransparency, subtitle.TextTransparency = 1, 1, 1
		camera_.CameraType = Enum.CameraType.Scriptable
		titleScale.Scale, underline.Size, underline.BackgroundColor3 = scene.gentle and 1.12 or 3.5, UDim2.fromOffset(0, 3), scene.color
		flash.BackgroundTransparency = 1

		-- Joint transforms never replicate, so only you see the pose.
		c.stepped = RunService.Stepped:Connect(function()
			local pose, lift = poseAt(scene.pose, c.t)
			local weight = math.clamp(math.min(scene.snap and 1 or c.t / 0.5, (scene.length - c.t) / 0.7), 0, 1)
			state.lift = lift * weight
			for _, joint in ipairs(joints) do
				local wanted = pose[joint.key]
				if wanted then
					if joint.key == "Root" then wanted = CFrame.new(0, lift, 0) * wanted end
					local r = joint.rotation
					joint.object.Transform = joint.object.Transform:Lerp(r:Inverse() * wanted * r, weight)
				end
			end
		end)

		local ready, result = pcall(direct, name, scene, origin, floor, state.voidBody or character)
		if not ready then
			warn("[GlassUI] cutscene setup failed: " .. tostring(result))
			stop()
			return
		end
		c.director = result
		if name == "Inferno" and soundtrack and not muted and not SFX.muted then -- lives in the folder, so Skip stops it too
			new("Sound", { SoundId = soundtrack, Volume = 0.8 * SFX.master / 0.7 }, folder):Play()
		end
		if name == "Storm" and state.trumpets and not muted and not SFX.muted then -- in the folder, so Skip stops it too
			new("Sound", { SoundId = state.trumpets, Volume = 0.95 * SFX.master / 0.7 }, folder):Play()
		end
		-- Inferno "edit": hits timed to the claw poses and the eruption.
		-- time, word, zoom punch, tilt, black-and-white
		local cuts = {
			{ 0.55, "CRAWL", 9, -7 }, { 1.1, "OUT", 11, 7 }, { 1.65, "OF", 13, -9 }, { 2.2, "THE ABYSS", 18, 9, true },
			{ 3.2, "NO MERCY", 14, -8 }, { 3.7, "NO CHAINS", 18, 10, true }, { 4.2, "", 30, -14 }, { 4.5, "", 14, 10, true },
			{ 4.8, "", 16, -10 }, { 5.3, "", 10, 6 },
			{ 6.4, "RISE", 22, -10, true }, { 7.1, "KING", 16, 8 }, { 7.6, "OF", 16, -8 }, { 8.4, "HELL", 32, 12, true },
			{ 8.9, "", 12, -6 }, { 9.6, "", 20, 8, true },
		}
		if name == "Spirit" then
			cuts = {} -- no slam words or zoom punches: this one stays quiet
		end
		if name == "Void" then
			cuts = {
				{ 1.6, "SILENCE", 8, -5 }, { 3.15, "RISE", 16, 8 }, { 4.6, "", 18, -9, true }, { 6, "CONSUME", 12, 6 },
				{ 7.6, "ALL", 10, -7 }, { 8.95, "LIGHT", 14, 8 }, { 10, "", 30, -13, true }, { 11.95, "NOTHING", 16, 9 },
				{ 14.05, "ESCAPES", 20, -10, true }, { 16.35, "", 24, 11 },
			}
		end
		local nextCut, last = 1, nil
		local function temp(object, life) task.delay(life, function() object:Destroy() end) return object end
		local function slam(word, side)
			-- red and cyan ghosts snap into the white word, like a chromatic split
			for i, info in ipairs({ { scene.gentle and rgb(60, 190, 180) or rgb(255, 30, 20), -18 }, { rgb(0, 225, 255), 18 }, { Theme.White, 0 } }) do
				local l = temp(label(screen, word, 92, info[1], Enum.FontWeight.Heavy, {
					AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, info[2] * 2, 0.5, i * 2), Size = UDim2.new(1, 0, 0, 110),
					TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = false, Rotation = side, ZIndex = 2 + i,
					TextTransparency = i < 3 and 0.3 or 0,
				}), 0.45)
				local scale = new("UIScale", { Scale = 2.4 }, l)
				Tween(scale, 0.12, { Scale = 1 }, Enum.EasingStyle.Quint)
				Tween(l, 0.12, { Position = UDim2.new(0.5, info[2] * 0.25, 0.5, 0) })
				task.delay(0.3, function() if l.Parent then Tween(l, 0.14, { TextTransparency = 1 }) end end)
			end
		end
		local function edit(t, view, angle)
			local cut = cuts[nextCut]
			if cut and t >= cut[1] then
				nextCut, last = nextCut + 1, cut
				if cut[2] ~= "" then slam(cut[2], cut[4] / 3) end
				if not calm and not scene.gentle then
					blink(cut[5] and Theme.White or scene.color, cut[5] and 0.45 or 0.28)
					for _ = 1, 7 do -- glitch bars
						temp(panel({ Position = UDim2.fromScale(math.random() * 0.3 - 0.15, math.random()), Size = UDim2.new(1, 0, 0, math.random(2, 14)),
							BackgroundColor3 = math.random() < 0.5 and rgb(255, 40, 20) or rgb(0, 230, 255), BackgroundTransparency = 0.45, ZIndex = 2 }), 0.08)
					end
				end
				if not scene.gentle then speedLines(scene.color) end
				if not muted then SFX.play(scene.gentle and "chime" or "land", 0.7, 0.8, folder) end
			end
			if not last then return view, angle end
			local k = math.exp(-(t - last[1]) * 9) -- every hit snaps in, then eases out
			if last[5] and t - last[1] < 0.22 and not calm then
				grade.Saturation, grade.Contrast, grade.TintColor = -1, 0.9, Theme.White
			end
			local shake = Vector3.new(math.noise(t * 38, 1.5), math.noise(t * 41, 7.2), 0) * k * (calm and 0.2 or 1.3)
			return view * CFrame.new(shake) * CFrame.Angles(0, 0, math.rad(last[4] * k)), math.clamp(angle - last[3] * k, 18, 110)
		end

		local tick, hold, stopped = 0, 0, false
		local function step(dt)
			-- Hit-stop: scene time holds for a few frames on the moment of impact.
			if not stopped and c.t + dt >= scene.ignite then
				stopped, hold, dt = true, AuraCutscenes[name].hitstop, scene.ignite - c.t + 1e-4
			elseif hold > 0 then
				hold -= dt
				dt = 0
			end
			c.t += dt
			tick += dt
			local t = c.t
			local score = scores[name]
			while score and score[c.cue] and t >= score[c.cue][1] do
				local cue = score[c.cue]
				c.cue += 1
				if not muted then SFX.play(cue[2], cue[3], cue[4], folder) end
			end
			-- Moving, dying or respawning ends it, so it never gets in the way of play.
			if t >= scene.length or player.Character ~= character or humanoid.Health <= 0 or (t > 0.3 and humanoid.MoveDirection.Magnitude > 0.1) then
				stop()
				return
			end
			if rig then animateSet(t) end -- moves the copy before the camera looks for it
			local centre = rig and rig.body.HumanoidRootPart.Position or rootPart.Position
			local frame = rig and rig.frame(t) or origin
			local director = c.director
			local f = director.update(t, dt, centre, hold > 0)
			local position, target, fov, roll
			if director.spline then
				position, target, fov, roll = director.spline(t)
			else
				position, target, fov = cameraAt(scene.camera, t)
				roll = math.sin(t * 0.6) * 4
			end
			local look = frame:PointToWorldSpace(target)
			if rig then look = rig.track(t, look) end
			local view, angle = director.camera(t, f, frame:PointToWorldSpace(position), look, fov, roll)
			if rig then view += Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * rig.shake(t) end
			if scene.handback then
				local k = math.clamp((t - scene.length + scene.handback) / scene.handback, 0, 1)
				if k > 0 then
					k = k * k * (3 - 2 * k)
					view, angle = view:Lerp(c.cframe, k), angle + (c.fov - angle) * k
					if not c.closing then
						c.closing = true
						Tween(top, scene.handback, { Size = UDim2.fromScale(1, 0) })
						Tween(bottom, scene.handback, { Size = UDim2.fromScale(1, 0) })
					end
				end
			end
			if name ~= "Storm" and name ~= "Divine" then view, angle = edit(t, view, angle) end
			camera_.CFrame, camera_.FieldOfView = view, angle
			c.bloom.Intensity, c.bloom.Size = 0.4 + f.impact * (calm and 0.6 or scene.gentle and 1.2 or 2.2), 28 + f.impact * 24
			if not rig then animateSet(t, centre, state.lift or 0) end
			if tick > 0.05 then
				tick = 0
				scene.during(centre, t)
				if t < scene.ignite and not scene.gentle then -- energy gathers, faster as the moment nears
					for i = 1, math.ceil(t / scene.ignite * 4) do
						local from = centre + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 14
						line(from, from:Lerp(centre, 0.35), 0.08, scene.color, 0.3)
					end
				end
			end
			if t >= scene.ignite and not c.ignited then
				c.ignited = true
				if name ~= "Spirit" and name ~= "Inferno" and name ~= "Storm" and name ~= "Void" then state.paintAura(name) end
				scene.strike(centre)
				task.delay(0.4, function()
					if active ~= c then return end
					Tween(titleScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
					Tween(underline, 0.7, { Size = UDim2.fromOffset(420, 3) }, Enum.EasingStyle.Quint)
				end)
				if not scene.gentle then speedLines(scene.color) end
				if scene.gentle then
					blink(rgb(255, 246, 226), calm and 0.08 or 0.28)
				elseif scene.whiteHot then
					blink(rgb(255, 250, 230), calm and 0.12 or 0.8)
					task.delay(0.12, function()
						if active == c then blink(scene.color, calm and 0.08 or 0.5) end
					end)
				else
					blink(scene.color, calm and 0.12 or 0.55)
				end
				for i = 1, scene.gentle and 0 or 2 do -- two aftershocks
					task.delay(i * 1.1, function()
						if active ~= c then return end
						shock(rig and rig.body.HumanoidRootPart.Position or floor, 9 + i * 4, scene.color, 0.8)
						speedLines(scene.color)
						blink(scene.color, calm and 0.05 or 0.2)
					end)
				end
			end
			local shown = math.clamp(math.min((t - scene.ignite - 0.4) / 0.6, (scene.length - 0.3 - t) / 0.5), 0, 1)
			title.TextTransparency, title.TextStrokeTransparency, subtitle.TextTransparency = 1 - shown, 1 - shown * 0.5, 1 - shown
			underline.BackgroundTransparency = 1 - shown
		end
		RunService:BindToRenderStep("GlassUI_Cutscene", Enum.RenderPriority.Camera.Value + 2, function(dt)
			local ran, problem = pcall(step, dt)
			if not ran then
				warn("[GlassUI] cutscene stopped: " .. tostring(problem))
				stop()
			end
		end)
	end
	connect(skip.Activated, function() SFX.play("off", 0.5); stop() end)

	local auto = false
	local playButton = new("TextButton", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 70, 0.5, 0), Size = UDim2.fromOffset(120, 30),
		BackgroundColor3 = Theme.Black, BackgroundTransparency = 0.45, AutoButtonColor = false, ZIndex = 5,
		Text = "▶ Cutscene", TextSize = 13, TextColor3 = Theme.Text, FontFace = font(Enum.FontWeight.Bold),
	}, state.auraButton)
	corner(playButton, 9)
	glassStroke(playButton, 0.4)
	animate(playButton, function()
		click()
		if state.auraName and (scenes[state.auraName] or state.auraName == "Nightmxre") then
			play(state.auraName)
		else
			playButton.Text = "Pick an aura"
			task.delay(1.5, function() playButton.Text = "▶ Cutscene" end)
		end
	end, true)
	local nextSlot = orders[avatarPage]
	orders[avatarPage] = state.auraSlot
	toggle(avatarPage, "Cutscene on aura pick", function(v) auto = v end)
	toggle(avatarPage, "Reduce cutscene flashing", function(v) calm = v end)
	toggle(avatarPage, "Mute cutscene sounds", function(v) muted = v end)
	orders[avatarPage] = nextSlot
	state.onAura = function(name) if auto then play(name) end end
end)()

-- Nightmxre aura: something tall stands behind you, eyes open in the dark, hands come up -----
;(function()
	local V, rgb, sin, cos, random = Vector3.new, Color3.fromRGB, math.sin, math.cos, math.random
	local BLACK = rgb(4, 3, 5)
	local folder = new("Folder", { Name = "NightmxreAura" }, nil)
	local mood = new("ColorCorrectionEffect", { Name = "NightmxreMood", Enabled = false }, camera)

	local function make(color, material, ball, transparency)
		local p = new("Part", { Color = color, Material = material or Enum.Material.SmoothPlastic, Transparency = transparency or 0,
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Size = V(0.1, 0.1, 0.1) }, folder)
		if ball then new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p) end
		return p
	end
	local function lay(p, a, b, width) -- stretch a part between two points
		p.Size = V(width, width, (b - a).Magnitude + width * 0.6)
		p.CFrame = CFrame.lookAt((a + b) / 2, b)
	end
	local function chain(count) -- a bony limb: thin segments with knotted joints
		local c = {}
		for i = 1, count do c[i] = { make(BLACK, nil, true), make(BLACK, nil, true) } end
		return c
	end
	local function bend(c, points, width)
		for i, seg in ipairs(c) do
			local w = width * (1 - (i - 1) / #c * 0.45)
			lay(seg[1], points[i], points[i + 1], w)
			seg[2].Size, seg[2].CFrame = V(w, w, w) * 1.35, CFrame.new(points[i + 1])
		end
	end

	-- The watcher ---------------------------------------------------------------
	local torso, hips, head, jaw = make(BLACK, nil, true), make(BLACK, nil, true), make(rgb(12, 9, 11), nil, true), make(rgb(0, 0, 0), nil, true)
	local eyes = { make(rgb(255, 244, 230), Enum.Material.Neon, true), make(rgb(255, 244, 230), Enum.Material.Neon, true) }
	local spine, ribs, limbs, fingers = chain(4), {}, {}, {}
	for i = 1, 10 do ribs[i] = make(rgb(22, 17, 19)) end
	for i = 1, 4 do limbs[i] = chain(2) end
	for i = 1, 10 do fingers[i] = chain(2) end

	local teeth = {}
	for i = 1, 14 do teeth[i] = make(rgb(205, 196, 170)) end
	local bodyParts = folder:GetChildren() -- everything so far is the creature itself

	-- Eyes in the dark and hands from the ground
	local watchers, hands = {}, {}
	for i = 1, 9 do
		watchers[i] = { make(rgb(200, 14, 14), Enum.Material.Neon, true), make(rgb(200, 14, 14), Enum.Material.Neon, true), life = random() * 3 }
	end
	for i = 1, 7 do
		local hand = { arm = chain(2), claws = {}, angle = i / 7 * math.pi * 2 + random() * 0.6, radius = 3 + random() * 3, seed = random() * 9 }
		for f = 1, 4 do hand.claws[f] = chain(2) end
		hands[i] = hand
	end

	local mist = make(BLACK, nil, false, 1)
	new("ParticleEmitter", {
		Color = ColorSequence.new(BLACK), LightEmission = 0, LightInfluence = 0, Rate = 45,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 5) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(2, 4), Speed = NumberRange.new(0.2, 1.2), SpreadAngle = Vector2.new(80, 80), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25),
	}, mist)

	local function drawWatcher(cf, t, reach)
		local function at(x, y, z) return cf:PointToWorldSpace(V(x, y, z)) end
		local breath = sin(t * 1.3) * 0.12
		local pelvis, chest, neck = at(0, 0.6, 0.3), at(0, 3.4 + breath, -0.1 - reach), at(0, 4.5 + breath, -0.7 - reach * 1.8)
		bend(spine, { pelvis, at(0, 1.6, 0.7), at(0, 2.7, 0.55 - reach * 0.5), chest, neck }, 0.42)
		torso.Size, torso.CFrame = V(1.5, 2, 0.8), CFrame.lookAt(chest - V(0, 0.4, 0), chest - V(0, 0.4, 0) + cf.LookVector)
		hips.Size, hips.CFrame = V(1.1, 0.7, 0.7), cf * CFrame.new(0, 0.6, 0.3)
		for i, rib in ipairs(ribs) do
			local side, row = i % 2 == 0 and 1 or -1, math.floor((i - 1) / 2)
			lay(rib, at(side * 0.08, 3.4 - row * 0.3 + breath, -0.52 - reach * 0.7), at(side * (0.72 - row * 0.06), 3.15 - row * 0.3, -0.2 - reach * 0.6), 0.08)
		end
		-- the head tilts slowly, then snaps
		local tilt = sin(t * 0.6) * 0.3 + (math.noise(t * 7, 3.1) > 0.3 and math.noise(t * 31, 8.2) * 1.4 or 0)
		local up = cf.UpVector
		local face = CFrame.lookAt(neck + up * 0.45, neck + up * 0.15 + cf.LookVector * 3, up) * CFrame.Angles(0, 0, tilt)
		head.Size, head.CFrame = V(0.95, 1.35, 0.95), face
		jaw.Size, jaw.CFrame = V(0.42, 0.22 + reach * 0.7, 0.2), face * CFrame.new(0, -0.34 - reach * 0.25, -0.42)
		for i, tooth in ipairs(teeth) do -- two ragged rows of needles
			local column, upper = (i - 1) % 7, i <= 7
			local long = 0.08 + (column * 37 % 5) * 0.02 + reach * 0.07
			tooth.Size = V(0.022, long, 0.022)
			tooth.CFrame = face * CFrame.new((column - 3) * 0.055, upper and -0.24 + reach * 0.08 - long / 2 or -0.44 - reach * 0.58 + long / 2, -0.53)
		end
		for i, eye in ipairs(eyes) do eye.Size, eye.CFrame = V(0.09, 0.09, 0.09), face * CFrame.new(i == 1 and -0.19 or 0.19, 0.13, -0.47) end
		for i, side in ipairs({ -1, 1 }) do
			local drift = sin(t * 0.9 + side * 2) * 0.25
			local shoulder, wrist = at(side * 0.85, 3.7 + breath, -0.1 - reach), at(side * (2.1 - reach * 1.2), 0.3 + drift + reach * 1.7, -0.5 - reach * 3.2)
			bend(limbs[i], { shoulder, at(side * (2.2 - reach * 0.3), 2.1 + reach, 0.2 - reach * 1.6), wrist }, 0.3)
			for f = 1, 5 do
				local spread = (f - 3) * 0.17
				local curl = sin(t * 3 + f + side) * 0.12
				local mid = wrist + cf:VectorToWorldSpace(V(side * 0.1 + spread, -0.6, -0.35 + curl))
				bend(fingers[(i - 1) * 5 + f], { wrist, mid, mid + cf:VectorToWorldSpace(V(spread * 0.6, -0.55, -0.3 - curl * 2)) }, 0.11)
			end
			bend(limbs[i + 2], { at(side * 0.35, 0.6, 0.3), at(side * 0.75, -1.2, -0.45), at(side * 0.6, -3, 0.2) }, 0.36)
		end
	end

	-- eyes in the dark (count of them open) and hands (rise 0..1)
	local function drawAround(dt, t, feet, count, onset)
		for i, w in ipairs(watchers) do
			w.life -= dt
			if w.life <= 0 or not w.at then
				local a, r = random() * math.pi * 2, 9 + random() * 9
				w.at, w.life = V(cos(a) * r, 0.8 + random() * 6, sin(a) * r), 1.5 + random() * 4
			end
			local centre = feet + w.at
			local facing = CFrame.lookAt(centre, feet + V(0, 3, 0))
			local open = (i > count or w.life % 1.9 < 0.1 or w.life < 0.15) and 0.001 or 0.11
			for side = 1, 2 do
				w[side].Size = V(0.2, open, 0.08)
				w[side].CFrame = facing * CFrame.new(side == 1 and -0.19 or 0.19, 0, 0)
			end
		end

		for _, h in ipairs(hands) do
			local rise = math.clamp(sin(t * 0.55 + h.seed) * 1.6 + 0.3, 0, 1) * onset
			local base = feet + V(cos(h.angle) * h.radius, -2.6 + rise * 2.6, sin(h.angle) * h.radius)
			local inward = V(-cos(h.angle), 0, -sin(h.angle))
			local across = V(-inward.Z, 0, inward.X)
			local shake = math.noise(t * 6, h.seed) * 0.25
			local elbow = base + V(0, 1.1, 0) - inward * 0.3 + across * shake
			local wrist = elbow + V(0, 0.8, 0) + inward * (0.6 + shake)
			bend(h.arm, { base - V(0, 1, 0), elbow, wrist }, 0.34)
			local grab = sin(t * 2.6 + h.seed) * 0.25
			for f, claw in ipairs(h.claws) do
				local knuckle = wrist + inward * 0.4 + across * ((f - 2.5) * 0.24) + V(0, 0.3, 0)
				bend(claw, { wrist, knuckle, knuckle + inward * (0.35 + grab) + V(0, -0.2 - grab, 0) }, 0.12)
			end
		end
	end

	local clock, spot, jump = 0, nil, 0
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude

	connect(RunService.RenderStepped, function(dt)
		if state.nightScene then return end -- the cutscene is driving the creature
		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		local active = state.auraName == "Nightmxre" and not state.inCutscene and rootPart ~= nil
		folder.Parent = active and worldFx or nil
		mood.Enabled = active
		if not active then clock, spot = 0, nil return end
		clock += dt
		local t, onset = clock, math.min(clock / 3, 1)

		-- the world drains of colour and light, pulsing with the heartbeat
		local beat = math.max(1 - (t % 2) * 5, 0) + math.max(1 - math.abs(t % 2 - 0.34) * 7, 0) * 0.6
		mood.Brightness = -0.14 * onset - beat * 0.035
		mood.Contrast, mood.Saturation = 0.28 * onset, -0.7 * onset
		mood.TintColor = Color3.new(1, 1, 1):Lerp(rgb(205, 180, 185), onset)

		params.FilterDescendantsInstances = { character, worldFx }
		local hit = workspace:Raycast(rootPart.Position, V(0, -14, 0), params)
		local ground = hit and hit.Position.Y or rootPart.Position.Y - 3
		local feet = V(rootPart.Position.X, ground, rootPart.Position.Z)
		mist.Size, mist.CFrame = V(9, 0.2, 9), CFrame.new(feet)

		-- it stays behind you; now and then it is suddenly much closer
		local cycle = t % 13
		local close = cycle > 10 and cycle < 12.2
		local reach = close and math.min((cycle - 10) / 1.6, 1) or 0
		local look = rootPart.CFrame.LookVector
		local forward = V(look.X, 0, look.Z).Unit
		local goal = V(rootPart.Position.X, ground + 3.1, rootPart.Position.Z) - forward * (close and 3.4 or 7.5)
		if not spot or close ~= (jump == 1) or (spot - goal).Magnitude > 30 then spot, jump = goal, close and 1 or 0 end
		spot = spot:Lerp(goal, 1 - math.exp(-dt * (close and 8 or 1.1)))
		local hidden = cycle > 9.55 and cycle <= 10 -- gone for a moment before it returns
		local stutter = math.floor(t * 12) / 12 -- moves in broken, stop-motion steps
		local twitch = math.noise(stutter * 23, 0.5) > 0.35 and V(math.noise(stutter * 51, 1), 0, math.noise(1, stutter * 47)) * 0.45 or Vector3.zero
		local where = hidden and spot - V(0, 60, 0) or spot + twitch
		drawWatcher(CFrame.lookAt(where, where + forward), stutter, reach)

		drawAround(dt, t, feet, #watchers, onset)
	end)

	-- Cutscene ------------------------------------------------------------------
	local soundtrack
	local function render(pause, opening)
		local RATE, LENGTH = 22050, opening and 5.2 or 20
		local floor, min, exp, abs, TAU = math.floor, math.min, math.exp, math.abs, math.pi * 2
		local total = floor(RATE * LENGTH)
		local mix = table.create(total, 0)
		local function voice(start, length, make)
			local first, count = floor(start * RATE), floor(length * RATE)
			for i = 0, count - 1 do
				local index = first + i + 1
				if index > total then break end
				mix[index] += make(i / RATE, i / count) * min(i / 100, (count - i) / 200, 1)
			end
			if pause then pause() end
		end
		local function tone(start, length, volume, from, to, swell)
			local phase = 0
			voice(start, length, function(t, k)
				phase += TAU * (from + (to - from) * k) / RATE
				return sin(phase) * volume * (swell and k * k or 1)
			end)
		end
		local function hiss(start, length, volume, amount, wobble) -- breath and whispers
			local v = 0
			voice(start, length, function(t, k)
				v += (random() * 2 - 1 - v) * amount
				return v * volume * sin(math.pi * k) * (wobble and abs(sin(t * wobble)) or 1)
			end)
		end
		local function thump(at, volume)
			voice(at, 0.4, function(t) return sin(TAU * (42 + 40 * exp(-t * 25)) * t) * exp(-t * 11) * volume end)
		end

		local function finishWave()
			local chunks, chunk = {}, {}
			for i = 1, total do
				local v = mix[i]
				table.insert(chunk, string.pack("<i2", floor(v / (1 + abs(v)) * 30000)))
				if #chunk == 4096 or i == total then
					table.insert(chunks, table.concat(chunk))
					table.clear(chunk)
					if pause then pause() end
				end
			end
			local data = table.concat(chunks)
			return string.pack("<c4I4c4c4I4I2I2I4I4I2I2c4I4", "RIFF", 36 + #data, "WAVE", "fmt ", 16, 1, 1, RATE, RATE * 2, 2, 16, "data", #data) .. data
		end

		if opening then -- behind the pillar: room hum, it breathes, silence, lunge
			tone(0, 4.2, 0.07, 55, 55); tone(0, 4.2, 0.05, 57.4, 58.5)
			thump(0.4, 0.4); thump(1.7, 0.5); thump(2.8, 0.7); thump(3.5, 0.8); thump(3.95, 0.9)
			hiss(1.1, 1.0, 0.7, 0.08)
			for i = 0, 15 do hiss(2.2 + i * 0.12, 0.04, 0.8, 0.85) end -- one click per jerk forward
			tone(2.6, 1.6, 0.09, 620, 690, true)
			-- 4.2 to 4.35 is dead silence
			hiss(4.35, 0.5, 2.6, 0.6); thump(4.35, 2.2); tone(4.35, 0.5, 0.25, 520, 900)
			return finishWave()
		end

		tone(0, 8, 0.12, 34, 34); tone(0, 8, 0.1, 36.3, 37.5)
		local at, gap = 0.4, 1.3
		while at < 7.8 do -- the heartbeat quickens
			thump(at, 0.9); thump(at + 0.22, 0.6)
			at, gap = at + gap, math.max(gap * 0.82, 0.42)
		end
		hiss(2.2, 1.6, 0.5, 0.5, 17); hiss(3.6, 1.4, 0.45, 0.7, 23); hiss(4.6, 1.2, 0.5, 0.4, 19)
		for _, hz in ipairs({ 587, 622, 659, 698 }) do tone(5.4, 2.6, 0.075, hz, hz * 1.09, true) end -- strings tightening
		-- 8.0 to 8.5 is dead silence. Then it is breathing in your ear.
		hiss(8.5, 0.9, 1.6, 0.09); hiss(9.5, 0.8, 1.9, 0.16)
		for i = 0, 11 do hiss(8.7 + i * 0.11, 0.05, 0.9, 0.85) end -- joints clicking
		tone(8.6, 2.6, 0.1, 31, 29)
		local function scream(at, long, volume, pitch)
			for i, hz in ipairs({ 311, 329, 466, 494, 740, 1047 }) do
				local phase = 0
				voice(at, long, function(t, k)
					phase += TAU * hz * pitch * (1 + 0.35 * k + 0.04 * sin(t * 90 + i)) / RATE
					return (((phase / TAU) % 1) * 2 - 1) * volume * min(k * 8, 1)
				end)
			end
			hiss(at, long, volume * 9, 0.6)
		end
		scream(10.25, 0.95, 0.16, 1)
		thump(11.2, 1.6); tone(11.8, 2.2, 0.14, 33, 30)
		hiss(11.8, 2.2, 0.5, 0.6, 27) -- all of them whispering
		thump(12.4, 1.4); thump(13.1, 1.7); thump(13.7, 2)
		-- 14 to 16.4: nothing at all, except one small breath
		hiss(15.5, 0.7, 0.35, 0.12)
		scream(16.4, 1.1, 0.3, 1.3); thump(16.4, 2.5)
		thump(17.5, 1.6); tone(17.5, 2.4, 0.16, 44, 27)
		hiss(18.6, 1.2, 0.4, 0.55, 21)

		return finishWave()
	end
	task.defer(function()
		local ok, problem = pcall(function()
			writefile("GlassUI_nightmxre.wav", render(task.wait))
			soundtrack = getcustomasset("GlassUI_nightmxre.wav")
		end)
		if not ok then warn("[GlassUI] no Nightmxre sound: " .. tostring(problem)) end
	end)

	-- Returns a cleanup function. finish() is called when the scene ends or you move.
	state.playNightmare = function(character, rootPart, humanoid, silent, finish)
		local view = workspace.CurrentCamera
		local oldType, oldFov, oldFrame = view.CameraType, view.FieldOfView, view.CFrame
		params.FilterDescendantsInstances = { character, worldFx }
		local hit = workspace:Raycast(rootPart.Position, V(0, -14, 0), params)
		local look = rootPart.CFrame.LookVector
		local forward = V(look.X, 0, look.Z).Unit
		local origin = V(rootPart.Position.X, hit and hit.Position.Y or rootPart.Position.Y - 3, rootPart.Position.Z)
		local right = forward:Cross(V(0, 1, 0))
		local function P(x, y, z) return origin + right * x + V(0, y, 0) + forward * z end -- +z is in front of you

		state.nightScene = true
		folder.Parent, mood.Enabled = worldFx, true
		view.CameraType = Enum.CameraType.Scriptable
		local sound
		if soundtrack and not silent then
			sound = new("Sound", { SoundId = soundtrack, Volume = math.clamp(SFX.master, 0, 1) }, folder)
			sound:Play()
		end

		-- copies of it, standing motionless in a ring
		local crowd, group = {}, new("Folder", { Name = "Crowd" }, nil)
		for n = 1, 7 do
			local a = n / 7 * math.pi * 2
			local outward = V(math.sin(a), 0, math.cos(a))
			local at = origin + outward * 15 + V(0, 3.1, 0)
			drawWatcher(CFrame.lookAt(at, at - outward), n * 2.7, 0)
			local parts = {}
			for _, part in ipairs(bodyParts) do
				local copy = part:Clone()
				copy.Parent = group
				table.insert(parts, { copy, copy.CFrame })
			end
			crowd[n] = { parts = parts, outward = outward }
		end
		local emitter = mist:FindFirstChildOfClass("ParticleEmitter")

		local function ease(a, b) local x = math.clamp((a) / b, 0, 1); return x * x * (3 - 2 * x) end
		local t = 0
		RunService:BindToRenderStep("GlassUI_Nightmxre", Enum.RenderPriority.Camera.Value + 2, function(dt)
			t += dt
			if t >= 20 or player.Character ~= character or humanoid.Health <= 0 or (t > 0.3 and humanoid.MoveDirection.Magnitude > 0.1) then
				finish()
				return
			end
			local stutter = math.floor(t * 12) / 12
			local eye, aim, fov, roll = P(0, 4.5, 9), P(0, 4, 0), 60, 0
			local where, reach = P(0, -60, -9), 0

			if t < 3 then -- alone, the light dying
				eye, fov = P(0, 4.2, 11 - ease(t, 3) * 5), 55
			elseif t < 5.4 then -- eyes open all around
				local a = -1 + ease(t - 3, 2.4) * 2
				eye, aim, fov = P(math.sin(a) * 9, 2.2, math.cos(a) * 9), P(0, 4, -2), 68
			elseif t < 8 then -- something unfolds out of the ground behind you
				local k = ease(t - 5.4, 2.6)
				eye, aim, fov, roll = P(2.2, 2.6, 8), P(0, 4 + k * 2, -5), 52 - k * 10, k * 7
				where = P(1.2, -5 + k * 8.1, -10)
			elseif t < 8.5 then -- black
				eye = P(1.5, 4.8, 6)
			elseif t < 10.2 then -- it is at your shoulder
				local k = ease(t - 8.5, 1.7)
				where, reach = P(1.3, 0.8, -3.3), 0.4 + k * 0.6
				eye, aim, fov, roll = P(-1.2, 4.9, 5.6 - k * 1.6), P(0.7, 5, -0.5), 46, -6
			elseif t < 11.2 then -- it looks at you, not your avatar
				where, reach = P(1.3, 0.8, -3.3), 1
			elseif t < 14 then -- there was never only one
				local a = (t - 11.8) * 2.2
				eye, aim, fov = P(0, 6.4, 0), P(math.sin(a) * 10, 5, math.cos(a) * 10), 74
			end

			-- every blink, they are closer
			local ringed = t >= 11.8 and t < 14
			group.Parent = ringed and folder or nil
			if ringed then
				local closer = t < 12.4 and 0 or t < 13.1 and 6 or t < 13.7 and 10 or 12
				for _, figure_ in ipairs(crowd) do
					for _, item in ipairs(figure_.parts) do item[1].CFrame = item[2] - figure_.outward * closer end
				end
			end

			-- the false ending: everything looks normal again
			local calm_ = t >= 14 and t < 16.4
			local wasOn = emitter.Enabled
			emitter.Enabled = not calm_
			if calm_ and wasOn then emitter:Clear() end
			if calm_ or (t >= 16.4 and t < 17.5) then eye, aim, fov = oldFrame.Position, oldFrame.Position + oldFrame.LookVector * 10, oldFov end

			local body = CFrame.lookAt(where, where + forward)
			if t >= 16.4 and t < 17.5 then -- it drops from above, upside down, in your face
				local k = math.clamp((t - 16.4) / 0.18, 0, 1)
				local lunge = math.clamp((t - 16.9) / 0.6, 0, 1) ^ 2
				local face = oldFrame.Position + oldFrame.LookVector * (4 - lunge * 2.8) + oldFrame.UpVector * ((1 - k) * 5)
				local turned = CFrame.lookAt(Vector3.zero, -oldFrame.LookVector) * CFrame.Angles(0, 0, math.pi)
				local shake = V(math.noise(t * 40, 3), math.noise(3, t * 43), 0) * 0.12
				body, reach = turned + (face - turned:VectorToWorldSpace(V(0, 4.95, -2.5)) + shake), 1
			end
			drawWatcher(body, stutter, reach)
			local quiet = calm_ or (t >= 16.4 and t < 17.5)
			drawAround(dt, t, origin, (t < 3 or quiet) and 0 or math.floor((t - 3) * 5), quiet and 0 or math.clamp((t - 3.5) / 3, 0, 1))
			mist.Size, mist.CFrame = V(14, 0.2, 14), CFrame.new(calm_ and origin - V(0, 60, 0) or origin)

			if t >= 10.2 and t < 11.2 then
				local k = ((t - 10.2) / 1) ^ 3
				local face = head.Position
				local shake = V(math.noise(t * 40, 1), math.noise(1, t * 43), 0) * (0.05 + k * 0.25)
				eye, aim, fov, roll = face + forward * (4.5 - k * 3.4) + shake, face - V(0, 0.15, 0) + shake, 42, 12 * k
			end
			view.CFrame = CFrame.lookAt(eye, aim) * CFrame.Angles(0, 0, math.rad(roll))
			view.FieldOfView = fov

			local black = (t >= 8 and t < 8.5) or (t >= 11.2 and t < 11.8) or (t >= 12.32 and t < 12.4) or (t >= 13.02 and t < 13.1)
				or (t >= 13.62 and t < 13.7) or t >= 17.5
			mood.Brightness = black and -1 or -0.16 * math.min(t / 2, 1)
			mood.Contrast, mood.Saturation = black and 0 or 0.3, black and -1 or -0.75
			if t < 0.8 then mood.Brightness = -1 + t / 0.8 * 0.95 end
			mood.TintColor = rgb(205, 180, 185)
			if calm_ then mood.Brightness, mood.Contrast, mood.Saturation, mood.TintColor = 0, 0, 0, Color3.new(1, 1, 1) end
		end)

		return function()
			RunService:UnbindFromRenderStep("GlassUI_Nightmxre")
			if sound then sound:Destroy() end
			group:Destroy()
			emitter.Enabled = true
			view.CameraType, view.FieldOfView, view.CFrame = oldType, oldFov, oldFrame
			mood.Enabled, folder.Parent = false, nil
			state.nightScene = false
		end
	end

	state.nightCleanup = function()
		mood:Destroy()
		folder:Destroy()
	end
end)()

-- "The Corner": the opening act of the Nightmxre cutscene ----------------------------
;(function()
	local V, rgb, C, A = Vector3.new, Color3.fromRGB, CFrame.new, CFrame.Angles
	local clamp, noise, rad, exp = math.clamp, math.noise, math.rad, math.exp
	local BIND = "GlassUI_Corner"
	local LIGHT = { "Ambient", "OutdoorAmbient", "Brightness", "ClockTime", "FogStart", "FogEnd", "FogColor", "GlobalShadows",
		"EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ExposureCompensation", "ColorShift_Top", "ColorShift_Bottom" }

	-- { time, sound, volume, pitch }. Everything goes silent at 5.0.
	local SCORE = {
		{ 0, "crn_room", 0.9, 0.55 }, { 0.25, "crn_heart", 0.8, 1 }, { 1.2, "crn_heart", 0.7, 0.95 }, { 2.0, "crn_heart", 0.85, 1 },
		{ 2.5, "crn_drone", 0.8, 1 }, { 2.52, "crn_click", 0.8, 1 }, { 2.62, "crn_heart", 0.9, 1.05 }, { 2.95, "crn_scrape", 0.6, 0.8 },
		{ 3.2, "crn_click", 0.7, 1.3 }, { 3.55, "crn_heart", 0.8, 0.9 }, { 3.65, "crn_click", 0.9, 0.8 }, { 3.9, "crn_heart", 0.9, 1.1 },
		{ 4.05, "crn_scrape", 0.8, 0.65 }, { 4.4, "crn_click", 1, 1.15 }, { 4.75, "crn_click", 0.9, 0.7 },
		{ 5.3, "crn_screech", 1, 1.35 }, { 5.52, "crn_screech", 1, 0.55 }, { 5.55, "crn_static", 0.55, 1 },
	}

	local function lerp(a, b, k) return a + (b - a) * k end
	local function ease(x) x = clamp(x, 0, 1); return x * x * (3 - 2 * x) end

	local function play(character, rootPart, humanoid, isMuted, calm, onDone)
		local camera = workspace.CurrentCamera
		local head = character:FindFirstChild("Head")
		if not head then return nil end

		local done, restored = false, false
		local folder, gui, sounds
		local held, savedLight, connections = {}, {}, {}
		local mine = {} -- effects this scene puts in Lighting
		local saved = { type = camera.CameraType, fov = camera.FieldOfView, cframe = camera.CFrame, focus = camera.Focus,
			anchored = rootPart.Anchored, speed = humanoid.WalkSpeed }

		-- Puts the world back. Safe to call twice.
		local function restore()
			if restored then return end
			restored = true
			RunService:UnbindFromRenderStep(BIND)
			if folder then folder:Destroy() end
			for _, object in ipairs(mine) do object:Destroy() end
			if sounds then sounds:ClearAllChildren() end
			for _, p in ipairs(LIGHT) do
				if savedLight[p] ~= nil then pcall(function() Lighting[p] = savedLight[p] end) end
			end
			for _, object in ipairs(held) do pcall(function() object.Parent = Lighting end) end
			camera.CameraType, camera.FieldOfView = saved.type, saved.fov
			camera.CFrame, camera.Focus = saved.cframe, saved.focus
			if rootPart.Parent then rootPart.Anchored = saved.anchored end
			if humanoid.Parent then humanoid.WalkSpeed = saved.speed end
		end
		local function destroy()
			if done then return end
			done = true
			restore()
			for _, c in ipairs(connections) do c:Disconnect() end
			if gui then gui:Destroy() end
		end

		local ok, problem = pcall(function()
			for _, p in ipairs(LIGHT) do
				pcall(function() savedLight[p] = Lighting[p] end)
			end
			-- Set aside every grade, blur, bloom and atmosphere (yours and the game's).
			for _, child in ipairs(Lighting:GetChildren()) do
				if child:IsA("PostEffect") or child:IsA("Atmosphere") then
					table.insert(held, child)
					child.Parent = nil
				end
			end
			rootPart.Anchored, humanoid.WalkSpeed = true, 0

			-- The set is built far above you so the map can never block the shot.
			local S = C(rootPart.Position + V(0, 600, 0))
			folder = new("Folder", { Name = "GlassUI_CornerSet" }, camera)
			local rng = Random.new(7)

			local function part(props, parent)
				local base = { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
					Material = Enum.Material.Concrete, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }
				for k, v in pairs(props) do base[k] = v end
				return new("Part", base, parent or folder)
			end
			local function block(x, y, z, sx, sy, sz, color, material)
				return part({ CFrame = S * C(x, y, z), Size = V(sx, sy, sz), Color = color, Material = material or Enum.Material.Concrete })
			end

			-- The oblivious smiling copy of you ------------------------------
			local wasArchivable = character.Archivable
			character.Archivable = true
			local double = character:Clone()
			character.Archivable = wasArchivable
			for _, d in ipairs(double:GetDescendants()) do
				if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ForceField") or d:IsA("Tool") then d:Destroy() end
			end
			local body = double:FindFirstChild("HumanoidRootPart")
			local man = double:FindFirstChildOfClass("Humanoid")
			local r15 = man.RigType == Enum.HumanoidRigType.R15
			local rootY = r15 and man.HipHeight + body.Size.Y / 2 or 3
			-- Solve every joint in its rest pose, so you never freeze mid-stride.
			local links = {}
			for _, d in ipairs(double:GetDescendants()) do
				if d:IsA("JointInstance") and d.Part0 and d.Part1 then
					table.insert(links, { d.Part0, d.Part1, d.C0 * d.C1:Inverse() })
				elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
					table.insert(links, { d.Attachment0.Parent, d.Attachment1.Parent, d.Attachment0.CFrame * d.Attachment1.CFrame:Inverse() })
				elseif d:IsA("WeldConstraint") and d.Part0 and d.Part1 then
					table.insert(links, { d.Part0, d.Part1, d.Part0.CFrame:ToObjectSpace(d.Part1.CFrame) })
				end
			end
			man.RequiresNeck, man.BreakJointsOnDeath, man.EvaluateStateMachine = false, false, false
			local solved = { [body] = S * C(-1.1, rootY, 0) * A(0, math.pi, 0) }
			for _ = 1, 16 do
				for _, l in ipairs(links) do
					local a, b, offset = l[1], l[2], l[3]
					if solved[a] and not solved[b] then solved[b] = solved[a] * offset
					elseif solved[b] and not solved[a] then solved[a] = solved[b] * offset:Inverse() end
				end
			end
			-- Remove the joints first: moving one jointed part would drag the others.
			for _, d in ipairs(double:GetDescendants()) do
				if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") then d:Destroy()
				elseif d:IsA("BasePart") then d.Anchored = true end
			end
			for p, where in pairs(solved) do p.CFrame = where end
			local chest = {} -- everything that rises as you breathe
			for _, d in ipairs(double:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
					d.LocalTransparencyModifier = 0
					local n = d.Name
					if n == "Head" or n == "UpperTorso" or n == "Torso" or n:find("Arm") or n:find("Hand") or d.Parent:IsA("Accessory") then
						table.insert(chest, { d, d.CFrame })
					end
				end
			end
			man.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			man.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			local face = double:FindFirstChild("Head")
			local controls = face:FindFirstChildOfClass("FaceControls")
			if controls then
				pcall(function()
					controls.LeftLipCornerPuller, controls.RightLipCornerPuller = 1, 1
					controls.LeftCheekRaiser, controls.RightCheekRaiser = 0.4, 0.4
				end)
			else
				local decal = face:FindFirstChildOfClass("Decal")
				if decal then decal.Texture = "rbxasset://textures/face.png" end -- the built-in smile
			end
			double.Parent = folder
			local H = face.Position.Y - S.Y -- eye line; the whole shot is framed from this

			-- Corner, ledge and abyss ----------------------------------------
			local TAN, GREY, DARK = rgb(156, 134, 104), rgb(112, 114, 112), rgb(48, 46, 44)
			block(-3.4, -0.5, 6, 10, 1, 14, rgb(72, 70, 68), Enum.Material.Slate) -- floor ends right behind you
			block(4.6, -0.5, 3, 6, 1, 20, rgb(78, 72, 64), Enum.Material.Slate) -- ledge under the pillar
			block(0, -40, -6, 40, 1, 30, rgb(3, 3, 4), Enum.Material.Slate) -- the bottom of the drop
			block(2.6, 6, -2.2, 2, 14, 2, TAN)
			block(5.6, 6, -3.1, 4, 14, 0.8, rgb(132, 116, 94))
			block(7.8, 6, 4, 0.8, 16, 22, GREY)
			block(-10, -10, -2, 0.8, 56, 34, DARK, Enum.Material.Slate)
			block(0, 6, -15, 30, 16, 1, rgb(128, 132, 132)) -- pale wall the silhouette reads against
			block(0, -21, -18, 30, 38, 1, rgb(8, 8, 10))
			block(0, 6, 17, 30, 30, 1, DARK)
			block(0, 15, 1, 24, 1, 36, DARK)
			-- layered weathering: stains, patches and drip lines on the visible faces
			for _ = 1, 26 do
				local tone = rng:NextInteger(-28, 12)
				local p = block(rng:NextNumber(1.9, 3.3), rng:NextNumber(0.3, 9), -1.19 + rng:NextNumber(0, 0.006),
					rng:NextNumber(0.08, 0.6), rng:NextNumber(0.05, 0.5), 0.02, rgb(146 + tone, 126 + tone, 98 + tone),
					rng:NextNumber() < 0.5 and Enum.Material.Slate or Enum.Material.Concrete)
				p.Transparency = rng:NextNumber(0.25, 0.6)
			end
			for _ = 1, 9 do
				block(rng:NextNumber(1.75, 3.45), rng:NextNumber(H - 1, H + 5), -1.185, rng:NextNumber(0.015, 0.05),
					rng:NextNumber(0.8, 3), 0.01, rgb(70, 56, 42), Enum.Material.Slate).Transparency = 0.45
			end
			for i = 1, 14 do -- chipped left edge
				part({ CFrame = S * C(1.62, i * 0.62 + rng:NextNumber(-0.2, 0.2), -1.22) * A(rng:NextNumber(), rng:NextNumber(), rng:NextNumber()),
					Size = V(0.09, 0.14, 0.09), Color = rgb(112, 96, 76), Material = Enum.Material.Slate })
			end

			-- Light and dust -------------------------------------------------
			local function lamp(at, aim, color, brightness, angle, shadows)
				local holder = part({ CFrame = CFrame.lookAt((S * C(at)).Position, (S * C(aim)).Position), Size = V(0.2, 0.2, 0.2), Transparency = 1 })
				return new("SpotLight", { Color = color, Brightness = brightness, Range = 30, Angle = angle, Shadows = shadows, Face = Enum.NormalId.Front }, holder)
			end
			local overhead = lamp(V(-0.2, H + 6, 1.4), V(0.4, H - 1, -1.4), rgb(188, 208, 214), 3.2, 80, true)
			local key = lamp(V(-5, H + 0.5, 6), V(0, H, -1), rgb(196, 204, 190), 1.1, 60, true)
			local rim = lamp(V(-4, H + 4, -7), V(1.5, H + 1, -3), rgb(170, 196, 220), 2, 60, false)
			local motes = {}
			for i = 1, 55 do
				local size = rng:NextNumber(0.012, 0.035)
				local p = part({ Size = V(size, size, size), Shape = Enum.PartType.Ball, Color = rgb(206, 210, 200),
					Material = Enum.Material.Neon, Transparency = rng:NextNumber(0.55, 0.85), CastShadow = false })
				motes[i] = { p, V(rng:NextNumber(-2.2, 2.2), rng:NextNumber(H - 3, H + 4), rng:NextNumber(-2.5, 2.5)), rng:NextNumber(0, 100) }
			end
			local mist = part({ CFrame = S * C(-1, H - 1, -10), Size = V(16, 8, 2), Transparency = 1 })
			local haze = new("ParticleEmitter", { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(rgb(150, 156, 156)),
				Rate = 9, Lifetime = NumberRange.new(5, 7), Speed = NumberRange.new(0.1, 0.4), Size = NumberSequence.new(5),
				LightEmission = 0, LightInfluence = 1,
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.9),
					NumberSequenceKeypoint.new(0.7, 0.9), NumberSequenceKeypoint.new(1, 1) }) }, mist)
			haze:Emit(35)

			-- The entity -----------------------------------------------------
			local entity = new("Model", { Name = "Entity" }, folder)
			local function skin(size, ball)
				local p = part({ Size = size, Color = rgb(0, 0, 0), Material = Enum.Material.SmoothPlastic, Reflectance = 0.2 }, entity)
				if ball then new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p) end
				return p
			end
			local bones = {}
			local function bone(id, a, b, thick) -- points are in set space
				local e = bones[id]
				if not e then
					e = { skin(V(1, thick, thick)), skin(V(thick, thick, thick) * 1.45, true) }
					e[1].Shape = Enum.PartType.Cylinder
					bones[id] = e
				end
				local p, q = (S * C(a)).Position, (S * C(b)).Position
				local length = (q - p).Magnitude
				e[1].Size = V(math.max(length, 0.05), thick, thick)
				if length > 0.01 then e[1].CFrame = CFrame.lookAt((p + q) / 2, q) * A(0, math.pi / 2, 0) end
				e[2].CFrame = C(q)
			end

			local skull = skin(V(0.92, 1.5, 0.95), true)
			local jawBone = skin(V(0.66, 0.6, 0.6), true)
			local eyes, teeth = {}, {}
			for i, side in ipairs({ -1, 1 }) do
				local p = part({ Shape = Enum.PartType.Ball, Size = V(0.075, 0.075, 0.075), Color = rgb(255, 255, 255), Material = Enum.Material.Neon }, entity)
				eyes[i] = { p, side, new("PointLight", { Range = 1.6, Brightness = 0.6, Color = rgb(235, 240, 255) }, p) }
			end
			for i = 0, 16 do
				local x = (i / 16 - 0.5) * 0.66
				for _, upper in ipairs({ true, false }) do
					local length = rng:NextNumber(0.07, 0.19)
					local p = part({ Size = V(0.022, length, 0.018), Color = rgb(198, 196, 184), Material = Enum.Material.Neon, CastShadow = false }, entity)
					table.insert(teeth, { p, x + (upper and 0 or 0.019), upper, length, rng:NextNumber(-0.22, 0.22) })
				end
			end

			local function hand(id, wrist, along, across, curl)
				local down = V(0, -1, 0)
				for f = 1, 5 do
					local k = f - 3
					local thumb = f == 5
					local dir = (along + across * (thumb and -0.9 or k * 0.26)).Unit
					local a = wrist + across * (thumb and -0.12 or k * 0.07)
					local b = a + (dir - down * 0.45).Unit * (thumb and 0.3 or 0.52)
					local c = b + (dir + down * curl * 0.45).Unit * (thumb and 0.3 or 0.55)
					local d = c + (dir + down * curl * 1.6).Unit * (thumb and 0.25 or 0.5)
					bone(id .. f .. "a", a, b, 0.075)
					bone(id .. f .. "b", b, c, 0.052)
					bone(id .. f .. "c", c, d, 0.028)
				end
			end

			local function pose(p, camPos)
				local at = p.head
				local world = (S * C(at)).Position
				local look = CFrame.lookAt(world, camPos) * A(0, 0, p.tilt)
				skull.CFrame = look
				jawBone.CFrame = look * C(0, -0.45 - p.jaw * 0.42, -0.06)
				for _, e in ipairs(eyes) do
					e[1].CFrame = look * C(e[2] * 0.19, 0.16, -0.455)
					e[1].Size = V(1, 1, 1) * 0.075 * p.glare
					e[3].Brightness = 0.6 * p.glare * p.glare
				end
				for _, t in ipairs(teeth) do
					local x, upper, length = t[2], t[3], t[4]
					local curve = (x / 0.36) ^ 2
					local y = -0.27 + curve * 0.17 + (upper and -length / 2 + 0.03 or length / 2 - 0.13 - p.jaw * 0.5 * (1 - curve))
					local z = -0.475 * math.sqrt(math.max(1 - (x / 0.46) ^ 2 - (y / 0.75) ^ 2, 0.08)) - 0.02
					t[1].CFrame = look * C(x, y, z) * A(0, 0, t[5])
				end

				local ribs = p.chest
				local hip = ribs + V(0.55, -2.1, -0.25)
				local neck = at + V(0.12, -0.6, -0.2)
				bone("neck", ribs + V(0, 0.45, 0), neck, 0.17)
				bone("spine", hip, ribs + V(0, 0.45, 0), 0.19)
				for i = 1, 5 do
					local mid = hip:Lerp(ribs + V(0, 0.45, 0), 0.35 + i * 0.11)
					bone("ribL" .. i, mid, mid + V(-0.34, -0.12, 0.2), 0.055)
					bone("ribR" .. i, mid, mid + V(0.34, -0.12, 0.2), 0.055)
				end
				for _, side in ipairs({ -1, 1 }) do
					local foot = V(3.3 + side * 0.35, 0.1, -3.9)
					local knee = hip:Lerp(foot, 0.5) + V(side * 0.3, 0.3, 0.8)
					bone("thigh" .. side, hip, knee, 0.2)
					bone("shin" .. side, knee, foot, 0.13)
				end
				for i, arm in ipairs({ { -1, p.hand, p.along, p.across }, { 1, p.hand2, p.along2, V(1, 0, 0) } }) do
					local shoulder = ribs + V(arm[1] * 0.42, 0.35, 0)
					local wrist = arm[2]
					local elbow = shoulder:Lerp(wrist, 0.48) + V(arm[1] * 0.35, 0.75, -0.4) * (1 - p.lunge * 0.6)
					bone("shoulder" .. i, ribs + V(0, 0.45, 0), shoulder, 0.16)
					bone("upper" .. i, shoulder, elbow, 0.15)
					bone("fore" .. i, elbow, wrist, 0.11)
					hand("h" .. i, wrist, arm[3].Unit, arm[4], p.curl)
				end
			end

			-- Screen: vignette, scanlines, grain and the blackout ------------
			gui = new("ScreenGui", { Name = "GlassUI_CornerFilm", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 55 }, playerGui)
			sounds = new("Folder", { Name = "Sounds" }, gui)
			local function frame(props, parent)
				props.BorderSizePixel = 0
				return new("Frame", props, parent or gui)
			end
			local edges = {}
			for i, info in ipairs({
				{ UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.4), 90 }, { UDim2.fromScale(0, 0.6), UDim2.fromScale(1, 0.4), 270 },
				{ UDim2.fromScale(0, 0), UDim2.fromScale(0.34, 1), 0 }, { UDim2.fromScale(0.66, 0), UDim2.fromScale(0.34, 1), 180 } }) do
				edges[i] = frame({ Position = info[1], Size = info[2], BackgroundColor3 = rgb(0, 0, 0), ZIndex = 2 })
				new("UIGradient", { Rotation = info[3], Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.45, 0.65), NumberSequenceKeypoint.new(1, 1) }) }, edges[i])
			end
			for y = 0, math.min(camera.ViewportSize.Y, 2200), 4 do
				frame({ Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 0.86, ZIndex = 3 })
			end
			local black = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 1, ZIndex = 10 })
			local grain = {}
			for layer = 1, 4 do
				for _ = 1, 24 do
					table.insert(grain, frame({ Size = UDim2.new(rng:NextNumber(0.02, 0.22), 0, 0, rng:NextInteger(1, 2)),
						BackgroundColor3 = layer % 2 == 0 and rgb(0, 0, 0) or rgb(220, 224, 220), BackgroundTransparency = 0.9, ZIndex = 11 }))
				end
			end

			-- Lighting -------------------------------------------------------
			local grade = new("ColorCorrectionEffect", { Name = "GlassUI_CornerGrade" }, Lighting)
			local bloom = new("BloomEffect", { Name = "GlassUI_CornerBloom", Intensity = 0.55, Size = 14, Threshold = 1.4 }, Lighting)
			local dof = new("DepthOfFieldEffect", { Name = "GlassUI_CornerDof", FarIntensity = 0.25, NearIntensity = 0, InFocusRadius = 3.5 }, Lighting)
			local air = new("Atmosphere", { Name = "GlassUI_CornerAir", Density = 0.42, Offset = 0.1, Haze = 2.2, Glare = 0,
				Color = rgb(168, 174, 176), Decay = rgb(84, 90, 96) }, Lighting)
			mine = { grade, bloom, dof, air }

			camera.CameraType = Enum.CameraType.Scriptable

			-- Choreography ---------------------------------------------------
			local peek = { head = V(1.05, H + 1.5, -3.5), tilt = rad(34), chest = V(2.5, H + 0.1, -4),
				hand = V(1.42, H + 0.15, -1.2), along = V(1, -0.05, 0.12), across = V(0, 1, 0), curl = 0.5 }
			local hidden = { head = V(3.0, H + 1.2, -3.9), tilt = 0, chest = V(3.2, H, -4.2),
				hand = V(2.7, H + 0.1, -3.5), along = V(1, 0, 0.1), across = V(0, 1, 0), curl = 0.2 }
			-- Act II keyframes. Each one snaps in over 0.08s, then holds dead still.
			local function key2(t, head_, tilt, chest_, wrist, along, across, curl)
				return { t = t, head = head_, tilt = rad(tilt), chest = chest_, hand = wrist, along = along, across = across, curl = curl }
			end
			local snaps = {
				key2(2.5, V(0.95, H + 1.62, -3.3), 24, V(2.3, H + 0.15, -3.8), V(1.35, H + 0.35, -1.15), V(0.7, 0.1, 0.4), V(0.2, 1, 0), 0.3),
				key2(2.9, V(0.8, H + 1.42, -3.0), 43, V(1.9, H + 0.1, -3.6), V(1.15, H + 0.6, -1.3), V(-0.6, 0.1, 0.8), V(1, 0.2, 0), 0.2),
				key2(3.25, V(0.7, H + 1.6, -2.7), 30, V(1.6, H + 0.2, -3.3), V(0.75, H + 0.45, -1.05), V(-0.3, -0.1, 1), V(1, 0, 0), 0.25),
				key2(3.7, V(0.5, H + 1.35, -2.3), 48, V(1.35, H + 0.05, -2.9), V(0.35, H + 0.05, -0.85), V(-0.2, -0.2, 1), V(1, 0, 0), 0.4),
				key2(4.1, V(0.38, H + 1.45, -1.95), 37, V(1.2, H + 0.1, -2.6), V(0.1, H - 0.18, -0.65), V(-0.15, -0.22, 1), V(1, 0, 0), 0.65),
				key2(4.55, V(0.12, H + 1.2, -1.5), 52, V(0.95, H, -2.3), V(0, H - 0.27, -0.55), V(-0.12, -0.25, 1), V(1, 0, 0), 0.95),
			}
			local function blend(a, b, k)
				return { head = a.head:Lerp(b.head, k), tilt = lerp(a.tilt, b.tilt, k), chest = a.chest:Lerp(b.chest, k),
					hand = a.hand:Lerp(b.hand, k), along = a.along:Lerp(b.along, k), across = a.across:Lerp(b.across, k), curl = lerp(a.curl, b.curl, k) }
			end
			local function entityAt(t)
				local p
				if t < 2.5 then
					local k = ease((t - 0.45) / 1.8)
					p = blend(hidden, peek, k)
					p.tilt = peek.tilt * ease((t - 1.3) / 1.1)
					-- the hand swings around the back of the pillar instead of through it
					p.hand += V(-1.1, 0, 0) * math.sin(math.pi * ease((t - 0.7) / 1.5))
				else
					p = peek
					for i, k in ipairs(snaps) do
						if t < k.t then break end
						p = blend(i > 1 and snaps[i - 1] or peek, k, clamp((t - k.t) / 0.08, 0, 1))
					end
				end
				p.hand2, p.along2 = V(3.6, H - 0.8, -3.6), V(0, -1, 0.2)
				p.jaw, p.glare, p.lunge = 0, 1 + 0.5 * ease((t - 5.05) / 0.25), 0
				return p
			end

			local t, cue, shake, exposureKick, lastFlash = 0, 1, 0, 0, 0
			local silenced, lit = false, {}
			local function step(dt)
				dt = math.min(dt, 1 / 20)
				t += dt
				if not restored and (player.Character ~= character or humanoid.Health <= 0) then
					local report = onDone
					onDone = nil
					destroy()
					if report then report(false) end
					return
				end

				if t >= 5 and not silenced then
					silenced = true
					sounds:ClearAllChildren()
				end
				while SCORE[cue] and t >= SCORE[cue][1] do
					local s = SCORE[cue]
					cue += 1
					if not isMuted() and t - s[1] < 0.25 then SFX.play(s[2], s[3], s[4], sounds) end
				end

				if t >= 6.2 then
					restore() -- the world comes back while the screen is still black
					local k = (t - 6.2) / 0.8
					black.BackgroundTransparency = ease(k)
					for _, g in ipairs(grain) do g.BackgroundTransparency = 1 end
					for _, f in ipairs(gui:GetChildren()) do
						if f:IsA("Frame") and f ~= black then f.Visible = false end
					end
					if onDone then -- the main act starts now, behind the fading black
						local report = onDone
						onDone = nil
						task.spawn(report, true)
					end
					if k >= 1 then destroy() end
					-- restore() unbound this step, so finish the fade on its own signal
					return
				end

				-- camcorder: uneven handheld drift, frozen solid during the silence
				if t < 5 or t > 5.3 then shake += dt end
				local narrow = ease((t - 2.5) / 2.5)
				local aspect = camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1)
				local pull = math.clamp(1.45 / aspect, 1, 1.9)
				local drift = V(noise(shake * 0.7, 1) + noise(shake * 3.1, 2) * 0.3, noise(shake * 0.9, 3) + noise(shake * 3.7, 4) * 0.3, 0)
				local eye = (S * C(V(0.25, H - 0.95, lerp(7.3, 6.8, narrow) * pull) + drift * 0.16)).Position
				local aim = (S * C(V(-0.15, H + 0.4, -1.2):Lerp(V(0, H + 0.45, -1.8), narrow) + drift * 0.09)).Position
				local fov, roll = lerp(50, 36, narrow), rad(9) + noise(shake * 0.8, 9) * rad(1.8)

				local p = entityAt(t)
				local lunge = clamp((t - 5.3) / 0.07, 0, 1)
				local view = CFrame.lookAt(eye, aim) * A(0, 0, roll)
				if lunge > 0 then
					local function inFront(x, y, z) return S:PointToObjectSpace((view * C(x, y, z)).Position) end
					p.lunge, p.jaw, p.glare = lunge, lunge, 1.5
					p.head = p.head:Lerp(inFront(0, 0.05, -1.55), lunge)
					p.chest = p.chest:Lerp(inFront(0.1, -1.1, -3), lunge)
					p.hand = p.hand:Lerp(inFront(-0.95, -0.35, -2), lunge)
					p.hand2 = p.hand2:Lerp(inFront(0.95, -0.35, -2), lunge)
					p.along = p.along:Lerp(V(0.15, 0.6, 1), lunge)
					p.along2 = p.along2:Lerp(V(-0.15, 0.6, 1), lunge)
					p.across, p.curl = V(1, 0, 0), 0.8
					fov = lerp(36, 75, lunge)
				end
				pose(p, eye)
				if lunge > 0 then
					local force = calm and 0.2 or 1
					view = view * C((math.random() - 0.5) * 0.22 * force, (math.random() - 0.5) * 0.22 * force, 0)
						* A(0, 0, (math.random() - 0.5) * 0.14 * force)
				end
				camera.CFrame, camera.FieldOfView, camera.Focus = view, fov, C(aim)

				-- you: breathing, nothing else
				local rise = V(0, (math.sin(t * 1.9) * 0.5 + 0.5) * 0.028, 0)
				for _, c in ipairs(chest) do c[1].CFrame = c[2] + rise end
				for _, m in ipairs(motes) do
					local seed = m[3]
					m[1].CFrame = S * C(m[2] + V(noise(t * 0.15, seed), noise(t * 0.12, seed + 5) - t * 0.03, noise(t * 0.15, seed + 9)))
				end

				-- flicker and two 0.04s blackouts, with the camera's exposure lagging behind
				local out = not calm and ((t >= 3.18 and t < 3.22) or (t >= 4.32 and t < 4.36))
				for _, mark in ipairs({ 2.25, 3.22, 4.36, 5.08 }) do
					if t >= mark and not lit[mark] then
						lit[mark], exposureKick = true, calm and 0.25 or 0.9
					end
				end
				exposureKick *= exp(-dt * 4)
				local flicker = calm and 1 or 0.9 + noise(t * 17, 0.5) * 0.35 - (noise(t * 6, 2.5) > 0.3 and 0.35 or 0)
				overhead.Brightness = out and 0 or 3.2 * flicker
				key.Brightness, rim.Brightness = out and 0 or 1.1, out and 0 or 2

				Lighting.GlobalShadows = true
				Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0.35, 0.85
				Lighting.ClockTime, Lighting.Brightness = 0, 0.4
				Lighting.Ambient, Lighting.OutdoorAmbient = rgb(46, 50, 56), rgb(46, 50, 56)
				Lighting.ColorShift_Top, Lighting.ColorShift_Bottom = rgb(0, 0, 0), rgb(0, 0, 0)
				-- Roblox ignores fog while an Atmosphere exists; kept as a fallback.
				Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = 6, 42, rgb(132, 138, 140)
				Lighting.ExposureCompensation = out and -3 or 0.05 + exposureKick - math.max(0.25 - exposureKick, 0) * ease((t - 2.4) / 1)

				local blast = lunge > 0 and exp(-(t - 5.3) * 9) * (calm and 0.25 or 1) or 0
				grade.Saturation = lerp(-0.55, -1, lunge)
				grade.Contrast = 0.26 + blast * 0.6
				grade.Brightness = -0.03 + blast * 0.55
				grade.TintColor = rgb(222, 232, 240):Lerp(rgb(255, 255, 255), lunge)
				bloom.Intensity = 0.55 + blast * 2

				-- autofocus: sharp on you, hunts, then locks onto the eyes
				local mine = (face.Position - eye).Magnitude
				local theirs = (skull.Position - eye).Magnitude
				local focus, near = mine, 0
				if t >= 1.45 and t < 1.65 then
					local k = math.sin((t - 1.45) / 0.2 * math.pi)
					focus, near = mine - 4 * k, 0.6 * k
				end
				if t >= 2.15 then focus = lerp(mine, theirs, clamp((t - 2.15) / 0.06, 0, 1)) end
				dof.FocusDistance, dof.NearIntensity = math.max(focus, 0.5), near
				dof.FarIntensity = (t >= 1.45 and t < 1.65) and 0.75 or 0.25
				dof.InFocusRadius = lunge > 0 and 1.2 or lerp(3.5, 2.2, narrow)

				-- film damage
				local squeeze = ease((t - 2.5) / 2.5)
				for i, edge in ipairs(edges) do
					local reach = (i <= 2 and 0.4 or 0.34) + squeeze * 0.1
					edge.Size = i <= 2 and UDim2.fromScale(1, reach) or UDim2.fromScale(reach, 1)
					edge.Position = i == 2 and UDim2.fromScale(0, 1 - reach) or i == 4 and UDim2.fromScale(1 - reach, 0) or UDim2.fromScale(0, 0)
				end
				black.BackgroundTransparency = t >= 5.5 and 0 or 1
				if t - lastFlash > 0.04 then
					lastFlash = t
					local stutter = t > 2.5 and t < 5 and noise(t * 9, 4) > 0.25
					local heavy = t >= 5.5 and clamp((t - 5.55) / 0.3, 0, 1) * (1 - ease((t - 5.95) / 0.25)) or 0
					for _, g in ipairs(grain) do
						g.Position = UDim2.fromScale(math.random() * 1.1 - 0.1, math.random())
						local alpha = 0.9 + math.random() * 0.09
						if stutter then alpha -= 0.18 end
						if t >= 5.5 then alpha = 1 - heavy * math.random() * 0.45 end
						g.BackgroundTransparency = t >= 5 and t < 5.3 and 0.96 or alpha
					end
				end
			end

			local function run(dt)
				if done then return end
				local worked, why = pcall(step, dt)
				if not worked then
					warn("[GlassUI] corner cutscene stopped: " .. tostring(why))
					local report = onDone
					onDone = nil
					destroy()
					if report then report(false) end
				end
			end
			RunService:BindToRenderStep(BIND, Enum.RenderPriority.Last.Value, run)
			-- Keeps the closing fade running after restore() has unbound the camera step.
			table.insert(connections, RunService.RenderStepped:Connect(function(dt)
				if restored then run(dt) end
			end))
			pose(entityAt(0), (S * C(0.25, H - 0.95, 7.3)).Position)
		end)

		if not ok then
			warn("[GlassUI] corner cutscene setup failed: " .. tostring(problem))
			destroy()
			return nil
		end
		return destroy
	end

	-- returns a cancel function, or nil if it could not start
	state.playPrologue = function(onDone, quiet, calm)
		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (rootPart and humanoid and humanoid.Health > 0) then return nil end
		return play(character, rootPart, humanoid, function() return quiet or SFX.muted end, calm, onDone)
	end
end)()

-- Sound for everything that keeps moving --------------------------------------
do
	local wasState, stride = nil, 0
	connect(RunService.Heartbeat, function(dt)
		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local velocity = rootPart and rootPart.AssemblyLinearVelocity or Vector3.zero
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		local quiet = state.inCutscene
		local function worn(key, name, on, volume, pitch)
			SFX.loop(key, name, (on and not quiet) and volume or 0, pitch, dt)
		end
		worn("crown", "loop_crown", FX.on("crown"), 0.12 + state.crownSpin * 0.05, 1 + state.crownSpin * 0.12)
		worn("halo", "loop_halo", FX.on("Halo"), 0.15)
		worn("wings", "loop_wings", FX.on("wings"), 0.15 + math.min(speed / 60, 0.35), 1 + math.min(speed / 80, 0.5))
		worn("orbs", "loop_orbs", FX.on("orbs"), 0.18)
		worn("runes", "loop_runes", state.rings, 0.2)
		worn("buddy", "loop_buddy", FX.on("buddy"), 0.12)
		worn("cape", "loop_cape", FX.on("cape"), 0.04 + math.min(speed / 40, 0.4), 0.9 + math.min(speed / 50, 0.6))
		worn("rim", "loop_rim", FX.on("rim"), 0.1)
		worn("trail", "loop_trail", FX.on("trail") and speed > 2, 0.25, 0.8 + math.min(speed / 60, 0.8))
		worn("body", "loop_body", state.recolor, 0.1)
		worn("hands", "loop_hands_" .. (state.energyName or "Flame"), FX.on("hands"), 0.22)
		worn("aura", "loop_aura_" .. (state.auraName or "Off"), (FX.on("aura") or state.auraName == "Nightmxre") and state.auraName ~= "Off", state.auraName == "Nightmxre" and 0.6 or 0.28)
		worn("weather", "loop_" .. (state.weather or "Off"), state.weather and state.weather ~= "Off", 0.3)
		worn("cycle", "loop_cycle", state.cycle and state.cycleSpeed > 0, 0.12, 1 + state.cycleSpeed * 0.15)
		worn("water", "loop_water", state.water, 0.15)
		worn("menu", "loop_menu", windowShown, 0.1)

		if not (rootPart and humanoid) or quiet then return end
		local now = humanoid:GetState()
		if now ~= wasState then
			if now == Enum.HumanoidStateType.Jumping then SFX.play("jump", 0.4)
			elseif now == Enum.HumanoidStateType.Landed then SFX.play("land", 0.5) end
			wasState = now
		end
		if state.bob and not state.ripples and speed > 2 and humanoid.FloorMaterial ~= Enum.Material.Air then
			stride += speed * dt
			if stride > 5 then stride = 0; SFX.play("bob", 0.35, 0.9 + math.random() * 0.2) end
		end
	end)
	SFX.start(gui)
end

toggle(pages[6], "Mute all sounds", function(v) SFX.muted = v end)
slider(pages[6], "Effects volume", 0, 1, SFX.master, function(v) SFX.master = v end)

-- Unload -------------------------------------------------------------------
local cleanup = new("BindableFunction", { Name = "Cleanup" }, gui)
local function unload()
	if state.stopCutscene then state.stopCutscene() end
	if state.nightCleanup then state.nightCleanup() end
	for _, c in ipairs(connections) do c:Disconnect() end
	hud:Destroy()
	restoreAll()
	gui:Destroy()
end
cleanup.OnInvoke = unload

-- Unload button, at the bottom of the Polish tab. A second click confirms.
do
	local armed, caption = false, nil
	local _
	_, _, caption = action(polishPage, "Unload", function()
		if armed then task.defer(unload); return end
		armed = true
		caption.Text = "Click again to unload"
		task.delay(3, function()
			armed = false
			caption.Text = "Unload"
		end)
	end)
end

-- Search across every tab ----------------------------------------------------
do
	local box = new("TextBox", {
		Position = UDim2.new(0, 150, 0.5, -16), Size = UDim2.fromOffset(170, 32),
		BackgroundColor3 = Theme.Black, BackgroundTransparency = 0.6, Text = "", PlaceholderText = "Search...",
		TextColor3 = Theme.Text, PlaceholderColor3 = Theme.SubText, TextSize = 14, FontFace = font(Enum.FontWeight.Regular),
		TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ClipsDescendants = true,
	}, titleBar)
	corner(box, 10)
	glassStroke(box, 0.5)
	new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 26) }, box)
	local clear = new("TextButton", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 4, 0.5, 0), Size = UDim2.fromOffset(20, 20),
		BackgroundTransparency = 1, Text = "✕", TextSize = 12, TextColor3 = Theme.SubText, Visible = false,
	}, box)

	local results = new("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, -44), Visible = false,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Accent, ScrollBarImageTransparency = 0.4,
	}, body)
	pad(results, 8, 6)
	list(results, 8)
	local nothing = label(results, "No results", 14, Theme.SubText, nil, { Size = UDim2.new(1, 0, 0, 24), Visible = false })

	local moved, headers = {}, {}
	local function putBack()
		for _, m in ipairs(moved) do
			m.row.LayoutOrder = m.order
			m.row.Parent = m.page
			m.row.Visible = not m.row:GetAttribute("Collapsed")
		end
		for _, h in ipairs(headers) do h:Destroy() end
		table.clear(moved)
		table.clear(headers)
	end

	-- A row is matched by its control name, or by the name of its tab.
	local function rowName(row)
		if row:IsA("TextBox") then return row.PlaceholderText end
		if not row:IsA("Frame") then return nil end -- section headings are skipped
		local first = row:FindFirstChildWhichIsA("TextLabel", true)
		return first and first.Text
	end

	connect(box:GetPropertyChangedSignal("Text"), function()
		putBack()
		local query = box.Text:lower():match("^%s*(.-)%s*$")
		local searching = query ~= ""
		clear.Visible = box.Text ~= ""
		results.Visible = searching
		tabBar.Visible, pageArea.Visible = not searching, not searching
		results.CanvasPosition = Vector2.zero
		if not searching then return end

		for index, page in ipairs(pages) do
			local tabName, found = TAB_NAMES[index], false
			for _, row in ipairs(page:GetChildren()) do
				local name = row:IsA("GuiObject") and rowName(row)
				if name and (name .. " " .. tabName):lower():find(query, 1, true) then
					table.insert(moved, { row = row, page = page, order = row.LayoutOrder })
					row.LayoutOrder += index * 1000
					row.Visible = true
					row.Parent = results
					found = true
				end
			end
			if found then
				table.insert(headers, label(results, tabName:upper(), 12, Theme.SubText, Enum.FontWeight.Bold, { Size = UDim2.new(1, 0, 0, 18), LayoutOrder = index * 1000 }))
			end
		end
		nothing.Visible = #moved == 0
	end)
	connect(clear.Activated, function() box.Text = "" end)
	connect(box:GetPropertyChangedSignal("Text"), function() SFX.play("type", 0.3, 0.9 + math.random() * 0.2) end)
end

task.defer(refit)