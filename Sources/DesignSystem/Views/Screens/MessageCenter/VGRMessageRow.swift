import SwiftUI

/// One row in the message center: category icon, title, text, "Oläst" when the message is unread, and a chevron.
struct VGRMessageRow: View {
    let message: VGRMessage
    let isRead: Bool
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric private var iconSize: CGFloat = 28
    @ScaledMetric private var symbolSize: CGFloat = 14

    private var categoryLabel: String {
        "message_center.category.\(message.category.rawValue)".localizedBundle
    }

    private var unreadLabel: String {
        "message_center.unread".localizedBundle
    }

    private var accessibilityText: String {
        [message.title, message.text, isRead ? nil : unreadLabel]
            .compactMap { $0 }
            .joined(separator: ", ")
    }

    /// At accessibility text sizes the row stacks vertically, so the title is not broken letter by letter
    private var isStacked: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    var body: some View {
        let rowLayout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: .Margins.small))
            : AnyLayout(HStackLayout(alignment: .center, spacing: .Margins.small))
        let titleLayout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: .Margins.xtraSmall))
            : AnyLayout(HStackLayout(spacing: .Margins.xtraSmall))

        Button(action: action) {
            rowLayout {
                icon
                VStack(alignment: .leading, spacing: .Margins.xtraSmall) {
                    titleLayout {
                        Text(message.title)
                            .font(.bodySemibold)
                        if !isRead {
                            unreadTag
                        }
                    }
                    Text(message.text)
                        .font(.subheadline)
                        .multilineTextAlignment(.leading)
                }
                .foregroundStyle(Color.Neutral.text)
                .maxLeading()

                if !isStacked {
                    Image(systemName: "chevron.right")
                        .font(.footnoteSemibold)
                        .foregroundStyle(Color.Primary.action)
                }
            }
            .padding(.Margins.medium)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint(categoryLabel)
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder
    private var icon: some View {
        Group {
            if let iconName = message.iconName {
                Image(iconName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: symbolSize, height: symbolSize)
            } else {
                Image(systemName: message.category == .important ? "exclamationmark" : "doc.text.fill")
                    .font(.footnoteSemibold)
            }
        }
        .foregroundStyle(Color.Neutral.text)
        .frame(width: iconSize, height: iconSize)
        .background(message.category == .important ? Color.Status.errorSurface : Color.Primary.blueSurfaceMinimal)
        .clipShape(RoundedRectangle(cornerRadius: .Radius.smallSchema))
        .accessibilityHidden(true)
    }

    private var unreadTag: some View {
        Text(unreadLabel)
            .font(.caption)
            .foregroundStyle(Color.Neutral.text)
            .padding(.horizontal, .Margins.xtraSmall)
            .padding(.vertical, 2)
            .background(Color.Neutral.surfaceDisabled)
            .clipShape(Capsule())
    }
}

#Preview("VGRMessageRow") {
    let news = VGRMessage(id: "news-1", category: .news, title: "Nyhet",
                          text: "Aquipta, Treo tablett och Rimegepant har lagts till i appen.", date: .now)
    let warning = VGRMessage(id: "warning-1", category: .important, title: "Huvudvärk",
                             text: "Du verkar haft svår smärta eller hindrats av huvudvärk 9 dagar eller mer.",
                             date: .now)
    VGRContainer {
        VGRSection {
            VStack(spacing: .Margins.small) {
                VGRMessageRow(message: news, isRead: false) {}
                    .background(Color.Elevation.elevation1)
                VGRMessageRow(message: warning, isRead: true) {}
                    .background(Color.Elevation.elevation1)
            }
        }
    }
}
