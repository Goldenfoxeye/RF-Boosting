local RSGCore = exports['rsg-core']:GetCoreObject()

local RESOURCE = GetCurrentResourceName()
local CLASS_ORDER = { 'D', 'C', 'B', 'A', 'S' }

local ActiveJobs = {}    -- [src] = job
local PendingOffers = {} -- [src] = { offers, citizenid, createdAt }
local Cooldowns = {}     -- [citizenid] = os.time() of last accepted contract
local XPCache = {}       -- [citizenid] = xp
local SourceCitizen = {} -- [src] = citizenid (for cleanup on disconnect)
local jobCounter = 0

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function DebugPrint(fmt, ...)
    if Config.Debug then
        print(('[%s] ' .. fmt):format(RESOURCE, ...))
    end
end

local function Warn(fmt, ...)
    print(('^3[%s] ' .. fmt .. '^7'):format(RESOURCE, ...))
end

local function Notify(src, message, notifyType)
    TriggerClientEvent('rf-boosting:client:notify', src, message, notifyType or 'primary')
end

local function GetPlayer(src)
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return nil end

    local citizenid = Player.PlayerData.citizenid
    SourceCitizen[src] = citizenid
    return Player, citizenid
end

--- Ends a job server-side and tells the client to clean up.
local function FailJob(src, message)
    ActiveJobs[src] = nil
    TriggerClientEvent('rf-boosting:client:jobFailed', src, message)
end

local function IsJobExpired(job)
    return os.time() - job.startedAt >= Config.JobTimer
end

local function GetCooldownRemaining(citizenid)
    local last = Cooldowns[citizenid]
    if not last then return 0 end
    return math.max(0, Config.JobCooldown - (os.time() - last))
end

local function ToVec3(v)
    return vector3(v.x, v.y, v.z)
end

---------------------------------------------------------------------------
-- XP / progression
---------------------------------------------------------------------------
local function GetXP(citizenid)
    local xp = XPCache[citizenid]
    if xp == nil then
        xp = MySQL.scalar.await('SELECT xp FROM horseboosting_xp WHERE citizenid = ?', { citizenid }) or 0
        XPCache[citizenid] = xp
    end
    return xp
end

local function AddXP(citizenid, amount)
    local xp = GetXP(citizenid) + amount
    XPCache[citizenid] = xp

    MySQL.insert(
        'INSERT INTO horseboosting_xp (citizenid, xp) VALUES (?, ?) ON DUPLICATE KEY UPDATE xp = xp + ?',
        { citizenid, amount, amount }
    )

    return xp
end

local function GetPlayerClass(xp)
    local current = CLASS_ORDER[1]
    for _, className in ipairs(CLASS_ORDER) do
        if xp >= Config.Classes[className].minXP then
            current = className
        end
    end
    return current
end

local function RollJobType()
    return math.random(1, 100) <= Config.HorseChance and 'horse' or 'wagon'
end

