import SwiftUI

enum GuideDestination: Hashable {
    case buys
}

struct GuideView: View {

    @Environment(OnHandStore.self) var store
    @Environment(\.isLuminanceReduced) var isLuminanceReduced

    @State var isMenuPresented: Bool = false
    @State var isSkipAlertPresented = false

    var guide: OnHandGuide? {
        store.payload.guide
    }

    var body: some View {
        Group {
            if let guide {
                if guide.isPlanning || guide.isTrapped || guide.isFinished {
                    statusScreen(for: guide)
                        .containerBackground(
                            backgroundTint(for: guide).gradient.opacity(isLuminanceReduced ? 0.0 : 0.18),
                            for: .navigation
                        )
                } else {
                    mapNavigationScreen(for: guide)
                }
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: GuideDestination.self) { destination in
            switch destination {
            case .buys:
                GuideBuysView()
            }
        }
        .toolbar {
            if let guide, !guide.items.isEmpty, !guide.isPlanning, !guide.isTrapped, !guide.isFinished {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink(value: GuideDestination.buys) {
                        Image(systemName: "cart.fill")
                    }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isMenuPresented = true
                } label: {
                    Image(systemName: "ellipsis")
                }
            }
        }
        .alert(
            Text("Route.Skip.Title.\(guide?.stopSpace ?? "")"),
            isPresented: $isSkipAlertPresented,
            presenting: guide
        ) { stop in
            Button("Route.Skip") {
                store.guideSkip(stop.circleID)
            }
            Button(role: .cancel) {}
        } message: { _ in
            Text("Route.Skip.Message")
        }
        .onChange(of: guide?.circleID) {
            isSkipAlertPresented = false
        }
        .sheet(isPresented: $isMenuPresented) {
            NavigationStack {
                GuideMenuView()
            }
        }
    }

    func backgroundTint(for guide: OnHandGuide) -> Color {
        if guide.isFinished { return .green }
        if guide.isTrapped { return .orange }
        return OnHandColor(value: guide.colorValue).background
    }

