import ORBiT
import SwiftUI

struct SharedBuysMemberRow: View {

    @Environment(SharedBuysSession.self) var sharedBuys
    let pid: Int
    let nickname: String

    var isMine: Bool { pid == sharedBuys.actorPID }

    var body: some View {
        HStack(spacing: 10.0) {
            MemberAvatar(
                nickname: nickname,
                pid: pid,
                isMine: isMine,
                isHighlighted: isMine,
                size: 30.0
            )
            Text(nickname)
            if sharedBuys.isOwner, !isMine {
                Spacer()
                Button("Buys.Shared.Remove", role: .destructive) {
                    sharedBuys.removeMember(pid)
                }
                .buttonStyle(.borderless)
                .disabled(!sharedBuys.canRemoveMembers)
            }
        }
    }
}
