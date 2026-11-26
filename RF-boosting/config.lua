Config = {}

-- Prints verbose logs to the client/server console. Keep false in production.
Config.Debug = false

---------------------------------------------------------------------------
-- Contact & dropoff
---------------------------------------------------------------------------
Config.ContactPed = {
    model = `s_m_m_sdticketseller_01`,
    coords = vector4(-1420.32, -2197.03, 43.42, 265.35), -- Near fence
}

Config.Dropoff = vector3(-1408.91, -2185.75, 43.77)
Config.DeliveryRadius = 6.0      -- metres; client-side delivery trigger
Config.DeliveryTolerance = 10.0  -- extra metres the server allows for latency

---------------------------------------------------------------------------
-- Contracts
---------------------------------------------------------------------------
Config.OfferCount = 6       -- contracts shown per visit
Config.HorseChance = 55     -- % chance an offer is a horse (otherwise a wagon)
Config.OfferExpiry = 120    -- seconds a menu of offers stays valid
Config.JobCooldown = 120    -- seconds between accepted contracts (per character)
Config.JobTimer = 1800      -- seconds to complete a contract

---------------------------------------------------------------------------
-- Anti-exploit
---------------------------------------------------------------------------
-- Player must be within this many metres of the spawn point when they take the target.
Config.StealRadius = 100.0
-- Fastest believable straight-line travel speed (m/s). Deliveries faster than
-- distance / speed are rejected. Raise it if legit players get flagged.
Config.MaxTravelSpeed = 20.0

---------------------------------------------------------------------------
-- Progression
---------------------------------------------------------------------------
Config.XP = {
    CompleteHorse = 15,
    CompleteWagon = 25,
}

Config.Classes = {
    D = { minXP = 0,    reward = { min = 8,   max = 15 },  guards = 0 },
    C = { minXP = 100,  reward = { min = 18,  max = 30 },  guards = 1 },
    B = { minXP = 300,  reward = { min = 35,  max = 55 },  guards = 2 },
    A = { minXP = 650,  reward = { min = 65,  max = 90 },  guards = 4 },
    S = { minXP = 1200, reward = { min = 125, max = 200 }, guards = 8 },
}

---------------------------------------------------------------------------
-- Targets
---------------------------------------------------------------------------
Config.TargetLocations = {
    vector4(-5978.95, -3263.16, -21.69, 231.15),
    vector4(-5524.42, -3023.64, -1.93, 202.34),
    vector4(-5834.56, -3731.43, -25.49, 59.81),
    vector4(-4822.72, -2735.79, -14.71, 232.19),
    vector4(-3554.86, -3033.76, 11.89, 333.51),
    vector4(-3405.92, -3295.36, -5.53, 103.97),
    vector4(-1441.05, -2304.08, 43.32, 196.79),
    vector4(-976.32, -1308.85, 51.57, 200.84),
    vector4(-1848.39, -1728.93, 108.7, 5.46),
    vector4(-1964.19, -1649.7, 117.17, 13.82),
    vector4(-1588.29, -900.33, 84.99, 30.94),
    vector4(-1782.67, -439.13, 155.24, 96.87),
    vector4(-1673.65, -318.1, 171.2, 52.13),
    vector4(-1425.45, -210.93, 102.27, 260.3),
    vector4(-2259.83, 701.95, 122.27, 236.88),
    vector4(-2539.11, 436.56, 147.35, 74.68),
    vector4(-1894.01, 1344.95, 200.86, 223.8),
    vector4(-856.49, 316.82, 95.73, 345.35),
    vector4(-1319.36, 2485.91, 310.0, 347.45),
    vector4(-564.09, 2686.07, 319.57, 271.94),
    vector4(-615.21, -6.74, 86.71, 120.46),
    vector4(-346.04, -135.43, 48.33, 250.85),
    vector4(471.35, 699.15, 116.17, 83.34),
    vector4(567.26, 632.12, 112.6, 147.05),
    vector4(32.17, 1328.96, 173.5, 272.44),
    vector4(144.12, 1396.52, 165.64, 161.51),
    vector4(8.89, 958.01, 209.72, 191.7),
    vector4(-188.92, 306.03, 96.77, 335.6),
    vector4(176.33, 331.5, 119.96, 214.24),
    vector4(1145.72, 522.71, 97.56, 264.74),
    vector4(2556.15, 788.03, 75.67, 151.09),
    vector4(2979.89, 1449.34, 45.51, 103.42),
    vector4(2862.69, 1110.55, 43.26, 178.06),
    vector4(2937.66, 573.2, 44.7, 346.08),
    vector4(2815.48, 262.84, 47.87, 58.45),
    vector4(2567.09, -61.68, 50.07, 195.23),
}

Config.HorseModels = {
    D = {
        { model = `a_c_mule_01`, label = 'Mule' },
        { model = `a_c_donkey_01`, label = 'Donkey' },
    },
    C = {
        { model = `a_c_horse_tennesseewalker_chestnut`, label = 'Tennessee Walker' },
        { model = `a_c_horse_americanstandardbred_black`, label = 'American Standardbred' },
    },
    B = {
        { model = `a_c_horse_mustang_grullodun`, label = 'Mustang' },
        { model = `a_c_horse_nokota_blueroan`, label = 'Nokota' },
    },
    A = {
        { model = `a_c_horse_turkoman_gold`, label = 'Turkoman' },
        { model = `a_c_horse_ardennes_irongreyroan`, label = 'Ardennes' },
    },
    S = {
        { model = `a_c_horse_arabian_white`, label = 'Arabian' },
        { model = `a_c_horse_missourifoxtrotter_silverdapplepinto`, label = 'Missouri Fox Trotter' },
    },
}

Config.WagonModels = {
    D = {
        { model = `cart01`, label = 'Cart' },
        { model = `cart02`, label = 'Utility Cart' },
    },
    C = {
        { model = `wagon02x`, label = 'Covered Wagon' },
        { model = `wagon03x`, label = 'Supply Wagon' },
    },
    B = {
        { model = `coach2`, label = 'Coach' },
        { model = `wagon05x`, label = 'Hunter Wagon' },
    },
    A = {
        { model = `stagecoach001x`, label = 'Stagecoach' },
        { model = `coach3`, label = 'Luxury Coach' },
    },
    S = {
        { model = `stagecoach004x`, label = 'Armored Stagecoach' },
        { model = `wagonarmoured01x`, label = 'Armored Wagon' },
    },
}

---------------------------------------------------------------------------
-- Guards
---------------------------------------------------------------------------
Config.GuardModels = {
    `s_m_m_valdeputy_01`,
    `s_m_m_bwmworker_01`,
    `s_m_m_dispatchpolice_01`,
}

Config.GuardWeapon = `WEAPON_REVOLVER_CATTLEMAN`
Config.GuardSpread = 8 -- metres guards are scattered around the target
