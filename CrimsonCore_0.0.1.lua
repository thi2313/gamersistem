--[[
    CRIMSON CORE // CLIENT TOOLKIT
    Version: 0.0.1

    Single-file build using the classic Rayfield interface.
    To use as a remote script, host THIS file at a raw HTTPS URL and run:
        loadstring(game:HttpGet("YOUR_RAW_URL"))()

    Universal client build.
]]

local RunService = game:GetService("RunService")

--========================================================
-- SERVICES
--========================================================
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Stats = game:GetService("Stats")
local LocalPlayer = Players.LocalPlayer

if not LocalPlayer then
    warn("[CrimsonCore] LocalPlayer is unavailable.")
    return
end

--========================================================
-- RAYFIELD BOOTSTRAP
--========================================================
local RAYFIELD_URL = "https://sirius.menu/rayfield"
local Rayfield

local rayfieldOK, rayfieldResult = pcall(function()
    local source = game:HttpGet(RAYFIELD_URL)
    assert(type(source) == "string" and #source > 0, "Rayfield source was empty")
    return loadstring(source)()
end)

if not rayfieldOK then
    error("[CrimsonCore] Rayfield failed to load: " .. tostring(rayfieldResult), 0)
end

if type(rayfieldResult) ~= "table" or type(rayfieldResult.CreateWindow) ~= "function" then
    error("[CrimsonCore] Rayfield loaded but returned an invalid library.", 0)
end

Rayfield = rayfieldResult

--========================================================
-- CONSTANTS / STATE
--========================================================
local VERSION = "0.0.1"
local RED = Color3.fromRGB(224, 35, 51)
local RED_BRIGHT = Color3.fromRGB(255, 61, 75)
local RED_DARK = Color3.fromRGB(91, 13, 23)
local BLACK = Color3.fromRGB(9, 9, 12)
local PANEL = Color3.fromRGB(17, 16, 20)
local PANEL_ALT = Color3.fromRGB(25, 21, 26)
local TEXT = Color3.fromRGB(245, 239, 241)
local MUTED = Color3.fromRGB(158, 145, 151)

local Theme = {
    TextColor = TEXT,
    Background = BLACK,
    Topbar = Color3.fromRGB(20, 11, 15),
    Shadow = Color3.fromRGB(0, 0, 0),
    NotificationBackground = PANEL,
    NotificationActionsBackground = PANEL_ALT,
    TabBackground = Color3.fromRGB(16, 14, 18),
    TabStroke = Color3.fromRGB(63, 30, 39),
    TabBackgroundSelected = Color3.fromRGB(82, 17, 29),
    TabTextColor = MUTED,
    SelectedTabTextColor = TEXT,
    ElementBackground = PANEL,
    ElementBackgroundHover = Color3.fromRGB(37, 23, 29),
    SecondaryElementBackground = Color3.fromRGB(13, 12, 16),
    ElementStroke = Color3.fromRGB(69, 31, 42),
    SecondaryElementStroke = Color3.fromRGB(49, 25, 33),
    SliderBackground = Color3.fromRGB(54, 25, 34),
    SliderProgress = RED,
    SliderStroke = RED_BRIGHT,
    ToggleBackground = Color3.fromRGB(30, 21, 26),
    ToggleEnabled = RED,
    ToggleDisabled = Color3.fromRGB(66, 59, 63),
    ToggleEnabledStroke = RED_BRIGHT,
    ToggleDisabledStroke = Color3.fromRGB(91, 78, 84),
    ToggleEnabledOuterStroke = RED_DARK,
    ToggleDisabledOuterStroke = Color3.fromRGB(42, 38, 41),
    DropdownSelected = Color3.fromRGB(65, 19, 30),
    DropdownUnselected = Color3.fromRGB(18, 15, 19),
    InputBackground = Color3.fromRGB(14, 12, 16),
    InputStroke = Color3.fromRGB(75, 33, 45),
    PlaceholderColor = MUTED,
}

local Character, Humanoid, HRP
local originalCharacterValues
local originalLighting = {
    Brightness = Lighting.Brightness,
    ClockTime = Lighting.ClockTime,
    FogEnd = Lighting.FogEnd,
    GlobalShadows = Lighting.GlobalShadows,
    Ambient = Lighting.Ambient,
    OutdoorAmbient = Lighting.OutdoorAmbient,
}
local originalGravity = workspace.Gravity
local originalFOV = workspace.CurrentCamera and workspace.CurrentCamera.FieldOfView or 70

local walkSpeed = 16
local jumpPower = 50
local flightSpeed = 55
local customGravity = originalGravity
local customFOV = originalFOV
local speedOverride = false
local jumpOverride = false
local flightEnabled = false
local flying = false
local infiniteJumpEnabled = false
local noclipEnabled = false
local fullbrightEnabled = false
local customGravityEnabled = false
local spectating = false
local selectedPlayer
local selectedWaypoint
local previousPosition
local waypoints = {}
local noclipOriginal = {}
local connections = {}
local flightObjects = {}
local flightConnection
local jumpConnection
local noclipAddedConnection
local unloaded = false
local fpsFrames = 0
local fpsValue = 0

local function track(connection)
    table.insert(connections, connection)
    return connection
end

local function notify(title, content, duration, image)
    pcall(function()
        Rayfield:Notify({
            Title = title or "CRIMSON CORE",
            Content = content or "Done.",
            Duration = duration or 3,
            Image = image or "check",
        })
    end)
end

local function currentCharacter()
    if not Character or not Character.Parent then
        return nil
    end
    return Character
end

local function restoreNoclip()
    for part, previous in pairs(noclipOriginal) do
        if part and part.Parent and part:IsA("BasePart") then
            part.CanCollide = previous
        end
    end
    table.clear(noclipOriginal)
end

local function applyNoclipPart(part)
    if not noclipEnabled or not part or not part:IsA("BasePart") then
        return
    end
    if noclipOriginal[part] == nil then
        noclipOriginal[part] = part.CanCollide
    end
    part.CanCollide = false
end

local function setNoclip(enabled)
    noclipEnabled = enabled == true
    if noclipAddedConnection then
        noclipAddedConnection:Disconnect()
        noclipAddedConnection = nil
    end

    if noclipEnabled then
        local character = currentCharacter()
        if not character then
            notify("NOCLIP", "Character is not ready.", 3, "alert-circle")
            return
        end
        for _, object in ipairs(character:GetDescendants()) do
            applyNoclipPart(object)
        end
        noclipAddedConnection = character.DescendantAdded:Connect(applyNoclipPart)
        notify("NOCLIP", "Enabled for your local test character.", 3, "footprints")
    else
        restoreNoclip()
        notify("NOCLIP", "Collision settings restored.", 2, "shield-check")
    end
end

local function stopFlight()
    flying = false
    if flightConnection then
        flightConnection:Disconnect()
        flightConnection = nil
    end
    for _, object in ipairs(flightObjects) do
        if object and object.Parent then
            object:Destroy()
        end
    end
    table.clear(flightObjects)
    if Humanoid and Humanoid.Parent then
        Humanoid.PlatformStand = false
        Humanoid.AutoRotate = true
        pcall(function()
            Humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
        end)
    end
end

local function startFlight()
    if flying or not flightEnabled or not HRP or not HRP.Parent or not Humanoid or not Humanoid.Parent then
        return
    end

    stopFlight()
    flying = true
    Humanoid.AutoRotate = false
    Humanoid.PlatformStand = true

    local bodyVelocity = Instance.new("BodyVelocity")
    bodyVelocity.Name = "CrimsonCore_FlightVelocity"
    bodyVelocity.MaxForce = Vector3.new(1e9, 1e9, 1e9)
    bodyVelocity.P = 12500
    bodyVelocity.Velocity = Vector3.zero
    bodyVelocity.Parent = HRP

    local bodyGyro = Instance.new("BodyGyro")
    bodyGyro.Name = "CrimsonCore_FlightGyro"
    bodyGyro.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
    bodyGyro.P = 15000
    bodyGyro.D = 800
    bodyGyro.CFrame = HRP.CFrame
    bodyGyro.Parent = HRP

    table.insert(flightObjects, bodyVelocity)
    table.insert(flightObjects, bodyGyro)

    local flightCharacter = Character
    local flightRoot = HRP
    local flightHumanoid = Humanoid

    flightConnection = RunService.RenderStepped:Connect(function()
        if unloaded or not flightEnabled or Character ~= flightCharacter or HRP ~= flightRoot
            or not flightRoot.Parent or not flightHumanoid.Parent then
            stopFlight()
            return
        end

        local camera = workspace.CurrentCamera
        if not camera then
            bodyVelocity.Velocity = Vector3.zero
            return
        end

        local look = camera.CFrame.LookVector
        local right = camera.CFrame.RightVector
        local forward = Vector3.new(look.X, 0, look.Z)
        local strafe = Vector3.new(right.X, 0, right.Z)
        if forward.Magnitude > 0.001 then forward = forward.Unit end
        if strafe.Magnitude > 0.001 then strafe = strafe.Unit end

        local direction = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then direction += forward end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then direction -= forward end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then direction -= strafe end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then direction += strafe end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then direction += Vector3.yAxis end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then direction -= Vector3.yAxis end

        bodyVelocity.Velocity = direction.Magnitude > 0 and direction.Unit * flightSpeed or Vector3.zero
        if forward.Magnitude > 0.001 then
            bodyGyro.CFrame = CFrame.lookAt(flightRoot.Position, flightRoot.Position + forward, Vector3.yAxis)
        end
    end)
end

local function setFullbright(enabled)
    fullbrightEnabled = enabled == true
    if fullbrightEnabled then
        Lighting.Brightness = 3
        Lighting.ClockTime = 14
        Lighting.FogEnd = 100000
        Lighting.GlobalShadows = false
        Lighting.Ambient = Color3.fromRGB(190, 190, 190)
        Lighting.OutdoorAmbient = Color3.fromRGB(190, 190, 190)
    else
        for property, value in pairs(originalLighting) do
            Lighting[property] = value
        end
    end
end

local function setCustomGravity(enabled)
    customGravityEnabled = enabled == true
    workspace.Gravity = customGravityEnabled and customGravity or originalGravity
end

local function updateCharacter(character)
    stopFlight()
    if noclipAddedConnection then
        noclipAddedConnection:Disconnect()
        noclipAddedConnection = nil
    end
    restoreNoclip()
    Character, Humanoid, HRP = character, nil, nil

    task.spawn(function()
        local newHumanoid = character:WaitForChild("Humanoid", 10)
        local newRoot = character:WaitForChild("HumanoidRootPart", 10)
        if unloaded or not newHumanoid or not newRoot or LocalPlayer.Character ~= character then
            return
        end

        Character, Humanoid, HRP = character, newHumanoid, newRoot
        originalCharacterValues = {
            WalkSpeed = newHumanoid.WalkSpeed,
            UseJumpPower = newHumanoid.UseJumpPower,
            JumpPower = newHumanoid.JumpPower,
            HipHeight = newHumanoid.HipHeight,
        }

        if speedOverride then newHumanoid.WalkSpeed = walkSpeed end
        if jumpOverride then
            newHumanoid.UseJumpPower = true
            newHumanoid.JumpPower = jumpPower
        end
        if noclipEnabled then setNoclip(true) end
        if flightEnabled then startFlight() end
        if spectating and workspace.CurrentCamera then
            workspace.CurrentCamera.CameraSubject = newHumanoid
        end
    end)
end

if LocalPlayer.Character then
    updateCharacter(LocalPlayer.Character)
end
track(LocalPlayer.CharacterAdded:Connect(updateCharacter))

--========================================================
-- WINDOW / THEME
--========================================================
local Window = Rayfield:CreateWindow({
    Name = "CRIMSON CORE  //  CLIENT TOOLKIT",
    Icon = "flame",
    LoadingTitle = "CRIMSON CORE",
    LoadingSubtitle = "Developer Suite  •  v" .. VERSION,
    ShowText = "CRIMSON CORE",
    ToggleUIKeybind = "K",
    Theme = Theme,
    DisableRayfieldPrompts = true,
    DisableBuildWarnings = true,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "CrimsonCore",
        FileName = "Settings_0_0_1",
    },
    KeySystem = false,
})

