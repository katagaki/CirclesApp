import AXiS
import SwiftUI

struct CircleDetailCut: View {
    @Environment(Authenticator.self) private var authenticator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("Customization.ShowWebCut") private var preferWeb = false
    @State private var showingWeb = false
    @State private var loadWeb = false
    @State private var webImageType: CircleCutType = .catalog
    @State private var offset: CGFloat = 0
    @State private var incomingFromRight = true
    @State private var settling = false
    @State private var cutLabelID: UUID?
    @GestureState private var dragging = false

    let circle: ComiketCircle
    let namespace: Namespace.ID

    private let width: CGFloat = 120
    private var distance: CGFloat { width + 6 }
    private var canSwitch: Bool { !authenticator.isUsingWithoutAccount }

    var body: some View {
        ZStack {
            cut(.catalog)
            if loadWeb && canSwitch {
                cut(.web)
            }
        }
        .frame(width: width, height: 172)
        .clipped()
        .overlay {
            CircleDetailVisitToggle(circle: circle, canSwitchCuts: canSwitch, swipe: swipe)
                .accessibilityActions {
                    if canSwitch {
                        Button(showingWeb ? "Circles.Image.Catalog" : "Circles.Image.Web") {
                            slide(to: -distance)
                        }
                    }
                }
        }
        .onChange(of: dragging) {
            if !dragging && !settling && offset != 0 { slide(to: 0) }
        }
        .onAppear {
            showingWeb = preferWeb && canSwitch
            loadWeb = showingWeb
        }
        .overlay(alignment: .bottom) {
            if cutLabelID != nil {
                Text(!showingWeb || webImageType == .catalog ? "Circles.Image.Catalog" : "Circles.Image.Web")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .shadow(color: .black, radius: 1)
                    .shadow(color: .black.opacity(0.8), radius: 3, y: 1)
                    .padding(.bottom, 8)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }
        }
        .task(id: cutLabelID) {
            guard cutLabelID != nil else { return }
            do {
                try await Task.sleep(for: .seconds(1))
            } catch {
                return
            }
            withAnimation(.easeOut(duration: 0.2)) { cutLabelID = nil }
        }
    }

    private func cut(_ type: CircleCutType) -> some View {
        let visible = (type == .web) == showingWeb
        let position = visible ? offset : offset + (incomingFromRight ? distance : -distance)
        return CircleCutImage(
            circle, in: namespace, cutType: type,
            showSpaceName: .constant(false), showDay: .constant(false),
            displayedCutType: type == .web ? $webImageType : .constant(.catalog)
        )
        .frame(width: width, height: 172)
        .offset(x: reduceMotion ? 0 : position)
        .opacity(reduceMotion && !visible ? 0 : 1)
        .accessibilityHidden(!visible)
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 10)
            .updating($dragging) { _, active, _ in active = true }
            .onChanged { value in
                guard canSwitch, !settling else { return }
                let delta = value.translation
                guard abs(delta.width) > 1.5 * abs(delta.height) else { return }
                cutLabelID = nil
                loadWeb = true
                incomingFromRight = delta.width < 0
                offset = min(width, max(-width, delta.width))
            }
            .onEnded { value in
                let delta = value.translation
                guard canSwitch, !settling else { return }
                if abs(delta.width) >= 30 && abs(delta.width) > 1.5 * abs(delta.height) {
                    slide(to: delta.width > 0 ? distance : -distance)
                } else if offset != 0 {
                    slide(to: 0)
                }
            }
    }

    private func slide(to target: CGFloat) {
        guard canSwitch, !settling else { return }
        if target != 0 { incomingFromRight = target < 0 }
        settling = true
        loadWeb = true
        cutLabelID = nil
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.22), completionCriteria: .removed) {
            offset = target
        } completion: {
            if target != 0 {
                showingWeb.toggle()
                cutLabelID = UUID()
            }
            offset = 0
            settling = false
        }
    }
}
