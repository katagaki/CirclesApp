import SwiftUI
import UserNotifications

struct MyEventNotifierSheet: View {

    @Environment(\.dismiss) var dismiss

    var date: Date
    @Binding var day: Int?
    @Binding var participation: String?

    @State var notificationsToUpdate: [String: [NotificationItem]] = [:]

    var dateString: String {
        date.formatted(date: .numeric, time: .omitted)
    }

    var priorTimes: [NotificationItem.Time] {
        participation == "Early"
            ? [.hoursPrior4, .hoursPrior3, .hoursPrior2, .hoursPrior1, .minutesPrior30]
            : [.hoursPrior3, .hoursPrior2, .hoursPrior1]
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 14.0) {
                        ZStack(alignment: .center) {
                            Image(systemName: "bell.fill")
                                .resizable()
                                .foregroundStyle(.white)
                                .frame(width: 32.0, height: 32.0, alignment: .center)
                            Color.clear
                        }
                        .background(.red.gradient)
                        .clipShape(.rect(cornerRadius: 14.0))
                        .frame(width: 52.0, height: 52.0, alignment: .center)
                        Text("Notifier.Explainer")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                notificationSection("Notifier.BeforeEvent", times: priorTimes)
                notificationSection("Notifier.StartOfEvent", times: [.start])
                notificationSection("Notifier.EndOfEvent", times: [.endCircles, .endCorporate])
            }
            .navigationTitle(date.formatted(date: .long, time: .omitted))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) {
                        notificationsToUpdate.removeAll()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        Task {
                            await saveNotifications()
                        }
                    }
                }
            }
        }
        .task {
            await reloadNotifications()
        }
        .interactiveDismissDisabled()
    }

    @ViewBuilder
    func notificationSection(_ title: LocalizedStringKey, times: [NotificationItem.Time]) -> some View {
        let notifications = notifications(at: times)
        if !notifications.isEmpty {
            Section {
                ForEach(notifications) { notification in
                    ListCheckbox(
                        notification.title,
                        description: notification.timeString,
                        isChecked: isNotificationAdded(notification)
                    ) { isChecked in
                        updateNotifications(isChecked, notification)
                    }
                }
            } header: {
                Text(title)
            }
        }
    }

    func notifications(at times: [NotificationItem.Time]) -> [NotificationItem] {
        guard let day, let participation,
              ["Early", "AM", "ChangingRoom", "PM", "Circle"].contains(participation) else { return [] }
        return times.map { time in
            NotificationItem(
                day: day,
                eventDate: date,
                participation: participation == "ChangingRoom" ? "AM" : participation,
                time: time
            )
        }
    }

    func reloadNotifications() async {
        let center = UNUserNotificationCenter.current()
        let notifications = await center.pendingNotificationRequests()
        if notificationsToUpdate[dateString] == nil {
            notificationsToUpdate[dateString] = []
        }
        notifications.forEach { notification in
            let notificationItem = NotificationItem(notification.content.userInfo)
            if notificationItem.eventDate == self.date {
                notificationsToUpdate[dateString]?.append(notificationItem)
            }
        }
    }

    func saveNotifications() async {
        do {
            let center = UNUserNotificationCenter.current()
            let authorized = try await center.requestAuthorization(
                options: [.alert, .sound]
            )
            if authorized {
                let notifications = await center.pendingNotificationRequests()
                for notification in notifications {
                    let notificationItem = NotificationItem(notification.content.userInfo)
                    if notificationItem.eventDate == self.date {
                        center.removePendingNotificationRequests(withIdentifiers: [notification.identifier])
                    }
                }
                for notification in notificationsToUpdate[dateString] ?? [] {
                    if let notificationRequest = notification.requestObject() {
                        try await center.add(notificationRequest)
                    }
                }
                dismiss()
            } else if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                await UIApplication.shared.open(settingsURL)
            }
        } catch {
            debugPrint(error.localizedDescription)
        }
    }

    func isNotificationAdded(_ notification: NotificationItem) -> Bool {
        return notificationsToUpdate[dateString]?.contains(where: {$0.time == notification.time}) ?? false
    }

    func updateNotifications(_ isChecked: Bool, _ notification: NotificationItem) {
        if notificationsToUpdate[dateString] == nil {
            notificationsToUpdate[dateString] = []
        }
        if isChecked {
            notificationsToUpdate[dateString]?.append(notification)
        } else {
            notificationsToUpdate[dateString]?.removeAll(where: {$0.time == notification.time})
        }
    }
}