local function PickModel(jobType, className)
    local pool = (jobType == 'horse' and Config.HorseModels or Config.WagonModels)[className]
    return pool[math.random(1, #pool)]
end

local function GetXPReward(jobType)
    return jobType == 'horse' and Config.XP.CompleteHorse or Config.XP.CompleteWagon
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
RegisterNetEvent('rf-boosting:server:requestOffers', function()
    local src = source
    local Player, citizenid = GetPlayer(src)
    if not Player then return end

    local job = ActiveJobs[src]
    if job then
        if not IsJobExpired(job) then
            return Notify(src, 'You already have a boost job.', 'error')
        end
        ActiveJobs[src] = nil
    end

    local remaining = GetCooldownRemaining(citizenid)
    if remaining > 0 then
        return Notify(src, ('The contact has no work for you yet. Try again in %d seconds.'):format(remaining), 'error')
    end

    local className = GetPlayerClass(GetXP(citizenid))
    local classData = Config.Classes[className]

    local offers, publicOffers = {}, {}
    for i = 1, Config.OfferCount do
        local jobType = RollJobType()
        local entry = PickModel(jobType, className)

        offers[i] = {
            type = jobType,
            class = className,
            model = entry.model,
            rewardMin = classData.reward.min,
            rewardMax = classData.reward.max,
            guards = classData.guards,
            xpReward = GetXPReward(jobType),
        }

        -- Only what the menu needs goes to the client.
        publicOffers[i] = {
            type = jobType,
            class = className,
            label = entry.label,
            rewardMin = classData.reward.min,
            rewardMax = classData.reward.max,
            guards = classData.guards,
            xpReward = offers[i].xpReward,
        }
    end

    PendingOffers[src] = { offers = offers, citizenid = citizenid, createdAt = os.time() }
    TriggerClientEvent('rf-boosting:client:showOffers', src, publicOffers)
end)

RegisterNetEvent('rf-boosting:server:selectOffer', function(offerIndex)
    local src = source
    local Player, citizenid = GetPlayer(src)
    if not Player then return end

    local pending = PendingOffers[src]
    PendingOffers[src] = nil

    if not pending or pending.citizenid ~= citizenid or os.time() - pending.createdAt > Config.OfferExpiry then
        return Notify(src, 'That offer has expired. Ask again.', 'error')
    end

    if ActiveJobs[src] then
        return Notify(src, 'You already have a boost job.', 'error')
    end

    local index = tonumber(offerIndex)
    index = index and math.tointeger(index)
    local offer = index and pending.offers[index]
    if not offer then
        return Notify(src, 'Invalid selection.', 'error')
    end

    jobCounter = jobCounter + 1
    local jobId = ('%d-%d-%d'):format(src, os.time(), jobCounter)
    local spawnCoords = Config.TargetLocations[math.random(1, #Config.TargetLocations)]

    ActiveJobs[src] = {
        id = jobId,
        citizenid = citizenid,
        class = offer.class,
        type = offer.type,
        spawnCoords = spawnCoords,
        reward = math.random(offer.rewardMin, offer.rewardMax),
        xpReward = offer.xpReward,
        startedAt = os.time(),
        stolenAt = nil,
        netId = nil,
    }
    Cooldowns[citizenid] = os.time()

    DebugPrint('Player %s accepted job %s (class %s %s)', src, jobId, offer.class, offer.type)

    TriggerClientEvent('rf-boosting:client:startJob', src, {
        jobId = jobId,
        class = offer.class,
        type = offer.type,
        model = offer.model,
        spawnCoords = spawnCoords,
        guards = offer.guards,
    })
end)

RegisterNetEvent('rf-boosting:server:markStolen', function(jobId, netId)
    local src = source
    local job = ActiveJobs[src]
    if not job or job.id ~= jobId or job.stolenAt then return end

    local playerCoords = GetEntityCoords(GetPlayerPed(src))
    local distance = #(playerCoords - ToVec3(job.spawnCoords))

    if distance > Config.StealRadius then
        Warn('Player %s reported a steal %.1fm from the spawn point (job %s)', src, distance, jobId)
        return FailJob(src, 'Boost failed! The contact got suspicious.')
    end

    job.stolenAt = os.time()
    job.netId = tonumber(netId)
    DebugPrint('Player %s stole target for job %s', src, jobId)
end)

RegisterNetEvent('rf-boosting:server:completeJob', function(jobId)
    local src = source
    local Player, citizenid = GetPlayer(src)
    if not Player then return end

    local job = ActiveJobs[src]
    if not job or job.id ~= jobId then return end

    if job.citizenid ~= citizenid then
        return FailJob(src, 'Invalid boost job.')
    end

    if IsJobExpired(job) then
        return FailJob(src, 'Boost failed! Time ran out.')
    end

    if not job.stolenAt then
        Warn('Player %s tried to complete job %s without stealing the target', src, jobId)
        return FailJob(src, 'Boost failed! The fence never saw the goods.')
    end

    local maxDistance = Config.DeliveryRadius + Config.DeliveryTolerance
    local playerCoords = GetEntityCoords(GetPlayerPed(src))
    if #(playerCoords - Config.Dropoff) > maxDistance then
        return FailJob(src, 'You are too far from the dropoff.')
    end

    local travelDistance = #(ToVec3(job.spawnCoords) - Config.Dropoff)
    local minSeconds = travelDistance / Config.MaxTravelSpeed
    local elapsed = os.time() - job.stolenAt
    if elapsed < minSeconds then
        Warn('Player %s delivered job %s in %ds (minimum %ds)', src, jobId, elapsed, math.floor(minSeconds))
        return FailJob(src, 'Boost failed! The fence didn\'t buy it.')
    end

    -- If the target is networked and visible to the server, make sure it actually arrived.
    if job.netId then
        local entity = NetworkGetEntityFromNetworkId(job.netId)
        if entity and entity ~= 0 and DoesEntityExist(entity) and #(GetEntityCoords(entity) - Config.Dropoff) > maxDistance then
            return FailJob(src, 'You need to bring the target with you.')
        end
    end

    ActiveJobs[src] = nil

    Player.Functions.AddMoney('cash', job.reward, 'rf-boosting-payment')
    local newXP = AddXP(citizenid, job.xpReward)

    TriggerClientEvent('rf-boosting:client:jobComplete', src, job.reward, job.xpReward, GetPlayerClass(newXP))
    DebugPrint('Player %s completed job %s | reward $%s | xp +%s', src, jobId, job.reward, job.xpReward)
end)

RegisterNetEvent('rf-boosting:server:abandonJob', function(jobId)
    local src = source
    local job = ActiveJobs[src]
    if job and (jobId == nil or job.id == jobId) then
        ActiveJobs[src] = nil
        DebugPrint('Player %s abandoned job %s', src, job.id)
    end
end)

RegisterNetEvent('rf-boosting:server:checkXP', function()
    local src = source
    local Player, citizenid = GetPlayer(src)
    if not Player then return end

    local xp = GetXP(citizenid)
    Notify(src, ('Boosting reputation: %d XP | Class %s'):format(xp, GetPlayerClass(xp)), 'primary')
end)

---------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------
AddEventHandler('onResourceStart', function(resourceName)
    if resourceName ~= RESOURCE then return end

    local ok, err = pcall(MySQL.query.await, [[
        CREATE TABLE IF NOT EXISTS `horseboosting_xp` (
            `citizenid` VARCHAR(50) NOT NULL,
            `xp` INT NOT NULL DEFAULT 0,
            PRIMARY KEY (`citizenid`)
        )
    ]])

    if not ok then
        Warn('Failed to create horseboosting_xp table: %s', err)
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    local citizenid = SourceCitizen[src]

    ActiveJobs[src] = nil
    PendingOffers[src] = nil
    SourceCitizen[src] = nil

    -- XP is persisted on every change, so the cache can simply be dropped.
    if citizenid then
        XPCache[citizenid] = nil
    end
end)
