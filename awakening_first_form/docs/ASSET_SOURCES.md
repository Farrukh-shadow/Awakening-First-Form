# Asset sources and licences

This document separates original art already included in the repository from public free packs that can be integrated in future map passes.

## Original assets included in v0.9.0

These project-specific SVGs are included directly in the repository:

### Forest and terrain
- `assets/environment/forest_ground_v070.svg` — 3072×1800 grass field with pixel-textured dirt paths, stream, flowers and stones.
- `assets/environment/tree_oak_v070.svg` — broadleaf oak.
- `assets/environment/tree_pine_v070.svg` — pine tree.
- `assets/environment/tree_blossom_v070.svg` — flowering tree.

### Creatures and NPCs
- `assets/characters/forest_slime_sheet.svg`
- `assets/characters/moss_wolf_sheet.svg`
- `assets/characters/spore_shroom_sheet.svg`
- `assets/characters/thorn_beetle_sheet.svg`
- `assets/characters/ruin_guardian_sheet.svg`
- `assets/characters/elder_npc_sheet.svg`
- `assets/characters/merchant_npc_sheet.svg`
- `assets/characters/blacksmith_npc_sheet.svg`

The creature sheets use four horizontal frames. NPC sheets have four idle poses.

### Buildings and prologue
- `assets/structures/house.svg`
- `assets/structures/workshop.svg`
- `assets/structures/watchtower.svg`
- `assets/structures/town_hall.svg`
- `assets/environment/prologue_cave.svg`

These original assets are part of Awakening: First Form and are not copied from the candidate packs below.

## Reviewed free packs (CC0)

The official pack pages list the following licences and contents. These are recommended sources for expanding the world, not files bundled in the current build.

- **Mini Meadow by myobln** — 16×16 CC0-1.0 nature tiles: seamless grass, dirt, sand and stone, four water frames, shore/path autotiles and small props. [Official itch.io page](https://myobln.itch.io/game-assets).
- **Tiny RPG Adventure by ansimuz** — CC0 16×16 top-down tiles, level props, an animated four-direction hero, two forest enemies, items and effects. [Official itch.io page](https://ansimuz.itch.io/tiny-rpg-forest). Note: some separately listed expansions may require payment; use only the free files included in the base download.
- **Tiny RPG Fantasy by ansimuz** — CC0 16×16 town set with trees, rivers, ponds, paths, buildings, props and NPC sprite sheets. [Official itch.io page](https://ansimuz.itch.io/tiny-rpg-town).
- **Tiny Dungeon by Kenney** — CC0 1.0 Universal, 130+ sprites including dungeon tiles, weapons, items and characters. [Official itch.io page](https://kenney-assets.itch.io/tiny-dungeon).

## Integration note

The v0.9.0 forest and cavern terrain, tree, monster and NPC art currently used by the game is original SVG art made for this repository. The third-party packs above have been researched and licence-checked, but their ZIP archives have **not** been imported into the project yet. This avoids silently mixing a top-down tile set with the current angled/isometric-style map before its tile scale, grid and art palette have been aligned. Their sources are recorded here so they can be integrated as coherent forest, village and dungeon regions in a later pass.
