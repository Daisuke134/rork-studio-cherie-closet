//
//  PhotoPickerButton.swift
//

import SwiftUI
import PhotosUI
import AVFoundation

struct PhotoPickerButton<Label: View>: View {
    @Binding var imageData: Data?
    @Binding var isProcessing: Bool
    var removesBackground: Bool
    @State private var selection: PhotosPickerItem?
    @State private var isLoading = false
    @State private var showsSource = false
    @State private var keepBackground = false
    @State private var showsLibrary = false
    @State private var showsCamera = false
    @State private var errorMessage: String?
    var label: () -> Label

    init(imageData: Binding<Data?>, removesBackground: Bool = false,
         isProcessing: Binding<Bool> = .constant(false), @ViewBuilder label: @escaping () -> Label) {
        self._imageData = imageData
        self._isProcessing = isProcessing
        self.removesBackground = removesBackground
        self.label = label
    }

    var body: some View {
        Button {
            keepBackground = false
            if removesBackground { showsSource = true } else { showsLibrary = true }
        } label: {
            label()
        }
        .disabled(isLoading)
        .overlay {
            if isLoading {
                ProgressView(removesBackground && !keepBackground ? tr("背景を白にしています…") : tr("写真を読み込んでいます…"))
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .confirmationDialog("服の写真を登録", isPresented: $showsSource, titleVisibility: .visible) {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button("撮影する") {
                    Task {
                        let granted = await AVCaptureDevice.requestAccess(for: .video)
                        if granted { showsCamera = true }
                        else { errorMessage = tr("設定アプリでカメラの使用を許可するか、写真から選んでください。") }
                    }
                }
            }
            Button("写真から選ぶ") { showsLibrary = true }
            Button("背景を残して写真を選ぶ") {
                keepBackground = true
                showsLibrary = true
            }
        } message: {
            Text("服を1点ずつ撮ると、背景を自動で白にできます。")
        }
        .tint(Theme.paperDeep)
        .photosPicker(isPresented: $showsLibrary, selection: $selection, matching: .images)
        .fullScreenCover(isPresented: $showsCamera) {
            ClothingCamera { image in
                guard let data = image.jpegData(compressionQuality: 1) else {
                    errorMessage = tr("写真を読み込めませんでした。もう一度撮影してください。")
                    return
                }
                Task { await process(data) }
            }
            .ignoresSafeArea()
        }
        .alert("写真を登録できません", isPresented: Binding(
            get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
        )) {
            Button("閉じる", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .onChange(of: selection) { _, new in
            guard let new else { return }
            Task {
                setProcessing(true)
                defer { setProcessing(false); selection = nil }
                do {
                    guard let data = try await new.loadTransferable(type: Data.self) else {
                        throw PhotoProcessor.ProcessingError.invalidImage
                    }
                    await process(data)
                } catch {
                    errorMessage = tr("写真を読み込めませんでした。別の写真を選んでください。")
                }
            }
        }
    }

    private func setProcessing(_ value: Bool) {
        isLoading = value
        isProcessing = value
    }

    private func process(_ data: Data) async {
        setProcessing(true)
        defer { setProcessing(false) }
        let removesBackground = self.removesBackground && !keepBackground
        do {
            let processed = try await Task.detached(priority: .userInitiated) {
                try PhotoProcessor.process(data, removesBackground: removesBackground)
            }.value
            imageData = processed
        } catch {
            errorMessage = (error as? PhotoProcessor.ProcessingError)?.errorDescription
                ?? tr("背景を白にできませんでした。服を1点ずつ、背景と色が異なる場所で撮り直してください。")
        }
    }
}

private struct ClothingCamera: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    var onCapture: (UIImage) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ClothingCamera
        init(parent: ClothingCamera) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            parent.dismiss()
            if let image = info[.originalImage] as? UIImage { parent.onCapture(image) }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

struct ItemImage: View {
    let data: Data?
    var fallbackSymbol: String = "photo"
    var contentMode: ContentMode = .fill

    var body: some View {
        if let data, let ui = UIImage(data: data) {
            Image(uiImage: ui)
                .resizable()
                .aspectRatio(contentMode: contentMode)
                .allowsHitTesting(false)
        } else {
            ZStack {
                LinearGradient(
                    colors: [Theme.paperDeep, Theme.card],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                Image(systemName: fallbackSymbol)
                    .font(.system(size: 28, weight: .ultraLight))
                    .foregroundStyle(Theme.inkMute)
            }
            .allowsHitTesting(false)
        }
    }
}

struct GarmentPhotoField: View {
    @Binding var imageData: Data?
    @Binding var isProcessing: Bool

    var body: some View {
        VStack(spacing: 8) {
            PhotoPickerButton(imageData: $imageData, removesBackground: true, isProcessing: $isProcessing) {
                (imageData == nil ? Theme.card : Color.white)
                    .aspectRatio(3.0 / 4.0, contentMode: .fit)
                    .frame(maxWidth: 300)
                    .overlay {
                        if let imageData {
                            ItemImage(data: imageData, contentMode: .fit)
                        } else {
                            VStack(spacing: 8) {
                                Image(systemName: "camera").font(.title)
                                Text("撮影・写真を選ぶ").font(.body)
                                Text("服を1点ずつ撮影すると背景が白になります")
                                    .font(.footnote).multilineTextAlignment(.center)
                            }
                            .foregroundStyle(Theme.inkSoft)
                            .padding(.horizontal, 16)
                        }
                    }
                    .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.hairline, lineWidth: 0.5) }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(imageData == nil ? tr("撮影・写真を選ぶ") : tr("写真を変更"))
            if imageData != nil && !isProcessing {
                Text("この状態で保存されます")
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
