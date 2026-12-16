# Phase 0 Legacy Audit — T0.2, T0.3, T0.4 Evidence

Date: 2026-12-06. Environment: Xcode 27.2 (27B52), macOS 27.2.1, iOS Simulator SDK 27.2, scheme/target `Trallet`, iOS 18.0, Swift 5.0, bundle `com.nkwxn.Trallet`, destination iPhone 18 Pro (iOS 27.2, UDID `55B0ACB5-7790-4CEC-B155-FF19D15E4B09`). All runtime evidence ran against isolated stores created with launch arguments `-uitest-store-path` + `-uitest-seed-audit`; no production simulator or device data was read or modified.

Evidence tiers used in every row: **R** = runtime-confirmed by an executed automated test or simulator run; **S** = static source finding with file:line; **M** = manual verification steps provided (automation impractical or deliberately avoided). A row is never marked Pass without executed evidence.

## 1. Automated evidence summary

| Suite | Count | Result |
|---|---|---|
| `TralletTests` (unit + integration) | 29 | Pass |
| `TralletUITests` — transaction edit regression (T1.5b) | 3 | Pass |
| `TralletUITests` — legacy flow audit | 11 | Pass |
| Total | 43 | 0 failures |

Commands (repeatable):

```sh
xcodebuild -project Trallet.xcodeproj -scheme Trallet -destination 'platform=iOS Simulator,id=<UDID>' CODE_SIGNING_ALLOWED=NO test
```

## 2. Audit matrix

### 2.1 Wallet management

| ID | Feature | Preconditions | Steps | Expected | Actual | Status | Severity | Root cause | Related task |
|---|---|---|---|---|---|---|---|---|---|
| W-01 | Domestic wallet creation | Seeded store | + → name/amount/currency → Done (R: `testDomesticWalletCreationAppearsInList`) | Wallet listed with opening balance | Wallet "Audit Wallet", "USD 300.00" listed | Pass | — | — | — |
| W-02 | Credit-card wallet config | Seeded store | + → enable CC switch → limit/currency → Done → open wallet (R: `testCreditCardWalletCreationShowsCardRow`) | Status card shows CC row and limit | "Total Expense" row and "1,000.00" limit shown | Pass | — | — | — |
| W-03 | International wallet / FX conversion | Simulator network | Add → enable overseas switch → pick origin+target currencies → observe rate (M) | Live pair rate filled; amounts computed; manual entry possible offline | Static: live `pair` request `MoneyConversionCell.swift:112-145`; rate normalized so one side = 1; errors only printed `:130,:136,:171`; rate fields editable as fallback | Blocked | Low | Live API call avoided in automation (credential use, offline variance) | T1.8 |
| W-04 | Wallet editing (pencil) | Seeded store | Open wallet → pencil → fill name/amount/currency → Done (S; M to reproduce crash) | Wallet metadata updated in place | `WalletDetailController.swift:186-193` presents create-only `NewWalletController` with `walletCollections = nil`; Done runs `createNewWallet` (duplicate) then `walletCollections.tableView.reloadData()` force-unwrap → crash after persisting duplicate | Fail | High | Wallet-edit entry point reuses creation flow with no edit mode | T2.5, T1.5 |
| W-05 | Wallet deletion | Seeded store | Swipe wallet row → Delete (R: `testWalletDeletionRemovesWalletFromList`) | Wallet removed; empty state returns | Wallet removed; empty state shown | Pass | — | — | T1.5 (cleanup defect D-03) |
| W-06 | Identically named wallets | Two "Twin Trip" wallets | Create both; read/delete (R unit: `testIdenticallyNamedWalletsRemainSeparateRecords`; S delete path) | Records independent | Reads isolated (R). Delete lookup predicate `parentWallet.walletName MATCHES` matches both wallets' transactions (R unit: `testDeleteLookupPredicateMatchesBothIdenticallyNamedWallets`); delete then removes by array position, not identity (`CoreDataHelper.swift:283-311`) | Fail | High | Name-based delete lookup + positional deletion | T1.4, T1.5 |
| W-07 | Thumbnail / color selection | New wallet flow | Open thumbnail picker → choose background/segment (M) | Selection applied to created wallet | `WalletThumbnailController` exists; segments/colors wired; default thumb set in `NewWalletController.swift:44` | Blocked | Low | Palette grid not automated | T2.1 |
| W-08 | Empty wallet state | Fresh store | Launch (R: `testEmptyStateAndTabNavigation`) | Empty message + add affordance | "Traveling really soon?" + add button | Pass | — | — | — |
| W-09 | Wallet persistence after restart | Created wallet | Terminate/relaunch (R: `testCreatedWalletSurvivesRelaunch`) | Wallet and balance survive | Wallet "Relaunch Wallet" `USD 150.00` persists | Pass | — | — | — |
| W-10 | Opening balance protection | Seeded wallet | Edit opening entry (R unit: `testOpeningBalanceCannotBeEdited`) | Rejected with message | `updateTransaction` and controller reject "Opening Balance" | Pass | — | — | — |
| W-11 | Currency selection / home currency | New wallet flow | Pick currency (R via create test); inspect defaults (S) | Selected currency stored in base currency | Picker works; `homeCurrency` persisted in `UserDefaults` from FX cell | Pass | — | Global home-currency setting is implicit | T1.8, T3.1 |

