#!/usr/bin/env python3
"""Generates a clean, deterministic Yaldir-iOS.xcodeproj sharing Sources/Yaldir core + iOS UI."""
import os
import hashlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROJ_DIR = os.path.join(ROOT, "Yaldir-iOS.xcodeproj")
os.makedirs(PROJ_DIR, exist_ok=True)

TEAM_ID = os.environ.get("DEVELOPMENT_TEAM", "999ZM98R73")
BUNDLE_ID = os.environ.get("IOS_BUNDLE_ID", "com.atakanargn.yaldir.ios")

SHARED_SWIFT_FILES = [
    "Sources/Yaldir/Localization/Localization.swift",
    "Sources/Yaldir/Models/LEDModels.swift",
    "Sources/Yaldir/Models/SavedSceneStore.swift",
    "Sources/Yaldir/Models/ZenggeProtocol.swift",
    "Sources/Yaldir/Bluetooth/BLEManager.swift",
    "Sources/Yaldir/Engine/LiveEffectsEngine.swift",
    "Sources/Yaldir/Engine/LEDGameEngine.swift",
    "Sources/Yaldir/Engine/FocusTimerEngine.swift",
    "Sources/Yaldir/Engine/SmartModesEngine.swift",
    "Sources/Yaldir/Engine/MacAudioReactiveEngine.swift",
    "Sources/Yaldir/Views/YaldirEmblem.swift",
    "Sources/Yaldir/Views/SharedControls.swift",
    "Sources/Yaldir/Views/AboutView.swift",
]

IOS_SWIFT_FILES = [
    "iOS/YaldirIOSApp.swift",
    "iOS/IOSHaptics.swift",
    "iOS/IOSMotionEngine.swift",
    "iOS/IOSRootView.swift",
    "iOS/IOSColorView.swift",
    "iOS/IOSAnimationsView.swift",
    "iOS/IOSLiveAndMotionView.swift",
    "iOS/IOSGamesView.swift",
    "iOS/IOSMoreView.swift",
]

ALL_SWIFT_FILES = SHARED_SWIFT_FILES + IOS_SWIFT_FILES

def uid(seed: str) -> str:
    return hashlib.sha1(seed.encode("utf-8")).hexdigest()[:24].upper()

pbx_build_files = []
pbx_file_refs = []
sources_build_list = []
shared_group_refs = []
ios_group_refs = []

for path in ALL_SWIFT_FILES:
    name = os.path.basename(path)
    fref = uid("fileref:" + path)
    bref = uid("buildfile:" + path)
    pbx_file_refs.append(
        f'\t\t{fref} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; name = "{name}"; path = "{path}"; sourceTree = SOURCE_ROOT; }};'
    )
    pbx_build_files.append(
        f'\t\t{bref} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {fref} /* {name} */; }};'
    )
    sources_build_list.append(f'\t\t\t\t{bref} /* {name} in Sources */,')
    if path.startswith("Sources/"):
        shared_group_refs.append(f'\t\t\t\t{fref} /* {name} */,')
    else:
        ios_group_refs.append(f'\t\t\t\t{fref} /* {name} */,')

assets_ref = uid("fileref:iOS/Assets.xcassets")
assets_build = uid("buildfile:iOS/Assets.xcassets")
info_ref = uid("fileref:iOS/Info.plist")
app_product_ref = uid("product:Yaldir.app")

pbx_file_refs.append(
    f'\t\t{assets_ref} /* Assets.xcassets */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; name = Assets.xcassets; path = iOS/Assets.xcassets; sourceTree = SOURCE_ROOT; }};'
)
pbx_file_refs.append(
    f'\t\t{info_ref} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; name = Info.plist; path = iOS/Info.plist; sourceTree = SOURCE_ROOT; }};'
)
pbx_file_refs.append(
    f'\t\t{app_product_ref} /* Yaldir.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = Yaldir.app; sourceTree = BUILT_PRODUCTS_DIR; }};'
)
pbx_build_files.append(
    f'\t\t{assets_build} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; fileRef = {assets_ref} /* Assets.xcassets */; }};'
)

ios_group_refs.append(f'\t\t\t\t{assets_ref} /* Assets.xcassets */,')
ios_group_refs.append(f'\t\t\t\t{info_ref} /* Info.plist */,')

root_group = uid("group:root")
shared_group = uid("group:shared")
ios_group = uid("group:ios")
products_group = uid("group:products")

project_id = uid("project:Yaldir-iOS")
target_id = uid("target:YaldirIOS")
sources_phase_id = uid("phase:sources")
frameworks_phase_id = uid("phase:frameworks")
resources_phase_id = uid("phase:resources")

