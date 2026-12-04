import SwiftUI
import UIKit

/// Text selection that spans multiple SwiftUI texts.
///
/// SwiftUI renders the text as usual. A transparent view is placed on top, using the
/// system selection UI (UITextInteraction) and reading the text positions through
/// `Text.LayoutKey`

/// Marks a `Text` as selectable and carries its source string.
struct VGRSelectableTextAttribute: TextAttribute {
    let string: String
    let copyPrefix: String
}

extension Text {
    /// Makes the text part of the selection in the closest `vgrSelectableTextContainer()`.
    ///
    /// - Parameters:
    ///   - string: The exact text being displayed (without markdown syntax).
    ///   - copyPrefix: Added when copying, for example "• " for list items.
    public func vgrSelectable(_ string: String, copyPrefix: String = "") -> Text {
        customAttribute(VGRSelectableTextAttribute(string: string, copyPrefix: copyPrefix))
    }
}

extension View {
    /// Makes all `vgrSelectable` texts within the view selectable as one continuous text.
    ///
    /// Do not combine with `.textSelection(.enabled)` on the same texts.
    public func vgrSelectableTextContainer() -> some View {
        overlayPreferenceValue(Text.LayoutKey.self) { layouts in
            GeometryReader { geometry in
                VGRSelectionOverlay(document: VGRTextDocument(layouts: layouts, geometry: geometry))
            }
            .accessibilityHidden(true)
        }
    }
}

// MARK: - Document model

private struct VGRTextDocument {
    struct Glyph {
        let range: Range<Int>
        let rect: CGRect
        let line: Int
    }

    struct Block {
        let range: Range<Int>
        let copyPrefix: String
    }

    private(set) var string = ""
    private(set) var glyphs: [Glyph] = []
    private(set) var lines: [CGRect] = []
    private(set) var blocks: [Block] = []

    var length: Int { string.utf16.count }

    init() {}

    init(layouts: Text.LayoutKey.Value, geometry: GeometryProxy) {
        let selectable = layouts
            .compactMap { anchored -> (Text.Layout, CGPoint, VGRSelectableTextAttribute)? in
                guard let attribute = anchored.layout.first?.first?[VGRSelectableTextAttribute.self] else {
                    return nil
                }
                return (anchored.layout, geometry[anchored.origin], attribute)
            }
            .sorted { ($0.1.y, $0.1.x) < ($1.1.y, $1.1.x) }

        for (layout, origin, attribute) in selectable {
            if !string.isEmpty { string += "\n" }
            let start = length
            string += attribute.string
            blocks.append(Block(range: start..<length, copyPrefix: attribute.copyPrefix))
            appendGlyphs(of: layout, origin: origin, text: attribute.string, start: start)
        }
    }

    private mutating func appendGlyphs(of layout: Text.Layout, origin: CGPoint, text: String, start: Int) {
        let source = text as NSString
        var paragraphStart = 0
        var base: Text.Layout.CharacterIndex?
        var pending: [(offset: Int, rect: CGRect, line: Int)] = []

        for line in layout {
            let lineIndex = lines.count
            lines.append(line.typographicBounds.rect.offsetBy(dx: origin.x, dy: origin.y))

            let indices = line.flatMap { $0.characterIndices }
            guard let lowest = indices.min() else { continue }

            /// Character indices may restart after a line break in the source text
            if let current = base, lowest <= current, !pending.isEmpty {
                let last = pending[pending.count - 1].offset
                let search = NSRange(location: last, length: source.length - last)
                let newline = source.range(of: "\n", options: [], range: search)
                if newline.location != NSNotFound {
                    paragraphStart = newline.upperBound
                    while paragraphStart < source.length, source.character(at: paragraphStart) == 10 {
                        paragraphStart += 1
                    }
                }
                base = lowest
            } else if base == nil {
                base = lowest
            }

            for run in line {
                for (slice, index) in zip(run, run.characterIndices) {
                    let offset = paragraphStart + (base.map { $0.distance(to: index) } ?? 0)
                    let rect = slice.typographicBounds.rect.offsetBy(dx: origin.x, dy: origin.y)
                    pending.append((min(max(offset, 0), source.length), rect, lineIndex))
                }
            }
        }

        let offsets = Set(pending.map(\.offset)).sorted()
        var ends: [Int: Int] = [:]
        for (i, offset) in offsets.enumerated() {
            ends[offset] = i + 1 < offsets.count ? offsets[i + 1] : source.length
        }

        for item in pending {
            let end = max(ends[item.offset] ?? item.offset, item.offset)
            glyphs.append(Glyph(range: (start + item.offset)..<(start + end), rect: item.rect, line: item.line))
        }
    }

