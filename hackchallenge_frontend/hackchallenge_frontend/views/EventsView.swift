import SwiftUI

struct EventsView: View {
    var onChange: () -> Void = {}
    @State private var events: EventList?
    @State private var invitations: [EventInvitation] = []
    @State private var adding = false
    @State private var reload = 0
    @State private var error: String?

    var body: some View {
        List {
            let pending = invitations.filter { $0.status == .pending }
            if !pending.isEmpty {
                Section("Invitations") {
                    ForEach(pending) { invitation in eventLink(invitation.event) }
                }
            }
            if let events {
                Section("Hosting") {
                    ForEach(events.hosting) { eventLink($0) }
                    if events.hosting.isEmpty {
                        Text("You aren’t hosting any events.").foregroundStyle(.secondary)
                    }
                }
                if !events.going.isEmpty {
                    Section("Going") {
                        ForEach(events.going) { eventLink($0) }
                    }
                }
            } else if error == nil {
                ProgressView("Loading events…")
            }
            if let error {
                Text(error).foregroundStyle(.secondary)
                Button("Try again") { reload += 1 }
            }
        }
        .navigationTitle("Events")
        .toolbarVisibility(.visible, for: .navigationBar)
        .toolbar {
            Button("Add event", systemImage: "plus") { adding = true }
        }
        .task(id: reload) { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $adding) {
            EventEditor { changed() }
        }
    }

    private func eventLink(_ event: EventRecord) -> some View {
        NavigationLink {
            EventDetailView(eventID: event.id, onChange: changed)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(event.title).font(.headline)
                Text(event.dateLabel).foregroundStyle(.secondary)
            }
        }
    }

    private func changed() {
        reload += 1
        onChange()
    }

    private func load() async {
        error = nil
        do {
            let eventLists = try await NetworkManager.shared.events()
            let received = try await NetworkManager.shared.invitations()
            try Task.checkCancellation()
            events = eventLists
            invitations = received
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }
}

struct EventDetailView: View {
    let eventID: Int
    var onChange: () -> Void = {}
    @Environment(\.dismiss) private var dismiss
    @State private var event: EventRecord?
    @State private var invitation: EventInvitation?
    @State private var friends: [FriendsModel.Friend] = []
    @State private var error: String?
    @State private var reload = 0
    @State private var editing = false
    @State private var confirmingDelete = false
    @State private var working = false

    private var isHost: Bool {
        guard let host = event?.host else { return false }
        return host.id == NetworkManager.shared.userID
    }

    var body: some View {
        List {
            if let event {
                Section {
                    Label(event.dateLabel, systemImage: "calendar")
                    if let location = event.location, !location.isEmpty {
                        Label(location, systemImage: "mappin")
                    }
                    if let description = event.description, !description.isEmpty { Text(description) }
                    if let host = event.host { LabeledContent("Host", value: host.name) }
                    if isHost {
                        NavigationLink {
                            EventIdeasView(event: event)
                        } label: {
                            HStack(spacing: 6) {
                                Image("DesignIdeasEntry").renderingMode(.template)
                                    .accessibilityHidden(true)
                                Text("Get Ideas")
                                    .font(EvanescentStyle.font(13, .bold, relativeTo: .subheadline))
                            }
                            .foregroundStyle(EvanescentStyle.ideaInk)
                            .padding(.horizontal, 11)
                            .frame(minHeight: 36)
                            .background(EvanescentStyle.ideaBackground, in: Capsule())
                        }
                    }
                }
                if isHost {
                    Section("Invitations") {
                        ForEach(event.invitations ?? []) { guest in
                            LabeledContent(guest.receiver.name, value: guest.status.label)
                                .swipeActions(allowsFullSwipe: false) {
                                    Button("Cancel invite", role: .destructive) {
                                        Task { await cancel(guest) }
                                    }
                                }
                        }
                        let invited = Set((event.invitations ?? []).filter { $0.status != .declined }.map(\.receiver.id))
                        let available = friends.filter { !invited.contains($0.id) }
                        if !available.isEmpty {
                            Menu("Invite a friend", systemImage: "person.badge.plus") {
                                ForEach(available) { friend in
                                    Button(friend.name) { Task { await invite(friend) } }
                                }
                            }
                        } else {
                            Text(friends.isEmpty ? "Add friends in the Friends tab to invite them." : "All friends have an active invitation.")
                                .foregroundStyle(.secondary)
                        }
                    }
                    Button("Delete event", role: .destructive) { confirmingDelete = true }
                } else if let invitation, invitation.status != .declined {
                    Section("Your invitation") {
                        if invitation.status == .pending {
                            Button("Accept invitation") { Task { await answer(invitation, accept: true) } }
                        } else {
                            Label("Going", systemImage: "checkmark.circle")
                        }
                        Button(invitation.status == .pending ? "Decline invitation" : "Leave event", role: .destructive) {
                            Task { await answer(invitation, accept: false) }
                        }
                    }
                }
            } else if error == nil {
                ProgressView("Loading event…")
            }
            if let error {
                Text(error).foregroundStyle(.secondary)
                Button("Try again") { reload += 1 }
            }
        }
        .disabled(working)
        .navigationTitle(event?.title ?? "Event")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
        .toolbar {
            if isHost { Button("Edit") { editing = true }.disabled(working) }
        }
        .task(id: reload) { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $editing) {
            if let event {
                EventEditor(event: event) { changed() }
            }
        }
        .confirmationDialog("Delete this event and its invitations?", isPresented: $confirmingDelete,
                            titleVisibility: .visible) {
            Button("Delete event", role: .destructive) { Task { await deleteEvent() } }
        }
    }

