# Trallet | Product Requirements Document

Status: proposed v1.0 scope, prepared 2026-12-06. Owner: repository maintainer. This document defines the release boundary. See PHASES and TASKS for execution; proposed features are not claims of existing functionality.

## 1. Product vision

Trallet helps travelers record spending quickly, understand their remaining travel money, and review trip costs without relying on an internet connection. A wallet is a trip-specific ledger, not a bank account, stored-value wallet or payment instrument.

Primary value proposition: know what you spent, what cash remains, and whether your trip is within budget.

## 2. Users and jobs to be done

| User | Problem | Job to be done |
|---|---|---|
| Solo leisure traveler (primary) | Loses track of cash and card purchases | Record a purchase immediately and see the remaining travel budget |
| International traveler (primary) | Thinks in home currency but spends in a different currency | Track spending in the trip currency and interpret the optional home-currency equivalent |
| Business traveler (secondary) | Needs a record for reimbursement | Keep receipts, notes and an exportable transaction history |

Assume one person owns the ledger on one device. No login is required. Domestic trips work without exchange rates. Travelers may have multiple trips, but each trip has one accounting currency and optional home currency.

## 3. Existing baseline

The main branch includes wallet list/create/detail, cash and credit-card tracking, transaction creation/detail/edit flows, categories (Food, Shopping, Transport, Others/custom, Top up), optional location and image attachments, a currency conversion form, and a SwiftUI tab container with placeholder Analysis and Profile tabs. Completeness and correctness of these flows require regression tests. Existing features are retained, not rewritten.

## 4. MVP user journeys

1. Launch into Wallets with no sign-in; create a trip wallet by entering its name, trip currency, starting cash, optional home currency/rate, and optional card settings.
2. Open a wallet and record an expense or cash top-up. The user selects a category, amount, payment method (expense only), and date; notes, receipt and location are optional.
3. View transactions by date, search/filter them, open details, edit or delete a transaction, and see immediately reconciled totals.
4. Set an optional trip budget; see spending, remaining budget and category breakdown. Archive the trip when finished and export a CSV report through the native share sheet.
5. Open Profile to manage local display name, home currency default, appearance preference (system/light/dark), privacy information, and app information. Reset data only through explicit confirmation.

## 5. Functional requirements and acceptance criteria

| ID | Priority | Requirement | Release acceptance |
|---|---|---|---|
| FR-01 | P0 | Wallet lifecycle | Create, list, view, edit metadata, archive/unarchive and delete wallets. Duplicate names remain isolated. Confirm destructive deletion and explain associated record removal. Archived wallets are read-only until restored. |
| FR-02 | P0 | Reliable ledger | Add/edit/delete expenses and top-ups. Prevent invalid inputs and duplicate saves. Recompute cash/card/expense totals correctly after every write and relaunch; no silent loss. Opening balance is a special protected funding entry; do not edit/delete it via normal transaction actions. |
| FR-03 | P0 | Currency | All recorded amounts use the wallet's accounting currency, displayed with ISO code when ambiguous. Manual positive FX rate and optional home-currency equivalent; same-currency rate is 1. Historical conversions use stored snapshots, not today's rate. Changing profile currency must not change existing wallets or history. |
| FR-04 | P0 | Transaction history | Show newest first, grouped by date, with a stable order; search category/notes and filter by type, category, method and date range. Empty results show a clear reset action. |
| FR-05 | P0 | Receipts and locations | Preserve existing attachment and location behavior. Attach local images, view/remove them and optionally tag a location or enter a place name manually. Denied permission and offline failure never block a purchase. |
| FR-06 | P0 | Budget | Optional single trip budget in accounting currency. Show spend and remaining budget, including card expenses. Show over-budget status with text, not color alone. No budget means no remaining-budget value. |
| FR-07 | P0 | Insights | Per-wallet category breakdown, total expenses, cash vs card split, and spend over time. Exclude funding. Zero expenses produce an empty state, not meaningless charts. All amounts reconcile to ledger totals. |
| FR-08 | P0 | Profile/settings | Local-only name (optional), home currency default, theme, About, privacy, and reset-all-data flow with explicit confirmation. Profile defaults affect new wallets only. |
| FR-09 | P0 | Export | Export one selected wallet's complete transaction history and currency/rate metadata as UTF-8 CSV via native share sheet. Preserve exact amounts and types. Exclude receipt binaries and exact coordinates. Escape CSV cells and neutralize spreadsheet formulas in user text. |
| FR-10 | P0 | Offline and errors | All core flows including manual FX, budget, insights and CSV work in airplane mode. Save failure keeps draft and offers retry, never reports false success. FX/location network failure has a manual fallback. |
| FR-11 | P1 | Optional live rate refresh | Only after provider terms, cost and credential safety are reviewed and approved. Show source, rate timestamp, and stale state. Never overwrite historical rates. If not approved, release with manual FX and remove/disable unsafe legacy network calls. |

