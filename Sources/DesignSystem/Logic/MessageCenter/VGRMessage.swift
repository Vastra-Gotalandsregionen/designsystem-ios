import Foundation

/// The kind of message shown in the message center. Decides the default icon and the category label.
public enum VGRMessageCategory: String, Codable, Sendable {
    /// Important information, such as threshold warnings
    case important
    /// News about the app
    case news
}

/// One message in the message center. The app builds its messages from its own sources (news, warnings)
/// and decides what happens when one is selected.
public struct VGRMessage: Identifiable, Hashable, Sendable {
    /// Stable id, used to store the read status, for example "news-1.9.5" or "warning-headache-2026-12-28"
    public let id: String
    public let category: VGRMessageCategory
    public let title: String
    public let text: String
    /// The date the message is listed under
    public let date: Date
    /// An image in the app's asset catalog. nil shows the default icon of the category
    public let iconName: String?

    public init(id: String,
                category: VGRMessageCategory,
                title: String,
                text: String,
                date: Date,
                iconName: String? = nil) {
        self.id = id
        self.category = category
        self.title = title
        self.text = text
        self.date = date
        self.iconName = iconName
    }
}
