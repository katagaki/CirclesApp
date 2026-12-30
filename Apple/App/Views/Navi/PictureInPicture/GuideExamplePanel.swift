import SwiftUI

struct GuideExamplePanel: View {

    var body: some View {
        VStack(spacing: 10) {
            Capsule().fill(.tertiary).frame(width: 32, height: 4)
            HStack(spacing: 12) {
                Image(systemName: "arrow.up")
                    .font(.headline.bold())
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(.tint, in: .rect(cornerRadius: 9))
                VStack(alignment: .leading, spacing: 6) {
                    Capsule().fill(.secondary).frame(width: 96, height: 7)
                    Capsule().fill(.tertiary).frame(width: 62, height: 6)
                }
                Spacer()
                Image(systemName: "chevron.left")
                Image(systemName: "chevron.right")
            }
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(.tint)
            .padding(.horizontal, 16)
            Capsule().frame(width: 82, height: 4)
        }
        .padding(.vertical, 7)
        .background(.regularMaterial, in: .rect(cornerRadius: 18))
        .shadow(color: .black.opacity(0.14), radius: 5)
        .accessibilityHidden(true)
    }
}
