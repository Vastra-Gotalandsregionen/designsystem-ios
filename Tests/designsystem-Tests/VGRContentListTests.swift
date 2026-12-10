import XCTest
@testable import DesignSystem

@MainActor
final class VGRContentListTests: XCTestCase {

    private func element(symbols: [String], items: Int = 3) -> VGRContentElement {
        VGRContentElement(type: .symbolList,
                          list: (1...items).map { "Item \($0)" },
                          symbols: symbols)
    }

    // MARK: - Decoding

    func testSymbolListDecodes() throws {
        let json = """
        { "type": "symbolList", "list": ["Gör så", "Inte så"], "symbols": ["✅", "❌"] }
        """
        let element = try JSONDecoder().decode(VGRContentElement.self, from: Data(json.utf8))

        XCTAssertEqual(element.type, .symbolList)
        XCTAssertEqual(element.list, ["Gör så", "Inte så"])
        XCTAssertEqual(element.symbols, ["✅", "❌"])
    }

    func testSymbolsDefaultToEmpty() throws {
        let json = """
        { "type": "list", "list": ["A"] }
        """
        let element = try JSONDecoder().decode(VGRContentElement.self, from: Data(json.utf8))

        XCTAssertEqual(element.symbols, [])
    }

    // MARK: - Symbol per item

    func testEachItemGetsItsOwnSymbol() {
        let element = element(symbols: ["✅", "❌", "💧"])
        XCTAssertEqual(element.listSymbol(at: 0), "✅")
        XCTAssertEqual(element.listSymbol(at: 1), "❌")
        XCTAssertEqual(element.listSymbol(at: 2), "💧")
    }

    func testSingleSymbolMarksTheWholeList() {
        let element = element(symbols: ["✅"])
        XCTAssertEqual(element.listSymbol(at: 0), "✅")
        XCTAssertEqual(element.listSymbol(at: 2), "✅")
    }

    func testLastSymbolIsRepeatedWhenThereAreFewerSymbolsThanItems() {
        let element = element(symbols: ["✅", "❌"], items: 4)
        XCTAssertEqual(element.listSymbol(at: 1), "❌")
        XCTAssertEqual(element.listSymbol(at: 3), "❌")
    }

    func testBlankSymbolsAreIgnored() {
        XCTAssertNil(element(symbols: []).listSymbol(at: 0))
        XCTAssertNil(element(symbols: ["", "  "]).listSymbol(at: 0))
        XCTAssertEqual(element(symbols: [" ✅ "]).listSymbol(at: 0), "✅")
    }

    // MARK: - Markers

    func testBulletedAndOrderedIgnoreSymbols() {
        let element = element(symbols: ["✅"])
        XCTAssertEqual(VGRContentListView.marker(for: element, at: 1, style: .bulleted), .bullet)
        XCTAssertEqual(VGRContentListView.marker(for: element, at: 1, style: .ordered), .number(2))
    }

    func testEmojiIsShownAsText() {
        let marker = VGRContentListView.marker(for: element(symbols: ["✅"]), at: 0, style: .symbols)
        XCTAssertEqual(marker, .text("✅"))
        XCTAssertEqual(marker.copyPrefix, "✅ ")
    }

    func testSFSymbolNameIsShownAsImage() {
        let marker = VGRContentListView.marker(for: element(symbols: ["checkmark.circle.fill"]),
                                               at: 0, style: .symbols)
        XCTAssertEqual(marker, .systemImage("checkmark.circle.fill"))
        XCTAssertEqual(marker.copyPrefix, "• ")
    }

    func testSymbolListWithoutSymbolsFallsBackToBullets() {
        let marker = VGRContentListView.marker(for: element(symbols: []), at: 0, style: .symbols)
        XCTAssertEqual(marker, .bullet)
    }
}