local DashboardTab = Window:CreateTab("Dashboard", "layout-dashboard")
local MovementTab = Window:CreateTab("Movement", "move")
local WorldTab = Window:CreateTab("World & Camera", "sun")
local WaypointsTab = Window:CreateTab("Waypoints", "map-pin")
local InspectorTab = Window:CreateTab("Player Inspector", "users")
local SettingsTab = Window:CreateTab("Settings", "settings-2")

--========================================================
-- DASHBOARD
--========================================================
DashboardTab:CreateParagraph({
    Title = "CRIMSON CORE  /  SYSTEM OVERVIEW",
    Content = "A compact client toolkit for authorized testing in your own Roblox experience.\nRightShift toggles the interface.",
})
DashboardTab:CreateSection("LIVE TELEMETRY")
local FPSLabel = DashboardTab:CreateLabel("FPS  •  --", "activity")
local PingLabel = DashboardTab:CreateLabel("Ping  •  -- ms", "wifi")
local PlayerCountLabel = DashboardTab:CreateLabel("Players  •  --", "users")
local HealthLabel = DashboardTab:CreateLabel("Health  •  -- / --", "heart")
local PositionLabel = DashboardTab:CreateLabel("Position  •  --", "map-pin")
local CharacterLabel = DashboardTab:CreateLabel("Character  •  Synchronizing...", "user-round")
DashboardTab:CreateSection("SESSION")
DashboardTab:CreateParagraph({
    Title = "BUILD INFORMATION",
    Content = "Version: " .. VERSION
        .. "\nPlayer: " .. LocalPlayer.Name
        .. "\nInterface: Rayfield",
})
DashboardTab:CreateButton({
    Name = "Re-synchronize character",
    Callback = function()
        if LocalPlayer.Character then
            updateCharacter(LocalPlayer.Character)
            notify("SYSTEM", "Character synchronization requested.", 2, "refresh-cw")
        else
            notify("SYSTEM", "Character is not available.", 3, "alert-circle")
        end
    end,
})
DashboardTab:CreateButton({
    Name = "Reset local character",
    Callback = function()
        if Humanoid and Humanoid.Health > 0 then
            Humanoid.Health = 0
        end
    end,
})

