import ShowKit
import SwiftUI

/// Lines that must be true whether or not this copy of the app offers the online lookup.
enum PrivacyText {
    static func title(offersLookup: Bool) -> String {
        offersLookup ? String(localized: "Nothing leaves your devices unless you ask") : String(localized: "Nothing leaves your devices")
    }
    static func detail(offersLookup: Bool) -> String {
        offersLookup ? String(localized: "No account needed. The online lookup is optional, and off until you allow it.") : String(localized: "No account, and no internet needed.")
    }
    static func footer(offersLookup: Bool) -> String {
        offersLookup ? String(localized: "Nothing leaves your devices unless you use the online lookup. There is no account and no tracking.")
            : String(localized: "Nothing leaves your devices. There is no account and no tracking.")
    }
}

enum LookupPanelText {
    /// Plain words for how a batch ended.
    static func lines(_ ending: LookupModel.Ending, left: Int, now: Date = .now) -> [String] {
        var lines: [String] = []
        if ending.answered > 0 { lines.append(String(localized: "\(ending.answered) shows were read. What it found is marked as likely, or waits as a suggested answer.")) }
        if ending.unread > 0 { lines.append(String(localized: "\(ending.unread) shows couldn’t be looked up.")) }
        if let until = ending.until {
            let isToday = Calendar.current.isDate(until, inSameDayAs: now)
            let time = until.formatted(date: .omitted, time: .shortened)
            lines.append(isToday ? String(localized: "The lookup takes no more shows for now. You can go on today after \(time).")
                : String(localized: "The lookup takes no more shows today. You can go on after \(time) on \(until.formatted(.dateTime.weekday(.wide)))."))
            if left > 0 { lines.append(String(localized: "\(left) shows are left.")) }
        } else if let failure = ending.failure { lines.append(failure.text) }
        if lines.isEmpty { lines.append(String(localized: "Stopped. Nothing was read.")) }
        return lines
    }
}

/// Asks before anything is sent, and names what goes where. Both answers look the same, and neither is the default.
struct LookupPermissionSheet: View {
    /// Shows that go out as soon as this is allowed.
    var asked: Int
    var allow: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Allow the Online Lookup?").font(.title.weight(.semibold)).accessibilityAddTraits(.isHeader)
                    Text("For shows the app isn’t sure about, an AI model can read their text and suggest the answers. This is optional. Everything else works without it.")
                    fact("What is sent", "Names of files and folders, song lengths, tags and text notes. Notes and tags can include people’s names. Only shows with an open question are sent.", "arrow.up.doc")
                    fact("What is never sent", "Your music, artwork and corrections.", "hand.raised")
                    fact("Who receives it", "Our service, and Anthropic, the company whose AI model reads the text. Our service also gets Apple’s proof of your purchase. Anthropic does not.", "building.2")
                    fact("How long it is kept", "Anthropic may keep the text for up to 30 days. Our service keeps only counts of your lookups, until the month ends.", "clock")
                    fact("Your choice", "Shows are sent only when you press Look Up. You can turn this off in Settings at any time.", "switch.2")
                    if asked > 0 { Text("If you allow it, the \(asked) shows you just asked about are sent now.").font(.headline) }
                    HelpLinks(pages: [.privacy]).buttonStyle(.borderless).frame(minHeight: 44)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 460, alignment: .leading)
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .bottom) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { answers }
                    VStack(spacing: 12) { answers }
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .frame(maxWidth: 460)
                .padding(16)
                .frame(maxWidth: .infinity)
                .background(.bar)
            }
        }
        #if os(macOS)
        .frame(width: 540, height: 600)
        #endif
    }

    @ViewBuilder private var answers: some View {
        Button { dismiss() } label: { answer("Don’t Allow") }
            .keyboardShortcut(.cancelAction)
            .accessibilityIdentifier("lookup-refuse")
        Button {
            dismiss()
            allow()
        } label: { answer("Allow") }
            .accessibilityIdentifier("lookup-allow")
    }

    private func answer(_ text: LocalizedStringKey) -> some View { Text(text).lineLimit(1).frame(maxWidth: .infinity, minHeight: 28) }

    private func fact(_ title: LocalizedStringKey, _ detail: LocalizedStringKey, _ symbol: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).foregroundStyle(.secondary)
            }
        } icon: { Image(systemName: symbol).foregroundStyle(.tint) }
        .accessibilityElement(children: .combine)
    }
}

