# Trallet | System Architecture

Status: proposed incremental target architecture, 2026-12-06. Baseline: main tree `a3da161f7f0f01b85236d9151465ffba465e4927`. Do not mistake target folders or schemas for implemented source.

## 1. Existing architecture (verified in repository)

- `Trallet.xcodeproj`: one application target, iOS 18.0 app target (project defaults are 13.4), Swift 5 language mode, bundle ID `com.nkwxn.Trallet`.
- `Supporting Files/AppDelegate.swift`: UIKit application entry and NSPersistentContainer named Trallet.
- `Supporting Files/SceneDelegate.swift`: installs UIHostingController(rootView: TabContainerView()).
- `Features/Tab Container/TabContainerView.swift`: Wallets, Analysis and Profile tabs. Wallets hosts TripWalletsSwiftUIWrapper; Analysis and Profile are placeholders.
- `Controllers/TripWallets.swift`: UIViewControllerRepresentable wraps storyboard TripWallets in UINavigationController. Legacy wallet and transaction flows use storyboard segues, UITableViewController and XIB cells.
- `Models/CoreDataHelper.swift`: fetches and caches managed objects, creates opening balance entries, updates stored totals and saves directly. Transaction create and update (T1.5b, 2026-12-06) apply all edited fields on the live object and derive cached wallet totals from the wallet's committed ledger through one shared reconcile, in a single save that returns a success flag and rolls back on failure with cached-array cleanup; opening-balance edits and non-positive amounts are rejected; income totals exclude the protected opening-funding entry while cash balance includes it. Deletion still uses name matching and unsafe array access; fetch-error logging remains. AppDelegate has fatalError paths and a `#if DEBUG` `-uitest-store-path` launch hook that isolates UI-test stores.
- Transaction edit refresh (T1.5b): save → `TransactionDetailController` refreshes via the restored `PreviousPageDelegate` chain from `NewTransactionController`, then notifies `WalletDetailController` through an `onTransactionUpdated` closure wired at segue preparation. Wallet list refreshes on pop-back via `viewWillAppear`. The chain must not depend on modal presentation lifecycle (`viewWillAppear` is unreliable under page-sheet dismissal).
- `Models/Trallet.xcdatamodeld`: Wallet and Transaction entities. Transaction has a to-one parentWallet with Nullify deletion rule, no inverse declared. Values use Double; no persistent UUID attributes.
- `Models/JSONModel.swift`, `Controllers/Custom View/TableView/New Wallet View/MoneyConversionCell.swift`: FX response model and URLSession request embedded in UIKit cell. `homeCurrency` is stored in UserDefaults. Audit credential handling and retire direct network access from cells.
- `Models/LocationManager.swift`, `Controllers/SelectLocationViewController.swift`: MapKit/CoreLocation integration. LocationManager.findLocations is a stub. Optional image attachments and map items are transformables. Verify the working flows instead of assuming completeness.

## 2. Target architecture and stack

| Layer | Choice | Responsibility |
|---|---|---|
| Legacy presentation | UIKit, Storyboards, XIB | Existing flows; bug fixes remain UIKit |
| New presentation | SwiftUI, Observation (`@Observable`), Swift Charts | Profile, budget, insights, new standalone views |
| State | MVVM, `@MainActor`, explicit DI | UI state, validation feedback, actions |
| Domain | Foundation, value types, pure calculations | Money, ledger rules, currency, budget and reporting |
| Data | Core Data, NSPersistentContainer, SQLite persistent store | Local transactions, migration, repositories |
| Settings | UserDefaults | Non-sensitive preferences, preserve homeCurrency |
| Media | PhotosUI, existing UIKit camera where needed, protected local storage | Receipt selection and rendering |
| Location | MapKit, CoreLocation | Optional location selection and text fallback |
| Services | Foundation, URLSession only if approved, OSLog | Export, optional FX, sanitized errors |
| Testing | XCTest, XCUITest; isolated Core Data stores | Domain, integration, migration, UI regression |
| Distribution | Xcode archive, TestFlight, GitHub Actions macOS runner | Build checks and controlled releases |

No backend, authentication, SwiftData, third-party persistence, analytics or cloud sync in v1. Keep existing lifecycle and build target. Swift 6 language mode is a separate decision. Use dependency injection, not a framework, for the app environment.

## 3. Proposed folder structure

Preserve existing paths until a task explicitly moves them; do not perform a bulk reorganization. Paths below are relative to the repository root.

```text
Trallet/
  Controllers/                    # existing UIKit controllers/custom views
  Views/                          # existing storyboard/XIB resources
  Models/                         # existing managed model and compatibility helpers
    Trallet.xcdatamodeld/
    CoreDataHelper.swift           # transitional adapter; retire only after parity
  Supporting Files/               # existing lifecycle, Info.plist, Assets.xcassets
  Features/
    Tab Container/                # existing SwiftUI root
    Profile/                      # new SwiftUI views/view models
    Budget/                       # new SwiftUI views/view models
    Insights/                     # new SwiftUI views/view models
    TransactionFilters/           # optional hosted SwiftUI filter sheet
  App/                            # app environment, dependency composition
  Domain/
    Models/                       # WalletSnapshot, LedgerEntry, Money, Currency
    Ledger/                       # validation, aggregation and reconciliation
    Repositories/                 # narrow repository protocols
  Data/
    Persistence/                  # container access, migration and store recovery
    Repositories/                 # Core Data implementations
    Mappers/                      # managed objects <-> value types
  Services/                       # FX (manual first), export, settings, media
  DesignSystem/                   # tokens, SwiftUI components and UIKit adapters
  Resources/                      # Localizable.xcstrings and bundled fixtures if needed
TralletTests/                     # proposed unit/integration test target
TralletUITests/                   # proposed UI test target
.github/workflows/                # proposed CI
AGENTS.md ... MEMORY.md           # root project governance
```

Keep storyboards, IBOutlet/IBAction references and reuse IDs valid. Add new source/resource files to the target and inspect project-file diffs. Avoid moving asset catalogs until their usages are audited.

## 4. Current persistence schema (v1 legacy)

Exact persisted identifiers from the existing model, grouped for readability.

| Entity | Attributes / relationships | Type |
|---|---|---|
| Wallet | walletName, walletBaseCurrency, walletThumb | String |
| Wallet | walletCreationDate | Date |
| Wallet | walletBaseBalance | Double |
| Wallet | walletCashTotalExpense, walletCashTotalIncome, walletOriginConvertionCash, conversionRate, walletCreditCardExpense, walletCreditCardLimit | optional Double (scalar generated accessors) |
| Wallet | walletOriginCurrency, walletCreditCardCurrency | optional String |
| Wallet | walletThumbBG | Transformable |
| Transaction | transAmount | Double |
| Transaction | transCategory, transType | String |
| Transaction | transDateTime | optional Date |
| Transaction | transNotes, transPaymentMethod, transLocationKeyword | optional String |
| Transaction | transAttachments, transLocationItem | optional Transformable |
| Transaction | parentWallet | to-one Wallet, Nullify, no inverse in model |

