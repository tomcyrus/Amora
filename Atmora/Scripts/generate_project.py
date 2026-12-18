"""Generate the standard Xcode app and embedded WidgetKit extension project."""
from pathlib import Path
import hashlib
import plistlib

root = Path(__file__).resolve().parents[1]
project = root / 'ATMORA.xcodeproj'
project.mkdir(exist_ok=True)
old = project / 'project.xcproj'
if old.exists():
    old.rename(root / 'Design' / 'LegacyATMORA.xcproj')

def uid(name):
    return hashlib.sha256(name.encode()).hexdigest()[:24].upper()

def quoted(value):
    return '"' + str(value).replace('\\', '\\\\').replace('"', '\\"') + '"'

objects = []
def obj(name, content):
    objects.append(f'{uid(name)} = {{ {content} }};')
    return uid(name)

def ref(path, kind='sourcecode.swift'):
    return obj('file:'+path, f'isa = PBXFileReference; lastKnownFileType = {quoted(kind)}; path = {quoted(path)}; sourceTree = "<group>";')

app_sources = sorted(str(p.relative_to(root)) for p in (root/'MyApp').glob('*.swift'))
shared = ['Shared/WidgetData.swift']
widget_sources = ['Widgets/AtmoraWidgets.swift', 'MyApp/OpenWeatherClient.swift'] + shared
files = {}
for path in sorted(set(app_sources+widget_sources)):
    files[path] = ref(path)
for path, kind in [('MyApp/Assets.xcassets','folder.assetcatalog'), ('MyApp/LaunchScreen.storyboard','file.storyboard'), ('MyApp/OpenWeather.local.plist','text.plist.xml'), ('Widgets/Info.plist','text.plist.xml'), ('MyApp/MyApp.entitlements','text.plist.entitlements'), ('Widgets/Widgets.entitlements','text.plist.entitlements')]:
    files[path] = ref(path, kind)

app_product = obj('product:app', 'isa = PBXFileReference; explicitFileType = wrapper.application; path = ATMORA.app; sourceTree = BUILT_PRODUCTS_DIR;')
widget_product = obj('product:widget', 'isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; path = AtmoraWidgets.appex; sourceTree = BUILT_PRODUCTS_DIR;')
products = obj('products', f'isa = PBXGroup; children = ({app_product}, {widget_product},); name = Products; sourceTree = "<group>";')
main_group = obj('main', f'isa = PBXGroup; children = ({", ".join(files.values())}, {products},); sourceTree = "<group>";')

def buildfile(target, path):
    return obj('build:'+target+path, f'isa = PBXBuildFile; fileRef = {files[path]};')

def phase(name, isa, items, extra=''):
    return obj(name, f'isa = {isa}; buildActionMask = 2147483647; files = ({", ".join(items)},); runOnlyForDeploymentPostprocessing = 0; {extra}')

app_compile = phase('app:sources', 'PBXSourcesBuildPhase', [buildfile('app',p) for p in app_sources+shared])
widget_compile = phase('widget:sources', 'PBXSourcesBuildPhase', [buildfile('widget',p) for p in widget_sources])
app_resources = phase('app:resources','PBXResourcesBuildPhase',[buildfile('app',p) for p in ['MyApp/Assets.xcassets','MyApp/OpenWeather.local.plist','MyApp/LaunchScreen.storyboard']])
widget_resources = phase('widget:resources','PBXResourcesBuildPhase',[buildfile('widget','MyApp/OpenWeather.local.plist')])
app_frameworks = phase('app:frameworks','PBXFrameworksBuildPhase',[])
widget_frameworks = phase('widget:frameworks','PBXFrameworksBuildPhase',[])
embed_file = obj('embed:file', f'isa = PBXBuildFile; fileRef = {widget_product}; settings = {{ ATTRIBUTES = (RemoveHeadersOnCopy,); }};')
embed = phase('embed:phase','PBXCopyFilesBuildPhase',[embed_file], 'dstPath = ""; dstSubfolderSpec = 13; name = "Embed App Extensions";')
proxy = obj('proxy', f'isa = PBXContainerItemProxy; containerPortal = {uid("project")}; proxyType = 1; remoteGlobalIDString = {uid("target:widget")}; remoteInfo = AtmoraWidgets;')
dependency = obj('dependency', f'isa = PBXTargetDependency; target = {uid("target:widget")}; targetProxy = {proxy};')

