# Graph Report - Trallet  (2026-12-12)

## Corpus Check
- Corpus is ~48,342 words - fits in a single context window. You may not need a graph.

## Summary
- 1095 nodes · 2154 edges · 47 communities (32 shown, 15 thin omitted)
- Extraction: 91% EXTRACTED · 9% INFERRED · 0% AMBIGUOUS · INFERRED: 187 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- Wallet Status & Core Data Types
- Store Migration & Legacy Backup
- Circle Thumbnail & Wallet Header
- Data Integrity & Migration Plan
- App Icon Generator Script
- Currency Picker & Money Cells
- Persistent Store Bootstrap
- Date/Time Picker & Notes Cells
- Agent Rules & Architecture Docs
- Core Data & MapKit Controllers
- Location Manager & Map Selection
- SwiftUI Hosting & Recovery UI
- Circular Button & Wallet Icon Input
- Picker Delegates & Emoji Validation
- Ledger Calculator
- Legacy Flow UI Tests
- Transaction Detail Layout
- Money Formatter & Parsing
- Store Backfiller & Migration Report
- New Transaction Controller
- Transaction Grouper
- Exchange Rate Snapshot
- Wallet Detail & Reuse IDs
- Attachment Cell
- Money Value Type
- Currency Metadata Catalog
- Table Empty-State & Segues
- Transaction History Cell Corners
- Money Arithmetic Errors
- Transaction Categories Controller
- Transaction Kind
- Collection View Empty State
- History Cell Outlets
- App Icon & Splash Design Docs
- Image Cell
- AppIcon Light Variant
- AppIcon Dark Variant
- AppIcon Tinted Variant
- Splash Logo Light
- Splash Logo Dark
- Accessibility & NFR Docs
- Platform Rules
- Proposed Folder Structure

## God Nodes (most connected - your core abstractions)
1. `Money` - 41 edges
2. `NewTransactionController` - 40 edges
3. `NewWalletController` - 31 edges
4. `CoreDataHelper` - 31 edges
5. `CurrencyMetadata` - 29 edges
6. `LegacyFlowUITests` - 28 edges
7. `TransactionDetailController` - 27 edges
8. `CoreDataHelperTransactionUpdateTests` - 26 edges
9. `SelectLocationViewController` - 24 edges
10. `UITableView` - 22 edges

## Surprising Connections (you probably didn't know these)
- `MigrationTests` --references--> `PersistentStoreController`  [EXTRACTED]
  TralletTests/MigrationTests.swift → Trallet/Data/Persistence/PersistentStoreController.swift
- `.locationKeyword` --references--> `UITableView`  [INFERRED]
  Trallet/Controllers/NewTransactionController.swift → Trallet/Controllers/Custom View/TableCollectionViewExtension.swift
- `.body` --calls--> `TripWalletsSwiftUIWrapper`  [INFERRED]
  Trallet/Features/Tab Container/TabContainerView.swift → Trallet/Controllers/TripWallets.swift
- `TripWallets` --calls--> `CoreDataHelper`  [INFERRED]
  Trallet/Controllers/TripWallets.swift → Trallet/Models/CoreDataHelper.swift
- `CoreDataHelperTransactionUpdateTests` --references--> `CoreDataHelper`  [EXTRACTED]
  TralletTests/CoreDataHelperTransactionUpdateTests.swift → Trallet/Models/CoreDataHelper.swift

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Project governance document set** — agents_trallet_agent_instructions, claude_claude_code_instructions, prd_product_requirements, architecture_system_architecture, design_ui_ux_design_system, phases_execution_roadmap, tasks_implementation_tasks, memory_session_continuity [EXTRACTED 1.00]
- **Phase 0 baseline tasks and audit evidence** — tasks_t0_1_baseline_build, tasks_t0_2_legacy_flow_audit, tasks_t0_3_test_infrastructure, tasks_t0_4_asset_and_privacy_audit, phase0_audit_legacy_audit [EXTRACTED 1.00]
- **Legacy defects mapped to Phase 1 correctness tasks** — phase0_audit_d01_nil_date_crash, phase0_audit_d02_wallet_edit_duplicate_crash, phase0_audit_d03_name_based_delete, phase0_audit_fx_credential_exposure, tasks_t1_5_route_uikit_through_repository, tasks_t1_8_fx_decoupling [INFERRED 0.85]

## Communities (47 total, 15 thin omitted)

### Community 0 - "Wallet Status & Core Data Types"
Cohesion: 0.05
Nodes (11): WalletStatusType, cash, cc, TransactionType, expense, income, CoreDataHelper, CoreDataHelperTransactionUpdateTests (+3 more)

### Community 1 - "Store Migration & Legacy Backup"
Cohesion: 0.06
Nodes (12): StoreMigrator, Compatibility, current, fresh, legacy, unreadable, MigrationTests, .latestContainer (+4 more)

