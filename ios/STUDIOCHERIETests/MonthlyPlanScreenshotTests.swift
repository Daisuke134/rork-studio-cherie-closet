import XCTest
import SwiftUI
import StoreKitTest
import Vision
@testable import STUDIOCHERIE

@MainActor
final class MonthlyPlanScreenshotTests: XCTestCase {
    func testMonthlyPlanScreenForAppReview() async throws {
        let configuration = try XCTUnwrap(Bundle(for: MonthlyPlanScreenshotTests.self).url(forResource: "Closet", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: configuration)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        XCTAssertTrue(session.disableDialogs)
        defer { session.clearTransactions() }

        let store = ClosetSubscriptionStore()
        await store.load()
        let product = try XCTUnwrap(store.product)
        XCTAssertEqual(product.price, Decimal(210))
        XCTAssertTrue(product.displayPrice.contains("¥") || product.displayPrice.contains("￥"))
        XCTAssertFalse(store.hasSubscription)

        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        let window = try XCTUnwrap(windows.first(where: \.isKeyWindow))
        let originalRoot = window.rootViewController
        defer {
            window.rootViewController = originalRoot
            window.makeKeyAndVisible()
        }
        window.rootViewController = UIHostingController(rootView: ClosetSubscriptionView().environment(store))
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        await Task.yield()

        let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            XCTAssertTrue(window.drawHierarchy(in: window.bounds, afterScreenUpdates: true))
        }
        let attachment = XCTAttachment(image: image)
        attachment.name = "closet-monthly-plan"
        attachment.lifetime = .keepAlways
        add(attachment)

        let request = VNRecognizeTextRequest()
        request.recognitionLanguages = ["ja-JP", "en-US"]
        try VNImageRequestHandler(cgImage: XCTUnwrap(image.cgImage)).perform([request])
        XCTAssertTrue(request.results?.contains { $0.topCandidates(1).first?.string.contains("210") == true } == true)
    }
}
