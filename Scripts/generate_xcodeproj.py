#!/usr/bin/env python3
"""Regenerates Montra.xcodeproj as a thin app project over Packages/MontraKit.

Run from anywhere: python3 Scripts/generate_xcodeproj.py

App sources, the asset catalog and Info.plist are discovered from Montra/ on
every run. The app target depends only on the local MontraKit products
`MontraFeatures` and `MontraLibrary`; every other module, its dependencies and
the unit-test targets belong to the SwiftPM package (see
Packages/MontraKit/Package.swift). Never hand-edit project.pbxproj — change
this script and regenerate.
"""
import os
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROJECT = ROOT / "Montra.xcodeproj"
SOURCE_FOLDER = ROOT / "Montra"
APP_NAME = "Montra"
PRODUCT_BUNDLE_IDENTIFIER = "id.kpvendor.Montra"
DEVELOPMENT_TEAM = "9FW5BSB866"

_ids = {}


def oid(key):
    if key not in _ids:
        _ids[key] = f"{len(_ids) + 1:024X}"
    return _ids[key]


def fmt(value):
    if isinstance(value, dict):
        body = "\n".join(f"\t\t{k} = {fmt(v)};" for k, v in value.items())
        return "{\n" + body + "\n\t\t}"
    if isinstance(value, list):
        body = "\n".join(f"\t\t{fmt(v)}," for v in value)
        return "(\n" + body + "\n\t)"
    if isinstance(value, bool):
        return "YES" if value else "NO"
    if isinstance(value, (int, float)):
        return str(value)
    text = str(value)
    if text in ("YES", "NO") or re.fullmatch(r"\d+(\.\d+)?", text):
        return text
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def serialize(objects):
    lines = ["// !$*UTF8*$!", "{", "\tarchiveVersion = 1;", "\tclasses = {};",
             "\tobjectVersion = 56;", "\tobjects = {"]
    for key, value in objects.items():
        lines.append(f"\t\t{key} = {fmt(value)};")
    lines += ["\t};", f"\trootObject = {oid('project')};", "}", ""]
    return "\n".join(lines)


def discover(root, extensions):
    """Sorted relative paths of files with the given suffixes under root."""
    if not root.exists():
        return []
    return sorted(
        str(path.relative_to(root))
        for path in root.rglob("*")
        if path.is_file() and path.suffix in extensions
    )


SOURCE_FILES = discover(SOURCE_FOLDER, {".swift"})

objects = {}

# --- Project, target, phases, configurations --------------------------------
project = oid("project")
app_target = oid("target:app")
main_group = oid("group:main")
products_group = oid("group:products")
app_product_ref = oid("file:product:app")
project_cfg_list = oid("cfgproj:list")
app_cfg_list = oid("cfgtarget:list:app")

app_sources_phase = oid("phase:sources:app")
app_resources_phase = oid("phase:resources:app")
app_frameworks_phase = oid("phase:frameworks:app")

app_group = oid("group:app")

objects[project] = {
    "isa": "PBXProject",
    "attributes": {
        "LastUpgradeCheck": 2600,
        "TargetAttributes": {
            app_target: {"CreatedOnToolsVersion": "26.6"},
        },
    },
    "buildConfigurationList": project_cfg_list,
    "compatibilityVersion": "Xcode 14.0",
    "developmentRegion": "en",
    "hasScannedForEncodings": 0,
    "knownRegions": ["en", "Base"],
    "mainGroup": main_group,
    "packageReferences": [],  # filled below
    "productRefGroup": products_group,
    "projectDirPath": "",
    "projectRoot": "",
    "targets": [app_target],
}

objects[app_target] = {
    "isa": "PBXNativeTarget",
    "buildConfigurationList": app_cfg_list,
    "buildPhases": [app_sources_phase, app_frameworks_phase, app_resources_phase],
    "buildRules": [],
    "dependencies": [],
    "name": APP_NAME,
    "productName": APP_NAME,
    "productReference": app_product_ref,
    "productType": "com.apple.product-type.application",
}

# SwiftPM: the local MontraKit package owns every library target, its test
# targets and internal dependencies. The app target depends only on the
# composition-root products it imports.
local_package = oid("pkg:MontraKit")
objects[local_package] = {
    "isa": "XCLocalSwiftPackageReference",
    "relativePath": "Packages/MontraKit",
}
app_products = []
app_product_builds = []
for product_name in ("MontraFeatures", "MontraLibrary"):
    product_id = oid(f"pkgprod:{product_name}")
    build_id = oid(f"pkgbuild:{product_name}")
    objects[product_id] = {
        "isa": "XCSwiftPackageProductDependency",
        "package": local_package,
        "productName": product_name,
    }
    objects[build_id] = {"isa": "PBXBuildFile", "productRef": product_id}
    app_product_builds.append(build_id)
    app_products.append(product_id)