### 2.2 Transaction management

| ID | Feature | Preconditions | Steps | Expected | Actual | Status | Severity | Root cause | Related task |
|---|---|---|---|---|---|---|---|---|---|
| T-01 | Cash expense creation | Audit seed | + → Food → 40 → Cash → Done (R: `testCashExpenseCreationUpdatesHistoryAndBalance`) | Row appears; balance/expense update immediately | "USD 40.00" row; balance 525.00; expense `USD 75.00` | Pass | — | — | — |
| T-02 | Credit-card expense creation | Audit seed | + → Transport → 20 → Credit Card → Done (R: `testCreditCardExpenseCreationAccumulatesCardExpense`) | Cash balance unchanged; CC expense accumulates | Balance 565.00; CC row appears with 20.00 | Pass | — | — | — |
| T-03 | Income / top-up creation | Audit seed | + → Top up → 100 → Done (R: `testIncomeCreationUpdatesBalanceAndIncomeTotal`) | Balance and income total update | Balance 665.00; income `USD 200.00` | Pass | — | — | — |
| T-04 | Transaction detail | Created transaction | Open row (R: `testNotesPersistAndAppearInDetail`) | Detail shows committed values | Detail shows amount/category/notes | Pass | — | — | — |
| T-05 | Edit → immediate refresh | Seeded store | Edit amount → Done (R: 3 T1.5b UI tests) | Detail, history, balance, wallet list update without relaunch | All update immediately; relaunch persists | Pass | — | Fixed in T1.5b (delegate/closure chain + ledger recompute) | — |
| T-06 | Transaction deletion | Any wallet | Attempt delete via UI (S) | Confirmation + reconciled totals | No UI path exists; only wallet-scoped internal delete | Not Implemented | Medium | Feature absent | T1.5 |
| T-07 | Category selection | Audit seed | + → Categories → Food (R) | Applied | Applied and displayed | Pass | — | — | — |
| T-08 | Custom category | Audit seed | + → Others → free text (R alert presentation/cancel via `testCustomCategoryAlertPresentsAndCancels`; M commit) | Custom text used for the entry after Done | Alert presents, accepts text and cancels (R); committing via Done is not automated: XCUITest button taps on the alert are swallowed while the software keyboard dismisses, so the Done/pop interaction cannot be asserted reliably; manual steps in §9 | Blocked | Low | Automation limitation; free text is unmanaged with no persisted category list | T2.x |
| T-09 | Date grouping | Audit seed (two dates) | Open history (R: `testHistoryGroupsTransactionsByDate`) | Entries grouped by day, ascending | "Wednesday, November 15, 2023" and "Thursday, November 16, 2023" sections | Pass | — | — | T2.4 (ordering direction) |
| T-10 | Date/time picker UI | New transaction | Tap date row → change (M) | Selected date used | Static: `DateTimePickerCell` with `UIDatePicker` inputView; default `Date()` | Blocked | Low | Picker automation not attempted | T2.4 |
| T-11 | Receipt attachments | Camera/photos | Add image from library/camera (M) | Image attached, persisted, displayed | Static: `UIImagePickerController` `.savedPhotosAlbum`/`.camera` (`AttachmentCell.swift:47,52`); permission requested at button tap; legacy undecodable payload preserved on edit (R unit: `testMalformedAttachmentIsPreservedOnEdit`) | Blocked | Low | Camera/picker automation avoided | T1.7 |
| T-12 | Location selection | Location permission | Tap location row → search/select (M) | Location stored with keyword + map pin | Static: `requestWhenInUseAuthorization()` when the location screen opens (`SelectLocationViewController.swift:48`); keyword + item stored on create; map pin dedup on refresh (T1.5b) | Blocked | Low | Map search automation avoided | T1.8, T2.2 |
| T-13 | History ordering/grouping with missing dates | Legacy row with nil date | Load history (R: observed crash) | Undated entries handled safely | `readAllTransactions`/`getTransactionsHeader` raise index-out-of-range when a nil-date row is present (reproduced in `TralletTests` during fixture work; test removed because it crashes the runner) | Fail | High | Grouping indexes headers by date without guarding nil dates | T1.3, T1.5 |
| T-14 | Balance reconciliation on edit | Seeded store | Change amount/type/method (R: unit + UI suites) | Totals recomputed from ledger | Recompute verified for 17 scenarios; rollback on failure | Pass | — | — | — |
| T-15 | Income/expense summaries | Audit seed | Observe status card (R) | Totals match entries | `USD 200.00` income / `USD 75.00` expense in respective flows | Pass | — | — | — |
| T-16 | CC expenditure tracking | Audit seed | Add CC expense (R) | CC expense accumulates in base currency | Verified | Pass | — | — | — |
| T-17 | Transaction persistence after restart | Edited transaction | Relaunch (R: `testEditedAmountPersistsAfterRelaunch`) | Values persist | Verified | Pass | — | — | — |
| T-18 | Malformed legacy rows | nil payment method; CC income; non-image attachment | Reconcile/edit (R unit) | No crash; documented classification | nil-method expense classified as cash (`testMalformedRowsReconcileAsCashExpenses`); non-image attachment preserved; CC-income divergence documented as semantics | Pass | — | — | T1.4 |

