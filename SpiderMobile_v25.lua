--[[
	SPIDER MOBILE v25  (LocalScript)
	Đặt vào: StarterPlayer > StarterPlayerScripts

	Điện thoại                          | PC
	TƠ (giữ) + đẩy cần điều khiển       | giữ E
	Giữ TƠ: hiện vòng ngắm chỗ sắp bắn (nhả sớm trước khi bắn = huỷ)
	PHÓNG: bắn tới chấm giữa màn        | Q
	Đang giữ TƠ mà nhìn lên = kéo người lên cao. Chấm giữa màn màu xanh = bám được.
	LEO: bật rồi đi vào tường           | F     (nút Nhảy = bật khỏi tường)
	ĐỒ: đổi đồ (chỉ mình bạn thấy)      | G
	CAM 3: bật/tắt góc nhìn thứ ba      | V
	TỰ ĐU: bấm rồi chạm vào đích          | T rồi nhấp chuột
	BẢNG KIỂU ĐU: nút KIỂU | K
	CHẠM: bắn tơ fire part (mình đứng yên)   | R
	(vật gây sát thương: gắn tag "Nguy" hoặc thuộc tính Damage)

	Đồ: script tự thử tải theo ID. Nếu có sẵn ReplicatedStorage.SpiderOutfits thì ưu tiên dùng.
	Để Workspace.AuthorityMode mặc định (không bật Server Authority).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local baseFov = camera.FieldOfView

------------------------------------------------------------------ CẤU HÌNH
local CFG = {
	SWING_WEB = 180,     -- tầm tơ ĐU: xa hơn mức này tâm không xanh, không bám
	ZIP_WEB = 450,       -- tầm nút PHÓNG
	FIRE_WEB = 14900,    -- tầm nút CHẠM (giữ như cũ)
	SWING_GRAVITY = 0.8, -- trọng lực lúc đu (1 = nặng như rơi thật)
	AIR_DRAG = 0.0008,   -- sức cản gió
	PUMP = 30,           -- lực nhún lấy đà ở đáy vòng đu
	REEL = 6,            -- tốc độ thu dây
	MESH_MIN = 25,       -- cỡ tối thiểu để coi là "to lớn" (stud)
	SEARCH_RADIUS = 130, -- bán kính tìm tường/nhà gần để bám
	MIN_HEIGHT = 10,     -- điểm bám phải cao hơn nhân vật ít nhất chừng này
	SWING_ACCEL = 75,
	MAX_SPEED = 150,
	LAUNCH_BOOST = 30,
	RELEASE_BOOST = 30,
	AIR_CONTROL = 55,
	ZIP_SPEED = 190,
	CLIMB_PULL = 95,     -- tốc độ kéo lên khi vừa đu vừa nhìn lên
	WEB_STAY = 2.5,      -- số giây sợi tơ còn dính trên tường sau khi buông
	CLIMB_SPEED = 28,
	AIM_PREVIEW = true,  -- giữ TƠ thì hiện vòng ngắm chỗ sắp bắn
	AIM_GUIDE = true,    -- vạch mờ từ tay sắp bắn tới chỗ đó
	AIM_DELAY = 0.22,    -- giây ngắm trước phát đầu tiên (0 = bắn ngay như cũ)
	SKY_WEB = false,     -- false: chỉ bám vào part thật, không bắn lên trời
	BUTTON_SCALE = 1,    -- chỉnh to/nhỏ toàn bộ nút
	BUTTON_LIFT = 10,    -- tăng số này để đẩy cụm nút lên cao hơn nút Nhảy
	CAM_DISTANCE = 14,   -- khoảng cách camera góc nhìn thứ ba
	NO_FALL_DAMAGE = true, -- hãm lại trước khi chạm đất
	FALL_CATCH_SPEED = 65, -- rơi nhanh hơn mức này thì script bắt đầu đỡ
	AUTO_SPEED = 80,       -- tốc độ tự đu
	HAZARD_MARGIN = 5,     -- giữ khoảng cách với vật gây sát thương
	HAZARD_WORDS = { "kill", "lava", "damage", "spike", "hazard", "acid", "laser", "trap" },
	SAFE_LAND_SPEED = 25,  -- tốc độ lúc chạm đất (càng nhỏ càng êm)
	FIRE_TIME = 0.01,      -- thời gian chạm part, không ăn thì tăng lên 0.1
	TOUCH_PUSH = true,     -- true: trúng đồ chưa neo (không có Touched) thì đẩy nó
	WEB_SPEED = 900,       -- tốc độ đầu tơ bay (stud/giây), tăng lên thì tơ bay càng nhanh
}

-- ID trên catalog Roblox
local OUTFITS = {
	{ name = "NHEN MOI", shirt = 1814630896, pants = 8764639880, mask = 76191699589221,
		extras = {
			{ label = "máy bắn tơ phải", id = 71972403805477, limb = "Right" },
			{ label = "máy bắn tơ trái", id = 93840924091420, limb = "Left" },
			{ label = "càng sau lưng", id = 121915802582054, limb = "Back" },
		} },
	{ name = "SYMBIOTE", shirt = 10941934760, pants = 10941949744, mask = 83298379869386 },
}

local RED = Color3.fromRGB(190, 25, 35)
local BLUE = Color3.fromRGB(30, 80, 200)
local DARK = Color3.fromRGB(25, 27, 38)

------------------------------------------------------------------ TRẠNG THÁI
local character, humanoid, hrp, align, mover
local isR6 = false
local state = "Ground" -- Ground | Swing | Air | Zip | Climb
local holding, climbOn = false, false
local anchor, ropeLen, attachTime, attachDir, taut
local anchorPart, anchorOffset -- part đang bám (tơ đi theo part)
local fovKick, nextAimCheck = 0, 0
local nextShot, climbBlockedUntil, nextWarn = 0, 0, 0
local zipTarget, zipNormal, zipStart, zipLastDist, zipMinTime
local wallNormal = Vector3.zAxis
local facing = Vector3.new(0, 0, -1)
local webSide, climbPhase = 1, 0
local flipStart, flipKind = -10, 1
local joints, pose, webs, trails = {}, {}, {}, {}
local rootPose = Vector3.zero -- (ngả trước, nghiêng, vặn)

-- g: trọng lực, accel: lực điều khiển, launch: lực phóng lúc bắn, reel: tốc độ thu dây,
-- max: tốc độ tối đa, up: lực bật khi buông, turn: độ bẻ lái
-- zig: lắc trái phải, spiral: xoắn ốc, yoyo: dây co giãn, flip: 1 lộn vòng / 2 xoay người
-- pitch: nghiêng thân (độ), spin: xoay thân (vòng/giây), arms/legs: {trước, ngang, gập}
local STYLES = {
	{ name = "Cổ điển" },
	{ name = "Tốc độ", g = 1, accel = 120, launch = 60, max = 210, turn = 4, arms = { -40, 15, 10 }, legs = { -35, 4, 15 }, pitch = -30 },
	{ name = "Bay bổng", g = 0.35, reel = 3, max = 120, up = 45, arms = { 20, 85, 20 }, legs = { -10, 18, 20 } },
	{ name = "Con lắc nặng", g = 1.35, accel = 45, launch = 15, reel = 0, max = 190, turn = 1, legs = { 60, 5, 20 } },
	{ name = "Dây co giãn", yoyo = 110, reel = 2, legs = { 80, 15, 110 } },
	{ name = "Ná cao su", launch = 140, reel = 30, max = 220, up = 45, arms = { -60, 25, 5 }, legs = { -40, 10, 30 } },
	{ name = "Zigzag", zig = 130, accel = 90, turn = 1.5, arms = { 60, 60, 60 } },
	{ name = "Xoắn ốc", spiral = 90, spin = 1.2, arms = { 170, 10, 5 }, legs = { -5, 3, 5 } },
	{ name = "Lộn vòng", flip = 1, up = 45, legs = { 100, 8, 120 } },
	{ name = "Xoay người", flip = 2, up = 38, arms = { 90, 90, 100 } },
	{ name = "Lướt thấp", g = 0.45, reel = 0, launch = 55, up = 10, max = 180, arms = { -30, 30, 10 }, pitch = -55 },
	{ name = "Nhảy vọt", up = 75, reel = 18, legs = { 90, 12, 130 } },
	{ name = "Siêu nhân", g = 0.5, launch = 70, arms = { 175, 5, 0 }, legs = { -8, 3, 0 }, pitch = -75 },
	{ name = "Treo ngược", g = 0.8, max = 110, arms = { 40, 40, 90 }, legs = { 70, 30, 110 }, pitch = 180 },
	{ name = "Ngồi võng", g = 0.6, accel = 40, max = 90, arms = { 140, 45, 110 }, legs = { 90, 10, 20 }, pitch = 20 },
	{ name = "Dang cánh", g = 0.4, turn = 3.5, reel = 4, arms = { 0, 100, 0 }, legs = { -15, 30, 5 }, pitch = -45 },
}
local style = STYLES[1]
local stylePitch = 0

-- Tư thế đu theo 5 nhịp của vòng đu: bắt tơ, lao xuống, đáy, vút lên, đỉnh
-- (viết cho tơ tay PHẢI, tay trái tự lật). Chi: { đưa ra trước, dang ngang, gập }; body: { cúi (+) / ưỡn (-), vặn, 0 }
local SWING_ANIMS = {
	{ -- cổ điển: tay rảnh vung ra sau, chân cắt kéo
		free = { { -10, 55, 30 }, { -40, 40, 15 }, { -25, 60, 20 }, { 35, 55, 45 }, { 95, 30, 35 } },
		lead = { { 20, 8, 55 }, { -15, 6, 40 }, { 25, 8, 20 }, { 75, 10, 70 }, { 95, 14, 115 } },
		trail = { { -5, 6, 75 }, { -35, 6, 65 }, { 5, 5, 30 }, { 35, 8, 55 }, { -10, 10, 75 } },
		body = { { 10, 5, 0 }, { -12, 12, 0 }, { -5, 18, 0 }, { 15, 22, 0 }, { -18, 28, 0 } } },
	{ -- mũi tên: người thon, hai chân gần nhau
		free = { { 20, 25, 15 }, { -30, 18, 8 }, { -45, 22, 5 }, { 20, 45, 20 }, { 110, 35, 20 } },
		lead = { { 15, 3, 35 }, { -25, 3, 20 }, { 5, 3, 8 }, { 55, 4, 25 }, { 80, 6, 95 } },
		trail = { { 5, 3, 45 }, { -35, 4, 40 }, { -8, 3, 15 }, { 40, 4, 35 }, { 30, 8, 110 } },
		body = { { 18, 0, 0 }, { -20, 4, 0 }, { -10, 8, 0 }, { 12, 14, 0 }, { -10, 20, 0 } } },
	{ -- hai tay: nắm cả hai tay lúc qua đáy rồi co gối
		both = true,
		free = { { 40, 50, 45 }, { 90, 25, 40 }, { 165, 12, 25 }, { 60, 50, 35 }, { -20, 80, 20 } },
		lead = { { 55, 16, 90 }, { 20, 12, 60 }, { 45, 12, 75 }, { 100, 18, 125 }, { 65, 14, 40 } },
		trail = { { 30, 14, 105 }, { -5, 10, 95 }, { 25, 10, 90 }, { 85, 16, 130 }, { -25, 10, 60 } },
		body = { { 20, 0, 0 }, { -5, 0, 0 }, { 5, 0, 0 }, { 30, 8, 0 }, { -20, 20, 0 } } },
}
local AIR_ANIMS = { -- tay phải, tay trái, chân phải, chân trái, ngả người
	{ { 20, 80, 30 }, { -20, 70, 20 }, { 70, 12, 100 }, { 10, 10, 45 }, -12 },
	{ { -35, 40, 10 }, { -35, 40, 10 }, { -25, 8, 30 }, { -10, 8, 55 }, -30 },
	{ { 55, 20, 110 }, { 55, 20, 110 }, { 105, 15, 135 }, { 95, 15, 130 }, 30 },
	{ { 20, 110, 20 }, { 20, 110, 20 }, { 15, 45, 40 }, { 0, 40, 60 }, 10 },
	{ { 165, 12, 5 }, { -20, 20, 10 }, { -10, 5, 15 }, { -20, 8, 40 }, -5 },
	{ { 60, 70, 20 }, { -40, 50, 20 }, { 90, 8, 20 }, { -45, 8, 60 }, -8 },
}
local swingAnim, airAnim = 1, 1
local bank = 0 -- độ nghiêng người khi ôm cua
local landing, airSince, peakFall = nil, 0, 0
local startLandingRef -- gán ở phần TIẾP ĐẤT
local releaseBoost = Vector3.zero -- lực bật khi buông, cộng dần cho khỏi giật
local autoTarget, autoBest, autoBestAt, autoLiftUntil, autoTries
local autoVel, autoNextWeb, autoNextScan, autoHazards = Vector3.zero, 0, 0, {}
local selecting = false
local swingVel = Vector3.zero -- vận tốc đu do script tự tính (mượt, không đánh nhau với trọng lực)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
rayParams.RespectCanCollide = true

-- tia dò chỗ đáp: tính cả mặt nước
local landParams = RaycastParams.new()
landParams.FilterType = Enum.RaycastFilterType.Exclude
landParams.IgnoreWater = false
landParams.RespectCanCollide = true

local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Exclude
overlapParams.RespectCanCollide = false -- lọc bằng webbable()

------------------------------------------------------------------ TIỆN ÍCH
local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function unitOr(v, fallback)
	if v.Magnitude > 0.001 then
		return v.Unit
	end
	return fallback
end

local function cast(origin, direction)
	return workspace:Raycast(origin, direction, rayParams)
end

-- mesh/model to lớn (không tính nhân vật)
local bigModels = setmetatable({}, { __mode = "k" })
local function isBig(part)
	if not part or part == workspace.Terrain then
		return false
	end
	if part.Size.Magnitude >= CFG.MESH_MIN then
		return true
	end
	local model = part:FindFirstAncestorOfClass("Model")
	if not model then
		return false
	end
	if bigModels[model] == nil then
		bigModels[model] = not model:FindFirstChildOfClass("Humanoid")
			and model:GetExtentsSize().Magnitude >= CFG.MESH_MIN
	end
	return bigModels[model]
end

-- thấy được, và hoặc có va chạm hoặc thuộc vật to
local function webbable(part)
	if part == workspace.Terrain then
		return true
	end
	local model = part:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then
		return part.Transparency < 0.95
	end
	return part.Transparency < 0.95 and (part.CanCollide or isBig(part))
end

-- DÍNH ĐÚNG BỀ MẶT MESH: đọc tam giác thật của mesh thay vì hộp va chạm
local preciseHit
do
	local AssetService = game:GetService("AssetService")
	local cache, count, warned = {}, 0, false
	local MAX_MESHES = 12 -- giới hạn để điện thoại không hết bộ nhớ

	local function load(part)
		local id = part.MeshId
		if cache[id] == nil and count < MAX_MESHES then
			cache[id] = false -- đang tải
			count = count + 1
			task.spawn(function()
				local ok, result = pcall(function()
					return AssetService:CreateEditableMeshAsync(part.MeshContent, { FixedSize = true })
				end)
				if ok and result then
					cache[id] = result
				else
					count = count - 1
					if not warned then
						warned = true
						warn("SpiderMobile: không đọc được mesh, dùng hộp va chạm. ", result)
					end
				end
			end)
		end
		return cache[id]
	end

	-- trả về: điểm trúng thật; false = tia lọt qua chỗ rỗng; nil = chưa đọc được mesh
	function preciseHit(part, origin, direction)
		if not (part:IsA("MeshPart") and part.MeshId ~= "") then
			return nil
		end
		local mesh = load(part)
		if not mesh then
			return nil
		end
		local ok, result = pcall(function()
			local scale = part.Size / part.MeshSize
			local from = part.CFrame:PointToObjectSpace(origin) / scale
			local to = part.CFrame:PointToObjectSpace(origin + direction) / scale
			local triangle, point = mesh:RaycastLocal(from, to - from)
			if not triangle then
				return false
			end
			local a, b, c = mesh:GetTriangleVertices(triangle)
			local pa = mesh:GetPosition(a)
			local n = (mesh:GetPosition(b) - pa):Cross(mesh:GetPosition(c) - pa)
			local normal = unitOr(part.CFrame:VectorToWorldSpace(n / scale), -direction.Unit)
			if normal:Dot(direction) > 0 then
				normal = -normal
			end
			return { Instance = part, Position = part.CFrame:PointToWorldSpace(point * scale), Normal = normal }
		end)
		if ok then
			return result
		end
		return nil
	end
end

-- tia bắn tơ: xuyên qua hộp tàng hình, hiệu ứng nhỏ; dính cả mesh đã tắt va chạm
local function webCast(origin, direction)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.FilterDescendantsInstances = { character, camera }
	if direction.Magnitude > 15000 then -- Roblox không bắn tia dài hơn mức này
		direction = direction.Unit * 15000
	end
	for _ = 1, 8 do
		local hit = workspace:Raycast(origin, direction, params)
		if not hit then
			return nil
		end
		if webbable(hit.Instance) then
			local real = preciseHit(hit.Instance, origin, direction)
			if real == nil then
				return hit
			elseif real then
				return real
			end
		end
		params:AddToFilter(hit.Instance)
	end
	return nil
end

-- mesh to bị tắt CanQuery thì tia không thấy: bật lại (chỉ trên máy mình)
local function openQuery(obj)
	if obj:IsA("BasePart") and obj ~= workspace.Terrain and not obj.CanQuery
		and obj.Transparency < 0.95 and not obj:IsDescendantOf(camera) and isBig(obj) then
		obj.CanQuery = true
	end
end
task.spawn(function()
	for i, obj in ipairs(workspace:GetDescendants()) do
		openQuery(obj)
		if i % 1000 == 0 then
			task.wait()
		end
	end
	workspace.DescendantAdded:Connect(function(obj)
		task.defer(openQuery, obj)
	end)
end)

local function groundOffset()
	if isR6 then
		return 3
	end
	return humanoid.HipHeight + hrp.Size.Y / 2
end

------------------------------------------------------------------ ĐIỀU KHIỂN
local controls
task.spawn(function()
	pcall(function()
		local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)
		controls = require(module):GetControls()
	end)
end)

local function cameraAxes()
	local cf = camera.CFrame
	local look = unitOr(flat(cf.LookVector), unitOr(flat(cf.UpVector), Vector3.new(0, 0, -1)))
	return look, Vector3.new(-look.Z, 0, look.X)
end

local function stick()
	if controls then
		local v = controls:GetMoveVector()
		return v.X, -v.Z
	end
	local look, right = cameraAxes()
	return humanoid.MoveDirection:Dot(right), humanoid.MoveDirection:Dot(look)
end

local function worldMove()
	local look, right = cameraAxes()
	local x, y = stick()
	local d = right * x + look * y
	if d.Magnitude > 1 then
		d = d.Unit
	end
	return d
end

-- hướng đang di chuyển: cần điều khiển > vận tốc > camera
local function heading()
	local move = worldMove()
	if move.Magnitude > 0.2 then
		return move.Unit
	end
	local v = flat(hrp.AssemblyLinearVelocity)
	if v.Magnitude > 8 then
		return v.Unit
	end
	return (cameraAxes())
end

------------------------------------------------------------------ SỢI TƠ + HIỆU ỨNG
local WHITE = Color3.fromRGB(245, 248, 255)
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local SILK = Color3.fromRGB(236, 240, 247)
local FX = {
	-- âm thanh: thay bằng "rbxassetid://..." của bạn nếu muốn hay hơn
	SHOOT_SOUND = "rbxasset://sounds/action_jump.mp3",
	HIT_SOUND = "rbxasset://sounds/action_jump_land.mp3",
	WIND_SOUND = "rbxasset://sounds/action_falling.ogg",
	SHAKE = true, -- rung + nghiêng camera
	BLOOM = true, -- cho tơ phát sáng loá nhẹ
	GLOW = Color3.fromRGB(150, 205, 255), -- màu ánh sáng của tơ (đổi tuỳ thích)
	BLUR = true,  -- nhoè nhẹ khi bay nhanh
	LOW = UserInputService.TouchEnabled, -- điện thoại: bớt chi tiết cho đỡ lag
	shake = 0,
}

local function emitter(parent, texture, speed, size, life)
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = ColorSequence.new(WHITE)
	e.LightEmission = 0.8
	e.LightInfluence = 0
	e.Size = NumberSequence.new(size, 0)
	e.Transparency = NumberSequence.new(0.2, 1)
	e.Lifetime = NumberRange.new(life * 0.6, life)
	e.Speed = NumberRange.new(speed * 0.4, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Enabled = false
	e.Parent = parent
	return e
end

local function strand(from, to, width, parent)
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = from, to
	beam.Width0, beam.Width1 = width, width
	beam.Color = ColorSequence.new(SILK)
	beam.Transparency = NumberSequence.new(0.08)
	beam.LightEmission = 0.25
	beam.LightInfluence = 0.45
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Parent = parent
	return beam
end

-- attachment gắn thẳng vào part: part di chuyển thì tơ đi theo
local function pin(part, position)
	local a = Instance.new("Attachment")
	a.Name = "WebPin"
	a.Parent = part or workspace.Terrain
	a.WorldPosition = position
	return a
end

local function stickPoint(part, offset, fallback)
	if part and part.Parent then
		return part.CFrame:PointToWorldSpace(offset)
	end
	return fallback
end

local function fadeBeam(beam, delayTime, duration)
	local info = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, delayTime)
	TweenService:Create(beam, info, { Width0 = 0, Width1 = 0 }):Play()
	Debris:AddItem(beam, delayTime + duration + 0.1)
end

function FX.sound(id, position, volume, speed)
	local a = pin(nil, position)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.PlaybackSpeed = speed * (0.92 + math.random() * 0.16)
	sound.RollOffMaxDistance = 250
	sound.Parent = a
	sound:Play()
	Debris:AddItem(a, 2)
end

-- tia sương + vụn tơ phụt ra từ cổ tay
function FX.spray(from, to)
	local a = pin(nil, from)
	a.WorldCFrame = CFrame.lookAt(from, to)
	local mist = emitter(a, SMOKE, 40, 0.65, 0.2)
	local threads = emitter(a, SMOKE, 95, 0.14, 0.2)
	local drops = emitter(a, SPARK, 70, 0.2, 0.3)
	for _, e in ipairs({ mist, threads, drops }) do
		e.EmissionDirection = Enum.NormalId.Front
		e.SpreadAngle = Vector2.new(11, 11)
		e.Drag = 7
		e.LightEmission = 0.3
	end
	threads.Orientation = Enum.ParticleOrientation.VelocityParallel
	threads.Squash = NumberSequence.new(3)
	drops.Acceleration = Vector3.new(0, -60, 0)
	task.defer(function()
		mist:Emit(FX.LOW and 5 or 9)
		threads:Emit(FX.LOW and 10 or 22)
		drops:Emit(FX.LOW and 5 or 10)
	end)
	Debris:AddItem(a, 1)
end

-- mảng / vệt tơ bết dẹp trên bề mặt (trục Z của cf là độ dày)
function FX.blob(cf, size, stay)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = SILK
	p.Reflectance = 0.05
	p.Transparency = 0.12
	p.Size = size * 0.2
	p.CFrame = cf
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	p.Parent = camera
	TweenService:Create(p, TweenInfo.new(0.14, Enum.EasingStyle.Back), { Size = size }):Play()
	local info = TweenInfo.new(0.8, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, stay)
	TweenService:Create(p, info, { Transparency = 1 }):Play()
	Debris:AddItem(p, stay + 1)
end

-- chớp sáng ngắn
function FX.flash(position, range, duration)
	local a = pin(nil, position)
	local light = Instance.new("PointLight")
	light.Color = FX.GLOW
	light.Range, light.Brightness = range, 4
	light.Shadows = false
	light.Parent = a
	TweenService:Create(light, TweenInfo.new(duration), { Brightness = 0, Range = range * 0.4 }):Play()
	Debris:AddItem(a, duration + 0.1)
end

-- vòng sóng xung kích lan ra trên bề mặt
function FX.ring(center, normal, radius, duration)
	local side = unitOr(normal:Cross(Vector3.yAxis), Vector3.xAxis)
	local up = unitOr(side:Cross(normal), Vector3.zAxis)
	local count = FX.LOW and 8 or 14
	local arc = 4 / 3 * math.tan(math.pi / (2 * count)) -- tay đòn để các đốt ghép thành hình tròn
	local info = TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	local points = {}
	for i = 1, count do
		local angle = i / count * math.pi * 2
		local dir = side * math.cos(angle) + up * math.sin(angle)
		local tangent = up * math.cos(angle) - side * math.sin(angle)
		local a = pin(nil, center)
		a.WorldCFrame = CFrame.fromMatrix(center + dir * (radius * 0.1), tangent, normal)
		TweenService:Create(a, info, { Position = center + dir * radius }):Play()
		Debris:AddItem(a, duration + 0.1)
		points[i] = a
	end
	for i = 1, count do
		local beam = strand(points[i], points[i % count + 1], radius * 0.07, workspace.Terrain)
		beam.Color = ColorSequence.new(FX.GLOW)
		beam.LightEmission, beam.LightInfluence, beam.Brightness = 1, 0, 3
		beam.Segments = 4
		beam.CurveSize0, beam.CurveSize1 = arc * radius * 0.1, arc * radius * 0.1
		TweenService:Create(beam, info, { Width0 = 0, Width1 = 0, CurveSize0 = arc * radius, CurveSize1 = arc * radius }):Play()
		Debris:AddItem(beam, duration + 0.1)
	end
end

-- hạt lấp lánh như sương đọng trên tơ
function FX.glint(parent, rate)
	local e = emitter(parent, SPARK, 0.4, 0.3, 0.55)
	e.Color = ColorSequence.new(WHITE, FX.GLOW)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.4, 0.34),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.LightEmission, e.Brightness = 1, 3
	e.RotSpeed = NumberRange.new(-120, 120)
	e.Rate = rate
	e.Enabled = true
	return e
