"""Offline, simulator-only offer check for Xcode 26. No app launch or purchases.

Run python3 scripts/test_storekit_offers.py <dedicated-iPhone-simulator-UDID>.
Use --prepare-only to check the generated package without Apple frameworks.
"""
import argparse
import json
from pathlib import Path
import re
import subprocess
import tempfile
from uuid import UUID

ROOT = Path(__file__).resolve().parents[1]

MANIFEST = """// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "OfferCheck", platforms: [.iOS("18.0")],
    products: [.library(name: "OfferCheck", targets: ["OfferCheck"])],
    targets: [
        .target(name: "OfferCheck"),
        .testTarget(name: "OfferCheckTests", dependencies: ["OfferCheck"],
                    resources: [.copy("Offers.storekit")])
    ])
"""

TEST = """import XCTest
import StoreKit
import StoreKitTest
import OfferCheck

final class OfferCheckTests: XCTestCase {
    @MainActor func testLocalProducts() async throws {
        let file = try XCTUnwrap(Bundle.module.url(forResource: "Offers", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: file)
        defer { session.resetToDefaultState() }
        let ids = ["regular", "free", "discount"].map { "example.cherie.test." + $0 }
        let products = try await Product.products(for: ids)
        XCTAssertEqual(products.count, ids.count)
        XCTAssertEqual(Set(products.map(\\.id)), Set(ids))
        for product in products {
            let mode = try XCTUnwrap(product.subscription).introductoryOffer?.paymentMode
            switch product.id {
            case ids[0]: XCTAssertNil(mode)
            case ids[1]: XCTAssertEqual(mode, .freeTrial)
            case ids[2]: XCTAssertEqual(mode, .payAsYouGo)
            default: XCTFail("Unexpected product")
            }
            XCTAssertEqual(freeTrialOffered(product), product.id == ids[1])
        }
    }
}
"""


def prepare(folder):
    # Compile the actual purchase_started argument against Apple's Product type.
    source = (ROOT / "ios/STUDIOCHERIE/Services/ClosetSubscriptionStore.swift").read_text()
    expression, = re.findall(r"^\s*freeTrialOffered: (product\.subscription[^\n]+)$", source, re.M)
    module = folder / "Sources/OfferCheck"
    tests = folder / "Tests/OfferCheckTests"
    module.mkdir(parents=True)
    tests.mkdir(parents=True)
    (folder / "Package.swift").write_text(MANIFEST)
    (module / "Offer.swift").write_text(
        "import StoreKit\npublic func freeTrialOffered(_ product: Product) -> Bool? {\n"
        f"    {expression}\n}}\n"
    )
    (tests / "OfferCheckTests.swift").write_text(TEST)
    # Use only local test identifiers. No App Store Connect configuration.
    config = json.loads((ROOT / "ios/STUDIOCHERIETests/Closet.storekit").read_text())
    config["identifier"] = "LocalOfferCheck"
    group, = config["subscriptionGroups"]
    base, = group["subscriptions"]
    group.update(id="test-group", subscriptions=[])
    for n, (name, mode) in enumerate([("regular", None), ("free", "free"),
                                      ("discount", "payAsYouGo")], 1):
        item = dict(base, groupNumber=n, internalID=f"local-{name}", referenceName=name,
                    subscriptionGroupID=group["id"], productID=f"example.cherie.test.{name}")
        item.pop("introductoryOffer", None)
        if mode:
            offer = dict(internalID=f"local-offer-{name}", paymentMode=mode,
                         subscriptionPeriod="P1M", numberOfPeriods=1)
            if name == "discount":
                offer["displayPrice"] = "100"
            item["introductoryOffer"] = offer
        group["subscriptions"].append(item)
    (tests / "Offers.storekit").write_text(json.dumps(config, indent=2))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("simulator", nargs="?", type=UUID)
    parser.add_argument("--prepare-only", action="store_true")
    args = parser.parse_args()
    if not args.prepare_only and not args.simulator:
        parser.error("Supply a dedicated iPhone simulator UDID.")
    with tempfile.TemporaryDirectory(prefix="cherie-offers-") as tmp:
        folder = Path(tmp)
        prepare(folder)
        if args.prepare_only:
            subprocess.run(["swift", "package", "describe"], cwd=folder, check=True)
            return
        subprocess.run(["sh", "scripts/test_release_analytics.sh"], cwd=ROOT, check=True)
        results = folder / "Offers.xcresult"
        subprocess.run([
            "xcodebuild", "test", "-scheme", "OfferCheck",
            "-destination", f"platform=iOS Simulator,id={str(args.simulator).upper()}",
            "-parallel-testing-enabled", "NO", "-disableAutomaticPackageResolution",
            "-skipPackageUpdates", "-derivedDataPath", str(folder / "build"),
            "-resultBundlePath", str(results),
        ], cwd=folder, check=True)
        summary = json.loads(subprocess.check_output([
            "xcrun", "xcresulttool", "get", "test-results", "summary", "--path", str(results)
        ]))
        if summary["passedTests"] != 1 or summary["failedTests"] or summary["skippedTests"]:
            raise SystemExit("Expected one completed StoreKit test and no skips.")
        print("Verified all three local StoreKit offers.")


if __name__ == "__main__":
    main()
