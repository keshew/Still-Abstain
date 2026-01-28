import SwiftUI


#Preview {
    RootTabView()
        .environmentObject(ChallengesViewModel())
}

import SwiftUI

import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            NavigationStack {
                ChallengesListView()
            }
            .tabItem {
                Label("Challenges", systemImage: "list.bullet")
            }

            NavigationStack {
                TemplatesView()
            }
            .tabItem {
                Label("Templates", systemImage: "sparkles")
            }

            NavigationStack {
                InsightsView()
            }
            .tabItem {
                Label("Insights", systemImage: "chart.bar")
            }

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label("Settings", systemImage: "gearshape")
            }
        }
    }
}

import SwiftUI

struct InsightsView: View {
    @EnvironmentObject private var vm: ChallengesViewModel
    @State private var now = Date()

    var body: some View {
        List {
            Section("Overview") {
                statRow("Challenges", "\(vm.challenges.count)", systemImage: "flag")
                statRow("Total resets", "\(vm.challenges.reduce(0) { $0 + $1.resetCount() })", systemImage: "arrow.counterclockwise")
            }

            Section("Streaks") {
                statRow("Longest current streak", longestCurrentText, systemImage: "flame")
                statRow("Best streak ever", bestEverText, systemImage: "trophy")
            }

            Section {
                Text("All stats are calculated locally on your device.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
        .navigationTitle("Insights")
        .onAppear {
            // lightweight refresh so streaks feel “alive”
            Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
                now = Date()
            }
        }
    }

    private var longestCurrentText: String {
        let maxSeconds = vm.challenges.map { $0.currentStreakDuration(from: now) }.max() ?? 0
        return format(daysHours: maxSeconds)
    }

    private var bestEverText: String {
        let maxSeconds = vm.challenges.map { $0.bestStreakDuration(from: now) }.max() ?? 0
        return format(daysHours: maxSeconds)
    }

    private func format(daysHours seconds: TimeInterval) -> String {
        let s = Int(seconds)
        let days = s / 86400
        let hours = (s % 86400) / 3600
        return "\(days)d \(hours)h"
    }

    private func statRow(_ title: String, _ value: String, systemImage: String) -> some View {
        HStack {
            Label(title, systemImage: systemImage)
            Spacer()
            Text(value)
                .foregroundColor(.secondary)
        }
    }
}


struct TemplatesView: View {
    @EnvironmentObject private var vm: ChallengesViewModel

    private let templates: [(title: String, emoji: String, goal: Int?)] = [
        ("No sugar", "🍭", 14),
        ("No social media after 10 PM", "📵", 7),
        ("No impulse shopping", "🛒", 30),
        ("No caffeine after 2 PM", "☕️", 14),
        ("No junk food", "🍔", 21),
        ("No gaming on weekdays", "🎮", 30)
    ]

    var body: some View {
        List {
            Section {
                Text("Tap a template to create a new challenge instantly.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            Section("Templates") {
                ForEach(templates, id: \.title) { t in
                    Button {
                        vm.add(title: t.title, emoji: t.emoji, startDate: Date(), goalDays: t.goal)
                    } label: {
                        HStack(spacing: 12) {
                            Text(t.emoji).font(.system(size: 28))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(t.title).font(.headline)
                                if let g = t.goal {
                                    Text("Goal: \(g) days").font(.subheadline).foregroundColor(.secondary)
                                } else {
                                    Text("No goal").font(.subheadline).foregroundColor(.secondary)
                                }
                            }
                            Spacer()
                            Image(systemName: "plus.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 6)
                    }
                }
            }
        }
        .navigationTitle("Templates")
    }
}


import StoreKit
import UIKit


struct SettingsView: View {
    var body: some View {
        Form {
            Section("About") {
                Text("This app is for personal challenges and self-tracking. It does not provide medical advice or treatment.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            Section("Privacy") {
                NavigationLink {
                    PrivacyView()
                } label: {
                    Label("Privacy Policy", systemImage: "hand.raised")
                }
            }

            Section("Support") {
                NavigationLink {
                    FAQView()
                } label: {
                    Label("FAQ", systemImage: "questionmark.circle")
                }

                Link(destination: supportURL) {
                    Label("Contact Support", systemImage: "envelope")
                }

                Button {
                    rateApp()
                } label: {
                    Label("Rate the App", systemImage: "star")
                }
            }
        }
        .navigationTitle("Settings")
    }

    private func rateApp() {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }) else {
            return
        }

        SKStoreReviewController.requestReview(in: scene)
    }


    private var supportURL: URL {
        URL(string: "https://docs.google.com/document/d/e/2PACX-1vTdNUzZ5bi0aw-ut1uHhGDRAFkmFt1hBpgfwx7T3RrZ0iWRd0IwvEOGvvEQpHAWrQI5Z_935Ua9jO_a/pub")!
    }
}

import SwiftUI

struct PrivacyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Privacy Policy")
                    .font(.title2).bold()

                Text("""
We respect your privacy.

• The app does not collect personal data.
• All data is stored locally on your device (UserDefaults).
• No analytics, tracking, or third-party SDKs are used.
• Your challenges are never uploaded or shared.

Deleting the app removes all stored data from your device.
""")
                .foregroundColor(.secondary)

                Spacer(minLength: 30)
            }
            .padding()
        }
        .navigationTitle("Privacy")
        .navigationBarTitleDisplayMode(.inline)
    }
}