end

-- loá sáng (chỉ thêm nếu game chưa có Bloom)
if FX.BLOOM and not game:GetService("Lighting"):FindFirstChildOfClass("BloomEffect") then
	local old = camera:FindFirstChild("SpiderBloom")
	if old then
		old:Destroy()
	end
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "SpiderBloom"
	bloom.Intensity, bloom.Size, bloom.Threshold = 0.45, 22, 1.5
	bloom.Parent = camera
end

local function makeWeb(hand)
	local a0 = Instance.new("Attachment")
	a0.Name = "WebHand"
	local grip = hand:FindFirstChild("RightGripAttachment") or hand:FindFirstChild("LeftGripAttachment")
	a0.Position = grip and grip.Position or Vector3.new(0, -hand.Size.Y / 2, 0)
	a0.Parent = hand
	return { a0 = a0, flash = emitter(a0, SMOKE, 7, 0.7, 0.25), hand = hand.Name }
end

------------------------------------------------------------------ SỢI TƠ VẬT LÝ + MẠNG DÍNH TƯỜNG
-- Mỗi sợi là một chuỗi điểm có trọng lượng (Verlet). Vẽ gồm: lõi sần, quầng bóng mờ,
-- sợi con bện quanh, tơ ngang nối chéo, sợi xơ bung ra; đầu tơ đang bay có chùm sợi loe.
do
	local NODES = FX.LOW and 16 or 26
	local HELIX = FX.LOW and 2 or 3    -- số sợi con bện quanh lõi
	local HAIRS = FX.LOW and 6 or 12   -- sợi xơ bung khỏi thân
	local TIPS = FX.LOW and 5 or 8     -- sợi loe ở đầu tơ khi đang bay
	local SEGMENTS = FX.LOW and 3 or 5 -- độ mượt của mỗi đốt cong
	local SHADE = Color3.fromRGB(190, 202, 224)
	local loose = {} -- các sợi đã buông

	local function perps(dir)
		local a = unitOr(dir:Cross(Vector3.yAxis), Vector3.xAxis)
		return a, unitOr(a:Cross(dir), Vector3.zAxis)
	end

	-- CFrame có trục X chỉ theo hướng x (Beam uốn cong theo trục X của attachment)
	local function axis(position, x)
		local y = x:Cross(Vector3.xAxis)
		if y.Magnitude < 0.1 then
			y = x:Cross(Vector3.zAxis)
		end
		return CFrame.fromMatrix(position, x, y.Unit)
	end

	local function attOf(items, position)
		local a = pin(nil, position)
		table.insert(items, a)
		return a
	end

	local function beamOf(items, a, b, width, color, transparency, segments)
		local beam = strand(a, b, width, workspace.Terrain)
		if color then
			beam.Color = ColorSequence.new(color)
		end
		if transparency then
			beam.Transparency = NumberSequence.new(transparency)
		end
		beam.Segments = segments or SEGMENTS
		table.insert(items, beam)
		return beam
	end

	local function wipe(items)
		for _, item in ipairs(items) do
			item:Destroy()
		end
		table.clear(items)
	end

	local function destroy(rope)
		wipe(rope.items)
		wipe(rope.tip)
	end

	local function newRope(start)
		local rope = {
			seed = math.random() * 100, slack = 0, hitAt = 0,
			nodes = {}, prev = {}, strands = {}, glow = {}, halo = {}, links = {}, hairs = {},
			items = {}, tip = {}, ends = {},
		}
		local items = rope.items
		for i = 1, NODES do
			rope.nodes[i], rope.prev[i] = start, start
		end
		-- k = 0 là lõi, còn lại là sợi con
		for k = 0, HELIX do
			local core = k == 0
			local data = {
				width = core and 0.11 or 0.036,
				radius = core and 0 or 0.13,
				phase = k / HELIX * math.pi * 2,
				atts = {}, beams = {},
			}
			for i = 1, NODES do
				data.atts[i] = attOf(items, start)
				if i > 1 then
					data.beams[i - 1] = beamOf(items, data.atts[i - 1], data.atts[i], data.width,
						k >= 2 and SHADE or nil, core and 0.02 or 0.16)
				end
			end
			rope.strands[k + 1] = data
		end
		-- quầng bóng mờ quanh lõi cho tơ trông ướt, bóng
		local core = rope.strands[1]
		for i = 1, NODES - 1 do
			local glow = beamOf(items, core.atts[i], core.atts[i + 1], 0.32, FX.GLOW, 0.72)
			glow.LightEmission, glow.LightInfluence, glow.Brightness = 1, 0, 2.5
			glow.ZOffset = -0.12
			rope.glow[i] = glow
			local halo = beamOf(items, core.atts[i], core.atts[i + 1], 0.8, FX.GLOW, 0.93)
			halo.LightEmission, halo.LightInfluence, halo.Brightness = 1, 0, 2
			halo.ZOffset = -0.25
			rope.halo[i] = halo
		end
		for i = 3, NODES - 2, FX.LOW and 5 or 4 do
			FX.glint(core.atts[i], FX.LOW and 2 or 3.5)
		end
		-- tơ ngang nối chéo giữa các sợi con
		for i = 2, NODES - 2, FX.LOW and 2 or 1 do
			local a, b = rope.strands[2 + i % HELIX], rope.strands[2 + (i + 1) % HELIX]
			table.insert(rope.links, beamOf(items, a.atts[i], b.atts[i + 1], 0.02, SHADE, 0.25, 1))
		end
		-- sợi xơ
		for h = 1, HAIRS do
			local a, b = attOf(items, start), attOf(items, start)
			rope.hairs[h] = {
				a = a, b = b,
				beam = beamOf(items, a, b, 0.018, nil, 0.3),
				at = (h - 1 + math.random()) / HAIRS, -- vị trí dọc dây (0..1)
				length = 1.2 + math.random() * 2.6,
				angle = math.random() * math.pi * 2,
				out = 0.5 + math.random(),
			}
		end
		return rope
	end

	-- đầu tơ đang bay: cục tơ nhọn + chùm sợi loe ra phía sau
	local function makeTip(rope, start)
		local items = rope.tip
		rope.head = attOf(items, start)
		for i = 1, TIPS do
			local e = attOf(items, start)
			rope.ends[i] = e
			local beam = beamOf(items, rope.head, e, 0.07, nil, 0.1)
			beam.Width1 = 0.006
			beam.CurveSize1 = 0.7
		end
		local glob = Instance.new("Part")
		glob.Anchored, glob.CanCollide, glob.CanQuery, glob.CanTouch = true, false, false, false
		glob.CastShadow = false
		glob.Material = Enum.Material.SmoothPlastic
		glob.Color = SILK
		glob.Size = Vector3.new(0.3, 0.3, 0.75)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = glob
		glob.Position = start
		glob.Parent = camera
		table.insert(items, glob)
		rope.glob = glob
		local t0, t1 = Instance.new("Attachment"), Instance.new("Attachment")
		t0.Position, t1.Position = Vector3.new(0, 0.3, 0), Vector3.new(0, -0.3, 0)
		t0.Parent, t1.Parent = glob, glob
		local tail = Instance.new("Trail")
		tail.Attachment0, tail.Attachment1 = t0, t1
		tail.Color = ColorSequence.new(WHITE, FX.GLOW)
		tail.Transparency = NumberSequence.new(0.15, 1)
		tail.WidthScale = NumberSequence.new(1, 0)
		tail.Lifetime = 0.16
		tail.LightEmission, tail.LightInfluence, tail.Brightness = 1, 0, 3
		tail.FaceCamera = true
		tail.Parent = glob
	end

	local function moveTip(rope, now, point, dir, t)
		local sideA, sideB = perps(dir)
		rope.head.WorldPosition = point
		rope.glob.CFrame = CFrame.lookAt(point, point + dir)
		local spread = 0.2 + math.sin(math.pi * t) * 0.55 + t * t * 0.7 -- xoè to dần trước khi đập
		for i, e in ipairs(rope.ends) do
			local angle = i / #rope.ends * math.pi * 2 + now * 16
			local out = sideA * math.cos(angle) + sideB * math.sin(angle)
			local back = 1.1 + (i % 3) * 0.55
			e.WorldCFrame = axis(point - dir * back + out * spread, unitOr(-out - dir, -dir))
		end
	end

	-- mô phỏng: pinA = đầu ở tay (nil nếu đã buông)
	local function simulate(rope, dt, pinA, pinB, length)
		local nodes, prev = rope.nodes, rope.prev
		local fall = Vector3.new(0, -workspace.Gravity * 0.35, 0) * dt * dt
		for i = 1, NODES do
			local p = nodes[i]
			nodes[i] = p + (p - prev[i]) * 0.975 + fall
			prev[i] = p
		end
		local segment = length / (NODES - 1)
		for _ = 1, 8 do
			if pinA then
				nodes[1] = pinA
			end
			nodes[NODES] = pinB
			for i = 1, NODES - 1 do
				local d = nodes[i + 1] - nodes[i]
				local m = d.Magnitude
				if m > segment and m > 0.001 then -- dây chỉ kéo, không đẩy
					local fix = d * ((m - segment) / m * 0.5)
					nodes[i] = nodes[i] + fix
					nodes[i + 1] = nodes[i + 1] - fix
				end
			end
		end
		if pinA then
			nodes[1] = pinA
		end
		nodes[NODES] = pinB
	end

	-- vẽ cả sợi; wave = độ rung, pulse = đợt lực chạy dọc dây, thin/fade = độ mảnh
	local function render(rope, now, wave, pulse, thin, fade)
		local nodes = rope.nodes
		local sideA, sideB = perps(nodes[NODES] - nodes[1])
		local seed = rope.seed
		local base = {}
		for i = 1, NODES do
			local s = (i - 1) / (NODES - 1)
			local p = nodes[i]
			if wave ~= 0 then
				p = p + sideB * (math.sin(math.pi * s) * wave * math.sin(s * 9 - now * 55))
			end
			base[i] = p
		end

		-- càng xa camera càng vẽ dày để tơ bắn rất xa vẫn nhìn thấy
		local eye, far = camera.CFrame.Position, {}
		for i = 1, NODES do
			far[i] = math.clamp((base[i] - eye).Magnitude / 55, 1, 30)
		end

		local points = {}
		for k, data in ipairs(rope.strands) do
			for i = 1, NODES do
				local p = base[i]
				if data.radius > 0 then
					local s = (i - 1) / (NODES - 1)
					-- math.noise giữ cố định theo sợi: xù xì tự nhiên mà không nhấp nháy
					local angle = (i - 1) * 1.35 + data.phase + math.noise(i * 0.57, k * 7.3, seed) * 1.5
					local radius = data.radius * (1 + math.noise(i * 0.83, seed, k * 3.1) * 1.2)
					local open = math.min(s * 7, (1 - s) * 7, 1) -- chụm lại ở hai đầu
					p = p + (sideA * math.cos(angle) + sideB * math.sin(angle)) * (radius * open * math.min(far[i], 5))
				end
				points[i] = p
			end
			local lastWidth
			for i = 1, NODES do
				local tangent = unitOr(points[math.min(i + 1, NODES)] - points[math.max(i - 1, 1)], sideA)
				data.atts[i].WorldCFrame = axis(points[i], tangent)
				local width = data.width * thin * fade * far[i] * (1 + math.noise(i * 0.91, k * 1.7, seed) * 0.8)
				if pulse then
					width = width * (1 + math.exp(-(((i - 1) / (NODES - 1) - pulse) / 0.09) ^ 2) * 1.6)
				end
				if i > 1 then
					local curve = (points[i] - points[i - 1]).Magnitude / 3
					local beam = data.beams[i - 1]
					beam.Width0, beam.Width1 = lastWidth, width
					beam.CurveSize0, beam.CurveSize1 = (i == 2 and rope.onHand) and 0 or curve, curve
					if k == 1 then
						local glow = rope.glow[i - 1]
						-- những hạt sáng chạy từ tay ra đầu tơ
						local bead = math.max(math.sin((i - 1) / (NODES - 1) * 18 - now * 11), 0) ^ 6
						glow.Width0, glow.Width1 = lastWidth * (3 + bead * 2), width * (3 + bead * 2)
						glow.CurveSize0, glow.CurveSize1 = beam.CurveSize0, curve
						local halo = rope.halo[i - 1]
						halo.Width0, halo.Width1 = lastWidth * 7, width * 7
						halo.CurveSize0, halo.CurveSize1 = beam.CurveSize0, curve
					end
				end
				lastWidth = width
			end
		end

		for _, link in ipairs(rope.links) do
			link.Width0, link.Width1 = 0.02 * fade * far[1], 0.02 * fade * far[NODES]
		end

		local total = math.max((nodes[NODES] - nodes[1]).Magnitude, 0.1)
		local function along(s)
			local x = math.clamp(s, 0, 1) * (NODES - 1)
			local i = math.min(math.floor(x) + 1, NODES - 1)
			return base[i]:Lerp(base[i + 1], x - (i - 1))
		end
		for _, hair in ipairs(rope.hairs) do
			local from = along(hair.at)
			local to = along(hair.at + hair.length / total)
			local chord = to - from
			local angle = hair.angle + math.sin(now * 8 + hair.angle * 3) * 0.25 -- phất nhẹ trong gió
			local out = (sideA * math.cos(angle) + sideB * math.sin(angle)) * hair.out - Vector3.yAxis * 0.35
			local dir = unitOr(chord, sideA)
			hair.a.WorldCFrame = axis(from, unitOr(dir + out, dir))
			hair.b.WorldCFrame = axis(to, unitOr(dir - out, dir))
			local curve = chord.Magnitude * 0.42
			hair.beam.CurveSize0, hair.beam.CurveSize1 = curve, curve
			hair.beam.Width0, hair.beam.Width1 = 0.02 * fade, 0.006 * fade
		end
	end

	-- lúc tơ đập vào: mạng nhện bung ra ôm bề mặt + tơ bết ở giữa + vụn văng
	local function impact(part, point, normal)
		local side = unitOr(normal:Cross(Vector3.yAxis), Vector3.xAxis)
		local up = unitOr(side:Cross(normal), Vector3.zAxis)
		local center = point + normal * 0.1
		local stay = CFG.WEB_STAY + 2
		local size = math.clamp((point - camera.CFrame.Position).Magnitude / 50, 1, 8) -- xa thì mạng to hơn

		local function surface(offset)
			local hit = webCast(center + offset + normal * 1.5, -normal * 3)
			if hit and hit.Instance == part then
				return hit.Position + hit.Normal * 0.08
			end
			return center + offset * 0.45 -- ra ngoài mép thì co lại
		end
		-- điểm dính bung từ tâm ra; bend = hướng uốn của sợi nối vào điểm này
		local function node(position, bend)
			local a = pin(part, position)
			if bend then
				a.WorldCFrame = axis(position, bend)
			end
			local final = a.Position
			a.WorldPosition = center
			TweenService:Create(a, TweenInfo.new(0.17, Enum.EasingStyle.Back), { Position = final }):Play()
			Debris:AddItem(a, stay + 1)
			return a
		end
		local function line(a, b, width, curve, wait)
			local beam = strand(a, b, 0, workspace.Terrain)
			if curve then
				beam.CurveSize0, beam.CurveSize1 = curve, curve
				beam.Segments = SEGMENTS + 1
			end
			-- tơ hiện dần từ trong ra, loé sáng rồi dịu lại
			beam.LightEmission, beam.Brightness = 0.55, 7
			local grow = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, wait or 0)
			TweenService:Create(beam, grow, { Width0 = width * size, Width1 = width * size }):Play()
			TweenService:Create(beam, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, wait or 0),
				{ Brightness = 1.6 }):Play()
			task.delay(stay, function()
				if beam.Parent then
					fadeBeam(beam, 0, 0.8)
				end
			end)
		end

		-- nan hoa (dày ở tâm, mảnh dần ra ngoài), dài ngắn không đều
		local count = FX.LOW and 11 or 16
		local rings = FX.LOW and { 0.22, 0.45, 0.72, 1 } or { 0.16, 0.32, 0.52, 0.75, 1 }
		local hub = node(center)
		local spokes = {}
		for i = 1, count do
			local angle = (i + math.random() * 0.6) / count * math.pi * 2
			local dir = side * math.cos(angle) + up * math.sin(angle)
			local radius = (2.6 + math.random() * 2.4) * size
			local previous = hub
			spokes[i] = {}
			for r, k in ipairs(rings) do
				local p = surface(dir * (radius * k))
				spokes[i][r] = p
				local a = node(p)
				line(previous, a, 0.12 - r * 0.016, nil, (r - 1) * 0.025)
				previous = a
			end
			if i % 3 == 0 then -- sợi neo văng xa
				line(previous, node(surface(dir * (radius * (1.5 + math.random() * 0.5)))), 0.028, nil, 0.14)
			end
		end
		-- vòng tơ võng vào tâm như mạng thật
		for i = 1, count do
			local j = i % count + 1
			for r = 1, #rings do
				local p, q = spokes[i][r], spokes[j][r]
				local chord = q - p
				if chord.Magnitude > 0.05 then
					local dir = chord.Unit
					local inward = unitOr(center - (p + q) / 2, up) * 0.75
					line(node(p, unitOr(dir + inward, dir)), node(q, unitOr(dir - inward, dir)),
						0.045 - r * 0.004, chord.Magnitude * 0.36, r * 0.04)
				end
			end
		end

		-- sương lấp lánh đọng trên mạng
		for i = 1, count, FX.LOW and 3 or 2 do
			local bead = node(spokes[i][1 + i % #rings])
			FX.glint(bead, 1.6)
		end
		FX.ring(center + normal * 0.15, normal, 7 * size, 0.38)
		task.delay(0.08, FX.ring, center + normal * 0.2, normal, 4.5 * size, 0.34)
		FX.flash(center + normal * 1.5, math.min(16 * size, 60), 0.4)

		if part and part.Anchored then
			FX.blob(CFrame.fromMatrix(center, side, up), Vector3.new(1, 0.85, 0.24) * size, stay)
			local streaks = FX.LOW and 6 or 10
			for i = 1, streaks do -- vệt tơ toé ra từ tâm
				local angle = (i + math.random() * 0.7) / streaks * math.pi * 2
				local dir = side * math.cos(angle) + up * math.sin(angle)
				local length = 0.9 + math.random() * 1.3
				local cf = CFrame.fromMatrix(surface(dir * (length * 0.45 * size)), dir, unitOr(normal:Cross(dir), up))
				FX.blob(cf, Vector3.new(length, 0.09 + math.random() * 0.13, 0.08) * size, stay)
			end
			for _ = 1, (FX.LOW and 3 or 7) do -- giọt tơ bắn rời
				local offset = side * ((math.random() - 0.5) * 5) + up * ((math.random() - 0.5) * 5)
				local d = 0.1 + math.random() * 0.2
				FX.blob(CFrame.fromMatrix(surface(offset), side, up), Vector3.new(d, d, d * 0.5), stay)
			end
		end

		local a = pin(nil, center)
		a.WorldCFrame = CFrame.fromMatrix(center, side, normal)
		local dust = emitter(a, SMOKE, 9, 1.4, 0.6)
		if part and part ~= workspace.Terrain then
			dust.Color = ColorSequence.new(part.Color) -- bụi cùng màu bề mặt
		end
		local threads = emitter(a, SMOKE, 38, 0.18, 0.45)
		threads.Orientation = Enum.ParticleOrientation.VelocityParallel
		threads.Squash = NumberSequence.new(3)
		threads.Acceleration = Vector3.new(0, -45, 0)
		local drops = emitter(a, SPARK, 24, 0.26, 0.5)
		drops.Acceleration = Vector3.new(0, -55, 0)
		for _, e in ipairs({ dust, threads, drops }) do
			e.EmissionDirection = Enum.NormalId.Top
			e.SpreadAngle = Vector2.new(80, 80)
			e.Drag = 4
		end
		dust.LightEmission = 0
		dust.LightInfluence = 1
		task.defer(function()
			dust:Emit(FX.LOW and 6 or 12)
			threads:Emit(FX.LOW and 14 or 30)
			drops:Emit(FX.LOW and 8 or 16)
		end)
		Debris:AddItem(a, 1.5)

		FX.sound(FX.HIT_SOUND, center, 0.55, 1.7)
		FX.shake = math.max(FX.shake, 0.22)
	end

	-- đoạn đầu tiên của mọi sợi: nối vào tay (toHand) hoặc thả ra
	local function gripRope(rope, handAtt)
		rope.onHand = handAtt ~= nil
		for _, data in ipairs(rope.strands) do
			data.beams[1].Attachment0 = handAtt or data.atts[1]
		end
		local first = handAtt or rope.strands[1].atts[1]
		rope.glow[1].Attachment0 = first
		rope.halo[1].Attachment0 = first
	end

	-- game/đổi đồ thay bàn tay mới thì gắn lại, khỏi bắn tơ từ chỗ cũ
	local function refreshHand(web)
		local hand = character and character:FindFirstChild(web.hand)
		if hand and web.a0.Parent ~= hand then
			web.a0:Destroy()
			local fresh = makeWeb(hand)
			web.a0, web.flash = fresh.a0, fresh.flash
			if web.shot then
				gripRope(web.shot, web.a0)
			end
		end
	end

	local function letGo(web, rope)
		web.shot = nil
		gripRope(rope, nil)
		wipe(rope.tip)
		rope.released = os.clock()
		table.insert(loose, rope)
		while #loose > (FX.LOW and 2 or 4) do
			destroy(table.remove(loose, 1))
		end
	end

	-- buông tay: đầu tơ vẫn dính trên part, sợi rơi xuống, đung đưa rồi mảnh dần
	function FX.drop(web)
		local rope = web.shot
		if not rope then
			return
		end
		letGo(web, rope)
		local reach = (rope.nodes[NODES] - rope.nodes[1]).Magnitude
		if reach > 90 then -- dây quá dài: đứng yên rồi tan
			rope.life = 0.6
			return
		end
		rope.length = reach * 1.03
		local velocity = hrp and hrp.AssemblyLinearVelocity or Vector3.zero
		for i = 1, NODES do -- thừa hưởng đà của người đu
			local s = 1 - (i - 1) / (NODES - 1)
			rope.prev[i] = rope.nodes[i] - velocity * (s * s / 90)
		end
	end

	function FX.shoot(web, side, point, normal, part)
		FX.drop(web)
		refreshHand(web)
		local start = web.a0.WorldPosition
		local rope = newRope(start)
		gripRope(rope, web.a0)
		rope.part, rope.point, rope.normal = part, point, normal
		rope.offset = part and part.CFrame:PointToObjectSpace(point)
		rope.t0 = os.clock()
		rope.travel = math.clamp((point - start).Magnitude / CFG.WEB_SPEED, 0.04, 0.2)
		makeTip(rope, start)
		web.shot = rope
		web.flash:Emit(6)
		FX.spray(start, point)
		FX.flash(start, 9, 0.18)
		FX.ring(start + unitOr(point - start, Vector3.zAxis) * 0.6, unitOr(point - start, Vector3.zAxis), 1.3, 0.2)
		FX.sound(FX.SHOOT_SOUND, start, 0.7, 2.4)
	end

	function FX.clear(webList)
		for _, web in pairs(webList) do
			if web.shot then
				destroy(web.shot)
				web.shot = nil
			end
		end
		for _, rope in ipairs(loose) do
			destroy(rope)
		end
		table.clear(loose)
	end

	function FX.update(webList, dt, swinging, currentSide, distance, length, speed)
		local now = os.clock()
		dt = math.min(dt, 1 / 30)
		local thin = 1 - math.clamp((speed - 60) / 250, 0, 0.3)
		for side, web in pairs(webList) do
			refreshHand(web)
			local rope = web.shot
			if rope then
				local hand = web.a0.WorldPosition
				local target = stickPoint(rope.part, rope.offset, rope.point)
				local age = now - rope.t0
				if not rope.stuck then
					local t = math.min(age / rope.travel, 1)
					local tip = hand:Lerp(target, 1 - (1 - t) ^ 2)
					local sideA, sideB = perps(target - hand)
					for i = 1, NODES do
						local s = (i - 1) / (NODES - 1)
						local amp = math.sin(math.pi * s) * (1 - t) * 1.6
						local p = hand:Lerp(tip, s)
							+ (sideA * math.cos(s * 13 - age * 55) + sideB * math.sin(s * 13 - age * 55)) * amp
						rope.nodes[i], rope.prev[i] = p, p
					end
					moveTip(rope, now, tip, unitOr(target - hand, Vector3.zAxis), t)
					render(rope, now, 0, nil, thin, 1)
					if t >= 1 then
						rope.stuck, rope.hitAt = true, now
						wipe(rope.tip)
						if rope.normal then
							impact(rope.part, target, rope.normal)
						end
					end
				else
					local straight = (target - hand).Magnitude
					local goal = 0.3
					if swinging and side == currentSide then
						goal = math.max(length - distance, 0)
					end
					if rope.slack > 1.5 and goal < 0.4 then
						rope.hitAt = now -- vừa căng phựt
						FX.shake = math.max(FX.shake, 0.18)
					end
					rope.slack = rope.slack + (goal - rope.slack) * math.min(dt * 12, 1)
					simulate(rope, dt, hand, target, straight + math.min(rope.slack, 12))
					local tension = 1 - math.clamp(rope.slack / 4, 0, 1)
					for i = 2, NODES - 1 do
						local s = (i - 1) / (NODES - 1)
						rope.nodes[i] = rope.nodes[i]:Lerp(hand:Lerp(target, s), tension * 0.85)
					end
					local since = now - rope.hitAt
					local wave = math.exp(-since * 6) * 0.9
					render(rope, now, wave > 0.02 and wave or 0, since < 0.22 and since / 0.22 or nil, thin, 1)
				end
			end
		end
		for i = #loose, 1, -1 do
			local rope = loose[i]
			local life = rope.life or CFG.WEB_STAY
			local left = life - (now - rope.released)
			if left <= 0 or (rope.part and not rope.part.Parent) then
				destroy(rope)
				table.remove(loose, i)
			else
				if not rope.life then
					simulate(rope, dt, nil, stickPoint(rope.part, rope.offset, rope.point), rope.length)
				end
				render(rope, now, 0, nil, 1, math.min(left / math.min(life, 0.8), 1))
			end
		end
	end
end

local function dropWeb(web)
	FX.drop(web)
end

local function shootWeb(side, point, normal, part)
	local web = webs[side]
	if web then
		FX.shoot(web, side, point, normal, part)
		fovKick = 5
	end
end

local function hideWebs()
	for _, web in pairs(webs) do
		FX.drop(web)
	end
end

local function clearWebs()
	FX.clear(webs)
	table.clear(webs)
end

local function updateWebs(dt)
	if not (hrp and hrp.Parent) then
		return
	end
	local swinging = state == "Swing" and anchor ~= nil
	FX.update(webs, dt, swinging, webSide, swinging and (hrp.Position - anchor).Magnitude or 0,
		ropeLen or 0, hrp.AssemblyLinearVelocity.Magnitude)
end

local function makeTrail(part)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	local bottom = -part.Size.Y / 2
	a.Position = Vector3.new(0, bottom, 0)
	b.Position = Vector3.new(0, bottom + 0.45, 0)
	a.Parent, b.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Lifetime = 0.32
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1))
	trail.Transparency = NumberSequence.new(0.55, 1)
	trail.LightEmission = 0.3
	trail.Enabled = false
	trail.Parent = part
	table.insert(trails, trail)
