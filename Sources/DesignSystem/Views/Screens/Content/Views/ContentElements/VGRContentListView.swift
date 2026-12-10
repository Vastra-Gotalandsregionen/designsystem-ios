import SwiftUI

struct VGRContentListView: View {
    /// How the items of the list are marked.
    enum Style {
        /// A round bullet in front of every item.
        case bulleted
        /// The item's number, starting at 1.
        case ordered
        /// The emoji or SF Symbol from the element's `symbols`. Items without a usable symbol
        /// fall back to the bullet.
        case symbols
    }

    /// What is drawn in front of one item.
    enum Marker: Equatable {
        case bullet
        case number(Int)
        /// An SF Symbol, by name.
        case systemImage(String)
        /// Anything else, shown as text. In practice an emoji.
        case text(String)

        /// What is put in front of the item when the user copies it.
        var copyPrefix: String {
            switch self {
            case .text(let symbol): return "\(symbol) "
            case .bullet, .number, .systemImage: return "• "
            }
        }
    }

    let element: VGRContentElement

    /// Optional property that selects how the items are marked. Defaults to a bulleted list.
    var style: Style = .bulleted

    private var isBulleted: Bool { style == .bulleted }

    @ScaledMetric private var bulletSize: CGFloat = 8
    @ScaledMetric private var hSpacingNumber: CGFloat = 8
    @ScaledMetric private var hSpacingBullet: CGFloat = 16
    @ScaledMetric private var vSpacing: CGFloat = 16

    var body: some View {
        Grid(horizontalSpacing: isBulleted ? hSpacingBullet : hSpacingNumber, verticalSpacing: vSpacing) {
            ForEach(Array(element.list.enumerated()), id: \.offset) { index, listItem in
                let marker = Self.marker(for: element, at: index, style: style)

                GridRow(alignment: .firstTextBaseline) {
                    switch marker {
                    case .number(let number):
                        Text("\(number).")
                            .font(.body)
                    case .systemImage(let name):
                        Image(systemName: name)
                            .font(.body)
                            .accessibilityHidden(true)
                    case .text(let symbol):
                        Text(symbol)
                            .font(.body)
                    case .bullet:
                        Image(systemName: "circle.fill")
                            .resizable()
                            .frame(width: bulletSize, height: bulletSize)
                            .padding(.leading, isBulleted ? 12 : 0)
                            .padding(.bottom, 2)
                            .accessibilityHidden(true)
                    }

                    Text(listItem)
                        .vgrSelectable(listItem, copyPrefix: marker.copyPrefix)
                        .font(Font.body.leading(.standard))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityTextContentType(.narrative)
                }
                .foregroundColor(Color.Neutral.text)
            }
        }
        .padding(.horizontal, VGRSpacing.horizontal)
        .padding(.bottom, VGRSpacing.verticalXLarge)
    }

    /// Decides what marks the item at `index`. A symbol that names an SF Symbol is drawn as
    /// one; any other symbol is shown as text.
    static func marker(for element: VGRContentElement, at index: Int, style: Style) -> Marker {
        switch style {
        case .bulleted:
            return .bullet
        case .ordered:
            return .number(index + 1)
        case .symbols:
            guard let symbol = element.listSymbol(at: index) else { return .bullet }
            return UIImage(systemName: symbol) != nil ? .systemImage(symbol) : .text(symbol)
        }
    }
}

#Preview {
    let previewList: [String] = [
        "First list item with some text",
        "Second list item that might be longer and even possibly stretch to the line below",
        "Third list item",
        "Fourth item to show multiple entries",
        "Fifth item for extended preview",
        "Sixth item to increase list length",
        "Seventh item with some additional wording",
        "Eighth item in the preview list",
        "Ninth item to verify scrolling",
        "Tenth item nearing the end",
        "Eleventh and final preview item"
    ]

    NavigationStack {
        ScrollView {
            VStack(spacing: 32) {
                Text("In **.list** state")
                    .frame(maxWidth: .infinity, alignment: .center)

                VGRContentListView(
                    element: VGRContentElement(
                        type: .list,
                        list: previewList,
                    )
                )
            }

            VStack(spacing: 32) {
                Text("In **.ordered** state")
                    .frame(maxWidth: .infinity, alignment: .center)

                VGRContentListView(
                    element: VGRContentElement(
                        type: .ordered,
                        list: previewList,
                    ),
                    style: .ordered
                )
            }

            VStack(spacing: 32) {
                Text("In **.symbolList** state, one emoji per item")
                    .frame(maxWidth: .infinity, alignment: .center)

                VGRContentListView(
                    element: VGRContentElement(
                        type: .symbolList,
                        list: Array(previewList.prefix(4)),
                        symbols: ["✅", "❌", "💧", "🌙"]
                    ),
                    style: .symbols
                )
            }

            VStack(spacing: 32) {
                Text("In **.symbolList** state, one SF Symbol for all")
                    .frame(maxWidth: .infinity, alignment: .center)

                VGRContentListView(
                    element: VGRContentElement(
                        type: .symbolList,
                        list: Array(previewList.prefix(4)),
                        symbols: ["checkmark.circle.fill"]
                    ),
                    style: .symbols
                )
            }
        }
        .navigationTitle("List")
        .navigationBarTitleDisplayMode(.inline)
    }
}
