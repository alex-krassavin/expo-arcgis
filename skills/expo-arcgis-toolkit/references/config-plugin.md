# The expo-arcgis-toolkit config plugin

## Contents

- Where it goes
- What it adds by default
- Options
- Examples
- iOS App Transport Security (not a plugin option)
- Android runtime permissions

## Where it goes

List it in `plugins` after `expo-arcgis`, then run `npx expo prebuild --clean` and rebuild the
app. Options only apply after a rebuild.

```json
{ "expo": { "plugins": ["expo-arcgis", "expo-arcgis-toolkit"] } }
```

With options, use the `[name, options]` form:

```json
{
  "expo": {
    "plugins": [
      "expo-arcgis",
      ["expo-arcgis-toolkit", { "jobManager": true, "ar": true }]
    ]
  }
}
```

Entries the app already has (its own `NSCameraUsageDescription`, say) are kept: the plugin only
adds what is missing.

## What it adds by default

- iOS: `NSCameraUsageDescription` and `NSMicrophoneUsageDescription`, for `FeatureFormView`'s
  attachments and barcodes.
- For `OfflineMapAreas`:
  - iOS: the offline manager's background task identifiers (`BGTaskSchedulerPermittedIdentifiers`)
    and the `fetch` background mode. Without them, `OfflineMapAreas` shows nothing on iOS.
  - Android: `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_DATA_SYNC` and `POST_NOTIFICATIONS`, for
    the downloads.

## Options

| Option | Type | Default | What it does |
|---|---|---|---|
| `cameraUsageDescription` | `string \| false` | a sentence about attachments and barcodes (and AR with `ar`) | iOS camera description. `false` leaves it out. |
| `microphoneUsageDescription` | `string \| false` | a sentence about video attachments | iOS microphone description. `false` leaves it out. |
| `offlineMapAreas` | `boolean` | `true` | `false` leaves out what `OfflineMapAreas` needs. |
| `jobManager` | `boolean` | `false` | `true` permits the background task of `jobManager` (iOS) and adds the `fetch` background mode. Without it, `jobManager`'s functions throw on iOS. |
| `oAuthRedirectUris` | `string[]` | none | Android: declares the Kotlin Toolkit's `AuthenticationActivity` with an intent filter for each URI. List the `redirectUrl` of every `oAuthUserConfigurations` and `iapConfigurations` entry of `<Authenticator>`. iOS needs nothing. |
| `ar` | `boolean \| { arcore?, arcoreApiKey?, locationWhenInUseUsageDescription? }` | off | What the AR views need (below). |

`oAuthRedirectUris` rules:

- Each URI must look like `scheme://host[/path]`, such as `my-app-auth://auth`. Anything else fails
  the prebuild.
- Give sign-in redirects a scheme of their own, not the app's `scheme` from app.json. The app's
  scheme opens its main activity as well, so Android would ask which one to open (the plugin
  warns).
- Register the same URL as a redirect URL of the OAuth app on the portal.

`ar` adds:

- iOS: the camera description (for ARKit) and `NSLocationWhenInUseUsageDescription` (for
  `WorldScaleSceneView`). Word the location one with `ar: { locationWhenInUseUsageDescription }`,
  or leave it out with `false`.
- Android: the `CAMERA`, `ACCESS_FINE_LOCATION` and `ACCESS_COARSE_LOCATION` permissions, and
  ARCore's `com.google.ar.core` meta-data.
  - `ar: true` (or `ar: { arcore: 'optional' }`) makes ARCore optional: the app installs on devices
    without it, where the AR views report `failedToInitialize`.
  - `ar: { arcore: 'required' }` makes it required: Google Play shows the app on ARCore devices
    only, and installs Google Play Services for AR with it.
  - `ar: { arcoreApiKey: '…' }` sets the Google Cloud API key (with the ARCore API) that
    `WorldScaleSceneView`'s `worldScaleTrackingMode="geospatial"` needs.

## Examples

Everything, in app.config.js (where environment variables are available):

```js
// app.config.js
module.exports = {
  expo: {
    scheme: 'my-app',
    plugins: [
      ['expo-arcgis', { apiKey: process.env.ARCGIS_API_KEY }],
      [
        'expo-arcgis-toolkit',
        {
          cameraUsageDescription: 'Take photos to attach to inspections.',
          microphoneUsageDescription: false,
          jobManager: true,
          // The redirectUrl of the Authenticator's OAuth configuration: a scheme of its own.
          oAuthRedirectUris: ['my-app-auth://auth'],
          ar: { arcore: 'required', arcoreApiKey: process.env.ARCORE_API_KEY },
        },
      ],
    ],
  },
};
```

An app that doesn't use `OfflineMapAreas` and wants no extra permissions:

```json
["expo-arcgis-toolkit", { "offlineMapAreas": false }]
```

## iOS App Transport Security (not a plugin option)

To let `<Authenticator promptForUntrustedHosts>` ask about a host with an untrusted certificate,
allow the host in Info.plist first: App Transport Security rejects it before the SDK can ask. Set
it through `ios.infoPlist`. That replaces Expo's own `NSAppTransportSecurity` entry, so keep
`NSAllowsLocalNetworking`: a development build loads its JavaScript from the local network.

```json
{
  "expo": {
    "ios": {
      "infoPlist": {
        "NSAppTransportSecurity": {
          "NSAllowsLocalNetworking": true,
          "NSExceptionDomains": {
            "my-server.example.com": { "NSExceptionAllowsInsecureHTTPLoads": true }
          }
        }
      }
    }
  }
}
```

## Android runtime permissions

The plugin declares permissions; Android 13+ still asks the user for notifications at runtime. To
see `OfflineMapAreas`' download progress there, request it:

```ts
import { PermissionsAndroid, Platform } from 'react-native';

export async function requestDownloadNotifications(): Promise<void> {
  if (Platform.OS === 'android' && Platform.Version >= 33) {
    await PermissionsAndroid.request(PermissionsAndroid.PERMISSIONS.POST_NOTIFICATIONS);
  }
}
```

The location permission for `LocationButton` and `<MapView locationDisplay>` comes from
expo-arcgis's own plugin (its `locationWhenInUseUsageDescription` option), not from this one.