end

------------------------------------------------------------------ CHUYỂN TRẠNG THÁI
local function setState(new)
	if state == new then
		return
	end
	state = new
	local airborne = new ~= "Ground"
	if airborne then
		if landing or airSince == 0 then
			airSince, peakFall = os.clock(), 0
		end
		landing = nil
	end
	mover.VectorVelocity = Vector3.zero
	mover.Enabled = new == "Climb" or new == "Zip" or new == "Swing" or new == "Auto"
	releaseBoost = Vector3.zero
	align.Enabled = airborne
	humanoid.PlatformStand = airborne
	humanoid.AutoRotate = not airborne -- góc nhìn thứ nhất / Shift Lock không kéo người quay theo camera
	if new ~= "Swing" and new ~= "Zip" and new ~= "Auto" then
		hideWebs()
	end
	if not airborne then
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		for name in pairs(pose) do
			if joints[name] then
				joints[name].Transform = CFrame.identity
			end
		end
		table.clear(pose)
		rootPose = Vector3.zero
		local root = joints[isR6 and "RootJoint" or "Root"]
		if root then
			root.Transform = CFrame.identity
		end
	end
end

------------------------------------------------------------------ TÌM TƯỜNG ĐỂ BÁM
local function closestPoint(part, p)
	local lp = part.CFrame:PointToObjectSpace(p)
	local h = part.Size / 2
	return part.CFrame:PointToWorldSpace(Vector3.new(
		math.clamp(lp.X, -h.X, h.X),
		math.clamp(lp.Y, -h.Y, h.Y),
		math.clamp(lp.Z, -h.Z, h.Z)
	))
