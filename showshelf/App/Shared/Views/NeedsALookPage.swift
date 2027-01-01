import ShowKit
import SwiftUI

/// One show and one question at a time. Each answer is saved as it is given; the next
/// question is whatever is still open.
struct NeedsALookPage: View {
    private var app: ShelfModel { .main }
    @State private var skipped: Set<String> = []
    /// Questions answered with "it's right", per show. The show is settled once nothing else is open.
    @State private var passed: [String: Set<Question.Topic>] = [:]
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
        let questions = open(item)
        let question = questions.first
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
                    Text("\(questions.count) questions about this show").font(.footnote).foregroundStyle(.secondary)
                }
            }
            VStack(spacing: 10) {
                ForEach(question?.choices ?? [], id: \.self) { choice in
                    Button { settle(item, with: choice.answer) } label: { wide(Text(choice.label)) }
                        .disabled(choice.answer == .regroup && !app.mayRegroup(item))
                        .accessibilityIdentifier(choice.answer == .regroup ? "regroup" : "choice")
                }
                if !isUnknown(question, in: item.show) {
                    Button { pass(item, question) } label: { wide(Text("It’s right as it is")) }.accessibilityIdentifier("right-as-is")
                }
                if let field = question.flatMap({ LookQuestions.field(for: $0.topic, in: item.show) }) {
                    Button { settle(item, asUnknown: field) } label: { wide(Text("I don’t know")) }.accessibilityIdentifier("dont-know")
                }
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

    private func open(_ item: ShelfShow) -> [LookQuestion] {
        LookQuestions.all(for: item.show, beside: app.shows).filter { !(passed[item.id]?.contains($0.topic) ?? false) }
    }

    private func isUnknown(_ question: LookQuestion?, in show: SortedShow) -> Bool {
        switch question?.topic {
        case .band: show.band.value == nil
        case .date: show.date.value == nil
        case .venue: show.place.value == nil
        default: false
        }
    }

    private func settle(_ item: ShelfShow, with answer: LookQuestion.Answer) {
        if answer == .regroup {
            app.regroup(item.id)
            isQuestionFocused = true
            return
        }
        var edit = app.savedEdit(for: item.id) ?? ShowEdit()
        LookQuestions.apply(answer, to: &edit)
        app.apply(edit, to: item.id)
        finish(item.id)
    }

    private func settle(_ item: ShelfShow, asUnknown field: ShowEdit.Field) {
        var edit = app.savedEdit(for: item.id) ?? ShowEdit()
        LookQuestions.applyUnknown(field, to: &edit)
        app.apply(edit, to: item.id)
        finish(item.id)
    }

    private func pass(_ item: ShelfShow, _ question: LookQuestion?) {
        if let question { passed[item.id, default: []].insert(question.topic) }
        finish(item.id)
    }

    /// Confirms the show when every open question has been answered one way or the other.
    private func finish(_ id: String) {
        if let item = app.needsALook.first(where: { $0.id == id }), open(item).isEmpty {
            var edit = app.savedEdit(for: id) ?? ShowEdit()
            edit.isConfirmed = true
            app.apply(edit, to: id)
        }
        isQuestionFocused = true
    }
}
