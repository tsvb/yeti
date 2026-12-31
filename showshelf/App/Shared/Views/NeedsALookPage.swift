import ShowKit
import SwiftUI

/// One show and one question at a time. Nothing is saved until the show's last question is settled.
struct NeedsALookPage: View {
    @Environment(ShelfModel.self) private var app
    @State private var skipped: Set<String> = []
    /// Questions already settled, per show, so leaving and coming back does not start over.
    @State private var steps: [String: Int] = [:]
    @AccessibilityFocusState private var isQuestionFocused: Bool

    private var waiting: [ShelfShow] { app.needsALook }
    private var current: ShelfShow? { waiting.first { !skipped.contains($0.id) } }

    var body: some View {
        Group {
            if let item = current {
                ScrollView { card(item).frame(maxWidth: 560).padding(24).frame(maxWidth: .infinity) }
            } else if waiting.isEmpty {
                ContentUnavailableView("Nothing Needs a Look", systemImage: "checkmark.circle", description: Text("Every show is sorted."))
            } else {
                ContentUnavailableView {
                    Label("That’s All for Now", systemImage: "clock")
                } description: {
                    Text("\(waiting.count) shows are waiting for you.")
                } actions: {
                    Button("Go Through Them Again") { skipped = [] }
                }
            }
        }
        .navigationTitle("Needs a Look")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .accessibilityIdentifier("needs-a-look")
    }

    private func card(_ item: ShelfShow) -> some View {
        let questions = LookQuestions.all(for: item.show)
        let step = min(steps[item.id] ?? 0, max(questions.count - 1, 0))
        let question = questions.isEmpty ? nil : questions[step]
        return VStack(alignment: .leading, spacing: 20) {
            Text("\(waiting.count) shows to look at").font(.subheadline).foregroundStyle(.secondary)
            ShowLabel(item: item, isRuled: true).padding(16).card()
            VStack(alignment: .leading, spacing: 6) {
                Text(question?.text ?? String(localized: "Does this look right?"))
                    .font(.title2.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($isQuestionFocused)
                    .accessibilityIdentifier("question")
                if questions.count > 1 {
                    Text("Question \(step + 1) of \(questions.count)").font(.footnote).foregroundStyle(.secondary)
                }
            }
            VStack(spacing: 10) {
                ForEach(question?.choices ?? [], id: \.self) { choice in
                    Button { settle(item, with: choice.answer, step: step, of: questions.count) } label: { wide(Text(choice.label)) }
                }
                Button { confirm(item) } label: { wide(Text("It’s right as it is")) }.accessibilityIdentifier("right-as-is")
                Button { app.sheet = .edit(item.id) } label: { wide(Text("Let me type it…")) }.accessibilityIdentifier("type-it")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            Button("Ask Me Later") {
                skipped.insert(item.id)
                isQuestionFocused = true
            }
            .buttonStyle(.borderless)
            .frame(minHeight: 44)
            .accessibilityIdentifier("ask-later")
            clues(item)
        }
        .id(item.id)
    }

    private func wide(_ label: Text) -> some View {
        label.multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
    }

    private func clues(_ item: ShelfShow) -> some View {
        GroupBox("What We Found") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(item.show.folders, id: \.self) { Label($0, systemImage: "folder") }
                if let text = item.show.textFile { Label(text, systemImage: "doc.text") }
                Divider()
                ForEach(item.show.tracks, id: \.number) { track in
                    HStack(alignment: .firstTextBaseline) {
                        Text(verbatim: "\(track.number)").font(.trackNumber).foregroundStyle(.secondary)
                        Text(ShelfText.title(track)).foregroundStyle(track.title.value == nil ? .secondary : .primary)
                        Spacer()
                        Text(ShelfText.clock(track.seconds)).monospacedDigit().foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(6)
        }
    }

    private func settle(_ item: ShelfShow, with answer: LookQuestion.Answer, step: Int, of count: Int) {
        var edit = app.lookDrafts[item.id] ?? app.savedEdit(for: item.id) ?? ShowEdit()
        LookQuestions.apply(answer, to: &edit)
        if step + 1 < count {
            app.lookDrafts[item.id] = edit
            steps[item.id] = step + 1
        } else {
            edit.isConfirmed = true
            app.apply(edit, to: item.id)
        }
        isQuestionFocused = true
    }

    /// Settles this whole show, keeping any answers already given.
    private func confirm(_ item: ShelfShow) {
        var edit = app.lookDrafts[item.id] ?? app.savedEdit(for: item.id) ?? ShowEdit()
        edit.isConfirmed = true
        app.apply(edit, to: item.id)
        isQuestionFocused = true
    }
}
