import SwiftUI

struct SharedMapSheetsModifier: ViewModifier {

    enum Host {
        case base
        case panel
        case login
    }

    @Environment(Authenticator.self) var authenticator
    @Environment(Unifier.self) var unifier

    let host: Host

    var activeHost: Host {
        if authenticator.isAuthenticating { return .login }
        return unifier.presentsMyComiketFromPanel ? .panel : .base
    }

    func body(content: Content) -> some View {
        content
            .sheet(item: Binding(
                get: { host == activeHost ? unifier.sharedMapImportRequest : nil },
                set: { if $0 == nil { unifier.sharedMapImportRequest = nil } }
            )) { request in
                if case .gallery(let id) = request.source {
                    GalleryImportSheet(id: id)
                } else {
                    SharedMapImportSheet(request: request)
                }
            }
            .sheet(item: Binding(
                get: { host == activeHost ? unifier.eventToShare : nil },
                set: { if $0 == nil { unifier.eventToShare = nil } }
            )) { event in
                ShareMapSheet(event: event)
            }
    }
}

extension View {
    func sharedMapSheets(host: SharedMapSheetsModifier.Host) -> some View {
        modifier(SharedMapSheetsModifier(host: host))
    }
}