Legacy string enums are `Income`, `Expense`, `Cash`, `Credit Card`; income category `Opening Balance` is created automatically. Existing income writes usually omit payment method. No standalone profile entity exists. Do not remove legacy fields in the first migration.

## 5. Proposed versioned schema (logical contract)

Implement these as additive fields to existing entities where practical, then populate through an explicit, tested migration/backfill. Use a new model version, preserve the original version and configure the current model. Field naming may adapt to Core Data conventions, but document any deviation. Requiredness below describes validated post-migration data, not necessarily first-stage model optionality.

| Entity | Field | Type / rule |
|---|---|---|
| Wallet | id | UUID, stable unique, backfilled once |
| Wallet | walletName, walletBaseCurrency, walletCreationDate | existing fields retained; name trimmed/nonempty, currency ISO 4217 |
| Wallet | currencyScale | Int16, immutable fraction digits (e.g. JPY 0, USD 2, KWD 3) |
| Wallet | updatedAt, archivedAt | Date; archivedAt optional |
| Wallet | budgetMinor | Int64 optional (Core Data NSNumber accessor or explicit presence); >0 when set |
| Wallet | homeCurrencyCode, homeCurrencyScale | optional String / Int16; both present or both absent |
| Wallet | defaultHomeRate, defaultRateAt, defaultRateSource | Decimal / Date / String optional; home units per trip unit, manual or approved provider |
| Wallet | cardLimitMinor, cardLimitCurrencyCode | optional Int64 / String; limit informational, scale from stored currency metadata |
| Wallet | transactions | to-many Transaction, inverse parentWallet, Cascade |
| Transaction | id | UUID, stable unique |
| Transaction | parentWallet | required to-one Wallet after backfill, inverse transactions; Nullify from transaction side |
| Transaction | kind | String enum: openingBalance, topUp, expense |
| Transaction | amountMinor, currencyCode, currencyScale | Int64 >=0 (expense/topUp >0), String, Int16; match parent wallet |
| Transaction | paymentMethod | String enum cash/card; nil for funding (funding always cash) |
| Transaction | transCategory, transDateTime, transNotes | reuse legacy columns; date required for new records (legacy unknown dates preserved), notes optional |
| Transaction | createdAt, updatedAt | Date; optional for unresolved legacy records, required for new records; backfill creation timestamp from known transaction date where possible |
| Transaction | homeCurrencyCode, homeCurrencyScale, homeRate, homeRateAt, homeRateSource, homeAmountMinor | optional snapshot fields; either valid complete snapshot or no conversion |
| Transaction | locationName, latitude, longitude | optional String / Double / Double; coordinate pair present together and valid, not money |
| Transaction | attachments | to-many Attachment, Cascade; preserve legacy transformable until verified migration |
| Attachment | id, transaction, content, mimeType, createdAt | UUID, inverse required to-one Transaction (Nullify), Binary Data with external storage allowed, String, Date |

Retain legacy thumbnail text and transformable color until safe conversion is independently approved. Store attachment data in Core Data Binary Data (external storage allowed), use bounded decoded images/thumbnails, and migrate without degrading existing originals. For new receipts, proposed limit: 5 images per transaction, 5 MB encoded each; downsample or explain why a file exceeds the limit. Never truncate old attachments during migration.

`ProfileSettings` is a value type persisted in UserDefaults: optional display name, home currency code (`homeCurrency` legacy key retained or migrated), appearance enum `system/light/dark`. No password or real account. App reset removes all wallet/transaction/attachment records and app-owned preferences; use one safe store operation, handle failure and restore defaults only on success. Do not promise erasure of copies already exported or held in OS backups.

## 6. Money, ledger and conversion rules

- `Money` stores `Int64 minorUnits`, currency code and scale. Parse locale-aware input via Decimal; reject unsupported currency, excessive fractional digits, invalid/negative amounts and integer overflow. Round calculated conversions using a documented midpoint policy (proposed bankers rounding) exactly once at target currency precision; do not round original input silently. Never use Double for money after migration except compatibility adapters. Decimal exchange rates must be positive, finite and representable; same-currency rate = 1.
- One wallet has one accounting currency. All entries, including card expenses, are normalized by entering amounts in this currency. No third-currency tender in v1. Home equivalent is optional; snapshot a rate per new expense or funding entry when available. The rate is home currency units per accounting unit. Example: 100 USD at 16,000 IDR/USD = 1,600,000 IDR. Preserve the original snapshot when editing amount; recompute home amount using that rate. Changing rate requires explicit user action. Do not sum different home currencies; suppress a complete home total if any expense lacks a comparable snapshot, or label the subtotal and coverage clearly.
- Use checked addition/subtraction and Decimal conversions. A single protected opening balance (zero allowed) per wallet. Top-ups and opening balance are cash funding, not spending. Cash income is not revenue. No card top-up. Negative cash balance and budget overruns are valid recorded states with warning, not validation failures.
- Cash available = opening balance + top-ups - cash expenses. Card spend = sum of card expenses. Total trip spend = cash expenses + card expenses. Budget remaining = budget - total trip spend. Card limit remaining = comparable same-currency limit - card spend; otherwise display reference only. A missing budget/rate/limit is absent, not zero.
- Never independently increment legacy cached totals for an edit/delete. Authoritative values derive from the ledger. During coexistence, recompute compatibility cache fields within the same save, with a tested mapping of legacy cash vs card totals. Prefer direct repository aggregation later.
- Protect against rapid repeated save actions. Use stable draft operation identity, disable Save while in flight, and retry the same operation without duplicate creation after an ambiguous result.
- Archived wallets are read-only until restored. Delete by persistent ID and use explicit inverse/cascade after migration; before migration use a wallet object-ID predicate and transaction-specific deletion. Do not delete by name. Confirm and test cascade; never remove records from other wallets.

### Worked example

USD wallet: opening $500, top-up $100, cash expense $75, card expense $50, budget $400. Cash available $525; card spend $50; total spend $125; remaining budget $275. Edit cash expense to $80: $520 cash, $130 spend, $270 budget remaining. Delete the card expense: $80 spend, $320 remaining. No double-counting funding.

## 7. Migration and recovery

1. Add regression fixtures for real schema shapes using synthetic data, including duplicate names, missing dates, mismatched legacy totals, both currency fields and attachments. Use temporary SQLite stores, not only in-memory.
2. Preserve the legacy model and create an additive model version. Test lightweight inference; use explicit migration where relationship/transformable changes require it. Backfill stable UUIDs and new optional columns idempotently. Do not make new fields required until every valid row has been mapped.
3. Convert legacy Double using a documented Decimal-from-text strategy and currency scale; report material precision loss. Map legacy type/method strings exactly. Inspect missing/unknown values and inconsistencies; never infer card denomination from a card limit or fabricate opening amounts, rate timestamps, dates or locations. Missing dates may be displayed as Unknown date for legacy records; new writes require dates. If migration cannot establish a trustworthy ledger, preserve the original store and enter a recoverable read-only state, with a sanitized diagnostic and retry path.
4. Compare pre/post counts, per-wallet amounts, attachment readability, relationships, and derived vs stored legacy totals. A known cache mismatch can be recomputed only from unambiguous transactions; document the reconciliation in tests. If source ledger is ambiguous, block mutation and ask for maintainer-approved repair logic. Do not silently discard history.
5. Back up a consistent store (including SQLite sidecars where applicable, via supported Core Data store APIs, not a live file copy) before any irreversible migration; protect backups as private data and clean temporary copies after successful verification. On failure do not replace, delete or reseed user data. Show safe recovery state instead of crashing.
6. Roll out with both UIKit and SwiftUI using the same repository. Remove legacy fields/helpers only in a later approved migration with upgrade and rollback strategy.