    func substring(_ range: Range<Int>) -> String {
        (string as NSString).substring(with: NSRange(range))
    }

    /// Text for the pasteboard, including list prefixes and spacing between blocks
    func copyText(_ range: Range<Int>) -> String {
        var result = ""
        var previousPrefix: String?

        for block in blocks {
            let part = range.clamped(to: block.range)
            guard !part.isEmpty else { continue }

            if let previousPrefix {
                result += (!previousPrefix.isEmpty && !block.copyPrefix.isEmpty) ? "\n" : "\n\n"
            }
            if part.lowerBound == block.range.lowerBound { result += block.copyPrefix }
            result += substring(part)
            previousPrefix = block.copyPrefix
        }
        return result
    }

    func closestOffset(to point: CGPoint) -> Int {
        func distance(_ rect: CGRect) -> CGFloat {
            max(rect.minY - point.y, 0, point.y - rect.maxY)
        }
        let populated = Set(glyphs.map(\.line)).sorted()
        guard let line = populated.min(by: { distance(lines[$0]) < distance(lines[$1]) }) else { return 0 }

        let candidates = glyphs.filter { $0.line == line }
        guard let glyph = candidates.min(by: { abs($0.rect.midX - point.x) < abs($1.rect.midX - point.x) }) else {
            return 0
        }
        return point.x < glyph.rect.midX ? glyph.range.lowerBound : glyph.range.upperBound
    }

    func caretRect(at offset: Int) -> CGRect {
        if let glyph = glyphs.first(where: { $0.range.contains(offset) }) {
            let line = lines[glyph.line]
            return CGRect(x: glyph.rect.minX, y: line.minY, width: 2, height: line.height)
        }
        guard let glyph = glyphs.last(where: { $0.range.upperBound <= offset }) ?? glyphs.first else { return .zero }
        let line = lines[glyph.line]
        return CGRect(x: glyph.rect.maxX, y: line.minY, width: 2, height: line.height)
    }

    /// One rectangle per line
    func rects(for range: Range<Int>) -> [CGRect] {
        var perLine: [Int: CGRect] = [:]
        for glyph in glyphs where glyph.range.overlaps(range) {
            let line = lines[glyph.line]
            let rect = CGRect(x: glyph.rect.minX, y: line.minY, width: glyph.rect.width, height: line.height)
            perLine[glyph.line] = perLine[glyph.line]?.union(rect) ?? rect
        }
        return perLine.keys.sorted().compactMap { perLine[$0] }
    }
}

// MARK: - UIKit overlay

private struct VGRSelectionOverlay: UIViewRepresentable {
    let document: VGRTextDocument

    func makeUIView(context: Context) -> VGRSelectionView { VGRSelectionView() }

    func updateUIView(_ view: VGRSelectionView, context: Context) {
        view.update(document)
    }
}

private final class VGRTextPosition: UITextPosition {
    let offset: Int
    init(_ offset: Int) { self.offset = offset }
}

private final class VGRTextRange: UITextRange {
    let range: Range<Int>
    init(_ range: Range<Int>) { self.range = range }
    override var start: UITextPosition { VGRTextPosition(range.lowerBound) }
    override var end: UITextPosition { VGRTextPosition(range.upperBound) }
    override var isEmpty: Bool { range.isEmpty }
}

private final class VGRSelectionRect: UITextSelectionRect {
    private let frame: CGRect
    private let isFirst: Bool
    private let isLast: Bool

    init(_ frame: CGRect, isFirst: Bool, isLast: Bool) {
        self.frame = frame
        self.isFirst = isFirst
        self.isLast = isLast
    }

