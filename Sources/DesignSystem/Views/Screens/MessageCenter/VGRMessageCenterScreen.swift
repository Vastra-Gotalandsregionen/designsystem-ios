import SwiftUI

/// The message center: news and important messages by month, newest first, with unread messages marked.
/// Present it as a sheet. The app decides what opening a message shows, in `onSelect`.
///
/// ### Usage
/// ```swift
/// .sheet(isPresented: $isMessageCenterPresented) {
///     VGRMessageCenterScreen(viewModel: VGRMessageCenterViewModel(messages: messages, readStore: readStore),
///                            onSelect: { message in open(message) },
///                            onClose: { isMessageCenterPresented = false })
/// }
/// ```
public struct VGRMessageCenterScreen: View {
    @State private var viewModel: VGRMessageCenterViewModel
    let onSelect: (VGRMessage) -> Void
    let onClose: () -> Void

    public init(viewModel: VGRMessageCenterViewModel,
                onSelect: @escaping (VGRMessage) -> Void,
                onClose: @escaping () -> Void) {
        self._viewModel = State(initialValue: viewModel)
        self.onSelect = onSelect
        self.onClose = onClose
    }

    public var body: some View {
        NavigationStack {
            VGRContainer {
                VGRSection {
                    Text("message_center.intro".localizedBundle)
                        .font(.bodyRegular)
                        .foregroundStyle(Color.Neutral.text)
                        .maxLeading()
                }

                if viewModel.sections.isEmpty {
                    VGRSection {
                        Text("message_center.empty".localizedBundle)
                            .font(.bodyRegular)
                            .foregroundStyle(Color.Neutral.textVariant)
                            .maxLeading()
                    }
                }

                ForEach(viewModel.sections) { section in
                    VGRSection(header: section.title) {
                        VStack(spacing: .Margins.small) {
                            ForEach(section.messages) { message in
                                VGRMessageRow(message: message, isRead: viewModel.isRead(message)) {
                                    viewModel.select(message)
                                    onSelect(message)
                                }
                                .background(Color.Elevation.elevation1)
                                .clipShape(RoundedRectangle(cornerRadius: .Radius.mainRadius))
                            }
                        }
                    }
                }
            }
            .navigationTitle("message_center.title".localizedBundle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    VGRDoneButton(dismissAction: onClose)
                }
            }
        }
    }
}

#Preview("Meddelanden") {
    let calendar = Calendar.current
    let now = Date.now
    let lastYear = calendar.date(byAdding: .month, value: -13, to: now) ?? now
    let messages = [
        VGRMessage(id: "news-1", category: .news, title: "Nyhet",
                   text: "Aquipta, Treo tablett och Rimegepant har lagts till i appen.", date: now),
        VGRMessage(id: "warning-1", category: .important, title: "Akuta läkemedel",
                   text: "Du har lagt in att du har tagit akuta läkemedel fler dagar än rekommenderat.", date: now),
        VGRMessage(id: "news-2", category: .news, title: "Ljust eller mörkt",
                   text: "Nu kan du välja om appen ska visas i ljust eller mörkt läge.", date: lastYear)
    ]
    let store = VGRMessageReadStore(storage: VGRInMemoryMessageStorage(), key: "preview")
    store.markRead("news-2")
    return VGRMessageCenterScreen(viewModel: VGRMessageCenterViewModel(messages: messages, readStore: store),
                                  onSelect: { print("selected \($0.id)") },
                                  onClose: {})
}

#Preview("Tomt") {
    VGRMessageCenterScreen(viewModel: VGRMessageCenterViewModel(messages: [],
                                                                readStore: VGRMessageReadStore(
                                                                    storage: VGRInMemoryMessageStorage(),
                                                                    key: "preview")),
                           onSelect: { _ in },
                           onClose: {})
}