end

local SMART = { last = nil, wait = false, deadline = 0, angle = 42, up = Vector3.yAxis }

-- chỗ đu phải gần như đứng yên: không bám người/NPC, không bám vật đang bay (bị lôi đi khắp map)
function SMART.anchorable(part)
	if part == workspace.Terrain then
		return true
	end
	local model = part:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then
		return false
	end
	return part.AssemblyLinearVelocity.Magnitude < 25
end

-- điểm đang ngắm giữa màn hình (nếu tơ bám được vào đó)
local function aimHit()
	local size = camera.ViewportSize
	local ray = camera:ViewportPointToRay(size.X / 2, size.Y / 2)
	local origin = hrp.Position
	-- bỏ qua đoạn nằm giữa camera và nhân vật
	local skip = math.max((origin - ray.Origin):Dot(ray.Direction), 0)
	local hit = webCast(ray.Origin + ray.Direction * skip, ray.Direction * (CFG.SWING_WEB + 40))
	if not hit then
		return nil
	end
	local to = hit.Position - origin
	local dist = to.Magnitude
	if dist < 8 or dist > CFG.SWING_WEB or to.Y < math.clamp(dist * 0.2, 8, 40) then
		return nil -- thấp quá, không đu được
	end
	local seen = webCast(origin, to * 1.05) -- tay phải "thấy" được chỗ đó
	if not seen or (seen.Position - hit.Position).Magnitude > 4
		or (seen.Position - origin).Magnitude > CFG.SWING_WEB or not SMART.anchorable(seen.Instance) then
		return nil
	end
	return seen
end