    override var rect: CGRect { frame }
    override var writingDirection: NSWritingDirection { .leftToRight }
    override var containsStart: Bool { isFirst }
    override var containsEnd: Bool { isLast }
    override var isVertical: Bool { false }
}

private final class VGRSelectionView: UIView, UITextInput, UITextInteractionDelegate, UIGestureRecognizerDelegate {
    private var document = VGRTextDocument()
    private var selection: Range<Int>?
    private let interaction = UITextInteraction(for: .nonEditable)
    private lazy var outsideTap: UITapGestureRecognizer = {
        let tap = UITapGestureRecognizer(target: self, action: #selector(tappedOutside(_:)))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        return tap
    }()

    weak var inputDelegate: (any UITextInputDelegate)?
    lazy var tokenizer: any UITextInputTokenizer = UITextInputStringTokenizer(textInput: self)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        /// VoiceOver should see the SwiftUI texts, not the overlay
        isAccessibilityElement = false
        accessibilityElementsHidden = true
        interaction.textInput = self
        interaction.delegate = self
        addInteraction(interaction)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func update(_ newDocument: VGRTextDocument) {
        let textChanged = newDocument.string != document.string
        if textChanged { setSelection(nil) }
        inputDelegate?.selectionWillChange(self)
        document = newDocument
        inputDelegate?.selectionDidChange(self)
    }

    /// Lets touches pass through everywhere except on selectable text and selection handles,
    /// so that links, buttons, video and scrolling work as usual
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        if let selection, !selection.isEmpty {
            let rects = document.rects(for: selection)
            let ends = [rects.first, rects.last].compactMap { $0 }
            if ends.contains(where: { $0.insetBy(dx: -22, dy: -22).contains(point) }) { return true }
        }
        return document.lines.contains { $0.contains(point) }
    }

    func interactionShouldBegin(_ interaction: UITextInteraction, at point: CGPoint) -> Bool { true }

    func interactionWillBegin(_ interaction: UITextInteraction) { _ = becomeFirstResponder() }

    override var canBecomeFirstResponder: Bool { true }

    override func resignFirstResponder() -> Bool {
        setSelection(nil)
        return super.resignFirstResponder()
    }

