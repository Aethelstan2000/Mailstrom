# Independent implementation plan

Base: main at `4c9bdca7c8b3a6027030f96a36f43472a4223039`.
Specification: [DESIGN.md](DESIGN.md), v1.1. The prototype's use of broad
subclasses, localised English labels, attempted-move counts and one generic
delayed count are not sufficient to establish eligibility or successful moves.

1. Audit the Forever client-exported API and item data. Keep positive material
   IDs with expected classes separate from runtime and UI logic; reject unknowns.
2. Implement a whole-stack attachment transaction against an explicit free mail
   slot, with a source/target recheck and a verified result. If confirmation is
   deferred, observe the result but do not schedule further item moves. Add
   blank-subject assistance and account for Blizzard's own default subject.
3. Add a searchable address book with explicit selection, realm-aware keys,
   live roster reads and account-wide persistence for alts and manual entries.
4. Run standalone Lua 5.1 tests and publish as a review branch. Leave the
   acceptance scenarios requiring the actual Forever UI marked unverified.

## Client API evidence

Target interface **16001**, as returned by
[`GetBuildInfo` in the captured 1.60.1 client](https://github.com/Atraeau/WoW-Addons/blob/main/docs/api/README.md).
The API review used Blizzard's exported Forever UI at commit
`e52e9b10ac9a55e7e3a7956f407da0872bf8a922`:

- [MailFrame.lua](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua)
  shows the native attachment button's explicit slot call
  `ClickSendMailItemButton(index, false)`, `HasSendMailItem`,
  the five `GetSendMailItem` results and `ATTACHMENTS_MAX_SEND` (12 in that
  source). It also assigns a default subject from the first occupied slot
  on `MAIL_SEND_INFO_UPDATE`. Mailstrom reads that exact native default and
  the edit box's user-change revision; it does not blindly replace nonblank text.
- [ContainerDocumentation](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua)
  provides `PickupContainerItem` and the structured `GetContainerItemInfo`.
  [ItemDocumentation](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua)
  defines the class, subclass and binding fields of `C_Item.GetItemInfo`.
  Mailstrom requires an unbound, unlocked stack with ordinary binding metadata,
  and verifies its identity and quantity. It does not use
  `UseContainerItem`, which is context-dependent and could use a consumable.
- [FriendListDocumentation](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/FriendListDocumentation.lua)
  provides indexed character friends as structured results and a refresh event.
  The roster follows `GetNumGuildMembers` / `GetGuildRosterInfo`, requests
  a refresh via [`C_GuildInfo.GuildRoster`](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/GuildInfoDocumentation.lua)
  and tolerates unavailable results. Full names preserve the space between
  first and last names used by Forever and retain explicit realm suffixes.

These are source confirmations, not proof that addons can run every action
under a hardware click or that the server accepts a particular attachment,
address or ruleset combination. No restriction is bypassed. A successful
move requires a precise new slot with the expected item and quantity,
an observable source change, and an empty cursor. If there is an outgoing
item link, it is checked as well. Changes to other slots stop the batch.
The timeout and event paths only check an already attempted move and may
update a still-eligible subject; they never pick up or attach an item.

## Follow-up: addressing without guessing a realm

A bare roster name or manually saved name has an **unknown** realm.
The realm returned separately by the client for a logged-in alt is
**verified metadata**, not part of the outgoing text. A split v0.2.1
alt record has an **inferred** realm hint and uses its original bare
name. An **explicitly qualified** source value remains exactly qualified
as supplied. Outer whitespace is trimmed, but case, internal spaces
and the original suffix are not rewritten.

Mailstrom groups only qualified records whose outgoing strings match
exactly. Case/spacing variants may therefore remain visible separately;
source order can no longer choose a different destination spelling.
Bare records never merge across sources and cannot fill To if any
other entry has the same name, even if the active group or search
hides the conflict. An unambiguous bare selection writes the bare
name, without asserting Blizzard's routing. The address-book tooltip
shows the outgoing text, and the edit box is read back after selection.
A synchronous rewrite, truncation or error prompts an attempt to
restore the prior text, followed by a warning if it cannot be verified.

The player's name and optional realm come from
[`UnitFullName("player")`](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua)
without substituting a generic current realm label or layer. Where the client
also exposes a player GUID, it keys that alt record, not the destination.
With neither GUID nor realm, the addon remembers the observed bare address
only; it cannot distinguish two such logins with identical spelling. Neither
a saved GUID nor a chat layer label supplies a missing mail realm. Old v0.2.0
string entries have unknown provenance: the picker shows them for reference
without writing To. Confirm older manual entries via Saved, or log into an
older alt again to record a fresh entry.

## Follow-up: batching and cursor compromise

For the final review, the [Blizzard Forever 1.60.1.71139 export](https://github.com/reckhou/WoWBlzCode/tree/c384ab0c656353c42008f9189aafe9dfe1fcfd44/Forever)
was checked against the previous export.

| API / behaviour | What the actual Forever export establishes |
| --- | --- |
| [`C_Mail.IsCommandPending()`](https://github.com/reckhou/WoWBlzCode/blob/c384ab0c656353c42008f9189aafe9dfe1fcfd44/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/MailInfoDocumentation.lua#L60) | Exists, no arguments, non-nil boolean. Its declaration does not promise that every local attachment transition is covered. A true, unreadable, non-boolean or throwing result stops an addon attempt. |
| [`PickupContainerItem` and container reads](https://github.com/reckhou/WoWBlzCode/blob/c384ab0c656353c42008f9189aafe9dfe1fcfd44/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua#L420) | Two arguments (bag index and slot), no success return; signature lists `AllowedWhenUntainted` for secret arguments. The documented bag reads return slot counts and structured item state. This does not certify addon-facing protection, taint or timing for repeated calls. |
| [Native slot transport and mail lock](https://github.com/reckhou/WoWBlzCode/blob/c384ab0c656353c42008f9189aafe9dfe1fcfd44/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua#L1290) | Native code uses `HasSendMailItem(i)`, `GetSendMailItem(i)` (name, ID, texture, count, quality), a 12-slot global limit, and `ClickSendMailItemButton(index, false)` for a normal click. It uses the lock frame for `MAIL_LOCK_SEND_ITEMS` and unlock events. The native call sites do not document every return variant or prove those operations are allowed to addons on all builds. |
| Cursor and optional mail link | The [Blizzard container UI](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua) uses the global `GetCursorInfo`. Exact item ID/link results on this path still need a live check. The outgoing link getter is optional; readable slot occupancy, ID and count are mandatory. Anything other than a readable occupancy boolean is treated as unknown, not empty. |

If the pending function is **absent**, a readable, hidden native lock
allows only one guarded attempt per user click. If both the pending
function and reliable native lock state are absent, attachment buttons
refuse the move; the address book and manual Blizzard mailbox are not
disabled. There is no protection workaround. Whether the normal addon
button can perform one or several permitted pickup/drop sequences,
and exactly when the busy flag and lock change, still requires a real
Forever client. No real-client timing or cursor recovery has been observed.

Within the single hardware click, continue in bag/slot order only after the
previous draft change is confirmed via the exact new slot and count, an empty
cursor, and a vacant original bag slot. Check the current client slot capacity,
the command-pending flag and Blizzard's dialog again before moving a stack.
Target confirmation preserves all earlier attachments. If the client gives a
delayed result, a read-only movement check observes that attempt and the
next moving action requires a new click. Tooltips and chat say so explicitly.

Before placing the pick, require the expected cursor ID and item link and
either a vacant source or the same stack's locked representation. A different
item, an unlocked stale copy, an occupied target or a changed/unknown mailbox
state stops the batch. After refusal, **never call ClearCursor or issue another
pickup to return an item**. The client contract does not establish that a
locked or apparently empty slot is safe to restore into. The status asks the
player to put down a held stack manually. A successful first move followed by
a failed second move keeps the first one; there is no rollback claim.

## Material catalogue and reproducible audit

Runtime classification uses **285** reviewed IDs, with class/subclass checks.
The human-maintained [materials.csv](materials.csv) contains 293 rows because
some herbs are documented Cooking inputs too. Every row was checked against
Forever **1.60.1.71139**, with its exact item name, class/subclass, ordinary
binding and named recipe evidence. The audit checks that Cooking entries are
positive recipe inputs and not Cooking outputs, and that the Gems entries have
no socket-gem metadata. The audit accounts for all 113 distinct
Cooking recipe inputs: 98 approved and 15 explicitly documented
[holdouts](Cooking-holdouts.csv), including two spell inputs without
an ItemSparse record. Neither the audit nor the addon infers eligibility
from an English display name or accepts a broad subclass.

Source exports: [Item](https://wago.tools/db2/Item/csv?build=1.60.1.71139),
[ItemSparse](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.71139),
[SkillLine](https://wago.tools/db2/SkillLine/csv?build=1.60.1.71139),
[SkillLineAbility](https://wago.tools/db2/SkillLineAbility/csv?build=1.60.1.71139),
[SpellReagents](https://wago.tools/db2/SpellReagents/csv?build=1.60.1.71139),
[SpellName](https://wago.tools/db2/SpellName/csv?build=1.60.1.71139) and
[SpellEffect](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139).
The earlier 70959 and intermediate 71037 snapshots were also consulted.
These are game-data checks, not play or mail verification.

| Category | Audit decision |
| --- | --- |
| Cloth | Raw textiles, bolts and evidenced textile intermediates. Finished gear, vendor thread and specialist filament remain outside Cloth. |
| Herbs | Actual herbs, mushrooms and similar gatherables used as ingredients. Cultivation seeds are not raw herbs. |
| Cooking | Recipe inputs in Cooking skill lines only; no cooking outputs. **Refreshing Spring Water (159)** goes into Boiled Clams and Thistle Tea. **Shiny Red Apple (4536)** goes into Strider Stew and Jungle Stew. Like milk, these basic ingredients qualify even if consumable as-is. Prepared vendor drinks such as Melon Juice stay excluded on purpose, even if used in a recipe, as do fish used solely in Alchemy, plain foods with no Cooking recipe evidence and prepared fish steaks. |
| Ore | Raw mined ore/minerals rather than stone, flux or new metal parts. Added **Torbernite (248820)**, a [mined reagent](https://www.wowhead.com/forever/item=248820/torbernite) in miscellaneous trade goods. Kept recipe-backed Dark Iron Ore **11370**, held out the same-name **11099** with no recipe evidence. |
| Bars | Metal bars and ingots, including processed recipe materials and smelted Elementium Bar; not ore, grinding stones or fabricated metal parts. |
| Leather | Raw/cured hides, leather, scales and comparable ingredient stock. Kept Scale of Onyxia; held out **Refined Scale of Onyxia (17967)** because the audit found a creation spell, not a supported downstream recipe. Feathers, salts and finished armour kits are not leather stock. |
| Enchanting | Supported dusts, essences, shards and crystals, including Mote of Magic. Six Elemental-subclass essences are now included only because the extracted recipe graph shows direct Enchanting use. Other elemental trade goods do not inherit the rule. No rods, oils, disenchantable effigies or pendants, or Luminous Residue: the latter is linked to enchanting quests but does not have a supported enchant-recipe use in the snapshot. |
| Gems | Raw stones and pearls, not socketables, jewellery, generic miscellaneous goods or unconfirmed quest-class gems. Added **Blue Pearl (4611)**, a Flash Bomb ingredient, and **Fel Crystal (248819)**, a [mined crystal](https://www.wowhead.com/forever/item=248819/fel-crystal) with two enchant recipes and a transmutation use. Classified Torbernite as ore, not a gemstone. |

### Strength and limits of the evidence

- **Extracted data:** ID, name, class/subclass and ordinary database binding
  checked for every accepted row. Socket fields are also checked for Gems.
  Database binding says nothing about whether a particular stack is locked,
  refundable, bound after purchase or accepted by the live mail service.
- **Recipe relationships:** every accepted row has a recorded input or output
  in the extracted graph. Cooking and unusual Enchanting entries must have
  a direct use in their respective profession; a generic crafting relationship
  does not qualify an item for those buttons. For example Elementium Bar has
  a smelting output at spell 22967, even though it has no downstream input in
  this flat recipe extract.
- **Indirect role evidence:** the dataset does not encode “natural uncut
  stone”, “ore vein yield”, or every availability rule. For Torbernite and
  Fel Crystal the cited mining records supplement class, recipe and socket
  fields. For ordinary raw gems/pearls the source item form and crafting use
  support the reviewed classification, not a claim about live looting.
- **In-game verification:** no row was personally verified in game. The
  [manual checklist](TESTING.md) tests stack-level mailability, distinct
  lookalikes and recently-added materials; uncertain values stay excluded.

Important candidates to retest on newer/live builds include **Raw Plated
Armorfish (13890)** and **Dig Rat (5051)**, real Cooking inputs that have
quest classification and are held back until mailing is established. Test
**Black Diamond (11754)** separately for the same reason. Do not assume
cut gems are obtainable on the reference Forever build; the synthetic
cut-gem fixture is a separate assertion.

### Add a future material

1. Record the exact ID, current game build, class/subclass, binding,
   stack status and why it meets that button's definition. Check client
   data for recipe inputs/outputs, or capture reliable evidence of the
   item's role. Check ambiguous or restricted items in the actual client
   and keep the observation distinct from source evidence.
2. Add only that reviewed category/ID row to `docs/materials.csv`. Add
   a close negative fixture as well as the positive. Never introduce
   a wildcard subclass.
3. Download the seven linked CSVs locally (do not commit them), then run:

       python3 tools/audit_materials.py /path/to/exports --refresh-evidence
       python3 tools/audit_materials.py /path/to/exports
       python3 tools/materials.py
       python3 tools/materials.py --check
       ./tools/test.sh

   If using a new build, update the documented pins after checking the
   audit diff. The evidence refresh never adds rows. A failure is a prompt
   to check authoritative data, not to weaken the runtime rule.