    private func load() async {
        error = nil
        do {
            let details = try await NetworkManager.shared.event(id: eventID)
            try Task.checkCancellation()
            event = details
            if isHost {
                let result = try await NetworkManager.shared.fetchFriends()
                try Task.checkCancellation()
                friends = result.friends
            } else {
                let received = try await NetworkManager.shared.invitations()
                try Task.checkCancellation()
                invitation = received.first { $0.event.id == eventID }
            }
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }

    private func invite(_ friend: FriendsModel.Friend) async {
        await perform {
            _ = try await NetworkManager.shared.inviteToEvent(eventID: eventID, friendID: friend.id)
            changed()
        }
    }

    private func cancel(_ guest: EventRecord.Guest) async {
        await perform {
            try await NetworkManager.shared.cancelEventInvitation(eventID: eventID, friendID: guest.receiver.id)
            changed()
        }
    }

    private func answer(_ invitation: EventInvitation, accept: Bool) async {
        await perform {
            _ = try await NetworkManager.shared.answerInvitation(id: invitation.id, accept: accept)
            if accept {
                changed()
            } else {
                onChange()
                dismiss()
            }
        }
    }

    private func deleteEvent() async {
        await perform {
            try await NetworkManager.shared.deleteEvent(id: eventID)
            onChange()
            dismiss()
        }
    }

    private func changed() {
        reload += 1
        onChange()
    }

    private func perform(_ operation: () async throws -> Void) async {
        guard !working else { return }
        working = true
        error = nil
        defer { working = false }
        do { try await operation() }
        catch { self.error = error.localizedDescription }
    }
}

private struct EventEditor: View {
    let event: EventRecord?
    let onSave: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var date: Date
    @State private var location: String
    @State private var details: String
    @State private var working = false
    @State private var error: String?