    // MARK: Deselect on outside tap

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { setSelection(nil) }
    }

    @objc private func tappedOutside(_ gesture: UITapGestureRecognizer) {
        if !self.point(inside: gesture.location(in: self), with: nil) {
            _ = resignFirstResponder()
        }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

    private func setSelection(_ range: Range<Int>?) {
        inputDelegate?.selectionWillChange(self)
        selection = range
        inputDelegate?.selectionDidChange(self)

        if let range, !range.isEmpty {
            window?.addGestureRecognizer(outsideTap)
        } else {
            outsideTap.view?.removeGestureRecognizer(outsideTap)
        }
    }

    // MARK: Copy and select all

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        switch action {
            case #selector(copy(_:)):
                return !(selection?.isEmpty ?? true)
            case #selector(selectAll(_:)):
                return document.length > 0 && selection != 0..<document.length
            default:
                return super.canPerformAction(action, withSender: sender)
        }
    }

    override func copy(_ sender: Any?) {
        guard let selection else { return }
        UIPasteboard.general.string = document.copyText(selection)
    }

    override func selectAll(_ sender: Any?) {
        setSelection(0..<document.length)
    }

    // MARK: UITextInput

    var selectedTextRange: UITextRange? {
        get { selection.map(VGRTextRange.init) }
        set { setSelection((newValue as? VGRTextRange)?.range) }
    }

    var hasText: Bool { document.length > 0 }
    func insertText(_ text: String) {}
    func deleteBackward() {}
    func replace(_ range: UITextRange, withText text: String) {}

    var markedTextRange: UITextRange? { nil }
    var markedTextStyle: [NSAttributedString.Key: Any]? {
        get { nil }
        set {}
    }
    func setMarkedText(_ markedText: String?, selectedRange: NSRange) {}
    func unmarkText() {}

    var beginningOfDocument: UITextPosition { VGRTextPosition(0) }
    var endOfDocument: UITextPosition { VGRTextPosition(document.length) }

    private func offset(_ position: UITextPosition) -> Int {
        (position as? VGRTextPosition)?.offset ?? 0
    }

    func text(in range: UITextRange) -> String? {
        guard let range = (range as? VGRTextRange)?.range else { return nil }
        return document.substring(range.clamped(to: 0..<document.length))
    }

    func textRange(from fromPosition: UITextPosition, to toPosition: UITextPosition) -> UITextRange? {
        let a = offset(fromPosition), b = offset(toPosition)
        return VGRTextRange(min(a, b)..<max(a, b))
    }

    func position(from position: UITextPosition, offset delta: Int) -> UITextPosition? {
        let result = offset(position) + delta
        return (0...document.length).contains(result) ? VGRTextPosition(result) : nil
    }

    func position(from position: UITextPosition, in direction: UITextLayoutDirection, offset delta: Int) -> UITextPosition? {
        switch direction {
            case .left:
                return self.position(from: position, offset: -delta)
            case .right:
                return self.position(from: position, offset: delta)
            case .up, .down:
                let caret = document.caretRect(at: offset(position))
                let step = caret.height * CGFloat(delta) * (direction == .up ? -1 : 1)
                return VGRTextPosition(document.closestOffset(to: CGPoint(x: caret.minX, y: caret.midY + step)))
            @unknown default:
                return nil
        }
    }

    func compare(_ position: UITextPosition, to other: UITextPosition) -> ComparisonResult {
        let a = offset(position), b = offset(other)
        return a == b ? .orderedSame : (a < b ? .orderedAscending : .orderedDescending)
    }

    func offset(from: UITextPosition, to toPosition: UITextPosition) -> Int {
        offset(toPosition) - offset(from)
    }

    func position(within range: UITextRange, farthestIn direction: UITextLayoutDirection) -> UITextPosition? {
        direction == .left || direction == .up ? range.start : range.end
    }

    func characterRange(byExtending position: UITextPosition, in direction: UITextLayoutDirection) -> UITextRange? {
        let current = offset(position)
        return direction == .left || direction == .up
            ? VGRTextRange(0..<current)
            : VGRTextRange(current..<document.length)
    }

    func baseWritingDirection(for position: UITextPosition, in direction: UITextStorageDirection) -> NSWritingDirection {
        .leftToRight
    }

    func setBaseWritingDirection(_ writingDirection: NSWritingDirection, for range: UITextRange) {}

    func firstRect(for range: UITextRange) -> CGRect {
        guard let range = (range as? VGRTextRange)?.range else { return .zero }
        return document.rects(for: range).first ?? .zero
    }

    func caretRect(for position: UITextPosition) -> CGRect {
        document.caretRect(at: offset(position))
    }

    func selectionRects(for range: UITextRange) -> [UITextSelectionRect] {
        guard let range = (range as? VGRTextRange)?.range else { return [] }
        let rects = document.rects(for: range)
        return rects.enumerated().map {
            VGRSelectionRect($0.element, isFirst: $0.offset == 0, isLast: $0.offset == rects.count - 1)
        }
    }

    func closestPosition(to point: CGPoint) -> UITextPosition? {
        VGRTextPosition(document.closestOffset(to: point))
    }

    func closestPosition(to point: CGPoint, within range: UITextRange) -> UITextPosition? {
        guard let range = (range as? VGRTextRange)?.range else { return nil }
        let closest = document.closestOffset(to: point)
        return VGRTextPosition(min(max(closest, range.lowerBound), range.upperBound))
    }

    func characterRange(at point: CGPoint) -> UITextRange? {
        document.glyphs.first { $0.rect.contains(point) }.map { VGRTextRange($0.range) }
    }
}

// MARK: - Preview

#Preview("Page text selection") {
    ScrollView {
        VStack(alignment: .leading, spacing: .Margins.medium) {
            Text("Heading")
                .vgrSelectable("Heading")
                .font(.title2Bold)

            Text("Long press and drag the handles to select across several texts.")
                .vgrSelectable("Long press and drag the handles to select across several texts.")

            ForEach(["First item", "Second item"], id: \.self) { item in
                Text(item)
                    .vgrSelectable(item, copyPrefix: "• ")
            }
        }
        .padding(.Margins.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .vgrSelectableTextContainer()
    }
    .background(Color.Elevation.background)
}
