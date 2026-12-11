# Mailstrom 0.3.0

Mailstrom helps attach crafting materials and unusable BOE gear in World of Warcraft: Forever. It
never sends mail. You review the draft and click Blizzard's **Send** button.

**Author:** Aethelstan Eluneweald of The Iceni · **Target interface:** 16001

**Status:** Independent review build. Lua 5.1 syntax and offline tests pass;
the WoW Forever client still needs to be tested.

## Install and use

1. Download the branch as a ZIP and extract it. Rename the extracted addon
   directory to `Mailstrom`, then put it in
   `World of Warcraft/_forever_/Interface/AddOns/`. Verify the final path is
   `AddOns/Mailstrom/Mailstrom.toc` and the `src/` directory is alongside it.
2. Restart the client and enable **Mailstrom** in the character-selection AddOns
   menu. If the client reports an interface mismatch, use
   `/dump select(4, GetBuildInfo())` and report the result.
3. Open a mailbox, select **Send Mail**, and click Cloth, Herbs, Cooking, Ore,
   Bars, Leather, Enchanting or Gems. The addon attempts whole stacks in bag
   order, up to the number of free mail slots, using the native bag action.
   Wait for Mailstrom to check the result before clicking again. If the native
   batch path is unavailable, the guarded cursor path may require another
   click. An existing subject is preserved.
4. Click **BOE Gear** to preview green and blue Bind-on-Equip weapons and
   armour whose types your class can never equip. **Nothing moves during the
   preview.** Review the candidates and click **Attach gear** to confirm, or
   **Cancel**. A fresh bag scan occurs on confirmation. Missing metadata is
   skipped, and low-level training or level requirements are ignored.
   See [BOE rules and limitations](docs/BOE_GEAR.md). Equipment is
   always picked up and placed into a mail slot; the addon never right-clicks
   it in a way that might equip and bind it.
5. Open **Address book** for All, Alts, Guild, Friends and Saved. Search by
   character or realm. Click a row to fill **To** only. To add a Saved entry, type
   a name (or `Name-Realm`) and click **Add**. Select a Saved row to rename it
   or use **Remove** then **Confirm**. Use **New saved address** to start afresh.

The **Alts** tab also asks Blizzard for account characters, including alts you
haven't logged into. If an alt doesn't appear when you open the tab, type the
start of its name in **Find address**. Blizzard suggestions are marked and
are not saved; results can be limited. Logged-in alts and Saved entries
remain in this WoW installation's account-wide SavedVariables. Names without a realm
stay unqualified even when the client separately reports an alt's realm.
Identical complete First Surname addresses are grouped without rewriting the
recipient text. Incomplete first-name-only contacts are blocked; genuinely
ambiguous entries remain blocked. Forever reports the surname as the second
return of UnitFullName, not a realm. Previously recorded alts can recover
that surname from their saved records. Older v0.2.0 Saved
entries need to be confirmed in the Saved tab before use; log into an older
alt again to record its current address. Guild and character
friends are read live, not saved permanently. Battle.net friends and account
discovery outside the game are not used. A listed address is not a guarantee
that the game will allow mail to that character.

## Tests and known limits

Run `./tools/test.sh` from the repository (Lua 5.1 plus Python 3). See the
[verification checklist](docs/TESTING.md) for representative items and the
unverified live-client cases. See [development and data notes](docs/IMPLEMENTATION.md)
for why some materials are deliberately skipped, especially after game updates.

If Blizzard blocks a move, the addon stops. If it leaves a stack on the
cursor, put it into a free bag slot yourself before retrying. Mailstrom does
not clear or return held items automatically. Check the draft before continuing:
an unconfirmed attachment is neither a verified success nor a verified rollback.
