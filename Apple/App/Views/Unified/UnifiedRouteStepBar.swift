import AXiS
import SwiftUI

/// Takes the place of the search bar while the Guide sheet is minimized, so the step being
/// walked stays readable with the map in full view.
struct UnifiedRouteStepBar: View {

    @Environment(Database.self) var database
    @Environment(Navigator.self) var navigator
    @Environment(Unifier.self) var unifier

    @Namespace var namespace

    @State var circle: ComiketCircle?

    var isOnStep: Bool {
        navigator.currentStep != nil && !navigator.isFinished && !navigator.isTrapped
    }

    var body: some View {
        Button {
            unifier.expand()
        } label: {
            HStack(spacing: 12.0) {
                NaviStatusIcon()
                    .frame(width: 48.0, height: 48.0)
                NaviStatusTitle()
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .contentTransition(.opacity)
                Spacer(minLength: 0.0)
                if isOnStep, let stop = navigator.currentStop {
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
            .frame(height: 48.0)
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
        .padding(.top, 20.0)
        .padding(.bottom, 20.0)
    }
}
