# BOE Gear selection (Mailstrom 0.3.0)

The new **BOE Gear** button shows a read-only confirmation preview before
attaching **uncommon (green) or rare (blue) Bind-on-Equip weapons and armour
that the current character's class will never be able to equip**. The user
must click **Attach gear** inside the preview. Nothing is moved during preview.
On confirmation the existing attachment engine rescans bags, revalidates all
stacks and uses its established mailbox lock, free-slot and cursor safety
checks. Mail is **never sent** automatically. Only whole stacks are selected.

**Safety exception:** Equipment deliberately uses the explicit cursor-to-mail-slot
path, not the native bag right-click (`UseContainerItem`), because right-clicking
a BOE weapon or armour might equip it and irreversibly bind it.

Selection deliberately ignores temporary barriers such as **current level,
weapon-master training and missing proficiency at the character's present
level**. For example, a low-level warrior's BOE plate is not selected,
and a low-level hunter's BOE mail is not selected. Druid swords, shields,
mail and plate are selected. Leather and staves are not.

## Rules and limits

- Must be an unlocked, unbound, ordinary BOE stack; `GetItemInfo` must
  return **binding type 2** and **quality 2 or 3**. Missing information fails
  closed; re-open the item's tooltip and retry when necessary.
- Only known armour subtypes (cloth, leather, mail, plate), shields, class
  relics and recognised weapon subclasses/equipment slots are considered.
  No rings, neck pieces, cloaks, trinkets, off-slot objects, fishing poles,
  unknown weapon types, or higher-quality items are auto-selected.
- Class proficiencies are derived from the WoW Forever class/weapon/armour
  proficiency table, **including late-unlock** mail, plate and polearms.
  A class-wide subtype is evaluated, **not** the current player's training.
- Item-specific character restrictions (for example a piece usable only by
  one named class despite a generally usable armour type) are **not** used to
  make additional positive selections. This avoids inadvertently attaching
  otherwise wearable gear based on level, race or temporary restrictions.
  The feature conservatively targets *intrinsically unsupported* gear types.
- Availability of the referenced client metadata and protected mail action
  still requires testing on the live Forever client.

Proficiency references (cross-check when Forever updates):
- https://undying.app/guides/weapons-armor
- https://azeroth.wiki/forever/guides/weapons-each-class-can-use
- https://warcraft.wiki.gg/wiki/API:C_Item.GetItemInfo

The item-specific class-restricted gear case can be revisited if a reliable
Forever API for item class restrictions becomes available.

## Manual acceptance checks

With a druid, place ordinary green BOE mail, blue BOE sword and wearable
green BOE leather in bags. Preview should list mail and sword only, with
no move before confirmation. Click Attach gear. Inspect the actual mail
attachment slots and bag sources; verify leather remains. Test an existing
attached item, nearly full mail slots, cursor busy, combat and empty bag.
Compare green/blue, epic, already-bound and BoP gear; only unbound green/blue
BOE items are eligible. Check a low-level hunter with BOE mail and a
low-level paladin with BOE plate: neither should be selected. Test a druid
shield and staff. Close the preview without confirming: no changes.
The preview is advisory: item state is rechecked at confirmation.

No controlled in-client results have yet been recorded for this feature.
