import Foundation
import SwiftUI
import RADiUS

@Observable
class Events {

    @ObservationIgnored let activeEventNumberKey = "Events.Active.Number"
    @ObservationIgnored let participationKey = "My.Participation"

    var eventData: WebCatalogEvent.Response?
    @ObservationIgnored var latestEvent: WebCatalogEvent.Response.Event?

    var activeEvent: WebCatalogEvent.Response.Event?
    @ObservationIgnored var activeEventNumberUserDefault: Int {
        get {
            if UserDefaults.standard.value(forKey: activeEventNumberKey) != nil {
                return UserDefaults.standard.integer(forKey: activeEventNumberKey)
            } else {
                return -1
            }
        }
        set {
            UserDefaults.standard.set(newValue, forKey: activeEventNumberKey)
            UserDefaults(suiteName: "group.com.tsubuzaki.CiRCLES")?
                .set(newValue, forKey: activeEventNumberKey)
        }
    }
    var activeEventNumber: Int

    var isActiveEventLatest: Bool {
        get {
            return UserDefaults.standard.bool(forKey: "Events.Active.IsLatest")
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "Events.Active.IsLatest")
        }
    }

    @ObservationIgnored var participationUserDefault: [String: [String: String]] {
        get {
            let participationString: String? = UserDefaults.standard.string(forKey: participationKey)
            if let participationString,
               let participationJSONData = participationString.data(using: .utf8),
               let participationJSONDictionary = try? JSONSerialization.jsonObject(
                   with: participationJSONData,
                   options: []
               ) as? [String: [String: String]] {
                return participationJSONDictionary
            }
            return [:]
        }
        set {
            if let participationJSONData = try? JSONSerialization.data(
                    withJSONObject: newValue, options: []
                ),
               let participationJSONString = String(data: participationJSONData, encoding: .utf8) {
                UserDefaults.standard.set(participationJSONString, forKey: participationKey)
            }
        }
    }
    var participation: [String: [String: String]]

    init() {
        let storedEventNumber: Int
        if UserDefaults.standard.value(forKey: activeEventNumberKey) != nil {
            storedEventNumber = UserDefaults.standard.integer(forKey: activeEventNumberKey)
        } else {
            storedEventNumber = -1
        }
        activeEventNumber = storedEventNumber
        if UserDefaults.standard.value(forKey: participationKey) != nil {
            let participationString: String? = UserDefaults.standard.string(forKey: participationKey)
            if let participationString,
               let participationJSONData = participationString.data(using: .utf8) {
                if let participationJSONDictionary = try? JSONSerialization.jsonObject(
                    with: participationJSONData,
                    options: []
                ) as? [String: [String: String]] {
                    participation = participationJSONDictionary
                } else {
                    participation = [:]
                    participationUserDefault = participation
                }
            } else {
                participation = [:]
                participationUserDefault = participation
            }
        } else {
            participation = [:]
            participationUserDefault = participation
        }
        // Sync to shared UserDefaults off the main thread after init
        let key = activeEventNumberKey
        Task.detached(priority: .utility) {
            UserDefaults(suiteName: "group.com.tsubuzaki.CiRCLES")?
                .set(storedEventNumber, forKey: key)
        }
    }

    @MainActor
    func prepare(authToken: OpenIDToken) async {
        if eventData == nil {
            if let cachedEventData = WebCatalog.cachedEvents() {
                setEventData(cachedEventData)
                Task {
                    if let freshEventData = await WebCatalog.events(authToken: authToken) {
                        self.setEventData(freshEventData)
                    }
                }
            } else {
                if let freshEventData = await WebCatalog.events(authToken: authToken) {
                    setEventData(freshEventData)
                }
            }
        }

        guard let eventData, let latestEvent else { return }

        if activeEventNumber == -1 || !eventData.list.contains(where: { $0.number == activeEventNumber }) {
            activeEventNumber = latestEvent.number
            activeEventNumberUserDefault = activeEventNumber
            isActiveEventLatest = true
        }
        isActiveEventLatest = activeEventNumber == eventData.latestEventNumber

        if let eventInList = eventData.list.first(where: {$0.number == activeEventNumber}) {
            activeEvent = WebCatalogEvent.Response.Event(
                id: eventInList.id,
                number: activeEventNumber
            )
        }
    }

    @MainActor
    func reloadEventList(authToken: OpenIDToken) async {
        if let freshEventData = await WebCatalog.events(authToken: authToken) {
            setEventData(freshEventData)
        }
    }

    @MainActor
    private func setEventData(_ response: WebCatalogEvent.Response) {
        eventData = response
        latestEvent = response.list.first(where: {$0.id == response.latestEventID})
    }

    func restorePersistedEventNumber() {
        if UserDefaults.standard.value(forKey: activeEventNumberKey) != nil {
            activeEventNumber = UserDefaults.standard.integer(forKey: activeEventNumberKey)
        } else {
            activeEventNumber = -1
        }
    }

    func updateActiveEvent(onlineState: OnlineState) {
        switch onlineState {
        case .online:
            if let eventData,
               let eventInList = eventData.list.first(where: {$0.number == activeEventNumber}) {
                activeEvent = WebCatalogEvent.Response.Event(
                    id: eventInList.id,
                    number: activeEventNumber
                )
            }
        case .offline, .undetermined:
            activeEvent = WebCatalogEvent.Response.Event(
                id: activeEventNumber,
                number: activeEventNumber
            )
        }
    }

    func participationInfo(for day: Int) -> String? {
        return participation[String(activeEventNumber)]?[String(day)]
    }

    func setParticipation(for day: Int, value: String) {
        var participationData: [String: String] = [:]
        if let existingParticipationData = participation[String(activeEventNumber)] {
            participationData = existingParticipationData
        } else {
            participation[String(activeEventNumber)] = participationData
        }
        participationData[String(day)] = value
        withAnimation(.smooth.speed(2.0)) {
            participation[String(activeEventNumber)] = participationData
        }
        participationUserDefault = participation
    }

}
