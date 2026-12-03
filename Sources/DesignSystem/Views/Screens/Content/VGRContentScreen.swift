import SwiftUI

/// A comprehensive article display screen that renders various article elements in a scrollable view.
///
/// `VGRContentScreen` provides a full-screen article reading experience with navigation controls,
/// accessibility features, and support for various article element types including text, images,
/// headings, links, and lists.
///
/// ## Features
/// - Dynamic navigation title based on article type
/// - Scrollable content with keyboard focus management
/// - Accessibility support with proper element grouping
/// - Toolbar with close button functionality
/// - Support for modal dismissal
///
/// ## Usage
/// ```swift
/// let content = VGRContent(...)
/// VGRContentScreen(content: content) {
///     // Handle dismissal
/// }
/// ```
///
/// ## Content Element Support
/// The screen automatically renders different element types through `VGRContentElementView`:
/// - `.image` - Article images with proper aspect ratio
/// - `.heading` - Date and read time metadata
/// - `.h1`, `.h2`, `.h3` - Title headers with varying typography
/// - `.subhead`, `.body` - Text content with appropriate styling
/// - `.link` - External links with system icons
/// - `.internalLink` - Navigation to other articles
/// - `.list` - Bulleted list items
/// - `.video`, `.internalVideoSelectorLink` - Placeholder for future video support
///
/// ## Link Failure Notifications
/// External links (`.link` elements, and `.link` items inside `.linkGroup`) are opened
/// programmatically via `UIApplication`. When a link cannot be opened, a notification is
/// posted through `NotificationCenter.default` with the failing `URL` as `object`,
/// allowing consuming apps to observe and track failures (e.g. with analytics):
/// - `Notification.Name.contentLinkNotSupported` - the OS has no way of opening the URL
///   (`canOpenURL` returned false, e.g. no app handles the scheme)
/// - `Notification.Name.contentLinkOpenFailed` - the OS attempted but failed to open the URL
///
/// ```swift
/// NotificationCenter.default.addObserver(forName: .contentLinkOpenFailed,
///                                        object: nil,
///                                        queue: .main) { note in
///     guard let url = note.object as? URL else { return }
///     // Track the failed link open
/// }
/// ```
///
/// Or observe from SwiftUI using `.onReceive`:
///
/// ```swift
/// VGRContentScreen(content: content)
///     .onReceive(NotificationCenter.default.publisher(for: .contentLinkOpenFailed)) { note in
///         guard let url = note.object as? URL else { return }
///         // Track the failed link open
///     }
///     .onReceive(NotificationCenter.default.publisher(for: .contentLinkNotSupported)) { note in
///         guard let url = note.object as? URL else { return }
///         // Track the unsupported link
///     }
/// ```
///
/// ## Accessibility
/// - Navigation title announced by screen readers
/// - Proper focus management for keyboard navigation
/// - Article content grouped for logical navigation
/// - Close button accessible via toolbar
///
/// ## Navigation
/// - Inline navigation bar with dynamic title
/// - Close button in trailing toolbar position
/// - Automatic focus management to prevent keyboard issues
public struct VGRContentScreen<CustomView : View> : View {
    @Environment(\.dismiss) private var dismiss

    /// The article data to display, containing all elements and metadata
    let content: VGRContent

    var title: String = ""

    /// Optional custom dismissal action. If provided, this action will be called when the close button is tapped.
    /// If not provided, the default environment dismiss action will be used.
    var dismissAction: (() -> Void)? = nil

    /// Optional callback when feedback is submitted (for threshold articles with feedback elements)
    var onFeedbackSubmitted: ((VGRFeedbackResult) -> Void)? = nil

    /// Optional callback when a video is selected in a video selector element, passes the
    /// `.video` element. When nil, the video selector presents the player itself.
    var onVideoSelected: ((VGRVideo) -> Void)? = nil

    /// Optional callback when an action callout button is tapped, passes the actionId
    var onActionCallout: ((String) -> Void)? = nil

    /// Optional custom view passed to each `VGRContentElementView` for rendering `.custom` elements
    var customElementView: (VGRContentElement) -> CustomView

    /// Initialize the article screen with the given article and optional dismiss action.
    /// - Parameters:
    ///   - title: Passed to the navigationTitle for the screen
    ///   - content: The `VGRContent` instance containing all content to display
    ///   - dismissAction: Optional closure to execute when the screen is dismissed
    ///   - onFeedbackSubmitted: Optional callback when feedback is submitted
    ///   - onActionCallout: Optional callback when an action callout button is tapped
    ///   - onVideoSelected: Optional callback when a video is selected in a video selector
    ///     element. Pass nil to let the selector present the player itself.
    ///   - customElementView: Optional custom view rendered for `.custom` content elements
    public init(
        title: String = "",
        content: VGRContent,
        dismissAction: (() -> Void)? = nil,
        onFeedbackSubmitted: ((VGRFeedbackResult) -> Void)? = nil,
        onActionCallout: ((String) -> Void)? = nil,
        onVideoSelected: ((VGRVideo) -> Void)? = nil
    ) where CustomView == EmptyView {
        self.title = title
        self.content = content
        self.dismissAction = dismissAction
        self.onFeedbackSubmitted = onFeedbackSubmitted
        self.onActionCallout = onActionCallout
        self.onVideoSelected = onVideoSelected
        self.customElementView = { _ in EmptyView() }
    }

