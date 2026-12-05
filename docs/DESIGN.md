# Mailstrom — Software Design Specification

**Document version:** 1.1  
**Project:** Mailstrom  
**Target:** World of Warcraft Forever  
**Current addon version:** 0.1.0 (first test build)  
**Interface version:** 16001 (verify against target client at release time)  
**Author:** Aethelstan Eluneweald of The Iceni  
**Status:** Full feature baseline; implementation not yet verified in-game

## 1. Purpose

Mailstrom is a lightweight addon that makes it easier to mail crafting materials between characters. It adds category buttons to the game's existing **Send Mail** interface, letting a player attach matching items from their bags without manually selecting each stack.

The addon is inspired by the *functionality* of Postal's QuickAttach feature, but must use original code and must not depend on Postal.

**Design principle:** A small, safe utility that assists the player. The player always reviews and sends the mail manually.

## 2. Scope and priorities

The **existing v0.1.x prototype** contains category-based attachment only. The **planned feature set** additionally includes subject-line assistance and an address book. Implement these in separate, reviewable milestones after the attachment engine is made safe and correct.

Priority legend:
- **MUST:** required for a usable first release.
- **SHOULD:** desirable if straightforward, but not at the expense of correct attachment behaviour.
- **LATER:** planned for a subsequent milestone rather than the initial v0.1.x release.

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
| FR-09 | MUST | Never send mail automatically; never change the recipient, message or money/COD fields except when the user explicitly selects an address-book recipient. Subject may be set **only under the subject-autofill rules** below. |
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

## 4. Planned subject autofill and address book

### 4.1 Subject-line assistance (FR-16–FR-20)

| ID | Priority | Requirement |
| --- | --- | --- |
| FR-16 | MUST (planned) | Automatically supply a meaningful subject when attachments are successfully added and the subject edit box is empty or whitespace-only. |
| FR-17 | MUST (planned) | Never overwrite or append to a subject the player has entered. |
| FR-18 | MUST (planned) | Do not change a subject merely on category-button click if no attachment was added. |
| FR-19 | MUST (planned) | After autofill, preserve the subject when the player adds a different material category; do not repeatedly rename it. |
| FR-20 | SHOULD (planned) | Use a simple, understandable generated subject, e.g. `Cloth materials`, `Herbs` or `Crafting materials`. Avoid embedding personal data or item details unnecessarily. |

**Default decision:** On the first *confirmed successful attachment*, if the subject is blank, use `<Category> materials` (e.g. `Cloth materials`). The player can edit or clear the subject normally. If the subject is later deliberately cleared, the next successful category attachment may autofill it again. If the player only selects a recipient, do not autofill.

### 4.2 Recipient address book (FR-21–FR-32)

The address book must live in or next to the Send Mail window and fill the existing recipient field; **it must never send mail**.

| ID | Priority | Requirement |
| --- | --- | --- |
| FR-21 | MUST (planned) | Offer an address-book button or compact recipient picker within Send Mail. |
| FR-22 | MUST (planned) | Show recipients grouped as **Alts**, **Guild**, **Friends**, and **Saved** (manual entries). |
| FR-23 | MUST (planned) | Remember the user's characters as alt addresses after they are logged into, including realm information when available. |
| FR-24 | MUST (planned) | Read guild members from the game's guild roster where the API permits, including offline members when available; refresh on roster changes. |
| FR-25 | MUST (planned) | Read in-game friends from the supported friends-list API; refresh when the list changes and handle offline friends. |
| FR-26 | MUST (planned) | Support manually adding, renaming and removing saved recipients; do not alter guild or friends lists. |
| FR-27 | MUST (planned) | Selecting a recipient fills the existing To field but does not automatically send, add attachments or change subject/body/money/COD. |
| FR-28 | MUST (planned) | Distinguish same-named characters on different realms when the client exposes that information, and preserve names required for valid addressing. |
| FR-29 | MUST (planned) | Avoid duplicate entries when a character appears in more than one source; retain the relevant source/group labels. |
| FR-30 | SHOULD (planned) | Provide alphabetic sorting and a name-search/filter box. |
| FR-31 | MUST (planned) | Handle unavailable guild rosters, missing friends data, stale entries and roster API restrictions gracefully; never invent a recipient. |
| FR-32 | MUST (planned) | Persist saved alts and manual recipients in SavedVariables, with clear account-wide vs character-specific choices; treat guild/friends data as a refreshed view rather than a permanently trusted address list. |

