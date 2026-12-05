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
            Button("服のデータを保存する", action: export)
            Button("保存した服のデータを読み込む") { importing = true }
            Text("写真と登録した情報をまとめて保存します。機種変更のときに読み込めば元に戻ります。")
                .font(.footnote)
                .foregroundStyle(Theme.inkMute)
        }
        .fileExporter(isPresented: $exporting, document: document,
                      contentType: .json, defaultFilename: "Studio-Cherie-Closet") { result in
            document = nil
            if case .failure(let error) = result { show("保存できませんでした。\(error.localizedDescription)") }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
            do {
                guard let url = try result.get().first else { return }
                let accessing = url.startAccessingSecurityScopedResource()
                defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                let count = try ClosetBackup.restore(Data(contentsOf: url), into: modelContext)
                show(count == 0 ? "追加できる服はありませんでした。" : "\(count)点の服を読み込みました。")
            } catch {
                show("読み込めませんでした。\(error.localizedDescription)")
            }
        }
        .alert("服のデータ", isPresented: $showingResult) {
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
            show("保存できませんでした。\(error.localizedDescription)")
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
