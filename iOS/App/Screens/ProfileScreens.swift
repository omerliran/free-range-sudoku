import SudokuKit
import SwiftUI
import UniformTypeIdentifiers

/// First launch: who's playing, then whether they want the tutorial.
struct WelcomeScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look
    @State private var name = ""
    @State private var avatar = Avatar()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(AppInfo.name).font(.largeTitle.bold())
                    Text("No ads, no account, no internet needed. Just good puzzles.").font(.title3).foregroundStyle(look.soft)
                }
                .padding(.top, 48)
                VStack(alignment: .leading, spacing: 16) {
                    Text("Who's playing?").font(.title3.bold())
                    ProfileFields(name: $name, avatar: $avatar)
                    Text("You can add more people later. Everyone keeps their own games and badges on this device.")
                        .font(.footnote).foregroundStyle(look.soft)
                }
                .cardStyle()
                VStack(spacing: 10) {
                    Button("I'm new to sudoku") { start(tutorial: true) }.buttonStyle(PrimaryButton())
                    Button("I know how to play") { start(tutorial: false) }.buttonStyle(SecondaryButton())
                }
            }
            .padding(20)
            .readableWidth(520)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func start(tutorial: Bool) {
        app.addProfile(name: name.cleanName ?? "Player 1", avatar: avatar)
        if tutorial { app.showTutorial = true }
    }
}

private extension String {
    var cleanName: String? {
        let t = String(trimmingCharacters(in: .whitespacesAndNewlines).prefix(24))
        return t.isEmpty ? nil : t
    }
}

private struct ProfileFields: View {
    @Environment(\.look) private var look
    @Binding var name: String
    @Binding var avatar: Avatar

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                AvatarView(avatar: avatar, size: 56)
                TextField("Name", text: $name)
                    .textContentType(.givenName)
                    .submitLabel(.done)
                    .padding(12)
                    .background(look.background, in: .rect(cornerRadius: 10))
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 6)], spacing: 6) {
                ForEach(Avatar.symbols, id: \.self) { s in
                    Button { avatar.symbol = s } label: {
                        Image(systemName: s).font(.system(size: 20))
                            .foregroundStyle(avatar.symbol == s ? look.accent : look.soft)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(avatar.symbol == s ? look.accent.opacity(0.14) : .clear, in: .rect(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(s.replacingOccurrences(of: ".fill", with: "").replacingOccurrences(of: ".", with: " "))
                    .accessibilityAddTraits(avatar.symbol == s ? .isSelected : [])
                }
            }
            HStack(spacing: 0) {
                ForEach(Avatar.colors.indices, id: \.self) { i in
                    Button { avatar.color = i } label: {
                        Circle().fill(Color(hex: Avatar.colors[i])).frame(width: 28, height: 28)
                            .padding(4)
                            .overlay { if avatar.color == i { Circle().strokeBorder(look.ink, lineWidth: 2) } }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Color \(i + 1)")
                    .accessibilityAddTraits(avatar.color == i ? .isSelected : [])
                }
            }
        }
    }
}

struct ProfilesScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look
    @Environment(\.dismiss) private var dismiss
    @State private var editing: Profile?
    @State private var adding = false
    @State private var importing = false
    @State private var importProblem: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(spacing: 0) {
                        ForEach(app.profiles) { p in
                            if p.id != app.profiles.first?.id { Divider().padding(.leading, 74) }
                            row(p)
                        }
                    }
                    .background(look.card, in: .rect(cornerRadius: 14))
                    Button("Add a player", systemImage: "plus") { adding = true }.buttonStyle(SecondaryButton())
                    Button("Restore from a backup") { importing = true }.buttonStyle(TextButton())
                }
                .padding(16)
                .readableWidth(560)
            }
            .background(look.background)
            .navigationTitle("Players")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(item: $editing) { ProfileEditor(profile: $0).themed() }
            .sheet(isPresented: $adding) { ProfileEditor(profile: nil).themed() }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                guard case .success(let url) = result else { return }
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                do { try app.restore(Data(contentsOf: url)) } catch Storage.BackupError.newerVersion {
                    importProblem = "This backup was made by a newer version of the app. Update the app, then try again."
                } catch {
                    importProblem = "This file isn't a backup from this app."
                }
            }
            .alert("Couldn't restore", isPresented: Binding { importProblem != nil } set: { if !$0 { importProblem = nil } }) {
                Button("OK") {}
            } message: { Text(importProblem ?? "") }
        }
    }

    private func row(_ p: Profile) -> some View {
        let on = p.id == app.active
        return HStack(spacing: 0) {
            Button {
                if !on { app.switchTo(p.id) }
                dismiss()
            } label: {
                HStack(spacing: 14) {
                    AvatarView(avatar: p.avatar, size: 46)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.name).font(.headline)
                        Text("Level \(p.stats.level.number), \(p.badges.count) badges").font(.subheadline).foregroundStyle(look.soft)
                    }
                    Spacer()
                    if on { Image(systemName: "checkmark").font(.headline).foregroundStyle(look.accent) }
                }
                .padding(14)
            }
            .buttonStyle(PressableButton())
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(on ? .isSelected : [])
            Button("Edit") { editing = p }
                .buttonStyle(TextButton()).padding(.trailing, 14)
                .accessibilityLabel("Edit \(p.name)")
        }
    }
}

private struct BackupFile: Transferable {
    var name: String
    var data: Data
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { $0.data }.suggestedFileName { "\($0.name) sudoku backup.json" }
    }
}

private struct ProfileEditor: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look
    @Environment(\.dismiss) private var dismiss
    var profile: Profile?
    @State private var name: String
    @State private var avatar: Avatar
    @State private var confirmDelete = false

    init(profile: Profile?) {
        self.profile = profile
        _name = State(initialValue: profile?.name ?? "")
        _avatar = State(initialValue: profile?.avatar ?? Avatar(symbol: Avatar.symbols.randomElement()!, color: .random(in: Avatar.colors.indices)))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    ProfileFields(name: $name, avatar: $avatar).cardStyle()
                    if let profile {
                        if let data = app.backup(profile.id) {
                            ShareLink(item: BackupFile(name: profile.name, data: data), preview: SharePreview("\(profile.name)'s backup")) {
                                Label("Save a backup", systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(SecondaryButton())
                        }
                        Button("Delete this player", role: .destructive) { confirmDelete = true }
                            .font(.headline).foregroundStyle(look.error).frame(minHeight: 44)
                    }
                }
                .padding(16)
                .readableWidth(560)
            }
            .background(look.background)
            .navigationTitle(profile == nil ? "New player" : "Edit player")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(profile == nil ? "Add" : "Save") {
                        let n = name.cleanName ?? "Player \(app.profiles.count + 1)"
                        if let profile { app.update(profile.id, name: n, avatar: avatar) } else { app.addProfile(name: n, avatar: avatar) }
                        dismiss()
                    }
                }
            }
            .alert("Delete \(profile?.name ?? "")?", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) { if let profile { app.delete(profile.id) }; dismiss() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Their games, points and badges will be gone for good. Save a backup first if you might want them back.")
            }
        }
    }
}
