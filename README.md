[English](README.md) | [简体中文](README.zh-CN.md)

# XXSX Web Games

Static browser game hub (10 playable HTML5 games, mobile-first and desktop-friendly, zero backend required) and standalone Godot desktop game source repository (`desktop/stormline-black-tide/`).

- **Live Hub**: [Open XXSX Web Games](https://neon-drift-roguelite.xxsxjt.chatgpt.site)
- **Repository**: [xxsxjt/xxsx-web-games](https://github.com/xxsxjt/xxsx-web-games)

## Included Browser Games (10 Titles)

| Game | Genre | Entry |
| --- | --- | --- |
| Neon Drift (霓虹突围) | Bullet-hell Roguelite (10-wave / endless) | `play.html#game/expedition` |
| Border Tactics: Lost Station | 3-compartment squad tactics | `play.html#game/border` |
| Signal Relay | Tower defense (3 maps / 12 waves) | `play.html#game/relay` |
| Echo Lab | Deckbuilder (9 nodes / 12 cards) | `play.html#game/lab` |
| Deep Salvage | 3-deck wreck exploration | `play.html#game/salvage` |
| Blackbox Decode | 18-level circuit campaign | `play.html#game/blackbox` |
| Shell Heist | 3-bay / 4-shell puzzle | `games/shell-heist.html` |
| Borrowed Seconds | 6-room 10-beat echo puzzle | `games/borrowed-seconds.html` |
| Overprint Order | A01–A06 layer-overprint puzzle | `games/overprint.html#level/01` |
| Ember Convoy | Fleet tactics & extraction | `games/ember-convoy.html` |

## Standalone Desktop Project

- **Stormline: Black Tide** (`desktop/stormline-black-tide/`): Godot 4.3 Compatibility Windows x64 inertial tow-salvage game (independent from the web `npm` build).

## Web Development

```sh
npm ci
npm run dev
npm run build
npm test
```

## Governance & Compliance

- [NOTICE.md](./NOTICE.md) — Original authorship, public references & non-affiliation notice
- [CONTRIBUTING.md](./CONTRIBUTING.md) — Contribution & bilingual documentation guidelines
- [SECURITY.md](./SECURITY.md) — Security policy & issue reporting
- [CHANGELOG.md](./CHANGELOG.md) — Version history
- [LICENSE](./LICENSE) — GNU AGPLv3
