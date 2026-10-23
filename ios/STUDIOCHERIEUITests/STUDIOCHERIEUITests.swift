//
//  STUDIOCHERIEUITests.swift
//  STUDIOCHERIEUITests
//
//  Created by Rork on May 5, 2026.
//

import XCTest

final class STUDIOCHERIEUITests: XCTestCase {

    @MainActor
    func testMonthlyPlanScreenForAppReview() throws {
        let app = XCUIApplication()
        addUIInterruptionMonitor(withDescription: "Notification permission") { alert in
            let deny = alert.buttons.matching(NSPredicate(format: "label == %@ OR label == %@", "許可しない", "Don’t Allow")).firstMatch
            if deny.exists { deny.tap(); return true }
            return false
        }
        app.launch()
        if app.buttons["つづける"].waitForExistence(timeout: 5) {
            for _ in 0..<3 { app.buttons["つづける"].tap() }
            app.buttons["はじめる"].tap()
            app.buttons["クローゼットを開く"].tap()
        }
        let profile = app.buttons["プロフィール"]
        XCTAssertTrue(profile.waitForExistence(timeout: 10))
        profile.tap()
        let plan = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "月額プラン・購入を復元")).firstMatch
        for _ in 0..<3 where !plan.isHittable { app.swipeUp() }
        XCTAssertTrue(plan.waitForExistence(timeout: 5))
        plan.tap()
        let purchase = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "210")).firstMatch
        XCTAssertTrue(purchase.waitForExistence(timeout: 20))
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "closet-monthly-plan"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it's important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testExample() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        app.launch()

        // Use XCTAssert and related functions to verify your tests produce the correct results.
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