### 2.3 Known transaction-update bug

Resolved in T1.5b. Root causes were: disconnected delegate chain (`TransactionDetailController.swift:131` previously commented), unreconciled cached totals, dropped notes/attachments/location keyword, income edits dead-ending on `Optional.none`, and silent save failures. Regression coverage: `CoreDataHelperTransactionUpdateTests` (18), `PersistenceIntegrationTests` (1), `TransactionEditUITests` (3). Rows T-05/T-14/T-15/T-17 above re-confirm at runtime.

## 3. Verified financial semantics (2026-12-06)

1. **Base currency** (`walletBaseCurrency`) is the accounting currency of a wallet. All `transAmount` values, cached totals, credit-card limit and credit-card expense are denominated in it.
2. **Origin currency** (`walletOriginCurrency`) and **converted cash** (`walletOriginConvertionCash`) exist only for international creation: they record the home-currency amount converted into the base-currency opening balance. The exchange rate itself is not persisted (no snapshot) — a target-vs-current gap for T1.2.
3. **Home currency** is a global `UserDefaults` value written by the wallet-creation FX cell; it labels conversion results. PRD plans it as a Profile setting (T3.1).
4. **Opening balance** is a protected income entry in `Opening Balance`; it is included in cash balance but excluded from the income total (T1.5b semantics).
5. **Income/top-up** adds to cash balance and income total. **Cash expense** subtracts from balance and adds to cash expense. **Credit-card expense** accumulates only to `walletCreditCardExpense` (usage toward the limit) and does not reduce cash balance.
6. **Updates** recompute all cached totals from the wallet's transactions in one save with rollback (T1.5b). **Deletion** (wallet-scoped only) does not reconcile per-transaction totals and uses name matching + positional deletion (D-03).
7. **Relationships**: one `Wallet` to many `Transaction` via `parentWallet` (Nullify, no inverse). Legacy transformable attachments/location use the insecure keyed-archive transformer (T0.1 warnings); large/attachment fields live in the store.