--========================================================
-- MOVEMENT
--========================================================
MovementTab:CreateParagraph({
    Title = "MOVEMENT LAB",
    Content = "Movement controls for your own character during authorized testing. Flight controls: WASD, Space and Left Ctrl.",
})
MovementTab:CreateSection("CHARACTER MOVEMENT")
MovementTab:CreateSlider({
    Name = "WalkSpeed",
    Range = {8, 100},
    Increment = 1,
    Suffix = " studs/s",
    CurrentValue = walkSpeed,
    Flag = "CC_WalkSpeed",
    Callback = function(value)
        walkSpeed = value
        speedOverride = true
        if Humanoid then Humanoid.WalkSpeed = value end
    end,
})
MovementTab:CreateSlider({
    Name = "JumpPower",
    Range = {0, 180},
    Increment = 1,
    Suffix = " JP",
    CurrentValue = jumpPower,
    Flag = "CC_JumpPower",
    Callback = function(value)
        jumpPower = value
        jumpOverride = true
        if Humanoid then
            Humanoid.UseJumpPower = true
            Humanoid.JumpPower = value
        end
    end,
})
MovementTab:CreateToggle({
    Name = "Flight",
    CurrentValue = false,
    Flag = "CC_Flight",
    Callback = function(enabled)
        flightEnabled = enabled
        if enabled then
            startFlight()
            if not flying then notify("FLIGHT", "Wait until your character is ready.", 3, "alert-circle") end
        else
            stopFlight()
        end
    end,
})
MovementTab:CreateSlider({
    Name = "Flight Speed",
    Range = {10, 250},
    Increment = 5,
    Suffix = " SPD",
    CurrentValue = flightSpeed,
    Flag = "CC_FlightSpeed",
    Callback = function(value) flightSpeed = value end,
})
MovementTab:CreateToggle({
    Name = "Infinite Jump",
    CurrentValue = false,
    Flag = "CC_InfiniteJump",
    Callback = function(enabled)
        infiniteJumpEnabled = enabled
        if jumpConnection then jumpConnection:Disconnect(); jumpConnection = nil end
        if enabled then
            jumpConnection = UserInputService.JumpRequest:Connect(function()
                if infiniteJumpEnabled and Humanoid and Humanoid.Health > 0 then
                    Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
                end
            end)
        end
    end,
})
MovementTab:CreateToggle({
    Name = "Noclip (local character)",
    CurrentValue = false,
    Flag = "CC_Noclip",
    Callback = setNoclip,
})
MovementTab:CreateButton({
    Name = "Restore movement defaults",
    Callback = function()
        speedOverride = false
        jumpOverride = false
        if Humanoid and originalCharacterValues then
            Humanoid.WalkSpeed = originalCharacterValues.WalkSpeed
            Humanoid.UseJumpPower = originalCharacterValues.UseJumpPower
            Humanoid.JumpPower = originalCharacterValues.JumpPower
            Humanoid.HipHeight = originalCharacterValues.HipHeight
        end
        walkSpeed = originalCharacterValues and originalCharacterValues.WalkSpeed or 16
        jumpPower = originalCharacterValues and originalCharacterValues.JumpPower or 50
        notify("MOVEMENT", "Character defaults restored.", 2, "rotate-ccw")
    end,
})

