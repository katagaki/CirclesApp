import EventKit
import SwiftUI

struct MyParticipationSections: View {

    @Environment(\.openURL) var openURL
    @Environment(Events.self) var planner

    @Binding var eventTitle: String?
    @Binding var eventDates: [Int: Date]?
    @Binding var dateForNotifier: Date?
    @Binding var dayForNotifier: Int?
    @Binding var participationForNotifier: String?

    var body: some View {
        ForEach(Array((eventDates ?? [:]).keys).sorted(), id: \.self) { dayID in
            Section {
                HStack {
                    switch planner.participationInfo(for: dayID) {
                    case "Early":
                        ListIconLabel(title: "Ticket.Early", image: "ListIcon.Ticket.Fami")
                    case "ChangingRoom":
                        ListIconLabel(title: "Ticket.ChangingRoom", image: "ListIcon.Ticket.Fami")
                    case "AM":
                        ListIconLabel(title: "Ticket.AM", image: "ListIcon.Ticket.Wristband.AMPM")
                    case "PM":
                        ListIconLabel(title: "Ticket.PM", image: "ListIcon.Ticket.Wristband.AMPM")
                    case "Circle":
                        ListIconLabel(title: "Ticket.Circle", image: "ListIcon.Ticket.Wristband.Circle")
                    default:
                        Text("My.Ticket.NotParticipating")
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0.0)
                    Menu {
                        Button("My.Ticket.NotParticipating") {
                            planner.setParticipation(for: dayID, value: "")
                        }
                        Button("Ticket.Early", image: .menuIconTicketFami) {
                            planner.setParticipation(for: dayID, value: "Early")
                        }
                        Button("Ticket.ChangingRoom", image: .menuIconTicketFami) {
                            planner.setParticipation(for: dayID, value: "ChangingRoom")
                        }
                        Button("Ticket.AM", image: .menuIconTicketWristbandAMPM) {
                            planner.setParticipation(for: dayID, value: "AM")
                        }
                        Button("Ticket.PM", image: .menuIconTicketWristbandAMPM) {
                            planner.setParticipation(for: dayID, value: "PM")
                        }
                        Button("Ticket.Circle", image: .menuIconTicketWristbandCircle) {
                            planner.setParticipation(for: dayID, value: "Circle")
                        }
                    } label: {
                        Text("My.Ticket.ChangeType")
                    }
                }
                .animation(.smooth.speed(2.0), value: planner.participation)
            } header: {
                HStack {
                    Text("Shared.\(dayID)th.Day")
                        .fontWeight(.bold)
                    // This is deprecated, but is used because foregroundStyle does not work
                        .foregroundColor(.primary)
                    if let eventDates, let date = eventDates[dayID] {
                        Text(date, style: .date)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                }
                .textCase(nil)
            } footer: {
                HStack(alignment: .center) {
                    Button("My.AddToCalendar", systemImage: "calendar") {
                        Task {
                            await addToCalendar(dayID: dayID)
                        }
                    }
                    .disabled(!isAllowedToAddToCalendar(dayID: dayID))
                    Spacer(minLength: 0.0)
                    Button("Shared.RemindMe", systemImage: "bell") {
                        openNotifierSheet(dayID: dayID)
                    }
                    .disabled(!isAllowedToSetNotification(dayID: dayID))
                }
                .font(.subheadline)
            }
        }
    }

    func isNotificationPossible(_ date: Date) -> Bool {
        var calendar = Calendar.current
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!

        var components = calendar.dateComponents([.year, .month, .day], from: Date.now)
        components.hour = 17
        components.minute = 0

        if let dateToday = calendar.date(from: components) {
            return dateToday < date
        }
        return false
    }

    func isAllowedToSetNotification(dayID: Int) -> Bool {
        if let eventDates, let date = eventDates[dayID] {
            return isNotificationPossible(date) &&
            planner.participationInfo(for: dayID) != nil &&
            planner.participationInfo(for: dayID) != ""
        } else {
            return false
        }
    }

    func openNotifierSheet(dayID: Int) {
        if let eventDates, let date = eventDates[dayID] {
            participationForNotifier = planner.participationInfo(for: dayID)
            dayForNotifier = dayID
            dateForNotifier = date
        }
    }

    func isAllowedToAddToCalendar(dayID: Int) -> Bool {
        if let eventDates, eventDates[dayID] != nil {
            return planner.participationInfo(for: dayID) != nil &&
            planner.participationInfo(for: dayID) != ""
        } else {
            return false
        }
    }

    private static var tokyo: TimeZone? { TimeZone(identifier: "Asia/Tokyo") }

    /// The given time at the venue, on the day `date` falls on in the device's own time zone.
    private func tokyoDate(on date: Date, hour: Int, minute: Int) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        var components = calendar.dateComponents([.year, .month, .day], from: date)
        components.hour = hour
        components.minute = minute
        calendar.timeZone = Self.tokyo ?? .current
        return calendar.date(from: components)
    }

    func addToCalendar(dayID: Int) async {
        if let eventTitle, let eventDates, let date = eventDates[dayID],
           let participationInfo = planner.participationInfo(for: dayID),
           participationInfo != "" {
            let eventStore = EKEventStore()
            do {
                // NOTE: Must use async/await function, using completion handler will crash SwiftUI app
                let isEventStoreAccessGranted = try await eventStore.requestWriteOnlyAccessToEvents()

                if isEventStoreAccessGranted {
                    let event: EKEvent = EKEvent(eventStore: eventStore)

                    let nthDay = String(localized: "Shared.\(dayID)th.Day")
                    if Locale.current.language.languageCode == .japanese {
                        event.title = "\(eventTitle)（\(nthDay)）"
                    } else {
                        event.title = "\(eventTitle) (\(nthDay))"
                    }

                    let start = NotificationItem.entryTime(for: participationInfo)
                    event.startDate = start.flatMap { tokyoDate(on: date, hour: $0.hour, minute: $0.minute) }

                    var eventNotes: String = ""
                    switch participationInfo {
                    case "Early": eventNotes += String(localized: "Ticket.Early")
                    case "ChangingRoom": eventNotes += String(localized: "Ticket.ChangingRoom")
                    case "AM": eventNotes += String(localized: "Ticket.AM")
                    case "PM": eventNotes += String(localized: "Ticket.PM")
                    case "Circle": eventNotes += String(localized: "Ticket.Circle")
                    default: break
                    }
                    eventNotes += "\n\nhttps://www.comiket.co.jp/"
                    event.notes = eventNotes

                    event.endDate = tokyoDate(on: date, hour: 17, minute: 0)
                    event.timeZone = Self.tokyo

                    event.url = URL(string: "circles-app://")
                    event.calendar = eventStore.defaultCalendarForNewEvents
                    try eventStore.save(event, span: .thisEvent)
                    try eventStore.commit()
                    openURL(URL(string: "calshow:\((event.startDate ?? date).timeIntervalSinceReferenceDate)")!)
                }
            } catch {
                debugPrint(error.localizedDescription)
            }
        }
    }
}