## 4. Defect register (consolidated)

| ID | Defect | Evidence | Severity | Related task |
|---|---|---|---|---|
| D-01 | Nil `transDateTime` crashes grouped history reads | R (runner crash) + S (`readAllTransactions`) | High | T1.3, T1.5 |
| D-02 | Wallet "edit" creates a duplicate wallet and crashes | S `WalletDetailController.swift:186-193`, `NewWalletController.swift:72-74` | High | T2.5, T1.5 |
| D-03 | Wallet delete matches transactions by wallet name and deletes by array position; identity-safe lookup proven cross-wallet | R unit + S `CoreDataHelper.swift:283-311` | High | T1.4, T1.5 |
| D-04 | Individual transaction deletion missing | S | Medium | T1.5 |
| D-05 | FX API credential embedded in source | S `MoneyConversionCell.swift:123` (value not recorded); present in history `63b444d`,`2007375`,`de04f6b` | Critical | T1.8 + owner rotation |
| D-06 | No exchange-rate snapshot persisted | S `NewWalletController` stores only origin cash/currency | Medium | T1.2 |
| D-07 | Permission string typo "transaceion" | S `Info.plist` camera description | Low | T2.2 |
| D-08 | `UIRequiredDeviceCapabilities` lists legacy `armv7` | S `Info.plist` | Low | T2.2 |
| D-09 | Debug prints include wallet/transaction/notes/amount data (41 sites) | S list in §7 | Medium | T1.6 |
| D-10 | Malformed asset name `CardBackground<U+0010>Color` referenced by storyboard via base64 name | S asset + `Main.storyboard:1792-1797` | Low | T2.1 |
| D-11 | Hardcoded gray `#colorLiteral` default thumbnail + inline storyboard palette literals | S `NewWalletController.swift:44`, storyboard color blocks | Low | T2.1 |
| D-12 | No explicit file-protection class or backup exclusion for the store | S (no matches for protection/backup APIs) | Medium | T1.6 |
| D-13 | Privacy manifest missing | Resolved in Phase 0: `PrivacyInfo.xcprivacy` added (UserDefaults CA92.1) and verified in the built bundle | Resolved | T5.4 follow-up |
| D-14 | User-specific `xcschememanagement.plist` tracked | Resolved (staged): `git rm --cached` | Resolved | — |
| D-15 | Shared scheme untracked due to `*.xcscheme` ignore | Resolved (staged): `.gitignore` exception + tracked `Trallet.xcscheme` | Resolved | T5.1 |
| D-16 | Local `main` and `origin/main` diverged with rebased duplicates | `git log` (local `9234f84`,`872e4ef`; remote `b0d56b3`,`74548e4`) | Medium | Maintainer action |
| D-17 | Create path accepts non-positive amounts (edit path rejects) | S create-side validation gap | Medium | T1.4 |

## 5. Asset catalog audit

- `AccentColor`: light #D6724C, dark #DD8B60, display-p3 — matches DESIGN.md.
- `BackgroundColor`: light #ECEBDB, dark #1E2521, sRGB — matches DESIGN.md.
- `CardBackground<U+0010>Color`: light #FFFFFF @ 50%, dark #5D5D5D @ 25%, sRGB — matches DESIGN.md values. The name contains U+0010; no Swift reference exists; `Main.storyboard:1792-1797` references it via a base64-encoded name containing U+0010 and embeds only the light fallback color. Rename in T2.1 must update both the asset and the storyboard resource; dark rendering must be re-verified then.
- `AppIcon.appiconset`: complete legacy set present (iPhone/iPad/watch/marketing, 25 PNG files). No single-size 1024-only asset set; T2.1 may modernize.
- `SplashScreenIcon.imageset`: light+dark @1x/2x/3x present; used by `Launch Screen.storyboard` (via `UILaunchStoryboardName = Launch Screen`).
- Named colors used app-wide: `BackgroundColor`, `AccentColor` (Swift + storyboard). System colors for labels/green/red. Inline literal palette for thumbnails in the storyboard.
- No missing asset references found in code: the only `UIColor(named:)` lookups are the two above.

