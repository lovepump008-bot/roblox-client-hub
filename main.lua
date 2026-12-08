--[[
    Roblox client-side ESP + recon hub. Executor: Xeno (Drawing library + standard
    game:HttpGet/loadstring/setclipboard assumed available; guarded with pcall where
    the API could plausibly be missing on a different executor).

    Player ESP (box/name/health/distance/team-color) works immediately: it reads
    game.Players / Character / Humanoid directly, which Roblox already replicates to
    every client as part of normal networking -- no RemoteEvent sniffing required for
    this part.

    Non-player ESP (NPCs, loot, objective markers specific to this experience) is NOT
    guessed here. The Recon tab dumps every RemoteEvent/RemoteFunction path plus
    interesting Workspace folders to the clipboard and the console, so real instance
    names/paths from the actual target game can drive the next pass instead of
    invented ones.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TeamsService = game:GetService("Teams")

local LocalPlayer = Players.LocalPlayer

-- ===================== GUI (Rayfield: minimal, toggle-based, tabbed) =====================

local Rayfield = loadstring(game:HttpGet("https://raw.githubusercontent.com/SiriusSoftwareltd/Rayfield/main/source.lua"))()

local Window = Rayfield:CreateWindow({
    Name = "Client Hub",
    LoadingTitle = "Client Hub",
    LoadingSubtitle = "by Ritmada",
    ConfigurationSaving = { Enabled = true, FolderName = "ClientHub", FileName = "Config" },
    Theme = "Default", -- Rayfield's built-in minimal dark theme
})

local VisualsTab = Window:CreateTab("Visuals", nil)
local ReconTab = Window:CreateTab("Recon", nil)
local SettingsTab = Window:CreateTab("Settings", nil)

-- ===================== Config (toggled live from GUI) =====================

local Config = {
    EspEnabled = false,
    ShowBox = true,
    ShowName = true,
    ShowHealth = true,
    ShowDistance = true,
    TeamCheck = true,          -- skip drawing players on LocalPlayer's team, if Teams exist
    MaxDistance = 1000,        -- studs; 0 = unlimited
    BoxColor = Color3.fromRGB(255, 60, 60),
    TeamColor = Color3.fromRGB(80, 160, 255),
}

-- ===================== ESP core =====================

local hasTeams = #TeamsService:GetTeams() > 0

local drawCache = {} -- [player] = { box, name, health, healthBg, distance }

local function newDrawing(class, props)
    local ok, obj = pcall(Drawing.new, class)
    if not ok then return nil end
    for k, v in pairs(props) do
        obj[k] = v
    end
    return obj
end

local function createDrawingsFor(player)
    if drawCache[player] then return drawCache[player] end

    local entry = {}
    entry.box = newDrawing("Square", {
        Thickness = 1, Color = Config.BoxColor, Filled = false, Visible = false,
    })
    entry.name = newDrawing("Text", {
        Size = 14, Center = true, Outline = true, Color = Color3.new(1, 1, 1), Visible = false,
    })
    entry.health = newDrawing("Text", {
        Size = 13, Center = true, Outline = true, Color = Color3.fromRGB(80, 255, 80), Visible = false,
    })
    entry.distance = newDrawing("Text", {
        Size = 13, Center = true, Outline = true, Color = Color3.fromRGB(220, 220, 220), Visible = false,
    })

    drawCache[player] = entry
    return entry
end

local function destroyDrawingsFor(player)
    local entry = drawCache[player]
    if not entry then return end
    for _, obj in pairs(entry) do
        if obj then pcall(function() obj:Remove() end) end
    end
    drawCache[player] = nil
end

local function hideAll(entry)
    for _, obj in pairs(entry) do
        if obj then obj.Visible = false end
    end
end

local function isEnemy(player)
    if not Config.TeamCheck or not hasTeams then return true end
    return player.Team ~= LocalPlayer.Team
end

local function updateEsp()
    if not Config.EspEnabled then
        for player in pairs(drawCache) do
            hideAll(drawCache[player])
        end
        return
    end

    local camera = Workspace.CurrentCamera
    if not camera then return end

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local character = player.Character
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            local rootPart = character and character:FindFirstChild("HumanoidRootPart")

            local entry = createDrawingsFor(player)

            local valid = character and humanoid and rootPart and humanoid.Health > 0 and isEnemy(player)
            if valid then
                local originStud = rootPart.Position
                local distance = (camera.CFrame.Position - originStud).Magnitude
                if Config.MaxDistance > 0 and distance > Config.MaxDistance then
                    valid = false
                end

                if valid then
                    local headPos = originStud + Vector3.new(0, 3, 0)
                    local footPos = originStud - Vector3.new(0, 3, 0)

                    local headScreen, headOnScreen = camera:WorldToViewportPoint(headPos)
                    local footScreen, footOnScreen = camera:WorldToViewportPoint(footPos)

                    if headOnScreen and footOnScreen and headScreen.Z > 0 then
                        local boxHeight = footScreen.Y - headScreen.Y
                        local boxWidth = boxHeight * 0.5
                        local centerX = headScreen.X

                        if Config.ShowBox and entry.box then
                            entry.box.Size = Vector2.new(boxWidth, boxHeight)
                            entry.box.Position = Vector2.new(centerX - boxWidth / 2, headScreen.Y)
                            entry.box.Color = hasTeams and isEnemy(player) and Config.BoxColor or Config.TeamColor
                            entry.box.Visible = true
                        elseif entry.box then
                            entry.box.Visible = false
                        end

                        local textY = headScreen.Y - 14
                        if Config.ShowName and entry.name then
                            entry.name.Text = player.DisplayName or player.Name
                            entry.name.Position = Vector2.new(centerX, textY)
                            entry.name.Visible = true
                            textY = textY - 14
                        elseif entry.name then
                            entry.name.Visible = false
                        end

                        if Config.ShowHealth and entry.health then
                            entry.health.Text = string.format("%d HP", math.floor(humanoid.Health))
                            entry.health.Position = Vector2.new(centerX, footScreen.Y + 2)
                            entry.health.Visible = true
                        elseif entry.health then
                            entry.health.Visible = false
                        end

                        if Config.ShowDistance and entry.distance then
                            entry.distance.Text = string.format("%dm", math.floor(distance / 3.57)) -- studs -> approx meters
                            entry.distance.Position = Vector2.new(centerX, footScreen.Y + 16)
                            entry.distance.Visible = true
                        elseif entry.distance then
                            entry.distance.Visible = false
                        end
                    else
                        hideAll(entry)
                    end
                else
                    hideAll(entry)
                end
            else
                hideAll(entry)
            end
        end
    end
end

Players.PlayerRemoving:Connect(function(player)
    destroyDrawingsFor(player)
end)

RunService:BindToRenderStep("ClientHubEsp", Enum.RenderPriority.Camera.Value + 1, updateEsp)

-- ===================== Visuals tab wiring =====================

VisualsTab:CreateToggle({
    Name = "Enable ESP",
    CurrentValue = false,
    Callback = function(value) Config.EspEnabled = value end,
})

VisualsTab:CreateToggle({
    Name = "Box",
    CurrentValue = true,
    Callback = function(value) Config.ShowBox = value end,
})

VisualsTab:CreateToggle({
    Name = "Name",
    CurrentValue = true,
    Callback = function(value) Config.ShowName = value end,
})

VisualsTab:CreateToggle({
    Name = "Health",
    CurrentValue = true,
    Callback = function(value) Config.ShowHealth = value end,
})

VisualsTab:CreateToggle({
    Name = "Distance",
    CurrentValue = true,
    Callback = function(value) Config.ShowDistance = value end,
})

VisualsTab:CreateToggle({
    Name = "Team Check" .. (hasTeams and "" or " (no Teams in this game -- has no effect)"),
    CurrentValue = true,
    Callback = function(value) Config.TeamCheck = value end,
})

VisualsTab:CreateSlider({
    Name = "Max Distance (studs, 0 = unlimited)",
    Range = { 0, 5000 },
    Increment = 50,
    CurrentValue = 1000,
    Callback = function(value) Config.MaxDistance = value end,
})

-- ===================== Recon tab: dump real remotes/structure, no guessing =====================

local function describeInstance(inst)
    local extra = ""
    if inst:IsA("RemoteFunction") then
        extra = " [RemoteFunction]"
    elseif inst:IsA("RemoteEvent") then
        extra = " [RemoteEvent]"
    elseif inst:IsA("BindableEvent") then
        extra = " [BindableEvent]"
    elseif inst:IsA("BindableFunction") then
        extra = " [BindableFunction]"
    end
    return extra
end

local function scanRemotes(root, out)
    for _, inst in ipairs(root:GetDescendants()) do
        if inst:IsA("RemoteEvent") or inst:IsA("RemoteFunction")
            or inst:IsA("BindableEvent") or inst:IsA("BindableFunction") then
            table.insert(out, inst:GetFullName() .. describeInstance(inst))
        end
    end
end

local function runRecon()
    local lines = {}
    table.insert(lines, "=== Remotes/Bindables ===")
    scanRemotes(ReplicatedStorage, lines)
    scanRemotes(ReplicatedFirst, lines)
    scanRemotes(Workspace, lines)

    table.insert(lines, "")
    table.insert(lines, "=== Teams ===")
    if hasTeams then
        for _, team in ipairs(TeamsService:GetTeams()) do
            table.insert(lines, team.Name .. " (Color: " .. tostring(team.TeamColor.Color) .. ")")
        end
    else
        table.insert(lines, "(none -- this game does not use the Teams service)")
    end

    table.insert(lines, "")
    table.insert(lines, "=== Top-level Workspace children (non-player models) ===")
    for _, child in ipairs(Workspace:GetChildren()) do
        if not child:IsA("Terrain") and not Players:GetPlayerFromCharacter(child) then
            table.insert(lines, child.Name .. " [" .. child.ClassName .. "]")
        end
    end

    local report = table.concat(lines, "\n")
    print(report)

    local ok = pcall(function() setclipboard(report) end)
    Rayfield:Notify({
        Title = "Recon",
        Content = ok and "Dumped to console + clipboard. Paste it back to build real ESP/hooks."
            or "Dumped to console. setclipboard unavailable -- copy manually from console.",
        Duration = 6,
    })
end

ReconTab:CreateButton({
    Name = "Scan remotes / workspace / teams",
    Callback = runRecon,
})

-- ===================== Settings tab =====================

SettingsTab:CreateLabel("Client Hub -- player ESP only. Non-player ESP needs a Recon dump first.")

SettingsTab:CreateButton({
    Name = "Unload",
    Callback = function()
        RunService:UnbindFromRenderStep("ClientHubEsp")
        for player in pairs(drawCache) do
            destroyDrawingsFor(player)
        end
        Rayfield:Destroy()
    end,
})
