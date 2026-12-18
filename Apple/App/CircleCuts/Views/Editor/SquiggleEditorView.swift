import SwiftUI
import PencilKit

struct SquiggleEditorView: View {
    var editor: EditorState
    @Environment(\.dismiss) private var dismiss

    @Environment(\.displayScale) private var displayScale
    @State private var canUndo = false
    @State private var canRedo = false
    @State private var canvasView = PKCanvasView()
    @State private var activeTool: SquiggleTool = .pencil
    @State private var strokeColor: Color = .black
    @State private var strokeWidth: CGFloat = 3.0
    @State private var hasStrokes: Bool = false
    @State private var backgroundSnapshot: UIImage?

    enum SquiggleTool {
        case pencil
        case eraser
    }

    var body: some View {
        NavigationStack {
            ZStack {
                // Background: snapshot of the current canvas
                if let snapshot = backgroundSnapshot {
                    Image(uiImage: snapshot)
                        .resizable()
                        .scaledToFit()
                        .opacity(0.3)
                        .allowsHitTesting(false)
                }

                SquiggleCanvasRepresentable(
                    canvasView: $canvasView,
                    activeTool: $activeTool,
                    strokeColor: $strokeColor,
                    strokeWidth: $strokeWidth,
                    onDrawingChanged: updateDrawingState,
                    canvasSize: editor.document.template.canvasSize
                )
            }
            .ignoresSafeArea(.container, edges: .bottom)
            .task {
                let document = editor.document
                backgroundSnapshot = await Task.detached(priority: .userInitiated) {
                    CircleCutRenderer().renderCanvas(document: document)
                }.value
            }
            .navigationTitle(String(localized: "Cuts.Squiggle.Title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarRole(.navigationStack)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button(role: .cancel) { dismiss() }

                    Button {
                        canvasView.undoManager?.undo()
                        updateDrawingState()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .disabled(!canUndo)

                    Button {
                        canvasView.undoManager?.redo()
                        updateDrawingState()
                    } label: {
                        Image(systemName: "arrow.uturn.forward")
                    }
                    .disabled(!canRedo)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        confirmDrawing()
                    }
                    .disabled(!hasStrokes)
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    toolSelector
                }
            }
        }
    }

    private var toolSelector: some View {
        HStack(spacing: 20) {
            Spacer(minLength: 0)
            // Pencil
            Button {
                activeTool = .pencil
            } label: {
                Image(systemName: "pencil.tip")
                    .font(.title2)
                    .foregroundStyle(activeTool == .pencil ? Color.accentColor : .secondary)
            }

            // Eraser
            Button {
                activeTool = .eraser
            } label: {
                Image(systemName: "eraser")
                    .font(.title2)
                    .foregroundStyle(activeTool == .eraser ? Color.accentColor : .secondary)
            }

            Divider().frame(height: 24)

            // Stroke color
            ColorPicker("", selection: $strokeColor, supportsOpacity: true)
                .labelsHidden()

            Divider().frame(height: 24)

            // Stroke width
            HStack(spacing: 8) {
                Image(systemName: "lineweight")
                    .foregroundStyle(.secondary)
                Slider(value: $strokeWidth, in: 1...20, step: 0.5)
                    .frame(width: 100)
            }

            Spacer(minLength: 0)
        }
    }

    private func updateDrawingState() {
        hasStrokes = !canvasView.drawing.strokes.isEmpty
        canUndo = canvasView.undoManager?.canUndo ?? false
        canRedo = canvasView.undoManager?.canRedo ?? false
    }

    private func confirmDrawing() {
        let drawing = canvasView.drawing
        guard !drawing.strokes.isEmpty else { return }

        let bounds = drawing.bounds
        let lightTraits = UITraitCollection(userInterfaceStyle: .light)
        var image: UIImage!
        lightTraits.performAsCurrent {
            image = drawing.image(from: bounds, scale: displayScale)
        }
        guard let image else { return }
        Task {
            await editor.addOverlayImage(image)
            dismiss()
        }
    }
}

struct SquiggleCanvasRepresentable: UIViewRepresentable {
    @Binding var canvasView: PKCanvasView
    @Binding var activeTool: SquiggleEditorView.SquiggleTool
    @Binding var strokeColor: Color
    @Binding var strokeWidth: CGFloat
    let onDrawingChanged: () -> Void
    let canvasSize: CGSize

    func makeCoordinator() -> Coordinator {
        Coordinator(onDrawingChanged: onDrawingChanged)
    }

    func makeUIView(context: Context) -> PKCanvasView {
        canvasView.overrideUserInterfaceStyle = .light
        canvasView.backgroundColor = .clear
        canvasView.isOpaque = false
        canvasView.drawingPolicy = .anyInput
        canvasView.contentSize = canvasSize
        canvasView.minimumZoomScale = 0.5
        canvasView.maximumZoomScale = 4.0
        canvasView.tool = makeTool()
        canvasView.delegate = context.coordinator
        return canvasView
    }

    func updateUIView(_ uiView: PKCanvasView, context: Context) {
        uiView.tool = makeTool()
    }

    private func makeTool() -> PKTool {
        switch activeTool {
        case .pencil:
            let lightTraits = UITraitCollection(userInterfaceStyle: .light)
            let resolvedColor = UIColor(strokeColor).resolvedColor(with: lightTraits)
            return PKInkingTool(.pen, color: resolvedColor, width: strokeWidth)
        case .eraser:
            return PKEraserTool(.bitmap)
        }
    }

    class Coordinator: NSObject, PKCanvasViewDelegate {
        let onDrawingChanged: () -> Void

        init(onDrawingChanged: @escaping () -> Void) {
            self.onDrawingChanged = onDrawingChanged
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            DispatchQueue.main.async { self.onDrawingChanged() }
        }
    }
}
