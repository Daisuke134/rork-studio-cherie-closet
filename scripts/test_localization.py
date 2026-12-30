"""Read the same Japanese and English resources the app embeds. No network."""
import ast
import json
import re
import unittest
from collections import Counter
from pathlib import Path

IOS = Path(__file__).resolve().parents[1] / "ios"
APP = IOS / "STUDIOCHERIE"


def strings(lang, name="Localizable"):
    path = APP / f"{lang}.lproj" / f"{name}.strings"
    values = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        if not line.strip() or line.startswith("//"):
            continue
        key, value = map(json.loads, line.removesuffix(";").split(" = ", 1))
        if key in values or not value.strip():
            raise ValueError(f"Duplicate key or blank value in {path.name} {key}")
        values[key] = value
    return values


class Languages(unittest.TestCase):
    def test_release_version_and_bilingual_notes(self):
        for workflow in ["appstore-build", "asc-submit"]:
            text = (IOS.parent / f".github/workflows/{workflow}.yml").read_text()
            with self.subTest(workflow=workflow):
                self.assertRegex(text, r'marketing_version:\n(?: +[^\n]+\n)*? +default: "1\.0\.17"')
        tree = ast.parse((IOS.parent / "scripts/asc_submit.py").read_text())
        notes = next(ast.literal_eval(n.value) for n in tree.body if isinstance(n, ast.Assign)
                     and isinstance(n.targets[0], ast.Name) and n.targets[0].id == "WHATS_NEW")
        for language, words in {"ja": ["写真", "色", "コーデ"], "en": ["photo", "color", "Outfits"]}.items():
            with self.subTest(language=language):
                for word in words:
                    self.assertIn(word, notes[language])

    def test_try_on_button_and_sheet_share_the_bundle_availability_check(self):
        view = (APP / "Views/Suggest/SuggestView.swift").read_text().split("struct MaybeBuyDetailView:", 1)[1]
        self.assertIn("let tryOnConfiguration = TryOnConfiguration.fromBundle()", view)
        gate = re.search(r"(?m)^( +)if tryOnConfiguration\.isUsable \{\n([\s\S]*?)^\1\}", view)
        self.assertIsNotNone(gate)
        for marker in ("Button { showTryOn = true }", ".sheet(isPresented: $showTryOn)",
                       "TryOnView(item: item, configuration: tryOnConfiguration)"):
            self.assertIn(marker, gate.group(2))
        self.assertEqual(view.count("showTryOn = true"), 1)
        self.assertEqual(view.count("TryOnView("), 1)

    def test_simulator_release_does_not_probe_itself_for_icloud(self):
        app = (APP / "STUDIOCHERIEApp.swift").read_text()
        check = app.split("private static var hasICloudEntitlement: Bool {", 1)[1].split("\n    }", 1)[0]
        self.assertRegex(check, r"^\s*#if targetEnvironment\(simulator\)\s+return false\s+#else")
        self.assertIn("Bundle.main.executablePath", check.split("#else", 1)[1])

    def test_language_flow_launches_after_driver_without_erasing_the_closet(self):
        flow = (IOS.parent / ".maestro/languages.yaml").read_text().split("---", 1)[1].strip()
        self.assertTrue(flow.startswith("- launchApp:"))
        self.assertIn('AppleLanguages: "(${LANGUAGE})"', flow)
        self.assertIn('AppleLocale: "${APP_LOCALE}"', flow)
        self.assertNotIn("clearState: true", flow)
        shirt = flow.split("- inputText:", 1)[1].split("-10-registered", 1)[0]
        self.assertIn("- pressKey: Enter", shirt)
        self.assertNotIn("- hideKeyboard", shirt)
        self.assertIn('- tapOn: "クローゼットに登録|Add to Closet"', shirt)
        photo = flow.split("-07-photo-options", 1)[1].split("- scrollUntilVisible:", 1)[0]
        self.assertNotIn("キャンセル|Cancel", photo)
        self.assertIn('- assertNotVisible: "写真から選ぶ|Choose from Library"', photo)
        runner = (IOS.parent / ".github/workflows/maestro-e2e.yml").read_text()
        self.assertIn('-e APP_LOCALE="$locale"', runner)
        self.assertNotIn("simctl launch", runner)

    def test_closet_unit_checks_use_the_same_intel_mac_as_the_language_run(self):
        runner = (IOS.parent / ".github/workflows/acceptance-1400.yml").read_text()
        self.assertIn("runs-on: macos-15-intel", runner)
        self.assertEqual(runner.count("-only-testing:STUDIOCHERIETests/"), 4)

    def test_language_runner_keeps_the_other_flows_on_their_original_mac(self):
        runner = (IOS.parent / ".github/workflows/maestro-e2e.yml").read_text()
        self.assertIn("inputs.flow == 'languages.yaml' && 'macos-15-intel' || 'macos-26'", runner)
        self.assertIn("inputs.flow == 'languages.yaml' && 90 || 40", runner)
        self.assertIn("actions/setup-java@", runner)
        self.assertNotIn("/opt/homebrew", runner)

    def test_profile_navigation_avoids_overlay_and_stat_labels(self):
        flow = (IOS.parent / ".maestro/languages.yaml").read_text()
        buying = flow.split("-03-styling", 1)[1].split("-04-buying", 1)[0]
        profile = flow.split("-17-bye-bye", 1)[1].split("-18-profile", 1)[0]
        self.assertIn('- assertVisible: "はじめる|Get Started"', buying)
        self.assertIn("id: start-diagnosis", profile)
        replay = flow.split('- assertVisible: "Shirt JA"', 1)[1].split("-01-welcome", 1)[0]
        settings = flow.split("-23-season", 1)[1].split("-24-settings", 1)[0]
        for section in (replay, settings):
            self.assertRegex(section, r"(?s)- swipe:.*- waitForAnimationToEnd.*Replay introduction")
        self.assertIn('text: "Replay introduction"', replay)
        self.assertIn("'Continue'", replay)
        tabs = (APP / "Views/RootTabView.swift").read_text()
        self.assertIn(r'.accessibilityIdentifier("tab-\(tab)")', tabs)
        inspiration = flow.split("-24-settings", 1)[1].split("-25-inspiration", 1)[0]
        self.assertIn("id: tab-inspiration", inspiration)
        self.assertIn('- assertVisible: "理想を追加|Add Inspiration"', inspiration)

    def test_photos_and_languages(self):
        picker = (APP / "Views/Components/PhotoPickerButton.swift").read_text()
        dialog = picker.split(".confirmationDialog(", 1)[1].split(".photosPicker(", 1)[0]
        self.assertIn(".tint(Theme.paperDeep)", dialog)
        for lang in ("ja", "en"):
            info = strings(lang, "InfoPlist")
            for key in ("NSCameraUsageDescription", "NSPhotoLibraryUsageDescription"):
                self.assertEqual(bool(re.search(r"[ぁ-んァ-ヶ一-龠]", info[key])), lang == "ja")
        project = (IOS / "STUDIOCHERIE.xcodeproj/project.pbxproj").read_text()
        regions = re.search(r"knownRegions = \(([^)]*)\)", project).group(1)
        self.assertTrue({"ja", "en"} <= set(re.findall(r"\w+", regions)))

    def test_catalog_and_placeholders(self):
        ja, en = strings("ja"), strings("en")
        self.assertTrue(ja)
        self.assertEqual(ja.keys(), en.keys())
        for key, value in en.items():
            with self.subTest(key=key):
                self.assertNotRegex(value, r"[ぁ-んァ-ヶ一-龠]")
                fmt = r"%(?:\d+\$)?(@|lld|ld|d|i|\.\d+f|f)"
                self.assertEqual(Counter(re.findall(fmt, ja[key])), Counter(re.findall(fmt, value)))

    def test_body_photo_leg_proportions(self):
        model = (APP / "Models/Diagnosis.swift").read_text()
        for lang, hip, neck in [("ja", "腰から足首", "首から足首"), ("en", "hips to ankles", "neck to ankles")]:
            catalog = strings(lang)
            for finding in ("legsLong", "legsShort"):
                with self.subTest(lang=lang, finding=finding):
                    key = model.split(f"case .{finding}(let percent):")[1].split('tr("')[1].split('"')[0]
                    self.assertIn(hip, catalog[key])
                    self.assertIn(neck, catalog[key])
                    self.assertIn("%@", catalog[key])

    def test_mercari_japan(self):
        for lang, fragment in (("ja", "日本国内"), ("en", "in Japan")):
            copy = strings(lang)
            self.assertTrue(any("メルカリ" in k and fragment in v for k, v in copy.items()))

    def test_first_outfit_has_a_localized_path_to_add_clothes(self):
        view = (APP / "Views/Outfit/OutfitsView.swift").read_text()
        hint = "ワンピース1着、またはトップスとボトムスを登録すると、コーデを提案します。"
        self.assertIn(hint, strings("ja"))
        self.assertIn("dress", strings("en")[hint])
        self.assertIn("top with pants or a skirt", strings("en")[hint])
        self.assertIn(f'Text("{hint}")', view)
        self.assertIn('Button("服を追加") { showAddItem = true }', view)
        self.assertIn('items.contains { $0.status == .active }', view)
        self.assertRegex(view, r"if hasActiveItems\s*\{\s*showCreate = true\s*\} else \{\s*showAddItem = true")
        self.assertRegex(view, r"\.sheet\(isPresented: \$showAddItem\) \{\s*AddItemView\(\)")

    def test_stored_categories(self):
        source = (APP / "Models/ClosetItem.swift").read_text()
        for key in ("トップス", "ボトムス", "ワンピース"):
            self.assertIn('= "' + key + '"', source)
            self.assertIn(key, strings("en"))

    def test_english_notes_reach_the_same_styles(self):
        source = (APP / "Services/OutfitSuggestionService.swift").read_text()
        table = source.split("englishStyleWords: [String: Set<String>] = [")[1].split("\n    ]")[0]
        styles = set(re.findall(r'^\s+"([^"]+)": \[', table, re.M))
        used = set(re.findall(r'"([^"]+)"', source.split("for kw in [")[1].split("]")[0]))
        self.assertEqual(styles, used)
        self.assertTrue(styles <= strings("en").keys())
        words = re.findall(r'"([a-z]+)"', table)
        self.assertEqual(len(words), len(set(words)))


if __name__ == "__main__":
    unittest.main()