    init(event: EventRecord? = nil, onSave: @escaping () -> Void) {
        self.event = event
        self.onSave = onSave
        _title = State(initialValue: event?.title ?? "")
        _date = State(initialValue: event.flatMap { EventTime.date(from: $0.starts_at) } ?? .now)
        _location = State(initialValue: event?.location ?? "")
        _details = State(initialValue: event?.description ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Event name", text: $title)
                DatePicker("Starts", selection: $date)
                TextField("Location (optional)", text: $location)
                TextField("Description (optional)", text: $details, axis: .vertical)
                if let error { Text(error).foregroundStyle(.secondary) }
            }
            .disabled(working)
            .navigationTitle(event == nil ? "Add event" : "Edit event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(working)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .disabled(working || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .interactiveDismissDisabled(working)
    }

    private func save() async {
        guard !working else { return }
        working = true
        error = nil
        defer { working = false }
        let input = EventInput(title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                               starts_at: EventTime.key(for: date),
                               location: location.trimmingCharacters(in: .whitespacesAndNewlines),
                               description: details.trimmingCharacters(in: .whitespacesAndNewlines))
        do {
            _ = try await NetworkManager.shared.saveEvent(input, id: event?.id)
            onSave()
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private struct EventIdeasView: View {
    let event: EventRecord
    @State private var ideas: [GiftIdea] = []
    @State private var working = false
    @State private var error: String?

    private var acceptedGuestCount: Int {
        event.invitations?.filter { $0.status == .accepted }.count ?? 0
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                eventContext
                if !ideas.isEmpty {
                    HStack {
                        Spacer(minLength: 20)
                        Text("Help me plan \(event.title).")
                            .padding(12)
                            .background(EvanescentStyle.paper, in: .rect(cornerRadius: 16))
                            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(EvanescentStyle.border) }
                    }
                    assistantLabel("Evanescent planning assistant")
                    ForEach(ideas) { idea in
                        SuggestionCard(idea: idea, canPlanGift: false, onChange: updateIdea)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 8)
                            .background(EvanescentStyle.paper, in: .rect(cornerRadius: 20))
                            .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(EvanescentStyle.border) }
                    }
                }
                if working { ProgressView("Finding ideas…") }
                if let error {
                    Text(error).foregroundStyle(EvanescentStyle.muted)
                    if ideas.isEmpty {
                        Button("Retry loading ideas") { Task { await load(generate: false) } }
                    }
                }
            }
            .foregroundStyle(EvanescentStyle.ink)
            .frame(maxWidth: 540)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .background(EvanescentStyle.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            Button {
                Task { await load(generate: true) }
            } label: {
                HStack(spacing: 7) {
                    Image("DesignIdeasRetry").renderingMode(.template)
                        .accessibilityHidden(true)
                    Text(ideas.isEmpty ? "Get event ideas" : "Try another plan")
                        .font(EvanescentStyle.font(15, .bold, relativeTo: .headline))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .frame(minHeight: 44)
                .foregroundStyle(.white)
                .background(EvanescentStyle.ideaButton, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(working)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(EvanescentStyle.background)
        }
        .navigationTitle("Get Ideas")
        .task { await load(generate: false) }
    }

    private var eventContext: some View {
        VStack(alignment: .leading, spacing: 6) {
            assistantLabel(event.title)
            HStack {
                Text(event.dateLabel)
                if acceptedGuestCount > 0 {
                    Text("· \(acceptedGuestCount) confirmed")
                }
            }
            .font(.subheadline)
            .foregroundStyle(EvanescentStyle.muted)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(EvanescentStyle.paper, in: Capsule())
        }
        .padding(14)
        .background(EvanescentStyle.ideaBackground, in: .rect(cornerRadius: 22))
    }

    private func assistantLabel(_ title: String) -> some View {
        HStack(spacing: 7) {
            Image("DesignIdeasSparkles").renderingMode(.template)
                .accessibilityHidden(true)
            Text(title).font(EvanescentStyle.font(14, .bold, relativeTo: .subheadline))
        }
        .foregroundStyle(EvanescentStyle.ideaInk)
    }

    private func updateIdea(_ updated: GiftIdea) {
        if updated.status == "dismissed" {
            ideas.removeAll { $0.id == updated.id }
        } else if let index = ideas.firstIndex(where: { $0.id == updated.id }) {
            ideas[index] = updated
        }
    }

    private func load(generate: Bool) async {
        guard !working else { return }
        working = true
        error = nil
        defer { working = false }
        do {
            let batch = try await NetworkManager.shared.eventIdeas(eventID: event.id, generate: generate,
                                                                   refresh: !ideas.isEmpty)
            try Task.checkCancellation()
            if generate {
                let displayed = Set(ideas.map(\.id))
                ideas.append(contentsOf: batch.filter { !displayed.contains($0.id) })
            } else {
                ideas = batch
            }
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }
}
