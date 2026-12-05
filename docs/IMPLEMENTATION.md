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
address or ruleset combination. No restriction is bypassed. See the attachment section below for the native batch and guarded cursor
paths. Timers and events observe already attempted moves; they never move
an item.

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

## 0.2.4: Blizzard account-alts lookup ([#11](https://github.com/Aethelstan2000/Mailstrom/issues/11))

The owner confirmed that the native To field suggested a newly created
two-word alt before its first login. The
[Forever mail edit box](https://github.com/reckhou/WoWBlzCode/blob/c384ab0c656353c42008f9189aafe9dfe1fcfd44/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_MailFrame/MailFrame.xml#L629-L632)
uses `C_AutoComplete.GetAutoCompleteResults`. Its
[Forever enums](https://github.com/reckhou/WoWBlzCode/blob/c384ab0c656353c42008f9189aafe9dfe1fcfd44/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/AutoCompleteSharedDocumentation.lua)
include an account-character flag and two account-character priorities.
Mailstrom uses both the flag and the returned priority, rejecting other
results rather than guessing their provenance.

Opening **Alts** tries a bounded blank lookup once. The stock popup does
not perform a blank query, so this is a best-effort probe, not a guarantee
of complete roster enumeration. Entering a name prefix uses the same
lookup with the UTF-8 character offset. The app displays at most 24
suggestions per query; if that request size is rejected it retries at
the native popup's request size of six and displays up to five. The
current term is cached for rendering; suggestions are never persisted
and are not looked up while using the other tabs.

Suggestions do not overwrite remembered addresses. A single identical
bare suggestion is redundant only when Blizzard marks it same-realm and
the remembered character's observed realm matches the player's observed
realm. Otherwise duplicate bare contacts stay separate and ambiguous,
including collisions with Guild, Friends and Saved. A qualified
suggestion keeps its exact suffix and a bare one gains none. Selecting
a row uses the existing exact readback of To and never sends mail.
Absent, unreadable or rejected lookups leave the existing book usable.
Only the Blizzard UI observation has been verified in-game, not the
addon's lookup, blank enumeration or account eligibility across realms.

## Follow-up: batching and cursor compromise

For the final review, the [Blizzard Forever 1.60.1.71139 export](https://github.com/reckhou/WoWBlzCode/tree/c384ab0c656353c42008f9189aafe9dfe1fcfd44/Forever)
was checked against the previous export.

| API / behaviour | What the actual Forever export establishes |
| --- | --- |
| [`C_Mail.IsCommandPending()`](https://github.com/reckhou/WoWBlzCode/blob/c384ab0c656353c42008f9189aafe9dfe1fcfd44/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/MailInfoDocumentation.lua#L60) | Exists, no arguments, non-nil boolean. Its declaration does not promise that every local attachment transition is covered. A true, unreadable, non-boolean or throwing result stops an addon attempt. |
| [`PickupContainerItem` and container reads](https://github.com/reckhou/WoWBlzCode/blob/c384ab0c656353c42008f9189aafe9dfe1fcfd44/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua#L420) | Two arguments (bag index and slot), no success return; signature lists `AllowedWhenUntainted` for secret arguments. The documented bag reads return slot counts and structured item state. This does not certify addon-facing protection, taint or timing for repeated calls. |
| [Native slot transport and mail lock](https://github.com/reckhou/WoWBlzCode/blob/c384ab0c656353c42008f9189aafe9dfe1fcfd44/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua#L1290) | Native code uses `HasSendMailItem(i)`, `GetSendMailItem(i)` (name, ID, texture, count, quality), a 12-slot global limit, and `ClickSendMailItemButton(index, false)` for a normal click. It uses the lock frame for `MAIL_LOCK_SEND_ITEMS` and unlock events. The native call sites do not document every return variant or prove those operations are allowed to addons on all builds. |
| Cursor and optional mail link | The [Blizzard container UI](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua) uses the global `GetCursorInfo`. Exact item ID/link results on this path still need a live check. The outgoing link getter is optional; readable slot occupancy, ID and count are mandatory. Anything other than a readable occupancy boolean is treated as unknown, not empty. |

### 0.2.3: restore one-click native batching ([#10](https://github.com/Aethelstan2000/Mailstrom/issues/10))

The [0.1.0 baseline](https://github.com/Aethelstan2000/Mailstrom/blob/4c9bdca7c8b3a6027030f96a36f43472a4223039/Mailstrom.lua#L118-L161)
used `C_Container.UseContainerItem(bag, slot)` on the click and observed
the result afterwards. The owner reported multiple stacks attached on that
path in Forever. The 0.2.2 cursor path required each move to be observable
before starting the next, so a single deferred result ended the click.

The native path uses the same bag API, but takes an initial draft snapshot,
rechecks each eligible source's ID, link, count, lock, bind and loot status,
and reserves at most one attempt per initially free slot. It requires an idle
mailbox to start, checks the Send tab, native lock, cursor, combat, targeting
and competing bag-action panels before each request, and stops on an observed
change or synchronous failure. The mailbox busy state is checked before the
first request; it is not used to reject subsequent requests from that same
bounded click, since those requests can themselves mark the client busy.
The native action may refuse individual requests. No action is retried by
this addon, and a timer or game event never submits a request.

A read-only check requires the original draft attachments to remain
unchanged, new attachment IDs and quantities to match requested stacks
(links are checked when readable), and the matching source slots to be
vacant. Matches are one-to-one, including identical stacks. A timeout
reports the verified subset; a changed draft is not reported as success.
The count is not a server receipt, and visually identical stacks cannot
be distinguished beyond what the client exposes. The current client still
needs testing for live request timing, refusal and the native next-slot
selection rule. Do not send anything in the attachment test.

### Guarded cursor fallback

If the native batch prerequisites are absent, the original explicit slot
path remains. A missing pending function permits at most one guarded
attempt with a readable, hidden native lock. If neither observation exists
it declines; the address book and Blizzard's manual mailbox still work.
The fallback continues only after the exact target and quantity are
confirmed, the cursor is empty and the source is vacant. A deferred result
does not trigger more moves. If a placement is refused with a held item,
Mailstrom never clears or re-picks the cursor to try to recover it.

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