--========================================================
-- WORLD / CAMERA
--========================================================
WorldTab:CreateParagraph({
    Title = "WORLD & CAMERA",
    Content = "Local environment overrides. Original values are captured and can be restored at any time.",
})
WorldTab:CreateSection("LIGHTING")
WorldTab:CreateToggle({
    Name = "Fullbright",
    CurrentValue = false,
    Flag = "CC_Fullbright",
    Callback = setFullbright,
})
WorldTab:CreateSection("PHYSICS")
WorldTab:CreateToggle({
    Name = "Custom Gravity",
    CurrentValue = false,
    Flag = "CC_CustomGravity",
    Callback = setCustomGravity,
})
WorldTab:CreateSlider({
    Name = "Gravity",
    Range = {0, 300},
    Increment = 1,
    Suffix = " studs/s²",
    CurrentValue = math.floor(customGravity),
    Flag = "CC_Gravity",
    Callback = function(value)
        customGravity = value
        if customGravityEnabled then workspace.Gravity = value end
    end,
})
WorldTab:CreateSection("CAMERA")
WorldTab:CreateSlider({
    Name = "Field of View",
    Range = {40, 120},
    Increment = 1,
    Suffix = "°",
    CurrentValue = customFOV,
    Flag = "CC_FOV",
    Callback = function(value)
        customFOV = value
        local camera = workspace.CurrentCamera
        if camera then camera.FieldOfView = value end
    end,
})
WorldTab:CreateButton({
    Name = "Teleport to SpawnLocation",
    Callback = function()
        if not HRP then
            notify("TELEPORT", "Character is not ready.", 3, "alert-circle")
            return
        end
        local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
        if spawn then
            previousPosition = HRP.CFrame
            HRP.CFrame = spawn.CFrame + Vector3.new(0, 4, 0)
            notify("TELEPORT", "Moved to SpawnLocation.", 2, "map-pin")
        else
            notify("TELEPORT", "No SpawnLocation was found in Workspace.", 3, "alert-circle")
        end
    end,
})

