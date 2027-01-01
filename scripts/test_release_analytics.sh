#!/bin/sh
# Compile the real manager against an offline SDK double. No app settings or keys.
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
cleanup() {
    for file in "$tmp"/*; do
        if [ -f "$file" ]; then unlink "$file"; fi
    done
    rmdir "$tmp"
}
trap cleanup EXIT
cat > "$tmp/Mixpanel.swift" <<'SWIFT'
public typealias MixpanelType = Any
public final class Mixpanel {
    public static var calls = 0
    public static var events: [String] = []
    public static var lastProperties: [String: Any] = [:]
    public static func initialize(token: String, trackAutomaticEvents: Bool) { calls += 1 }
    public static func mainInstance() -> Mixpanel { calls += 1; return Mixpanel() }
    public var loggingEnabled = false
    public let distinctId = "test"
    public func registerSuperProperties(_ props: [String: Any]) {}
    public func track(event: String, properties: [String: Any]) {
        Mixpanel.calls += 1
        Mixpanel.events.append(event)
        Mixpanel.lastProperties = properties
    }
}
SWIFT
cat > "$tmp/main.swift" <<'SWIFT'
import Mixpanel
import Foundation

let manager = AnalyticsManager.shared
manager.configure(token: "invalid-test-input")
manager.track("app_opened")
for offered in [true, false, nil] as [Bool?] {
    manager.trackPurchaseStarted(productId: "test", price: 1, currency: "JPY", period: "month",
                                 freeTrialOffered: offered)
    #if DEBUG
    let props = Mixpanel.lastProperties
    guard props["trial_eligible"] == nil,
          (props["free_trial_offered"] as? Bool) == offered,
          (props["product_id"] as? String) == "test" else { exit(1) }
    #endif
}
#if DEBUG
guard manager.isConfigured,
      Mixpanel.events == ["app_opened", "purchase_started", "purchase_started", "purchase_started"]
else { exit(1) }
#else
print("Release SDK calls: \(Mixpanel.calls)")
guard !manager.isConfigured, manager.distinctId == nil, Mixpanel.calls == 0 else { exit(1) }
#endif
SWIFT
swiftc -parse-as-library -emit-module -emit-object -module-name Mixpanel "$tmp/Mixpanel.swift" \
    -emit-module-path "$tmp/Mixpanel.swiftmodule" -o "$tmp/Mixpanel.o"
check() {
    swiftc "$@" -I "$tmp" "$tmp/Mixpanel.o" ios/STUDIOCHERIE/Services/AnalyticsManager.swift \
        "$tmp/main.swift" -o "$tmp/check"
    "$tmp/check"
}
check -D DEBUG
check -O
