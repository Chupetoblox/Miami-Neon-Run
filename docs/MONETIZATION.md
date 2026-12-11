# Monetization setup

Nothing is created on Roblox yet. Create each item in the Creator Hub, then paste its id into
`src/shared/config/Monetization.luau` (passes, products) or `src/shared/config/Cosmetics.luau`
(`productId`). While an id is `0` the item is not sold on live servers.

## Game passes

| Key | Name | Robux |
|---|---|---|
| `doubleCash` | 2x Cash | 199 |
| `vipGarage` | VIP Garage | 149 |
| `autoCollect` | Auto Collect | 129 |
| `nitroPlus` | Nitro+ | 99 |
| `underglowPack` | Neon Underglow Pack | 79 |

## Developer products

| Key | Name | Robux |
|---|---|---|
| `continueSmall` | Continue (runs under 60 s) | 19 |
| `continueMedium` | Continue (60–150 s) | 39 |
| `continueLarge` | Continue (over 150 s) | 79 |
| `cashSmall` | Cash Stack ($5,000) | 49 |
| `cashMedium` | Cash Briefcase ($28,000) | 199 |
| `cashLarge` | Cash Vault ($140,000) | 699 |
| `boost` | 2x Boost · 15 min | 59 |
| `skipMissions` | New Missions Now | 29 |
| `starterPack` | Starter Pack (one time) | 99 |

## Cosmetic developer products

| Key | Name | Robux |
|---|---|---|
| `skin_lime` | Lime Soda paint | 49 |
| `skin_sunsetchrome` | Sunset Chrome paint | 199 |
| `skin_hologram` | Hologram paint | 799 |
| `skin_goldrush` | Solid Gold paint | 2999 |
| `glow_hotpink` | Hot Pink Glow | 19 |
| `glow_violet` | Violet Glow | 29 |
| `glow_toxic` | Toxic Glow | 49 |
| `trail_neon` | Neon Streak | 79 |
| `trail_sunset` | Sunset Trail | 149 |
| `trail_rainbow` | Aurora Trail | 499 |
| `horn_deep` | Big Rig Horn | 99 |
| `horn_synth` | Synth Horn | 299 |

## Rules the code follows

- `ProcessReceipt` is idempotent and saves before confirming.
- Pass ownership is checked on the server.
- Offers respect `PolicyService` and never use fake timers. There are no paid random items.
