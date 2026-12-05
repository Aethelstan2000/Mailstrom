# Mailstrom — Software Design Specification

**Document version:** 1.0  
**Project:** Mailstrom  
**Target:** World of Warcraft Forever  
**Current addon version:** 0.1.0 (first test build)  
**Interface version:** 16001 (verify against target client at release time)  
**Author:** Aethelstan Eluneweald of The Iceni  
**Status:** Requirements baseline; implementation not yet verified in-game

## 1. Purpose

Mailstrom is a lightweight addon that makes it easier to mail crafting materials between characters. It adds category buttons to the game's existing **Send Mail** interface, letting a player attach matching items from their bags without manually selecting each stack.

The addon is inspired by the *functionality* of Postal's QuickAttach feature, but must use original code and must not depend on Postal.

**Design principle:** A small, safe utility that assists the player. The player always reviews and sends the mail manually.

## 2. Scope and priorities

The first release contains category-based attachment only. Do not add unrelated mailbox features while implementing or fixing v0.1.x.

Priority legend:
- **MUST:** required for a usable first release.
- **SHOULD:** desirable if straightforward, but not at the expense of correct attachment behaviour.
- **LATER:** explicitly outside the initial release.

## 3. Functional requirements

| ID | Priority | Requirement |
| --- | --- | --- |
| FR-01 | MUST | Show a Mailstrom panel immediately to the **right** of the standard mailbox frame, anchored so it moves with that frame. |
| FR-02 | MUST | Show the panel only while the **Send Mail** tab is active. Hide it on Inbox, other tabs and mailbox close. |
| FR-03 | MUST | Provide eight vertically stacked **text** buttons: Cloth, Herbs, Cooking, Ore, Bars, Leather, Enchanting, Gems. |
| FR-04 | MUST | When a category button is clicked, inspect eligible items in the backpack, then equipped bags in normal bag/slot order. |
| FR-05 | MUST | Attach matching **whole stacks** only; do not split, merge or reorder stacks. |
| FR-06 | MUST | Preserve existing attachments, including those from other categories, and only fill available attachment slots. |
| FR-07 | MUST | Stop when the outgoing mail's attachment limit is reached or no further eligible stacks are available. Use the client's actual attachment limit. |
| FR-08 | MUST | Do not attach soulbound, locked, otherwise non-mailable or clearly unrelated items. Avoid dangerous guesses when classification is uncertain. |
| FR-09 | MUST | Never send mail automatically and never change the recipient, subject, message or money/COD fields. |
| FR-10 | MUST | Do nothing destructive when the cursor already holds an item, when the mailbox is unavailable, or when the client refuses an attachment operation. |
| FR-11 | MUST | Only report a stack as successfully attached when its presence in outgoing-mail attachments has been confirmed. |
| FR-12 | MUST | Allow the user to click multiple categories to fill remaining slots without removing earlier attachments. |
| FR-13 | SHOULD | Provide concise chat feedback for success, no matching items, full mail and meaningful failures; avoid chat spam. |
| FR-14 | SHOULD | Keep item-classification logic independent of the button layout so text buttons can become game icons later. |
| FR-15 | MUST | Remain compatible with the WoW Forever client and supported addon APIs; do not assume retail APIs behave identically. |

### 3.1 Material classification rules

The intended classification is based on an item's **use as a crafting material**, not merely whether it has been processed. Use reliable client item metadata, with validated exceptions where necessary.

| Button | Include | Exclude / special rule |
| --- | --- | --- |
| **Cloth** | Raw cloth and **bolts of cloth** | Finished tailoring products |
| **Herbs** | Raw herbs and applicable herbalism materials | Potions and other finished alchemy products |
| **Cooking** | Raw meat, uncooked fish and ingredients used in cooking | Finished cooked food and prepared meals |
| **Ore** | Mineable ores used as crafting materials | Smelted bars, stone and unrelated metal items |
| **Bars** | Smelted metal bars and ingots used in recipes | Ore, finished equipment and unrelated metal products |
| **Leather** | Leather, hides, scales and processed leatherworking materials | Finished armour and equipment |
| **Enchanting** | Dust, essences, shards, crystals and comparable enchanting reagents | Finished enchanted equipment and unrelated consumables |
| **Gems** | **Uncut/raw gems** used as materials | Cut/socketable gems, jewellery and finished products |

**Key examples:**
- Bolts of cloth **must** be eligible as Cloth because they are intermediate recipe ingredients.
- Cooked food **must not** be included in Cooking.
- Cut gems **must not** be included in Gems.

**Implementation note:** Do not infer classification solely from item-name substrings if a more reliable item identifier or API exists. Where metadata cannot confidently distinguish a raw material from a finished item, use validated item IDs or conservative exclusions. Prefer a missed item to an unintended attachment. Any unavoidable gaps should be documented.

## 4. UI and user interaction

- Use Blizzard-compatible visual styling and keep the standard mail window functional.
- The panel must not overlap the mailbox, attachments or other essential UI.
- The initial buttons display text; no artwork or icon assets are required.
- One click requests attachment of the selected category up to the remaining mail capacity.
- The player can inspect or remove attachments using the normal game UI before choosing to send.
- No settings panel is required for v0.1.x.