## 6. Privacy and permission audit

- **Camera** (`NSCameraUsageDescription`): requested by `UIImagePickerController(.camera)` on attachment action; typo "transaceion". Timing acceptable; description should be corrected (T2.2).
- **Photo library** (`NSPhotoLibraryUsageDescription`): `.savedPhotosAlbum` picker requires it; description accurate but broad; T1.7 should move to `PHPickerViewController` (no permission) per PRD.
- **Location When In Use** (`NSLocationWhenInUseUsageDescription`): requested when the location selection screen opens (`SelectLocationViewController.swift:48`); description mentions search improvement — acceptable, improve copy in T2.2.
- **Denied permissions**: manual entry, receipts-free transactions and transaction save all continue without camera/photo/location permission (static review: those features are optional).
- **Storage**: Core Data SQLite store in the app container; no explicit data-protection class or backup exclusion (platform defaults apply). Backups will include transactions unless excluded — T1.6.
- **Logs**: 41 `print` statements; data-bearing ones logged at `TripWallets.swift:83`, `NewTransactionController.swift:46`, `AmountMoneyCell.swift:75`, `NewWalletHeaderCell.swift:44`, `MoneyConversionCell.swift:84,89,105,110,144`, `TransactionNotesCell.swift:27`, `TransactionHistoryCell.swift:173`. T1.6 must replace with sanitized `os.Logger`.
- **Privacy manifest**: added this phase (`PrivacyInfo.xcprivacy`, declared `CA92.1` UserDefaults, tracking disabled, no collected data types) and verified present in the built app bundle.

## 7. Exchange-rate API and security audit

- **Exposed credential confirmed**: a live API key is embedded in `Trallet/Controllers/Custom View/TableView/New Wallet View/MoneyConversionCell.swift:123`. The value is intentionally not recorded anywhere. The file is in published history since the original project commits (`63b444d`, `2007375`, `de04f6b`).
- **Remediation**: (1) owner rotates/revokes the key in the exchangerate-api dashboard — owner action, not performed here; (2) T1.8 removes the in-cell network call and adopts the architecture's rate-provider + snapshot design; (3) Git history rewrite is explicitly not performed without separate authorization; rotation makes the historical value inert.
- **Endpoint/transport**: v6 API over HTTPS (`MoneyConversionCell.swift:113-123`); no ATS exceptions in Info.plist (default ATS enforced). No other network code exists in the app.
- **Failure handling/offline**: errors are printed only (`:130,:136,:171`); manual rate entry keeps wallet creation possible offline; no user-visible error state (T1.8/T1.6).

## 8. Repository hygiene findings

- Resolved (staged, uncommitted): shared scheme now trackable and staged (`Trallet.xcodeproj/xcshareddata/xcschemes/Trallet.xcscheme` with `.gitignore` exception); `xcuserdata/.../xcschememanagement.plist` untracked via `git rm --cached`.
- `.gitignore` covers `.DS_Store`, user `xcuserdata/`, DerivedData/build products, `.kilo/`; no `.DS_Store`/DerivedData tracked (verified via `git ls-files`).
- Local vs published `main` divergence (D-16) remains a maintainer git action; no remote operations were performed.
- No credential files, environment files or machine-specific paths are tracked outside the known source credential (D-05).

## 9. Limitations and manual verification steps