--========================================================
-- WAYPOINTS (SESSION ONLY)
--========================================================
WaypointsTab:CreateParagraph({
    Title = "WAYPOINT MANAGER",
    Content = "Save positions during this session, jump between your saved points, and return to the previous position.",
})
local function waypointNames()
    local names = {}
    for name in pairs(waypoints) do table.insert(names, name) end
    table.sort(names)
    if #names == 0 then return {"No waypoints"} end
    return names
end

local WaypointDropdown
local function refreshWaypointDropdown()
    if not WaypointDropdown then return end
    local names = waypointNames()
    pcall(function() WaypointDropdown:Refresh(names, true) end)
    if selectedWaypoint and waypoints[selectedWaypoint] then
        pcall(function() WaypointDropdown:Set({selectedWaypoint}) end)
    end
end

WaypointDropdown = WaypointsTab:CreateDropdown({
    Name = "Selected Waypoint",
    Options = waypointNames(),
    CurrentOption = {"No waypoints"},
    MultipleOptions = false,
    Flag = "CC_SelectedWaypoint",
    Callback = function(value)
        selectedWaypoint = type(value) == "table" and value[1] or value
        if selectedWaypoint == "No waypoints" then selectedWaypoint = nil end
    end,
})

local function saveWaypoint(name)
    if not HRP then
        notify("WAYPOINT", "Character is not ready.", 3, "alert-circle")
        return
    end
    name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then name = "Waypoint " .. tostring((function() local n=0 for _ in pairs(waypoints) do n += 1 end return n+1 end)()) end
    if #name > 32 then name = string.sub(name, 1, 32) end
    local position = HRP.Position
    local look = HRP.CFrame.LookVector
    waypoints[name] = {x=position.X, y=position.Y, z=position.Z, lx=look.X, ly=look.Y, lz=look.Z}
    selectedWaypoint = name
    refreshWaypointDropdown()
    notify("WAYPOINT SAVED", name, 2, "bookmark")
