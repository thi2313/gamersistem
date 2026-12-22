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
