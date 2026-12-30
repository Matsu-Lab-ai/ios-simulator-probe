#!/bin/bash
set -eu
sw_vers
uname -m
xcodebuild -version
xcrun simctl list runtimes
TMP="$(mktemp -d)"
UDID=""
SERVER_PID=""
cleanup() {
  if [ -n "$SERVER_PID" ]; then kill "$SERVER_PID" 2>/dev/null || true; fi
  # Always print the HTTP server log: whether Safari requested
  # /next.html separates tap failure from load/recognition failure.
  # Note: the host-side curl readiness check also requests
  # /index.html, so only the /next.html marker is Safari-specific.
  if [ -f "$TMP/server.log" ]; then
    if grep -q 'GET /index.html' "$TMP/server.log"; then echo "SERVER_LOG_INDEX_GET=yes"; else echo "SERVER_LOG_INDEX_GET=no"; fi
    if grep -q 'GET /next.html' "$TMP/server.log"; then echo "SERVER_LOG_NEXT_GET=yes"; else echo "SERVER_LOG_NEXT_GET=no"; fi
    echo "HTTP_SERVER_LOG_BEGIN"
    cat "$TMP/server.log" || true
    echo "HTTP_SERVER_LOG_END"
  else
    echo "SERVER_LOG_INDEX_GET=unknown"
    echo "SERVER_LOG_NEXT_GET=unknown"
  fi
  if [ -n "$UDID" ]; then
    xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true
    if xcrun simctl delete "$UDID"; then echo CLEANUP_OK; else echo CLEANUP_FAILED; fi
  fi
  rm -rf "$TMP"
}
trap cleanup EXIT
# Validate option spellings before creating or booting a simulator.
xcodebuild -help > "$TMP/xcodebuild-help.txt" 2>&1 || true
grep -qE '^[[:space:]]*-testLanguage([[:space:]]|$)' "$TMP/xcodebuild-help.txt"
grep -qE '^[[:space:]]*-testRegion([[:space:]]|$)' "$TMP/xcodebuild-help.txt"
echo XCODE_OPTIONS_OK
xcrun simctl list -j > "$TMP/sim.json"
read -r RUNTIME DEVICETYPE <<< "$(python3 - "$TMP/sim.json" <<'PY'
import json, sys
from pathlib import Path
data = json.loads(Path(sys.argv[1]).read_text())
runtimes = sorted(
    (r for r in data["runtimes"] if r.get("isAvailable") and r.get("name", "").startswith("iOS")),
    key=lambda r: tuple(int(x) for x in r["version"].split(".")), reverse=True)
types_by_name = {t["name"]: t["identifier"] for t in data["devicetypes"]}
for r in runtimes:
    for d in data["devices"].get(r["identifier"], []):
        if d.get("isAvailable") and d["name"].startswith("iPhone"):
            t = d.get("deviceTypeIdentifier") or types_by_name.get(d["name"])
            if t:
                print(r["identifier"], t)
                sys.exit(0)
