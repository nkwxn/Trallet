# Phase 1 Completion Report — Financial Correctness, Persistence and Core Architecture

Date: 2026-12-12
Branch: `main` (local; not pushed)
Commits: `de35155`, `0c6ffa8`, `af40209`, `35857dd`, `b46a07c`, `679a2ea`, plus the `.gitignore` hygiene commit `13519ca`
Environment: Xcode 27.2, macOS 27.2.1, iPhone 18 Pro simulator (iOS 27.2, UDID `55B0ACB5-7790-4CEC-B155-FF19D15E4B09`), Swift 5 mode, iOS 18.0 target, UIKit lifecycle retained.

## 1. Implementation summary

Phase 1 replaced Double-based money handling and name/position-based mutations with an exact `Money` value type, a single pure ledger calculator, a versioned Core Data model with a backed-up, idempotent migration, a shared repository with atomic identity-safe mutations, recoverable typed storage states, secure-by-default media/location handling (Attachment entity + primitive coordinates), confirmed deletion flows, safe history grouping, and offline manual FX with the embedded credential removed. Every existing UIKit screen, storyboard, XIB and the SwiftUI tab container remain in place.

## 2. Task completion matrix

| Task | Status | Primary evidence |
|---|---|---|
| T1.1 Money and currency metadata | Complete | `Money`/`CurrencyMetadata`/`MoneyFormatter`; `MoneyTests` (15) + `CurrencyMetadataTests` (5) |
| T1.2 Pure ledger domain | Complete | `LedgerCalculator`, `TransactionGrouper`, snapshots; ARCHITECTURE §6 worked example reproduced; 19 tests |
| T1.3 Versioned model and migration | Complete | `Trallet2.xcdatamodel`, backup/migration/backfill pipeline; `MigrationTests` (10) |
| T1.4 Shared repository and adapter | Complete | Protocols + `CoreDataLedgerRepository` + `ManagedMapper`; `RepositoryTests` (14) |
| T1.5 UIKit integration | Complete | Repository-routed flows; confirmed deletes; nil-date history fix; UI journeys |
| T1.5b transaction synchronization | Preserved | 18 update tests + 3 edit UI journeys green through the adapter |
| T1.6 Recoverable storage and errors | Complete | Typed `StorageState`, recovery view, no `fatalError`, sanitized logging; failure tests |
| T1.7 Receipt and location integrity | Complete | Media pass + `Attachment` model, PHPicker, manual location; `AttachmentLocationMigrationTests` (6) |
| T1.8 FX decoupling | Complete (code) | Credential/network removed; manual Decimal rates; reference-limit label; snapshot policy |

## 3. Architecture changes

See `ARCHITECTURE.md` §12. Summary: new `Domain/{Models,Ledger,Repositories}` and `Data/{Persistence,Repositories,Mappers}` layers; `AppDelegate`-owned `PersistentStoreController`; `CoreDataHelper` retained as a compatibility facade; `Features/Recovery/StorageRecoveryView`; `Services/{AppLog,MoneyFormatter}`.

## 4. Migration validation

- Genuine v1 SQLite stores built by `LegacyStoreBuilder` upgrade to v2 with record counts preserved (4 wallets/15 transactions), exact minor units (IDR 25,000 → 2,500,000; JPY 3,000 → 3,000), UUIDs generated exactly once, duplicate wallet names isolated, relationships intact, receipts and locations migrated and readable, missing dates still nil, malformed payloads preserved, and cached legacy totals reconciled to the ledger.
- Idempotence: a second launch performs no backfill; interrupted runs resume (fill-only-nil + marker); a corrupt store is reported unavailable and left byte-identical with no backup written; the pre-migration backup opens with the legacy model and matches counts.
- Verification limitation: store-metadata flags were not durable on this SDK, so the backfill guard uses a per-store marker file plus a nil-ID check (documented).

## 5. Financial correctness evidence

The ARCHITECTURE worked example passes exactly: opening 500 + top-up 100 − cash 75 with card 50 and budget 400 → cash 525, cash expense 75, card 50, trip 125, remaining 275; editing cash to 80 → 520/130/270; deleting the card expense → 520/80/320. Funding never enters expense metrics; opening is excluded from income totals; negative cash and overruns are valid values; card limits never act as funding; all additions are checked and mixed currencies are rejected.