def configs(scope, common):
    ids=[]
    for name in ['Debug','Release']:
        settings=dict(common)
        settings['SWIFT_OPTIMIZATION_LEVEL']='-Onone' if name=='Debug' else '-O'
        if name=='Debug': settings.update({'SWIFT_ACTIVE_COMPILATION_CONDITIONS':'DEBUG $(inherited)', 'ENABLE_TESTABILITY':'YES', 'ONLY_ACTIVE_ARCH':'YES'})
        value=' '.join(f'{key} = {quoted(value)};' for key,value in settings.items())
        ids.append(obj('config:'+scope+name,f'isa = XCBuildConfiguration; buildSettings = {{ {value} }}; name = {name};'))
    return obj('configs:'+scope,f'isa = XCConfigurationList; buildConfigurations = ({", ".join(ids)},); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;')

base={'CLANG_ENABLE_MODULES':'YES','CLANG_ENABLE_OBJC_ARC':'YES','SWIFT_VERSION':'5.0','IPHONEOS_DEPLOYMENT_TARGET':'27.2','SDKROOT':'iphoneos','SUPPORTED_PLATFORMS':'iphoneos iphonesimulator','TARGETED_DEVICE_FAMILY':'1,2','CODE_SIGN_STYLE':'Automatic','DEVELOPMENT_TEAM':'P5RKH4XQ8F','CURRENT_PROJECT_VERSION':'3','MARKETING_VERSION':'1.1','ENABLE_USER_SCRIPT_SANDBOXING':'YES'}
project_configs=configs('project',base)
app_settings={'PRODUCT_NAME':'ATMORA','PRODUCT_BUNDLE_IDENTIFIER':'com.atmora.app','GENERATE_INFOPLIST_FILE':'YES','INFOPLIST_KEY_CFBundleDisplayName':'Atmora','INFOPLIST_KEY_NSCameraUsageDescription':'Photograph or scan clothing to add to your Atmora wardrobe.','INFOPLIST_KEY_NSLocationWhenInUseUsageDescription':'Find local weather, nearby cities, and outfits for your current location.','INFOPLIST_KEY_UIApplicationSceneManifest_Generation':'YES','ASSETCATALOG_COMPILER_APPICON_NAME':'AppIcon','INFOPLIST_KEY_UISupportedInterfaceOrientations':'UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight','CODE_SIGN_ENTITLEMENTS':'MyApp/MyApp.entitlements','SWIFT_DEFAULT_ACTOR_ISOLATION':'MainActor','SWIFT_APPROACHABLE_CONCURRENCY':'YES','LD_RUNPATH_SEARCH_PATHS':'$(inherited) @executable_path/Frameworks','ENABLE_PREVIEWS':'YES'}
# A generated Info.plist alone cannot express URL-type and background-mode arrays.
app_settings.update({'GENERATE_INFOPLIST_FILE':'NO','INFOPLIST_FILE':'MyApp/Info.plist'})
app_configs=configs('app',app_settings)
widget_configs=configs('widget',{'PRODUCT_NAME':'AtmoraWidgets','PRODUCT_BUNDLE_IDENTIFIER':'com.atmora.app.widgets','INFOPLIST_FILE':'Widgets/Info.plist','GENERATE_INFOPLIST_FILE':'NO','CODE_SIGN_ENTITLEMENTS':'Widgets/Widgets.entitlements','APPLICATION_EXTENSION_API_ONLY':'YES','SKIP_INSTALL':'YES','LD_RUNPATH_SEARCH_PATHS':'$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks'})
obj('target:app',f'isa = PBXNativeTarget; buildConfigurationList = {app_configs}; buildPhases = ({app_compile}, {app_frameworks}, {app_resources}, {embed},); buildRules = (); dependencies = ({dependency},); name = ATMORA; productName = ATMORA; productReference = {app_product}; productType = "com.apple.product-type.application";')
obj('target:widget',f'isa = PBXNativeTarget; buildConfigurationList = {widget_configs}; buildPhases = ({widget_compile}, {widget_frameworks}, {widget_resources},); buildRules = (); dependencies = (); name = AtmoraWidgets; productName = AtmoraWidgets; productReference = {widget_product}; productType = "com.apple.product-type.app-extension";')
obj('project',f'isa = PBXProject; attributes = {{ LastUpgradeCheck = 2720; }}; buildConfigurationList = {project_configs}; compatibilityVersion = "Xcode 16.0"; developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (en, Base,); mainGroup = {main_group}; productRefGroup = {products}; projectDirPath = ""; projectRoot = ""; targets = ({uid("target:app")}, {uid("target:widget")},);')
(project/'project.pbxproj').write_text('// !$*UTF8*$!\n{ archiveVersion = 1; classes = {}; objectVersion = 77; objects = {\n'+ '\n'.join(objects).replace('files = (,);', 'files = ();')+'\n}; rootObject = '+uid('project')+'; }\n')
scheme=project/'xcshareddata/xcschemes/ATMORA.xcscheme';scheme.parent.mkdir(parents=True,exist_ok=True)
scheme.write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2720" version="1.3"><BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{uid('target:app')}" BuildableName="ATMORA.app" BlueprintName="ATMORA" ReferencedContainer="container:ATMORA.xcodeproj"/></BuildActionEntry></BuildActionEntries></BuildAction><TestAction buildConfiguration="Debug"/><LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{uid('target:app')}" BuildableName="ATMORA.app" BlueprintName="ATMORA" ReferencedContainer="container:ATMORA.xcodeproj"/></BuildableProductRunnable></LaunchAction><ProfileAction buildConfiguration="Release"/><AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/></Scheme>''')

