# Project Brief — Bus Horror (Working Title)

## Source and Status

- Source brief: `D:\roblox projects\ideas\game5.md` (`# Roblox Idea 5`).
- Working repository name: `bus_horror` (official game title is unspecified: `Tên game: ?`).
- Scope of this document: faithful capture of the source brief for initial project scaffolding only. **No gameplay has been implemented and nothing has been published.**

## Premise & Genre

In a small town, a protagonist recovering from prolonged A.I.-driven unemployment applies everywhere and lands a full-time transit driving job. Starting a cheerful shift, passengers at first appear ordinary or lost in thought — until subtle signs show today's route is different from normal.

- **Genres:** Horror + Survival + Puzzle + Racing + Simulator
- **Audience & Tone:** Light horror, 13+ recommended; focused on reflexes and survival skills.

## Core Loop (from `game5.md`)

1. **Action:** Drive (Solo or Duo) an assigned transit route around an open-world island, pick up as many passengers as possible, and stop accurately along designated boarding alignment zones.
2. **Reward:** Earn currency, materials (`nguyên liệu`), accessories (`phụ kiện`), and items (`vật phẩm`, lower drop rate).
3. **Progression:** Obtain and use buffs from rooms (`các phòng`) to improve skills.
4. **Goal:** Survive, complete routes to the final stop, and carry the most passengers; the first player to obtain the **Golden Ticket (`Tấm Vé Vàng`)** wins.

## Fixed Mechanics Specified in `game5.md`

- **Playable Vehicles (3):** Bus (`xe buýt`), Metro train (`tàu metro`), and Tram (`xe điện tram`), each with distinct driving mechanics.
- **Modes:** Solo (`đấu đơn`) and Duo (`đấu đôi`).
- **Passenger NPC Types (5):** Normal (`bình thường`), Vomiting / Intoxicated (`nôn mửa`, drunk/addict signs), Loud / Talkative (`ồn ào nói nhiều`), V.I.P, and Helpful (`giúp đỡ`). Direct interaction is allowed when passengers approach the cockpit/driver cab (`buồng lái`), or in Duo when the non-driving partner walks to them.
- **Vehicle Rules & Rating:**
  - Never exit the vehicle while driving, or lose money and drop materials/accessories/items.
  - Vehicle displays a **0–5 star** rating label across 4 criteria: **Attitude**, **Average speed to pickup stops**, **Vehicle cleanliness**, and **Vehicle facilities**.
- **Open-World Road Traffic:** Multiple road vehicles (motorbike, car, electric vehicle, scooter, etc.) moving at varied speeds. For Bus and Tram, players weave past traffic and can **honk (`tuýt còi`)** or hit/trigger **median barriers (`rào chắn ở giữa đường`)** when present so ahead traffic yields.
- **Puzzle-Simplified Driving & Fault Repair:** **Connect The Dots**, **Wordle**, and **4x4 Sudoku**, with vehicle-specific occurrence rates: **Bus 15%**, **Metro 30%**, **Tram 45%**.
- **Penalty / Bad Mechanics:**
  - NPCs can refuse to board if the vehicle's star rating is below their requirement.
  - Driving outside allowed hours forces bad-passenger rate to **>= 90%** and risks a **reprimand (`khiển trách`)** at the depot (money/item loss); **3 reprimands = lose current job**.
- **Action-Driven Events:**
  - *Good:* +0.5 star on a rating criterion for good impression; 30% chance of a random accessory when stopping to pick up a passenger who missed the vehicle; 10% chance of a random item when saving a passenger from a medical problem.
  - *Bad:* Missing a passenger at a stop triggers >= 3 scares en route to the next stop; failing to save a passenger triggers a 3-minute interrogation that slows travel; failing to answer a passenger's question deducts 0.5 star on a random criterion; colliding with any road vehicle reduces onboard earnings by 10%.
- **Future Update Feature (Out of MVP unless promoted):** Monsters (`quái vật`) on the road (ramming while driving) or boarding the vehicle (melee defense or preventive crafting; split driver/defender roles in Duo).

## UI / Visual Direction

- **Meta + Spatial Interface:** Health and shield appear on hit and fade out.
- **Low-Health Feedback:** At **<= 20% HP**, apply dizziness and progressive red-screen effects.
- **Minimalist Equipment Bar:** Anchored at the bottom of the screen; **press-and-hold** on both **desktop (PC)** and **mobile** displays equipment stats.

## Open Design Items (Not Specified in `game5.md`)

Do not invent gameplay values or systems for these until confirmed:

1. **Official title** (`Tên game: ?`), Roblox universe owner/group, and target platforms/input constraints beyond PC + mobile hold UI.
2. **Metro vs Bus/Tram world integration:** How Metro operates on the island (dedicated underground/elevated tracks vs shared road rules) and exact triggers/time limits for Connect The Dots, Wordle, and 4x4 Sudoku.
3. **Buff rooms (`các phòng`):** Location, room types, buff list, persistence (per-run vs meta-progression).
4. **Survival / Medical / Dialogue details:** Base HP/Shield values, damage sources prior to the Monster future update, medical problem mechanics, and onboard question/answer pools.
5. **Solo vs Duo & Golden Ticket win condition:** Session player count, competitive vs cooperative match structure, exact requirements to earn the Golden Ticket, and Duo role permissions.
6. **Economy & NPC balancing:** Currency values, drop tables, vehicle exit penalty formula, rating thresholds for NPC boarding refusal, allowed shift hours, and exact behavior of V.I.P / Helpful / Loud / Vomiting NPCs.
7. **Persistence, monetization, content policy, and accessibility:** Save schema, DataStore policy, motion/dizziness/flashing accessibility toggles for 13+ light horror.
