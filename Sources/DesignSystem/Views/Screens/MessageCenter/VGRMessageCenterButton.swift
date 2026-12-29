import SwiftUI

/// Toolbar button that opens the message center, with the number of unread messages as a badge.
///
/// ### Usage
/// ```swift
/// ToolbarItem(placement: .topBarTrailing) {
///     VGRMessageCenterButton(unreadCount: vm.unreadMessageCount) { isMessageCenterPresented = true }
/// }
/// ```
public struct VGRMessageCenterButton: View {
    let unreadCount: Int
    let action: () -> Void

    @ScaledMetric private var badgeSize: CGFloat = 16

    public init(unreadCount: Int, action: @escaping () -> Void) {
        self.unreadCount = unreadCount
        self.action = action
    }

    /// What VoiceOver reads, for example "Meddelanden, 2 olästa"
    static func accessibilityLabel(unreadCount: Int) -> String {
        guard unreadCount > 0 else { return "message_center.button.a11y".localizedBundle }
        return "message_center.button.a11y_unread".localizedBundleFormat(arguments: unreadCount)
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: "text.bubble.fill")
                .foregroundStyle(Color.Primary.action)
                .overlay(alignment: .topTrailing) {
                    if unreadCount > 0 {
                        badge
                    }
                }
        }
        .accessibilityLabel(Self.accessibilityLabel(unreadCount: unreadCount))
    }

    private var badge: some View {
        Text(unreadCount > 9 ? "9+" : "\(unreadCount)")
            .font(.caption2.weight(.bold))
            .foregroundStyle(Color.Neutral.textInverted)
            .padding(.horizontal, 4)
            .frame(minWidth: badgeSize, minHeight: badgeSize)
            .background(Color.Status.errorText)
            .clipShape(Capsule())
            .offset(x: badgeSize / 2, y: -badgeSize / 2)
    }
}

#Preview("VGRMessageCenterButton") {
    NavigationStack {
        Text("Hemvyn")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    VGRMessageCenterButton(unreadCount: 1) {}
                }
                ToolbarItem(placement: .topBarTrailing) {
                    VGRMessageCenterButton(unreadCount: 12) {}
                }
                ToolbarItem(placement: .topBarLeading) {
                    VGRMessageCenterButton(unreadCount: 0) {}
                }
            }
    }
}
