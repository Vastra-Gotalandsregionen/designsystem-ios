import SwiftUI

/// A scrollable screen-level container for stacking ``VGRSection`` views.
///
/// Owns the `ScrollView`, the design system background, and the vertical
/// rhythm between sections (`.Margins.xtraLarge` unless another `spacing`
/// is passed). Sections control their own
/// horizontal inset, so `VGRContainer` intentionally does not apply any
/// horizontal padding.
///
/// The keyboard is dismissed interactively as the user scrolls (it follows
/// the drag, the same as in Messages), so screens that place inputs
/// (e.g. ``VGRTextInput``, ``VGRTextArea``) inside a `VGRContainer` get
/// this behavior for free.
///
/// ### Usage
/// ```swift
/// VGRContainer {
///     VGRSection(header: "Today") {
///         VGRList {
///             VGRListRow(title: "Morning")
///             VGRListRow(title: "Evening")
///         }
///     }
///     VGRSection(header: "Stats", inset: false) {
///         ChartView()
///     }
/// }
///
/// // Tighter rhythm for a compact screen
/// VGRContainer(spacing: .Margins.medium) {
///     VGRSection { … }
///     VGRSection { … }
/// }
/// ```
public struct VGRContainer<Content: View>: View {

    private let spacing: CGFloat
    private let content: Content

    /// Creates a container that stacks its children vertically in a `ScrollView`.
    /// - Parameters:
    ///   - spacing: The vertical distance between the stacked children.
    ///     Defaults to `.Margins.xtraLarge`.
    ///   - content: A view builder that produces the stacked children,
    ///     typically ``VGRSection`` views.
    public init(spacing: CGFloat = .Margins.xtraLarge,
                @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: spacing) {
                content
            }
        }
        .dismissesKeyboardOnScroll()
        .maxLeading()
        .background(Color.Elevation.background)
        .foregroundStyle(Color.Neutral.text)
    }
}

#Preview {
    NavigationStack {
        VGRContainer {
            VGRSection(header: "Today") {
                VGRList {
                    VGRListRow(title: "Morning", subtitle: "08:00")
                    VGRListRow(title: "Evening", subtitle: "20:00")
                }
            }

            VGRSection(header: "This week",
                       footer: "Times are shown in your current time zone.") {
                VGRList {
                    VGRListRow(title: "Monday")
                    VGRListRow(title: "Wednesday")
                    VGRListRow(title: "Friday")
                }
            }

            VGRSection {
                VGRList(showBorder: true) {
                    VGRListRow(title: "Headerless section")
                }
            }
        }
        .navigationTitle("VGRContainer")
        .navigationBarTitleDisplayMode(.inline)
    }
}
