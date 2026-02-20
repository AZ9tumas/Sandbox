

 Let me first gather additional context from related files to understand the full picture.    

Read [](file:///c%3A/Users/rouna/Desktop/Sandbox/src/ServerStorage/UnifiedButtonGenerator.server.luau#1-1), lines 1 to 190

Read [](file:///c%3A/Users/rouna/Desktop/Sandbox/src/ServerStorage/Good/Prices.luau)

Read [](file:///c%3A/Users/rouna/Desktop/Sandbox/src/ServerStorage/Finalization.server.luau)

Read [](file:///c%3A/Users/rouna/Desktop/Sandbox/src/ServerStorage/ButtonGraphModule.luau)

Here's a detailed, line-by-line audit of the description against the actual code.

---

## Claim-by-Claim Verification

### 1. "Validates naming format (e.g., `1_Wall`, `2_Window`)" — **Correct**
The regex at UnifiedButtonGenerator.server.luau is `^(%d+)_([%a%d]+)$`, which accepts one-or-more digits, an underscore, then one-or-more alphanumeric characters. Names like `1_Wall`, `2_Window`, `3_Door2` all match.

### 2. "Validates no duplicate indices" — **Correct**
UnifiedButtonGenerator.server.luau check `indexMap[index]` and insert an error on duplicates.

### 3. "Validates no missing outline numbers" — **Partially Correct, Has a Bug**
UnifiedButtonGenerator.server.luau iterate `for i = 1, #indexMap do` — but `indexMap` is a **sparse table** (keys are arbitrary integers, values are `true`). In Luau, the `#` operator on a sparse table is **not reliable**: for `{[1]=true, [2]=true, [4]=true, [5]=true}`, `#indexMap` could return `2` or `5`, not a guaranteed max. This means **the gap check can silently miss gaps** in exactly the cases where it matters. The validation only works if indices happen to be perfectly contiguous already — i.e., when there's nothing to detect.

### 4. "Creates a `GeneratedButtons` folder" — **Correct**
UnifiedButtonGenerator.server.luau.

### 5. "Creates room-separated button folders" — **Correct, but note:** Folders are created for **every** room in `RoomOrder`, even rooms with no outlines. Empty folders may appear.

### 6. "Renames models to final ID format (`JP_ROOM_TYPE#`)" — **Correct, but has a critical side-effect**
The format string at UnifiedButtonGenerator.server.luau produces e.g. `JP_EN_WALL1`. However, `model.Name = newId` at UnifiedButtonGenerator.server.luau **mutates the original outline models inside the `Outlines` folder**, not a copy. This is a destructive write to source data and is not mentioned in the description.

### 7. "Auto-chains wall buttons globally" — **Misleading**
The chaining at UnifiedButtonGenerator.server.luau sets `UnlockId` for **all outline types** (walls, windows, doors, floors — anything in Outlines), not just walls. The chain walks through rooms in `RoomOrder`, and within each room by ascending index. A `Window` in one room can point to a `Wall` in the previous room. Calling this "wall button chaining" undersells what it does — it's **all-outline global chaining**.

### 8. "Leaves furniture buttons without `UnlockId`" — **Incorrect / Misleading**
This is the biggest inaccuracy. **No furniture buttons are generated at all.** The generation loop at UnifiedButtonGenerator.server.luau only iterates `allOutlineModels`. Furniture from `BUILDINGS_FOLDER` is counted during validation (UnifiedButtonGenerator.server.luau) and shown in the preview, but **zero furniture buttons are ever created**. The preview at UnifiedButtonGenerator.server.luau misleadingly reports "Total Buttons" as `outlineCount + furnitureCount`, overstating actual output.

### 9. "Does NOT assign prices" — **Correct**
No price logic exists here. Prices are applied later by Finalization.server.luau using the Prices table.

### 10. "This stage converts structure into a machine-readable progression base" — **Broadly correct**, but see issues below.

---

## Issues Not Mentioned in the Description

| # | Issue | Severity |
|---|-------|----------|
| **A** | **"Atomic" rollback is incomplete.** On failure, the `pcall` block ([line 125](src/ServerStorage/UnifiedButtonGenerator.server.luau#L125)) only destroys the `GeneratedButtons` folder. But outline models that were already **renamed** (`model.Name = newId`) inside the `Outlines` folder are **not reverted**. Source data is left partially corrupted. The `ChangeHistoryService` waypoints allow Studio Ctrl+Z, but programmatic rollback is broken. | High |
| **B** | **Preview total is inflated.** `furnitureCount` is added to the preview total but furniture buttons are never created. The printed "Total Buttons" number will be higher than actual output. | Medium |
| **C** | **`SetPrimaryPartCFrame` is deprecated.** UnifiedButtonGenerator.server.luau uses `SetPrimaryPartCFrame`. Roblox deprecated this in favor of `Model:PivotTo()`. It still works but may be removed. | Low |
| **D** | **Script placement vs. execution.** This is a `.server.luau` in `ServerStorage`. Scripts in ServerStorage don't auto-run in Roblox. It uses `ChangeHistoryService` (plugin-only API), so it's clearly meant for plugin/command-bar execution — but the file extension and location could confuse someone expecting it to run automatically. | Low |
| **E** | **Sparse table `#` bug** (detailed in claim 3 above). The gap-detection logic is fundamentally unreliable for non-contiguous indices. | High |
| **F** | **No validation that `SampleButton` has a `PrimaryPart`.** If `SampleButton` lacks a PrimaryPart, `SetPrimaryPartCFrame` will silently do nothing, placing buttons at origin. | Medium |
| **G** | **`DisplayName` attribute stores raw `partType` (e.g., "Wall") but the ID uppercases it (`WALL`).** The UI label via `NameLabel` gets the un-uppercased version. This is probably intentional but worth noting the inconsistency. | Info |

---

## Summary

The description is **mostly accurate on what the script validates**, but has two significant factual errors:
1. Chaining applies to **all outlines**, not just walls.
2. Furniture buttons **don't exist** after this script runs — they aren't "left without UnlockId," they simply aren't created.

And three important omissions:
- The rollback is **not truly atomic** (source models get renamed even on failure).
- The gap-detection validation has a **Luau `#` sparse-table bug** that can miss gaps.
- The preview output **overcounts** by including furniture that never gets buttons.