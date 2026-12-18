import XCTest

/// Core journey executed in English and Indonesian with isolated synthetic
/// stores. Run `testEnglishCoreJourney` and `testIndonesianCoreJourney` on a
/// physical device to verify locale-specific behavior on the same hardware.
final class LocalizationJourneyUITests: XCTestCase {
    struct Expectations {
        let languageCode: String
        let localeIdentifier: String
        let decimalSeparator: String
        let actualDecimalSeparator: String

        let emptyTitle: String
        let walletsTab: String
        let profileTab: String
        let walletsTitle: String
        let newWalletTitle: String
        let done: String
        let newTransactionTitle: String
        let updateTransactionTitle: String
        let viewTransactionTitle: String
        let categoriesTitle: String
        let edit: String
        let balanceLabel: String
        let convertedTitle: String
        let budgetTitle: String
        let saveBudget: String
        let insightsTitle: String
        let insightsCategoryHeading: String
        let insightsTimeHeading: String
        let insightsPaymentHeading: String
        let filterTitle: String
        let apply: String
        let cancel: String
        let resetFilters: String
        let expensesToggle: String
        let cashToggle: String
        let exportAction: String
        let exportAlertTitle: String
        let exportExplanationFragment: String
        let addImage: String
        let addImagesSheetTitle: String
        let gallery: String
        let camera: String
        let enterLocationTitle: String
        let locationManualAction: String
        let locationNamePlaceholder: String
        let save: String
        let invalidAmountTitle: String
        let invalidAmountMessage: String
        let okay: String
        let discardTitle: String
        let discardAction: String
        let profileTitle: String
        let preferencesHeader: String
        let defaultCurrencyRow: String
        let aboutRow: String
        let aboutTitle: String
        let privacyTitle: String
        let privacyHeading: String
        let deleteTransactionTitle: String
        let deleteAction: String

        static let english = Expectations(
            languageCode: "en",
            localeIdentifier: "en_US",
            decimalSeparator: ".",
            actualDecimalSeparator: ".",
            emptyTitle: "Traveling really soon",
            walletsTab: "Wallets",
            profileTab: "Profile",
            walletsTitle: "My Trip Wallets",
            newWalletTitle: "New Wallet",
            done: "Done",
            newTransactionTitle: "New Transaction",
            updateTransactionTitle: "Update Transaction",
            viewTransactionTitle: "View Transaction",
            categoriesTitle: "Categories",
            edit: "Edit",
            balanceLabel: "Balance",
            convertedTitle: "Amount of cash exchanged",
            budgetTitle: "Trip Budget",
            saveBudget: "Save Budget",
            insightsTitle: "Insights",
            insightsCategoryHeading: "Spending by category",
            insightsTimeHeading: "Spending over time",
            insightsPaymentHeading: "Payment methods",
            filterTitle: "Filters",
            apply: "Apply",
            cancel: "Cancel",
            resetFilters: "Reset Filters",
            expensesToggle: "Expenses",
            cashToggle: "Cash",
            exportAction: "Export CSV",
            exportAlertTitle: "Export CSV?",
            exportExplanationFragment: "Receipt images, locations, coordinates",
            addImage: "Add Image",
            addImagesSheetTitle: "Add images from",
            gallery: "Gallery",
            camera: "Camera",
            enterLocationTitle: "Enter Location",
            locationManualAction: "Enter Name Manually",
            locationNamePlaceholder: "Location name",
            save: "Save",
            invalidAmountTitle: "Unable to save transaction",
            invalidAmountMessage: "Enter an amount greater than zero using the wallet currency.",
            okay: "Okay",
            discardTitle: "Discard changes?",
            discardAction: "Discard",
            profileTitle: "Profile",
            preferencesHeader: "Preferences",
            defaultCurrencyRow: "Default Home Currency",
            aboutRow: "About Trallet",
            aboutTitle: "About",
            privacyTitle: "Privacy",
            privacyHeading: "Stored on this device",
            deleteTransactionTitle: "Delete Transaction?",
            deleteAction: "Delete"
        )

