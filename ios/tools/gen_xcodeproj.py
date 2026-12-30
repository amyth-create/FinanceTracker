#!/usr/bin/env python3
"""Writes ios/FinanceTracker.xcodeproj from the files under ios/FinanceTracker.

    python3 ios/tools/gen_xcodeproj.py

Run it after adding, removing or renaming a Swift file or a resource; the project lists every
file explicitly so it opens in any Xcode from 14 up. Ids are derived from paths, so the output is
stable and diffs stay small. Build settings live here, not in Xcode: change them below and re-run.
"""
import hashlib, os

HERE = os.path.dirname(os.path.abspath(__file__))
IOS = os.path.dirname(HERE)
SRC = "FinanceTracker"
NAME = "FinanceTracker"
BUNDLE_ID = "io.github.amyth-create.financetracker"
DEPLOYMENT_TARGET = "16.0"


def uid(*parts):
    return hashlib.md5("/".join(parts).encode()).hexdigest()[:24].upper()


def q(s):
    return s if s.replace("_", "").replace(".", "").replace("/", "").isalnum() else '"%s"' % s


def collect():
    """(relative path, kind) for everything that goes into the target."""
    out = []
    for root, dirs, files in os.walk(os.path.join(IOS, SRC)):
        dirs.sort()
        rel = os.path.relpath(root, IOS)
        for d in list(dirs):
            if d.endswith(".xcassets"):
                out.append((os.path.join(rel, d), "assets"))
                dirs.remove(d)
        for f in sorted(files):
            if f.endswith(".swift"):
                out.append((os.path.join(rel, f), "source"))
            elif f.endswith((".ttf", ".otf")):
                out.append((os.path.join(rel, f), "resource"))
    return out


FILE_TYPES = {"source": "sourcecode.swift", "resource": "file", "assets": "folder.assetcatalog"}

COMMON = {
    "ALWAYS_SEARCH_USER_PATHS": "NO", "CLANG_ENABLE_MODULES": "YES", "CLANG_ENABLE_OBJC_ARC": "YES",
    "ENABLE_STRICT_OBJC_MSGSEND": "YES", "GCC_NO_COMMON_BLOCKS": "YES", "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
    "IPHONEOS_DEPLOYMENT_TARGET": DEPLOYMENT_TARGET, "SDKROOT": "iphoneos", "SWIFT_VERSION": "5.0",
}
DEBUG = dict(COMMON, **{
    "DEBUG_INFORMATION_FORMAT": "dwarf", "ENABLE_TESTABILITY": "YES", "GCC_OPTIMIZATION_LEVEL": "0",
    "ONLY_ACTIVE_ARCH": "YES", "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG", "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
})
RELEASE = dict(COMMON, **{
    "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym", "ENABLE_NS_ASSERTIONS": "NO", "SWIFT_COMPILATION_MODE": "wholemodule",
    "SWIFT_OPTIMIZATION_LEVEL": "-O", "VALIDATE_PRODUCT": "YES",
})
TARGET = {
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon", "CODE_SIGN_STYLE": "Automatic", "CURRENT_PROJECT_VERSION": "1",
    "DEVELOPMENT_TEAM": "", "GENERATE_INFOPLIST_FILE": "YES",
    "INFOPLIST_KEY_CFBundleDisplayName": "Finance Tracker",
    "INFOPLIST_KEY_LSApplicationCategoryType": "public.app-category.finance",
    "INFOPLIST_KEY_UIApplicationSceneManifest_Generation": "YES",
    "INFOPLIST_KEY_UILaunchScreen_Generation": "YES",
    "INFOPLIST_KEY_UIUserInterfaceStyle": "Dark",   # one theme: the system chrome is dark too
    "INFOPLIST_KEY_UISupportedInterfaceOrientations": "UIInterfaceOrientationPortrait",
    "LD_RUNPATH_SEARCH_PATHS": "$(inherited) @executable_path/Frameworks",
    "MARKETING_VERSION": "1.0", "PRODUCT_BUNDLE_IDENTIFIER": BUNDLE_ID, "PRODUCT_NAME": "$(TARGET_NAME)",
    "SWIFT_EMIT_LOC_STRINGS": "YES", "TARGETED_DEVICE_FAMILY": "1",
}


def settings(d, indent):
    pad = "\t" * indent
    return "".join("%s%s = %s;\n" % (pad, k, q(v) if v else '""') for k, v in sorted(d.items()))


