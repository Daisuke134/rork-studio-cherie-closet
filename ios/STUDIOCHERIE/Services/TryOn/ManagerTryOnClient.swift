//
//  ManagerTryOnClient.swift
//  Issue #1399 — calls our relay, never the provider directly.
//

import Foundation
import UIKit

struct ManagerTryOnClient: TryOnServicing {
    let configuration: TryOnConfiguration
    var session: URLSession = .shared
    var deviceID: String = ManagerTryOnClient.currentDeviceID()

    func generate(_ request: TryOnRequest) async throws -> TryOnResult {
        guard configuration.isUsable, let baseURL = configuration.proxyBaseURL else {
            throw TryOnError.server(status: 0)
        }
        let body = try TryOnRequestBuilder.body(
            personImage: request.personImage,
            garmentImage: request.garmentImage,
            category: request.category
        )

        var urlRequest = URLRequest(url: baseURL.appending(path: "manager/tryon"))
        urlRequest.httpMethod = "POST"
        urlRequest.timeoutInterval = 75
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("Bearer \(configuration.appToken)", forHTTPHeaderField: "Authorization")
        urlRequest.setValue(deviceID, forHTTPHeaderField: "X-Client-Device")
        urlRequest.httpBody = body

        let (data, response) = try await session.data(for: urlRequest)
        guard let http = response as? HTTPURLResponse else { throw TryOnError.invalidResponse }
        switch http.statusCode {
        case 200...299:
            break
        case 429:
            throw TryOnError.quotaExceeded
        default:
            throw TryOnError.server(status: http.statusCode)
        }
        let dto = try JSONDecoder().decode(TryOnResponseDTO.self, from: data)
        return TryOnResult(imageData: try dto.imageData())
    }

    /// Stable per-install identifier for server-side rate limiting. Not an
    /// advertising ID and never combined with the photo.
    static func currentDeviceID() -> String {
        UIDevice.current.identifierForVendor?.uuidString ?? "unknown"
    }
}