objects[project]["packageReferences"] = [local_package]
objects[app_target]["packageProductDependencies"] = app_products

objects[app_product_ref] = {
    "isa": "PBXFileReference",
    "explicitFileType": "wrapper.application",
    "includeInIndex": 0,
    "path": f"{APP_NAME}.app",
    "sourceTree": "BUILT_PRODUCTS_DIR",
}

objects[app_frameworks_phase] = {
    "isa": "PBXFrameworksBuildPhase",
    "buildActionMask": 2147483647,
    "files": app_product_builds,
    "runOnlyForDeploymentPostprocessing": 0,
}
objects[app_sources_phase] = {
    "isa": "PBXSourcesBuildPhase",
    "buildActionMask": 2147483647,
    "files": [],
    "runOnlyForDeploymentPostprocessing": 0,
}
objects[app_resources_phase] = {
    "isa": "PBXResourcesBuildPhase",
    "buildActionMask": 2147483647,
    "files": [],
    "runOnlyForDeploymentPostprocessing": 0,
}

# --- Groups and file references ---------------------------------------------
objects[main_group] = {
    "isa": "PBXGroup",
    "children": [app_group, products_group],
    "sourceTree": "<group>",
}
objects[products_group] = {
    "isa": "PBXGroup",
    "children": [app_product_ref],
    "sourceTree": "<group>",
}
objects[app_group] = {
    "isa": "PBXGroup",
    "children": [],
    "path": APP_NAME,
    "sourceTree": "<group>",
}


def add_tree(files, root_group, key_prefix, sources_phase):
    """Mirror the on-disk directory structure as PBXGroups and add Swift build files."""
    groups = {"": root_group}
    all_dirs = set()
    for relative in files:
        parts = relative.split("/")[:-1]
        for depth in range(1, len(parts) + 1):
            all_dirs.add("/".join(parts[:depth]))

    for directory in sorted(all_dirs):
        group_id = oid(f"{key_prefix}:dir:{directory}")
        groups[directory] = group_id
        parent = directory.rsplit("/", 1)[0] if "/" in directory else ""
        objects[group_id] = {
            "isa": "PBXGroup",
            "children": [],
            "path": directory.rsplit("/", 1)[-1],
            "sourceTree": "<group>",
        }
        objects[groups[parent]]["children"].append(group_id)

    for relative in files:
        file_id = oid(f"{key_prefix}:file:{relative}")
        directory = os.path.dirname(relative)
        objects[groups[directory]]["children"].append(file_id)
        objects[file_id] = {
            "isa": "PBXFileReference",
            "lastKnownFileType": "sourcecode.swift",
            "path": os.path.basename(relative),
            "sourceTree": "<group>",
        }
        build_id = oid(f"{key_prefix}:build:{relative}")
        objects[build_id] = {"isa": "PBXBuildFile", "fileRef": file_id}
        objects[sources_phase]["files"].append(build_id)


add_tree(SOURCE_FILES, app_group, "app", app_sources_phase)

# Info.plist (referenced by build setting, not copied as a resource).
plist_relative = "Info.plist"
if (SOURCE_FOLDER / plist_relative).exists():
    plist_id = oid(f"file:{APP_NAME}/{plist_relative}")
    objects[plist_id] = {
        "isa": "PBXFileReference",
        "lastKnownFileType": "text.plist.xml",
        "path": plist_relative,
        "sourceTree": "<group>",
    }
    objects[app_group]["children"].append(plist_id)

# Asset catalog.
assets_relative = "Assets.xcassets"
if (SOURCE_FOLDER / assets_relative).exists():
    assets_id = oid(f"file:{APP_NAME}/{assets_relative}")
    assets_build_id = oid(f"build:{APP_NAME}/{assets_relative}")
    objects[assets_id] = {
        "isa": "PBXFileReference",
        "lastKnownFileType": "folder.assetcatalog",
        "path": assets_relative,
        "sourceTree": "<group>",
    }
    objects[assets_build_id] = {"isa": "PBXBuildFile", "fileRef": assets_id}
    objects[app_group]["children"].append(assets_id)
    objects[app_resources_phase]["files"].append(assets_build_id)

# --- Build configurations ---------------------------------------------------
objects[project_cfg_list] = {
    "isa": "XCConfigurationList",
    "buildConfigurations": [oid("cfg:project:debug"), oid("cfg:project:release")],
    "defaultConfigurationIsVisible": 0,
    "defaultConfigurationName": "Release",
}
objects[app_cfg_list] = {
    "isa": "XCConfigurationList",
    "buildConfigurations": [oid("cfg:app:debug"), oid("cfg:app:release")],
    "defaultConfigurationIsVisible": 0,
    "defaultConfigurationName": "Release",
}

