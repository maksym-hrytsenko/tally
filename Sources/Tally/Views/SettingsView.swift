import SwiftUI
import UniformTypeIdentifiers
import TallyCore
import TallyStorage

/// Theme, language, calendar, reminders and data (export, import, backups).
struct SettingsView: View {
    @Environment(TallyModel.self) private var model
    @State private var exportDocument: ExportDocument?
    @State private var showsImporter = false

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section(L("tally.settings.appearance")) {
                    Picker(L("tally.settings.theme"), selection: $model.theme) {
                        ForEach(AppTheme.allCases, id: \.self) { Text(L("tally.theme.\($0.rawValue)")).tag($0) }
                    }
                    Picker(L("tally.settings.language"), selection: $model.language) {
                        ForEach(AppLanguage.allCases, id: \.self) { Text(L("tally.language.\($0.rawValue)")).tag($0) }
                    }
                }
                Section {
                    Picker(L("tally.settings.weekStart"), selection: $model.weekStart) {
                        ForEach([2, 1, 7], id: \.self) { Text(Format.weekdaySymbol($0)).tag($0) }
                    }
                    Picker(L("tally.settings.dayEnd"), selection: $model.dayEndHour) {
                        ForEach(0...6, id: \.self) { Text(Format.time(hour: $0, minute: 0)).tag($0) }
                    }
                } header: {
                    Text(L("tally.settings.calendar"))
                } footer: {
                    Text(L("tally.settings.dayEndFooter"))
                }
                Section {
                    Toggle(L("tally.settings.reminders"), isOn: $model.remindersEnabled)
                } footer: {
                    Text(L("tally.settings.remindersFooter", ReminderScheduler.budget))
                }
                Section {
                    Toggle(L("tally.settings.eveningCheck"), isOn: $model.eveningCheck)
                    if model.eveningCheck {
                        Picker(L("tally.settings.eveningCheckHour"), selection: $model.eveningCheckHour) {
                            ForEach(18...23, id: \.self) { Text(Format.time(hour: $0, minute: 0)).tag($0) }
                        }
                    }
                } footer: {
                    Text(L("tally.settings.eveningCheckFooter", Format.time(hour: model.eveningCheckHour, minute: 0)))
                }
                .disabled(!model.remindersEnabled)
                Section {
                    Picker(L("tally.settings.water"), selection: Binding(
                        get: { model.waterHabit?.id },
                        set: { id in model.setWaterHabit(id.flatMap { id in model.habits.first { $0.id == id } }) }
                    )) {
                        Text(L("tally.settings.waterNone")).tag(UUID?.none)
                        ForEach(model.waterHabitChoices) { habit in
                            Text("\(habit.icon) \(habit.name)").tag(UUID?.some(habit.id))
                        }
                    }
                } footer: {
                    Text(L("tally.settings.waterFooter"))
                }
                Section {
                    Button { exportDocument = ExportDocument(data: model.exportJSON() ?? Data(), type: .json, name: "tally-\(model.today.key).json") } label: {
                        Label(L("tally.data.exportJSON"), systemImage: "square.and.arrow.up")
                    }
                    Button { exportDocument = ExportDocument(data: Data(model.exportCSV().utf8), type: .commaSeparatedText, name: "tally-\(model.today.key).csv") } label: {
                        Label(L("tally.data.exportCSV"), systemImage: "tablecells")
                    }
                    Button { showsImporter = true } label: {
                        Label(L("tally.data.import"), systemImage: "square.and.arrow.down")
                    }
                    NavigationLink {
                        BackupsView()
                    } label: {
                        Label(L("tally.data.backups"), systemImage: "clock.arrow.circlepath")
                    }
                } header: {
                    Text(L("tally.data.title"))
                } footer: {
                    Text(L("tally.data.footer"))
                }
                Section(L("tally.about.title")) {
                    LabeledContent(L("tally.about.storage"), value: model.isShared ? L("tally.about.shared") : L("tally.about.private"))
                    LabeledContent(L("tally.about.habits"), value: "\(model.habits.count)")
                    Text(model.isShared ? L("tally.about.widgetsOn") : L("tally.about.widgetsOff"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(L("tally.tab.settings"))
            .navigationBarTitleDisplayMode(.inline)
            .fileExporter(isPresented: Binding(get: { exportDocument != nil }, set: { if !$0 { exportDocument = nil } }),
                          document: exportDocument, contentType: exportDocument?.type ?? .json,
                          defaultFilename: exportDocument?.name) { result in
                if case .success = result { model.toast = L("tally.data.exported") }
            }
            .fileImporter(isPresented: $showsImporter, allowedContentTypes: [.json, .commaSeparatedText, .plainText]) { result in
                if case .success(let url) = result { model.importFile(url) }
            }
        }
    }
}

/// Automatic daily backups and manual ones: restore, share, delete.
struct BackupsView: View {
    @Environment(TallyModel.self) private var model
    @State private var items: [BackupManager.Item] = []
    @State private var toRestore: BackupManager.Item?

    var body: some View {
        List {
            Section {
                Button { model.backupNow(); reload() } label: {
                    Label(L("tally.data.backupNow"), systemImage: "plus.circle")
                }
            } footer: {
                Text(L("tally.data.backupsFooter", BackupManager.keep))
            }
            Section {
                if items.isEmpty {
                    Text(L("tally.data.noBackups")).foregroundStyle(.secondary)
                }
                ForEach(items) { item in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(item.date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(Localization.locale)))
                            Text(ByteCountFormatter.string(fromByteCount: Int64(item.size), countStyle: .file))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        ShareLink(item: item.url) { Image(systemName: "square.and.arrow.up") }
                            .buttonStyle(.borderless)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { toRestore = item }
                    .swipeActions {
                        Button(role: .destructive) { model.backups.delete(item); reload() } label: {
                            Label(L("tally.action.delete"), systemImage: "trash")
                        }
                    }
                }
            }
        }
        .navigationTitle(L("tally.data.backups"))
        .onAppear(perform: reload)
        .confirmationDialog(L("tally.data.restoreConfirm"), isPresented: Binding(get: { toRestore != nil }, set: { if !$0 { toRestore = nil } }),
                            titleVisibility: .visible) {
            Button(L("tally.data.restore"), role: .destructive) {
                if let item = toRestore { model.importFile(item.url) }
                toRestore = nil
                reload()
            }
        } message: {
            Text(L("tally.data.restoreMessage"))
        }
    }

    private func reload() {
        items = model.backups.list()
    }
}

/// A file for `.fileExporter`.
struct ExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText] }
    var data: Data
    var type: UTType
    var name: String

    init(data: Data, type: UTType, name: String) {
        self.data = data
        self.type = type
        self.name = name
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
        type = configuration.contentType
        name = ""
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