local function findAnchor(dir, from)
	local aimed = aimHit() -- ưu tiên đúng part đang ngắm
	if aimed and (worldMove().Magnitude <= 0.2 or flat(aimed.Position - hrp.Position):Dot(dir) > 0) then
		return aimed.Position, aimed.Normal, aimed.Instance, true
	end
	local origin = from or hrp.Position
	local right = dir:Cross(Vector3.yAxis)
	local speed = flat(hrp.AssemblyLinearVelocity).Magnitude
	-- bay càng nhanh thì bắn càng xa và cao, lệch sang bên tay sắp bắn
	local ahead = math.clamp(25 + speed * 0.45, 30, 100)
	local lift = math.clamp(35 + speed * 0.2 + camera.CFrame.LookVector.Y * 90, 25, 130)
	local ideal = origin + dir * ahead + Vector3.yAxis * lift - right * (webSide * 22)
	local floor = cast(origin, Vector3.new(0, -300, 0))
	local floorY = floor and floor.Position.Y or -math.huge

	local found = {}
	local function consider(hit)
		if not hit then
			return
		end
		local to = hit.Position - origin
		if to.Y < CFG.MIN_HEIGHT or to.Magnitude > CFG.SWING_WEB or flat(to):Dot(dir) < -8
			or not SMART.anchorable(hit.Instance) then
			return
		end
		if hit.Instance ~= workspace.Terrain and hit.Instance.Transparency >= 0.95 then
			return
		end
		local score = -(hit.Position - ideal).Magnitude
		-- ưu tiên đúng hướng đi và hướng đang nhìn
		local ahead2 = flat(to)
		if ahead2.Magnitude > 1 then
			score = score + ahead2.Unit:Dot(dir) * 18
		end
		score = score + math.max(to.Unit:Dot(camera.CFrame.LookVector), 0) * 14
		-- giữ mục tiêu cũ nếu vẫn tốt, để vòng ngắm không nhảy loạn
		if SMART.plan and (hit.Position - SMART.plan.point).Magnitude < 10 then
			score = score + 12
		end
		-- đáy vòng đu sẽ quệt đất?
		local bottom = hit.Position.Y - to.Magnitude
		score = score - math.max(floorY + groundOffset() + 4 - bottom, 0) * 0.6
		if SMART.last and (hit.Position - SMART.last).Magnitude < 14 then
			score = score - 25
		end
		table.insert(found, { hit = hit, score = score })
	end

	-- 1) các part gần đó
	local points = {}
	local meshShots = 0
	local above = origin + Vector3.yAxis * lift - right * (webSide * 10)
	for _, part in ipairs(workspace:GetPartBoundsInRadius(origin, CFG.SEARCH_RADIUS, overlapParams)) do
		if webbable(part) and part.Size.Magnitude > 4 then
			-- mesh to thường rỗng/lõm: bắn thêm tia vào thân để trúng đúng bề mặt
			if isBig(part) and meshShots < 60 then
				local center, half = part.Position, part.Size.Y * 0.5
				for _, height in ipairs({ 0, 0.4, 0.8 }) do
					local aim = Vector3.new(center.X, math.max(center.Y + half * height, origin.Y + CFG.MIN_HEIGHT), center.Z)
					consider(webCast(origin, (aim - origin) * 1.1))
					meshShots = meshShots + 1
				end
			end
			for _, target in ipairs({ ideal, above }) do
				local point = closestPoint(part, target)
				if point.Y - origin.Y >= CFG.MIN_HEIGHT then
					table.insert(points, { point = point, d = (point - ideal).Magnitude })
				end
			end
		end
	end
	table.sort(points, function(a, b)
		return a.d < b.d
	end)
	for i = 1, math.min(#points, 30) do
		local to = points[i].point - origin
		consider(webCast(origin, to.Unit * (to.Magnitude + 3)))
	end

	-- 2) quét tia hình quạt (mesh, terrain, part quá to)
	for _, yaw in ipairs({ 0, -30, 30, -60, 60, -90, 90 }) do
		local h = CFrame.Angles(0, math.rad(yaw), 0):VectorToWorldSpace(dir)
		for _, pitch in ipairs({ 25, 45, 65 }) do
			local p = math.rad(pitch)
			consider(webCast(origin, (h * math.cos(p) + Vector3.yAxis * math.sin(p)) * CFG.SWING_WEB))
		end
	end

	table.sort(found, function(a, b)
		return a.score > b.score
	end)

	-- 3) thử trước đường cong con lắc của 8 ứng viên tốt nhất, tránh đâm tường
	local best, bestScore = nil, -math.huge
	for i = 1, math.min(#found, 8) do
		local item = found[i]
		local p = item.hit.Position
		local r = origin - p
		local low = p - Vector3.yAxis * r.Magnitude
		low = Vector3.new(low.X, math.max(low.Y, floorY + groundOffset() + 4), low.Z)
		local exit = p + Vector3.new(-r.X * 0.6, r.Y * 0.7, -r.Z * 0.6)
		local score = item.score
		for _, seg in ipairs({ { origin, low }, { low, exit } }) do
			local path = seg[2] - seg[1] -- Spherecast chỉ dò được tối đa 1024 stud
			local block = workspace:Spherecast(seg[1], 2, unitOr(path, Vector3.yAxis) * math.min(path.Magnitude, 1000), rayParams)
			if block and math.abs(block.Normal.Y) < 0.5 then
				score = score - 45
			end
		end
		if score > bestScore then
			best, bestScore = item.hit, score
		end
	end

	if best then
		return best.Position, best.Normal, best.Instance
	end
	if CFG.SKY_WEB then
		return origin + dir * 45 + Vector3.yAxis * 55
	end
	return nil
end

------------------------------------------------------------------ NGẮM TRƯỚC
SMART.plan, SMART.nextPlan = nil, 0

-- tính sẵn chỗ sẽ bắn; vòng ngắm và phát bắn dùng chung kết quả này
function SMART.refresh()
	SMART.nextPlan = os.clock() + (FX.LOW and 0.18 or 0.12)
	local from = hrp.Position
	if state == "Swing" then -- đang đu: ngắm từ chỗ sắp bay tới
		local lead = flat(swingVel) * 0.35 + Vector3.yAxis * math.max(swingVel.Y, 0) * 0.15
		if not cast(from, lead) then
			from = from + lead
		end
	end
	local point, normal, part, aimed = findAnchor(heading(), from)
	if point then
		SMART.plan = { point = point, normal = normal, part = part, aimed = aimed, time = os.clock(),
			offset = part and part.CFrame:PointToObjectSpace(point) }
	else
		SMART.plan = nil
	end
end

-- lấy mục tiêu đã ngắm nếu từ vị trí hiện tại vẫn bắn tới được
function SMART.take(dir)
	local plan = SMART.plan
	SMART.plan = nil
	if not plan or os.clock() - plan.time > 0.4 then
		return nil
	end
	local part = plan.part
	if part and not (part.Parent and SMART.anchorable(part)) then
		return nil
	end
	local point = stickPoint(part, plan.offset, plan.point)
	local to = point - hrp.Position
	local dist = to.Magnitude
	if dist < 12 or dist > CFG.SWING_WEB or to.Y < 8 or (not plan.aimed and flat(to):Dot(dir) < -8) then
		return nil
	end
	if part then
		local seen = webCast(hrp.Position, to * 1.03)
		if not seen or (seen.Position - point).Magnitude > 5 then
			return nil -- bị tường che
		end
	end
	return point, plan.normal, part
end

------------------------------------------------------------------ ĐU TƠ
local notify -- khai báo trước, định nghĩa ở phần giao diện

local function attach()
	local dir = heading() -- đu theo hướng đang di chuyển

	local point, normal, part = SMART.take(dir) -- bắn đúng chỗ vòng ngắm đang chỉ
	if not point then
		point, normal, part = findAnchor(dir)
	end
	if not point then
		nextShot = os.clock() + 0.15
		if os.clock() > nextWarn then
			nextWarn = os.clock() + 3
			notify("Không có tường/nhà đủ cao ở hướng di chuyển")
		end
		return
	end

	local vel = hrp.AssemblyLinearVelocity
	if state == "Ground" then
		vel = vel + Vector3.yAxis * (55 + math.max(camera.CFrame.LookVector.Y, 0) * 30)
	end
	SMART.last, SMART.wait = point, false
	SMART.angle = math.random(36, 50) -- mỗi nhịp buông ở một góc khác nhau
	anchor = point
	anchorPart = part
	anchorOffset = part and part.CFrame:PointToObjectSpace(point)
	ropeLen = math.max((point - hrp.Position).Magnitude, 12) -- dây vừa khít: không bị giật lúc bắn
	attachTime, attachDir, taut = os.clock(), dir, false
	webSide = -webSide
	swingVel = vel
	swingAnim = (swingAnim + math.random(0, #SWING_ANIMS - 2)) % #SWING_ANIMS + 1 -- không lặp dáng vừa dùng
	setState("Swing")
	mover.VectorVelocity = hrp.AssemblyLinearVelocity -- bắt đầu từ vận tốc đang có
	shootWeb(webSide, point, normal, part)
	SMART.nextPlan = os.clock() + 0.15
end

local function release(boost)
	local vel = state == "Swing" and swingVel or hrp.AssemblyLinearVelocity
	local extra = Vector3.zero
	if boost then
		local before = vel
		local forward = flat(vel)
		if forward.Magnitude > 1 then
			vel = vel + forward.Unit * 8
		end
		local up = (style.up or CFG.RELEASE_BOOST) + math.max(camera.CFrame.LookVector.Y, 0) * 25
		vel = vel + Vector3.yAxis * up
		vel = Vector3.new(vel.X, math.min(vel.Y, 110), vel.Z)
		if vel.Magnitude > 60 and math.random() < 0.4 then
			flipStart = os.clock()
			flipKind = math.random(1, 2) -- 1: lộn vòng, 2: xoay người
		end
		if style.flip then
			flipStart, flipKind = os.clock(), style.flip
		end
		extra, vel = vel - before, before
	end
	local web = webs[webSide]
	if web and web.shot then
		FX.spray(web.a0.WorldPosition, web.a0.WorldPosition - vel)
	end
	anchor = nil
	setState("Air")
	releaseBoost = extra
	if boost then
		FX.sound(FX.SHOOT_SOUND, hrp.Position, 0.35, 0.8)
		FX.shake = math.max(FX.shake, 0.15)
	end
	airAnim = math.random(1, #AIR_ANIMS)
	hrp.AssemblyLinearVelocity = vel
end

local function stepSwing(dt)
	dt = math.min(dt, 1 / 30)
	if anchorPart then
		if not anchorPart.Parent then -- part bị xoá thì đứt tơ
			release(false)
			return
		end
		local moved = anchorPart.CFrame:PointToWorldSpace(anchorOffset)
		if (moved - anchor).Magnitude > 150 * dt + 4 then -- part bị dịch chuyển / ném: cắt tơ
			release(false)
			nextShot = os.clock() + 0.2
			return
		end
		anchor = moved
	end
	local pos = hrp.Position
	local offset = pos - anchor
	local dist = offset.Magnitude
	if dist > CFG.SWING_WEB * 1.3 then -- bị dịch chuyển đi xa: không kéo ngược lại
		release(false)
		return
	end
	local out = unitOr(offset, -Vector3.yAxis)
	local move = worldMove()
	local look = move.Magnitude > 0.2 and move.Unit or attachDir
	local age = os.clock() - attachTime
	local web = webs[webSide]
	local stuck = not (web and web.shot) or web.shot.stuck -- tơ chưa chạm tường thì chưa kéo

	-- bị va chạm chặn lại thì lấy vận tốc thật
	local actual = hrp.AssemblyLinearVelocity
	if age > 0.1 and (actual - mover.VectorVelocity).Magnitude > 60 then
		swingVel = swingVel:Lerp(actual, 0.35)
	end
	-- 0: nhìn ngang (đu bình thường) -> 1: nhìn lên (kéo người lên)
	local climb = math.clamp((camera.CFrame.LookVector.Y - 0.12) / 0.3, 0, 1)

	-- con lắc thật: trọng lực không đổi + sức cản gió
	local gravity = workspace.Gravity * (style.g or CFG.SWING_GRAVITY)
	local vel = swingVel - Vector3.yAxis * gravity * (1 - climb) * dt
	vel = vel - vel * math.min(vel.Magnitude * CFG.AIR_DRAG * dt, 0.5)

	if age < 0.25 and flat(vel).Magnitude < 100 then
		vel = vel + look * (style.launch or CFG.LAUNCH_BOOST) * (dt / 0.25)
	end

	-- bẻ lái có quán tính: bay càng nhanh càng khó bẻ
	local h = flat(vel)
	if h.Magnitude > 3 then
		local grip = (style.turn or 2.2) / (1 + h.Magnitude / 200)
		local turned = unitOr(h.Unit:Lerp(look, math.min(dt * grip, 1)), look) * h.Magnitude
		vel = Vector3.new(turned.X, vel.Y, turned.Z)
	end
	vel = vel + (move - out * move:Dot(out)) * (style.accel or CFG.SWING_ACCEL) * 0.65 * dt
	-- nhún người ở đáy vòng đu để lấy đà
	if out.Y < -0.6 and flat(vel):Dot(look) > 0 then
		vel = vel + unitOr(vel, Vector3.zero) * CFG.PUMP * -out.Y * dt
	end

	local side = look:Cross(Vector3.yAxis)
	if style.zig then
		vel = vel + side * math.sin(age * 5) * style.zig * dt
	end
	if style.spiral then
		vel = vel + (side * math.cos(age * 6) + Vector3.yAxis * math.sin(age * 6)) * style.spiral * dt
	end
	if style.yoyo then
		vel = vel - out * math.sin(age * 8) * style.yoyo * dt
	end

	-- dây tơ: chùng thì rơi tự do, căng phựt thì đổi đà sang đường vòng cung
	local pull = Vector3.zero
	if stuck then
		if dist >= ropeLen - 0.5 then
			local away = vel:Dot(out)
			if away > 0 then
				local speed = vel.Magnitude
				local tangent = vel - out * away
				if not taut and tangent.Magnitude > 1 then
					tangent = tangent.Unit * (tangent.Magnitude + (speed - tangent.Magnitude) * 0.7)
				end
				taut = true
				vel = tangent
			end
			pull = -out * math.clamp((dist - ropeLen) * 6, 0, 30)
		elseif dist < ropeLen - 3 then
			taut = false
		end
		-- thu dây: dây ngắn lại thì quay nhanh hơn (bảo toàn mô-men)
		local reel = (style.reel or CFG.REEL) * (out.Y < -0.75 and 1.8 or 0.6)
		local shorter = math.max(12, ropeLen - reel * dt)
		if taut then
			local radial = out * vel:Dot(out)
			vel = radial + (vel - radial) * math.clamp(ropeLen / shorter, 1, 1.02)
		end
		ropeLen = shorter
	end

	-- nhìn lên: thu dây, kéo thẳng về phía điểm bám
	if climb > 0 then
		local goal = -out * CFG.CLIMB_PULL + Vector3.yAxis * 25
		vel = vel:Lerp(goal, math.min(dt * 6 * climb, 1))
		ropeLen = math.max(12, math.min(ropeLen, dist))
		pull = Vector3.zero
	end

	-- tự thu dây để chân lướt sát mặt đường mà không chạm
	local under = cast(pos + flat(vel) * 0.25, Vector3.new(0, -250, 0))
	if under and climb == 0 then
		local longest = math.max(anchor.Y - (under.Position.Y + groundOffset() + 6), 12)
		if ropeLen > longest then
			ropeLen = math.max(longest, ropeLen - 70 * dt)
		end
	end

	-- tránh tường / đất: đẩy ra từ từ
	local fv = flat(vel)
	if fv.Magnitude > 5 then
		local wall = cast(pos, fv.Unit * (4 + fv.Magnitude * 0.15))
		if wall and math.abs(wall.Normal.Y) < 0.5 then
			local into = vel:Dot(wall.Normal)
			if into < 15 then
				vel = vel + wall.Normal * (15 - into) * math.min(dt * 10, 1)
			end
		end
	end
	local clearance = groundOffset() + 4 + math.max(-vel.Y, 0) * 0.12
	if vel.Y < 25 and cast(pos, Vector3.new(0, -clearance, 0)) then
		vel = Vector3.new(vel.X, vel.Y + (30 - vel.Y) * math.min(dt * 10, 1), vel.Z)
		ropeLen = math.max(12, math.min(ropeLen, dist))
	end
	local maxSpeed = style.max or CFG.MAX_SPEED
	if vel.Magnitude > maxSpeed then
		vel = vel.Unit * maxSpeed
	end
	swingVel = vel
	mover.VectorVelocity = mover.VectorVelocity:Lerp(vel + pull, 1 - math.exp(-30 * dt))

	if climb > 0.5 then
		-- lên gần tới chỗ bám: bật lên rồi bắn sợi cao hơn
		if age > 0.15 and (dist < 14 or pos.Y > anchor.Y - 6) then
			release(true)
			nextShot = os.clock() + 0.12
		end
	elseif age > 0.4 then
		local angle = math.deg(math.acos(math.clamp(-out.Y, -1, 1)))
		local passed = flat(vel):Dot(flat(anchor - pos)) < 0
		if age > 0.5 and look:Dot(attachDir) < 0.4 then
			release(false) -- đổi hướng di chuyển: bắn sợi mới
			nextShot = os.clock() + 0.05
		elseif (passed and angle > SMART.angle and vel.Y > 0)
			or (passed and age > 0.9 and angle > 15 and vel.Y < 3)
			or angle > 80 or pos.Y > anchor.Y - 4 then
			release(true)
			nextShot = os.clock() + 0.18
			-- bay tự do tới gần đỉnh rồi mới bắn sợi kế tiếp
			SMART.wait, SMART.deadline = true, os.clock() + 0.8
		end
	end
end

local function stepAir(dt)
	local vel = hrp.AssemblyLinearVelocity
	local move = worldMove()
	if releaseBoost.Magnitude > 0.1 then
		local add = releaseBoost * math.min(dt / 0.15, 1)
		vel, releaseBoost = vel + add, releaseBoost - add
	end
	if move.Magnitude > 0.1 then
		local h = flat(vel)
		local cap = math.max(h.Magnitude, 50)
		h = h + move * CFG.AIR_CONTROL * dt
		if h.Magnitude > cap then
			h = h.Unit * cap
		end
		vel = Vector3.new(h.X, vel.Y, h.Z)
	end
	vel = Vector3.new(vel.X, math.max(vel.Y, -140), vel.Z)

	-- đỡ cú rơi: càng gần đất càng rơi chậm
	if CFG.NO_FALL_DAMAGE and vel.Y < -CFG.SAFE_LAND_SPEED then
		-- dò cả phía trước theo hướng bay (mái nhà, bậc thềm)
		local ahead = flat(vel) * 0.1
		local reach = Vector3.new(0, -(groundOffset() + 40), 0)
		local below = workspace:Raycast(hrp.Position, reach, landParams)
		local front = workspace:Raycast(hrp.Position + ahead, reach, landParams)
		local nearest
		for _, hit in pairs({ below, front }) do
			if not nearest or hit.Distance < nearest then
				nearest = hit.Distance
			end
		end
		if nearest then
			local gap = math.max(nearest - groundOffset(), 0)
			vel = Vector3.new(vel.X, math.max(vel.Y, -(CFG.SAFE_LAND_SPEED + gap * 4)), vel.Z)
		end
	end

	hrp.AssemblyLinearVelocity = vel
	if vel.Y <= 5 and workspace:Raycast(hrp.Position, Vector3.new(0, -(groundOffset() + 0.5 - vel.Y * dt), 0), landParams) then
		setState("Ground")
		startLandingRef()
	end
end

------------------------------------------------------------------ TỰ ĐU + NÉ VẬT CẢN
local hazardParams = OverlapParams.new()
hazardParams.FilterType = Enum.RaycastFilterType.Exclude

local function isHazard(part)
	if CollectionService:HasTag(part, "Nguy") or part:GetAttribute("Damage") then
		return true
	end
	local name = part.Name:lower()
	if part.Parent ~= workspace then
		name = name .. " " .. part.Parent.Name:lower()
	end
	for _, word in ipairs(CFG.HAZARD_WORDS) do
		if name:find(word, 1, true) then
			return true
		end
	end
	return false
end

local function scanHazards(center, radius)
	hazardParams.FilterDescendantsInstances = { character }
	local found = {}
	for _, part in ipairs(workspace:GetPartBoundsInRadius(center, radius, hazardParams)) do
		if isHazard(part) then
			table.insert(found, part)
		end
	end
	return found
end

local function hazardDistance(p)
	local best = math.huge
	for _, part in ipairs(autoHazards) do
		if part.Parent then
			best = math.min(best, (closestPoint(part, p) - p).Magnitude)
		end
	end
	return best
end

-- đường thẳng này có đi được không (không đụng tường, không sát vật nguy hiểm)
local function clearPath(dir, length)
	local origin = hrp.Position
	if workspace:Spherecast(origin, 2.5, dir * length, rayParams) then
		return false
	end
	local now = hazardDistance(origin)
	for d = 2, length + 2, 2 do
		local gap = hazardDistance(origin + dir * math.min(d, length))
		if gap < CFG.HAZARD_MARGIN and gap < now + 0.5 then
			return false
		end
	end
	return true
end

local function pickDirection(want, length)
	if clearPath(want, length) then
		return want
	end
	local heading = unitOr(flat(want), facing)
	local right = heading:Cross(Vector3.yAxis)
	local best, bestScore = nil, -math.huge
	for _, yaw in ipairs({ 0, -30, 30, -60, 60, -90, 90, -135, 135, 180 }) do
		local h = CFrame.Angles(0, math.rad(yaw), 0):VectorToWorldSpace(heading)
		for _, pitch in ipairs({ -30, 0, 30, 60 }) do
			local p = math.rad(pitch)
			local d = h * math.cos(p) + Vector3.yAxis * math.sin(p)
			-- ưu tiên gần hướng đích, và giữ hướng đang bay để khỏi lắc qua lại
			local score = d:Dot(want) + d:Dot(unitOr(autoVel, want)) * 0.4
			if score > bestScore and clearPath(d, length) then
				best, bestScore = d, score
			end
		end
	end
	if best then
		return best
	end
	for _, d in ipairs({ Vector3.yAxis, -heading, right, -right }) do
		if clearPath(d, 6) then
			return d
		end
	end
	return Vector3.zero
end

local function stopAuto(message)
	autoTarget = nil
	setState("Air")
	hrp.AssemblyLinearVelocity = autoVel * 0.3
	if message then
		notify(message)
	end
end

local function startAuto(screenPos)
	selecting = false
	if not mover or humanoid.Health <= 0 then
		return
	end
	local ray = camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	local hit = cast(ray.Origin, ray.Direction * 1000)
	if not hit then
		notify("Hãy chạm vào một bề mặt")
		return
	end
	local lift = hit.Normal.Y > 0.5 and groundOffset() + 1 or 3.5
	local target = hit.Position + hit.Normal * lift
	autoHazards = scanHazards(target, 12)
	if isHazard(hit.Instance) or hazardDistance(target) < 3 then
		notify("Chỗ đó gây sát thương, chọn chỗ khác")
		return
	end
	autoTarget, autoBest, autoBestAt = target, math.huge, os.clock()
	autoLiftUntil, autoTries, autoNextScan, autoNextWeb = 0, 0, 0, 0
	autoVel = hrp.AssemblyLinearVelocity
	anchor = nil
	setState("Auto")
	mover.VectorVelocity = autoVel
	notify("Đang tự đu tới...")
end

local function stepAuto(dt)
	local now = os.clock()
	local pos = hrp.Position
	local to = autoTarget - pos
	local dist = to.Magnitude
	if dist < 5 then
		stopAuto("Đã tới nơi")
		return
	end
	if now >= autoNextScan then
		autoNextScan = now + 0.15
		autoHazards = scanHazards(pos, 60)
	end

	-- kẹt lâu không lại gần được thì bay vọt lên cao rồi thử lại
	if dist < autoBest - 3 then
		autoBest, autoBestAt = dist, now
	elseif now - autoBestAt > 2.5 then
		autoTries = autoTries + 1
		if autoTries > 4 then
			stopAuto("Không tìm được đường tới đó")
			return
		end
		autoBestAt, autoLiftUntil = now, now + 0.5 + autoTries * 0.4
	end

	-- còn xa thì bay cao hơn đích một chút, tới gần mới hạ xuống
	local far = flat(to).Magnitude > 35
	local goal = far and autoTarget + Vector3.yAxis * 25 or autoTarget
	local want = unitOr(goal - pos, Vector3.yAxis)
	if now < autoLiftUntil then
		want = unitOr(Vector3.yAxis + unitOr(flat(to), facing) * 0.2, Vector3.yAxis)
	end

	local speed = math.clamp(dist * 2.5, 20, CFG.AUTO_SPEED)
	local length = math.min(math.max(speed * 0.3, 8), dist)
	local dir = pickDirection(want, length)

	-- nhấp nhô theo nhịp đu (chỉ khi đường trống)
	if far and dir == want then
		local bob = unitOr(dir + Vector3.yAxis * math.sin(now * 4) * 0.3, dir)
		if clearPath(bob, length) then
			dir = bob
		end
	end

	autoVel = autoVel:Lerp(dir * speed, 1 - math.exp(-8 * dt))
	mover.VectorVelocity = autoVel

	if far and now >= autoNextWeb then
		autoNextWeb = now + 0.7
		webSide = -webSide
		hideWebs()
		local h = unitOr(flat(autoVel), facing)
		local side = h:Cross(Vector3.yAxis) * webSide
		local hit = webCast(pos, unitOr(h + side * 0.6 + Vector3.yAxis, Vector3.yAxis) * CFG.SWING_WEB)
		if hit then
			shootWeb(webSide, hit.Position, hit.Normal, hit.Instance)
		end
	end
end

------------------------------------------------------------------ PHÓNG TƠ
local function startZip()
	if not mover or humanoid.Health <= 0 then
		return
	end
	local size = camera.ViewportSize
	local ray = camera:ViewportPointToRay(size.X / 2, size.Y / 2)
	local hit = webCast(ray.Origin + ray.Direction * math.max((hrp.Position - ray.Origin):Dot(ray.Direction), 0), ray.Direction * (CFG.ZIP_WEB + 60))
	if not hit or (hit.Position - hrp.Position).Magnitude > CFG.ZIP_WEB then
		notify("Xa quá, tơ không tới")
		return
	end
	zipNormal = hit.Normal
	zipTarget = hit.Position + hit.Normal * (hit.Normal.Y > 0.5 and 4 or 1.8)
	zipStart, zipLastDist = os.clock(), math.huge
	zipMinTime = zipStart + 0.25
	-- xa thì được bay lâu hơn (cộng vào thời điểm bắt đầu)
	zipStart = zipStart + (zipTarget - hrp.Position).Magnitude / CFG.ZIP_SPEED
	facing = unitOr(flat(zipTarget - hrp.Position), facing)
	anchor = nil
	setState("Air")
	setState("Zip")
	mover.VectorVelocity = unitOr(zipTarget - hrp.Position, facing) * CFG.ZIP_SPEED
	shootWeb(1, hit.Position, hit.Normal, hit.Instance)
	shootWeb(-1, hit.Position, nil, hit.Instance)
end

local function stepZip()
	local to = zipTarget - hrp.Position
	local d = to.Magnitude
	local age = os.clock() - zipStart -- âm khi còn đang trong quãng bay dự tính
	if d < 5 or age > 3 or (d > zipLastDist - 0.3 and os.clock() > zipMinTime) then
		if climbOn and d < 7 and math.abs(zipNormal.Y) < 0.35 then
			wallNormal = zipNormal
			setState("Climb")
		else
			setState("Air")
			hrp.AssemblyLinearVelocity = facing * 35 + Vector3.yAxis * 50
		end
		return
	end
	zipLastDist = d
	mover.VectorVelocity = to.Unit * CFG.ZIP_SPEED
end

------------------------------------------------------------------ LEO TƯỜNG
local function pushOff()
	climbBlockedUntil = os.clock() + 0.5
	setState("Air")
	hrp.AssemblyLinearVelocity = wallNormal * 50 + Vector3.yAxis * 50
end

local function tryClimb(dt)
	local move = worldMove()
	local dir
	if state == "Ground" then
		if move.Magnitude < 0.5 then
			return
		end
		dir = move.Unit
	else
		dir = unitOr(move, unitOr(flat(hrp.AssemblyLinearVelocity), facing))
	end
	local hit = cast(hrp.Position, dir * (3 + flat(hrp.AssemblyLinearVelocity).Magnitude * dt))
	if hit and math.abs(hit.Normal.Y) < 0.3 then
		wallNormal = hit.Normal
		setState("Climb")
	end
end

local function stepClimb(dt)
	if not climbOn then
		setState("Air")
		return
	end
	local hit = cast(hrp.Position, -wallNormal * 7)
	if not hit or math.abs(hit.Normal.Y) > 0.5 then
		climbBlockedUntil = os.clock() + 0.5
		setState("Air")
		hrp.AssemblyLinearVelocity = Vector3.yAxis * 55 - flat(wallNormal) * 22
		return
	end
	wallNormal = hit.Normal
	local n = wallNormal
	local up = unitOr(Vector3.yAxis - n * n.Y, Vector3.yAxis)
	local right = up:Cross(n)
	if camera.CFrame.RightVector:Dot(right) < 0 then
		right = -right
	end
	local x, y = stick()
	local move = up * y + right * x
	mover.VectorVelocity = move * CFG.CLIMB_SPEED + n * math.clamp((1.6 - hit.Distance) * 10, -30, 10)
	climbPhase = climbPhase + move.Magnitude * dt * 9
	if y < -0.3 and cast(hrp.Position, Vector3.new(0, -(groundOffset() + 0.3), 0)) then
		climbBlockedUntil = os.clock() + 0.6
		setState("Ground")
	end
end

------------------------------------------------------------------ HƯỚNG THÂN + HOẠT ẢNH
local function orient(dt)
	if state == "Ground" then
		return
	end
	local vel = hrp.AssemblyLinearVelocity
	local turnAngle = 0
	local input = worldMove()
	local want
	if (state == "Air" and input.Magnitude > 0.2) or (state == "Swing" and input.Magnitude > 0.2 and flat(vel).Magnitude < 20) then
		want = input.Unit -- quay người theo hướng đang đẩy
	elseif state ~= "Climb" and flat(vel).Magnitude > 6 then
		want = flat(vel).Unit
	end
	if want then
		-- xoay theo góc (quay đầu 180 độ vẫn mượt)
		turnAngle = math.atan2(facing:Cross(want).Y, facing:Dot(want))
		facing = CFrame.Angles(0, turnAngle * math.min(dt * 12, 1), 0):VectorToWorldSpace(facing)
	end
	bank = bank + (math.clamp(turnAngle, -0.6, 0.6) - bank) * math.min(dt * 6, 1)
	if state ~= "Swing" then
		SMART.up = Vector3.yAxis
	end
	if state == "Climb" then
		local up = unitOr(Vector3.yAxis - wallNormal * wallNormal.Y, Vector3.yAxis)
		align.CFrame = CFrame.lookAt(Vector3.zero, -wallNormal, up)
	elseif state == "Swing" then
		-- đầu hướng về điểm bám, mặt hướng theo đường bay
		-- người treo dưới tay: thân nghiêng theo dây, trễ một nhịp cho có sức nặng
		local goal = unitOr(unitOr(anchor - hrp.Position, Vector3.yAxis):Lerp(Vector3.yAxis, 0.12), Vector3.yAxis)
		SMART.up = unitOr(SMART.up:Lerp(goal, 1 - math.exp(-9 * dt)), goal)
		local up = SMART.up
		local forward = unitOr(facing - up * facing:Dot(up), facing)
		align.CFrame = CFrame.lookAt(Vector3.zero, forward, up) * CFrame.Angles(0, 0, bank)
	elseif state == "Auto" then
		local dir = unitOr(vel, facing)
		local pitch = math.asin(math.clamp(dir.Y, -0.8, 0.8))
		align.CFrame = CFrame.lookAt(Vector3.zero, facing) * CFrame.Angles(pitch, 0, bank)
	else
		local dive = 0
		if state == "Zip" then
			dive = 0.5
		elseif vel.Y < -45 and not cast(hrp.Position, Vector3.new(0, -16, 0)) then
			dive = math.min((-vel.Y - 45) / 70, 1) * 1.2
		end
		align.CFrame = CFrame.lookAt(Vector3.zero, facing) * CFrame.Angles(-dive, 0, 0)
	end
end

local applyPose
do
	local FLIP_TIME = 0.7
	local stateSince, lastState = 0, nil
	local value, speedOf = {}, {} -- lò xo cho từng góc: giá trị + vận tốc

	-- nội suy mượt (Catmull-Rom) qua 5 khung; p: -1 phía sau, 0 đáy, 1 phía trước
	local function phased(set, p)
		local x = (math.clamp(p, -1, 1) + 1) * 2 + 1
		local i = math.min(math.floor(x), 4)
		local t = x - i
		local a, b, c, d = set[math.max(i - 1, 1)], set[i], set[i + 1], set[math.min(i + 2, 5)]
		local out = {}
		for k = 1, 3 do
			out[k] = 0.5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t
				+ (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t * t * t)
		end
		return out
	end

	local function shifted(v, amount)
		return { v[1] + amount, v[2], v[3] }
	end

	-- lò xo: tay chân đi quá đà một chút rồi mới ổn định, nhìn có trọng lượng
	local function spring(key, goal, stiff, damp, dt)
		local x, v = value[key] or goal, speedOf[key] or 0
		local steps = math.max(math.ceil(dt * 120), 1)
		local h = dt / steps
		for _ = 1, steps do
			v = v + (stiff * (goal - x) - damp * v) * h
			x = x + v * h
		end
		value[key], speedOf[key] = x, v
		return x
	end

	-- xoay khớp vai để cánh tay chỉ thẳng vào đích (sợi tơ nối dài cánh tay)
	local function aimArm(joint, target)
		local base, c1
		if joint:IsA("Motor6D") then
			if not joint.Part0 then return nil end
			base, c1 = joint.Part0.CFrame * joint.C0, joint.C1
		else
			local a0, a1 = joint.Attachment0, joint.Attachment1
			if not (a0 and a1) then return nil end
			base, c1 = a0.WorldCFrame, a1.CFrame
		end
		local dir = target - base.Position
		if dir.Magnitude < 0.5 then return nil end
		local A = base.Rotation
		local down = (A * c1.Rotation:Inverse()):VectorToWorldSpace(-Vector3.yAxis)
		-- giơ tay lên trước đã, rồi mới chỉnh tới đích để khỏi bị vặn khớp
		local raise = CFrame.fromAxisAngle(hrp.CFrame.RightVector, math.rad(140))
		local from = raise:VectorToWorldSpace(down)
		local to = dir.Unit
		local axis = from:Cross(to)
		local turn = CFrame.identity
		if axis.Magnitude > 0.001 then
			turn = CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(from:Dot(to), -1, 1)))
		end
		return A:Inverse() * turn * raise * A
	end

	local function targetPose(now)
		local vel = hrp.AssemblyLinearVelocity
		local speed = vel.Magnitude
		local fast = math.clamp((speed - 30) / 120, 0, 1)
		local flutter = math.sin(now * 13) * 3 * fast -- tay chân rung theo gió
		local sway = math.sin(now * 2.2)
		local since = now - stateSince
		local rArm, lArm, rLeg, lLeg
		local lean, roll, twist, look, yaw = 0, 0, 0, 10, nil
		local aimR, aimL, focus

		if state == "Swing" or state == "Auto" then
			local web = webs[webSide]
			local shot = web and web.shot
			focus = shot and stickPoint(shot.part, shot.offset, shot.point)
			local p
			if state == "Swing" and anchor then
				local to = anchor - hrp.Position
				p = math.atan2(-to:Dot(unitOr(flat(vel), facing)), to.Y) / math.rad(55) -- góc vòng đu
			else
				p = vel.Y / 60
			end
			p = math.clamp(p, -1, 1)
			local set = SWING_ANIMS[swingAnim]
			local free, lead, back = phased(set.free, p), phased(set.lead, p), phased(set.trail, p)
			local body = phased(set.body, p)
			lean, twist = body[1], body[2]
			look = 22 - p * 8
			roll = -13 + 5 * math.abs(p)
			-- lực ly tâm: càng mạnh người càng duỗi căng, tay rảnh bung ra
			local load = 0
			if state == "Swing" and ropeLen then
				load = math.clamp(speed * speed / math.max(ropeLen, 12) / workspace.Gravity, 0, 1.4)
					* (1 - math.abs(p))
			end
			lean = lean - load * 9
			free = { free[1], free[2] + load * 8, free[3] }
			lead = { lead[1] - fast * 10, lead[2], lead[3] * (1 - load * 0.3) }
			back = { back[1] - fast * 14, back[2], back[3] * (1 - load * 0.3) }
			local twoHands = set.both and math.abs(p) < 0.35 and state == "Swing" and shot and shot.stuck
			if shot and not shot.stuck then -- vừa bắn: vươn người với theo sợi tơ
				free, twist = { -40, 35, 35 }, 28
			end
			if speed < 18 then -- treo lơ lửng
				free = { 5 + sway * 6, 18, 20 }
				lead = { 25 + sway * 8, 6, 45 }
				back = { 5 - sway * 8, 5, 25 }
				lean, twist, roll = 0, sway * 8, sway * 4
			end
			if state == "Swing" then
				if style.arms then free = style.arms end
				if style.legs then lead, back = style.legs, style.legs end
			end
			free, lead, back = shifted(free, flutter), shifted(lead, flutter * 0.6), shifted(back, -flutter * 0.6)
			local hold = { 175, 8, 8 }
			if webSide == 1 then
				rArm, lArm, rLeg, lLeg, aimR = hold, free, back, lead, focus
			else
				rArm, lArm, rLeg, lLeg, aimL = free, hold, lead, back, focus
			end
			if twoHands and speed >= 18 then
				aimR, aimL = focus, focus
			end
			twist, roll = twist * webSide, roll * webSide
		elseif state == "Zip" then
			rArm, lArm = { 172, 8, 5 }, { 172, 8, 5 }
			rLeg, lLeg = { -12 + flutter, 4, 15 }, { -30 - flutter, 6, 45 }
			lean, look = 20, 35
			if zipTarget then
				focus = zipTarget
				aimR = zipTarget + hrp.CFrame.RightVector * 1.2
				aimL = zipTarget - hrp.CFrame.RightVector * 1.2
			end
		elseif state == "Climb" then
			local c = math.sin(climbPhase) -- bò kiểu nhện: tay này đi cùng chân kia
			rArm, lArm = { 140 + 32 * c, 42, 65 - 45 * c }, { 140 - 32 * c, 42, 65 + 45 * c }
			rLeg, lLeg = { 62 - 32 * c, 55, 100 - 35 * c }, { 62 + 32 * c, 55, 100 + 35 * c }
			twist, roll, look = 10 * c, 7 * c, 30
			if speed < 3 then
				yaw = math.sin(now * 0.8) * 40 -- đứng yên thì ngó quanh
			end
		else
			local flipping = now - flipStart >= 0 and now - flipStart < FLIP_TIME
			if flipping then -- co người khi nhào lộn
				rArm, lArm = { 60, 15, 110 }, { 60, 15, 110 }
				rLeg, lLeg = { 105, 10, 135 }, { 100, 10, 130 }
				lean, look = 30, -10
			elseif since < 0.22 then -- vừa buông tơ: ưỡn người lao đi
				rArm, lArm = { -30, 35, 10 }, { -30, 35, 10 }
				rLeg, lLeg = { -20, 6, 20 }, { -35, 8, 40 }
				lean, look = -25, 25
			elseif vel.Y < -20 and cast(hrp.Position, Vector3.new(0, -18, 0)) then -- chuẩn bị đáp
				rArm, lArm = { 30, 60, 30 }, { 25, 68, 30 }
				rLeg, lLeg = { 55, 12, 60 }, { 25, 12, 45 }
				lean, look = 10, -12
			elseif vel.Y < -55 then -- rơi tự do
				rArm, lArm = { 35, 100 + flutter, 40 }, { 35, 100 - flutter, 40 }
				rLeg, lLeg = { -5 + flutter, 28, 60 }, { -15 - flutter, 28, 75 }
				lean, look = 35, 55
			else
				local v = AIR_ANIMS[airAnim]
				rArm, lArm = shifted(v[1], flutter), shifted(v[2], -flutter)
				rLeg, lLeg, lean = v[3], v[4], v[5]
			end
		end

		if not yaw then -- đầu ngó về chỗ đang bám
			yaw = 0
			if focus then
				local l = hrp.CFrame:PointToObjectSpace(focus)
				yaw = math.clamp(math.deg(math.atan2(-l.X, -l.Z)), -45, 45) * 0.6
			end
		end
		return rArm, lArm, rLeg, lLeg, lean, roll, twist, look, yaw, aimR, aimL
	end

	function applyPose(dt)
		local fast = state ~= "Ground" and hrp.AssemblyLinearVelocity.Magnitude > 55
		for _, trail in ipairs(trails) do
			trail.Enabled = fast
		end
		if state == "Ground" then
			lastState = nil
			return
		end
		local now = os.clock()
		if not lastState then
			table.clear(value)
			table.clear(speedOf)
		end
		if state ~= lastState then
			lastState, stateSince = state, now
		end
		local step = math.min(dt, 0.05)
		local rArm, lArm, rLeg, lLeg, lean, roll, twist, look, yaw, aimR, aimL = targetPose(now)

		local function limbSpring(key, v, stiff, damp)
			return spring(key .. "p", v[1], stiff, damp, step),
				spring(key .. "o", v[2], stiff, damp, step),
				math.clamp(spring(key .. "b", v[3], stiff, damp, step), 0, 145)
		end
		local rap, rao, rab = limbSpring("ra", rArm, 170, 17)
		local lap, lao, lab = limbSpring("la", lArm, 170, 17)
		local rlp, rlo, rlb = limbSpring("rl", rLeg, 105, 13) -- chân lỏng hơn, đung đưa theo sau
		local llp, llo, llb = limbSpring("ll", lLeg, 95, 12)
		lean = spring("lean", lean, 80, 15, step)
		roll = spring("roll", roll, 80, 15, step)
		twist = spring("twist", twist, 80, 15, step)
		look = spring("look", look, 110, 19, step)
		yaw = spring("yaw", yaw, 110, 19, step)

		local rad, angles = math.rad, CFrame.Angles
		local function limb(side, pitch, outward)
			if isR6 then
				return angles(rad(-outward), 0, rad(pitch * side))
			end
			return angles(rad(pitch), 0, rad(outward * side))
		end

		local rightName = isR6 and "Right Shoulder" or "RightShoulder"
		local leftName = isR6 and "Left Shoulder" or "LeftShoulder"
		local goals = { [rightName] = limb(1, rap, rao), [leftName] = limb(-1, lap, lao) }
		if isR6 then
			goals["Right Hip"] = limb(1, rlp, rlo)
			goals["Left Hip"] = limb(-1, llp, llo)
			goals.Neck = angles(rad(-look), 0, rad(yaw - twist))
		else
			goals.RightHip = limb(1, rlp, rlo)
			goals.LeftHip = limb(-1, llp, llo)
			goals.RightElbow = angles(rad(rab), 0, 0)
			goals.LeftElbow = angles(rad(lab), 0, 0)
			goals.RightKnee = angles(rad(-rlb), 0, 0)
			goals.LeftKnee = angles(rad(-llb), 0, 0)
			goals.Waist = angles(rad(-lean * 0.5), rad(twist * 0.5), 0)
			goals.Neck = angles(rad(look), rad(yaw - twist * 0.5), 0)
		end
		if aimR and joints[rightName] then
			local aimed = aimArm(joints[rightName], aimR)
			if aimed then
				goals[rightName] = aimed
				if not isR6 then goals.RightElbow = angles(rad(6), 0, 0) end
			end
		end
		if aimL and joints[leftName] then
			local aimed = aimArm(joints[leftName], aimL)
			if aimed then
				goals[leftName] = aimed
				if not isR6 then goals.LeftElbow = angles(rad(6), 0, 0) end
			end
		end

		local alpha = 1 - math.exp(-24 * dt)
		for name, goal in pairs(goals) do
			local joint = joints[name]
			if joint then
				pose[name] = (pose[name] or CFrame.identity):Lerp(goal, alpha)
				joint.Transform = pose[name]
			end
		end

		local rootName = isR6 and "RootJoint" or "Root"
		local root = joints[rootName]
		if root then
			rootPose = rootPose:Lerp(Vector3.new(rad(lean), rad(roll), rad(twist)), alpha)
			local base
			if isR6 then
				base = angles(rootPose.X, rootPose.Y, rootPose.Z)
			else
				base = angles(-rootPose.X * 0.5, rootPose.Z * 0.5, rootPose.Y)
			end
			local t = (now - flipStart) / FLIP_TIME
			if state == "Air" and t >= 0 and t < 1 then
				local turn = t * t * t * (t * (t * 6 - 15) + 10) * math.pi * 2
				if flipKind == 1 then
					base = angles(isR6 and turn or -turn, 0, 0) * base
				elseif isR6 then
					base = angles(0, 0, turn) * base
				else
					base = angles(0, turn, 0) * base
				end
			end
			-- nghiêng / xoay thân theo kiểu đu (đổi từ từ)
			local swinging = state == "Swing"
			stylePitch = stylePitch + ((swinging and rad(style.pitch or 0) or 0) - stylePitch) * math.min(dt * 8, 1)
			base = angles(isR6 and -stylePitch or stylePitch, 0, 0) * base
			if swinging and style.spin then
				local turn = (now - attachTime) * style.spin * math.pi * 2
				base = (isR6 and angles(0, 0, turn) or angles(0, turn, 0)) * base
			end
			root.Transform = base
			pose[rootName] = CFrame.identity
		end
	end
end

------------------------------------------------------------------ TIẾP ĐẤT
-- arms/legs: { trước, ngang, gập } (phải rồi trái); drop: hạ người; lean: cúi; look: ngẩng đầu
local LANDINGS = {
	hero = { time = 1.1, drop = 1.3, lean = 28, look = 25,
		arms = { { 45, 5, 15 }, { -55, 55, 20 } }, legs = { { 95, 20, 110 }, { -5, 12, 100 } } },
	spider = { time = 0.9, drop = 1.5, lean = 40, look = 40,
		arms = { { 55, 15, 20 }, { -10, 90, 40 } }, legs = { { 105, 55, 130 }, { 35, 80, 60 } } },
	crouch = { time = 0.55, drop = 0.9, lean = 22, look = 18,
		arms = { { 30, 30, 40 }, { 30, 30, 40 } }, legs = { { 70, 15, 100 }, { 60, 15, 95 } } },
	light = { time = 0.3, drop = 0.35, lean = 8, look = 5,
		arms = { { 10, 25, 25 }, { 10, 25, 25 } }, legs = { { 30, 6, 50 }, { 30, 6, 50 } } },
	roll = { time = 0.6, drop = 1.4, lean = 0, look = -20,
		arms = { { 70, 10, 110 }, { 70, 10, 110 } }, legs = { { 110, 8, 130 }, { 110, 8, 130 } } },
}

local function dust()
	local a = pin(nil, hrp.Position - Vector3.yAxis * (groundOffset() - 0.3))
	local e = emitter(a, SMOKE, 16, 2, 0.6)
	e.SpreadAngle = Vector2.new(180, 10)
	task.defer(function()
		e:Emit(24)
	end)
	Debris:AddItem(a, 1.2)
end

local function startLanding()
	local now = os.clock()
	local air = now - airSince
	airSince = 0
	if air < 0.35 then
		return
	end
	local run = flat(hrp.AssemblyLinearVelocity)
	local kind
	if run.Magnitude > 45 then
		kind = "roll"
	elseif peakFall > 70 then
		kind = math.random() < 0.5 and "hero" or "spider"
	elseif peakFall > 35 then
		kind = "crouch"
	else
		kind = "light"
	end
	landing = { info = LANDINGS[kind], kind = kind, t0 = now, dir = unitOr(run, facing), speed = math.min(run.Magnitude, 60) }
	if kind == "hero" or kind == "spider" then
		hrp.AssemblyLinearVelocity = Vector3.zero
		dust()
	end
end

startLandingRef = startLanding

local function applyLanding()
	if not landing or state ~= "Ground" then
		return
	end
	local info = landing.info
	local age = os.clock() - landing.t0
	local vy = hrp.AssemblyLinearVelocity.Y
	local walking = landing.kind ~= "roll" and age > 0.25 and humanoid.MoveDirection.Magnitude > 0.1
	local done = age >= info.time or walking or vy > 8
	local w = done and 0 or math.clamp(math.min(age / 0.07, (info.time - age) / 0.35), 0, 1)
	w = w * w * (3 - 2 * w)
	local bump = math.exp(-((age - 0.1) / 0.09) ^ 2) * (done and 0 or 1) -- nén người lúc chạm đất
	local headUp = info.look
	if landing.kind == "hero" or landing.kind == "spider" then
		headUp = -30 + (info.look + 30) * math.clamp((age - 0.25) / 0.3, 0, 1) -- cúi rồi mới ngẩng
	end

	local function set(name, goal)
		local joint = joints[name]
		if joint then
			joint.Transform = done and CFrame.identity or joint.Transform:Lerp(goal, w)
		end
	end
	local rad, angles = math.rad, CFrame.Angles
	local function limb(side, v)
		if isR6 then
			return angles(rad(-v[2]), 0, rad(v[1] * side))
		end
		return angles(rad(v[1]), 0, rad(v[2] * side))
	end
	local rArm, lArm, rLeg, lLeg = info.arms[1], info.arms[2], info.legs[1], info.legs[2]
	if isR6 then
		set("Right Shoulder", limb(1, rArm))
		set("Left Shoulder", limb(-1, lArm))
		set("Right Hip", limb(1, rLeg))
		set("Left Hip", limb(-1, lLeg))
		set("Neck", angles(rad(-headUp), 0, 0))
	else
		set("RightShoulder", limb(1, rArm))
		set("LeftShoulder", limb(-1, lArm))
		set("RightElbow", angles(rad(rArm[3]), 0, 0))
		set("LeftElbow", angles(rad(lArm[3]), 0, 0))
		set("RightHip", limb(1, rLeg))
		set("LeftHip", limb(-1, lLeg))
		set("RightKnee", angles(rad(-rLeg[3]), 0, 0))
		set("LeftKnee", angles(rad(-lLeg[3]), 0, 0))
		set("Waist", angles(rad(-info.lean * 0.4), 0, 0))
		set("Neck", angles(rad(headUp), 0, 0))
	end

	local lean = rad(info.lean + bump * 10)
	if landing.kind == "roll" then
		local t = math.min(age / info.time, 1)
		lean = t * math.pi * 2 -- lộn một vòng về trước
		if not done then
			local v = landing.dir * landing.speed * (1 - t * 0.5)
			hrp.AssemblyLinearVelocity = Vector3.new(v.X, vy, v.Z)
		end
	end
	local root = joints[isR6 and "RootJoint" or "Root"]
	if root then
		local depth = info.drop * (w + bump * 0.18)
		local down = isR6 and CFrame.new(0, 0, -depth) or CFrame.new(0, -depth, 0)
		local turn = landing.kind == "roll" and lean or lean * w
		root.Transform = done and CFrame.identity or down * angles(isR6 and turn or -turn, 0, 0)
	end
	if done then
		landing = nil
	end
end

------------------------------------------------------------------ THỬ ĐỒ (phía client)
local worn, saved = {}, {}
local outfitIndex = 0

local function remember(obj, prop)
	table.insert(saved, { obj, prop, obj[prop] })
end

local function takeOff()
	for _, obj in ipairs(worn) do
		obj:Destroy()
	end
	for i = #saved, 1, -1 do
		local s = saved[i]
		if s[1].Parent then
			s[1][s[2]] = s[3]
		end
	end
	table.clear(worn)
	table.clear(saved)
end

local function wearClothing(source, class, prop)
	local mine = character:FindFirstChildOfClass(class)
	if mine then
		remember(mine, prop)
		mine[prop] = source[prop]
	else
		local copy = source:Clone()
		copy.Parent = character
		table.insert(worn, copy)
	end
end

local function wearAccessory(source)
	local item = source:Clone()
	for _, obj in ipairs(item:GetDescendants()) do
		if obj:IsA("LuaSourceContainer") then
			obj:Destroy() -- bỏ script lạ nằm trong asset
		elseif obj:IsA("BasePart") then
			obj.Anchored, obj.CanCollide, obj.CanQuery, obj.CanTouch, obj.Massless = false, false, false, false, true
		end
	end
	local handle = item:FindFirstChild("Handle")
	if not handle then
		item:Destroy()
		return
	end
	for _, obj in ipairs(handle:GetChildren()) do
		if obj:IsA("Weld") and obj.Name == "AccessoryWeld" then
			obj:Destroy()
		end
	end
	local mine = handle:FindFirstChildOfClass("Attachment")
	local target
	if mine then
		for _, obj in ipairs(character:GetDescendants()) do
			if obj:IsA("Attachment") and obj.Name == mine.Name and obj.Parent ~= handle and obj.Parent.Parent == character then
				target = obj
				break
			end
		end
	end
	local weld = Instance.new("Weld")
	weld.Part1 = handle
	if target then
		weld.Part0, weld.C0, weld.C1 = target.Parent, target.CFrame, mine.CFrame
	else -- rig không có điểm gắn cùng tên: gắn theo vị trí trên người
		local limb = item:GetAttribute("SpiderLimb")
		local name, at = "Head", CFrame.identity
		if limb == "Right" or limb == "Left" then
			name = isR6 and (limb .. " Arm") or (limb .. "LowerArm")
			at = CFrame.new(0, isR6 and -0.7 or -0.25, 0)
		elseif limb == "Back" then
			name = isR6 and "Torso" or "UpperTorso"
			at = CFrame.new(0, 0, 0.6)
		end
		weld.Part0, weld.C0 = character:FindFirstChild(name), at
		weld.C1 = mine and mine.CFrame or CFrame.identity
	end
	weld.Parent = handle
	item.Parent = character
	table.insert(worn, item)
end

local outfitCache, loading = {}, false

local function downloadOutfit(info)
	local function create(fill)
		local ok, model = pcall(function()
			local desc = Instance.new("HumanoidDescription")
			fill(desc)
			return Players:CreateHumanoidModelFromDescription(desc, humanoid.RigType)
		end)
		return ok and model or nil, model
	end
	local folder = Instance.new("Folder")
	local missing = {}

	local clothes, err = create(function(desc)
		desc.Shirt, desc.Pants = info.shirt, info.pants
	end)
	if clothes then
		for _, obj in ipairs(clothes:GetChildren()) do
			if obj:IsA("Shirt") or obj:IsA("Pants") then
				obj.Parent = folder
			end
		end
		clothes:Destroy()
	else
		table.insert(missing, "áo quần")
		warn("SpiderMobile: lỗi áo quần: " .. tostring(err))
	end

	-- tải từng phụ kiện riêng: một món lỗi không làm mất các món khác
	local function accessory(id, limb, label)
		local fills = { function(desc) desc.HatAccessory = tostring(id) end }
		for _, kind in ipairs({ "Back", "Waist", "Shoulder", "Front", "Jacket", "Sweater" }) do
			table.insert(fills, function(desc)
				local layered = kind == "Jacket" or kind == "Sweater"
				desc:SetAccessories({ { AssetId = id, AccessoryType = Enum.AccessoryType[kind],
					IsLayered = layered, Order = layered and 1 or nil } }, true)
			end)
		end
		for _, fill in ipairs(fills) do
			local model = create(fill)
			local found = model and model:FindFirstChildWhichIsA("Accessory")
			if found then
				found:SetAttribute("SpiderLimb", limb)
				found.Parent = folder
			end
			if model then
				model:Destroy()
			end
			if found then
				return
			end
		end
		table.insert(missing, label)
		warn("SpiderMobile: không tải được " .. label .. " (ID " .. id .. ")")
	end

	accessory(info.mask, "Head", "mặt nạ")
	for _, extra in ipairs(info.extras or {}) do
		accessory(extra.id, extra.limb, extra.label)
	end
	return folder, missing
end

local function wear(index)
	takeOff()
	local info = OUTFITS[index]
	if not info then
		notify("Đã cởi đồ")
		return
	end
	local root = ReplicatedStorage:FindFirstChild("SpiderOutfits")
	local folder = root and root:FindFirstChild(info.name) or outfitCache[index]
	local missing = {}
	if not folder then
		loading = true
		notify("Đang tải đồ...")
		local char = character
		folder, missing = downloadOutfit(info)
		outfitCache[index] = #missing == 0 and folder or nil -- thiếu món thì lần sau tải lại
		loading = false
		if character ~= char then
			return
		end
	end
	if not folder then
		notify("Không tải được đồ này (xem Output)")
		return
	end
	local shirt = folder:FindFirstChildOfClass("Shirt")
	local pants = folder:FindFirstChildOfClass("Pants")
	if shirt then
		wearClothing(shirt, "Shirt", "ShirtTemplate")
	end
	if pants then
		wearClothing(pants, "Pants", "PantsTemplate")
	end
	-- ẩn nón/tóc đang đội (một lần, trước khi gắn đồ mới)
	if folder:FindFirstChildOfClass("Accessory") then
		for _, acc in ipairs(character:GetChildren()) do
			local h = acc:IsA("Accessory") and acc:FindFirstChild("Handle")
			if h then
				remember(h, "Transparency")
				h.Transparency = 1
			end
		end
	end
	for _, obj in ipairs(folder:GetChildren()) do
		if obj:IsA("Accessory") then
			wearAccessory(obj)
		end
	end
	if #missing > 0 then
		notify("Thiếu: " .. table.concat(missing, ", "))
	else
		notify("Đang mặc: " .. info.name)
	end
end

------------------------------------------------------------------ GIAO DIỆN (nhỏ gọn)
local playerGui = player:WaitForChild("PlayerGui")
local old = playerGui:FindFirstChild("SpiderMobile")
if old then
	old:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = "SpiderMobile"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui

local function round(obj, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = obj
end

local function button(text, parent, size, position, color)
	local b = Instance.new("TextButton")
	b.Text = text
	b.AnchorPoint = Vector2.new(1, 1)
	b.Size = UDim2.fromOffset(size, size)
	b.Position = position
	b.BackgroundColor3 = color
	b.BackgroundTransparency = 0.25
	b.AutoButtonColor = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = math.floor(size * 0.24)
	b.Parent = parent
	round(b, UDim.new(1, 0))
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = 0.5
	stroke.Thickness = 1.5
	stroke.Parent = b
	return b
end

-- cụm nút đặt quanh nút Nhảy
local pad = Instance.new("Frame")
pad.BackgroundTransparency = 1
pad.Size = UDim2.fromOffset(0, 0)
pad.Parent = gui
local padScale = Instance.new("UIScale")
padScale.Scale = CFG.BUTTON_SCALE
padScale.Parent = pad

local function findJumpButton()
	local touch = playerGui:FindFirstChild("TouchGui")
	local frame = touch and touch:FindFirstChild("TouchControlFrame")
	return frame and frame:FindFirstChild("JumpButton")
end

-- đặt cụm nút ngay phía trên nút Nhảy thật trên màn hình
local function layout()
	local jump = findJumpButton()
	if jump and jump.AbsoluteSize.X > 0 then
		local corner = jump.AbsolutePosition - gui.AbsolutePosition
		pad.Position = UDim2.fromOffset(corner.X + jump.AbsoluteSize.X, corner.Y - CFG.BUTTON_LIFT)
		return
	end
	-- chưa thấy nút Nhảy (PC, hoặc chưa tải xong)
	local size = camera.ViewportSize
	if math.min(size.X, size.Y) > 500 then
		pad.Position = UDim2.new(1, -50, 1, -210 - CFG.BUTTON_LIFT)
	else
		pad.Position = UDim2.new(1, -25, 1, -90 - CFG.BUTTON_LIFT)
	end
end
layout()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
	task.defer(layout)
end)

-- mọi nút đều nằm phía trên nút Nhảy (toạ độ Y âm)
local swingBtn = button("TƠ", pad, 62, UDim2.fromOffset(0, -8), RED)
local zipBtn = button("PHÓNG", pad, 46, UDim2.fromOffset(-72, -8), BLUE)
local climbBtn = button("LEO", pad, 42, UDim2.fromOffset(-10, -80), DARK)
local camBtn = button("CAM 3", pad, 42, UDim2.fromOffset(-72, -64), DARK)
local autoBtn = button("TỰ ĐU", pad, 42, UDim2.fromOffset(-72, -116), DARK)
local outfitBtn = button("ĐỒ", gui, 34, UDim2.new(1, -12, 0, 100), DARK)
local touchBtn = button("CHẠM", pad, 42, UDim2.fromOffset(-10, -132), BLUE) -- bắn tơ "dẫm" lên part

local dot = Instance.new("Frame")
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Position = UDim2.fromScale(0.5, 0.5)
dot.Size = UDim2.fromOffset(5, 5)
dot.BackgroundColor3 = Color3.new(1, 1, 1)
dot.BackgroundTransparency = 0.3
dot.BorderSizePixel = 0
dot.Parent = gui
round(dot, UDim.new(1, 0))

local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, 62)
toast.Size = UDim2.fromOffset(280, 28)
toast.BackgroundColor3 = DARK
toast.BackgroundTransparency = 0.25
toast.TextColor3 = Color3.new(1, 1, 1)
toast.Font = Enum.Font.GothamMedium
toast.TextSize = 12
toast.TextWrapped = true
toast.Visible = false
toast.Parent = gui
round(toast, UDim.new(0, 8))

local toastId = 0
function notify(text)
	toastId = toastId + 1
	local id = toastId
	toast.Text, toast.Visible = text, true
	task.delay(2.5, function()
		if id == toastId then
			toast.Visible = false
		end
	end)
end

------------------------------------------------------------------ VÒNG NGẮM
do
	local GREEN = Color3.fromRGB(70, 255, 120)
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	ring.Visible = false
	ring.Parent = gui
	round(ring, UDim.new(1, 0))
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = GREEN, 2.5
	stroke.Parent = ring

	local core = Instance.new("Frame")
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	core.Position = UDim2.fromScale(0.5, 0.5)
	core.Size = UDim2.fromOffset(8, 8)
	core.Rotation = 45
	core.BackgroundColor3 = GREEN
	core.BorderSizePixel = 0
	core.Parent = ring

	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 1, 3)
	label.Size = UDim2.fromOffset(110, 16)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Font = Enum.Font.GothamBold
	label.TextSize = 11
	label.Parent = ring

	local mark = Instance.new("Attachment")
	mark.Name = "WebAim"
	mark.Parent = workspace.Terrain
	local guide = Instance.new("Beam")
	guide.Attachment1 = mark
	guide.Width0, guide.Width1 = 0.05, 0.12
	guide.Color = ColorSequence.new(GREEN)
	guide.Transparency = NumberSequence.new(0.6)
	guide.LightInfluence = 0
	guide.FaceCamera = true
	guide.Enabled = false
	guide.Parent = workspace.Terrain

	RunService:BindToRenderStep("SpiderAim", Enum.RenderPriority.Camera.Value + 2, function()
		local plan = SMART.plan
		if not (CFG.AIM_PREVIEW and holding and plan and mover and hrp.Parent and humanoid.Health > 0
			and (state == "Ground" or state == "Air" or state == "Swing")) then
			ring.Visible, guide.Enabled = false, false
			return
		end
		local point = stickPoint(plan.part, plan.offset, plan.point)
		local size = camera.ViewportSize
		local screen, visible = camera:WorldToViewportPoint(point)
		local x, y = screen.X, screen.Y
		if not visible then -- ngoài màn hình: ghim vòng ở mép, đúng hướng
			local rel = camera.CFrame:PointToObjectSpace(point)
			local d = Vector2.new(rel.X, -rel.Y)
			if d.Magnitude < 0.01 then
				d = Vector2.new(0, 1)
			end
			local k = math.min((size.X / 2 - 40) / math.max(math.abs(d.X), 0.001),
				(size.Y / 2 - 40) / math.max(math.abs(d.Y), 0.001))
			x, y = size.X / 2 + d.X * k, size.Y / 2 + d.Y * k
		end
		-- vòng co lại dần: co hết là bắn
		local waiting = state ~= "Swing" and CFG.AIM_DELAY > 0
			and math.clamp((nextShot - os.clock()) / CFG.AIM_DELAY, 0, 1) or 0
		local diameter = 30 + 34 * waiting
		ring.Position = UDim2.fromOffset(x, y)
		ring.Size = UDim2.fromOffset(diameter, diameter)
		ring.Visible = true
		local side = -webSide -- tay sẽ bắn phát kế tiếp
		label.Text = (side == 1 and "TAY PHẢI • " or "TAY TRÁI • ") .. math.floor((point - hrp.Position).Magnitude)
		mark.WorldPosition = point
		local web = webs[side]
		guide.Attachment0 = web and web.a0
		guide.Enabled = CFG.AIM_GUIDE and web ~= nil
	end)
