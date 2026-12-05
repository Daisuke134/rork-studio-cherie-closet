import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ClosetBackupControls: View {
    @Environment(\.modelContext) private var modelContext
    @State private var document: BackupDocument?
    @State private var exporting = false
    @State private var importing = false
    @State private var showingResult = false
    @State private var message = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button("アイテムを保存する", action: export)
            Button("保存したアイテムを戻す") { importing = true }
            Text("アイテムと写真が入ったファイルです。大切に保管してください。")
                .font(.footnote)
                .foregroundStyle(Theme.inkMute)
        }
        .fileExporter(isPresented: $exporting, document: document,
                      contentType: .json, defaultFilename: "Studio-Cherie-Closet") { result in
            document = nil
            if case .failure = result { show("アイテムを保存できませんでした。") }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
            do {
                guard let url = try result.get().first else { return }
                let accessing = url.startAccessingSecurityScopedResource()
                defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                let count = try ClosetBackup.restore(Data(contentsOf: url), into: modelContext)
                show(count == 0 ? "追加できるアイテムはありませんでした。" : "\(count)点のアイテムを戻しました。")
            } catch {
                show("アイテムを戻せませんでした。保存したファイルを確認してください。")
            }
        }
        .alert("アイテムの保存", isPresented: $showingResult) {
            Button("閉じる", role: .cancel) {}
        } message: {
            Text(message)
        }
    }

    private func export() {
        do {
            document = BackupDocument(data: try ClosetBackup.export(from: modelContext))
            exporting = true
        } catch {
            show("保存するファイルを作成できませんでした。")
        }
    }

    private func show(_ text: String) {
        message = text
        showingResult = true
    }
}

private struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
