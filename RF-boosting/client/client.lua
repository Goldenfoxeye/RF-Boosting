local RESOURCE = GetCurrentResourceName()

local contactPed = nil
local activeJob = nil
local jobStartTime = nil
local targetEntity = nil
local targetBlip = nil
local dropoffBlip = nil
local guards = {}

local NOTIFY_TYPES = { primary = 'inform', success = 'success', error = 'error', warning = 'warning' }

-- RedM natives without named wrappers (unchanged from the original script)
local NATIVE_IS_ON_MOUNT = 0xE7E11B8DCBED1058
local NATIVE_GET_MOUNT = 0x928DBFB895638D4F

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function DebugPrint(fmt, ...)
    if Config.Debug then
        print(('[%s] ' .. fmt):format(RESOURCE, ...))
    end
end

local function Notify(message, notifyType)
    lib.notify({ title = message, type = NOTIFY_TYPES[notifyType] or 'inform', duration = 5000 })
end

local function LoadModel(model)
    if not IsModelValid(model) then
        DebugPrint('Invalid model: %s', model)
        return false
    end

    RequestModel(model)
    local deadline = GetGameTimer() + 5000
    while not HasModelLoaded(model) do
        if GetGameTimer() > deadline then
            DebugPrint('Model failed to load: %s', model)
            return false
        end
        Wait(10)
    end
    return true
end

--- Snaps a vector4 to the ground. If the probe hits something well above the
--- configured height (roof, awning), it drops 1m from the configured Z instead.
local function SnapToGround(coords)
    local found, groundZ = GetGroundZAndNormalFor_3dCoord(coords.x, coords.y, coords.z + 2.0)
    if not found or not groundZ or groundZ <= 1.0 then
        return coords
    end

    if groundZ > coords.z + 1.0 then
        return vector4(coords.x, coords.y, coords.z - 1.0, coords.w)
    end
    return vector4(coords.x, coords.y, groundZ, coords.w)
end

local function CreateBlip(coords, sprite, name)
    local blip = BlipAddForCoords(joaat('BLIP_STYLE_CREATOR_DEFAULT'), coords.x, coords.y, coords.z)
    if blip and blip ~= 0 then
        SetBlipSprite(blip, sprite)
        SetBlipScale(blip, 0.8)
        SetBlipName(blip, name)
        BlipAddModifier(blip, joaat('BLIP_MODIFIER_MP_COLOR_6'))
    end
    return blip
end

local function RemoveBlipSafe(blip)
    if blip and DoesBlipExist(blip) then
        RemoveBlip(blip)
    end
end

--- Deletes a (possibly networked) entity, requesting control first if needed.
local function DeleteEntitySafe(entity)
    if not entity or not DoesEntityExist(entity) then return end

    if NetworkGetEntityIsNetworked(entity) and not NetworkHasControlOfEntity(entity) then
        NetworkRequestControlOfEntity(entity)
        local deadline = GetGameTimer() + 1000
        while not NetworkHasControlOfEntity(entity) and GetGameTimer() < deadline do
            Wait(10)
        end
    end

    SetEntityAsMissionEntity(entity, true, true)
    DeleteEntity(entity)
end

local function ClearJob()
    RemoveBlipSafe(targetBlip)
    RemoveBlipSafe(dropoffBlip)
    targetBlip, dropoffBlip = nil, nil

    local entity, oldGuards = targetEntity, guards
    targetEntity, guards = nil, {}
    activeJob, jobStartTime = nil, nil

    DeleteEntitySafe(entity)
    for _, guard in ipairs(oldGuards) do
        DeleteEntitySafe(guard)
    end
end

--- Fails the current job locally and tells the server to drop it.
local function FailJob(message)
    if activeJob then
        TriggerServerEvent('rf-boosting:server:abandonJob', activeJob.jobId)
    end
    if message then
        Notify(message, 'error')
    end
    ClearJob()
end

local function IsPlayerInTarget()
    if not activeJob or not targetEntity or not DoesEntityExist(targetEntity) then
        return false
    end

    local ped = PlayerPedId()

    if activeJob.type == 'horse' then
        if not Citizen.InvokeNative(NATIVE_IS_ON_MOUNT, ped) then
            return false
        end
        return Citizen.InvokeNative(NATIVE_GET_MOUNT, ped) == targetEntity
    end

    return IsPedInVehicle(ped, targetEntity, false)
