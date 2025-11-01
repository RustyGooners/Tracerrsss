-- [version:fallen survival paid];
-- [updated:07/06/25];

-- MADE BY CHATGPT!!!!

-- ============================

-- ============================
local tween_service = tween_service or game:GetService("TweenService")

local function get_flag(key, default)
    if type(flags) == "table" and flags[key] ~= nil then
        return flags[key]
    end
    return default
end

functions.create_tracer = function(from_pos, to_pos)
    if typeof(from_pos) ~= "Vector3" or typeof(to_pos) ~= "Vector3" then
        warn("create_tracer: invalid positions")
        return
    end

    task.spawn(function()
        local tracer_color = get_flag("Tracer Accent", Color3.fromRGB(255, 200, 50))
        local lifetime = tonumber(get_flag("Tracer Hit Lifetime", 1.5)) or 1.5
        local beam_width = tonumber(get_flag("Tracer Width", 0.4)) or 0.4
        local texture_id = tostring(get_flag("Tracer Texture", "rbxassetid://446111271"))
        local texture_length = tonumber(get_flag("Tracer TextureLength", 4)) or 4
        local texture_speed_start = tonumber(get_flag("Tracer TextureSpeedStart", 1)) or 1
        local texture_speed_end = tonumber(get_flag("Tracer TextureSpeedEnd", 0.5)) or 0.5

        -- start / end parts
        local StartPart = Instance.new("Part")
        StartPart.Name = "TracerStart"
        StartPart.Anchored = true
        StartPart.CanCollide = false
        StartPart.Transparency = 1
        StartPart.Size = Vector3.new(0.05, 0.05, 0.05)
        StartPart.CFrame = CFrame.new(from_pos)
        StartPart.Parent = workspace

        local EndPart = Instance.new("Part")
        EndPart.Name = "TracerEnd"
        EndPart.Anchored = true
        EndPart.CanCollide = false
        EndPart.Transparency = 1
        EndPart.Size = Vector3.new(0.05, 0.05, 0.05)
        EndPart.CFrame = CFrame.new(from_pos)
        EndPart.Parent = workspace

        local StartAttachment = Instance.new("Attachment")
        StartAttachment.Name = "TracerAttachStart"
        StartAttachment.Parent = StartPart

        local EndAttachment = Instance.new("Attachment")
        EndAttachment.Name = "TracerAttachEnd"
        EndAttachment.Parent = EndPart

        local Beam = Instance.new("Beam")
        Beam.Name = "TracerBeam"
        Beam.Parent = StartPart -- parent to part (more reliable attachment context)
        Beam.Attachment0 = StartAttachment
        Beam.Attachment1 = EndAttachment
        Beam.FaceCamera = false
        Beam.LockedToPart = false
        Beam.LightEmission = 1
        Beam.LightInfluence = 0
        Beam.Texture = texture_id
        Beam.TextureLength = texture_length
        Beam.TextureMode = Enum.TextureMode.Stretch
        Beam.Transparency = NumberSequence.new(0)
        Beam.Color = ColorSequence.new(tracer_color, tracer_color)
        Beam.Width0 = beam_width
        Beam.Width1 = beam_width
        Beam.Brightness = 8
        Beam.TextureSpeed = texture_speed_start

        -- move end part to target
        pcall(function()
            local tween = tween_service:Create(EndPart, TweenInfo.new(lifetime, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {Position = to_pos})
            tween:Play()
        end)

        -- tween texture speed down for visual effect
        pcall(function()
            local tween = tween_service:Create(Beam, TweenInfo.new(lifetime, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {TextureSpeed = texture_speed_end})
            tween:Play()
        end)

        -- cleanup after lifetime
        delay(lifetime, function()
            pcall(function()
                local shrink = tween_service:Create(Beam, TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Width0 = 0, Width1 = 0, TextureSpeed = 0})
                shrink:Play()
                pcall(function() shrink.Completed:Wait() end)
            end)
            pcall(function() if Beam and Beam.Parent then Beam:Destroy() end end)
            pcall(function() if StartPart and StartPart.Parent then StartPart:Destroy() end end)
            pcall(function() if EndPart and EndPart.Parent then EndPart:Destroy() end end)
        end)
    end)
end

... (rest of original script continues) ...

-- ============================
-- Safe VFXModule.CreateProjectile wrapper (tracer-on-hit)
-- (Drop-in replacement for the hooking block)
-- ============================
do
    local ok_req, VFXModule = pcall(function() return _modules and _modules.VFXModule and require(_modules.VFXModule) end)
    if not ok_req or type(VFXModule) ~= "table" or type(VFXModule.CreateProjectile) ~= "function" then
        -- module missing; skip hooking
        -- print("VFXModule missing; tracer hook skipped")
    else
        local original_CreateProjectile = VFXModule.CreateProjectile
        VFXModule.CreateProjectile = function(self, tbl)
            -- protect entire wrapper
            local status, err = pcall(function()
                if not tbl or type(tbl) ~= "table" then return end
                if tbl.StepFunction == "FakeStepFunc" or tbl.HitFunction == "FakeHitFunc" then return end

                -- Preserve original 'Ignore Raycast' behaviour if flagged
                if type(flags) == "table" and flags["Ignore Raycast"] then
                    for _, v in ipairs(workspace:GetChildren()) do
                        if v:IsA("Folder") then
                            table.insert(tbl.Filters, v)
                        end
                    end
                    table.insert(tbl.Filters, workspace.Terrain)
                end

                -- Only alter hit behavior for tracers
                if tbl.TracerName then
                    if not guns then guns = guns or {} end
                    if not guns.shot then guns.shot = true end

                    -- hitscan handling (preserve existing logic but guarded)
                    if type(flags) == "table" and flags["Wallbang"] then
                        pcall(function()
                            local hs = functions and functions.hit_scan and entry and entry.Character and entry.Character:FindFirstChild("HumanoidRootPart") and functions.hit_scan(entry.Character, entry.Character:FindFirstChild("HumanoidRootPart"), closest_part)
                            if hs then target.hitscan = hs else target.hitscan = nil end
                        end)
                    else
                        target.hitscan = nil
                    end

                    -- override the HitFunction safely
                    local oldHit = tbl.HitFunction
                    tbl.HitFunction = function(...)
                        local args = {...}
                        local hitPart = args[1]
                        local hitPos = args[2]

                        -- if hitPos is valid vector, create tracer and optional effects/notifications
                        if hitPos and typeof(hitPos) == "Vector3" then
                            -- teleport to bullet if enabled
                            if local_player and local_player.Character and type(flags) == "table" and flags["TP To Bullet"] then
                                pcall(function()
                                    local_player.Character:PivotTo(CFrame.new(hitPos))
                                end)
                            end

                            -- create tracer if tracer flag enabled (default true if flags absent)
                            local tracer_enabled = true
                            if type(flags) == "table" and flags["Tracer"] ~= nil then tracer_enabled = flags["Tracer"] end

                            if tracer_enabled then
                                -- from-pos priority: manipulation_pos -> barrel_endpoint2 -> barrel_endpoint -> camera
                                local fromPos = nil
                                if type(flags) == "table" and flags["Manipulation"] and typeof(manipulation_pos) == "Vector3" then
                                    fromPos = manipulation_pos
                                end
                                if not fromPos and functions and type(functions.barrel_endpoint2) == "function" then
                                    pcall(function() local v = functions.barrel_endpoint2(); if typeof(v) == "Vector3" then fromPos = v end end)
                                end
                                if not fromPos and functions and type(functions.barrel_endpoint) == "function" then
                                    pcall(function() local v = functions.barrel_endpoint(); if typeof(v) == "Vector3" then fromPos = v end end)
                                end
                                if not fromPos then
                                    pcall(function() local cam = workspace.CurrentCamera; if cam and cam.CFrame then fromPos = cam.CFrame.Position end end)
                                end

                                if fromPos and typeof(fromPos) == "Vector3" and functions and type(functions.create_tracer) == "function" then
                                    pcall(function() functions.create_tracer(fromPos, hitPos) end)
                                end
                            end

                            -- hit notifications (guarded)
                            if type(flags) == "table" and flags["Hit Notifications"] then
                                task.spawn(function()
                                    pcall(function()
                                        if setthreadidentity then setthreadidentity(3) end
                                        if closest_part and entry and entry.Character then
                                            local player_name = entry.DisplayName or entry.Name
                                            local root_part = entry.Character and entry.Character:FindFirstChild("HumanoidRootPart")
                                            local distance = nil
                                            if root_part and local_player and local_player.Character and local_player.Character:FindFirstChild("HumanoidRootPart") then
                                                distance = math_floor((local_player.Character.HumanoidRootPart.Position - root_part.Position).Magnitude)
                                            end
                                            local gun_name = (guns and guns.weapon_name) or "Unknown"
                                            if distance and player_name and gun_name then
                                                local accent = (type(flags) == "table" and flags["Notification Accent"]) or Color3.fromRGB(255,255,255)
                                                UI = UI or {}
                                                UI.Notification = UI.Notification or function(text, lifetime, color) print(text) end
                                                UI.Notification("Hit ".. player_name.." in the ".. (hitPart and hitPart.Name or "unknown") .. " from ".. tostring(distance) .. " studs away using ".. tostring(gun_name), flags["Hit Lifetime"], accent)
                                            end
                                        end
                                        if setthreadidentity then setthreadidentity(8) end
                                    end)
                                end)
                            end

                            -- hit effect (guarded)
                            if type(flags) == "table" and flags["Hit Effect"] and (flags["Hit Effect Type"] or "None") ~= "None" then
                                pcall(function() if functions and type(functions.add_effect) == "function" then functions.add_effect(hitPos) end end)
                            end
                        end

                        -- call original oldHit (if it exists) under pcall
                        if oldHit and type(oldHit) == "function" then
                            local ok, ret = pcall(function() return oldHit(unpack(args)) end)
                            if ok then return ret end
                        end
                    end
                end
            end)

            if not status then
                warn("CreateProjectile hook error:", err)
            end

            -- always call original CreateProjectile (so original behavior remains)
            local ok_call, ret = pcall(function() return original_CreateProjectile(self, tbl) end)
            if not ok_call then
                warn("Original CreateProjectile failed:", ret)
                return nil
            end
            return ret
        end
    end
end

