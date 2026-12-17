# expo-arcgis

Native **ArcGIS Maps SDK** for React Native, as an [Expo module](https://docs.expo.dev/modules/overview/).
It wraps the ArcGIS Maps SDK for **Kotlin** (Android) and **Swift** (iOS) and exposes a declarative,
SDK-faithful component API to JS/TS — `<MapView>` / `<SceneView>` with layers, graphics, geometry,
editing, query, analysis, geocoding, routing, geoprocessing, utility networks, offline, real-time and
authentication.

📖 **[Documentation & samples →](https://mapforge.dev)**

## Features

| Area | What's covered |
|---|---|
| **2D / 3D** | `<MapView>` + `<Map>`; `<SceneView>` + `<Scene>` (surface, camera, web scenes, light/shadows); `<LocalSceneView>` for local scenes |
| **Layers** | Feature, Tile, MapImage, Vector-tile, Raster, WMS, WMTS, KML, Scene, IntegratedMesh, PointCloud, OGC 3D Tiles, WebTiled, OpenStreetMap, WFS, OGC API Features, DynamicEntity (stream), Annotation, Dimension, BuildingScene (3D), OrientedImagery, SubtypeFeature, **Group** (container), **FeatureCollection** (in-memory), **GeoPackage** (local `.gpkg`) |
| **Graphics** | `<GraphicsOverlay>` + `<Graphic>`, symbols (simple marker/line/fill, text, 3D scene symbol, picture-marker), renderers (simple / unique-value / class-breaks), labels, clustering |
| **Geometry** | `geometryEngine` (buffer, project, distance, intersect, …), `coordinateFormatter`, codec for all geometry types |
| **Query** | feature query / count / extent / statistics on a `<FeatureLayer>` ref; `identify` on a view ref |
| **Editing** | add / update / delete features, `<GeometryEditor>` (tools), feature templates |
| **Location** | device location, simulated location data source, `onLocationChange` |
| **Geocoding** | `geocoder.geocode` / `reverseGeocode` / `suggest`, offline `.loc` locators |
| **Routing** | `router.solveRoute` / directions, travel modes, point barriers, curb approach; `router.createRouteTracker` turn-by-turn navigation |
| **Analysis (3D)** | `<AnalysisOverlay>` + `<Viewshed>` / `<LineOfSight>` / `<DistanceMeasurement>` |
| **Geoprocessing** | `geoprocessor.execute` → `JobRef` (progress + cancel), typed parameters |
| **Utility network** | `<UtilityNetwork>` load + trace, named configs, associations, `describeNetwork` |
| **Offline** | `offline.*` generate offline map, preplanned areas, geodatabase, tile / vector-tile export, sync — all as a cancellable `JobRef`; mobile map / scene packages |
| **Real-time** | `<DynamicEntityLayer>` (stream service), query, custom data source, stream filter |
| **Auth** | API key, token (challenge handler), OAuth user sign-in, app credential |
| **Toolkit** | The ArcGIS Toolkits' components (compass, search, popups, feature forms, offline map areas, sign-in, augmented reality…) are in [`expo-arcgis-toolkit`](https://www.npmjs.com/package/expo-arcgis-toolkit) |

## Requirements

| | Supported |
|---|---|
| Expo | SDK **56**, **57** and **58** (New Architecture) |
| iOS | **18.0+**, built with **Xcode 27** (ArcGIS 300.2's Swift package needs Swift 6.4) |
| Android | **API 29+** (Android 10), compileSdk **37** — ArcGIS 300.2 dropped Android 9 (API 28) |
| Auth | An [ArcGIS API key](https://developers.arcgis.com/documentation/security-and-authentication/api-key-authentication/) (or token / OAuth) |

Every change is built in a fresh app on each supported Expo SDK — Android, iOS, and a typecheck +
bundle — so the table is what CI checks, not a guess:

| Expo SDK | React Native |
|---|---|
| 58 | 0.88 (verified on the beta, 0.88.0-rc.3) |
| 57 | 0.86 |
| 56 | 0.85 |

The iOS and Android minimums come from ArcGIS Maps SDK 300.2; the config plugin raises your app to
them. On **Xcode 27**, Expo SDK 56 builds only from **56.0.23** on (`npx expo install --fix`) —
earlier `expo-modules-jsi` releases don't compile with its Swift. On Android, ArcGIS 300.2 brings
Jetpack Compose 1.12 and AndroidX Core 1.19, which ask for Android Gradle plugin 9.1; Expo SDK 56
and 57 build with AGP 8.x, so below 9.1 the plugin skips the app's AAR metadata check (from 0.9.1).

This is a native module — it does **not** run in Expo Go. Use a development build (`expo prebuild` + `run:ios`/`run:android`).

## Install

```sh
npx expo install expo-arcgis
```

Add the config plugin to your app config. It wires the Esri Maven repository (Android), raises
`minSdk` / `compileSdk` and the iOS deployment target, and (optionally) injects your API key.

```js
// app.config.js
module.exports = {
  expo: {
    plugins: [
      ['expo-arcgis', { apiKey: process.env.ARCGIS_API_KEY }],
    ],
  },
};
```

Then regenerate the native projects:

```sh
npx expo prebuild --clean
```

### Config plugin options

| Option | Type | Default | Purpose |
|---|---|---|---|
| `apiKey` | `string` | – | Written to `strings.xml` (`arcgis_api_key`) / `Info.plist` (`ArcGISAPIKey`) and read at init. |
| `androidMavenUrl` | `string` | Esri artifactory | Override the ArcGIS Maven repository. |
| `androidMinSdkVersion` | `number` | `28` | Minimum Android SDK. |
| `androidCompileSdkVersion` | `number` | `37` | Android compileSdk. |
| `iosDeploymentTarget` | `string` | `18.0` | Minimum iOS deployment target. |
| `locationWhenInUseUsageDescription` | `string` | – | Opt into location permissions for showing device position. |

## Quick start

The API is declarative and mirrors the ArcGIS SDK object model — a `<Map>` model inside a `<MapView>`
host, wrapped in `<MapSettings>`:

```tsx
import { MapSettings, Map, MapView, FeatureLayer } from 'expo-arcgis';

export function Screen() {
  return (
    <MapSettings config={{ apiKey: process.env.EXPO_PUBLIC_ARCGIS_API_KEY }}>
      <Map
        basemap="arcGISTopographic"
        initialViewpoint={{ latitude: 34.027, longitude: -118.805, scale: 72_000 }}
      >
        <FeatureLayer url="https://services.arcgis.com/.../FeatureServer/0" />
        <MapView
          style={{ flex: 1 }}
          onMapLoaded={() => console.log('loaded')}
          onMapLoadError={(e) => console.warn(e.nativeEvent.message)}
        />
      </Map>
    </MapSettings>
  );
}
```

3D works the same way with `<Scene>` + `<SceneView>`. Imperative namespaces don't need a view:

```ts
import { geometryEngine, geocoder, type Geometry } from 'expo-arcgis';

const point: Geometry = { type: 'point', x: -118.805, y: 34.027 };
const buffered = geometryEngine.geodesicBuffer(point, 500, 'meters');
const [hit] = await geocoder.geocode('Los Angeles');
```

## API overview

- **Views & models** — `MapSettings`, `Map`, `Scene`, `MapView`, `SceneView`, `LocalSceneView`, `Callout`
- **Layers** — `FeatureLayer`, `TileLayer`, `MapImageLayer`, `SceneLayer`, `VectorTileLayer`,
  `IntegratedMeshLayer`, `PointCloudLayer`, `Ogc3DTilesLayer`, `WebTiledLayer`, `OpenStreetMapLayer`,
  `WmsLayer`, `WmtsLayer`, `RasterLayer`, `KmlLayer`, `WfsLayer`, `OgcFeatureLayer`, `DynamicEntityLayer`,
  `AnnotationLayer`, `DimensionLayer`, `BuildingSceneLayer`, `OrientedImageryLayer`, `SubtypeFeatureLayer`,
  `GroupLayer`, `FeatureCollectionLayer`, `GeoPackageLayer`
- **Point cloud** — `<PointCloudLayer renderer filters>`: `rgb` / `class-breaks` / `stretch` /
  `unique-value` renderers, value / return / bitfield filters, plus `ref.getAttributes()`
- **Graphics & analysis** — `GraphicsOverlay`, `Graphic`, `AnalysisOverlay`, `Viewshed`, `LineOfSight`,
  `DistanceMeasurement`, `GeometryEditor`, `UtilityNetwork`
- **Namespaces** — `geometryEngine`, `coordinateFormatter`, `geocoder`, `router`, `geoprocessor`, `offline`
- **Auth** — `setTokenCredential`, `signInWithOAuth`, `setAppCredential`, `signOut`,
  `enablePersistentCredentialStore` (sign-ins kept across launches); prompts for them come from
  expo-arcgis-toolkit's `<Authenticator>`
- **Hooks** — `useMapSettings`, `useGeoModel`, `useGeoView`, `useGraphicsOverlay`

You can also set the key imperatively: `import ExpoArcgis from 'expo-arcgis'; ExpoArcgis.setApiKey('KEY')`.

## Example app

The repository's [`example/`](https://github.com/alex-krassavin/expo-arcgis/tree/main/example) app
runs every sample. From a clone of the repository:

```sh
npm install                                    # the packages, built on install
cd example
npm install
ARCGIS_API_KEY=your_key npx expo run:android   # or run:ios (needs Xcode 27)
```

## AI agents

The package ships an [Agent Skill](https://agentskills.io) for coding agents, in
`node_modules/expo-arcgis/skills/expo-arcgis/`. To install it in Claude Code:

```text
/plugin marketplace add alex-krassavin/expo-arcgis
/plugin install expo-arcgis@expo-arcgis
```

For Codex, Cursor, Gemini CLI, GitHub Copilot and other agents, run
`npx skills add ./node_modules/expo-arcgis`. [AI agents](https://mapforge.dev/guides/ai-agents/)
has each agent's steps, and the docs as `llms.txt`.

## License

MIT © Alexandr Krassavin. See [LICENSE](./LICENSE).