    /// Init with custom element view
    public init(
        title: String = "",
        content: VGRContent,
        dismissAction: (() -> Void)? = nil,
        onFeedbackSubmitted: ((VGRFeedbackResult) -> Void)? = nil,
        onActionCallout: ((String) -> Void)? = nil,
        onVideoSelected: ((VGRVideo) -> Void)? = nil,
        @ViewBuilder customElementView: @escaping (VGRContentElement) -> CustomView
    ) {
        self.title = title
        self.content = content
        self.dismissAction = dismissAction
        self.onFeedbackSubmitted = onFeedbackSubmitted
        self.onActionCallout = onActionCallout
        self.onVideoSelected = onVideoSelected
        self.customElementView = customElementView
    }

    /// Focus state for managing keyboard navigation within the scroll view
    @FocusState private var focusedField: Field?

    /// Enumeration of focusable fields within the article screen
    private enum Field: Hashable {
        case scrollView
    }

    /// Computed navigation title based on the article type and content.
    /// Returns the article title for standard articles, or a localized type-specific title for other content types.
    var navigationTitle: String {
        if !title.isEmpty {
            return title
        } else {
            return content.type == .article ? content.title : "content.type.\(content.type).title".localizedBundle
        }
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(content.elements.enumerated()), id: \.offset) { index, element in
                    VGRContentElementView(
                        element: element,
                        articleId: content.id,
                        dismissAction: dismissAction,
                        onFeedbackSubmitted: onFeedbackSubmitted,
                        onActionCallout: onActionCallout,
                        onVideoSelected: onVideoSelected,
                        customElementView: { _ in  customElementView(element) }
                    )
                }
            }
            .accessibilityElement(children: .contain)
        }
        .navigationDestination(for: WebViewTarget.self, destination: { target in
            /// This destination is used to open links in the in-app web browser
            WebView(urlString: target.url)
                .navigationTitle(target.title)
                .navigationBarTitleDisplayMode(.inline)
        })
        .background(Color.Elevation.background)
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(navigationTitle)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                ShareLink(item: shareText)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                VGRCloseButton(dismissAction: dismissAction)
            }
        }
    }

    private var shareText: String {
        content.elements.compactMap { element -> String? in
            switch element.type {
            case .h1, .h2, .h3, .subhead, .body, .footnote:
                return element.text
            case .list:
                return element.list.map { "• \($0)" }.joined(separator: "\n")
            case .ordered:
                return element.list.enumerated()
                    .map { "\($0.offset + 1). \($0.element)" }
                    .joined(separator: "\n")
            case .link, .webviewLink:
                return "\(element.text): \(element.url)"
            default:
                return nil
            }
        }
        .filter { !$0.isEmpty }
        .joined(separator: "\n\n")
    }
}

#Preview {
    @Previewable @State var selectedContent: VGRContent? = nil

    let articles = VGRContent.randomMultiple(count: 10)
    let sizes = (0..<10).map { _ in VGRCardSizeClass.allCases.randomElement()! }

    NavigationStack {
        ScrollView {
            VStack(spacing: 16) {
                ForEach(Array(articles.enumerated()), id: \.offset) { index, article in
                    VGRCardButton(
                        sizeClass: sizes[index],
                        title: article.title,
                        subtitle: article.subtitle,
                        imageUrl: article.imageUrl,
                        isNew: article.isNew
                    ) {
                        selectedContent = article
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .background(Color.Elevation.background)
        .navigationTitle("VGRContentScreen")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedContent) { article in
            NavigationStack {
                VGRContentScreen(
                    title: "My custom title",
                    content: article,
                    dismissAction: {
                    selectedContent = nil
                }, customElementView: { element in
                    if element.customId == "red" {
                        Text("RED: \(element.text)")
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.Margins.medium)
                            .background(.red)
                            .foregroundStyle(.white)
                            .font(.bodyBold)
                            .padding(.bottom, .Margins.xtraLarge)
                    }

                    if element.customId == "green" {
                        Text("GREEN: \(element.text)")
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.Margins.medium)
                            .background(.green)
                            .foregroundStyle(.white)
                            .font(.bodyBold)
                            .padding(.bottom, .Margins.xtraLarge)
                    }

                    if element.customId == "blue" {
                        Text("BLUE: \(element.text)")
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.Margins.medium)
                            .background(.blue)
                            .foregroundStyle(.white)
                            .font(.bodyBold)
                            .padding(.bottom, .Margins.xtraLarge)
                    }

                })
            }
        }
    }
}