end

------------------------------------------------------------------ NÚT / PHÍM
local swingInput

local function setHolding(on)
	holding = on
	swingBtn.BackgroundTransparency = on and 0 or 0.25
	SMART.plan, SMART.nextPlan = nil, 0
	if on then
		nextShot = os.clock() + CFG.AIM_DELAY
		SMART.wait = false
		if state == "Auto" then
			stopAuto()
		elseif state == "Climb" then
			pushOff()
		end
	end
end

local function toggleAuto()
	if state == "Auto" then
		selecting = false
		stopAuto("Đã dừng tự đu")
		return
	end
	selecting = not selecting
	if selecting then
		notify("Chạm vào chỗ muốn đến")
	end
end

local function toggleClimb()
	climbOn = not climbOn
	climbBtn.BackgroundColor3 = climbOn and Color3.fromRGB(30, 150, 80) or DARK
end

local function nextOutfit()
	if not character or loading then
		return
	end
	outfitIndex = (outfitIndex + 1) % (#OUTFITS + 1)
	wear(outfitIndex)
end

------------------------------------------------------------------ BẢNG KIỂU ĐU
local toggleMenu
do
	local ON = Color3.fromRGB(30, 150, 80)

	local function rect(text, parent, size, position, color)
		local b = Instance.new("TextButton")
		b.Text, b.Size, b.Position = text, size, position
		b.BackgroundColor3 = color
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 13
		b.BorderSizePixel = 0
		b.Parent = parent
		round(b, UDim.new(0, 8))
		return b
	end

	local openBtn = button("KIỂU", gui, 34, UDim2.new(1, -12, 0, 140), DARK)

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.new(0, 260, 0.7, 0)
	panel.BackgroundColor3 = DARK
	panel.BackgroundTransparency = 0.1
	panel.Active = true
	panel.Visible = false
	panel.Parent = gui
	round(panel, UDim.new(0, 12))

	local closeBtn = rect("X", panel, UDim2.fromOffset(34, 34), UDim2.new(1, -42, 0, 8), RED)

	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(8, 50)
	list.Size = UDim2.new(1, -16, 1, -58)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 4
	list.CanvasSize = UDim2.fromOffset(0, math.ceil(#STYLES / 2) * 40)
	list.Parent = panel

	local choices = {}
	for i, info in ipairs(STYLES) do
		local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
		local b = rect(info.name, list, UDim2.new(0.5, -6, 0, 34), UDim2.new(col * 0.5, col * 2, 0, row * 40), i == 1 and ON or BLUE)
		choices[i] = b
		b.Activated:Connect(function()
			style = info
			for j, other in ipairs(choices) do
				other.BackgroundColor3 = j == i and ON or BLUE
			end
			panel.Visible = false
			notify("Kiểu đu: " .. info.name)
		end)
	end

	function toggleMenu()
		panel.Visible = not panel.Visible
	end

	openBtn.Activated:Connect(toggleMenu)
	closeBtn.Activated:Connect(toggleMenu)
end

------------------------------------------------------------------ CAMERA GÓC NHÌN THỨ BA
local normalMinZoom = math.min(player.CameraMinZoomDistance, 4)

local function isFirstPerson()
	return (camera.CFrame.Position - camera.Focus.Position).Magnitude < 1.5
end

local function toggleCamera()
	if isFirstPerson() then
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMaxZoomDistance = math.max(player.CameraMaxZoomDistance, 30)
		player.CameraMinZoomDistance = CFG.CAM_DISTANCE -- ép camera lùi ra
		task.delay(0.3, function()
			player.CameraMinZoomDistance = normalMinZoom -- vẫn chụm 2 ngón để zoom được
		end)
	else
		player.CameraMinZoomDistance = normalMinZoom
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	end
end

-- cập nhật vị trí nút (nút Nhảy tải trễ) và màu nút CAM
task.spawn(function()
	while gui.Parent do
		layout()
		autoBtn.BackgroundColor3 = (selecting or state == "Auto") and Color3.fromRGB(30, 150, 80) or DARK
		camBtn.BackgroundColor3 = isFirstPerson() and DARK or Color3.fromRGB(30, 150, 80)
		task.wait(0.5)
	end
end)

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1
end

swingBtn.InputBegan:Connect(function(input)
	if isPress(input) then
		swingInput = input
		setHolding(true)
	end
end)
zipBtn.Activated:Connect(startZip)
climbBtn.Activated:Connect(toggleClimb)
outfitBtn.Activated:Connect(nextOutfit)
camBtn.Activated:Connect(toggleCamera)
autoBtn.Activated:Connect(toggleAuto)

------------------------------------------------------------------ TƠ CHẠM (fire part: kích hoạt Touched của part, mình vẫn đứng yên chỗ cũ)
local webTouch
do
	local HOLD = CFG.FIRE_TIME
	local busy = false

	local function stepOn(part, point)
		local touch = part:FindFirstChildOfClass("TouchTransmitter")
		if not (part.Parent and (part.CanCollide or touch) and hrp.Parent and humanoid.Health > 0) then return end
		if state ~= "Ground" and state ~= "Air" then return end

		-- tìm mặt trên của part ngay chỗ tơ bám
		local only = RaycastParams.new()
		only.FilterType = Enum.RaycastFilterType.Include
		only.FilterDescendantsInstances = { part }
		local height = part.Size.Magnitude + 5
		local from = Vector3.new(point.X, part.Position.Y + height, point.Z)
		local top = workspace:Raycast(from, Vector3.new(0, -height * 2, 0), only)
		local spot = top and top.Position or point

		local root = hrp
		local oldCF, oldVel = root.CFrame, root.AssemblyLinearVelocity
		local oldCamType, camCF = camera.CameraType, camera.CFrame
		camera.CameraType = Enum.CameraType.Scriptable -- giữ yên camera cho đỡ giật
		camera.CFrame = camCF

		local target = CFrame.new(spot + Vector3.new(0, groundOffset() - 0.2, 0)) * oldCF.Rotation
		if not part.CanCollide then -- xu, vùng kích hoạt: đặt trùng vào giữa part cho chắc ăn
			target = CFrame.new(part.Position) * oldCF.Rotation
		end
		local start = os.clock()
		repeat
			root.CFrame = target
			root.AssemblyLinearVelocity = Vector3.new(0, -5, 0)
			RunService.Heartbeat:Wait()
		until os.clock() - start >= HOLD or not root.Parent

		if root.Parent then
			root.CFrame = oldCF
			root.AssemblyLinearVelocity = oldVel
		end
		camera.CameraType = oldCamType
		camera.CFrame = camCF
	end

	local PUSH_SPEED = 300 -- lực đẩy part (stud/giây)

	-- đẩy part không neo: chỉ tác động lên part, bỏ qua mọi thứ dính với nhân vật
	local function pushPart(part, point, direction)
		local root = part.AssemblyRootPart
		if not root or root.Anchored then return false end
		for _, other in ipairs(root:GetConnectedParts(true)) do
			local m = other:FindFirstAncestorOfClass("Model")
			if m and m:FindFirstChildOfClass("Humanoid") then return false end
		end
		local dir = (flat(direction) + Vector3.yAxis * 0.35).Unit
		root:ApplyImpulseAtPosition(dir * PUSH_SPEED * root.AssemblyMass, point)
		FX.shake = math.max(FX.shake, 0.5)
		return true
	end

	local DASH_TIME = 0.01 -- lao tới NPC

	local NPC_PUSH = 180 -- lực đẩy NPC (stud/giây)

	-- lao cả người tới sát NPC
	local function dashTo(target)
		local body = hrp
		local start = body.Position
		local to = target - start
		if to.Magnitude < 4 then return true end
		local goal = target - to.Unit * 3
		local wall = cast(start, goal - start)
		if wall and (wall.Position - target).Magnitude > 7 then
			return false -- có tường chắn, không xuyên qua
		end
		local face = flat(to).Magnitude > 0.1 and flat(to).Unit or body.CFrame.LookVector
		local t0 = os.clock()
		repeat
			local t = math.min((os.clock() - t0) / DASH_TIME, 1)
			local p = start:Lerp(goal, t * t)
			body.CFrame = CFrame.lookAt(p, p + face) * CFrame.Angles(math.rad(-35 * math.sin(math.pi * t)), 0, 0)
			body.AssemblyLinearVelocity = Vector3.zero
			RunService.Heartbeat:Wait()
		until t >= 1 or not body.Parent
		if body.Parent then
			body.CFrame = CFrame.lookAt(goal, goal + face)
			body.AssemblyLinearVelocity = face * 12
		end
		return body.Parent ~= nil
	end

	local function pushNPC(model, direction)
		local npc = model:FindFirstChildOfClass("Humanoid")
		local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
		if not (npc and root) then return false end
		if not dashTo(root.Position) then
			notify("Có vật chắn trước NPC")
			return true
		end
		local dir = (flat(direction) + Vector3.yAxis * 0.5).Unit
		FX.shake = math.max(FX.shake, 0.6)
		local remote = ReplicatedStorage:FindFirstChild("WebPushNPC")
		if remote then
			remote:FireServer(model, dir) -- server đẩy, ai cũng thấy
		elseif not root.AssemblyRootPart.Anchored then
			task.wait(0.15) -- đứng sát một chút cho máy mình nhận quyền vật lý NPC
			if not (root.Parent and npc.Parent) then return true end
			npc:ChangeState(Enum.HumanoidStateType.Physics)
			root.AssemblyLinearVelocity = dir * NPC_PUSH
			task.delay(1.2, function()
				if npc.Parent and npc.Health > 0 then
					npc:ChangeState(Enum.HumanoidStateType.GettingUp)
				end
			end)
		end
		return true
	end

	local FIRE = {}

	function FIRE.touchable(part) -- part có script đang nghe Touched
		return part:FindFirstChildOfClass("TouchTransmitter") ~= nil
	end

	-- tia của nút CHẠM: bắt được cả part không va chạm nhưng có Touched (xu, vùng kích hoạt)
	function FIRE.cast(origin, direction)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character, camera }
		local raw = workspace:Raycast(origin, direction, params)
		local part = raw and raw.Instance
		if part and part ~= workspace.Terrain and part.Transparency < 0.95 and FIRE.touchable(part) then
			return raw
		end
		return webCast(origin, direction)
	end

	function FIRE.ready()
		return hrp.Parent and humanoid.Health > 0 and (state == "Ground" or state == "Air") -- không làm đứt tơ đang đu
	end

	function FIRE.run(web, hit, direction)
		shootWeb(1, hit.Position, hit.Normal, hit.Instance)
		local shot = web.shot
		-- chờ đầu tơ đập vào đích
		local limit = os.clock() + shot.travel + 0.1
		repeat
			RunService.Heartbeat:Wait()
		until shot.stuck or os.clock() > limit
		if web.shot ~= shot or not FIRE.ready() then return end

		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		if model and Players:GetPlayerFromCharacter(model) then
			local remote = ReplicatedStorage:FindFirstChild("WebHit")
			if remote then
				remote:FireServer(model) -- server lo phần người chơi
			else
				notify("Chưa có Script server WebHit")
			end
		elseif model and model:FindFirstChildOfClass("Humanoid") then
			pushNPC(model, direction)
		elseif CFG.TOUCH_PUSH and not FIRE.touchable(hit.Instance)
			and pushPart(hit.Instance, hit.Position, direction) then
			-- đồ chưa neo, không có Touched: đẩy đi
		else
			stepOn(hit.Instance, hit.Position) -- fire part
		end
		if web.shot == shot then
			dropWeb(web)
		end
	end

	function webTouch()
		if busy or not mover or not FIRE.ready() then return end

		local size = camera.ViewportSize
		local ray = camera:ViewportPointToRay(size.X / 2, size.Y / 2)
		local skip = math.max((hrp.Position - ray.Origin):Dot(ray.Direction), 0)
		local hit = FIRE.cast(ray.Origin + ray.Direction * skip, ray.Direction * CFG.FIRE_WEB)
		local web = webs[1]
		if not hit or not web or hit.Instance == workspace.Terrain then
			notify("Không có part ở chấm giữa")
			return
		end

		busy = true
		local ok, err = pcall(FIRE.run, web, hit, ray.Direction)
		if not ok then
			warn("SpiderMobile CHẠM: " .. tostring(err))
		end
		task.wait(0.2)
		busy = false
	end
end
touchBtn.Activated:Connect(webTouch)

-- điện thoại: chạm vào thế giới để chọn đích
UserInputService.TouchTapInWorld:Connect(function(position, processedByUI)
	if selecting and not processedByUI then
		startAuto(position)
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if selecting and input.UserInputType == Enum.UserInputType.MouseButton1 then
		startAuto(UserInputService:GetMouseLocation())
	elseif input.KeyCode == Enum.KeyCode.K then
		toggleMenu()
	elseif input.KeyCode == Enum.KeyCode.T then
		toggleAuto()
	elseif input.KeyCode == Enum.KeyCode.E then
		setHolding(true)
	elseif input.KeyCode == Enum.KeyCode.Q then
		startZip()
	elseif input.KeyCode == Enum.KeyCode.F then
		toggleClimb()
	elseif input.KeyCode == Enum.KeyCode.G then
		nextOutfit()
	elseif input.KeyCode == Enum.KeyCode.V then
		toggleCamera()
	elseif input.KeyCode == Enum.KeyCode.R then
		webTouch()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input == swingInput then
		swingInput = nil
		setHolding(false)
	elseif input.KeyCode == Enum.KeyCode.E then
		setHolding(false)
	end
end)

UserInputService.JumpRequest:Connect(function()
	if state == "Climb" then
		pushOff()
	elseif state == "Auto" then
		stopAuto("Đã dừng tự đu")
	end
end)

------------------------------------------------------------------ NHÂN VẬT
local function setup(char)
	mover = nil
	clearWebs()
	table.clear(joints)
	table.clear(pose)
	table.clear(trails)
	table.clear(worn)
	table.clear(saved)
	state, anchor = "Ground", nil
	SMART.plan, SMART.last = nil, nil
	selecting, autoTarget = false, nil
	releaseBoost = Vector3.zero
	stylePitch = 0
	landing, airSince, peakFall = nil, 0, 0
	bank = 0
	rootPose = Vector3.zero

	character = char
	humanoid = char:WaitForChild("Humanoid")
	hrp = char:WaitForChild("HumanoidRootPart")
	isR6 = humanoid.RigType == Enum.HumanoidRigType.R6
	rayParams.FilterDescendantsInstances = { char }
	landParams.FilterDescendantsInstances = { char }
	overlapParams.FilterDescendantsInstances = { char }
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

	local function register(obj)
		if obj:IsA("Motor6D") or obj:IsA("AnimationConstraint") then
			joints[obj.Name] = obj
		end
	end
	for _, obj in ipairs(char:GetDescendants()) do
		register(obj)
	end
	char.DescendantAdded:Connect(register)

	webs[1] = makeWeb(char:WaitForChild(isR6 and "Right Arm" or "RightHand"))
	webs[-1] = makeWeb(char:WaitForChild(isR6 and "Left Arm" or "LeftHand"))

	local limbs = isR6 and { "Right Arm", "Left Arm", "Right Leg", "Left Leg" }
		or { "RightHand", "LeftHand", "RightFoot", "LeftFoot" }
	for _, name in ipairs(limbs) do
		makeTrail(char:WaitForChild(name))
	end

	local att = Instance.new("Attachment")
	att.Name = "SpiderRoot"
	att.Parent = hrp
	align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.MaxTorque = 1e9
	align.Responsiveness = 25
	align.Enabled = false
	align.Parent = hrp
	local velocity = Instance.new("LinearVelocity")
	velocity.Attachment0 = att
	velocity.MaxForce = 1e9
	velocity.Enabled = false
	velocity.Parent = hrp

	humanoid.Died:Connect(function()
		holding, anchor, state = false, nil, "Ground"
		align.Enabled, velocity.Enabled = false, false
		hideWebs()
	end)

	mover = velocity -- gán cuối: báo hiệu đã sẵn sàng

	if outfitIndex > 0 then
		task.delay(1, function()
			if character == char then
				wear(outfitIndex)
			end
		end)
	end
end

player.CharacterAdded:Connect(setup)
if player.Character then
	task.spawn(setup, player.Character)
end

------------------------------------------------------------------ VÒNG LẶP
RunService.PreSimulation:Connect(function(dt)
	if not mover or not hrp.Parent or humanoid.Health <= 0 then
		return
	end
	local now = os.clock()
	-- đi bộ / nhảy xuống từ chỗ cao mà không dùng tơ cũng được đỡ
	if CFG.NO_FALL_DAMAGE and state == "Ground" and not humanoid.Sit
		and hrp.AssemblyLinearVelocity.Y < -CFG.FALL_CATCH_SPEED then
		setState("Air")
	end
	if holding and CFG.AIM_PREVIEW and now >= SMART.nextPlan
		and (state == "Ground" or state == "Air" or state == "Swing") then
		SMART.refresh()
	end
	if holding and (state == "Ground" or state == "Air") and now >= nextShot then
		if SMART.wait and state == "Air" then
			local v = hrp.AssemblyLinearVelocity
			local low = cast(hrp.Position, Vector3.new(0, -(14 + math.max(-v.Y, 0) * 0.35), 0))
			if v.Y < 8 or now >= SMART.deadline or low then
				SMART.wait = false
			end
		else
			SMART.wait = false
		end
		if not SMART.wait then
			attach()
		end
	end
	if climbOn and (state == "Ground" or state == "Air") and now >= climbBlockedUntil then
		tryClimb(dt)
	end

	if state == "Swing" then
		if holding then
			stepSwing(dt)
		else
			release(true)
		end
	elseif state == "Air" then
		stepAir(dt)
	elseif state == "Zip" then
		stepZip()
	elseif state == "Climb" then
		stepClimb(dt)
	elseif state == "Auto" then
		stepAuto(dt)
	end

	if state ~= "Ground" then
		peakFall = math.max(peakFall, -hrp.AssemblyLinearVelocity.Y)
	end

	orient(dt)
	applyPose(dt)
	applyLanding()
end)

RunService.RenderStepped:Connect(function(dt)
	updateWebs(dt)
	local goal = baseFov
	if mover and hrp.Parent and state ~= "Ground" then
		goal = baseFov + math.clamp((hrp.AssemblyLinearVelocity.Magnitude - 50) / 100, 0, 1) * 22
	end
	fovKick = fovKick * math.exp(-dt * 8) -- giật nhẹ khi bắn tơ
	camera.FieldOfView = camera.FieldOfView + (goal + fovKick - camera.FieldOfView) * math.min(dt * 6, 1)

	-- chấm giữa màn hình: xanh = ngắm trúng chỗ bám được
	if os.clock() >= nextAimCheck then
		nextAimCheck = os.clock() + 0.1
		local ok = mover ~= nil and hrp.Parent ~= nil and aimHit() ~= nil
		dot.BackgroundColor3 = ok and Color3.fromRGB(70, 255, 120) or Color3.new(1, 1, 1)
		dot.Size = ok and UDim2.fromOffset(10, 10) or UDim2.fromOffset(5, 5)
	end
end)

------------------------------------------------------------------ VFX KHI ĐU (gió, nhoè, rung camera)
do
	local box = Instance.new("Part")
	box.Name = "SpiderWind"
	box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch = true, false, false, false
	box.CastShadow = false
	box.Transparency = 1
	box.Size = Vector3.new(24, 16, 2)
	box.Parent = camera

	local wind = emitter(box, SMOKE, 80, 0.35, 0.3)
	wind.Size = NumberSequence.new(0.35)
	wind.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.4, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	wind.EmissionDirection = Enum.NormalId.Front
	wind.SpreadAngle = Vector2.zero
	wind.Orientation = Enum.ParticleOrientation.VelocityParallel
	wind.Squash = NumberSequence.new(3)
	wind.Enabled = true

	local sound = Instance.new("Sound")
	sound.SoundId = FX.WIND_SOUND
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = camera
	sound:Play()

	local blur = Instance.new("BlurEffect")
	blur.Size = 0
	blur.Parent = camera

	local roll = 0
	RunService:BindToRenderStep("SpiderFx", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local flying = mover ~= nil and hrp.Parent ~= nil and state ~= "Ground" and state ~= "Climb"
		local velocity = flying and hrp.AssemblyLinearVelocity or Vector3.zero
		local speed = velocity.Magnitude
		local fast = math.clamp((speed - 55) / 110, 0, 1)

		wind.Rate = fast * (FX.LOW and 60 or 130)
		if speed > 1 then
			local dir = velocity.Unit
			local from = hrp.Position + dir * 22
			box.CFrame = CFrame.lookAt(from, from - dir)
			wind.Speed = NumberRange.new(speed * 0.6, speed)
		end

		local ease = math.min(dt * 5, 1)
		sound.Volume = sound.Volume + (fast * 1.2 - sound.Volume) * ease
		sound.PlaybackSpeed = 0.8 + fast * 0.7
		blur.Size = FX.BLUR and math.max(fast - 0.3, 0) * 5 or 0

		FX.shake = FX.shake * math.exp(-dt * 9)
		if not FX.SHAKE or camera.CameraType ~= Enum.CameraType.Custom then
			return
		end
		local goal = 0
		if flying then
			goal = bank * 0.14
			if state == "Swing" then
				goal = goal - webSide * 0.03
			end
		end
		roll = roll + (goal - roll) * ease
		local power = FX.shake + math.max(fast - 0.6, 0) * 0.12
		local t = os.clock() * 28
		camera.CFrame = camera.CFrame
			* CFrame.new(math.noise(t, 0) * power, math.noise(0, t) * power, 0)
			* CFrame.Angles(0, 0, roll)
	end)
end

------------------------------------------------------------------ CHỐNG BỊ PHÁ
do
	local MAX_SPIN = 40      -- xoay nhanh hơn mức này là đang bị fling
	local MAX_SPEED = 450    -- nhanh hơn mức này là bất thường (đu tơ không tới)
	local DANGER_SPEED = 80  -- part không neo bay nhanh hơn mức này thì cho xuyên qua
	local DANGER_RADIUS = 30
	local ghosted = {}       -- part đã tắt va chạm tạm thời -> thời điểm bật lại
	local safe

	local near = OverlapParams.new()
	near.FilterType = Enum.RaycastFilterType.Exclude

	RunService.Stepped:Connect(function()
		if not (hrp and hrp.Parent) then return end
		-- 1) người khác không húc/fling được mình
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player and other.Character then
				for _, p in ipairs(other.Character:GetDescendants()) do
					if p:IsA("BasePart") then p.CanCollide = false end
				end
			end
		end
		-- 2) part bị ném vào mình thì xuyên qua
		local now = os.clock()
		near.FilterDescendantsInstances = { character }
		for _, p in ipairs(workspace:GetPartBoundsInRadius(hrp.Position, DANGER_RADIUS, near)) do
			if not p.Anchored and p.CanCollide and p.AssemblyLinearVelocity.Magnitude > DANGER_SPEED then
				local model = p:FindFirstAncestorOfClass("Model")
				if not (model and model:FindFirstChildOfClass("Humanoid")) then
					ghosted[p] = now + 1
					p.CanCollide = false
				end
			end
		end
		for p, untilTime in pairs(ghosted) do
			if now > untilTime or not p.Parent then
				if p.Parent then p.CanCollide = true end
				ghosted[p] = nil
			end
		end
	end)

	-- 3) lỡ vẫn bị fling thì kéo về chỗ an toàn
	RunService.Heartbeat:Connect(function()
		if not (hrp and hrp.Parent) then safe = nil return end
		local spin = hrp.AssemblyAngularVelocity.Magnitude
		local speed = hrp.AssemblyLinearVelocity.Magnitude
		if spin > MAX_SPIN or speed > MAX_SPEED then
			hrp.AssemblyAngularVelocity = Vector3.zero
			hrp.AssemblyLinearVelocity = Vector3.zero
			if safe and safe.root == hrp then hrp.CFrame = safe.cf end
		elseif speed < 150 then
			safe = { root = hrp, cf = hrp.CFrame }
		end
	end)
end