### Community 2 - "Circle Thumbnail & Wallet Header"
Cohesion: 0.05
Nodes (9): CircleThumbnailView, NewWalletHeaderCell, NewWalletHeaderDelegate, SwitchCell, .switchEnum, SwitchOption, goingOverseas, planUseCC (+1 more)

### Community 3 - "Data Integrity & Migration Plan"
Cohesion: 0.05
Nodes (52): Build and test commands (xcodebuild), Data integrity and privacy rules (mandatory), CoreDataHelper transitional adapter, Existing architecture (verified), Verified legacy financial semantics, Legacy Core Data schema v1 (Wallet, Transaction), Migration and recovery plan, Money, ledger and conversion rules (+44 more)

### Community 4 - "App Icon Generator Script"
Cohesion: 0.08
Nodes (31): _apply_tint(), blit_rgba(), build_sheet_with_original(), _chunk(), clean_legacy(), _coverage(), crop_rgba(), decode_png() (+23 more)

### Community 5 - "Currency Picker & Money Cells"
Cohesion: 0.06
Nodes (12): CurrencyPicker, .currencyDelegate, CurrencyPickerDelegate, OrangeBorderTextField, TransactionAmountDelegate, TransactionAmountSpentCell, .cdWallet, AmountMoneyCell (+4 more)

### Community 6 - "Persistent Store Bootstrap"
Cohesion: 0.06
Nodes (21): os, PersistentStoreController, StorageIssue, backfillFailed, backfillValidationFailed, deviceLocked, migrationFailed, storageFull (+13 more)

### Community 7 - "Date/Time Picker & Notes Cells"
Cohesion: 0.05
Nodes (14): DateTimeCategory, dateExchanged, dateTimeTransaction, DateTimeCategoryDelegate, DateTimePickerCell, .category, TransactionNotesCell, TransactionNotesDelegate (+6 more)

### Community 8 - "Agent Rules & Architecture Docs"
Cohesion: 0.05
Nodes (46): Git rules and definition of done, Document authority order, Hybrid UIKit and SwiftUI policy, Session workflow, Trallet Agent Instructions (AGENTS.md), ProfileSettings (UserDefaults value type), Trallet System Architecture (ARCHITECTURE.md), Target architecture and stack (+38 more)

### Community 9 - "Core Data & MapKit Controllers"
Cohesion: 0.08
Nodes (8): CoreData, MapKit, Trallet, LegacyFixturePersistenceTests, PersistenceIntegrationTests, TransactionEditUITests, UIKit, XCTest

### Community 10 - "Location Manager & Map Selection"
Cohesion: 0.06
Nodes (6): CoreLocation, SelectLocationDelegate, SelectLocationViewController, Location, LocationAnnotation, LocationManager

### Community 11 - "SwiftUI Hosting & Recovery UI"
Cohesion: 0.07
Nodes (8): SwiftUI, TripWalletsSwiftUIWrapper, StorageRecoveryView, .body, TabContainerView, .body, SceneDelegate, SplashViewController

### Community 12 - "Circular Button & Wallet Icon Input"
Cohesion: 0.07
Nodes (8): CircularButton, Character, .isCombinedIntoEmoji, .isEmoji, .isSimpleEmoji, WalletIconInput, WalletThumbnailController, WalletIconInputTests

### Community 13 - "Picker Delegates & Emoji Validation"
Cohesion: 0.13
Nodes (22): String, .containsEmoji, .containsOnlyEmoji, .emojis, .emojiScalars, .emojiString, .isSingleEmoji, TransactionDaySection (+14 more)

### Community 14 - "Ledger Calculator"
Cohesion: 0.15
Nodes (10): LedgerCalculator, WalletConfiguration, LedgerError, archivedWalletReadOnly, currencyMismatch, invalidBudgetCurrency, invalidCardLimitCurrency, invalidRate (+2 more)

### Community 16 - "Transaction Detail Layout"
Cohesion: 0.12
Nodes (5): PreviousPageDelegate, TransactionDetailController, .cdTransaction, .cdWallet, TransactionUpdateDelegate

### Community 18 - "Store Backfiller & Migration Report"
Cohesion: 0.15
Nodes (5): BackfillError, validationFailed, MigrationReport, StoreBackfiller, Classification

### Community 19 - "New Transaction Controller"
Cohesion: 0.14
Nodes (4): NewTransactionController, .cdWallet, .locationItem, .transTBU

### Community 21 - "Exchange Rate Snapshot"
Cohesion: 0.16
Nodes (5): Foundation, ExchangeRateSnapshot, RateSource, manual, ExchangeRateSnapshotTests

### Community 23 - "Attachment Cell"
Cohesion: 0.15
Nodes (3): AttachmentCell, .relatedView, AttachmentCellDelegate

### Community 24 - "Money Value Type"
Cohesion: 0.21
Nodes (4): Money, .isNegative, .isZero, .majorUnits

### Community 25 - "Currency Metadata Catalog"
Cohesion: 0.20
Nodes (5): CurrencyCatalog, .supportedCodes, CurrencyMetadata, .displayName, CurrencyMetadataTests

