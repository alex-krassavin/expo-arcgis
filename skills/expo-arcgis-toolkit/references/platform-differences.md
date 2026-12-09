# Platform differences

The API is the same on iOS and Android. Where the Swift and Kotlin Toolkits differ, it follows each
platform's own, and doesn't make up what a platform lacks:
- A component that one platform's Toolkit lacks renders nothing on the other platform, and warns
  once in development (`[expo-arcgis-toolkit] <Search> is iOS-only: …`). It doesn't throw.
- A function or setting that one platform lacks does nothing on the other.
- To show something else where a component is missing, branch on `Platform.OS`. Don't branch just
  to avoid an error: there is none.

## Components

| Component | iOS | Android |
|---|:-:|:-:|
| `Compass`, `Scalebar`, `FloorFilter`, `BasemapGallery` | ✓ | ✓ |
| `Bookmarks`, `BuildingExplorer` (Android since ArcGIS 300.2) | ✓ | ✓ |
| `PopupView`, `FeatureFormView`, `UtilityNetworkTrace`, `OfflineMapAreas` | ✓ | ✓ |
| `Authenticator` | ✓ | ✓ |
| `TableTopSceneView`, `FlyoverSceneView`, `WorldScaleSceneView` | ✓ | ✓ |
| `OverviewMap`, `LocationButton`, `Search`, `FloatingPanel` | ✓ | — |
| `jobManager` (its functions do nothing on Android) | ✓ | — |
| `Legend` | — | ✓ |

## Settings that differ

Each setting keeps its own platform's name. To configure both platforms, pass both.

| Component | iOS only | Android only |
|---|---|---|
| `Compass` | (default `size` 44) | (default `size` 50) |
| `FloorFilter` | `automaticSelectionMode`, `automaticSingleSiteSelectionDisabled`, `levelSelectorWidth` | `uiProperties` (colors, button size, which buttons show) |
| `Bookmarks` | `onIsPresentedChange` (the Kotlin list isn't presented) | — |
| `BuildingExplorer` | `onSelectionChange` (the Kotlin Toolkit doesn't report the selection) | — |
| `FeatureFormView` | `editingButtons`; the close button shows only with `onDismiss` | `showFormActions`, `showCloseIcon` |
| `PopupView` | the close button shows only with `onDismiss` | `showCloseIcon` |
| `Authenticator` | `promptForUntrustedHosts` (the Kotlin Toolkit always asks) | `dismissAll()` on its ref |
| `TableTopSceneView` | `coachingOverlayHidden` | `requestCameraPermissionAutomatically`, `onInitializationStatusChange` |
| `FlyoverSceneView` | `initialHeading` unset follows the compass | `onInitializationStatusChange`; `initialHeading` unset is 0 |
| `WorldScaleSceneView` | `trackingMode`, `calibrationViewHidden`, `calibrationButtonAlignment`, `onCalibratingChange` | `worldScaleTrackingMode`, `onInitializationStatusChange`, `onTrackingErrorChange` |

## App setup that differs

| Need | iOS | Android |
|---|---|---|
| OAuth and IAP redirects | nothing | the plugin's `oAuthRedirectUris` |
| An untrusted host | allow it in App Transport Security (`ios.infoPlist`), and `promptForUntrustedHosts` | nothing: the Toolkit asks |
| `OfflineMapAreas` | background downloads in Info.plist (the plugin's default) | download permissions (the plugin's default), and `POST_NOTIFICATIONS` requested at runtime on Android 13+ |
| `jobManager` | the plugin's `jobManager: true` | not available |
| AR | ARKit; the plugin's `ar` adds the camera and location descriptions | ARCore; the plugin's `ar` adds the permissions and ARCore's entry, optional or required |