sys.exit("No available iPhone runtime/device pair")
PY
)"
echo "RUNTIME=$RUNTIME DEVICE_TYPE=$DEVICETYPE"
UDID="$(xcrun simctl create "Disposable iOS Probe" "$DEVICETYPE" "$RUNTIME")"
mkdir -p "$TMP/Probe.xcodeproj/xcshareddata/xcschemes" "$TMP/www"
cat > "$TMP/Probe.xcodeproj/project.pbxproj" <<'PBX'
// !$*UTF8*$!
{
archiveVersion = 1;
classes = {};
objectVersion = 56;
objects = {
000000000000000000000001 = { isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = App.swift; sourceTree = "<group>"; };
000000000000000000000002 = { isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = ProbeTests.swift; sourceTree = "<group>"; };
000000000000000000000006 = { isa = PBXBuildFile; fileRef = 000000000000000000000001; };
000000000000000000000007 = { isa = PBXBuildFile; fileRef = 000000000000000000000002; };
000000000000000000000003 = { isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = ProbeHost.app; sourceTree = BUILT_PRODUCTS_DIR; };
000000000000000000000004 = { isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = ProbeUITests.xctest; sourceTree = BUILT_PRODUCTS_DIR; };
000000000000000000000005 = { isa = PBXGroup; children = (000000000000000000000003, 000000000000000000000004,); name = Products; sourceTree = "<group>"; };
000000000000000000000019 = { isa = PBXGroup; children = (000000000000000000000001, 000000000000000000000002, 000000000000000000000005,); sourceTree = "<group>"; };
00000000000000000000000F = { isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = (000000000000000000000006,); runOnlyForDeploymentPostprocessing = 0; };
000000000000000000000013 = { isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = (000000000000000000000007,); runOnlyForDeploymentPostprocessing = 0; };
000000000000000000000010 = { isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; };
000000000000000000000014 = { isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; };
000000000000000000000011 = { isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; };
000000000000000000000015 = { isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; };
00000000000000000000000A = { isa = PBXContainerItemProxy; containerPortal = 000000000000000000000008; proxyType = 1; remoteGlobalIDString = 000000000000000000000009; remoteInfo = ProbeHost; };
000000000000000000000016 = { isa = PBXTargetDependency; target = 000000000000000000000009; targetProxy = 00000000000000000000000A; };
00000000000000000000000B = { isa = XCBuildConfiguration; buildSettings = { IPHONEOS_DEPLOYMENT_TARGET = 26.0; SDKROOT = iphoneos; SWIFT_VERSION = 5.0; SUPPORTED_PLATFORMS = "iphonesimulator"; TARGETED_DEVICE_FAMILY = "1"; CLANG_ENABLE_MODULES = YES; CODE_SIGNING_ALLOWED = NO; }; name = Debug; };
00000000000000000000000C = { isa = XCBuildConfiguration; buildSettings = { IPHONEOS_DEPLOYMENT_TARGET = 26.0; SDKROOT = iphoneos; SWIFT_VERSION = 5.0; SUPPORTED_PLATFORMS = "iphonesimulator"; TARGETED_DEVICE_FAMILY = "1"; CLANG_ENABLE_MODULES = YES; CODE_SIGNING_ALLOWED = NO; PRODUCT_BUNDLE_IDENTIFIER = org.example.simulatorprobe.host; PRODUCT_NAME = "$(TARGET_NAME)"; GENERATE_INFOPLIST_FILE = YES; INFOPLIST_KEY_UILaunchScreen_Generation = YES; INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES; SWIFT_OPTIMIZATION_LEVEL = "-Onone"; }; name = Debug; };
00000000000000000000000D = { isa = XCBuildConfiguration; buildSettings = { IPHONEOS_DEPLOYMENT_TARGET = 26.0; SDKROOT = iphoneos; SWIFT_VERSION = 5.0; SUPPORTED_PLATFORMS = "iphonesimulator"; TARGETED_DEVICE_FAMILY = "1"; CLANG_ENABLE_MODULES = YES; CODE_SIGNING_ALLOWED = NO; PRODUCT_BUNDLE_IDENTIFIER = org.example.simulatorprobe.uitests; PRODUCT_NAME = "$(TARGET_NAME)"; GENERATE_INFOPLIST_FILE = YES; TEST_TARGET_NAME = ProbeHost; SWIFT_OPTIMIZATION_LEVEL = "-Onone"; LD_RUNPATH_SEARCH_PATHS = "$(inherited) @executable_path/Frameworks @loader_path/Frameworks"; }; name = Debug; };
000000000000000000000018 = { isa = XCConfigurationList; buildConfigurations = (00000000000000000000000B,); defaultConfigurationIsVisible = 0; defaultConfigurationName = Debug; };
00000000000000000000000E = { isa = XCConfigurationList; buildConfigurations = (00000000000000000000000C,); defaultConfigurationIsVisible = 0; defaultConfigurationName = Debug; };
000000000000000000000012 = { isa = XCConfigurationList; buildConfigurations = (00000000000000000000000D,); defaultConfigurationIsVisible = 0; defaultConfigurationName = Debug; };
000000000000000000000009 = { isa = PBXNativeTarget; buildConfigurationList = 00000000000000000000000E; buildPhases = (00000000000000000000000F, 000000000000000000000010, 000000000000000000000011,); buildRules = (); dependencies = (); name = ProbeHost; productName = ProbeHost; productReference = 000000000000000000000003; productType = "com.apple.product-type.application"; };
000000000000000000000017 = { isa = PBXNativeTarget; buildConfigurationList = 000000000000000000000012; buildPhases = (000000000000000000000013, 000000000000000000000014, 000000000000000000000015,); buildRules = (); dependencies = (000000000000000000000016,); name = ProbeUITests; productName = ProbeUITests; productReference = 000000000000000000000004; productType = "com.apple.product-type.bundle.ui-testing"; };
000000000000000000000008 = { isa = PBXProject; attributes = { LastSwiftUpdateCheck = 2600; LastUpgradeCheck = 2600; TargetAttributes = { 000000000000000000000009 = { CreatedOnToolsVersion = 26.6; }; 000000000000000000000017 = { CreatedOnToolsVersion = 26.6; TestTargetID = 000000000000000000000009; }; }; }; buildConfigurationList = 000000000000000000000018; compatibilityVersion = "Xcode 14.0"; developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (en, Base,); mainGroup = 000000000000000000000019; productRefGroup = 000000000000000000000005; projectDirPath = ""; projectRoot = ""; targets = (000000000000000000000009, 000000000000000000000017,); };
};
rootObject = 000000000000000000000008;
}
PBX
cat > "$TMP/Probe.xcodeproj/xcshareddata/xcschemes/Probe.xcscheme" <<'SCHEME'
<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2600" version="1.7">
<BuildAction parallelizeBuildables="NO" buildImplicitDependencies="YES"><BuildActionEntries>
<BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="YES"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="000000000000000000000009" BuildableName="ProbeHost.app" BlueprintName="ProbeHost" ReferencedContainer="container:Probe.xcodeproj"/></BuildActionEntry>
<BuildActionEntry buildForTesting="YES" buildForRunning="NO" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="YES"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="000000000000000000000017" BuildableName="ProbeUITests.xctest" BlueprintName="ProbeUITests" ReferencedContainer="container:Probe.xcodeproj"/></BuildActionEntry>
</BuildActionEntries></BuildAction>
<TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES" language="en" region="US"><Testables><TestableReference skipped="NO" parallelizable="NO"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="000000000000000000000017" BuildableName="ProbeUITests.xctest" BlueprintName="ProbeUITests" ReferencedContainer="container:Probe.xcodeproj"/></TestableReference></Testables><MacroExpansion><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="000000000000000000000009" BuildableName="ProbeHost.app" BlueprintName="ProbeHost" ReferencedContainer="container:Probe.xcodeproj"/></MacroExpansion></TestAction>
<LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="000000000000000000000009" BuildableName="ProbeHost.app" BlueprintName="ProbeHost" ReferencedContainer="container:Probe.xcodeproj"/></BuildableProductRunnable></LaunchAction>
</Scheme>
SCHEME
cat > "$TMP/App.swift" <<'SWIFTAPP'
import SwiftUI