P0 = release blocker. P1 = deferred unless the owner explicitly promotes the feature. Cash negative balances and card limit overruns warn but do not prevent recording an actual expense. A card limit is optional, informational, and not a credit check.

### Currency boundary

One wallet has one accounting currency. In v1, expenses and card spending are entered in this currency. If a card is billed in another currency, show the legacy limit as reference only unless an explicit comparable rate exists; do not compute cross-currency limit remaining. No per-transaction foreign tender or automatic conversion from a third currency. Lock wallet currency after the opening entry; create a new wallet for another accounting currency. Rates, home currency and existing legacy conversions have the rules in ARCHITECTURE.

### Suggested default categories

Food & drinks, Transport, Accommodation, Shopping, Activities, Other; funding category Top up. Keep legacy labels intact and map for reporting only after explicit, tested mapping. Support existing custom text categories. Opening Balance is reserved. No category management screen in v1.

## 6. UX and navigation

Keep three tabs: Wallets, Analysis and Profile. The Analysis tab is currently a placeholder; any future content is owner-defined, must be wallet-scoped (single accounting currency) and must reconcile with ledger totals. Within a wallet, place summary, transaction history, budget/insights entry and export action within its navigation flow. Keep add transaction prominent. Use new SwiftUI destinations within the existing UIKit wallet navigation stack. Do not add a global insights tab with mixed-currency totals.

## 7. Non-functional requirements

- Financial accuracy: all critical ledger tests pass, including edit/delete, duplicate names, zero/three-decimal currencies, rounding and migration.
- Offline: all P0 flows succeed without network and without photo/location permissions.
- Reliability: failed writes leave persisted data unchanged. Upgrade tests preserve wallets, transactions, receipts and custom categories. No critical or high severity unresolved bugs at release.
- Accessibility: VoiceOver labels and reading order, Dynamic Type including accessibility sizes, 44pt touch targets, contrast checks in light/dark, non-color status indicators.
- Performance targets (to verify on a physical baseline device): cold launch to usable wallet list within 2s; normal save interaction within 500ms excluding media/network; scroll/search responsive for 1,000 transactions. Document actual device, OS and measurements. Targets are not measured results.
- Privacy: local store only; no analytics collection by default, no required account, no external transmission of receipts or transaction data. Disclose OS-managed device backups and explicit exports. Verify permissions and App Store privacy disclosures against actual shipped behavior.
- Localize all new user-facing strings via String Catalog. Ship English first; ensure locale-aware numbers/dates and readiness for Indonesian localization.
- Adaptive layouts (P0, T5.6). Resizing, folding and rotating preserve the active wallet, visible transaction, unsaved inputs, receipts, selection and filters. Keep totals readable and actions reachable on both displays. A single save updates the existing entry once and refreshes affected totals immediately. Cancel leaves the ledger unchanged. Verify on iPhone Duo Simulator.

## 8. Success measures and release gate

For a portfolio usability test with at least five participants, target: >=90% unassisted success for create wallet/add expense/view remaining budget; median basic expense entry <=15 seconds after wallet selection; no data-loss or arithmetic errors. Small-sample results are formative, not population estimates. Measure manually with consent using synthetic trips, no production telemetry. Capture before/after screenshots and test evidence.

Release candidate requires all P0 acceptance criteria, phase 6 gates, physical-device smoke test, migration test, privacy review, signed archive validation and TestFlight feedback. App Store submission is a maintainer-controlled follow-up; never imply release approval before it happens.

## 9. Explicit non-goals for v1

No bank integration, payment processing, real-money wallet, financial advice, OCR receipt scanning, AI classification, shared/split expenses, user accounts, CloudKit sync, backend, subscriptions, ads, travel itinerary planning, bookings, live location tracking, investment features, widgets, Apple Watch app, full iPad-specific redesign, or full UIKit-to-SwiftUI rewrite. CSV is export only; no import/restore product promise. No mandatory FX network dependency. Additional features require an owner-approved PRD change and task/phase update.