### Community 26 - "Table Empty-State & Segues"
Cohesion: 0.15
Nodes (3): UITableView, .locationKeyword, TripWallets

### Community 27 - "Transaction History Cell Corners"
Cohesion: 0.22
Nodes (5): MaskedCorner, Reusable, TransactionHistoryFooter, TransactionHistoryHeader, .transactionDate

### Community 28 - "Money Arithmetic Errors"
Cohesion: 0.17
Nodes (8): MoneyError, currencyMismatch, fractionalDigitsExceeded, invalidInput, invalidRate, negativeAmountNotAllowed, overflow, unsupportedCurrency

### Community 30 - "Transaction Kind"
Cohesion: 0.20
Nodes (7): TransactionKind, cardExpense, cashExpense, .isExpense, .isFunding, openingBalance, topUp

### Community 35 - "App Icon & Splash Design Docs"
Cohesion: 0.60
Nodes (5): generate_app_icon.py master generator, Launch screen and in-app splash, Pinpoint Wallet app icon, S008 app icon redesign and brand splash session, T2.6 App icon redesign and iOS 18 appearances

### Community 39 - "AppIcon Light Variant"
Cohesion: 0.67
Nodes (4): Trallet AppIcon (Light appearance), Warm cream light-mode background, White map location pin motif, Terracotta two-tone wallet/card shape

### Community 40 - "AppIcon Dark Variant"
Cohesion: 1.00
Nodes (3): Trallet App Icon (Dark Appearance), Dark near-black map location pin motif, Rounded wallet/card shape in two-tone terracotta and orange

### Community 41 - "AppIcon Tinted Variant"
Cohesion: 1.00
Nodes (3): Trallet AppIcon Tinted Variant, Grayscale two-tone design for iOS tinted appearance, Map pin on wallet/card motif (travel + money)

### Community 42 - "Splash Logo Light"
Cohesion: 1.00
Nodes (3): Trallet Splash Logo (light), White map-pin / location marker motif, Two-tone terracotta/orange rounded card (wallet-like shape)

### Community 43 - "Splash Logo Dark"
Cohesion: 1.00
Nodes (3): Trallet Splash Logo (Dark), Map pin / location marker motif, Terracotta two-tone rounded card (wallet/horizon)

## Knowledge Gaps
- **123 isolated node(s):** `.currencyDelegate`, `.relatedView`, `dateExchanged`, `dateTimeTransaction`, `.category` (+118 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 351 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **15 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `String` connect `Picker Delegates & Emoji Validation` to `Wallet Status & Core Data Types`, `Store Migration & Legacy Backup`, `Circle Thumbnail & Wallet Header`, `Currency Picker & Money Cells`, `Persistent Store Bootstrap`, `Date/Time Picker & Notes Cells`, `Core Data & MapKit Controllers`, `Location Manager & Map Selection`, `Circular Button & Wallet Icon Input`, `Ledger Calculator`, `Legacy Flow UI Tests`, `Transaction Detail Layout`, `Money Formatter & Parsing`, `Store Backfiller & Migration Report`, `New Transaction Controller`, `Exchange Rate Snapshot`, `Wallet Detail & Reuse IDs`, `Currency Metadata Catalog`, `Table Empty-State & Segues`, `Money Arithmetic Errors`, `Transaction Categories Controller`, `Transaction Kind`, `Collection View Empty State`?**
  _High betweenness centrality (0.441) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `Money` (e.g. with `.testSnapshotIsValueSemanticAndStable()` and `.testValidSnapshotConvertsAtItsOwnRate()`) actually correct?**
  _`Money` has 3 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.currencyDelegate`, `.relatedView`, `dateExchanged` to the rest of the system?**
  _123 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Wallet Status & Core Data Types` be split into smaller, more focused modules?**
  _Cohesion score 0.05375139977603583 - nodes in this community are weakly interconnected._
- **Why does `NewTransactionController` connect `New Transaction Controller` to `Wallet Status & Core Data Types`, `New Transaction Table Delegate`, `Currency Picker & Money Cells`, `Date/Time Picker & Notes Cells`, `Core Data & MapKit Controllers`, `Location Manager & Map Selection`, `Picker Delegates & Emoji Validation`, `Transaction Detail Layout`, `Attachment Cell`, `Table Empty-State & Segues`, `Transaction Categories Controller`, `Collection View Empty State`?**
  _High betweenness centrality (0.086) - this node is a cross-community bridge._
- **Are the 2 inferred relationships involving `NewTransactionController` (e.g. with `.btnAddPressed()` and `.collectionView()`) actually correct?**
  _`NewTransactionController` has 2 INFERRED edges - model-reasoned connections that need verification._
- **Should `Store Migration & Legacy Backup` be split into smaller, more focused modules?**
  _Cohesion score 0.061495457721872815 - nodes in this community are weakly interconnected._