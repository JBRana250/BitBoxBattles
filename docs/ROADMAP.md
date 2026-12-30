\# BitBoxBattles Roadmap



\## Vision

Hybrid incremental \*\*Barracks\*\* management game + physics-based auto-battler roguelike (\*\*Expedition Mode\*\*).



\## Milestones

\- \*\*M1 — Barracks \& Incremental Base\*\*

&#x20; - Strict location invariant: `location: 'barracks' | { arenaId }`, drag-locked when `inCombat === true`.

&#x20; - Multi-arena dashboard + Barracks roster strip (location, status, live HP bar, slot cap).

&#x20; - Seeded Rolls 1–3 (Anchor -> Synergy Partner with HP%/ATK% bonus -> Flex), then weighted RNG from Roll 4+.

&#x20; - Infinite timed auto-respawning enemy waves; all gold goes to the player.

&#x20; - Persistent HP across rounds; high passive regen in Barracks, low regen between rounds in Arena, strength-scaled respawn timers.

&#x20; - Unfiltered live hot-drops (instant-KO allowed) and immediate mid-fight Speed/Power upgrades.

&#x20; - Exact-copy merging (takes higher upgrade level, snaps result to Barracks, teaches M2 merge loop) + selling (% refund of total cumulative acquisition + upgrade cost).

\- \*\*M2 — Expedition Mode \& Completion Marks\*\*

&#x20; - Shared merge rules across Barracks and runs.

&#x20; - TBOI-style completion marks (endings + synergy/archetype axes) with difficulty tiers and cascade unlocks.

\- \*\*M3 — Reactive Mechanics\*\*

&#x20; - Telegraphed hazards and high-cooldown velocity/impulse abilities.

