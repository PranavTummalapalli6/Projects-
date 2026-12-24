"""Writes Wearstill.xcodeproj. Folders are synchronised, so new files need no project edit."""
from pathlib import Path
R = Path(__file__).resolve().parent.parent
ids = {}
def I(n): return ids.setdefault(n, "57EA" + format(len(ids) + 1, "020X"))
common = '''ALWAYS_SEARCH_USER_PATHS = NO; CLANG_ENABLE_MODULES = YES; CLANG_ENABLE_OBJC_ARC = YES; COPY_PHASE_STRIP = NO; ENABLE_USER_SCRIPT_SANDBOXING = YES; GCC_NO_COMMON_BLOCKS = YES; IPHONEOS_DEPLOYMENT_TARGET = 17.0; SDKROOT = iphoneos; SWIFT_VERSION = 5.0; LOCALIZATION_PREFERS_STRING_CATALOGS = YES;'''
target = '''ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon; CODE_SIGN_STYLE = Automatic; DEVELOPMENT_TEAM = NZZPYJZMR4; COREML_CODEGEN_LANGUAGE = None; CURRENT_PROJECT_VERSION = 1; MARKETING_VERSION = 0.1.0; GENERATE_INFOPLIST_FILE = YES; INFOPLIST_KEY_CFBundleDisplayName = Wearstill; INFOPLIST_KEY_NSCameraUsageDescription = "Wearstill photographs your outfit to dress The Form and keep your wardrobe up to date. Photos stay on this iPhone."; INFOPLIST_KEY_UILaunchScreen_Generation = YES; INFOPLIST_KEY_UISupportedInterfaceOrientations = UIInterfaceOrientationPortrait; INFOPLIST_KEY_ITSAppUsesNonExemptEncryption = NO; LD_RUNPATH_SEARCH_PATHS = ("$(inherited)", "@executable_path/Frameworks"); PRODUCT_BUNDLE_IDENTIFIER = com.pranav.wearstill; PRODUCT_NAME = "$(TARGET_NAME)"; SUPPORTED_PLATFORMS = "iphoneos iphonesimulator"; SUPPORTS_MACCATALYST = NO; TARGETED_DEVICE_FAMILY = 1; SWIFT_EMIT_LOC_STRINGS = YES;'''
def cfg(n, name, body): return f'\t\t{I(n)} = {{isa = XCBuildConfiguration; buildSettings = {{ {body} }}; name = {name}; }};\n'
o = "// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {};\n\tobjectVersion = 77;\n\tobjects = {\n"
o += f'\t\t{I("bf")} = {{isa = PBXBuildFile; productRef = {I("dep")}; }};\n'
o += f'\t\t{I("app")} = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = Wearstill.app; sourceTree = BUILT_PRODUCTS_DIR; }};\n'
o += f'\t\t{I("src")} = {{isa = PBXFileSystemSynchronizedRootGroup; path = Wearstill; sourceTree = "<group>"; }};\n'
o += f'\t\t{I("models")} = {{isa = PBXFileSystemSynchronizedRootGroup; path = Models; sourceTree = "<group>"; }};\n'
o += f'\t\t{I("main")} = {{isa = PBXGroup; children = ({I("src")}, {I("models")}, {I("prod")}); sourceTree = "<group>"; }};\n'
o += f'\t\t{I("prod")} = {{isa = PBXGroup; children = ({I("app")}); name = Products; sourceTree = "<group>"; }};\n'
o += f'\t\t{I("fw")} = {{isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = ({I("bf")}); runOnlyForDeploymentPostprocessing = 0; }};\n'
o += f'\t\t{I("sp")} = {{isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; }};\n'
o += f'\t\t{I("rp")} = {{isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; }};\n'
o += f'\t\t{I("t")} = {{isa = PBXNativeTarget; buildConfigurationList = {I("tl")}; buildPhases = ({I("sp")}, {I("fw")}, {I("rp")}); buildRules = (); dependencies = (); fileSystemSynchronizedGroups = ({I("src")}, {I("models")}); name = Wearstill; packageProductDependencies = ({I("dep")}); productName = Wearstill; productReference = {I("app")}; productType = "com.apple.product-type.application"; }};\n'
o += f'\t\t{I("proj")} = {{isa = PBXProject; attributes = {{BuildIndependentTargetsInParallel = 1; LastUpgradeCheck = 2660; }}; buildConfigurationList = {I("pl")}; developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (en, Base); mainGroup = {I("main")}; packageReferences = ({I("pkg")}); preferredProjectObjectVersion = 77; productRefGroup = {I("prod")}; projectDirPath = ""; projectRoot = ""; targets = ({I("t")}); }};\n'
o += f'\t\t{I("pkg")} = {{isa = XCLocalSwiftPackageReference; relativePath = Packages/WearstillVision; }};\n\t\t{I("dep")} = {{isa = XCSwiftPackageProductDependency; productName = WearstillVision; }};\n'
o += cfg("pd", "Debug", common + ' ENABLE_TESTABILITY = YES; ONLY_ACTIVE_ARCH = YES; SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG $(inherited)"; SWIFT_OPTIMIZATION_LEVEL = "-Onone"; DEBUG_INFORMATION_FORMAT = dwarf;')
o += cfg("pr", "Release", common + ' SWIFT_COMPILATION_MODE = wholemodule; VALIDATE_PRODUCT = YES; DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";')
o += cfg("td", "Debug", target) + cfg("tr", "Release", target)
for l, a, b in (("pl", "pd", "pr"), ("tl", "td", "tr")): o += f'\t\t{I(l)} = {{isa = XCConfigurationList; buildConfigurations = ({I(a)}, {I(b)}); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; }};\n'
o += f'\t}};\n\trootObject = {I("proj")};\n}}\n'
(R / "Wearstill.xcodeproj").mkdir(exist_ok=True); (R / "Wearstill.xcodeproj/project.pbxproj").write_text(o)