proj_cfg_list = uid("cfglist:project")
target_cfg_list = uid("cfglist:target")
proj_debug_cfg = uid("cfg:proj:debug")
proj_release_cfg = uid("cfg:proj:release")
target_debug_cfg = uid("cfg:target:debug")
target_release_cfg = uid("cfg:target:release")

pbxproj = f"""// !$*UTF8*$!
{{
\tarchiveVersion = 1;
\tclasses = {{
\t}};
\tobjectVersion = 56;
\tobjects = {{

/* Begin PBXBuildFile section */
{chr(10).join(pbx_build_files)}
/* End PBXBuildFile section */

/* Begin PBXFileReference section */
{chr(10).join(pbx_file_refs)}
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
\t\t{frameworks_phase_id} /* Frameworks */ = {{
\t\t\tisa = PBXFrameworksBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
\t\t{root_group} = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\t{shared_group} /* SharedCore */,
\t\t\t\t{ios_group} /* iOS */,
\t\t\t\t{products_group} /* Products */,
\t\t\t);
\t\t\tsourceTree = "<group>";
\t\t}};
\t\t{shared_group} /* SharedCore */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{chr(10).join(shared_group_refs)}
\t\t\t);
\t\t\tname = SharedCore;
\t\t\tsourceTree = "<group>";
\t\t}};
\t\t{ios_group} /* iOS */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{chr(10).join(ios_group_refs)}
\t\t\t);
\t\t\tname = iOS;
\t\t\tsourceTree = "<group>";
\t\t}};
\t\t{products_group} /* Products */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\t{app_product_ref} /* Yaldir.app */,
\t\t\t);
\t\t\tname = Products;
\t\t\tsourceTree = "<group>";
\t\t}};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
\t\t{target_id} /* YaldirIOS */ = {{
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = {target_cfg_list} /* Build configuration list for PBXNativeTarget "YaldirIOS" */;
\t\t\tbuildPhases = (
\t\t\t\t{sources_phase_id} /* Sources */,
\t\t\t\t{frameworks_phase_id} /* Frameworks */,
\t\t\t\t{resources_phase_id} /* Resources */,
\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
\t\t\t);
\t\t\tname = YaldirIOS;
\t\t\tproductName = Yaldir;
\t\t\tproductReference = {app_product_ref} /* Yaldir.app */;
\t\t\tproductType = "com.apple.product-type.application";
\t\t}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
\t\t{project_id} /* Project object */ = {{
\t\t\tisa = PBXProject;
\t\t\tattributes = {{
\t\t\t\tBuildIndependentTargetsInParallel = 1;
\t\t\t\tLastSwiftUpdateCheck = 1600;
\t\t\t\tLastUpgradeCheck = 1600;
\t\t\t\tTargetAttributes = {{
\t\t\t\t\t{target_id} = {{
\t\t\t\t\t\tCreatedOnToolsVersion = 16.0;
\t\t\t\t\t\tDevelopmentTeam = {TEAM_ID};
\t\t\t\t\t\tProvisioningStyle = Automatic;
\t\t\t\t\t}};
\t\t\t\t}};
\t\t\t}};
\t\t\tbuildConfigurationList = {proj_cfg_list} /* Build configuration list for PBXProject "Yaldir-iOS" */;
\t\t\tcompatibilityVersion = "Xcode 14.0";
\t\t\tdevelopmentRegion = tr;
\t\t\thasScannedForEncodings = 0;
\t\t\tknownRegions = (
\t\t\t\ttr,
\t\t\t\ten,
\t\t\t\tBase,
\t\t\t);
\t\t\tmainGroup = {root_group};
\t\t\tproductRefGroup = {products_group} /* Products */;
\t\t\tprojectDirPath = "";
\t\t\tprojectRoot = "";
\t\t\ttargets = (
\t\t\t\t{target_id} /* YaldirIOS */,
\t\t\t);
\t\t}};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
\t\t{resources_phase_id} /* Resources */ = {{
\t\t\tisa = PBXResourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t\t{assets_build} /* Assets.xcassets in Resources */,
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
\t\t{sources_phase_id} /* Sources */ = {{
\t\t\tisa = PBXSourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
{chr(10).join(sources_build_list)}
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
/* End PBXSourcesBuildPhase section */

/* Begin XCBuildConfiguration section */
\t\t{proj_debug_cfg} /* Debug */ = {{
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {{
\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;
\t\t\t\tCLANG_ENABLE_MODULES = YES;
\t\t\t\tENABLE_TESTABILITY = YES;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 16.0;
\t\t\t\tSDKROOT = iphoneos;
\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-Onone";
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t}};
\t\t\tname = Debug;
\t\t}};
\t\t{proj_release_cfg} /* Release */ = {{
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {{
\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;
\t\t\t\tCLANG_ENABLE_MODULES = YES;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 16.0;
\t\t\t\tSDKROOT = iphoneos;
\t\t\t\tSWIFT_COMPILATION_MODE = wholemodule;
\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-O";
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t}};
\t\t\tname = Release;
\t\t}};
\t\t{target_debug_cfg} /* Debug */ = {{
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {{
\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
\t\t\t\tCODE_SIGN_STYLE = Automatic;
\t\t\t\tCURRENT_PROJECT_VERSION = 1;
\t\t\t\tDEVELOPMENT_TEAM = {TEAM_ID};
\t\t\t\tGENERATE_INFOPLIST_FILE = NO;
\t\t\t\tINFOPLIST_FILE = iOS/Info.plist;
\t\t\t\tLD_RUNPATH_SEARCH_PATHS = "$(inherited) @executable_path/Frameworks";
\t\t\t\tMARKETING_VERSION = 1.0.0;
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = "{BUNDLE_ID}";
\t\t\t\tPRODUCT_NAME = Yaldir;
\t\t\t\tSUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
\t\t\t\tSUPPORTS_MACCATALYST = NO;
\t\t\t\tSWIFT_EMIT_LOC_STRINGS = NO;
\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";
\t\t\t}};
\t\t\tname = Debug;
\t\t}};
\t\t{target_release_cfg} /* Release */ = {{
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {{
\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
\t\t\t\tCODE_SIGN_STYLE = Automatic;
\t\t\t\tCURRENT_PROJECT_VERSION = 1;
\t\t\t\tDEVELOPMENT_TEAM = {TEAM_ID};
\t\t\t\tGENERATE_INFOPLIST_FILE = NO;
\t\t\t\tINFOPLIST_FILE = iOS/Info.plist;
\t\t\t\tLD_RUNPATH_SEARCH_PATHS = "$(inherited) @executable_path/Frameworks";
\t\t\t\tMARKETING_VERSION = 1.0.0;
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = "{BUNDLE_ID}";
\t\t\t\tPRODUCT_NAME = Yaldir;
\t\t\t\tSTRIP_INSTALLED_PRODUCT = YES;
\t\t\t\tSUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
\t\t\t\tSUPPORTS_MACCATALYST = NO;
\t\t\t\tSWIFT_EMIT_LOC_STRINGS = NO;
\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";
\t\t\t}};
\t\t\tname = Release;
\t\t}};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
\t\t{proj_cfg_list} /* Build configuration list for PBXProject "Yaldir-iOS" */ = {{
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
\t\t\t\t{proj_debug_cfg} /* Debug */,
\t\t\t\t{proj_release_cfg} /* Release */,
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t}};
\t\t{target_cfg_list} /* Build configuration list for PBXNativeTarget "YaldirIOS" */ = {{
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
\t\t\t\t{target_debug_cfg} /* Debug */,
\t\t\t\t{target_release_cfg} /* Release */,
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t}};
/* End XCConfigurationList section */
\t}};
\trootObject = {project_id} /* Project object */;
}}
"""

pbx_path = os.path.join(PROJ_DIR, "project.pbxproj")
with open(pbx_path, "w", encoding="utf-8") as f:
    f.write(pbxproj)

scheme_dir = os.path.join(PROJ_DIR, "xcshareddata", "xcschemes")
os.makedirs(scheme_dir, exist_ok=True)
scheme_xml = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.7">
   <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">
            <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target_id}" BuildableName="Yaldir.app" BlueprintName="YaldirIOS" ReferencedContainer="container:Yaldir-iOS.xcodeproj"/>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <LaunchAction buildConfiguration="Release" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" allowLocationSimulation="YES">
      <BuildableProductRunnable runnableDebuggingMode="0">
         <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target_id}" BuildableName="Yaldir.app" BlueprintName="YaldirIOS" ReferencedContainer="container:Yaldir-iOS.xcodeproj"/>
      </BuildableProductRunnable>
   </LaunchAction>
</Scheme>
"""
with open(os.path.join(scheme_dir, "YaldirIOS.xcscheme"), "w", encoding="utf-8") as f:
    f.write(scheme_xml)

print(f"Generated {pbx_path} + scheme ({len(ALL_SWIFT_FILES)} Swift files, team={TEAM_ID}, bundle={BUNDLE_ID})")