import SwiftUI

struct FAQView: View {
    var body: some View {
        List {
            faq("How do resets work?",
                "When you reset a challenge, a new streak starts from that moment. Your previous streaks remain in history.")

            faq("Is my data synced or backed up?",
                "No. The app stores data locally on your device. There is no account and no cloud sync in this version.")

            faq("Can I track multiple challenges?",
                "Yes. You can create as many challenges as you want, each with its own streak and history.")
        }
        .navigationTitle("FAQ")
    }

    private func faq(_ q: String, _ a: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(q).font(.headline)
            Text(a).foregroundColor(.secondary)
        }
        .padding(.vertical, 6)
    }
}


struct EditChallengeView: View {
    enum Mode {
        case create
        case edit(Challenge)
    }

    @EnvironmentObject private var vm: ChallengesViewModel
    @Environment(\.dismiss) private var dismiss

    let mode: Mode

    @State private var title: String = ""
    @State private var emoji: String = "🚫"
    @State private var startDate: Date = Date()
    @State private var goalEnabled: Bool = false
    @State private var goalDays: Int = 7

    private let emojiChoices = ["🚫","📵","🍭","🛒","☕️","🍔","🎮","🧁","🗣️","💸","🍺","🧠","🕒","😴","📱"]

    var body: some View {
        Form {
            Section("Challenge") {
                TextField("Title", text: $title)
                    .textInputAutocapitalization(.sentences)

                Picker("Emoji", selection: $emoji) {
                    ForEach(emojiChoices, id: \.self) { e in
                        Text(e).tag(e)
                    }
                }

                DatePicker("Start date", selection: $startDate, displayedComponents: [.date, .hourAndMinute])
            }

            Section("Goal") {
                Toggle("Enable goal", isOn: $goalEnabled)
                if goalEnabled {
                    Stepper("Days: \(goalDays)", value: $goalDays, in: 1...365)
                }
            }

            Section {
                Button(isEdit ? "Save" : "Create") {
                    save()
                }
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .navigationTitle(isEdit ? "Edit" : "New Challenge")
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Cancel") { dismiss() }
            }
        }
        .onAppear { loadInitial() }
    }

    private var isEdit: Bool {
        if case .edit = mode { return true }
        return false
    }

    private func loadInitial() {
        guard title.isEmpty else { return }
        if case .edit(let ch) = mode {
            title = ch.title
            emoji = ch.emoji
            startDate = ch.startDate
            if let g = ch.goalDays {
                goalEnabled = true
                goalDays = g
            }
        }
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let goal: Int? = goalEnabled ? goalDays : nil

        switch mode {
        case .create:
            vm.add(title: trimmed, emoji: emoji, startDate: startDate, goalDays: goal)
        case .edit(let ch):
            var updated = ch
            updated.title = trimmed
            updated.emoji = emoji
            updated.startDate = startDate
            updated.goalDays = goal
            vm.update(updated)
        }

        dismiss()
    }
}



struct ChallengeDetailView: View {
    @EnvironmentObject private var vm: ChallengesViewModel
    let challengeID: UUID

    @State private var showingEdit = false
    @State private var confirmReset = false
    @State private var now = Date()

    private var challenge: Challenge? {
        vm.challenges.first(where: { $0.id == challengeID })
    }