1. **International/FX creation (W-03)**: perform on a simulator/device with network. Expected: picking origin+base currencies fills rates and both amounts; disabling network and typing rates manually still allows creation. Confirm no credential value appears in logs after T1.6.
2. **Receipts (T-11)**: with camera/photo permission granted, attach a photo and reopen the transaction; with permission denied, verify the picker reports gracefully and the transaction still saves without receipts.
3. **Location (T-12)**: open the location screen; accept/deny permission; search a place; confirm pin and keyword in detail; deny → search should surface an error and manual entry remain possible.
4. **Custom category commit (T-08)**: create an expense → Others → enter text → Done. Confirm the history row shows the custom text and the transaction persists after relaunch. Automated coverage stops at presentation/cancel because alert button taps are swallowed while the XCUITest keyboard dismisses.
4. **Wallet edit crash (W-04)**: open a seeded wallet → pencil → fill name/amount/currency → Done. Expected (current defect): a duplicate wallet appears and the app crashes. Treat as known defect D-02; do not fix during Phase 0.
5. **Date picker UI (T-10)**: change the date in the form and confirm regrouping after save.
6. **Thumbnail palette (W-07)**: cycle segments/colors and confirm the created wallet retains them.

Manual results are not recorded as Pass; they remain Blocked pending the maintainer's interactive verification or later automated coverage.

## Phase 1 resolution index (2026-12-12)

Historical findings above are unchanged. This index maps them to the Phase 1 implementation (commits `de35155`, `0c6ffa8`, `af40209`, `35857dd`, `b46a07c`, `679a2ea`). Details and tests: TASKS.md T1.1–T1.8, ARCHITECTURE §12, PHASE1_REPORT.md.

| Finding | Status | Resolution |
|---|---|---|
| D-01 nil `transDateTime` crashed grouped history | Resolved | `TransactionGrouper` domain + adapter grouping with a trailing Unknown-date section; header/cell handle nil; `TransactionGrouperTests` |
| D-02 wallet-edit pencil populated duplicate record | Resolved (T2.3a, prior) | Edit mode seeds once and updates in place; regression UI tests |
| D-03 name-matching/positional wallet + transaction deletion | Resolved | Repository resolves by UUID; name-based `deleteTransaction(for:)` removed; identical-name isolation tests |
| D-04 no individual transaction deletion | Resolved | Detail toolbar Delete + history swipe, both confirmed; repository `deleteTransaction(id:)`; UI + repository tests |
| D-05 embedded FX credential / presentation networking | Code resolved; owner action open | URL/credential/`URLSession` and dead `JSONModel.swift` removed (`de35155`); no history rewrite; key rotation remains a maintainer-owned external action and security remediation is not claimed closed until verified |
| D-06 no persisted exchange-rate snapshot | Resolved for new data | `ExchangeRateSnapshot` + wallet default manual rate; opening entry snapshotted; edits reuse stored snapshot; legacy rows get none (no fabrication) |
| D-09 data-bearing console logging | Resolved | 24 prints replaced/removed; `AppLog` (os.Logger) logs counts/types only |
| D-12 no store file protection / backup policy | Resolved | `NSFileProtectionType.completeUntilFirstUserAuthentication` on store and backup; OS backup inclusion documented (maintainer confirmation listed) |
| D-16 local/remote divergence | Resolved by maintainer before Phase 1 | Local `main` clean and in sync through `b37b0d6` |
| D-17 create path accepted invalid amounts | Resolved | Repository validation (`nonPositiveAmount`, currency match, rate checks) plus UI guard before submit |
| Insecure transformables (build warnings) | Partially mitigated, documented | Custom secure transformer names are ignored by the iOS 27 SDK (verified experimentally; writes fail), so legacy columns stay read-only compatibility fields and warnings remain; receipts/locations now use the `Attachment` entity and primitive coordinates, and no new authoritative data is written to transformables |
| Two independent financial implementations | Resolved | `LedgerCalculator` is the only summary implementation; `ManagedMapper` is the only legacy-cache reconciliation; `CoreDataHelper` is a facade |
| `fatalError` / silent save failures | Resolved | Typed `StorageState` + recovery UI; rollback on save failure; no store deletion/recreation |