## 6. Resolved defects

D-01 (nil-date crash), D-03 (name/position mutations), D-04 (no transaction deletion), D-06 (no rate snapshot), D-09 (data-bearing prints), D-12 (no file protection), D-17 (invalid create amounts), plus removal of the embedded FX credential from shipped code (D-05 code portion). Full mapping: `PHASE0_AUDIT.md` Phase 1 resolution index.

## 7. Security and privacy remediation

- FX credential and its network call deleted; no presentation-layer networking; `JSONModel.swift` removed. The key value was never reproduced in code, logs, docs or tests.
- Logging: 24 prints replaced with `os.Logger` messages containing counts and error types only.
- Storage: `completeUntilFirstUserAuthentication` on the store and backups; OS backups intentionally include financial data (documented product decision); no store is ever deleted or recreated to recover.
- **Open owner action:** revoke/rotate the previously exposed FX key at the provider. Until confirmed, D-05 is not fully closed; Git history was not rewritten.

## 8. Automated test results

`xcodebuild -project Trallet.xcodeproj -scheme Trallet -destination 'platform=iOS Simulator,id=55B0ACB5-7790-4CEC-B155-FF19D15E4B09' CODE_SIGNING_ALLOWED=NO test` → **TEST SUCCEEDED**, 128 tests, 0 failures:

- Unit/integration (111): Money 15, CurrencyMetadata 5, Ledger 10, Rate snapshot 4, Grouper 5, Migration 10, Repository 14, Attachment/Location 6, plus the 42 pre-existing Phase 0/T1.5b/T2.3a tests.
- UI (17): the 16 baseline journeys (incl. the 3 T1.5b edit regressions) plus confirmed transaction deletion; wallet deletion updated to the confirmed flow.

Debug (`generic/platform=iOS Simulator`) and Release builds → `BUILD SUCCEEDED`. Release warnings: three legacy transformable attributes (v1/v2) and v1's missing inverse (kept intentionally) plus the AppIntents metadata notice. The intentional "database is not a database" log line comes from the corrupt-store preservation test.

## 9. Remaining known limitations

- Custom `NSSecureUnarchiveFromDataTransformer` subclass registration is not honored on the iOS 27 SDK (verified: the registry resolves custom names to the shared transformer and writes of `UIColor`/`UIImage`/`MKMapItem` fail). Legacy transformable columns therefore remain read-only compatibility fields; authoritative media/location data is the Attachment entity and primitive coordinates.
- Live FX, archive/restore UI, budget editor, search, export and analysis remain Phase 2+/T7.1 scope.
- Manual verification outstanding: physical device (icon styles, camera receipt, location), VoiceOver/Dynamic Type pass, airplane-mode end-to-end (offline behavior is verified by absence of networking and by manual rate entry).
- `testCustomCategoryAlertPresentsAndCancels` remains the documented T-07 alert-monitor race (passed in final runs).

## 10. Outstanding maintainer actions

1. Revoke/rotate the exposed FX API key (external; code no longer contains it).
2. Confirm the file-protection class and OS-backup inclusion policy.
3. Sign off the banker's-rounding policy for calculated conversions.
4. Review and push the six local Phase 1 commits when satisfied (no push was performed).

## 11. Phase 1 exit assessment

All Phase 1 definition-of-done items are satisfied with executed evidence: money arithmetic is Double-free outside the documented legacy bridge; identifiers are stable; legacy data survives migration with backup/validation; summaries derive from the ledger; opening balances and top-ups are excluded from expense metrics; CRUD and confirmed deletion work; duplicate names are isolated; failed saves preserve committed data; repeated saves do not duplicate; missing dates no longer crash; receipts and locations are preserved; UIKit and SwiftUI navigation remain functional; branding is untouched; offline domestic/international creation works; the unapproved credential-backed request is gone; sensitive logging is removed; unit/integration/migration/UI suites pass; Debug and Release builds succeed; and TASKS/MEMORY/ARCHITECTURE/PHASE0_AUDIT reflect the implementation.

Status: **Phase 1 complete, pending maintainer review and the external credential rotation.**