## 8. Data flow and interoperability

```mermaid
flowchart TD
    A[AppDelegate / SceneDelegate] --> B[App environment and persistent container]
    B --> C[SwiftUI TabContainerView]
    C --> D[UIKit wallet navigation wrapper]
    C --> E[SwiftUI Profile]
    D --> F[Existing UIKit screens]
    D --> G[Hosted SwiftUI Budget / Insights / Filters]
    E --> H[Settings service]
    F --> I[Shared ledger / repository adapter]
    G --> J[SwiftUI view model]
    J --> I
    I --> K[Domain validation and calculations]
    I --> L[Core Data repository]
    L --> M[(Local Core Data store)]
    L --> N[Immutable snapshots / changes]
    N --> F
    N --> J
    J --> O[Export service]
    F --> P[Optional media / location services]
```

Mutation sequence: screen creates a draft -> shared service validates -> repository performs changes on its context queue -> reconcile derived compatibility fields -> save once -> return value snapshot or typed error -> refresh observers after successful save. On failure roll back and retain draft; no success animation or stale totals. Use an injected repository shared by existing CoreDataHelper facade and new view models. Define context merge strategy explicitly (`automaticallyMergesChangesFromParent` where applicable) and observe committed changes for refresh; avoid duplicate arrays as source of truth. Keep UI on main actor. Core Data objects stay within the owning context; transfer UUIDs/object IDs or immutable snapshots.

Reads use predicates by wallet ID, stable sorting by transaction date (nil handled explicitly), then creation time and UUID. Group dates in the current display timezone using Calendar; do not group by formatted strings. Use indexed attributes/fetch limits where measurement warrants. No network calls from a cell or SwiftUI body. FX refresh is optional, disabled until approved, injected and mockable. Location/manual fallback remains independent of financial saves.

## 9. Security, reliability and validation

Use app sandbox and appropriate iOS file protection; confirm store and attachments accessibility after device unlock. Avoid private details in OSLog, crash reports, preview fixtures or CI. No private API credentials in a distributed binary; audit legacy FX source and rotate exposed credentials if present. Use native photo picker without broad library access where possible. Request camera/location only when needed and retain manual alternatives. Review actual Info.plist usage descriptions and privacy manifest requirements for the shipped target. No unapproved data egress.

Tests: pure ledger/rounding; repository CRUD, atomic rollback, duplicate submissions, archived-wallet guards, deletion isolation, migration and relaunch with SQLite; CSV escaping/formula defense; profile defaults; UI smoke and permission refusal, offline, large text, dark mode. Use mock services and synthetic data. CI uses a macOS runner and a discovered simulator, a shared scheme, and no secrets for simulator tests. Build/archive on the actual Xcode toolchain. Document checks and evidence in TASKS/MEMORY.

## 10. Testing architecture (established Phase 0, 2026-12-06)

- Targets and scheme: `TralletTests` (hosted unit/integration, `@testable import Trallet`) and `TralletUITests` (XCUITest), both included in the shared, version-controlled `Trallet` scheme (`Trallet.xcodeproj/xcshareddata/xcschemes/Trallet.xcscheme`).
- Store isolation: unit tests use an in-memory container or a temporary SQLite file created per test; UI tests launch the app with `-uitest-store-path <temporary path>` and never touch a production store. Temporary-store teardown detaches persistent stores before deleting the SQLite/WAL/SHM files.
- Model sharing: all test containers reuse the host app's single `NSManagedObjectModel` instance; loading separate model copies causes ambiguous entity descriptions (`Wallet(entity)`/`Transaction(entity)`) in hosted tests.
- Deterministic data: fixed epoch dates, `en_US` locale pinned in UI-test launch arguments, synthetic 1×1 receipt images, synthetic `MKMapItem` locations, and `LegacyWalletFixture` covering domestic/overseas wallets, identically named pairs, opening/top-up/cash/card entries, custom categories, notes, missing dates and malformed legacy rows.
- Test seams: accessibility identifiers and the DEBUG-only `-uitest-store-path`/`-uitest-seed`/`-uitest-seed-audit` hooks are the only production-code accommodations; hooks compile out of Release builds.
- Known-defect policy: the baseline suite contains no permanently failing tests. Confirmed defects are recorded in `PHASE0_AUDIT.md` with runtime/static evidence and mapped to roadmap tasks; automation that cannot be made deterministic is downgraded to a documented manual step rather than weakening assertions.

## 11. Verified legacy financial semantics (Phase 0 baseline, 2026-12-06)

`walletBaseCurrency` is the wallet's accounting currency; every transaction amount, cached total, credit-card limit and credit-card expense is denominated in it. `walletOriginCurrency` and `walletOriginConvertionCash` record the home-currency amount converted into the base-currency opening balance for international wallets; the applied rate is not persisted (no snapshot). Home currency is a global `UserDefaults` value. The opening balance is a protected income entry included in cash balance but excluded from income totals. Income/top-ups add to balance and income totals; cash expenses subtract from balance and add to cash expenses; credit-card expenses accumulate only toward credit-card usage. Updates reconcile all cached totals from the ledger in one save with rollback (T1.5b); wallet deletion still matches transactions by wallet name and deletes by array position. One wallet-to-many transactions via `parentWallet` (Nullify, no inverse). Detailed evidence and defect mapping: `PHASE0_AUDIT.md` §3–§4.

## 12. Phase 1 implemented architecture (2026-12-12)

This section records what the code now does. Earlier sections remain the target contracts; where they differ, this section is authoritative for the implementation.

### 12.1 Money and currency