**Default persistence:** Store discovered alts and manually saved addresses account-wide. Show the currently available guild and friends roster dynamically and do not copy every contact into the permanent manual list automatically. Exclude the current character from the Alts group (unless a future use case requires it). Do not imply that every listed friend or guild member can necessarily receive mail; normal in-game mailing rules still apply.

**UI constraints:** Keep the initial eight material buttons visible. The recipient picker can be a compact dropdown or popup to avoid increasing the panel height dramatically. Typing into Blizzard's recipient field must continue to work without the address book.

### 4.3 Delivery boundaries

The subject assistant and address book are future development milestones, **not present in v0.1.0**. A change to the send field must always be attributed to an explicit recipient selection, and a subject change to the stated empty-subject autofill rule. Mailstrom must never click Send or bypass in-game mail restrictions.

## 5. UI and user interaction

- Use Blizzard-compatible visual styling and keep the standard mail window functional.
- The panel must not overlap the mailbox, attachments or other essential UI.
- The initial buttons display text; no artwork or icon assets are required.
- One click requests attachment of the selected category up to the remaining mail capacity.
- The player can inspect or remove attachments using the normal game UI before choosing to send.
- The later address book and subject assistant must not prevent ordinary manual addressing or subject editing.
- No settings panel is required for v0.1.x.

## 6. Attachment processing and safety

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

## 7. Non-functional requirements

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

## 8. Acceptance tests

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
| AT-15: Inspect outgoing mail after every attachment-only test | No automatic sending; recipient, manually entered subject, body and postage fields remain unchanged. Subject changes only in the later dedicated autofill feature. |
| AT-16: Blank subject + successfully attach Cloth | Subject becomes `Cloth materials` once. |
| AT-17: Manually entered subject + attach items | Subject is unchanged. |
| AT-18: Blank subject + no matching items | Subject remains blank. |
| AT-19: Autofill subject then attach another category | Subject remains as originally generated unless the player changes it. |
| AT-20: Select known alt | Recipient fills exactly; no automatic sending. |
| AT-21: Guild roster populated/empty/unavailable | Available guild addresses display; empty/unavailable states are handled cleanly. |
| AT-22: Friends online/offline/updated | Friend addresses populate and refresh as supported; no unintended manual-list changes. |
| AT-23: Add, rename, delete saved recipient; reload UI | Manual saved addresses persist correctly. |
| AT-24: Character logged in on another realm | Alt entry uses correct realm identification when available. |
| AT-25: Contact appears in multiple sources | Deduplicated display retains correct addressing and source identification. |
| AT-26: Search or sort address book | Entries are found and sorted predictably. |
| AT-27: Select recipient with pre-existing subject/body/attachments | Only To field changes; all other mail data remains intact. |

Include a smoke test for all eight categories and check that the addon loads without Lua errors. Test on the actual Forever client; code review and mocked tests alone cannot establish in-game compatibility.

## 9. Current implementation status and classification audit

The repository contains a **v0.1.0 prototype**, not a verified release. It already attempts the eight buttons, bag scanning and category matching, but behaviour needs testing.

### 9.1 API and attachment risks

Items to verify or improve:
- Whether calling the current bag-use operation attaches multiple items during a single click on Forever.
- Correct mail attachment-slot detection and confirmation, including delayed bag/mail updates.
- Whether the current bag information fields reliably identify soulbound and non-mailable items.
- Accuracy of hard-coded class/subclass numbers and the raw-fish exception list.
- Coverage and false positives for ore, bars, cooking and gems; the prototype has English-name filtering for ore and bars.
- Whether the chosen Blizzard frame template and visibility hooks behave correctly in Forever.

### 9.2 Material-category audit (source inspection, not in-game confirmation)

Checked against the current `Mailstrom.lua` and public documented item API/classification references:

