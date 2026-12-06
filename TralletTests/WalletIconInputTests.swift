import XCTest
@testable import Trallet

/// Regression tests for the wallet icon input rule used by
/// `WalletThumbnailController`: exactly one emoji or up to two non-emoji
/// characters, and a new icon replaces an emoji already set.
final class WalletIconInputTests: XCTestCase {
    
    private func accepted(current: String, replacement: String, range: NSRange? = nil) -> String? {
        let range = range ?? NSRange(location: (current as NSString).length, length: 0)
        return WalletIconInput.acceptedIcon(currentText: current, range: range, replacement: replacement)
    }
    
    func testFirstEmojiIntoEmptyFieldIsAccepted() {
        XCTAssertEqual(accepted(current: "", replacement: "😀"), "😀")
    }
    
    func testMultiScalarEmojiCountsAsSingleIcon() {
        XCTAssertEqual(accepted(current: "", replacement: "👨‍👩‍👧‍👦"), "👨‍👩‍👧‍👦")
        XCTAssertEqual(accepted(current: "", replacement: "🇺🇸"), "🇺🇸")
        XCTAssertEqual(accepted(current: "", replacement: "❤️"), "❤️")
    }
    
    func testSecondEmojiReplacesFirstInsteadOfBeingRejected() {
        XCTAssertEqual(accepted(current: "😀", replacement: "😎"), "😎")
    }
    
    func testTextReplacesEmojiIcon() {
        XCTAssertEqual(accepted(current: "😀", replacement: "a"), "a")
        XCTAssertEqual(accepted(current: "😀", replacement: "ab"), "ab")
    }
    
    func testTwoNonEmojiCharactersAreAccepted() {
        XCTAssertEqual(accepted(current: "", replacement: "ab"), "ab")
        XCTAssertEqual(accepted(current: "a", replacement: "b"), "ab")
    }
    
    func testThirdNonEmojiCharacterIsRejected() {
        XCTAssertNil(accepted(current: "ab", replacement: "c"))
    }
    
    func testEmojiMixedWithTextIsRejected() {
        XCTAssertNil(accepted(current: "a", replacement: "😀"))
        XCTAssertNil(accepted(current: "😀", replacement: "abc"))
    }
    
    func testSecondEmojiWhileOneIsSetNeverExtendsTheIcon() {
        // The updated string would be two emojis; the accepted icon must stay
        // a single emoji (replacement), never "😀😎".
        XCTAssertEqual(accepted(current: "😀", replacement: "😎"), "😎")
        // Pasting two emojis at once is rejected rather than stored as a pair.
        XCTAssertNil(accepted(current: "", replacement: "😀😎"))
    }
    
    func testDeletionIsAlwaysAccepted() {
        XCTAssertEqual(accepted(current: "😀", replacement: "", range: NSRange(location: 0, length: 2)), "")
        XCTAssertEqual(accepted(current: "ab", replacement: "", range: NSRange(location: 1, length: 1)), "a")
    }
    
    func testReplacingSelectionInsideTwoCharactersRespectsLimit() {
        // Selecting "b" in "ab" and typing "cd" produces "acd" -> over limit.
        XCTAssertNil(accepted(current: "ab", replacement: "cd", range: NSRange(location: 1, length: 1)))
        // Selecting "b" in "ab" and typing "c" produces "ac" -> allowed.
        XCTAssertEqual(accepted(current: "ab", replacement: "c", range: NSRange(location: 1, length: 1)), "ac")
    }
}