@main
struct ProbeHost: App {
    var body: some Scene {
        WindowGroup {
            Text("Disposable UI test host")
        }
    }
}
SWIFTAPP
cat > "$TMP/ProbeTests.swift" <<'SWIFTTEST'
import XCTest

final class ProbeTests: XCTestCase {
    @MainActor
    private func visibleItem(_ app: XCUIApplication, _ labels: [String]) -> XCUIElement? {
        for label in labels {
            let candidates = [app.staticTexts[label], app.cells[label], app.buttons[label], app.links[label]]
            for item in candidates where item.exists && item.isHittable {
                return item
            }
        }
        return nil
    }

    @MainActor
    func testSettingsNavigation() throws {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        XCTAssertTrue(settings.wait(for: .runningForeground, timeout: 45))
        var general = visibleItem(settings, ["General", "一般"])
        for _ in 0..<6 {
            if general != nil { break }
            settings.swipeUp()
            general = visibleItem(settings, ["General", "一般"])
        }
        guard let generalItem = general else {
            XCTFail("SETTINGS_GENERAL_NOT_FOUND")
            return
        }
        print("SETTINGS_RECOGNITION_OK")
        generalItem.tap()
        let nav = settings.navigationBars.matching(NSPredicate(format: "identifier IN %@ OR label IN %@", ["General", "一般"], ["General", "一般"])).firstMatch
        let about = settings.staticTexts.matching(NSPredicate(format: "label IN %@", ["About", "情報"])).firstMatch
        guard nav.waitForExistence(timeout: 25) || about.waitForExistence(timeout: 10) else {
            XCTFail("SETTINGS_DESTINATION_NOT_FOUND")
            return
        }
        guard about.waitForExistence(timeout: 15) else {
            XCTFail("SETTINGS_ABOUT_NOT_FOUND")
            return
        }
        print("SETTINGS_TAP_NAVIGATION_OK")
        let bar = settings.navigationBars.firstMatch
        let namedBack = bar.buttons.matching(NSPredicate(format: "label IN %@ OR identifier IN %@", ["Settings", "Back", "設定", "戻る"], ["Settings", "Back", "設定", "戻る"])).firstMatch
        if namedBack.exists && namedBack.isHittable {
            namedBack.tap()
        } else if bar.buttons.count == 1 && bar.buttons.firstMatch.isHittable {
            bar.buttons.firstMatch.tap()
        } else {
            XCTFail("SETTINGS_BACK_NOT_FOUND")
            return
        }
        guard about.waitForNonExistence(timeout: 25) else {
            XCTFail("SETTINGS_RETURN_NOT_CONFIRMED")
            return
        }
        let root = settings.staticTexts.matching(NSPredicate(format: "label IN %@", ["General", "一般"])).firstMatch
        guard root.waitForExistence(timeout: 25) else {
            XCTFail("SETTINGS_ROOT_NOT_CONFIRMED")
            return
        }
        print("SETTINGS_RETURN_OK")
    }

