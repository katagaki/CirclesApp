import SwiftUI

struct CircleLocationEditor: View {
    let location: CircleLocation
    let cut: UIImage?
    let canEditDate: Bool

    @State private var date: Date
    @State private var entry = ""
    @State private var message = ""
    @State private var artwork: (options: Options, image: UIImage?)?
    @FocusState private var editing: Field?

    private enum Field {
        case message, handle
    }

    init(location: CircleLocation, cut: UIImage?, canEditDate: Bool) {
        self.location = location
        self.cut = cut
        self.canEditDate = canEditDate
        _date = State(initialValue: location.date)
    }

    private var handle: String? {
        location.handle ?? CircleLocation.xHandle(entry)
    }

    private var invalid: Bool {
        handle == nil && !entry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private struct Options: Equatable {
        let date: Date
        let handle: String?
        let message: String
    }

    var body: some View {
        let options = Options(date: date, handle: handle, message: CircleLocation.headline(message))
        Form {
            if let image = artwork?.image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .accessibilityLabel(Text(verbatim: accessibilityDescription(for: options)))
                    .listRowInsets(EdgeInsets())
            } else if artwork == nil {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .aspectRatio(4 / 3, contentMode: .fit)
            } else {
                Text("Location.RenderError")
            }
            details
            if let image = artwork?.image {
                shareButton(image: image)
                    .disabled(invalid || artwork?.options != options)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
        }
        .contentMargins(.top, 20, for: .scrollContent)
        .listSectionSpacing(20)
        .scrollDismissesKeyboard(.interactively)
        .frame(maxWidth: 760)
        .frame(maxWidth: .infinity)
        .background(Color(uiColor: .systemGroupedBackground))
        .task(id: options) {
            if editing != nil { try? await Task.sleep(for: .milliseconds(140)) }
            guard !Task.isCancelled else { return }
            let poster = CircleLocationArtwork(
                location: location, date: options.date, handle: options.handle, cut: cut, message: options.message
            )
            artwork = (options, poster.image())
        }
    }

    private var details: some View {
        Section {
            HStack {
                Text("Location.Message")
                    .layoutPriority(1)
                    .accessibilityHidden(true)
                TextField("Location.Title", text: $message)
                    .accessibilityLabel("Location.Message")
                    .multilineTextAlignment(.trailing)
                    .focused($editing, equals: .message)
                    .submitLabel(.done)
                    .onSubmit { editing = nil }
                if !message.isEmpty {
                    Button("Location.Message.Clear", systemImage: "xmark.circle.fill") {
                        message = ""
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
            }
            if canEditDate {
                SwiftUI.DatePicker("CustomEvents.Gallery.Date", selection: $date, displayedComponents: .date)
                    .environment(\.timeZone, CircleLocation.timeZone)
            }
            LabeledContent("Location.Handle") {
                if let name = location.handle {
                    Text(verbatim: "@\(name)")
                        .textSelection(.enabled)
                } else {
                    TextField("Location.Handle.Optional", text: $entry)
                        .multilineTextAlignment(.trailing)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.asciiCapable)
                        .focused($editing, equals: .handle)
                        .submitLabel(.done)
                        .onSubmit { editing = nil }
                        .onChange(of: editing) { previous, _ in
                            if previous == .handle, let handle { entry = "@\(handle)" }
                        }
                }
            }
        } footer: {
            if invalid {
                Text("Location.Handle.Invalid")
                    .foregroundStyle(.red)
            }
        }
    }

    private func accessibilityDescription(for options: Options) -> String {
        let circle = location.circle
        return [
            options.message, circle.name, location.dayLabel(on: options.date), location.hall,
            circle.spaceName, options.handle.map { "@\($0)" }
        ].compactMap { $0 }.joined(separator: ", ")
    }

    private func shareButton(image: UIImage) -> some View {
        ShareLink(
            item: CircleLocationImage(image: image),
            preview: SharePreview(Text(verbatim: location.circle.name), image: Image(uiImage: image))
        ) {
            Label("Location.Share", systemImage: "square.and.arrow.up")
                .labelStyle(.titleAndIcon)
                .foregroundStyle(.white)
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        .tint(CircleLocationArtwork.blue)
        .buttonStyle(.glassProminent)
        .controlSize(.large)
    }
}