project_common = {
    "ALWAYS_SEARCH_USER_PATHS": "NO",
    "CLANG_ENABLE_MODULES": "YES",
    "CLANG_ENABLE_OBJC_ARC": "YES",
    "COPY_PHASE_STRIP": "NO",
    "ENABLE_STRICT_OBJC_MSGSEND": "YES",
    "GCC_C_LANGUAGE_STANDARD": "gnu17",
    "GCC_NO_COMMON_BLOCKS": "YES",
    "GCC_WARN_64_TO_32_BIT_CONVERSION": "YES",
    "GCC_WARN_ABOUT_RETURN_TYPE": "YES",
    "GCC_WARN_UNDECLARED_SELECTOR": "YES",
    "GCC_WARN_UNINITIALIZED_AUTOS": "YES",
    "GCC_WARN_UNUSED_FUNCTION": "YES",
    "GCC_WARN_UNUSED_VARIABLE": "YES",
    "IPHONEOS_DEPLOYMENT_TARGET": "16.0",
    "MTL_FAST_MATH": "YES",
    "SDKROOT": "iphoneos",
}
project_debug = dict(project_common)
project_debug.update({
    "DEBUG_INFORMATION_FORMAT": "dwarf",
    "GCC_OPTIMIZATION_LEVEL": 0,
    "MTL_ENABLE_DEBUG_INFO": "INCLUDE_SOURCE",
    "ONLY_ACTIVE_ARCH": "YES",
    "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG",
    "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
})
project_release = dict(project_common)
project_release.update({
    "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym",
    "ENABLE_NS_ASSERTIONS": "NO",
    "MTL_ENABLE_DEBUG_INFO": "NO",
    "SWIFT_COMPILATION_MODE": "wholemodule",
    "SWIFT_OPTIMIZATION_LEVEL": "-O",
    "VALIDATE_PRODUCT": "YES",
})

app_common = {
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
    "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
    "CODE_SIGN_STYLE": "Automatic",
    "CURRENT_PROJECT_VERSION": "1",
    "DEVELOPMENT_TEAM": DEVELOPMENT_TEAM,
    "GENERATE_INFOPLIST_FILE": "NO",
    "INFOPLIST_FILE": f"{APP_NAME}/Info.plist",
    "IPHONEOS_DEPLOYMENT_TARGET": "16.0",
    "MARKETING_VERSION": "1.0",
    "PRODUCT_BUNDLE_IDENTIFIER": PRODUCT_BUNDLE_IDENTIFIER,
    "PRODUCT_NAME": "$(TARGET_NAME)",
    "SWIFT_EMIT_LOC_STRINGS": "YES",
    "SWIFT_VERSION": "5.0",
    "TARGETED_DEVICE_FAMILY": "1,2",
}
app_debug = dict(app_common)
app_release = dict(app_common)

for name, settings in (
    ("project:debug", project_debug),
    ("project:release", project_release),
    ("app:debug", app_debug),
    ("app:release", app_release),
):
    objects[oid(f"cfg:{name}")] = {
        "isa": "XCBuildConfiguration",
        "buildSettings": settings,
        "name": "Debug" if name.endswith("debug") else "Release",
    }

PROJECT.mkdir(parents=True, exist_ok=True)
(PROJECT / "project.pbxproj").write_text(serialize(objects), encoding="utf-8")

scheme_dir = PROJECT / "xcshareddata" / "xcschemes"
scheme_dir.mkdir(parents=True, exist_ok=True)
scheme = f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2600" version="1.7">
   <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">
            <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{app_target}" BuildableName="{APP_NAME}.app" BlueprintName="{APP_NAME}" ReferencedContainer="container:{APP_NAME}.xcodeproj"/>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES">
      <BuildableProductRunnable runnableDebuggingMode="0">
         <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{app_target}" BuildableName="{APP_NAME}.app" BlueprintName="{APP_NAME}" ReferencedContainer="container:{APP_NAME}.xcodeproj"/>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES">
      <BuildableProductRunnable runnableDebuggingMode="0">
         <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{app_target}" BuildableName="{APP_NAME}.app" BlueprintName="{APP_NAME}" ReferencedContainer="container:{APP_NAME}.xcodeproj"/>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction buildConfiguration="Debug"/>
   <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
'''
(scheme_dir / f"{APP_NAME}.xcscheme").write_text(scheme, encoding="utf-8")
print(f"Generated {PROJECT} ({len(SOURCE_FILES)} Swift files, app target {APP_NAME})")