    func mapNavigationScreen(for guide: OnHandGuide) -> some View {
        ZStack(alignment: .top) {
            GuideMapCanvas(guide: guide)

            LinearGradient(
                colors: [Color.black.opacity(0.75), Color.black.opacity(0.0)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 54.0)
            .allowsHitTesting(false)
            .ignoresSafeArea()

            maneuverBanner(for: guide)
                .padding(.horizontal, 4.0)
                .padding(.top, 2.0)
        }
        .overlay(alignment: .bottom) {
            if !isLuminanceReduced {
                actions(for: guide)
                    .padding(.horizontal, 14.0)
                    .padding(.bottom, 16.0)
                    .ignoresSafeArea(edges: .bottom)
            }
        }
    }

    func maneuverBanner(for guide: OnHandGuide) -> some View {
        let color = OnHandColor(value: guide.colorValue)

        return Button {
            isMenuPresented = true
        } label: {
            HStack(alignment: .center, spacing: 7.0) {
                CircleCutImage(circleID: guide.circleID, isCorporate: guide.isCorporate)
                    .frame(height: 38.0)
                    .opacity(isLuminanceReduced ? 0.7 : 1.0)

                VStack(alignment: .leading, spacing: 1.0) {
                    Text(guide.instruction)
                        .font(.system(size: 13.0, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 4.0) {
                        if !guide.stopSpace.isEmpty {
                            Text(guide.stopSpace)
                                .font(.system(size: 11.0, weight: .heavy, design: .rounded))
                                .foregroundStyle(color.background)
                        }
                        if !guide.stopName.isEmpty {
                            Text(guide.stopName)
                                .font(.system(size: 11.0))
                                .foregroundStyle(.white.opacity(0.75))
                                .lineLimit(1)
                        }
                        Spacer(minLength: 2.0)
                        if guide.stopCount > 0 {
                            Text("\(guide.stopNumber)/\(guide.stopCount)")
                                .font(.system(size: 10.0, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(.white.opacity(0.65))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 8.0)
            .padding(.vertical, 6.0)
            .background(
                RoundedRectangle(cornerRadius: 14.0, style: .continuous)
                    .fill(Color.black.opacity(isLuminanceReduced ? 0.9 : 0.78))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14.0, style: .continuous)
                            .strokeBorder(.white.opacity(0.16), lineWidth: 0.75)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    func statusScreen(for guide: OnHandGuide) -> some View {
        VStack(spacing: 0.0) {
            HStack(spacing: 4.0) {
                if !guide.hallName.isEmpty {
                    Text(guide.hallName)
                        .font(.system(size: 12.0, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4.0)
                if guide.stopCount > 0 && !guide.isPlanning && !guide.isTrapped {
                    Text("\(guide.stopNumber)/\(guide.stopCount)")
                        .font(.system(size: 12.0, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 4.0)

            if guide.isPlanning {
                VStack(spacing: 8.0) {
                    ProgressView()
                    Text("OnHand.Guide.Planning")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            } else if guide.isTrapped {
                VStack(spacing: 6.0) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.title2)
                        .foregroundStyle(.orange)
                    Text("OnHand.Guide.Trapped")
                        .font(.footnote.weight(.semibold))
                        .multilineTextAlignment(.center)
                    Text("OnHand.Guide.Trapped.Description")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                }
                .frame(maxWidth: .infinity)
            } else {
                VStack(spacing: 6.0) {
                    let flag = Image(systemName: "flag.checkered")
                        .foregroundStyle(.green)
                        .accessibilityHidden(true)
                    if guide.canCircleBack {
                        HStack(spacing: 5) {
                            flag
                            Text("OnHand.Guide.SavedTitle")
                        }
                        .font(.headline)
                        Label("OnHand.Guide.Saved", systemImage: "arrow.counterclockwise")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        flag.font(.title2.weight(.bold))
                        Text("OnHand.Guide.Finished")
                            .font(.headline)
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            }

            Spacer(minLength: 4.0)
        }
        .padding(.horizontal, 6.0)
        .padding(.bottom, isLuminanceReduced || guide.isPlanning ? 0.0 : 44.0)
        .overlay(alignment: .bottom) {
            if !isLuminanceReduced, !guide.isPlanning {
                actions(for: guide)
                    .padding(.horizontal, 14.0)
                    .padding(.bottom, 16.0)
                    .ignoresSafeArea(edges: .bottom)
            }
        }
    }

    func actions(for guide: OnHandGuide) -> some View {
        GlassEffectContainer(spacing: 6.0) {
            HStack(spacing: 6.0) {
                if guide.isFinished {
                    Button {
                        store.guidePrevious()
                    } label: {
                        actionLabel("chevron.backward")
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .capsule)

                    if guide.canCircleBack {
                        Button {
                            store.guideCircleBack()
                        } label: {
                            actionLabel("arrow.counterclockwise")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("OnHand.Guide.CircleBack")
                        .glassEffect(.regular.tint(Color.accentColor).interactive(), in: .capsule)
                    } else {
                        Button {
                            store.guideEnd()
                        } label: {
                            actionLabel("checkmark")
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.tint(Color.green).interactive(), in: .capsule)
                    }
                } else if guide.isTrapped {
                    Button {
                        store.guideEnd()
                    } label: {
                        actionLabel("xmark")
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .capsule)
                } else {
                    Button {
                        store.guidePrevious()
                    } label: {
                        actionLabel("chevron.backward")
                    }
                    .buttonStyle(.plain)
                    .disabled(!guide.canGoBack)
                    .opacity(guide.canGoBack ? 1.0 : 0.4)
                    .glassEffect(.regular.interactive(), in: .capsule)

                    Button {
                        if guide.isArriving && !guide.isVisited {
                            isSkipAlertPresented = true
                        } else {
                            store.guideNext()
                        }
                    } label: {
                        actionLabel("chevron.forward")
                    }
                    .buttonStyle(.plain)
                    .glassEffect(
                        guide.isArriving
                            ? .regular.interactive()
                            : .regular.tint(Color.accentColor).interactive(),
                        in: .capsule
                    )

                    if guide.isArriving {
                        Button {
                            store.guideMarkVisited()
                        } label: {
                            actionLabel("checkmark")
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.tint(Color.accentColor).interactive(), in: .capsule)
                    }
                }
            }
        }
    }

    func actionLabel(_ symbolName: String) -> some View {
        Image(systemName: symbolName)
            .font(.system(size: 16.0, weight: .semibold))
            .frame(maxWidth: .infinity)
            .frame(height: 36.0)
            .contentShape(.capsule)
    }
}
