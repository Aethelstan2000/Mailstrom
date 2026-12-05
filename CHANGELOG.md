# Changelog

All notable changes to Mailstrom are recorded here. Versions follow semantic versioning.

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
