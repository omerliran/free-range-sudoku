import SudokuKit
import SwiftUI

struct SettingsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var confirmReset = false

    var body: some View {
        @Bindable var app = app
        NavigationStack {
            Form {
                Group {
                Section("Theme") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 12)], spacing: 14) {
                        ForEach(ThemeID.allCases) { t in swatch(t) }
                    }
                    .padding(.vertical, 6)
                    Picker("Appearance", selection: $app.settings.appearance) {
                        Text("Match device").tag(Appearance.system)
                        Text("Light").tag(Appearance.light)
                        Text("Dark").tag(Appearance.dark)
                    }
                    .tint(look.accent).id(look.palette)
                }
                Section {
                    Picker("Point out mistakes", selection: $app.settings.check) {
                        Text("Right away").tag(MistakeCheck.instant)
                        Text("Only repeats").tag(MistakeCheck.conflicts)
                        Text("Never").tag(MistakeCheck.off)
                    }
                    .tint(look.accent).id(look.palette)
                    Picker("Enter numbers by", selection: $app.settings.input) {
                        Text("Cell first").tag(InputMode.cellFirst)
                        Text("Number first").tag(InputMode.digitFirst)
                    }
                    .tint(look.accent).id(look.palette)
                    Toggle("Clear notes as I go", isOn: $app.settings.cleanNotes)
                    Toggle("Highlight row, column and box", isOn: $app.settings.highlightPeers)
                    Toggle("Highlight matching numbers", isOn: $app.settings.highlightSame)
                    Toggle("Show how many are left", isOn: $app.settings.showRemaining)
                    Toggle("Show the timer", isOn: $app.settings.showTimer)
                } header: { Text("Playing") } footer: {
                    Text("Starter puzzles always show right and wrong. Hold any number key to lock it, then tap cells to fill them quickly.")
                }
                Section("Feel") {
                    Toggle("Sounds", isOn: $app.settings.sound)
                    Toggle("Vibration", isOn: $app.settings.haptics)
                    Toggle("Keep the screen on", isOn: $app.settings.keepAwake)
                }
                Section {
                    LabeledContent("Version", value: AppInfo.version)
                    Link("Privacy policy", destination: AppInfo.privacy).foregroundStyle(look.accent)
                    Link("Help and source code", destination: AppInfo.source).foregroundStyle(look.accent)
                    Button("Reset \(app.profile.name)'s progress", role: .destructive) { confirmReset = true }
                } header: { Text("About") } footer: {
                    Text("\(AppInfo.name) is free and open source. It has no ads, purchases or tracking, and it collects nothing about you.")
                }
                }
                .listRowBackground(look.card)
            }
            .scrollContentBackground(.hidden)
            .background(look.background)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .alert("Reset progress?", isPresented: $confirmReset) {
                Button("Reset", role: .destructive) { app.resetProgress() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This clears \(app.profile.name)'s points, badges, stats and streak for good. Unfinished games and settings stay.")
            }
        }
    }

    private func swatch(_ t: ThemeID) -> some View {
        let l = Look(t, dark: scheme == .dark), on = app.settings.theme == t
        return Button { app.settings.theme = t } label: {
            VStack(spacing: 6) {
                HStack(spacing: 0) {
                    ForEach([(4, false), (7, true)], id: \.0) { d, entry in
                        Text(verbatim: "\(d)").font(l.digit(24, entry ? .regular : .medium)).foregroundStyle(entry ? l.accent : l.ink)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(entry ? Color(l.palette.selected) : l.board)
                    }
                }
                .frame(height: 48)
                .clipShape(.rect(cornerRadius: 8))
                .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(on ? look.accent : l.line, lineWidth: on ? 3 : 1) }
                Text(t.name).font(.caption).fontWeight(on ? .bold : .regular).foregroundStyle(look.ink).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(t.name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