def main():
    files = collect()
    P = uid("project"); T = uid("target"); PROD = uid("product"); MAIN = uid("group", "main"); PRODUCTS = uid("group", "products")
    SRCG = uid("group", SRC); SOURCES = uid("phase", "sources"); RESOURCES = uid("phase", "resources"); FRAMEWORKS = uid("phase", "frameworks")
    PCL = uid("configlist", "project"); TCL = uid("configlist", "target")
    PD, PR, TD, TR = uid("config", "pd"), uid("config", "pr"), uid("config", "td"), uid("config", "tr")

    # group tree keyed by directory
    groups = {SRC: {"id": SRCG, "children": []}}
    def group_for(path):
        if path not in groups:
            groups[path] = {"id": uid("group", path), "children": []}
            parent = group_for(os.path.dirname(path))
            parent["children"].append((groups[path]["id"], os.path.basename(path)))
        return groups[path]

    refs, builds, src_ids, res_ids = [], [], [], []
    for path, kind in files:
        ref, bf, name = uid("ref", path), uid("build", path), os.path.basename(path)
        group_for(os.path.dirname(path))["children"].append((ref, name))
        refs.append("\t\t%s /* %s */ = {isa = PBXFileReference; lastKnownFileType = %s; path = %s; sourceTree = \"<group>\"; };\n" % (ref, name, FILE_TYPES[kind], q(name)))
        builds.append("\t\t%s /* %s */ = {isa = PBXBuildFile; fileRef = %s /* %s */; };\n" % (bf, name, ref, name))
        (src_ids if kind == "source" else res_ids).append((bf, name))

    def group(gid, name, path, children):
        kids = "".join("\t\t\t\t%s /* %s */,\n" % c for c in children)
        p = "\t\t\tpath = %s;\n" % q(path) if path else ""
        return "\t\t%s /* %s */ = {\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n%s\t\t\t);\n%s\t\t\tsourceTree = \"<group>\";\n\t\t};\n" % (gid, name, kids, p)

    g = group(MAIN, "main", "", [(SRCG, SRC), (PRODUCTS, "Products")])
    g += group(PRODUCTS, "Products", "", [(PROD, NAME + ".app")]).replace('sourceTree', 'name = Products;\n\t\t\tsourceTree')
    for path, info in sorted(groups.items()):
        g += group(info["id"], os.path.basename(path), os.path.basename(path), info["children"])

    def phase(pid, isa, items):
        kids = "".join("\t\t\t\t%s /* %s */,\n" % i for i in items)
        return "\t\t%s = {\n\t\t\tisa = %s;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tfiles = (\n%s\t\t\t);\n\t\t\trunOnlyForDeploymentPostprocessing = 0;\n\t\t};\n" % (pid, isa, kids)

    def config(cid, name, d):
        return "\t\t%s /* %s */ = {\n\t\t\tisa = XCBuildConfiguration;\n\t\t\tbuildSettings = {\n%s\t\t\t};\n\t\t\tname = %s;\n\t\t};\n" % (cid, name, settings(d, 4), name)

    def configlist(cid, a, b):
        return "\t\t%s = {\n\t\t\tisa = XCConfigurationList;\n\t\t\tbuildConfigurations = (\n\t\t\t\t%s /* Debug */,\n\t\t\t\t%s /* Release */,\n\t\t\t);\n\t\t\tdefaultConfigurationIsVisible = 0;\n\t\t\tdefaultConfigurationName = Release;\n\t\t};\n" % (cid, a, b)

    out = "// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {\n\t};\n\tobjectVersion = 56;\n\tobjects = {\n\n"
    out += "/* Begin PBXBuildFile section */\n" + "".join(builds) + "/* End PBXBuildFile section */\n\n"
    out += "/* Begin PBXFileReference section */\n" + "".join(refs)
    out += "\t\t%s /* %s.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = %s.app; sourceTree = BUILT_PRODUCTS_DIR; };\n" % (PROD, NAME, NAME)
    out += "/* End PBXFileReference section */\n\n"
    out += "/* Begin PBXFrameworksBuildPhase section */\n" + phase(FRAMEWORKS, "PBXFrameworksBuildPhase", []) + "/* End PBXFrameworksBuildPhase section */\n\n"
    out += "/* Begin PBXGroup section */\n" + g + "/* End PBXGroup section */\n\n"
    out += "/* Begin PBXNativeTarget section */\n\t\t%s /* %s */ = {\n\t\t\tisa = PBXNativeTarget;\n\t\t\tbuildConfigurationList = %s;\n\t\t\tbuildPhases = (\n\t\t\t\t%s /* Sources */,\n\t\t\t\t%s /* Frameworks */,\n\t\t\t\t%s /* Resources */,\n\t\t\t);\n\t\t\tbuildRules = (\n\t\t\t);\n\t\t\tdependencies = (\n\t\t\t);\n\t\t\tname = %s;\n\t\t\tproductName = %s;\n\t\t\tproductReference = %s /* %s.app */;\n\t\t\tproductType = \"com.apple.product-type.application\";\n\t\t};\n/* End PBXNativeTarget section */\n\n" % (T, NAME, TCL, SOURCES, FRAMEWORKS, RESOURCES, NAME, NAME, PROD, NAME)
    out += "/* Begin PBXProject section */\n\t\t%s /* Project object */ = {\n\t\t\tisa = PBXProject;\n\t\t\tattributes = {\n\t\t\t\tBuildIndependentTargetsInParallel = 1;\n\t\t\t\tLastSwiftUpdateCheck = 1500;\n\t\t\t\tLastUpgradeCheck = 1500;\n\t\t\t};\n\t\t\tbuildConfigurationList = %s;\n\t\t\tcompatibilityVersion = \"Xcode 14.0\";\n\t\t\tdevelopmentRegion = en;\n\t\t\thasScannedForEncodings = 0;\n\t\t\tknownRegions = (\n\t\t\t\ten,\n\t\t\t\tBase,\n\t\t\t);\n\t\t\tmainGroup = %s;\n\t\t\tproductRefGroup = %s /* Products */;\n\t\t\tprojectDirPath = \"\";\n\t\t\tprojectRoot = \"\";\n\t\t\ttargets = (\n\t\t\t\t%s /* %s */,\n\t\t\t);\n\t\t};\n/* End PBXProject section */\n\n" % (P, PCL, MAIN, PRODUCTS, T, NAME)
    out += "/* Begin PBXResourcesBuildPhase section */\n" + phase(RESOURCES, "PBXResourcesBuildPhase", res_ids) + "/* End PBXResourcesBuildPhase section */\n\n"
    out += "/* Begin PBXSourcesBuildPhase section */\n" + phase(SOURCES, "PBXSourcesBuildPhase", src_ids) + "/* End PBXSourcesBuildPhase section */\n\n"
    out += "/* Begin XCBuildConfiguration section */\n" + config(PD, "Debug", DEBUG) + config(PR, "Release", RELEASE) + config(TD, "Debug", TARGET) + config(TR, "Release", TARGET) + "/* End XCBuildConfiguration section */\n\n"
    out += "/* Begin XCConfigurationList section */\n" + configlist(PCL, PD, PR) + configlist(TCL, TD, TR) + "/* End XCConfigurationList section */\n"
    out += "\t};\n\trootObject = %s /* Project object */;\n}\n" % P

    proj = os.path.join(IOS, NAME + ".xcodeproj")
    os.makedirs(os.path.join(proj, "xcshareddata", "xcschemes"), exist_ok=True)
    open(os.path.join(proj, "project.pbxproj"), "w").write(out)

    ref = 'BuildableIdentifier = "primary"\n               BlueprintIdentifier = "%s"\n               BuildableName = "%s.app"\n               BlueprintName = "%s"\n               ReferencedContainer = "container:%s.xcodeproj"' % (T, NAME, NAME, NAME)
    scheme = '''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion = "1500" version = "1.7">
   <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting = "YES" buildForRunning = "YES" buildForProfiling = "YES" buildForArchiving = "YES" buildForAnalyzing = "YES">
            <BuildableReference
               %s>
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <LaunchAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle = "0" useCustomWorkingDirectory = "NO" ignoresPersistentStateOnLaunch = "NO" debugDocumentVersioning = "YES" debugServiceExtension = "internal" allowLocationSimulation = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         <BuildableReference
               %s>
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ArchiveAction buildConfiguration = "Release" revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
''' % (ref, ref)
    open(os.path.join(proj, "xcshareddata", "xcschemes", NAME + ".xcscheme"), "w").write(scheme)
    print("wrote %s: %d sources, %d resources" % (os.path.relpath(proj, os.path.dirname(IOS)), len(src_ids), len(res_ids)))


if __name__ == "__main__":
    main()