## 5. Attachment processing and safety

The implementation must:
1. Validate the Send Mail context and cursor state.
2. Determine occupied and free attachment slots from actual game state.
3. Scan bags and classify candidate items.
4. Revalidate each candidate before moving it (item may have changed or become locked).
5. Use client-supported item-to-mail operations, respecting any protected-action/hardware-event restrictions.
6. Confirm each move by observing mail and/or bag state, rather than counting attempted API calls as successes.
7. Stop safely on an error, timeout, blocked action or full mail; avoid losing track of cursor-held items.
8. Never invoke the Send Mail action.

**Important:** A single button click may not permit a whole batch of protected item operations on this client. If that is the case, implement the safest supported behaviour and document the actual interaction required; do not use an automated timer to bypass client restrictions.

## 6. Non-functional requirements

| ID | Requirement |
| --- | --- |
| NFR-01 | Lightweight; no external addon or framework dependencies. |
| NFR-02 | Readable Lua with clearly separated UI, classification and attachment responsibilities. |
| NFR-03 | No copied Postal code or bundled Postal libraries. |
| NFR-04 | TOC includes Title, Notes, Author, Version and correct Interface. |
| NFR-05 | Main Lua file credits **Aethelstan Eluneweald of The Iceni**. |
| NFR-06 | Semantic version numbers (e.g. 0.1.0, 0.1.1). |
| NFR-07 | Failing or missing APIs should produce safe failure, not an uncontrolled Lua error. |
| NFR-08 | Maintain short installation and testing instructions in the repository. |

## 7. Acceptance tests

These are **required test scenarios**, not a claim that the current build has passed them.

| Test | Expected result |
| --- | --- |
| AT-01: Open mailbox on Inbox | Mailstrom panel remains hidden. |
| AT-02: Select Send Mail | Eight correctly labelled buttons appear to the right. |
| AT-03: Switch tabs or close mailbox | Panel hides without affecting mailbox operation. |
| AT-04: Put several stacks of ordinary cloth in bags; click Cloth | Eligible whole stacks attach up to free capacity. |
| AT-05: Include bolts of cloth | Bolts are included; finished tailoring gear is excluded. |
| AT-06: Click Cooking with raw ingredients and cooked food | Raw ingredients attach; cooked food remains in bags. |
| AT-07: Click Gems with uncut and cut gems | Only uncut gems attach. |
| AT-08: Pre-fill some attachment slots | Existing attachments remain; only genuinely free slots are used. |
| AT-09: Click one category, then another | Second category fills remaining slots without disturbing the first. |
| AT-10: Fill all attachment slots; click any category | No item moves and a helpful message appears. |
| AT-11: Hold an item on the cursor; click a category | No operation occurs; the cursor item remains intact. |
| AT-12: Include soulbound/locked items | They are skipped safely. |
| AT-13: No matching materials | No changes to bags or mail; concise feedback. |
| AT-14: Click category with more candidate stacks than free slots | Never exceeds the game's attachment limit; no cursor-stranded item. |
| AT-15: Inspect outgoing mail after every test | No automatic sending; recipient, subject, body and postage fields remain unchanged. |

Include a smoke test for all eight categories and check that the addon loads without Lua errors. Test on the actual Forever client; code review and mocked tests alone cannot establish in-game compatibility.

## 8. Current implementation status and known risks

The repository contains a **v0.1.0 prototype**, not a verified release. It already attempts the eight buttons, bag scanning and category matching, but behaviour needs testing.

Items to verify or improve:
- Whether calling the current bag-use operation attaches multiple items during a single click on Forever.
- Correct mail attachment-slot detection and confirmation, including delayed bag/mail updates.
- Whether the current bag information fields reliably identify soulbound and non-mailable items.
- Accuracy of hard-coded class/subclass numbers and the raw-fish exception list.
- Coverage and false positives for ore, bars, cooking and gems; the prototype has English-name filtering for ore and bars.
- Whether the chosen Blizzard frame template and visibility hooks behave correctly in Forever.

Do **not** treat the prototype's comments as proof that the relevant API behaviour has been verified.

## 9. Future roadmap — not in v0.1.x

- **Address book:** saved recipients and convenient recipient selection.
- Category-to-recipient preferences.
- Replace or supplement text buttons with in-game icons.
- Optional configurable/custom material categories.
- Optional bag exclusions or filtering controls.

These ideas are not commitments for the first release. In particular, do not add automatic sending.

## 10. Suggested development workflow for Kilo

1. Read this document, the TOC and the existing source before changing anything.
2. Audit the prototype against the MUST requirements and identify concrete defects.
3. Fix one coherent issue at a time, favouring small commits and clear explanations.
4. Add useful automated tests for pure classification and candidate-selection logic where feasible.
5. Validate API assumptions against Forever documentation or mark them explicitly as unverified.
6. Do not declare in-game tests passed unless a real test was performed.
7. Update version, release notes and documentation when changing shipped behaviour.
8. Summarise changed files, reasons, limitations and an in-game test checklist.

**Definition of done for v0.1.x:** All MUST requirements are implemented, relevant static checks pass, and the acceptance tests have been run successfully on the target Forever client, with any remaining limitations clearly recorded.