end

---------------------------------------------------------------------------
-- Spawning
---------------------------------------------------------------------------
local function SpawnGuards(coords, amount)
    local spread = Config.GuardSpread
    local loaded = {}

    for _ = 1, amount do
        local model = Config.GuardModels[math.random(1, #Config.GuardModels)]

        if LoadModel(model) then
            loaded[model] = true

            local guard = CreatePed(
                model,
                coords.x + math.random(-spread, spread),
                coords.y + math.random(-spread, spread),
                coords.z,
                math.random(0, 359) + 0.0,
                true, false, false, false
            )

            if DoesEntityExist(guard) then
                SetRandomOutfitVariation(guard, true)
                SetEntityAsMissionEntity(guard, true, true)
                GiveWeaponToPed(guard, Config.GuardWeapon, 60, true, true)
                SetPedCombatAttributes(guard, 46, true)
                SetPedCombatAbility(guard, 2)
                SetPedCombatMovement(guard, 2)
                SetPedAccuracy(guard, 45 + (amount * 3))
                TaskGuardCurrentPosition(guard, 10.0, 10.0, true)

                guards[#guards + 1] = guard
            else
                DebugPrint('Guard failed to spawn')
            end
        end
    end

    for model in pairs(loaded) do
        SetModelAsNoLongerNeeded(model)
    end
end

local function SpawnTarget(job)
    local coords = SnapToGround(job.spawnCoords)

    if not LoadModel(job.model) then
        return false
    end

    if job.type == 'horse' then
        targetEntity = CreatePed(job.model, coords.x, coords.y, coords.z, coords.w, true, false, false, false)
        if DoesEntityExist(targetEntity) then
            SetRandomOutfitVariation(targetEntity, false)
        end
    else
        targetEntity = CreateVehicle(job.model, coords.x, coords.y, coords.z, coords.w, true, false, false, false)
    end

    SetModelAsNoLongerNeeded(job.model)

    if not targetEntity or not DoesEntityExist(targetEntity) then
        targetEntity = nil
        return false
    end

    SetEntityAsMissionEntity(targetEntity, true, true)

    local position = vector3(coords.x, coords.y, coords.z)
    targetBlip = CreateBlip(position, joaat('blip_ambient_bounty_target'), 'Boost Target')
    SpawnGuards(position, job.guards)

    DebugPrint('Target spawned: %s (%s) at %.2f, %.2f, %.2f', job.model, job.type, coords.x, coords.y, coords.z)
    return true
end

local function RequestOffers()
    if activeJob then
        return Notify('You already have a boost job.', 'error')
    end
    TriggerServerEvent('rf-boosting:server:requestOffers')
end

local function CreateContactPed()
    local pedData = Config.ContactPed
    local coords = SnapToGround(pedData.coords)

    if not LoadModel(pedData.model) then
        print(('^1[%s] Contact ped model failed to load^7'):format(RESOURCE))
        return
    end

    contactPed = CreatePed(pedData.model, coords.x, coords.y, coords.z, coords.w, false, false, false, false)
    SetModelAsNoLongerNeeded(pedData.model)

    if not DoesEntityExist(contactPed) then
        print(('^1[%s] Contact ped failed to spawn^7'):format(RESOURCE))
        contactPed = nil
        return
    end

    SetRandomOutfitVariation(contactPed, true)
    SetEntityInvincible(contactPed, true)
    SetBlockingOfNonTemporaryEvents(contactPed, true)
    FreezeEntityPosition(contactPed, true)

    exports.ox_target:addLocalEntity(contactPed, {
        {
            name = 'boosting_request',
            icon = 'fas fa-horse',
            label = 'Ask About Boost Work',
            distance = 2.0,
            canInteract = function() return activeJob == nil end,
            onSelect = RequestOffers,
        },
        {
            name = 'boosting_cancel',
            icon = 'fas fa-xmark',
            label = 'Cancel Current Contract',
            distance = 2.0,
            canInteract = function() return activeJob ~= nil end,
            onSelect = function()
                -- FailJob may yield while requesting entity control, so run it in a thread.
                CreateThread(function() FailJob('Contract cancelled.') end)
            end,
        },
        {
            name = 'boosting_xp',
            icon = 'fas fa-star',
            label = 'Check Boosting Reputation',
            distance = 2.0,
            onSelect = function()
                TriggerServerEvent('rf-boosting:server:checkXP')
            end,
        },
    })
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
RegisterNetEvent('rf-boosting:client:notify', function(message, notifyType)
    Notify(message, notifyType)
end)

RegisterNetEvent('rf-boosting:client:jobFailed', function(message)
    if message then
        Notify(message, 'error')
    end
    ClearJob()
end)

RegisterNetEvent('rf-boosting:client:jobComplete', function(reward, xp, newClass)
    Notify(('Boost complete! Earned $%s and %s XP. Class: %s.'):format(reward, xp, newClass), 'success')
end)

RegisterNetEvent('rf-boosting:client:showOffers', function(offers)
    if activeJob or type(offers) ~= 'table' or #offers == 0 then return end

    local options = {}
    for i, offer in ipairs(offers) do
        options[i] = {
            value = tostring(i),
            label = ('%s - %s (Class %s)'):format(offer.type == 'horse' and 'Horse' or 'Wagon', offer.label, offer.class),
            description = ('Reward: $%d-$%d | Guards: %d | XP: +%d'):format(offer.rewardMin, offer.rewardMax, offer.guards, offer.xpReward),
        }
    end

    local input = lib.inputDialog('Choose a Boost Contract', {
        { type = 'select', label = 'Available contracts', options = options, required = true },
    })

    if input and input[1] then
        TriggerServerEvent('rf-boosting:server:selectOffer', tonumber(input[1]))
    end
end)

RegisterNetEvent('rf-boosting:client:startJob', function(job)
    if activeJob then
        -- Shouldn't happen, but never leave the server holding a job we aren't running.
        TriggerServerEvent('rf-boosting:server:abandonJob', job.jobId)
        return
    end

    activeJob = job
    activeJob.stolen = false
    jobStartTime = GetGameTimer()

    if not SpawnTarget(job) then
        return FailJob('Target failed to spawn. Try again.')
    end

    Notify(('Boost contract accepted! Steal the class %s target and deliver it to the fence.'):format(job.class), 'success')
end)

-- Local events so other resources (menus, radial, etc.) can hook in.
AddEventHandler('rf-boosting:client:requestJob', RequestOffers)
AddEventHandler('rf-boosting:client:checkXP', function()
    TriggerServerEvent('rf-boosting:server:checkXP')
end)

---------------------------------------------------------------------------
-- Job loop
---------------------------------------------------------------------------
CreateThread(function()
    while true do
        local sleep = 1000

        if activeJob then
            sleep = 500

            if GetGameTimer() - jobStartTime >= Config.JobTimer * 1000 then
                FailJob('Boost failed! Time ran out.')
            elseif not targetEntity or not DoesEntityExist(targetEntity) or IsEntityDead(targetEntity) then
                FailJob('Boost failed! The target was lost.')
            elseif IsPlayerInTarget() then
                if not activeJob.stolen then
                    activeJob.stolen = true

                    local netId = NetworkGetEntityIsNetworked(targetEntity) and NetworkGetNetworkIdFromEntity(targetEntity) or nil
                    TriggerServerEvent('rf-boosting:server:markStolen', activeJob.jobId, netId)

                    RemoveBlipSafe(targetBlip)
                    targetBlip = nil
                    dropoffBlip = CreateBlip(Config.Dropoff, joaat('blip_ambient_hitching_post'), 'Dropoff')
                    Notify('You got the target. Deliver it to the fence.', 'primary')
                elseif #(GetEntityCoords(PlayerPedId()) - Config.Dropoff) <= Config.DeliveryRadius then
                    TriggerServerEvent('rf-boosting:server:completeJob', activeJob.jobId)
                    ClearJob()
                end
            end
        end

        Wait(sleep)
    end
end)

---------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= RESOURCE then return end

    if contactPed and DoesEntityExist(contactPed) then
        exports.ox_target:removeLocalEntity(contactPed)
        DeleteEntity(contactPed)
        contactPed = nil
    end

    -- Resource is stopping: skip control requests (no yielding) and just delete.
    RemoveBlipSafe(targetBlip)
    RemoveBlipSafe(dropoffBlip)
    if targetEntity and DoesEntityExist(targetEntity) then DeleteEntity(targetEntity) end
    for _, guard in ipairs(guards) do
        if DoesEntityExist(guard) then DeleteEntity(guard) end
    end
end)

CreateThread(function()
    Wait(2000)
    CreateContactPed()
end)
