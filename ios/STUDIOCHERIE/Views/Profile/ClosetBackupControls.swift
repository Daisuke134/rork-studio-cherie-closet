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
            Button("服のバックアップを書き出す", action: export)
            Button("バックアップから服を復元") { importing = true }
            Text("写真と登録情報が入ったファイルです。安全な場所に保存してください。")
                .font(.footnote)
                .foregroundStyle(Theme.inkMute)
        }
        .fileExporter(isPresented: $exporting, document: document,
                      contentType: .json, defaultFilename: "Studio-Cherie-Closet") { result in
            document = nil
            if case .failure(let error) = result { show("バックアップを書き出せませんでした。\(error.localizedDescription)") }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
            do {
                guard let url = try result.get().first else { return }
                let accessing = url.startAccessingSecurityScopedResource()
                defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                let count = try ClosetBackup.restore(Data(contentsOf: url), into: modelContext)
                show(count == 0 ? "追加できる服はありませんでした。" : "\(count)点の服を復元しました。")
            } catch {
                show("バックアップを復元できませんでした。\(error.localizedDescription)")
            }
        }
        .alert("服のバックアップ", isPresented: $showingResult) {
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
            show("バックアップを作成できませんでした。\(error.localizedDescription)")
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
