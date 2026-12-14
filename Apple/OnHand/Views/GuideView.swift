import SwiftUI

enum GuideDestination: Hashable {
    case map
    case buys
}

struct GuideView: View {

    @Environment(OnHandStore.self) var store
    @Environment(\.isLuminanceReduced) var isLuminanceReduced

    @State var isMenuPresented: Bool = false

    var guide: OnHandGuide? {
        store.payload.guide
    }

    var body: some View {
        Group {
            if let guide {
                content(for: guide)
                    .containerBackground(
                        backgroundTint(for: guide).gradient.opacity(isLuminanceReduced ? 0.0 : 0.16),
                        for: .navigation
                    )
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: GuideDestination.self) { destination in
            switch destination {
            case .map:
                if let guide {
                    CircleMapView(guide: guide)
                }
            case .buys:
                GuideBuysView()
            }
        }
        .toolbar {
            if let guide, guide.stopRect != nil, !guide.isPlanning, !guide.isTrapped {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink(value: GuideDestination.map) {
                        Image(systemName: "map.fill")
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

    @ViewBuilder
    func content(for guide: OnHandGuide) -> some View {
        VStack(spacing: 0.0) {
            header(for: guide)

            Spacer(minLength: 4.0)

            if guide.isPlanning {
                planningBody
            } else if guide.isTrapped {
                trappedBody
            } else if guide.isFinished {
                finishedBody
            } else {
                stepBody(for: guide)
            }

            Spacer(minLength: 4.0)
        }
        .padding(.horizontal, 6.0)
        .safeAreaInset(edge: .bottom, spacing: 4.0) {
            if !isLuminanceReduced, !guide.isPlanning {
                actions(for: guide)
                    .padding(.horizontal, 6.0)
            }
        }
    }

    func header(for guide: OnHandGuide) -> some View {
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
    }

    var planningBody: some View {
        VStack(spacing: 8.0) {
            ProgressView()
            Text("OnHand.Guide.Planning")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    var trappedBody: some View {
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
    }

    var finishedBody: some View {
        VStack(spacing: 6.0) {
            Image(systemName: "flag.checkered")
                .font(.title2.weight(.bold))
                .foregroundStyle(.green)
            Text("OnHand.Guide.Finished")
                .font(.headline)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    func stepBody(for guide: OnHandGuide) -> some View {
        let color = OnHandColor(value: guide.colorValue)
        let pendingItems = guide.items.filter { $0.statusValue == 0 }

        return VStack(alignment: .leading, spacing: 6.0) {
            HStack(alignment: .top, spacing: 6.0) {
                Image(systemName: guide.symbolName)
                    .font(.system(size: 15.0, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 28.0, height: 28.0)
                    .background(Color.accentColor.gradient, in: .rect(cornerRadius: 8.0))
                    .opacity(isLuminanceReduced ? 0.7 : 1.0)

                Text(guide.instruction)
                    .font(.system(size: 14.0, weight: .semibold))
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if !guide.stopSpace.isEmpty || !guide.stopName.isEmpty {
                HStack(alignment: .center, spacing: 6.0) {
                    CircleCutImage(circleID: guide.circleID, isCorporate: guide.isCorporate)
                        .frame(width: guide.isCorporate ? 44.0 : 32.0)
                        .opacity(isLuminanceReduced ? 0.7 : 1.0)

                    VStack(alignment: .leading, spacing: 1.0) {
                        SpaceLabel(
                            label: guide.stopSpace,
                            color: color,
                            fontSize: 18.0
                        )
                        Text(guide.stopName)
                            .font(.caption2)
                            .lineLimit(1)
                            .foregroundStyle(.secondary)
                        if !isLuminanceReduced, !pendingItems.isEmpty {
                            Text("\(pendingItems.count) · ¥\(pendingItems.reduce(0) { $0 + $1.cost })")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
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

                    Button {
                        store.guideEnd()
                    } label: {
                        actionLabel("checkmark")
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.tint(Color.green).interactive(), in: .capsule)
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
                    .disabled(guide.stepIndex == 0)
                    .opacity(guide.stepIndex == 0 ? 0.4 : 1.0)
                    .glassEffect(.regular.interactive(), in: .capsule)

                    Button {
                        store.guideNext()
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