end

WaypointsTab:CreateInput({
    Name = "Save current position as...",
    PlaceholderText = "Example: Main Base",
    RemoveTextAfterFocusLost = true,
    Callback = function(value)
        if value and value ~= "" then saveWaypoint(value) end
    end,
})
WaypointsTab:CreateButton({
    Name = "Save quick waypoint",
    Callback = function()
        local index = 1
        local name = "Quickpoint " .. tostring(index)
        while waypoints[name] do index += 1; name = "Quickpoint " .. tostring(index) end
        saveWaypoint(name)
    end,
})
WaypointsTab:CreateButton({
    Name = "Teleport to selected waypoint",
    Callback = function()
        if not HRP or not selectedWaypoint or not waypoints[selectedWaypoint] then
            notify("WAYPOINT", "Select a valid waypoint first.", 3, "alert-circle")
            return
        end
        local data = waypoints[selectedWaypoint]
        previousPosition = HRP.CFrame
        local position = Vector3.new(data.x, data.y, data.z)
        local look = Vector3.new(data.lx, data.ly, data.lz)
        HRP.CFrame = CFrame.lookAt(position, position + look)
        notify("WAYPOINT", "Arrived at " .. selectedWaypoint, 2, "navigation")
    end,
})
WaypointsTab:CreateButton({
    Name = "Return to previous position",
    Callback = function()
        if HRP and previousPosition then
            local current = HRP.CFrame
            HRP.CFrame = previousPosition
            previousPosition = current
        else
            notify("WAYPOINT", "No previous position is saved.", 3, "alert-circle")
        end
    end,
})
WaypointsTab:CreateButton({
    Name = "Delete selected waypoint",
    Callback = function()
        if selectedWaypoint and waypoints[selectedWaypoint] then
            local deleted = selectedWaypoint
            waypoints[deleted] = nil
            selectedWaypoint = nil
            refreshWaypointDropdown()
            notify("WAYPOINT", "Deleted " .. deleted, 2, "trash-2")
        end
    end,
})
WaypointsTab:CreateButton({
    Name = "Clear all waypoints",
    Callback = function()
        table.clear(waypoints)
        selectedWaypoint = nil
        refreshWaypointDropdown()
        notify("WAYPOINTS", "All session waypoints cleared.", 2, "trash-2")
    end,
})