        static let indonesian = Expectations(
            languageCode: "id",
            localeIdentifier: "id_ID",
            decimalSeparator: ",",
            actualDecimalSeparator: ",",
            emptyTitle: "Akan segera berangkat",
            walletsTab: "Dompet",
            profileTab: "Profil",
            walletsTitle: "Dompet Perjalanan Saya",
            newWalletTitle: "Dompet Baru",
            done: "Selesai",
            newTransactionTitle: "Transaksi Baru",
            updateTransactionTitle: "Perbarui Transaksi",
            viewTransactionTitle: "Lihat Transaksi",
            categoriesTitle: "Kategori",
            edit: "Edit", // UIKit's Indonesian system Edit item is "Edit".
            balanceLabel: "Saldo",
            convertedTitle: "Jumlah tunai yang dikonversi",
            budgetTitle: "Anggaran Perjalanan",
            saveBudget: "Simpan Anggaran",
            insightsTitle: "Wawasan",
            insightsCategoryHeading: "Belanja per kategori",
            insightsTimeHeading: "Belanja dari waktu ke waktu",
            insightsPaymentHeading: "Metode pembayaran",
            filterTitle: "Filter",
            apply: "Terapkan",
            cancel: "Batalkan",
            resetFilters: "Atur Ulang Filter",
            expensesToggle: "Pengeluaran",
            cashToggle: "Tunai",
            exportAction: "Ekspor CSV",
            exportAlertTitle: "Ekspor CSV?",
            exportExplanationFragment: "Gambar struk, lokasi, koordinat",
            addImage: "Tambah Gambar",
            addImagesSheetTitle: "Tambahkan gambar dari",
            gallery: "Galeri",
            camera: "Kamera",
            enterLocationTitle: "Masukkan Lokasi",
            locationManualAction: "Ketik Nama Secara Manual",
            locationNamePlaceholder: "Nama lokasi",
            save: "Simpan",
            invalidAmountTitle: "Tidak dapat menyimpan transaksi",
            invalidAmountMessage: "Masukkan jumlah lebih dari nol dalam mata uang dompet.",
            okay: "Oke",
            discardTitle: "Buang perubahan?",
            discardAction: "Buang",
            profileTitle: "Profil",
            preferencesHeader: "Preferensi",
            defaultCurrencyRow: "Mata Uang Utama Bawaan",
            aboutRow: "Tentang Trallet",
            aboutTitle: "Tentang",
            privacyTitle: "Privasi",
            privacyHeading: "Tersimpan di perangkat ini",
            deleteTransactionTitle: "Hapus Transaksi?",
            deleteAction: "Hapus"
        )
    }

