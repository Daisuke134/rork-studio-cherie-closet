//
//  PhotoPickerButton.swift
//

import SwiftUI
import PhotosUI

struct PhotoPickerButton<Label: View>: View {
    @Binding var imageData: Data?
    @State private var selection: PhotosPickerItem?
    @ViewBuilder var label: () -> Label

    var body: some View {
        PhotosPicker(selection: $selection, matching: .images, photoLibrary: .shared()) {
            label()
        }
        .onChange(of: selection) { _, new in
            guard let new else { return }
            Task {
                if let data = try? await new.loadTransferable(type: Data.self) {
                    let processed = await Self.compress(data)
                    await MainActor.run { imageData = processed }
                }
            }
        }
    }

    nonisolated static func compress(_ data: Data) async -> Data {
        guard let image = UIImage(data: data) else { return data }
        let maxDim: CGFloat = 1400
        let size = image.size
        let scale = min(1, maxDim / max(size.width, size.height))
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
        return resized.jpegData(compressionQuality: 0.82) ?? data
    }
}

struct ItemImage: View {
    let data: Data?
    var fallbackSymbol: String = "photo"

    var body: some View {
        if let data, let ui = UIImage(data: data) {
            Image(uiImage: ui)
                .resizable()
                .aspectRatio(contentMode: .fill)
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