- `Trallet/Domain/Models/Money.swift`: `Money { minorUnits: Int64, currency: CurrencyMetadata }`, Foundation-only. Construction: `init(minorUnits:)`, `init(calculated:)` (one banker's rounding at scale), `init(exactMajor:)` (rejects excess fractional digits), `parse(_:currency:locale:allowsNegative:)` (locale separators, no silent rounding). Arithmetic is checked (`adding`/`subtracting` throw `.overflow`/`.underflow`/`.currencyMismatch`); `converted(homePerUnit:to:)` uses `Decimal` with a single banker's rounding at the target scale.
- `CurrencyMetadata`/`CurrencyCatalog`: validated ISO 4217 code + immutable scale (default 2; 0 for BIF, CLP, DJF, GNF, ISK, JPY, KMF, KRW, PYG, RWF, UGX, UYI, VND, VUV, XAF, XOF, XPF; 3 for BHD, IQD, JOD, KWD, LYD, OMR, TND). IDR stays 2 per ISO even when displayed in whole rupiah.
- `MoneyFormatter` (Services) is locale-aware and separate from arithmetic. `Money.legacy(_:currency:)` is the only `Double` entry point (shortest round-trip text → `Decimal` → one rounding; returns a precision-loss flag) and is used only by migration and the `CoreDataHelper` adapter.

### 12.2 Ledger domain

- `TransactionKind` (openingBalance, topUp, cashExpense, cardExpense), `PaymentMethod` (cash, card; funding has none), `LocationInfo` (validated coordinates), `ExchangeRateSnapshot` (`homeCurrency`, positive `Decimal` rate in home units per accounting unit, `RateSource.manual`, optional `capturedAt`), `LedgerEntry`, `WalletSnapshot` (+ `WalletFinancialSummary`), drafts, and `LedgerError`/`RepositoryError`/`ValidationCode`.
- `LedgerCalculator.summary(entries:configuration:)` is the single financial authority: cash available = opening + top-ups − cash expenses; card spend and total trip spend; budget remaining (nil when absent); card limit never funding and reference-only when its currency differs; negative cash and overruns are valid values; all additions checked.
- `TransactionGrouper` groups by `Calendar` day (no formatted strings) and places undated records in a trailing unknown-date section with deterministic ordering. The UIKit history uses the same rules through the adapter (ascending order preserving legacy UX).

### 12.3 Versioned schema and migration

- Models: `Trallet.xcdatamodel` (v1, preserved untouched as the migration source) and `Trallet2.xcdatamodel` (current). v2 is additive: Wallet `id`, `currencyScale`, `updatedAt`, `archivedAt`, `budgetMinor`, home-currency metadata, default manual rate, `cardLimitMinor`/`cardLimitCurrencyCode`, and `transactions` (Cascade, inverse of `parentWallet`); Transaction `id`, `kind`, `amountMinor`, `currencyCode`/`Scale`, `paymentMethod`, `createdAt`/`updatedAt`, home-snapshot fields, `locationName`/`latitude`/`longitude`, and `attachments` (Cascade); new `Attachment` entity (`id`, `content` binary with external storage, `mimeType`, `createdAt`, `sortOrder`, `transaction` Nullify). Legacy columns remain; legacy Double caches are derived compatibility values.
- `PersistentStoreController` detects legacy stores from metadata before loading, writes a consistent backup through a read-only coordinator + `migratePersistentStore` into `Application Support/TralletBackup/pre-migration.sqlite`, then loads with automatic inference. Load failures map to `StorageState.unavailable/.readOnly` and are never repaired by deleting data. Store and backup files use `NSFileProtectionType.completeUntilFirstUserAuthentication`; OS backup inclusion is intentional.
- `StoreBackfiller` runs one classified, validated, single-save pass per store (guarded by a `<store>.backfill-v1` marker plus a nil-ID check): assigns UUIDs once, maps legacy type/category/payment method to kinds (missing method on income = funding convention; missing method on expense = cash), converts amounts with the documented Decimal-from-text policy and reports precision loss, keeps unknown dates nil, preserves malformed/undecodable payloads with anomaly flags, reconciles legacy cached totals through `ManagedMapper`, and validates before saving (rollback + read-only state on failure). A second `<store>.media-v1` pass migrates receipt images into ordered `Attachment` rows (lossless PNG; legacy payload retained) and `MKMapItem` into validated primitive coordinates, without fabricating missing values.
- Platform note: on the iOS 27 SDK, custom `NSSecureUnarchiveFromDataTransformer` names are not honored (the registry returns the shared transformer and writes of `UIColor`/`UIImage`/`MKMapItem` through such attributes fail). Legacy transformables therefore remain read-only compatibility columns; new authoritative media/location data lives in `Attachment` and primitive fields.

### 12.4 Repository and dependency injection

- Protocols: `WalletRepositoryProtocol` (create/read/update/delete, budget, archive) and `TransactionRepositoryProtocol` (create/update/delete, snapshot, ledger) in `Domain/Repositories`; implementations in `Data/Repositories/CoreDataLedgerRepository`, constructed with an explicit `NSManagedObjectContext`.
- Mutations resolve targets by UUID only, validate drafts (name, non-negative opening balance, amount > 0, currency match, attachment limits, rate validity), apply inside a single change set, reconcile legacy caches, save once, and `rollback()` on failure. Duplicate submissions are suppressed by a stable `operationID` registry (in-flight + completed creates/deletes). Opening-balance entries are protected from edit/delete; archived wallets reject writes; deletion cascades only owned records.
- `CoreDataHelper` remains as a transitional facade with its original signatures (its `Double` parameters are the legacy boundary); it forwards all writes through the repository and re-exposes managed-object arrays for the existing UIKit screens. `AppDelegate` owns a `PersistentStoreController` and builds containers from it; DEBUG seed/store-path hooks are `#if DEBUG`.

### 12.5 State synchronization and UI

- Committed-state publishing is unchanged from T1.5b: controllers call the repository, and only on success dismiss and invoke `PreviousPageDelegate`/`onTransactionUpdated`, which refresh detail, history, wallet detail and the wallet list. View context sets `automaticallyMergesChangesFromParent`.
- UIKit additions: confirmed wallet deletion, per-transaction deletion (detail toolbar + trailing swipe, both confirmed), double-submit guards on Save, save-failure alerts that preserve the draft, calendar-based history sections with an Unknown-date row, `PHPickerViewController` receipts (≤5 per transaction, ≤5 MB each for new data; camera unchanged), manual location entry/clear, and a "Transaction Limit (reference)" label when the limit currency differs from the accounting currency. `MoneyConversionCell` computes with `Decimal`/`Money` from manual rates and flags invalid rates inline; no presentation component performs networking.
- Recovery UI: `StorageRecoveryView` (SwiftUI) is shown instead of the tab container when storage is unavailable/read-only, with a retry that rebuilds the store controller without touching data.

### 12.6 Verification status

Automated: 128 tests (111 unit/integration + 17 UI) on iPhone 18 Pro (iOS 27.2) with Xcode 27.2; Debug and Release simulator builds succeed. Residual: three legacy transformable warnings (v1/v2) and v1's missing inverse, both documented; physical-device, VoiceOver/Dynamic Type and airplane-mode UI checks remain manual.

## 13. Phase 2 implemented architecture (2026-12-14)

### 13.1 Shared design system

- `Trallet/DesignSystem/` is a presentation-support layer, not a new UI framework: `AppColors` (named assets + UIKit fallbacks), `AppDesign` (spacing/radius/typography tokens and Dynamic-Type font helpers), `DesignComponents` (SwiftUI MoneyLabel, WalletSummaryCard, TransactionRow, CategoryIcon, EmptyStateView, InlineErrorView, PrimaryActionButton) and `AppMoneyAdapter` (UIKit formatting). Domain/repository types remain the source of financial values; components format only.
- Named colors resolve from `Assets.xcassets` in both SwiftUI and UIKit. The repaired `CardBackgroundColor` keeps its sRGB components and built-in alpha; callers do not re-apply opacity.

### 13.2 Wallet lifecycle state

- Active/archived state lives on `Wallet.archivedAt` and flows through `WalletRepositoryProtocol.setArchived`. `CoreDataHelper` exposes deterministic `activeWallets`/`archivedWallets` views (updated/created descending, name, UUID) and refreshes after mutation. `WalletDetailController` rebuilds its navigation items and title from state after archive/restore.
- Archived read-only rules are enforced in `CoreDataLedgerRepository`: `createTransaction`, `updateTransaction`, `deleteTransaction`, `updateWallet` and `setBudget` throw `RepositoryError.archivedReadOnly`. Presentation disabling is secondary. Opening balance remains protected separately.

### 13.3 Transaction query and search model

- `TransactionQuery` is a pure value type (search text, kind set, category set, payment method set, optional start/end day). `TransactionQueryMatcher` performs trimmed, case/diacritic-insensitive partial matching on category/notes, OR semantics within each dimension, AND across dimensions, and calendar-day ranges (start inclusive, next-day exclusive) via `Calendar`, excluding undated legacy rows only when a date bound exists.
- `TransactionRepositoryProtocol.transactions(forWallet:matching:)` applies the query at the repository boundary scoped by persistent wallet UUID. `CoreDataHelper` applies the same matcher to managed rows for the UIKit history, then groups newest-first with an `nil` "Unknown date" section. Query results never feed wallet summaries.

### 13.4 UIKit/SwiftUI filter interoperability

- The UIKit wallet detail screen owns navigation and applies filters. `TransactionFilterSheet` (SwiftUI) is presented through `UIHostingController`; it holds a local draft, exposes Reset/Apply/Cancel, and commits a `TransactionQuery` only on Apply. Cancelling leaves the previously applied query untouched.

### 13.5a Floating Add Transaction control

`FloatingAddButton` (DesignSystem) hosts a 56pt control on the navigation controller view (not the table view, whose scroll content swallows taps). It uses the native `UIGlassEffect` via `UIVisualEffectView` tinted with `AccentColor` on iOS 26+, and an `ActionFill` fill fallback on iOS 18–25. The old storyboard bar button was removed; `OpenNewTrasaction` is now a manual segue on `WalletDetailController`, triggered by the FAB via `performSegue`. The control is hidden for archived wallets.

### 13.5 Transaction draft and save state

- `NewTransactionController` (UIKit) keeps a draft (`type`, `category`, `dateTime`, `Money?` amount, payment method, notes, attachments, location). A single `draftOperationID` is reused for create/update attempts so repository duplicate protection is effective across repeated Save taps and retries. Money-based `CoreDataHelper` overloads avoid Double parsing; the legacy Double overload remains a compatibility bridge. `isSaving` blocks re-entry; failures preserve the draft and show a recoverable alert; modified drafts confirm before cancel.

### 13.6 Verification status (Phase 2)

Automated: 170 tests (146 unit/integration + 24 UI) on iPhone 18 Pro (iOS 27.2, UDID `55B0ACB5-7790-4CEC-B155-FF19D15E4B09`), 0 failures; Debug and Release simulator builds succeed; `Scripts/generate_app_icon.py --validate` OK. Manual/not-run items (rendered contrast, full VoiceOver/Dynamic Type traversal, physical device, airplane-mode UI) are recorded in `PHASE2_REPORT.md`.

## 14. Phase 3 implemented architecture (2026-12-16)

This section records what Phase 3 actually implements. Sections 2–5 remain the target/contract; where they differ, this section and the source are authoritative.

### 14.1 Settings model and service

- `Domain/Models/ProfileSettings.swift`: Foundation-only `ProfileSettings` (trimmed optional `displayName`, validated `CurrencyMetadata?` `homeCurrency`, `AppearancePreference` `system`/`light`/`dark`) with centralized `Keys`: `profile.displayName`, `profile.appearance`, and the unchanged legacy key `homeCurrency`.
- `Services/Settings/SettingsService.swift`: `@MainActor` concrete service owning all reads and writes in an injected `UserDefaults` (`.standard` in the app, isolated suites in tests). Decoding is defensive: malformed appearance → `.system`, empty/unsupported currency → `nil`, blank name → `nil`; a valid legacy `homeCurrency` value is reused in place with no migration or reset. `restoreDefaults()` removes only the three Trallet keys (never `removePersistentDomain`). `observe(owner:handler:)` registers weak-owner observers pruned on publish/deallocation.
- Legacy compatibility: `AmountMoneyCell` and `MoneyConversionCell` no longer touch `UserDefaults`; `NewWalletController` injects the service and prefills the default currency (trip currency field and FX origin field) via `prefillDefaultCurrency(_:)`. The legacy direct writes (trip currency → `homeCurrency`, FX origin → `homeCurrency`) were removed so Profile is the single owner; per-wallet `homeCurrencyCode`/rate snapshots remain stored on the wallet and opening entry.
- Changing the default currency only changes the prefill of future wallet forms. No existing wallet, rate snapshot, transaction, budget or summary is read or rewritten.

### 14.2 Composition and injection

- `App/AppEnvironment.swift` is the explicit composition root owned by `AppDelegate` (`environment`): it exposes `settings` and `dataReset` and builds a `CoreDataLedgerRepository` on the current `PersistentStoreController`'s view context only when storage is ready (`state.isReady`).
- `SceneDelegate` injects the environment into `TabContainerView(environment:)`; `TabContainerView` passes `settings` to `TripWalletsSwiftUIWrapper` and the environment to the Profile tab; `TripWallets`/`WalletDetailController` forward `settings` along segues (`NewWalletController`, update-wallet flow). `CoreDataHelper.ledgerRepository` exposes the repository to the SwiftUI budget view model. No new global singleton was added; the existing `UIApplication.shared.delegate` composition-root lookup is retained.
- DEBUG-only test seam: `-uitest-defaults-suite <name>` selects an isolated `UserDefaults` suite for settings and the reset journal; it is cleared at launch unless `-uitest-keep-defaults` is present (used by relaunch-persistence journeys). Release builds compile the hook out.

### 14.3 Appearance coordination (one mechanism)

- `AppearancePreference.uiUserInterfaceStyle` maps System/Light/Dark to `.unspecified`/`.light`/`.dark` (`Services/Settings/AppearancePreference+UIKit.swift`).
- `SceneDelegate` applies `window.overrideUserInterfaceStyle` at connect (before the root is shown) and re-applies it through `SettingsService.observe`. Because the whole app — UIKit screens, the `UIHostingController` tab shell, hosted SwiftUI views, navigation/tab bars, alerts, sheets and the in-app splash — lives in that window, all of them inherit the trait. No `preferredColorScheme` modifier or per-controller override exists.
- Changes apply in place without recreating controllers/SwiftUI state. System mode leaves the window `.unspecified`, so iOS appearance changes are followed automatically. The system launch screen and Home Screen icon are OS-controlled and untouched.

### 14.4 Reset coordination

- `LedgerStoreResetting` (`Domain/Repositories/LedgerRepositories.swift`) with `LedgerResetError.storage` (rolled back, nothing committed) and `.incomplete` (saved but rows remain). `CoreDataLedgerRepository.deleteAllLedgerData()` fetches and deletes **all** `Wallet`, `Transaction` and `Attachment` objects in one context and one `save()` (single SQLite transaction), rolls back on failure, clears the operation registry and verifies all three entity counts are zero after saving. The model additionally requires `parentWallet`/`transaction` relationships, so validated saves cannot commit orphan rows; explicit per-entity deletion keeps the operation robust regardless.
- `Services/DataManagement/DataResetService.swift` orchestrates the non-atomic cross-store sequence: (1) `deleteAllLedgerData()`; (2) journal `reset.cleanupPending = true` (in the injected defaults); (3) `settings.restoreDefaults()`; (4) `fileCleanup()` removing `PersistentStoreController.backupDirectory(forStoreAt:)` (`TralletBackup`) via `AppOwnedFileCleanup`. Outcomes: `.completed` (journal cleared) or `.completedWithWarnings(pendingCleanupCount:)` (journal kept, retry finishes cleanup). Errors: `.alreadyInProgress` (single-flight guard), `.storageUnavailable` (storage not ready), `.ledgerDeletionFailed` (nothing deleted, preferences untouched, no journal), `.verificationFailed` (save committed, retry safe). The ledger deletion is never retried automatically at launch; `resumePendingCleanupIfNeeded()` runs after bootstrap only when the journal is set and only cleans files/preferences.
- Ownership: wallets, transactions, budgets, attachments (rows and external binary files removed by Core Data at save), saved locations and the pre-migration backup directory are app-owned and deleted; the store file and backfill markers are kept; exports/shared copies and OS backups are untouched and disclosed in the privacy screen and confirmation alert.
- Post-reset state: `ProfileViewModel` calls `onResetCompleted` only on `.completed`; `TabContainerView` selects Wallets and increments `resetGeneration`, which recreates `TripWalletsSwiftUIWrapper` (`TripWallets` with a fresh `CoreDataHelper` and empty caches), restoring the empty Wallets state with normal tab navigation and immediate wallet creation. Preferences reset returns appearance to System through the same observer.
- Concurrency: all repository mutations and reset run synchronously on the main thread against the single view context, so they cannot interleave; the service's `isResetting` guard plus `DataResetError.alreadyInProgress` rejects re-entry. Mutations addressed to deleted records fail with `.notFound` because resolution is by persistent UUID.

### 14.5 Budget presentation architecture

- `Domain/Models/BudgetProgress.swift` derives presentation values from `Money` + `WalletFinancialSummary`: `percentUsed = spend/budget*100` rounded once to two decimals with banker's rounding; `visualProgress = min(1, max(0, Double(percentUsed)/100))` clamps the bar only; `budgetRemaining`/`overBudgetAmount` stay exact; localized percent text keeps up to two decimals, spoken text uses whole percent (half-up). It returns `nil` for non-positive or mismatched budgets.
- `DesignSystem/BudgetProgressCard.swift`: read-only `BudgetProgressCard` (budget, spent, progress bar tinted by semantic color, explicit status text, combined VoiceOver label, optional archived "Read-only" text; animation skipped under Reduce Motion) and `SetBudgetCard` (prompt for no budget; archived variant not interactive). No persistence or ledger access.
- `WalletDetailController` adds a `BudgetSummaryRow` cell (`UITableViewCell` + `UIHostingConfiguration`, registered in code, no storyboard change) between the status card(s) and the transaction history title. Its content is rebuilt from `cdHelper.walletSnapshot(cdWallet)` on every `reloadData`, so the existing T1.5b/archive/editor-dismissal reload paths keep the summary synchronized and independent of search/filter queries. Tapping the row presents the editor for active wallets only.
- Wallet list cards were intentionally left unchanged (fixed 116 pt legacy prototype, static caption); rationale in DESIGN §11.

### 14.6 SwiftUI budget editor interoperability

- `WalletDetailController.presentBudgetEditor()` builds a `BudgetViewModel` with the wallet snapshot, `cdHelper.ledgerRepository` and a ledger provider for that wallet, then presents `UIHostingController(rootView: BudgetView(model:onDismiss:))` as a sheet. The sheet owns its `NavigationStack` (Cancel toolbar item; Save as `PrimaryActionButton` in the form), matching the existing filter-sheet and modal edit-form pattern. `presentationControllerDidDismiss` and the `onDismiss` completion both call `reloadTable()`.
- `BudgetViewModel` (`@MainActor @Observable`, locale injectable) parses drafts with `Money.parse(..., allowsNegative: false)` at the wallet currency's scale, previews through `LedgerCalculator.summary(entries:configuration:)` with the draft budget in `WalletConfiguration`, and persists through `setBudget(id:budget:)`. Validation messages map `MoneyError`; repository errors map to recoverable copy; failed saves keep the committed budget and draft with Save re-enabled; removal is confirmed and keeps transactions; archived wallets are read-only while the repository still rejects mutations.

### 14.7 Verification status (Phase 3)

See `Reports/PHASE3_REPORT.md` and TASKS.md T3.1–T3.4. Summary: 206 unit/integration tests + 32 UI tests pass on iPhone 18 Pro simulator (iOS 27.2); Debug and Release simulator builds succeed; no Core Data model change or new model version; light/dark and AX XXXL checks captured for the new screens; physical-device, VoiceOver traversal, increased-contrast and iPad checks were not run.

## 15. Phase 4 implemented architecture (2026-12-17)

This section records the implemented reporting and export layers. Sections 2–5 remain the target contract; Phase 3 sections remain valid. No Core Data model/version change was made.

### 15.1 Reporting domain

- `Domain/Reporting/SpendingReport.swift` contains Foundation-only value models: `SpendingReport`, `SpendingCategoryRow`, `SpendingDayRow`, `ReportPercentage`, `HomeCurrencyEquivalent`, and `HomeEquivalentUnavailableReason`. `ReportPercentage` rounds once to two decimals from exact minor-unit ratios and stores a display-only fraction; percentages are `nil` when total spend is zero.
- `Domain/Reporting/SpendingReportCalculator.report(wallet:entries:calendar:)` is the only aggregator. It calls `LedgerCalculator.summary` with the wallet currency and nil budget/card-limit configuration, then uses `summary.totalTripSpend`/`cashExpenseTotal`/`cardSpend` as authoritative totals. Funding kinds are excluded from categories, days, payment methods and home coverage.
- Every accumulation uses checked `Money` addition. Category sum, daily sum plus undated total, and cash+card must each reconcile to the authoritative total or `.inconsistentTotals` is thrown. Foreign-currency entries are rejected through `LedgerCalculator`/explicit validation; `Double` is absent from the domain arithmetic.
- Category keys are exact stored strings (no normalization, case-folding or remapping); display fallback to “Uncategorized” occurs only in the view. Category order is amount descending then raw label ascending; daily rows use `calendar.startOfDay(for:)` and sort ascending. Input entry order does not affect output.
- Undated expenses remain in overall spend and `undatedExpenseTotal`/`undatedExpenseCount` but are excluded from `days` and the chart. `datedExpenseTotal` is derived in the domain for summaries.
- Home coverage is computed only from per-expense `ExchangeRateSnapshot`s: validate against the accounting currency, convert with `homeAmount(for:)`, and sum only when all converted expenses share one home currency. Funding snapshots are ignored; wallet `defaultRate`, Profile preferences and network rates are never consulted. A zero-coverage result is `.unavailable(.noStoredRates)`; incomplete coverage is `.partial`; all-expense coverage is `.complete`; mixed home currencies, invalid snapshots and conversion/subtotal overflow produce explicit unavailable reasons rather than a numeric subtotal.
- Report input is the complete wallet ledger provider, never `TransactionQuery` or filtered history. Reports are read-only and are not persisted or cached.

### 15.2 Insights presentation and synchronization

- `WalletDetailController` creates a `Wallet options` menu (keeping Edit and Archive/Restore). `Insights` builds an `InsightsViewModel` using `cdHelper.ledgerRepository` wallet/full-ledger providers and pushes an `InsightsHostingController` (`UIHostingController<InsightsView>`) onto the existing wallet navigation stack. No nested `NavigationStack`; the hosting controller temporarily enables `prefersLargeTitles` for the large-mode Insights title and restores the prior value when popped. No navigation-bar `toolbarBackground` is applied.
- `InsightsViewModel` is `@MainActor @Observable` with `.loading`, `.loaded(report, wallet)` and `.failed(message)` states. It refreshes synchronously from the repository on appear and when `scenePhase` becomes active; a new push creates a fresh model, so committed create/edit/delete changes appear on reopen. It maps wallet-not-found and repository/calculation failures to safe retryable copy and never retains stale loaded data after a failure.
- `InsightsView` composes brand cards using `AppColors`, `AppSpacing`, `AppRadius`, `AppTypography`, `MoneyLabel`, `CategoryIcon`, `EmptyStateView`, and `InlineErrorView`: overview; category rows/bars; native Swift Charts daily bars with explicit first/last date marks, localized date labels, `CODE`-prefixed currency axis values, text summary and per-bar accessibility values; undated disclosure; cash/card split; complete/partial/unavailable home coverage. Exact `Money` values are converted to `Double` only for chart geometry. No chart-only financial information exists.
- Archive state is shown with a read-only badge; all wallets (active and archived) can open Insights. The Analysis tab remains unchanged and no global mixed-currency report exists.

### 15.3 CSV export contract and security

- `Services/Export/WalletCSVExporter.swift` is a pure builder over `WalletSnapshot` + `[LedgerEntry]`. It writes UTF-8 without BOM, CRLF rows, a fixed 15-column header, and all transaction kinds for the selected wallet, including opening balance and top-ups. No search/filter query is accepted.
- Row order is deterministic: dated entries ascending date, undated last, then creation time and transaction UUID. Columns: Wallet ID, Wallet Name, Transaction ID, Transaction Date, Transaction Type (`openingBalance`/`topUp`/`cashExpense`/`cardExpense`), Category, Payment Method (`cash`/`card`, blank funding), Transaction Amount, Accounting Currency, Home Currency, Exchange Rate, Exchange Rate Source, Exchange Rate Timestamp, Home Currency Amount, Notes. Location names, coordinates, attachments, paths and other wallets are excluded; deprecated location data is never read into the CSV.
- Formatting is locale-independent and exact. Timestamps use UTC ISO 8601 with fractional seconds. Money is formatted from `Int64` minor units and the currency scale (zero/two/three-decimal support) with a dot separator and no grouping; rates use invariant non-scientific dot-decimal `Decimal` text. Missing date/notes/rate metadata yields blank cells. A stored snapshot that is invalid or overflows fails the export with a typed error instead of emitting a misleading home amount.
- CSV cells are typed as user text or invariant values. User text (wallet name, category, notes) is neutralized with a leading apostrophe when the first non-whitespace character is `=`, `+`, `-` or `@`, or when the leading prefix contains tab/CR/LF (including CRLF), then RFC-style quoted when it contains comma, quote, newline, tab or boundary whitespace; embedded quotes are doubled. Numeric amounts, rates, IDs, dates, enums and currency codes are never text-sanitized. Internal newlines/commas/Unicode are preserved and round-trip verified.

### 15.4 Export lifecycle, files and sharing

- `ExportFileStore` owns only `tmp/TralletExports`: it creates the directory with `completeUntilFirstUserAuthentication`, writes atomically, applies `completeUntilFirstUserAuthentication` and `0600` to each file, and builds sanitized unique filenames (`Trallet-<slug>-<timestamp>-<suffix>.csv`) so wallet names cannot escape the directory. Cleanup enumerates only this directory; `cleanupAll` runs at cold launch (after bootstrap) and as part of Reset All Data via `AppEnvironment`’s file-cleanup closure. Previously shared files outside the directory and unrelated temp files are untouched.
- `ExportService` is injected through `AppEnvironment` and forwarded through `TabContainerView` → `TripWallets` → `WalletDetailController`. It fetches immutable wallet/ledger snapshots on the main actor, then performs export encoding and file writing in a detached task. A single-flight guard (`activeExportID`) rejects overlapping `prepareExport` calls with `.alreadyInProgress`; `discard` removes only the staging file. Export errors are typed and no financial rows/notes are logged.
- `WalletDetailController` menu action presents a `UIAlertController` disclosure explaining the included wallet history and exclusions (receipts, locations, coordinates, other wallets). Confirmation shows `ExportProgressView` in a non-dismissable SwiftUI sheet hosted by `UIHostingController`; the coordinator prevents duplicate requests (menu disabling + guard + service single-flight), then dismisses progress and presents native `UIActivityViewController` with a configured iPad popover. Share completion/cancel calls `ExportService.discard`; failure after progress dismisses shows a recoverable alert. Archived wallets stay exportable. No network path exists.

### 15.5 Verification status (Phase 4)

See `Reports/PHASE4_REPORT.md` and TASKS.md T4.1–T4.3. Summary: 263 unit/integration + 38 UI tests pass at standard light (301 total, 0 failures), Debug and Release simulator builds succeed, Phase 4 journeys pass in dark appearance, and a focused AX XXXL Insights test passes; no Core Data model change. Typical UIKit-created expenses do not currently carry per-expense rate snapshots (only opening balances receive the wallet default snapshot), so home coverage and CSV rate/home columns are blank/unavailable unless snapshots exist; no rate-entry UI was added in Phase 4.


## 16. Phase 5 quality-hardening infrastructure (2026-12-17)

No Core Data model/version, bundle identifier, deployment target, signing or framework dependency changes were made.

### 16.1 CI and reproducible commands

- `.github/workflows/ci.yml` uses GitHub-hosted `macos-26`, pull-request triggers on `main`, read-only permissions, concurrency cancellation and a bounded timeout. It runs Debug build, unit/integration tests and a documented UI smoke subset via `Scripts/ci.sh`.
- `Scripts/ci.sh` deterministically selects the highest installed Xcode >= 18 (or `DEVELOPER_DIR`), records the Xcode version, discovers an available iPhone simulator with iOS 18+ through `xcrun simctl`, records device/UDID/runtime, and writes `.xcresult` bundles plus sanitized logs to `build/ci-results/` without signing credentials. Failures propagate as non-zero exits. Full UI regression is available locally as `Scripts/ci.sh ui-full`.

### 16.2 Performance harness

- `TralletTests/PerformanceTests.swift` builds isolated in-memory synthetic wallets with 0, 100 and 1,000 transactions (mixed cash/card kinds, realistic categories/notes/dates and synthetic receipt attachments every 25 rows) and measures save, filtered history, ledger/report aggregation and CSV export with XCTAssert clock/memory metrics. `TralletUITests/PerformanceUITests.swift` measures launch. Benchmarks use the same repository/calculator/exporter paths as production; no caching or asynchronous shortcuts were added because simulator measurements are well below PRD targets (~2 ms save, ~7 ms history/filter, ~4 ms report, ~12 ms CSV; launch metric ~0.9–1.0 s).

### 16.3 Privacy, localization and accessibility contracts

- `Trallet/Supporting Files/PrivacyInfo.xcprivacy` declares only actual required-reason APIs: `NSPrivacyAccessedAPICategoryUserDefaults` `CA92.1` (app-owned profile defaults via `SettingsService`) and `NSPrivacyAccessedAPICategoryFileTimestamp` `C617.1` (`ExportFileStore` reading export staging file modification dates for stale cleanup). Tracking/collected data remain empty; no ATS exceptions/network paths exist.
- `Localizable.xcstrings` is the English baseline String Catalog resource. SwiftUI feature strings resolve through it; key legacy UIKit alert strings are included as baseline entries. Persistent enum/Core Data/CSV identifiers and numeric formats remain unlocalized; UIKit/Storyboard/XIB `NSLocalizedString` extraction is a known Phase 5 remainder for Indonesian localization.
- Accessibility: the search-bar filter is a 44×44 pt custom hit target overlaid on the native bookmark icon, with the system control hidden from accessibility; `performAccessibilityAudit` (`.hitRegion`, `.sufficientElementDescription`) covers Profile and wallet detail. Footer contract: earlier transaction groups 18 pt, final visible group `FloatingAddButton.diameter` (56 pt), archived/empty results hide and collapse footers. Filter date-range Apply persists displayed default bounds when the pickers were untouched.
- `PrivacyAndOfflineTests` validates manifest declarations, permission strings, no ATS exceptions, local-only manual FX/entry/budget/report/CSV flow, and owned preference keys. `LocalizationTests` validates the bundled catalog and money/parse formatting for en_US, en_SG, id_ID, ja_JP and KWD.

### 16.4 Verification status (Phase 5)

See `Reports/PHASE5_REPORT.md`. Local Debug/Release simulator builds succeed; 279 unit/integration tests pass; full UI suite result is recorded in the report. Pending: remote CI trigger, physical-device PRD performance gate, manual device accessibility/offline checks, participant usability study and UIKit localization extraction.


## 17. Phase 5 completion-session updates (2026-12-17, S020)

- **CI:** workflow triggers on `push` to `main`, PRs to `main`, and dispatch; pins `XCODE_VERSION: "26.6"` on `macos-26`; `Scripts/ci.sh env` exports `DEVELOPER_DIR` via `$GITHUB_ENV` so every step uses the selected Xcode; step-level logs tee to `build/ci-results/step-*.log`; all artifacts upload on `always()`. Xcode version probing uses pure bash (no early-exit pipelines under `set -o pipefail`). Remote run `50062678738` on `7af0891` failed at setup before these fixes; a new commit must be pushed and run green to close T5.1.
- **Localization:** all UIKit/Foundation user-facing literals in `Controllers`, `DesignSystem`, `Services` and `Domain` use `NSLocalizedString` (persisted category names and payment-method raw values stay unchanged; display helpers localize known legacy values). SwiftUI `LocalizedStringKey` literals remain automatic. `InfoPlist.xcstrings` (camera/location) and `en.lproj/Main.strings` (from `ibtool`) are localized English resources; `Info.plist` no longer declares unused `NSPhotoLibraryUsageDescription` (PHPicker requires no photo-library authorization). `Localizable.xcstrings` is synced by Xcode builds (272 keys); 171 pre-existing `machine_translated` Indonesian entries need review before shipping Indonesian. `LocalizationTests` guards un-wrapped UIKit UI literals, source keys in catalog, compiled InfoPlist/Main strings, and locale formats (en_US/en_SG/id_ID/ja_JP, KWD/JPY).
- **Accessibility:** legacy storyboard/XIB fonts use `UICTFontTextStyle*` styles with `adjustsFontForContentSizeCategory`; decorative glyphs (wallet thumbnail, emoji picker) opt out; `UICTFontTextStyleTitle0` is the large-title IB style. Payment-method detail text uses `AppColors.primaryTextUIColor`, Reset All Data uses `AppColors.expenseText`, `PrimaryActionButtonStyle` supplies a high-contrast disabled state, and Form headers/footers use `FormSectionHeader`/`AppColors.secondaryText`. `AccessibilityAuditUITests` runs `.hitRegion`, `.sufficientElementDescription`, `.contrast` on wallet flow, forms, filter, export alert, Insights; Profile-tab screens scope contrast due to the iOS 26 floating glass tab bar overlaying auto-scrolled content (documented). Known open issue M5-7: `WalletStatusCell` summary labels truncate at AX XXXL. iPad collapses the search field into a Search button; filter remains reachable after opening Search; filter sheet dismisses from the presenting controller.
- **Privacy/offline:** `PrivacyAndOfflineTests` + `PrivacyOfflineUITests` cover manifest reasons, permission keys, no ATS exceptions, offline manual-FX/entry/budget/report/CSV, and denied-location manual place entry + save. Source has no `URLSession`/credential references. `armv7` capability and `DEVELOPMENT_TEAM` are unchanged pending maintainer decisions.
- **Performance harness:** DEBUG seed `-uitest-seed-perf-1000` creates an isolated 1,000-transaction wallet with synthetic notes/categories/attachments; `PerformanceUITests` covers cold launch metrics, 1,000-row swipe memory/clock, form+save flow timing, rapid double-save dedupe, and background/foreground/relaunch persistence. Physical-device procedure lives in `Reports/PHASE5_MANUAL_CHECKLIST.md`.

## 18. Foldable layout requirements (T5.6, proposed 2026-12-18)

- Let UIKit and SwiftUI use current container bounds, size classes, safe areas and layout margins. Recalculate custom hit frames and collection item sizes after usable bounds change. Avoid model names, fixed screen dimensions and orientation as layout switches.
- Prefer system handling of reserved regions. Guard newer APIs by availability and preserve iOS 18 behavior. Keep existing UIKit controllers and SwiftUI hosting boundaries.
- Keep the current navigation stack, selected wallet ID, transaction draft, query and store alive across a resize. Layout callbacks must never write to Core Data, reseed data, replace a controller to refresh totals or trigger a second presentation. Reuse the existing post-save refresh path.
- Verify T5.6 with isolated simulator stores. Discover the Duo destination explicitly. Keep the standard CI simulator job independent of Duo availability.