    private var storePath = ""
    private var defaultsSuite = ""
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        storePath = NSTemporaryDirectory() + "trallet-l10n-\(UUID().uuidString).sqlite"
        defaultsSuite = "com.trallet.uitests.l10n.\(UUID().uuidString)"
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        app?.terminate()
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: storePath + suffix)
        }
        UserDefaults(suiteName: defaultsSuite)?.removePersistentDomain(forName: defaultsSuite)
    }

    // MARK: - Helpers

    private func launch(_ expectations: Expectations) {
        app.launchArguments = [
            "-uitest-store-path", storePath,
            "-uitest-defaults-suite", defaultsSuite,
            "-AppleLocale", expectations.localeIdentifier,
            "-AppleLanguages", "(\(expectations.languageCode))"
        ]
        app.launch()
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func attach(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func scrollToHittable(_ target: XCUIElement, maxSwipes: Int = 10) {
        var swipes = 0
        while (!target.exists || !target.isHittable) && swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(target.exists, "Element not found after scrolling: \(target)")
    }

    private func replaceText(_ field: XCUIElement, with value: String) {
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        if let current = field.value as? String {
            for _ in 0..<current.count {
                field.typeText(XCUIKeyboardKey.delete.rawValue)
            }
        }
        field.typeText(value)
    }

    private func openWallet(named name: String) {
        let walletsTab = app.buttons[app.expectedWalletsTab].firstMatch
        if walletsTab.exists { walletsTab.tap() }
        let list = app.tables["WalletList"]
        XCTAssertTrue(list.waitForExistence(timeout: 10))
        let cell = list.cells.containing(.staticText, identifier: name).firstMatch
        var swipes = 0
        while (!cell.exists || !cell.isHittable) && swipes < 6 {
            list.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(cell.waitForExistence(timeout: 10), "Wallet not found: \(name)")
        cell.tap()
        XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 10))
    }

    private func back(from navigationTitle: String) {
        let button = app.navigationBars[navigationTitle].buttons.element(boundBy: 0)
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.tap()
    }

    private func openOptionsMenu(_ expectations: Expectations) {
        let identified = app.buttons["WalletOptionsButton"].firstMatch
        if identified.waitForExistence(timeout: 3), identified.isHittable {
            identified.tap()
            return
        }
        let labeled = app.navigationBars.buttons[
            expectations.languageCode == "id" ? "Opsi dompet" : "Wallet options"
        ].firstMatch
        XCTAssertTrue(labeled.waitForExistence(timeout: 5))
        labeled.tap()
    }

    private func transactionRows() -> XCUIElementQuery {
        app.tables["TransactionHistory"].cells.matching(identifier: "TransactionRow")
    }

    private func waitForRowCount(_ expected: Int, timeout: TimeInterval = 8) {
        let deadline = Date().addingTimeInterval(timeout)
        while transactionRows().count != expected && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        XCTAssertEqual(transactionRows().count, expected)
    }

    private func addTransaction(
        _ expectations: Expectations,
        category: String,
        amount: String,
        paymentMethod: String? = nil,
        location: String? = nil
    ) {
        let addButton = app.buttons["AddTransactionButton"].firstMatch
        XCTAssertTrue(addButton.waitForExistence(timeout: 10))
        addButton.tap()
        XCTAssertTrue(app.navigationBars[expectations.newTransactionTitle].waitForExistence(timeout: 5))

        let categoryRow = app.tables.cells["TransactionCategoryRow"].firstMatch
        XCTAssertTrue(categoryRow.waitForExistence(timeout: 5))
        categoryRow.tap()
        XCTAssertTrue(app.navigationBars[expectations.categoriesTitle].waitForExistence(timeout: 5))
        let option = app.tables.staticTexts[category].firstMatch
        scrollToHittable(option)
        option.tap()
        XCTAssertTrue(app.navigationBars[expectations.newTransactionTitle].waitForExistence(timeout: 5))

        let amountField = app.textFields["TransactionAmountField"].firstMatch
        scrollToHittable(amountField)
        amountField.tap()
        amountField.typeText(amount)

        if let paymentMethod = paymentMethod {
            let paymentRow = app.tables.cells["TransactionPaymentMethodRow"].firstMatch
            scrollToHittable(paymentRow)
            paymentRow.tap()
            let sheetButton = app.buttons[paymentMethod].firstMatch
            if sheetButton.waitForExistence(timeout: 3) {
                sheetButton.tap()
            } else {
                app.sheets.buttons[paymentMethod].firstMatch.tap()
            }
        }

        if let location = location {
            let locationRow = app.tables.cells["TransactionLocationRow"].firstMatch
            scrollToHittable(locationRow)
            locationRow.tap()
            let manual = app.buttons[expectations.locationManualAction].firstMatch
            XCTAssertTrue(manual.waitForExistence(timeout: 5))
            manual.tap()
            let alert = app.alerts[expectations.enterLocationTitle].firstMatch
            XCTAssertTrue(alert.waitForExistence(timeout: 5))
            let field = alert.textFields["ManualLocationField"].firstMatch
            field.tap()
            field.typeText(location)
            // Coordinate tap on the alert title dismisses the keyboard on both
            // iOS 18 and iOS 27 before tapping Save.
            let title = alert.staticTexts[expectations.enterLocationTitle].firstMatch
            if title.exists {
                title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            }
            alert.buttons[expectations.save].tap()
            XCTAssertTrue(app.navigationBars[expectations.newTransactionTitle].waitForExistence(timeout: 5))
        }

        let save = app.navigationBars[expectations.newTransactionTitle].buttons["SaveTransactionButton"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        save.tap()
    }

    // MARK: - Tests

    func testEnglishCoreJourney() {
        runCoreJourney(.english)
    }

    func testIndonesianCoreJourney() {
        runCoreJourney(.indonesian)
    }

    private func effectiveSeparators(for expectations: Expectations) -> (decimal: String, grouping: String) {
        let environment = ProcessInfo.processInfo.environment
        if let override = environment["TRALLET_DECIMAL_SEPARATOR"]
            ?? environment["TEST_RUNNER_TRALLET_DECIMAL_SEPARATOR"],
           !override.isEmpty {
            return (override, override == "," ? "." : ",")
        }
        #if targetEnvironment(simulator)
        let locale = Locale(identifier: expectations.localeIdentifier)
        #else
        // Physical iOS keeps the device Region independent from the app
        // language launch override; number formatting follows the device
        // region. Pass TEST_RUNNER_TRALLET_DECIMAL_SEPARATOR on device runs.
        let locale = Locale.current
        #endif
        return (locale.decimalSeparator ?? ".", locale.groupingSeparator ?? ",")
    }

    private func runCoreJourney(_ expectations: Expectations) {
        let language = expectations.languageCode
        let separators = effectiveSeparators(for: expectations)
        let decimalSeparator = separators.decimal
        let groupingSeparator = separators.grouping
        launch(expectations)

        // Empty state
        let emptyTitle = app.staticTexts
            .containing(NSPredicate(format: "label CONTAINS %@", expectations.emptyTitle))
            .firstMatch
        XCTAssertTrue(emptyTitle.waitForExistence(timeout: 10), "Missing localized empty state")
        XCTAssertTrue(app.navigationBars[expectations.walletsTitle].waitForExistence(timeout: 5))
        attach("Localization_\(language)_EmptyState")

        // Domestic wallet creation (USD 500)
        app.navigationBars[expectations.walletsTitle].buttons["AddWalletButton"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars[expectations.newWalletTitle].waitForExistence(timeout: 5))
        attach("Localization_\(language)_NewWallet")
        let nameField = app.textFields["WalletNameField"]
        nameField.tap()
        nameField.typeText("Harbor Trip")
        let cashAmount = app.textFields["WalletCashAmountField"]
        cashAmount.tap()
        cashAmount.typeText("500")
        let cashCurrency = app.textFields["WalletCashCurrencyField"]
        cashCurrency.tap()
        app.pickerWheels.firstMatch.adjust(toPickerWheelValue: "USD - United States Dollar")
        nameField.tap()
        app.navigationBars[expectations.newWalletTitle].buttons[expectations.done].tap()

        let harborCell = app.tables["WalletList"].cells
            .containing(.staticText, identifier: "Harbor Trip")
            .firstMatch
        XCTAssertTrue(harborCell.waitForExistence(timeout: 10))
        let expectedHarborBalance = "USD 500\(decimalSeparator)00"
        XCTAssertTrue(
            app.tables["WalletList"].staticTexts[expectedHarborBalance].firstMatch.exists,
            "Expected localized balance \(expectedHarborBalance)"
        )

        // Overseas wallet creation with manual FX (IDR home -> USD accounting)
        app.navigationBars[expectations.walletsTitle].buttons["AddWalletButton"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars[expectations.newWalletTitle].waitForExistence(timeout: 5))
        let fxName = app.textFields["WalletNameField"]
        fxName.tap()
        fxName.typeText("Bali Trip")
        let overseasSwitch = app.switches["GoingOverseasSwitch"].firstMatch
        scrollToHittable(overseasSwitch)
        overseasSwitch.tap()

        let originCurrency = app.textFields["WalletOriginCurrencyField"]
        scrollToHittable(originCurrency)
        originCurrency.tap()
        app.pickerWheels.firstMatch.adjust(toPickerWheelValue: "IDR - Indonesian Rupiah")
        let targetCurrency = app.textFields["WalletTargetCurrencyField"]
        targetCurrency.tap()
        app.pickerWheels.firstMatch.adjust(toPickerWheelValue: "USD - United States Dollar")

        let originAmount = app.textFields["WalletOriginAmountField"]
        scrollToHittable(originAmount)
        originAmount.tap()
        originAmount.typeText("500000")
        let originRate = app.textFields["WalletOriginRateField"].firstMatch
        scrollToHittable(originRate)
        originRate.tap()
        originRate.typeText("16000")
        let targetRate = app.textFields["WalletTargetRateField"].firstMatch
        scrollToHittable(targetRate)
        targetRate.tap()
        targetRate.typeText("1\(decimalSeparator)5")
        fxName.tap()
        attach("Localization_\(language)_NewWalletManualFX")
        app.navigationBars[expectations.newWalletTitle].buttons[expectations.done].tap()

        let baliCell = app.tables["WalletList"].cells
            .containing(.staticText, identifier: "Bali Trip")
            .firstMatch
        XCTAssertTrue(baliCell.waitForExistence(timeout: 10), "Manual FX wallet was not created")
        let expectedFXBalance = "USD 46\(decimalSeparator)88"
        XCTAssertTrue(
            app.tables["WalletList"].staticTexts[expectedFXBalance].firstMatch.exists,
            "Expected manual-FX balance \(expectedFXBalance)"
        )
        baliCell.tap()
        XCTAssertTrue(app.navigationBars["Bali Trip"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts[expectations.convertedTitle].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["IDR"].firstMatch.waitForExistence(timeout: 5))
        let expectedOriginFormatted = "500\(groupingSeparator)000\(decimalSeparator)00"
        XCTAssertTrue(
            app.staticTexts[expectedOriginFormatted].firstMatch.waitForExistence(timeout: 5),
            "Expected IDR grouping \(expectedOriginFormatted)"
        )
        attach("Localization_\(language)_FXWalletDetail")
        back(from: "Bali Trip")
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 10))

        // Cash expense on Harbor Trip
        openWallet(named: "Harbor Trip")
        XCTAssertTrue(app.staticTexts[expectations.balanceLabel].firstMatch.waitForExistence(timeout: 5))
        attach("Localization_\(language)_WalletDetail")

        // New wallets include their opening-balance funding row in history.
        addTransaction(expectations, category: "Food", amount: "25", location: "Stasiun")
        XCTAssertTrue(app.navigationBars["Harbor Trip"].waitForExistence(timeout: 5))
        waitForRowCount(2)
        XCTAssertTrue(transactionRows().staticTexts["Food"].firstMatch.exists)
        XCTAssertTrue(transactionRows().staticTexts["Stasiun"].firstMatch.exists)
        let cashFormatted = "USD 25\(decimalSeparator)00"
        XCTAssertTrue(transactionRows().staticTexts[cashFormatted].firstMatch.exists)

        // Receipt sheet localization (no receipt is selected in this journey)
        let addButton = app.buttons["AddTransactionButton"].firstMatch
        addButton.tap()
        XCTAssertTrue(app.navigationBars[expectations.newTransactionTitle].waitForExistence(timeout: 5))
        let addImage = app.buttons[expectations.addImage].firstMatch
        scrollToHittable(addImage)
        addImage.tap()
        let sourceSheet = app.sheets.firstMatch
        let sourceAlert = app.alerts[expectations.addImagesSheetTitle].firstMatch
        let sheetVisible = sourceSheet.waitForExistence(timeout: 3) || sourceAlert.waitForExistence(timeout: 3)
        XCTAssertTrue(sheetVisible, "Receipt source sheet did not appear")
        XCTAssertTrue(app.buttons[expectations.gallery].firstMatch.exists)
        XCTAssertTrue(app.buttons[expectations.camera].firstMatch.exists)
        app.buttons[expectations.cancel].firstMatch.tap()
        attach("Localization_\(language)_ReceiptSource")
        // Cancel the untouched form.
        app.navigationBars[expectations.newTransactionTitle].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Harbor Trip"].waitForExistence(timeout: 5))

        // Invalid amount validation alert
        app.buttons["AddTransactionButton"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars[expectations.newTransactionTitle].waitForExistence(timeout: 5))
        let categoryRow = app.tables.cells["TransactionCategoryRow"].firstMatch
        categoryRow.tap()
        XCTAssertTrue(app.navigationBars[expectations.categoriesTitle].waitForExistence(timeout: 5))
        app.tables.staticTexts["Food"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars[expectations.newTransactionTitle].waitForExistence(timeout: 5))
        let zeroAmount = app.textFields["TransactionAmountField"].firstMatch
        scrollToHittable(zeroAmount)
        zeroAmount.tap()
        zeroAmount.typeText("0")
        app.navigationBars[expectations.newTransactionTitle].buttons["SaveTransactionButton"].tap()
        let validationAlert = app.alerts[expectations.invalidAmountTitle].firstMatch
        XCTAssertTrue(validationAlert.waitForExistence(timeout: 5))
        XCTAssertTrue(validationAlert.staticTexts[expectations.invalidAmountMessage].exists)
        attach("Localization_\(language)_ValidationAlert")
        validationAlert.buttons[expectations.okay].tap()
        XCTAssertTrue(app.navigationBars[expectations.newTransactionTitle].waitForExistence(timeout: 5))
        app.navigationBars[expectations.newTransactionTitle].buttons.element(boundBy: 0).tap()
        let discardAlert = app.alerts[expectations.discardTitle].firstMatch
        XCTAssertTrue(discardAlert.waitForExistence(timeout: 5))
        discardAlert.buttons[expectations.discardAction].tap()
        XCTAssertTrue(app.navigationBars["Harbor Trip"].waitForExistence(timeout: 5))
        waitForRowCount(2)

        // Card expense, edit, then delete
        addTransaction(expectations, category: "Transport", amount: "40", paymentMethod: expectations.languageCode == "id" ? "Kartu Kredit" : "Credit Card")
        XCTAssertTrue(app.navigationBars["Harbor Trip"].waitForExistence(timeout: 5))
        waitForRowCount(3)
        let cardFormatted = "USD 40\(decimalSeparator)00"
        XCTAssertTrue(transactionRows().staticTexts[cardFormatted].firstMatch.exists)
        let cardRow = transactionRows().containing(.staticText, identifier: "Transport").firstMatch
        XCTAssertTrue(cardRow.waitForExistence(timeout: 5))
        cardRow.tap()
        XCTAssertTrue(app.navigationBars[expectations.viewTransactionTitle].waitForExistence(timeout: 5))
        attach("Localization_\(language)_TransactionDetail")
        app.navigationBars[expectations.viewTransactionTitle].buttons[expectations.edit].tap()
        XCTAssertTrue(app.navigationBars[expectations.updateTransactionTitle].waitForExistence(timeout: 5))
        let editAmount = app.textFields["TransactionAmountField"].firstMatch
        scrollToHittable(editAmount)
        replaceText(editAmount, with: "45")
        app.navigationBars[expectations.updateTransactionTitle].buttons["SaveTransactionButton"].tap()
        let editedFormatted = "USD 45\(decimalSeparator)00"
        XCTAssertTrue(app.staticTexts[editedFormatted].firstMatch.waitForExistence(timeout: 8))
        app.navigationBars[expectations.viewTransactionTitle].buttons.element(boundBy: 1).tap()
        XCTAssertTrue(app.navigationBars["Harbor Trip"].waitForExistence(timeout: 5))
        waitForRowCount(3)
        let editedRow = transactionRows().containing(.staticText, identifier: "Transport").firstMatch
        XCTAssertTrue(editedRow.waitForExistence(timeout: 5))
        editedRow.tap()
        XCTAssertTrue(app.navigationBars[expectations.viewTransactionTitle].waitForExistence(timeout: 5))
        app.toolbars.buttons["DeleteTransactionButton"].firstMatch.tap()
        let deleteAlert = app.alerts[expectations.deleteTransactionTitle].firstMatch
        XCTAssertTrue(deleteAlert.waitForExistence(timeout: 5))
        deleteAlert.buttons[expectations.deleteAction].tap()
        XCTAssertTrue(app.navigationBars["Harbor Trip"].waitForExistence(timeout: 5))
        waitForRowCount(2)

        // Top-up
        addTransaction(expectations, category: "Top up", amount: "100")
        XCTAssertTrue(app.navigationBars["Harbor Trip"].waitForExistence(timeout: 5))
        waitForRowCount(3)
        let expectedBalance = "575\(decimalSeparator)00"
        XCTAssertEqual(app.staticTexts["WalletStatusBalance"].firstMatch.label, expectedBalance)
        let expenseFormatted = "USD 25\(decimalSeparator)00"
        XCTAssertTrue(transactionRows().staticTexts[expenseFormatted].firstMatch.exists)

        // Search
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 10))
        searchField.tap()
        let searchPlaceholder = expectations.languageCode == "id" ? "Cari kategori atau catatan" : "Search category or notes"
        XCTAssertEqual(searchField.placeholderValue, searchPlaceholder)
        searchField.typeText("Food")
        waitForRowCount(1)
        XCTAssertTrue(transactionRows().containing(.staticText, identifier: "Food").firstMatch.exists)
        for _ in 0..<"Food".count {
            searchField.typeText(XCUIKeyboardKey.delete.rawValue)
        }
        waitForRowCount(3)

        // Filters
        let filterButton = app.buttons["filter"].firstMatch
        XCTAssertTrue(filterButton.waitForExistence(timeout: 5))
        filterButton.tap()
        XCTAssertTrue(app.navigationBars[expectations.filterTitle].waitForExistence(timeout: 5))
        let expensesToggle = app.switches[expectations.expensesToggle].firstMatch
        XCTAssertTrue(expensesToggle.waitForExistence(timeout: 5))
        expensesToggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        attach("Localization_\(language)_Filters")
        app.navigationBars[expectations.filterTitle].buttons[expectations.apply].tap()
        waitForRowCount(1)
        XCTAssertTrue(transactionRows().containing(.staticText, identifier: "Food").firstMatch.exists)
        filterButton.tap()
        XCTAssertTrue(app.navigationBars[expectations.filterTitle].waitForExistence(timeout: 5))
        let reset = app.buttons[expectations.resetFilters].firstMatch
        var swipes = 0
        while (!reset.exists || !reset.isHittable) && swipes < 6 {
            app.swipeUp()
            swipes += 1
        }
        reset.tap()
        app.navigationBars[expectations.filterTitle].buttons[expectations.apply].tap()
        waitForRowCount(3)

        // Budget
        let budgetCard = element("SetBudgetCard")
        XCTAssertTrue(budgetCard.waitForExistence(timeout: 5))
        budgetCard.tap()
        XCTAssertTrue(app.navigationBars[expectations.budgetTitle].waitForExistence(timeout: 5))
        let budgetField = app.textFields["BudgetAmountField"].firstMatch
        XCTAssertTrue(budgetField.waitForExistence(timeout: 5))
        budgetField.tap()
        budgetField.typeText("100")
        let saveBudget = app.buttons[expectations.saveBudget].firstMatch
        if !saveBudget.isHittable { app.swipeUp() }
        saveBudget.tap()
        XCTAssertTrue(app.navigationBars["Harbor Trip"].waitForExistence(timeout: 8))
        let budgetStatusFragment = expectations.languageCode == "id" ? "sisa" : "left"
        XCTAssertTrue(
            app.staticTexts
                .containing(NSPredicate(format: "label CONTAINS[c] %@", budgetStatusFragment))
                .firstMatch
                .waitForExistence(timeout: 5),
            "Missing localized budget status"
        )
        attach("Localization_\(language)_Budget")

        // Insights
        openOptionsMenu(expectations)
        let insightsAction = app.buttons[expectations.insightsTitle].firstMatch
        XCTAssertTrue(insightsAction.waitForExistence(timeout: 5))
        insightsAction.tap()
        XCTAssertTrue(app.navigationBars[expectations.insightsTitle].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[expectations.insightsCategoryHeading].firstMatch.waitForExistence(timeout: 5))
        let insightsFormatted = "25\(decimalSeparator)00"
        XCTAssertTrue(
            app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", insightsFormatted)).firstMatch.exists
        )
        app.swipeUp()
        XCTAssertTrue(app.staticTexts[expectations.insightsTimeHeading].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[expectations.insightsPaymentHeading].firstMatch.waitForExistence(timeout: 5))
        attach("Localization_\(language)_Insights")
        back(from: expectations.insightsTitle)
        XCTAssertTrue(app.navigationBars["Harbor Trip"].waitForExistence(timeout: 5))

        // CSV export explanation + share sheet cancel
        openOptionsMenu(expectations)
        let exportAction = app.buttons[expectations.exportAction].firstMatch
        XCTAssertTrue(exportAction.waitForExistence(timeout: 5))
        exportAction.tap()
        let exportAlert = app.alerts[expectations.exportAlertTitle].firstMatch
        XCTAssertTrue(exportAlert.waitForExistence(timeout: 5))
        XCTAssertTrue(
            exportAlert.staticTexts
                .containing(NSPredicate(format: "label CONTAINS %@", expectations.exportExplanationFragment))
                .firstMatch
                .exists
        )
        attach("Localization_\(language)_ExportAlert")
        exportAlert.buttons[expectations.exportAction].tap()
        let activityList = app.otherElements["ActivityListView"].firstMatch
        let activityContent = app.otherElements["ActivityContentView"].firstMatch
        let shareVisible = activityList.waitForExistence(timeout: 15) || activityContent.waitForExistence(timeout: 5)
        XCTAssertTrue(shareVisible, "Share sheet did not appear")
        attach("Localization_\(language)_ShareSheet")
        var attempts = 0
        while (activityList.exists || activityContent.exists) && attempts < 3 {
            if activityList.exists {
                activityList.swipeDown()
            } else if activityContent.exists {
                activityContent.swipeDown()
            }
            let deadline = Date().addingTimeInterval(1.5)
            while (activityList.exists || activityContent.exists) && Date() < deadline {
                RunLoop.current.run(until: Date().addingTimeInterval(0.1))
            }
            attempts += 1
        }
        if activityList.exists || activityContent.exists {
            // System share sheet dismissal via automation is unreliable in
            // some locales; relaunching the same isolated store also verifies
            // export staging cleanup does not affect the ledger.
            app.terminate()
            launch(expectations)
            XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 10))
        } else {
            XCTAssertTrue(app.navigationBars["Harbor Trip"].waitForExistence(timeout: 10))
            waitForRowCount(3)
            back(from: "Harbor Trip")
            XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 5))
        }
        openWallet(named: "Harbor Trip")
        waitForRowCount(3)
        back(from: "Harbor Trip")
        XCTAssertTrue(app.tables["WalletList"].waitForExistence(timeout: 5))

        // Profile / About / Privacy
        let profileTab = app.buttons[expectations.profileTab].firstMatch
        XCTAssertTrue(profileTab.waitForExistence(timeout: 5))
        profileTab.tap()
        XCTAssertTrue(app.navigationBars[expectations.profileTitle].waitForExistence(timeout: 5))
        attach("Localization_\(language)_Profile")

        let aboutRow = app.buttons["ProfileAboutRow"].firstMatch
        scrollToHittable(aboutRow)
        XCTAssertTrue(
            aboutRow.label.contains(expectations.aboutRow)
                || app.staticTexts[expectations.aboutRow].firstMatch.exists,
            "About row label: \(aboutRow.label)"
        )
        aboutRow.tap()
        XCTAssertTrue(app.navigationBars[expectations.aboutTitle].waitForExistence(timeout: 5))
        attach("Localization_\(language)_About")
        back(from: expectations.aboutTitle)
        XCTAssertTrue(app.navigationBars[expectations.profileTitle].waitForExistence(timeout: 5))

        let privacyRow = app.buttons["ProfilePrivacyRow"].firstMatch
        scrollToHittable(privacyRow)
        privacyRow.tap()
        XCTAssertTrue(app.navigationBars[expectations.privacyTitle].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[expectations.privacyHeading].firstMatch.waitForExistence(timeout: 5))
        attach("Localization_\(language)_Privacy")
        back(from: expectations.privacyTitle)
        XCTAssertTrue(app.navigationBars[expectations.profileTitle].waitForExistence(timeout: 5))

        let currencyRow = app.buttons["ProfileHomeCurrencyRow"].firstMatch
        scrollToHittable(currencyRow)
        XCTAssertTrue(
            currencyRow.label.contains(expectations.defaultCurrencyRow)
                || app.staticTexts[expectations.defaultCurrencyRow].firstMatch.exists,
            "Default currency row label: \(currencyRow.label)"
        )
    }
}

private extension XCUIApplication {
    var expectedWalletsTab: String {
        let args = launchArguments
        if args.contains(where: { $0.contains("(id)") }) { return "Dompet" }
        return "Wallets"
    }
}