--========================================================
-- PLAYER INSPECTOR (READ-ONLY / SPECTATE)
--========================================================
InspectorTab:CreateParagraph({
    Title = "PLAYER INSPECTOR",
    Content = "Inspect public character information and spectate a selected player. This tab does not modify other players.",
})
local function getPlayerNames()
    local names = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then table.insert(names, player.Name) end
    end
    table.sort(names)
    if #names == 0 then return {"No players"} end
    return names
end

local PlayerNameLabel = InspectorTab:CreateLabel("Player  •  None", "user")
local PlayerHealthLabel = InspectorTab:CreateLabel("Health  •  --", "heart")
local PlayerDistanceLabel = InspectorTab:CreateLabel("Distance  •  --", "ruler")
local PlayerTeamLabel = InspectorTab:CreateLabel("Team  •  --", "shield")
local PlayerDropdown
local function refreshPlayerDropdown()
    if PlayerDropdown then
        pcall(function() PlayerDropdown:Refresh(getPlayerNames(), true) end)
    end
end

PlayerDropdown = InspectorTab:CreateDropdown({
    Name = "Select player",
    Options = getPlayerNames(),
    CurrentOption = {getPlayerNames()[1]},
    MultipleOptions = false,
    Flag = "CC_SelectedPlayer",
    Callback = function(value)
        local name = type(value) == "table" and value[1] or value
        selectedPlayer = name and name ~= "No players" and Players:FindFirstChild(name) or nil
    end,
})
InspectorTab:CreateButton({
    Name = "Refresh player list",
    Callback = refreshPlayerDropdown,
})
InspectorTab:CreateButton({
    Name = "Spectate selected player",
    Callback = function()
        if not selectedPlayer or not selectedPlayer.Character then
            notify("INSPECTOR", "Select a player with an active character.", 3, "alert-circle")
            return
        end
        local targetHumanoid = selectedPlayer.Character:FindFirstChildOfClass("Humanoid")
        if targetHumanoid and workspace.CurrentCamera then
            workspace.CurrentCamera.CameraSubject = targetHumanoid
            spectating = true
            notify("INSPECTOR", "Spectating " .. selectedPlayer.DisplayName, 2, "eye")
        end
    end,
})
InspectorTab:CreateButton({
    Name = "Stop spectating",
    Callback = function()
        spectating = false
        if workspace.CurrentCamera and Humanoid then
            workspace.CurrentCamera.CameraSubject = Humanoid
        end
        notify("INSPECTOR", "Camera returned to your character.", 2, "camera")
    end,
})
track(Players.PlayerAdded:Connect(refreshPlayerDropdown))
track(Players.PlayerRemoving:Connect(function(player)
    if selectedPlayer == player then selectedPlayer = nil end
    refreshPlayerDropdown()
end))

--========================================================
-- SETTINGS / RESTORE
--========================================================
SettingsTab:CreateParagraph({
    Title = "INTERFACE SETTINGS",
    Content = "RightShift shows or hides the Rayfield window. Configurations are saved by Rayfield under CrimsonCore.",
})

local function restoreAll()
    flightEnabled = false
    stopFlight()
    infiniteJumpEnabled = false
    if jumpConnection then jumpConnection:Disconnect(); jumpConnection = nil end
    setNoclip(false)
    setFullbright(false)
    setCustomGravity(false)
    if workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView = originalFOV end
    if spectating and workspace.CurrentCamera and Humanoid then
        workspace.CurrentCamera.CameraSubject = Humanoid
    end
    spectating = false
    if Humanoid and Humanoid.Parent and originalCharacterValues then
        Humanoid.WalkSpeed = originalCharacterValues.WalkSpeed
        Humanoid.UseJumpPower = originalCharacterValues.UseJumpPower
        Humanoid.JumpPower = originalCharacterValues.JumpPower
        Humanoid.HipHeight = originalCharacterValues.HipHeight
    end
    speedOverride = false
    jumpOverride = false
