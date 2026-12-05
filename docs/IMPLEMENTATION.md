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
