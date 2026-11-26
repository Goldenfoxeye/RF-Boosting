# RF-Boosting

**Ravens Forge — Horse & Wagon Boosting for RedM (RSG Core)**

Take stolen-goods contracts from a shady contact, track down a guarded horse or wagon somewhere on the map, steal it, and deliver it to the fence for cash and boosting reputation. Climb from Class D up to Class S for bigger payouts, rarer targets, and heavier guards.

---

## Features

- **5 reputation classes** (D → S) with scaling rewards, rarer targets, and more guards
- **Horse and wagon contracts** chosen from a menu of offers
- **36 target locations** across the map, plus a timed delivery window
- **Persistent XP** stored in MySQL, so progress survives restarts and reconnects
- **Server-authoritative validation.** Payouts are checked against where the player was when they stole the target, how far they travelled, and how long it took.
- **Contract cancelling** at the contact NPC
- **ox_target** interaction and **ox_lib** menus/notifications
- Everything configurable in `config.lua`

---

## Requirements

| Resource | Link |
|---|---|
| rsg-core | https://github.com/Rexshack-RedM/rsg-core |
| ox_lib | https://github.com/overextended/ox_lib |
| ox_target | https://github.com/overextended/ox_target |
| oxmysql | https://github.com/overextended/oxmysql |

**OneSync is recommended.** It enables the extra server-side check that the stolen horse or wagon actually reached the dropoff. The script still works without it; that one check is just skipped.

---

## Installation

### 1. Download

Download the latest release (or **Code → Download ZIP**) and extract it.

> **Important:** GitHub ZIPs extract as `RF-Boosting-main`. Rename the folder to **`RF-Boosting`**.

### 2. Add to your resources

Place the `RF-Boosting` folder in your server's `resources` directory, for example:

```
resources/
└── [crime]/
    └── RF-Boosting/
```

### 3. Database

The script **creates its table automatically** the first time it starts. If you'd rather create it yourself, run `install/horse_boosting.sql` against your database:

```sql
CREATE TABLE IF NOT EXISTS `horseboosting_xp` (
    `citizenid` VARCHAR(50) NOT NULL,
    `xp` INT NOT NULL DEFAULT 0,
    PRIMARY KEY (`citizenid`)
);
```

### 4. server.cfg

Make sure the dependencies start **before** RF-Boosting:

```cfg
ensure oxmysql
ensure ox_lib
ensure rsg-core
ensure ox_target

ensure RF-Boosting
```

### 5. Restart

Restart your server (or run `refresh` then `ensure RF-Boosting`). Look for the contact NPC near the fence at the default location (`-1420.32, -2197.03`), or wherever you moved it in the config.

---

## How It Works (for players)

1. **Visit the contact** and choose **Ask About Boost Work**.
2. **Pick a contract** from the list. Each shows the target, class, reward range, guard count, and XP.
3. **Find the target.** A blip marks its location. Higher classes are protected by armed guards.
4. **Steal it.** Mount the horse or get in the wagon's driver seat. The blip switches to the dropoff.
5. **Deliver it** to the fence before the timer runs out to get paid and earn XP.

Players can also **Check Boosting Reputation** or **Cancel Current Contract** at the contact.

### Default classes

| Class | XP needed | Reward | Guards |
|---|---|---|---|
| D | 0 | $8 – $15 | 0 |
| C | 100 | $18 – $30 | 1 |
| B | 300 | $35 – $55 | 2 |
| A | 650 | $65 – $90 | 4 |
| S | 1200 | $125 – $200 | 8 |

Horses grant **15 XP**, wagons **25 XP**.

---

## Configuration

All settings live in `config.lua`.

| Option | Default | Description |
|---|---|---|
| `Config.Debug` | `false` | Verbose console logging. Keep off in production. |
| `Config.ContactPed` | ticket seller @ fence | Contact NPC model and position (`vector4`). |
| `Config.Dropoff` | near fence | Delivery point (`vector3`). |
| `Config.DeliveryRadius` | `6.0` | How close (m) the player must get to the dropoff. |
| `Config.DeliveryTolerance` | `10.0` | Extra metres the server allows for latency. |
| `Config.OfferCount` | `6` | Contracts shown per visit. |
| `Config.HorseChance` | `55` | % chance each offer is a horse instead of a wagon. |
| `Config.OfferExpiry` | `120` | Seconds the offer menu stays valid. |
| `Config.JobCooldown` | `120` | Seconds between accepted contracts (per character). |
| `Config.JobTimer` | `1800` | Seconds to complete a contract. |
| `Config.StealRadius` | `100.0` | Max distance (m) from the spawn point when the target is taken. |
| `Config.MaxTravelSpeed` | `20.0` | Fastest believable travel speed (m/s) for the anti-cheat timer. |
| `Config.XP` | 15 / 25 | XP per horse / wagon delivery. |
| `Config.Classes` | see table above | XP thresholds, reward ranges and guard counts. |
| `Config.TargetLocations` | 36 spots | Possible target spawn points (`vector4`). |
| `Config.HorseModels` / `Config.WagonModels` | per class | Target models and display labels. |
| `Config.GuardModels` | 3 models | Guard ped models. |
| `Config.GuardWeapon` | Cattleman Revolver | Weapon given to guards. |
| `Config.GuardSpread` | `8` | How far (m) guards scatter around the target. |

### Adding targets

Add a spawn point to `Config.TargetLocations`:

```lua
vector4(x, y, z, heading),
```

Add a model to a class:

```lua
Config.HorseModels.B = {
    { model = `a_c_horse_mustang_grullodun`, label = 'Mustang' },
    { model = `a_c_horse_nokota_blueroan`, label = 'Nokota' },
    { model = `a_c_horse_kentuckysaddle_black`, label = 'Kentucky Saddler' }, -- new
}
```

Every class needs at least one horse and one wagon model.

---

## Integration

Other resources (radial menus, phones, etc.) can open the contract menu or show reputation by triggering these **client-side local events**:

```lua
TriggerEvent('rf-boosting:client:requestJob')  -- open contract offers
TriggerEvent('rf-boosting:client:checkXP')     -- show reputation
```

---

## Anti-Exploit Notes

Payouts are decided entirely on the server. A delivery is rejected if:

- the player wasn't within `StealRadius` of the target's spawn when they took it,
- they never reported stealing the target,
- they arrived faster than `distance / MaxTravelSpeed` allows,
- they aren't at the dropoff, or (with OneSync) the target isn't either,
- the contract expired or belongs to a different character.

Rejections are logged to the server console as yellow warnings. If legitimate players are being flagged, raise `MaxTravelSpeed` or `StealRadius`.

---

## Troubleshooting

**The contact NPC doesn't appear**
- Check that the resource started without errors in the server and F8 consoles.
- Make sure `ox_target` starts before `RF-Boosting`.
- Turn on `Config.Debug = true` and check the F8 console for model-load errors.

**"No such export" / `GetCoreObject` errors**
- `rsg-core` isn't started, or starts after this resource. Fix the order in `server.cfg`.

**XP isn't saving**
- Check that `oxmysql` is connected (`mysql_connection_string` in `server.cfg`).
- Look for `Failed to create horseboosting_xp table` in the server console.

**Deliveries fail with "The fence didn't buy it"**
- The anti-cheat travel-time check fired. Raise `Config.MaxTravelSpeed`.

**"Target failed to spawn"**
- A model in your config is invalid. Turn on debug to see which one.

---

## Credits

- **Author:** Goldenfoxeye
- **Server:** Ravens Forge