| Category | Current matching rule | Review finding | Verification needed |
| --- | --- | --- | --- |
| Cloth | Trade Goods subclass 5 | Plausible broad rule; bolts should generally remain included | Test raw cloth, bolts, finished cloth gear |
| Herbs | Trade Goods subclass 9 | Plausible broad rule | Test common and unusual herbs, exclude finished potions |
| Cooking | Trade Goods subclass 8 plus hard-coded `rawFish` IDs | **Incomplete/unverified**; some raw foods may use other item classifications, and all exception IDs need individual validation | Raw meats, fish, non-meat ingredients, cooked food, each exception ID |
| Ore | Trade Goods subclass 7 and English name containing ` ore` | **Incomplete**; language-dependent and may miss unusually named ores | Raw ores and stone; non-English client behaviour |
| Bars | Trade Goods subclass 7 and English ` bar`/` ingot` | **Incomplete**; language-dependent and misses possible alternate names | Common bars, unusual ingots, non-bar metal reagents |
| Leather | Trade Goods subclass 6 | Plausible broad rule but coverage of hides/scales/processed forms is not proven | Leather, hides, scales, cured leather, finished gear |
| Enchanting | Trade Goods subclass 12 | Plausible broad rule but not every enchanting reagent necessarily uses this subclass | Dust, essence, shard, crystal, miscellaneous reagents |
| Gems | Entire Trade Goods subclass 4 | **Too broad to certify as uncut gems only**; this subclass can contain other Jewelcrafting materials | Raw gems vs cut/socketable gems, jewellery and other Jewelcrafting reagents |

The documented `C_Item.GetItemInfoInstant` return positions support reading `classID` as the sixth and `subClassID` as the seventh return; these offsets are **not** the apparent problem. Public item subclass tables also support the broad numeric subclass mapping. What remains unproven is that those broad groups meet our *specific material eligibility rules* on Forever.

**Important logic limitation:** In the current Gems branch, `classID ~= GEM_CLASS` is redundant because the code already requires `classID == TRADEGOODS`. It does not positively establish that an item is an uncut gem.

**Verification outcome:** No category can be **confirmed to attach exactly the right things** without running the addon and checking representative Forever items. Do not label categories as passed on source inspection alone. Build a test matrix of positive and negative item IDs for each category, record game-observed results, and fix both false positives and false negatives.

### 9.3 Focused validation requirements

- For each of the eight buttons, record representative **must-attach**, **must-not-attach**, and **unknown/edge-case** item IDs, names, observed class/subclass, and expected result.
- Include processed cloth bolts, cooked meals, cut gems and cross-category items explicitly as negative/positive regression cases.
- Verify each hard-coded raw-food ID against its actual item meaning; remove wrongly categorised IDs.
- Check whether in-game tooltip/reagent metadata or validated ID sets provide a safer classification method than English item-name matching.
- Add deterministic classifier tests that cover known positives and negatives; keep a separate manual Forever client checklist for UI, bag and mail movement.
- Confirm each material only attaches under intended categories, not just that the classifier produces a category.

Do **not** treat the prototype's comments as proof that the relevant API behaviour has been verified.

## 10. Delivery roadmap

**Milestone A — Stabilise attachment engine (v0.1.x):** Correct and test the eight categories; validate all attachment safety and UI requirements.

**Milestone B — Subject helper (minor release):** Implement FR-16–FR-20 and AT-16–AT-19.

**Milestone C — Address book (minor release):** Implement FR-21–FR-32 and AT-20–AT-27, with alts, guild, friends and manually saved recipients.

**Optional later enhancements:** Per-category preferred recipients, in-game icon buttons, configurable material categories, bag exclusion settings.

No milestone includes automatic mail sending. Do not imply address book or subject helper are already implemented.

## 11. Suggested development workflow for Kilo

1. Read this document, the TOC and the existing source before changing anything.
2. Audit the prototype against the MUST requirements and identify concrete defects. Pay particular attention to the category audit in section 9.
3. Fix one coherent issue at a time, favouring small commits and clear explanations.
4. Add useful automated tests for pure classification and candidate-selection logic where feasible.
5. Validate API assumptions against Forever documentation or mark them explicitly as unverified.
6. Do not declare in-game tests passed unless a real test was performed.
7. Update version, release notes and documentation when changing shipped behaviour.
8. Summarise changed files, reasons, limitations and an in-game test checklist.

**Definition of done for v0.1.x:** All attachment-engine MUST requirements are implemented, relevant static checks pass, and AT-01–AT-15 are run successfully on the target Forever client, with any remaining limitations recorded. Subject and address-book requirements are accepted in their later milestones using AT-16–AT-27.
