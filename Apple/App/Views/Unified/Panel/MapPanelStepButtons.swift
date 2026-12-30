import AXiS
import SwiftUI

struct MapPanelStepButtons: View {
    @Environment(Navigator.self) var navigator
    @Environment(Database.self) var database

    private var onStep: Bool {
        navigator.currentStep != nil && !navigator.isFinished && !navigator.isTrapped
    }

    private var canGoBack: Bool {
        navigator.isFinished || (onStep && navigator.stepIndex > 0)
    }

    var body: some View {
        HStack(spacing: 0) {
            Button {
                navigator.previous(database: database)
            } label: {
                Image(systemName: "chevron.backward")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.primary.opacity(canGoBack ? 1 : 0.23))
                    .frame(width: 50, height: 52)
                    .contentShape(.rect)
            }
            .disabled(!canGoBack)
            .accessibilityLabel("Route.Previous")
            Button {
                navigator.skip()
            } label: {
                Image(systemName: "chevron.forward")
                    .font(.system(size: 17, weight: .bold))
            }
            .controlSize(.large)
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.circle)
            .tint(Color.accentColor)
            .frame(width: 46, height: 50)
            .disabled(!onStep)
            .accessibilityLabel("Route.Next")
        }
    }
}
