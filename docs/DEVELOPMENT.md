# Development

## Setup

```sh
rokit install
wally install
rojo sourcemap default.project.json -o sourcemap.json
wally-package-types --sourcemap sourcemap.json ServerPackages/
rojo serve
```

Then open Studio, press **Connect** in the Rojo plugin and hit Play. To build a place file
instead: `rojo build default.project.json -o miami-neon-run.rbxl`.

## Checks

```sh
stylua --check src tests scripts
selene src tests scripts
lune run scripts/analyze
lune run tests/run
```

CI runs all of them plus a build.

## Architecture

- **The track comes from a seed.** `shared/logic/TrackLayout` generates obstacles, ramps, cash
  and power-ups. Server and client build the same avenue without sending it over the network.
- **The client drives, the server judges.** The client runs `CarMotion` and reports its position
  20 times per second. The server validates it (`TrackValidator`), and decides hits, cash,
  power-ups and the police gap (`RunSim`).
- **The police horde is visual.** The server only sends the cop count and the gap;
  `client/controllers/PoliceController` draws up to 120 pooled cars.
- **Runs are private.** Everyone shares the garage hub; each avenue exists only on its owner's
  client, far to the side of the hub (`WorldController.origin`).
- Balance lives in `shared/config`; pure rules live in `shared/logic` and are covered by `tests/`.
- One entry point per side with two-phase boot (`init`, then `start`).

## Testing in Studio

- The place must be published with API access enabled for DataStores to work. Unpublished,
  nothing is saved.
- While a pass or product has id `0`, Studio simulates the purchase through the same delivery
  code as a real receipt.