/// On "Needs a Look": the button, the progress and how it ended. Nothing at all in an app without the lookup.
struct LookupPanel: View {
    private var app: ShelfModel { .main }
    @State private var isAsking = false

    var body: some View {
        if let lookup = app.lookup, lookup.isRunning || lookup.waiting > 0 || lookup.ending != nil {
            VStack(alignment: .leading, spacing: 12) {
                Text("Online Lookup").font(.headline).accessibilityAddTraits(.isHeader)
                if !app.isUnlocked { offer } else if let progress = lookup.progress { running(lookup, progress) } else { idle(lookup) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(16)
            .card()
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("lookup")
            .sheet(isPresented: $isAsking) {
                LookupPermissionSheet(asked: lookup.waiting) {
                    lookup.agree()
                    lookup.start()
                }
            }
            .onChange(of: lookup.ending) { _, ending in
                if let ending { AccessibilityNotification.Announcement(LookupPanelText.lines(ending, left: lookup.waiting).joined(separator: " ")).post() }
            }
        }
    }

    @ViewBuilder private var offer: some View {
        Text("An AI model can read the file names, tags and notes of these shows and suggest the answers. It is optional, and part of the one purchase that unlocks everything.")
            .foregroundStyle(.secondary)
        Button { app.sheet = .unlock } label: { Text("See the Purchase…").frame(minHeight: 28) }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .accessibilityIdentifier("lookup-unlock")
    }

    @ViewBuilder private func running(_ lookup: LookupModel, _ progress: LookupModel.Progress) -> some View {
        ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1))) { Text("Looking up \(progress.total) shows") } currentValueLabel: {
            Text("\(progress.done) of \(progress.total)").monospacedDigit()
        }
        .accessibilityIdentifier("lookup-progress")
        Text(lookup.isPausing ? "The lookup is busy. It goes on by itself in a moment." : "You can go on answering meanwhile. The answers show when it is done.")
            .font(.callout).foregroundStyle(.secondary)
        Button { lookup.stop() } label: { Text("Stop").frame(minHeight: 28) }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .accessibilityIdentifier("lookup-stop")
    }

    @ViewBuilder private func idle(_ lookup: LookupModel) -> some View {
        if let ending = lookup.ending {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(LookupPanelText.lines(ending, left: lookup.waiting), id: \.self) { Text($0) }
            }
            .font(.callout)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("lookup-ending")
        } else {
            Text("An AI model reads the file names, tags and notes of these shows and suggests the answers.").foregroundStyle(.secondary)
        }
        if lookup.waiting > 0 {
            Button { if lookup.isOn { lookup.start() } else { isAsking = true } } label: {
                Text("Look Up \(lookup.waiting) Shows Online").frame(minHeight: 28)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .accessibilityIdentifier("lookup-start")
        }
    }
}

/// For Settings. The switch asks for permission each time it is turned on.
struct LookupSettings: View {
    private var app: ShelfModel { .main }
    /// Its own sheet, because the Mac's Settings is a window of its own.
    @State private var isAsking = false

    var body: some View {
        if let lookup = app.lookup {
            Section {
                if app.isUnlocked || lookup.isOn {
                    // The switch itself has no label in a Mac form unless it is given one.
                    Toggle("Allow the online lookup", isOn: Binding { lookup.isOn } set: { if $0 { isAsking = true } else { lookup.turnOff() } })
                        .accessibilityLabel(Text("Allow the online lookup"))
                        .accessibilityIdentifier("lookup-switch")
                        .sheet(isPresented: $isAsking) { LookupPermissionSheet(asked: 0) { lookup.agree() } }
                    if lookup.isOn {
                        LabeledContent("Lookups left this month") {
                            if let left = lookup.allowanceLeft { Text(left, format: .number).monospacedDigit() } else { Text("Shown after a lookup") }
                        }
                        .accessibilityIdentifier("lookups-left")
                    }
                } else {
                    Text("Comes with the purchase that unlocks everything.")
                }
                HelpLinks(pages: [.privacy])
            } header: { Text("Online Lookup") } footer: {
                Text("Optional. For shows with an open question, it sends names of files and folders, song lengths, tags and text notes to our service and to Anthropic, whose AI model reads them. Anthropic may keep them for up to 30 days. Your music and artwork are never sent. Turning it off stops everything that is waiting.")
            }
        }
    }
}
