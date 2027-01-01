import AXiS
import SwiftUI

/// Takes the place of the search bar while the Guide sheet is minimized, so the step being
/// walked stays readable with the map in full view.
struct UnifiedRouteStepBar: View {

    @Environment(Database.self) var database
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    @Environment(Navigator.self) var navigator
    @Environment(Unifier.self) var unifier

    @Namespace var namespace

    @State var circle: ComiketCircle?

    var isOnStep: Bool {
        navigator.currentStep != nil && !navigator.isFinished && !navigator.isTrapped && !navigator.isPlanning
    }

    var body: some View {
        Button {
            unifier.expand()
        } label: {
            HStack(spacing: 12.0) {
                icon
                    .frame(width: 48.0, height: 48.0)
                title
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 0.6 : 0.8)
                    .allowsTightening(true)
                    .multilineTextAlignment(.leading)
                    .contentTransition(.opacity)
                Spacer(minLength: 0.0)
                if isOnStep, !dynamicTypeSize.isAccessibilitySize, let stop = navigator.currentStop {
                    if stop.isCorporate {
                        CorporateCutImage(boothID: stop.circleID)
                            .aspectRatio(4.0 / 3.0, contentMode: .fit)
                            .frame(height: 48.0)
                            .transition(.opacity)
                    } else if let circle {
                        CircleCutImage(
                            circle,
                            in: namespace,
                            showVisitStatus: false,
                            showSpaceName: .constant(false),
                            showDay: .constant(false)
                        )
                        .frame(height: 48.0)
                        .transition(.opacity)
                    }
                }
            }
            .frame(height: 64.0)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shared.OpenPanel")
        .animation(.easeInOut(duration: 0.2), value: navigator.stepIndex)
        .animation(.easeInOut(duration: 0.2), value: circle?.id)
        .task(id: navigator.currentStop?.circleID) {
            guard let stop = navigator.currentStop, !stop.isCorporate else {
                circle = nil
                return
            }
            circle = database.circles([stop.circleID]).first
        }
        .padding(.horizontal, 20.0)
        .padding(.vertical, 12.0)
    }

    @ViewBuilder
    var icon: some View {
        if navigator.isPlanning {
            ProgressView()
        } else if navigator.canCircleBack {
            badge("arrow.counterclockwise", color: .accentColor)
        } else if navigator.isFinished {
            badge("flag.checkered", color: .green)
        } else if navigator.isTrapped {
            badge("exclamationmark.triangle.fill", color: .orange)
        } else if let guidance = navigator.currentGuidance {
            badge(guidance.symbolName, color: .accentColor)
        } else {
            ProgressView()
        }
    }

    @ViewBuilder
    var title: some View {
        if navigator.isPlanning {
            Text("Navi.Planning")
        } else if navigator.canCircleBack {
            Text("Route.Return.Count.\(navigator.returnQueue.pending.count)")
        } else if navigator.isFinished {
            Text("Navi.Finished.Title")
        } else if navigator.isTrapped {
            Text("Route.Trapped.Title")
        } else if let guidance = navigator.currentGuidance {
            Text(dynamicTypeSize.isAccessibilitySize ? guidance.compactInstruction : guidance.instruction)
                .accessibilityLabel(guidance.instruction)
        } else {
            Text("Navi.Planning")
        }
    }

    func badge(_ systemName: String, color: Color) -> some View {
        Image(systemName: systemName)
            .font(.title3.weight(.bold))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .foregroundStyle(.white)
            .frame(width: 48.0, height: 48.0)
            .background(color.gradient, in: .rect(cornerRadius: 14.0))
            .contentTransition(.symbolEffect(.replace))
    }
}