end

SettingsTab:CreateButton({
    Name = "Restore all local settings",
    Callback = function()
        restoreAll()
        notify("CRIMSON CORE", "Local settings restored.", 3, "check-circle")
    end,
})
SettingsTab:CreateButton({
    Name = "Unload Crimson Core",
    Callback = function()
        if unloaded then return end
        unloaded = true
        restoreAll()
        for _, connection in ipairs(connections) do
            pcall(function() connection:Disconnect() end)
        end
        table.clear(connections)
        pcall(function() Rayfield:Destroy() end)
    end,
})

--========================================================
-- LIVE UPDATES
--========================================================
track(RunService.RenderStepped:Connect(function()
    fpsFrames += 1
end))

local function readPing()
    local ping = "--"
    pcall(function()
        local network = Stats:FindFirstChild("Network")
        local serverStats = network and network:FindFirstChild("ServerStatsItem")
        local dataPing = serverStats and serverStats:FindFirstChild("Data Ping")
        if dataPing then ping = tostring(math.floor(dataPing:GetValue() + 0.5)) end
    end)
    return ping
end

task.spawn(function()
    local last = os.clock()
    while not unloaded do
        task.wait(0.5)
        local now = os.clock()
        local elapsed = math.max(now - last, 0.001)
        fpsValue = math.floor(fpsFrames / elapsed + 0.5)
        fpsFrames = 0
        last = now

        FPSLabel:Set("FPS  •  " .. tostring(fpsValue))
        PingLabel:Set("Ping  •  " .. readPing() .. " ms")
        PlayerCountLabel:Set("Players  •  " .. tostring(#Players:GetPlayers()))

        if Humanoid and Humanoid.Parent then
            HealthLabel:Set("Health  •  " .. math.floor(Humanoid.Health + 0.5) .. " / " .. math.floor(Humanoid.MaxHealth + 0.5))
            CharacterLabel:Set("Character  •  READY")
        else
            HealthLabel:Set("Health  •  -- / --")
            CharacterLabel:Set("Character  •  WAITING")
        end

        if HRP and HRP.Parent then
            local p = HRP.Position
            PositionLabel:Set(string.format("Position  •  X %.1f  Y %.1f  Z %.1f", p.X, p.Y, p.Z))
        else
            PositionLabel:Set("Position  •  --")
        end

        if selectedPlayer and selectedPlayer.Parent then
            local targetCharacter = selectedPlayer.Character
            local targetHumanoid = targetCharacter and targetCharacter:FindFirstChildOfClass("Humanoid")
            local targetRoot = targetCharacter and targetCharacter:FindFirstChild("HumanoidRootPart")
            PlayerNameLabel:Set("Player  •  " .. selectedPlayer.DisplayName .. "  @" .. selectedPlayer.Name)
            PlayerHealthLabel:Set("Health  •  " .. (targetHumanoid and (math.floor(targetHumanoid.Health + 0.5) .. " / " .. math.floor(targetHumanoid.MaxHealth + 0.5)) or "--"))
            local distance = HRP and targetRoot and (HRP.Position - targetRoot.Position).Magnitude or nil
            PlayerDistanceLabel:Set("Distance  •  " .. (distance and (math.floor(distance) .. " studs") or "--"))
            PlayerTeamLabel:Set("Team  •  " .. (selectedPlayer.Team and selectedPlayer.Team.Name or "Neutral"))
        else
            PlayerNameLabel:Set("Player  •  None")
            PlayerHealthLabel:Set("Health  •  --")
            PlayerDistanceLabel:Set("Distance  •  --")
            PlayerTeamLabel:Set("Team  •  --")
        end
    end
end)

-- Rayfield configuration is loaded only after every element has been created.
pcall(function()
    Rayfield:LoadConfiguration()
end)

notify("CRIMSON CORE", "v" .. VERSION .. " loaded successfully.", 4, "flame")