app_info={'CFBundleDevelopmentRegion':'$(DEVELOPMENT_LANGUAGE)','CFBundleDisplayName':'Atmora','CFBundleExecutable':'$(EXECUTABLE_NAME)','CFBundleIdentifier':'$(PRODUCT_BUNDLE_IDENTIFIER)','CFBundleInfoDictionaryVersion':'6.0','CFBundleName':'$(PRODUCT_NAME)','CFBundlePackageType':'APPL','CFBundleShortVersionString':'$(MARKETING_VERSION)','CFBundleVersion':'$(CURRENT_PROJECT_VERSION)','LSRequiresIPhoneOS':True,'NSCameraUsageDescription':'Photograph or scan clothing to add to your Atmora wardrobe.','NSLocationWhenInUseUsageDescription':'Find local weather, nearby cities, and outfits for your current location.','UIApplicationSceneManifest':{'UIApplicationSupportsMultipleScenes':False},'UILaunchStoryboardName':'LaunchScreen','UIStatusBarStyle':'UIStatusBarStyleLightContent','UISupportedInterfaceOrientations':['UIInterfaceOrientationPortrait','UIInterfaceOrientationLandscapeLeft','UIInterfaceOrientationLandscapeRight'],'UISupportedInterfaceOrientations~ipad':['UIInterfaceOrientationPortrait','UIInterfaceOrientationPortraitUpsideDown','UIInterfaceOrientationLandscapeLeft','UIInterfaceOrientationLandscapeRight'],'UIBackgroundModes':['audio'],'CFBundleURLTypes':[{'CFBundleURLName':'com.atmora.routes','CFBundleURLSchemes':['atmora']}]}
(root/'MyApp/Info.plist').write_bytes(plistlib.dumps(app_info))
widget_info={'CFBundleDevelopmentRegion':'$(DEVELOPMENT_LANGUAGE)','CFBundleDisplayName':'Atmora Widgets','CFBundleExecutable':'$(EXECUTABLE_NAME)','CFBundleIdentifier':'$(PRODUCT_BUNDLE_IDENTIFIER)','CFBundleInfoDictionaryVersion':'6.0','CFBundleName':'$(PRODUCT_NAME)','CFBundlePackageType':'XPC!','CFBundleShortVersionString':'$(MARKETING_VERSION)','CFBundleVersion':'$(CURRENT_PROJECT_VERSION)','NSExtension':{'NSExtensionPointIdentifier':'com.apple.widgetkit-extension'}}
(root/'Widgets/Info.plist').write_bytes(plistlib.dumps(widget_info))
for path in ['MyApp/MyApp.entitlements','Widgets/Widgets.entitlements']:
    (root/path).write_bytes(plistlib.dumps({'com.apple.security.application-groups':['group.com.atmora.shared']}))
print('Generated ATMORA app and embedded AtmoraWidgets extension.')

# Keep the original project entry point usable with the same app and extension.
legacy = root / 'Untitled Project.xcodeproj'
legacy.mkdir(exist_ok=True)
old_metadata = legacy / 'project.xcproj'
if old_metadata.exists():
    old_metadata.rename(root / 'Design' / 'LegacyUntitled.xcproj')
(legacy/'project.pbxproj').write_bytes((project/'project.pbxproj').read_bytes())
legacy_schemes = legacy/'xcshareddata/xcschemes'
legacy_schemes.mkdir(parents=True,exist_ok=True)
legacy_scheme = scheme.read_text().replace('container:ATMORA.xcodeproj', 'container:Untitled Project.xcodeproj')
(legacy_schemes/'ATMORA.xcscheme').write_text(legacy_scheme)
(legacy_schemes/'MyApp.xcscheme').write_text(legacy_scheme)