    var body: some View {
        Group {
            if let ch = challenge {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header(ch)
                        stats(ch)
                        history(ch)
                    }
                    .padding()
                }
                .navigationTitle(ch.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Menu {
                            Button {
                                confirmReset = true
                            } label: {
                                Label(vm.gentleWording ? "Reset streak" : "Mark relapse", systemImage: "arrow.counterclockwise")
                            }

                            Button {
                                showingEdit = true
                            } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
                .alert(vm.gentleWording ? "Reset streak?" : "Mark relapse?", isPresented: $confirmReset) {
                    Button("Cancel", role: .cancel) {}
                    Button(vm.gentleWording ? "Reset" : "Confirm", role: .destructive) {
                        vm.reset(challengeID)
                    }
                } message: {
                    Text("This will start a new streak from now.")
                }
                .sheet(isPresented: $showingEdit) {
                    NavigationStack {
                        EditChallengeView(mode: .edit(ch))
                    }
                }
                .onAppear {
                    // simple ticker for the big timer
                    Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
                        now = Date()
                    }
                }
            } else {
                Text("Challenge not found.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func header(_ ch: Challenge) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(ch.emoji)
                .font(.system(size: 56))
            Text(bigStreakText(seconds: ch.currentStreakDuration(from: now)))
                .font(.system(size: 40, weight: .bold, design: .rounded))
            Text("Started: \(ch.currentStreakStart.formatted(date: .abbreviated, time: .shortened))")
                .foregroundStyle(.secondary)
        }
    }

    private func stats(_ ch: Challenge) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Stats").font(.headline)

            let best = ch.bestStreakDuration(from: now)
            let current = ch.currentStreakDuration(from: now)

            HStack {
                statItem("Current", smallStreakText(seconds: current))
                Spacer()
                statItem("Best", smallStreakText(seconds: best))
                Spacer()
                statItem("Resets", "\(ch.resetCount())")
            }
        }
        .padding()
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func history(_ ch: Challenge) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("History").font(.headline)
            if ch.resets.isEmpty {
                Text("No resets yet.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(ch.resets.sorted(by: >).prefix(10), id: \.self) { d in
                    Text(d.formatted(date: .abbreviated, time: .shortened))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func statItem(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.headline)
        }
    }

    private func bigStreakText(seconds: TimeInterval) -> String {
        let s = Int(seconds)
        let days = s / 86400
        let hours = (s % 86400) / 3600
        let mins = (s % 3600) / 60
        return days > 0 ? "\(days)d \(hours)h" : (hours > 0 ? "\(hours)h \(mins)m" : "\(max(0, mins))m")
    }

    private func smallStreakText(seconds: TimeInterval) -> String {
        let s = Int(seconds)
        let days = s / 86400
        let hours = (s % 86400) / 3600
        return "\(days)d \(hours)h"
    }
}


struct ChallengeRowView: View {
    let challenge: Challenge

    var body: some View {
        HStack(spacing: 12) {
            Text(challenge.emoji)
                .font(.system(size: 30))

            VStack(alignment: .leading, spacing: 4) {
                Text(challenge.title)
                    .font(.headline)
                    .lineLimit(1)

                Text(streakText(seconds: challenge.currentStreakDuration()))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if let goal = challenge.goalDays {
                let days = Int(challenge.currentStreakDuration() / 86400)
                Text("\(days)/\(goal)d")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
    }

    private func streakText(seconds: TimeInterval) -> String {
        let s = Int(seconds)
        let days = s / 86400
        let hours = (s % 86400) / 3600
        let mins = (s % 3600) / 60

        if days > 0 { return "\(days)d \(hours)h" }
        if hours > 0 { return "\(hours)h \(mins)m" }
        return "\(max(0, mins))m"
    }
}


struct ChallengesListView: View {
    @EnvironmentObject private var vm: ChallengesViewModel
    @State private var showingAdd = false
    @State private var sortMode: SortMode = .longest

    enum SortMode: String, CaseIterable, Identifiable {
        case longest = "Longest streak"
        case recent = "Recent reset"
        var id: String { rawValue }
    }

    var body: some View {
        List {
            if vm.challenges.isEmpty {
                EmptyStateView(
                       title: "No Challenges",
                       systemImage: "flag",
                       message: "Create your first challenge like “No social media after 10 PM”."
                   )
                   .listRowSeparator(.hidden)
            } else {
                ForEach(vm.challenges) { ch in
                    NavigationLink {
                        ChallengeDetailView(challengeID: ch.id)
                    } label: {
                        ChallengeRowView(challenge: ch)
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            vm.reset(ch.id)
                        } label: {
                            Label(vm.gentleWording ? "Reset" : "Relapse",
                                  systemImage: "arrow.counterclockwise")
                        }
                    }
                }
                .onDelete(perform: vm.delete)
            }
        }
        .navigationTitle("Challenges")
        .toolbar(content: toolbarContent)
        .onChange(of: sortMode) { newValue in
            applySort(newValue)
        }
        .sheet(isPresented: $showingAdd) {
            NavigationStack {
                EditChallengeView(mode: .create)
            }
        }
        .onAppear {
            applySort(sortMode)
        }
    }

    @ToolbarContentBuilder
    private func toolbarContent() -> some ToolbarContent {
        ToolbarItemGroup(placement: .navigationBarLeading) {
            Menu {
                Picker("Sort", selection: $sortMode) {
                    ForEach(SortMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
            }
        }

        ToolbarItemGroup(placement: .navigationBarTrailing) {
            Button {
                showingAdd = true
            } label: {
                Image(systemName: "plus")
            }
            .accessibilityLabel("Add Challenge")
        }
    }

    private func applySort(_ mode: SortMode) {
        switch mode {
        case .longest:
            vm.sortByLongestStreak()
        case .recent:
            vm.sortByMostRecentReset()
        }
    }
}

struct EmptyStateView: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 40))
                .foregroundColor(.secondary)

            Text(title)
                .font(.headline)

            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}