    @MainActor
    func testSafariNavigation() throws {
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        if #available(iOS 26.0, *) {
            safari.open(URL(string: "http://127.0.0.1:18765/index.html")!)
        } else {
            throw XCTSkip("Requires the selected iOS 26 runtime")
        }
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 45))
        let web = safari.webViews.firstMatch
        let start = web.staticTexts["Probe start"]
        let next = web.links["Probe next"]
        guard next.waitForExistence(timeout: 60), next.isHittable,
              start.exists else {
            XCTFail("SAFARI_START_NOT_FOUND")
            return
        }
        print("SAFARI_RECOGNITION_OK")
        print("SAFARI_DIAG_BEFORE_TAP start_exists=\(start.exists) next_exists=\(next.exists) next_hittable=\(next.isHittable) next_frame=\(next.frame) next_has_focus=\(next.hasFocus)")
        // Staged taps so one run identifies which method navigates:
        // 1 element tap (enlarged link area), 2 second element tap
        // (focus-stop hypothesis: first tap only focused the link),
        // 3 center-coordinate tap. Each stage waits 10s; the server
        // log marker SERVER_LOG_NEXT_GET confirms the HTTP request.
        func destinationAppeared(timeout: TimeInterval) -> Bool {
            let webCheck = safari.webViews.firstMatch
            return webCheck.links["Probe return"].waitForExistence(timeout: timeout)
        }
        var navigationVia = "none"
        print("SAFARI_TAP_STAGE=1 method=element_tap")
        next.tap()
        print("SAFARI_DIAG_AFTER_STAGE1 next_has_focus=\(safari.webViews.firstMatch.links["Probe next"].hasFocus)")
        if destinationAppeared(timeout: 10) {
            navigationVia = "element_tap"
        } else if safari.webViews.firstMatch.staticTexts["Probe start"].exists {
            print("SAFARI_TAP_STAGE=2 method=element_retap_focus_check")
            let nextRetry = safari.webViews.firstMatch.links["Probe next"]
            print("SAFARI_DIAG_BEFORE_STAGE2 next_exists=\(nextRetry.exists) next_hittable=\(nextRetry.isHittable) next_frame=\(nextRetry.frame) next_has_focus=\(nextRetry.hasFocus)")
            if nextRetry.exists && nextRetry.isHittable { nextRetry.tap() }
            if destinationAppeared(timeout: 10) {
                navigationVia = "element_retap"
            } else if safari.webViews.firstMatch.staticTexts["Probe start"].exists {
                print("SAFARI_TAP_STAGE=3 method=center_coordinate_tap")
                let nextCenter = safari.webViews.firstMatch.links["Probe next"]
                print("SAFARI_DIAG_BEFORE_STAGE3 next_exists=\(nextCenter.exists) next_hittable=\(nextCenter.isHittable) next_frame=\(nextCenter.frame) next_has_focus=\(nextCenter.hasFocus)")
                if nextCenter.exists {
                    nextCenter.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                }
                if destinationAppeared(timeout: 10) {
                    navigationVia = "center_coordinate_tap"
                }
            }
        }
        print("SAFARI_NAVIGATION_VIA=\(navigationVia)")
        // Re-acquire the WebView after navigation instead of reusing
        // the pre-tap query, so a stale reference cannot hide the
        // destination elements.
        let webAfter = safari.webViews.firstMatch
        let startAfter = webAfter.staticTexts["Probe start"]
        let nextAfter = webAfter.links["Probe next"]
        let destination = webAfter.staticTexts["Probe destination"]
        let back = webAfter.links["Probe return"]
        guard back.exists else {
            print("SAFARI_DIAG start_still_exists=\(startAfter.exists) next_still_exists=\(nextAfter.exists) destination_exists=\(destination.exists) return_exists=\(back.exists)")
            print("SAFARI_START_DISAPPEARED=\(!startAfter.exists)")
            print("SAFARI_DESTINATION_HEADING_OK=\(destination.exists)")
            print("SAFARI_RETURN_EXISTS=false")
            print("SAFARI_DIAG_TREE_BEGIN")
            print(safari.debugDescription)
            print("SAFARI_DIAG_TREE_END")
            if startAfter.exists {
                XCTFail("SAFARI_TAP_DID_NOT_NAVIGATE")
            } else if !destination.exists {
                XCTFail("SAFARI_DESTINATION_HEADING_NOT_FOUND")
            } else {
                XCTFail("SAFARI_RETURN_NOT_FOUND")
            }
            return
        }
        print("SAFARI_START_DISAPPEARED=\(!startAfter.exists)")
        print("SAFARI_RETURN_EXISTS=true")
        guard destination.waitForExistence(timeout: 10) else {
            print("SAFARI_DESTINATION_HEADING_OK=false")
            print("SAFARI_DIAG_TREE_BEGIN")
            print(safari.debugDescription)
            print("SAFARI_DIAG_TREE_END")
            XCTFail("SAFARI_DESTINATION_HEADING_NOT_FOUND")
            return
        }
        print("SAFARI_DESTINATION_HEADING_OK=true")
        let hittable = NSPredicate(format: "isHittable == true")
        let hittableExpectation = XCTNSPredicateExpectation(predicate: hittable, object: back)
        guard XCTWaiter().wait(for: [hittableExpectation], timeout: 10) == .completed else {
            print("SAFARI_RETURN_HITTABLE=false")
            print("SAFARI_DIAG_TREE_BEGIN")
            print(safari.debugDescription)
            print("SAFARI_DIAG_TREE_END")
            XCTFail("SAFARI_RETURN_NOT_HITTABLE")
            return
        }
        print("SAFARI_RETURN_HITTABLE=true")
        print("SAFARI_TAP_NAVIGATION_OK via=\(navigationVia)")
        print("SAFARI_RETURN_TAP_STAGE=1 method=element_tap back_frame=\(back.frame) back_has_focus=\(back.hasFocus)")
        back.tap()
        if !safari.webViews.firstMatch.links["Probe next"].waitForExistence(timeout: 10),
           safari.webViews.firstMatch.staticTexts["Probe destination"].exists {
            print("SAFARI_RETURN_TAP_STAGE=2 method=center_coordinate_tap")
            let backCenter = safari.webViews.firstMatch.links["Probe return"]
            if backCenter.exists {
                backCenter.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            }
        }
        // Re-acquire again after the return navigation.
        let webBack = safari.webViews.firstMatch
        let startBack = webBack.staticTexts["Probe start"]
        let nextBack = webBack.links["Probe next"]
        guard nextBack.waitForExistence(timeout: 30), startBack.exists else {
            print("SAFARI_DIAG_AFTER_RETURN start_exists=\(startBack.exists) next_exists=\(nextBack.exists)")
            print("SAFARI_DIAG_TREE_BEGIN")
            print(safari.debugDescription)
            print("SAFARI_DIAG_TREE_END")
            XCTFail("SAFARI_RETURN_NOT_CONFIRMED")
            return
        }
        print("SAFARI_RETURN_OK")
    }
}
SWIFTTEST
cat > "$TMP/www/index.html" <<'PAGE1'
<!doctype html><html lang="en"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Probe start</title><body><h1>Probe start</h1><a href="next.html" style="display:block;padding:48px 24px;min-height:120px;font-size:32px;line-height:1.4;border:4px solid #06c;margin:24px">Probe next</a></body></html>
PAGE1
cat > "$TMP/www/next.html" <<'PAGE2'
<!doctype html><html lang="en"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Probe destination</title><body><h1>Probe destination</h1><a href="index.html" style="display:block;padding:48px 24px;min-height:120px;font-size:32px;line-height:1.4;border:4px solid #06c;margin:24px">Probe return</a></body></html>
PAGE2
plutil -lint "$TMP/Probe.xcodeproj/project.pbxproj"
xcodebuild -list -project "$TMP/Probe.xcodeproj"
python3 -m http.server 18765 --bind 127.0.0.1 --directory "$TMP/www" > "$TMP/server.log" 2>&1 &
SERVER_PID=$!
for n in 1 2 3 4 5; do
  if curl --silent --fail http://127.0.0.1:18765/index.html >/dev/null; then break; fi
  sleep 1
done
curl --silent --fail http://127.0.0.1:18765/index.html >/dev/null
xcrun simctl boot "$UDID"
xcrun simctl bootstatus "$UDID" -b
echo "BOOT_OK"
# Single test invocation; no automatic repetitions or parallel simulator clones.
set +e
xcodebuild -project "$TMP/Probe.xcodeproj" -scheme Probe -configuration Debug -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath "$TMP/DerivedData" -resultBundlePath "$TMP/Probe.xcresult" -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 -testLanguage en -testRegion US CODE_SIGNING_ALLOWED=NO test
RESULT=$?
set -e
echo "UI_TEST_EXIT=$RESULT"
if [ -d "$TMP/Probe.xcresult" ]; then
  xcrun xcresulttool get test-results summary --path "$TMP/Probe.xcresult" --format json || true
fi
exit "$RESULT"
