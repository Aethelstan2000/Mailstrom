# Changelog

All notable changes to Mailstrom are recorded here. Versions follow semantic versioning.

## 0.3.0 — Recipient address book (unreleased, not verified in-client)

### Added
- **Recipients** button under the eight material buttons. It opens a popup with a search box and four
  sections: Alts, Guild, Friends and Saved. Clicking a name fills the Send Mail To field only. Nothing is
  sent, and the subject, body, money and COD fields are untouched.
- Alts: each character logged into on this account is remembered (name and realm) at login and stored
  account-wide in `MailstromDB`. The current character is left out of Alts.
- Guild: members from the guild roster, including offline members. A roster refresh is requested when the
  popup opens (at most once every 15 s) and on `GUILD_ROSTER_UPDATE`. Empty or unavailable rosters show a
  status message.
- Friends: friends from the friends list, including offline friends, refreshed on `FRIENDLIST_UPDATE`.
- Saved: add, rename (Edit, then Save) and delete your own recipients. Stored account-wide.
- Duplicate handling: entries are identified by their exact address (name plus realm). Sources that
  give the identical address are shown once, under their first section, with all of their labels.
  A realm-less name is never substituted for a realm-qualified one, and a missing realm is shown as
  "(realm not given)" rather than filled in (issue #6).
- Alphabetical sorting within each section and a case-insensitive search by name or realm.
- Automated tests for address merging, realm handling, sorting, search, Saved persistence and empty sources
  (`tests/test_address_book.lua`).

### Changed
- The panel is taller (296 px) to hold the Recipients button. The eight material buttons are unchanged.
- The SavedVariables directive `MailstromDB` is declared in the TOC.

### Known limitations
- Alts are known only for characters that have been logged into on this account.
- Guild and friends names are used as the client provides them. Friends without a realm cannot be addressed
  across realms.
- Roster and friends APIs on Forever are not confirmed in-client. Failure produces a message, not an error.


## 0.2.0 — Subject autofill (unreleased, not verified in-client)

### Added
- When a category attachment is confirmed and the subject is blank or whitespace-only, the subject is
  set to `<Category> materials` (Herbs becomes `Herbs`). Implemented in `Subject.lua`.
- The subject is never changed when nothing was attached, and never overwrites player text.
- Automated tests for the subject rules and the confirmed-result hook (`tests/test_subject.lua`).


## 0.1.1 — Attachment engine (unreleased, not verified in-client)

### Changed
- Split the single-file prototype into modules: `Core`, `Classification`, `Selection`,
  `Attach`, `Commands`, `Panel` and `Mailstrom` (bootstrap). Functions are no longer global.
- Attachment is now confirmed from outgoing attachment slots after `MAIL_SEND_INFO_UPDATE`,
  by matching each requested stack to a new attachment with the same item ID and count (#7).
  A count change alone never counts as an attachment. Partial results are reported as partial.
  Late events after the guard are ignored. A 2-second guard timeout only clears a pending operation.
- Each stack is revalidated before use (same item, unlocked, unbound, same count).
  Attachment stops if an item is left on the cursor. Items are never picked up or dropped.
- A second click while an attachment is pending is refused.
- The attachment limit is read from `ATTACHMENTS_MAX_SEND` at runtime.
- Classification uses subclass numbers plus name rules only where subclasses are shared:
  Ore = Metal & Stone ending in " Ore"; Bars = Metal & Stone ending in " Bar" or " Ingot";
  Gems = Jewelcrafting trade goods with a name that are not settings, wire, chains, thread,
  clasps or bands (#5; uncut gems without the "Rough " prefix now attach). Cooked-named meat is
  never Cooking (#4). Cloth, Herbs, Leather, Enchanting and
  Cooking (Meat) use subclass alone.
- Reagent bag (bag 5) is scanned along with the backpack and bags 1–4.
- The panel uses the mailbox frame's strata and sits above it, instead of `DIALOG`.

### Removed
- The unvalidated raw-fish list no longer attaches anything. It is kept as `ns.PendingFish`
  for the audit command.

### Added
- `/mailstrom audit`: read-only listing of bag trade goods and their category decisions.
- `/mailstrom help`.
- Lua 5.1 test suite (`lua5.1 tests/run.lua`): classification fixtures for all eight
  categories, selection and capacity logic, a stubbed-API attachment engine, and static
  checks (no send, money or COD references).
- `.luacheckrc` and documentation: `docs/API_NOTES.md`, `docs/IN_GAME_TEST_CHECKLIST.md`.

### Known limitations
- Classification is unverified against Forever item data. Use `/mailstrom audit` to check.
- Whether several stacks can attach in one click on Forever is unverified.
- Ore, bar and gem rules are English-name based.

## 0.1.0 — Prototype

- Initial prototype: eight category buttons beside the Send Mail tab, whole-stack attachment
  from bags, and English-name rules for ore and bars.
