import SwiftUI
import PhotosUI

struct ToolbarPanelView: View {
    var editor: EditorState
    var transitionNamespace: Namespace.ID
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var overlayPickerItem: PhotosPickerItem?
    @State private var showPhotoPicker: Bool = false
    @State private var imageLoadFailed: Bool = false

    private let buttonSize: CGFloat = 52

    private var useInspector: Bool { horizontalSizeClass == .regular }

    var body: some View {
        HStack(spacing: 16) {
            if !useInspector {
                Button {
                    editor.toggle(.layers)
                } label: {
                    Image(systemName: "square.3.layers.3d")

                        .frame(width: buttonSize, height: buttonSize)
                }
                .glassEffect(.regular.interactive(), in: .circle)
                .matchedTransitionSource(id: "layerManager", in: transitionNamespace)
            }

            Spacer()

            addMenu
        }
        .imageScale(.large)
        .tint(.primary)
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
    }

    private var addMenu: some View {
        Menu {
            Button {
                showPhotoPicker = true
            } label: {
                Label(String(localized: "Cuts.Toolbar.Add.Image"), systemImage: "photo.stack")
            }
            Button {
                _ = editor.addTextElement()
            } label: {
                Label(String(localized: "Cuts.Toolbar.Add.Text"), systemImage: "textformat")
            }
            Menu {
                ForEach(ShapeKind.allCases) { kind in
                    Button {
                        _ = editor.addShapeElement(kind)
                    } label: {
                        Label(kind.localizedName, systemImage: kind.systemImage)
                    }
                }
            } label: {
                Label(String(localized: "Cuts.Toolbar.Add.Shape"), systemImage: "square.on.circle")
            }
            Button {
                editor.showSquiggleEditor = true
            } label: {
                Label(String(localized: "Cuts.Toolbar.Add.Squiggle"), systemImage: "scribble.variable")
            }
        } label: {
            Image(systemName: "plus")
                .tint(.primary)
                .frame(width: buttonSize, height: buttonSize)
        }
        .glassEffect(.regular.tint(.accentColor).interactive(), in: .circle)
        .photosPicker(isPresented: $showPhotoPicker, selection: $overlayPickerItem, matching: .images)
        .onChange(of: overlayPickerItem) { _, item in
            Task { await loadOverlayImage(item: item) }
        }
        .alert("Cuts.Image.LoadFailed", isPresented: $imageLoadFailed) {
            Button(role: .close) {}
        } message: {
            Text("Cuts.Image.LoadFailed.Message")
        }
    }

    private func loadOverlayImage(item: PhotosPickerItem?) async {
        guard let item else { return }
        defer { overlayPickerItem = nil }
        do {
            await editor.addOverlayImage(try await item.loadImage())
        } catch {
            imageLoadFailed = true
        }
    }
}
