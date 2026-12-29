import SwiftUI

/// Renders a single change page within the WhatsNew carousel.
/// Supports multiple element types: headlines, body text, images, and panel containers.
/// Migrated from migraine-ios `WhatsNewItemView`.
public struct VGRWhatsNewItemView: View {

    /// The change to render
    let change: VGRWhatsNewChange
    /// Shown under the first headline, for example when the news is opened from the message center
    var date: Date?

    /// A long Swedish date, for example "19 september 2022"
    static func dateText(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "sv_SE")))
    }

    private var firstHeadlineIndex: Int? {
        change.elements.firstIndex { $0.type == .h1 }
    }

    public var body: some View {
        ScrollView(.vertical) {
            VStack(spacing: 0) {
                ForEach(change.elements.indices, id: \.self) { index in
                    let element = change.elements[index]
                    switch element.type {
                        case .h1:
                            Text(element.attributedText)
                                .font(.title).bold()
                                .foregroundStyle(Color.Neutral.text)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityAddTraits(.isHeader)
                                .padding(.bottom, .Margins.small)
                                .accessibilityRespondsToUserInteraction()

                            if let date, index == firstHeadlineIndex {
                                Label(Self.dateText(date), systemImage: "calendar")
                                    .font(.footnote)
                                    .foregroundStyle(Color.Neutral.textVariant)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.bottom, .Margins.small)
                            }

                        case .subhead:
                            Text(element.attributedText)
                                .font(.headline).bold()
                                .lineSpacing(6)
                                .foregroundStyle(Color.Neutral.text)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.bottom, .Margins.xtraLarge)
                                .accessibilityAddTraits(.isStaticText)

                        case .image:
                            /// Declared dimensions are an upper bound: the image shrinks to the available
                            /// width on narrow screens instead of pushing the whole page off-screen.
                            if element.hasDimensions {
                                Image(element.url)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: element.widthValue, maxHeight: element.heightValue, alignment: .center)
                                    .accessibilityHidden(true)
                            } else {
                                Image(element.url)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .accessibilityHidden(true)
                            }

                        case .panel:
                            VStack(spacing: .Margins.xtraLarge) {
                                ForEach(element.elements.indices, id: \.self) { subElementIndex in
                                    let subElement = element.elements[subElementIndex]
                                    switch subElement.type {
                                        case .image:
                                            if subElement.hasDimensions {
                                                Image(subElement.url)
                                                    .resizable()
                                                    .scaledToFit()
                                                    .foregroundColor(.black)
                                                    .frame(maxWidth: subElement.widthValue, maxHeight: subElement.heightValue, alignment: .center)
                                                    .accessibilityHidden(true)
                                            } else {
                                                Image(subElement.url)
                                                    .resizable()
                                                    .scaledToFit()
                                                    .frame(maxWidth: .infinity, alignment: .center)
                                                    .accessibilityHidden(true)
                                            }
                                        default:
                                            Text(subElement.attributedText)
                                                .font(.body)
                                                .lineSpacing(6)
                                                .foregroundStyle(Color.Neutral.text)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                .accessibilityAddTraits(.isStaticText)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(element.paddingValue)
                            .background(Color.Elevation.elevation1)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .padding(.bottom, .Margins.medium)

                        default:
                            Text(element.attributedText)
                                .font(.body)
                                .lineSpacing(6)
                                .foregroundStyle(Color.Neutral.text)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.bottom, .Margins.xtraLarge)
                                .accessibilityAddTraits(.isStaticText)
                    }
                }

            }
            .padding(.Margins.medium)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .contain)
            .accessibilityTextContentType(.narrative)
            .accessibilityIdentifier("WhatsNewItem")
        }
        .scrollIndicators(.hidden)
        .frame(maxWidth: .infinity)
    }
}

#Preview("VGRWhatsNewItemView") {
    let elementsJSON = """
    [
        {
            "order": 1,
            "type": "h1",
            "text": "_Saknas_ läkemedlet?"
        },
        {
            "order": 2,
            "type": "subhead",
            "text": "Saknas ditt _läkemedel_ i listan över vanliga läkemedel?"
        },
        {
            "order": 3,
            "type": "body",
            "text": "Nu kan du **ange namn** på läkemedel som du själv lägger till. Du kan också **ändra namn** på läkemedel som du lagt till tidigare."
        }
    ]
    """

    let elementsData = Data(elementsJSON.utf8)
    let jsonDecoder = JSONDecoder()

    var elements: [VGRWhatsNewChangeElement] = []
    do {
        elements = try jsonDecoder.decode([VGRWhatsNewChangeElement].self, from: elementsData)
    } catch {
        print("Error: \(error.localizedDescription)")
    }

    let change = VGRWhatsNewChange(order: 1, template: "full", elements: elements)

    return ZStack(alignment: .top) {
        Rectangle()
            .frame(maxWidth: .infinity, maxHeight: 450)
            .foregroundStyle(Color.Primary.blueSurfaceMinimal)
            .clipShape(
                .rect(
                    topLeadingRadius: 0,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 80,
                    topTrailingRadius: 0
                )
            )
            .ignoresSafeArea()

        VGRWhatsNewItemView(change: change)
    }
}
