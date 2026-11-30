# Augmented reality: TableTopSceneView, FlyoverSceneView, WorldScaleSceneView

## Contents

- What they are
- Requirements
- The scene's surface
- TableTopSceneView
- FlyoverSceneView
- WorldScaleSceneView
- Examples

## What they are

Each is expo-arcgis's `<SceneView>` shown in augmented reality: ARKit on iOS, ARCore on Android.
- Use one **in place of** `<SceneView>`, inside a `<Scene>`. Don't nest a `<SceneView>` in it.
- Give it a size like a scene view (`style={{ flex: 1 }}`).
- Overlays (`<GraphicsOverlay>`…) go inside it as children, and its events (`onTap`…) and ref
  (`useRef<SceneViewHandle>()`, with `identify`…) work as a scene view's do.
- The device's movement controls the camera, so `camera`, `cameraController`, `orbitGraphic` and
  `container` aren't props of these views.

| View | What the user sees |
|---|---|
| `TableTopSceneView` | The scene on a physical surface, such as a table. Once a surface is detected, the user taps it to place the scene, and walks around it. |
| `FlyoverSceneView` | No camera feed: as the device moves, the camera flies over the scene from its initial location. |
| `WorldScaleSceneView` | The scene lined up with the world around the device, so data shows where it is, such as pipes under the street. |

## Requirements

- **A real device.** The iOS simulator has no ARKit, and an Android emulator has no ARCore unless
  Google Play Services for AR is installed on it. Don't plan to test AR in a simulator.
- **The toolkit plugin's `ar` option**, then a rebuild ([config-plugin.md](config-plugin.md)). It
  adds the camera, and the location that `WorldScaleSceneView` needs, on both platforms, plus
  ARCore's entry on Android. ARCore is optional with `ar: true`; `ar: { arcore: 'required' }`
  limits the app to ARCore devices on Google Play.
- On Android, the views report why they failed to initialize through
  `onInitializationStatusChange` (ARCore missing, the camera permission denied…). The Swift
  Toolkit reports no status, so on iOS it isn't called.

`ArInitializationStatus` is `{ status: 'initializing' | 'detectingPlanes' | 'initialized' | 'failedToInitialize'; error?: string }`.

## The scene's surface

For the camera feed to show through the scene (tabletop and world-scale), make the scene's surface
transparent. Those two views also need a camera that can go below the surface:

```ts
import type { Surface } from 'expo-arcgis';

export const AR_SURFACE: Surface = {
  elevationSources: [
    { url: 'https://elevation3d.arcgis.com/arcgis/rest/services/WorldElevation3D/Terrain3D/ImageServer' },
  ],
  opacity: 0,
  navigationConstraint: 'unconstrained',
};
```

Pass it as `<Scene surface={AR_SURFACE}>`. The flyover view shows no camera feed, so it keeps an
opaque surface.

## TableTopSceneView

| Prop | Type | Default | Platform |
|---|---|---|---|
| `anchorPoint` | `ArLocation` `{ latitude, longitude, altitude? }` (required): the scene location that sits on the tapped surface | | both |
| `translationFactor` | `number` (required): scene meters per meter the device moves; 1000 for a 1:1000 model | | both |
| `clippingDistance` | `number`: clips the scene to this many meters around the anchor point | none | both |
| `coachingOverlayHidden` | `boolean`: hides the coaching overlay that shows how to find a surface | `false` | iOS |
| `requestCameraPermissionAutomatically` | `boolean` | `true` | Android |
| `onInitializationStatusChange` | `(status: ArInitializationStatus) => void` | | Android |

## FlyoverSceneView

| Prop | Type | Default | Platform |
|---|---|---|---|
| `initialLocation` | `ArLocation` (required): where the camera starts; give an `altitude` | | both |
| `translationFactor` | `number` (required): scene meters per meter the device moves | | both |
| `initialHeading` | `number`, in degrees | iOS: the device's compass heading; Android: 0 | both |
| `onInitializationStatusChange` | `(status: ArInitializationStatus) => void` | | Android |

## WorldScaleSceneView

The tracking settings differ per platform, each with its own Toolkit's name. Pass both to
configure both.

| Prop | Type | Default | Platform |
|---|---|---|---|
| `clippingDistance` | `number`: clips the scene to this many meters around the camera | none | both |
| `trackingMode` | `'worldTracking'` (location and compass) \| `'geoTracking'` (Apple's geo tracking, where available) \| `'preferGeoTracking'` | `'worldTracking'` | iOS |
| `calibrationViewHidden` | `boolean`: hides the calibration view (heading and elevation) | `false` | iOS |
| `calibrationButtonAlignment` | `CalibrationButtonAlignment` (the nine alignments, like `'top'`, `'bottomTrailing'`) | `'bottom'` | iOS |
| `onCalibratingChange` | `(isCalibrating: boolean) => void` | | iOS |
| `worldScaleTrackingMode` | `'world'` (location and compass) \| `'geospatial'` (Google's Geospatial API, where Street View covers the area) | `'world'` | Android |
| `onInitializationStatusChange` | `(status: ArInitializationStatus) => void` | | Android |
| `onTrackingErrorChange` | `(error: string \| null) => void`: `null` once tracking recovers | | Android |

`worldScaleTrackingMode="geospatial"` needs a Google Cloud API key with the ARCore API, set with
the plugin's `ar: { arcoreApiKey }`.

## Examples

A tabletop scene (Portland's buildings at 1:1000), with its Android status:

```tsx
import { useState } from 'react';
import { Text, View } from 'react-native';
import { Scene, SceneLayer } from 'expo-arcgis';
import { TableTopSceneView } from 'expo-arcgis-toolkit';

export default function TableTop() {
  const [status, setStatus] = useState('Point the camera at a table, then tap it.');
  return (
    <View style={{ flex: 1 }}>
      <Scene surface={{ opacity: 0, navigationConstraint: 'unconstrained' }}>
        <SceneLayer url="https://tiles.arcgis.com/tiles/P3ePLMYs2RVChkJx/arcgis/rest/services/DevA_BuildingShells/SceneServer" />
        <TableTopSceneView
          style={{ flex: 1 }}
          anchorPoint={{ latitude: 45.5326, longitude: -122.6835 }}
          translationFactor={1000}
          clippingDistance={400}
          onInitializationStatusChange={({ status, error }) => setStatus(error ?? status)}
        />
      </Scene>
      <Text>{status}</Text>
    </View>
  );
}
```

A flyover over a web scene:

```tsx
import { Scene } from 'expo-arcgis';
import { FlyoverSceneView } from 'expo-arcgis-toolkit';

export default function Flyover() {
  return (
    <Scene portalItem={{ itemId: '<web scene id>' }}>
      <FlyoverSceneView
        style={{ flex: 1 }}
        initialLocation={{ latitude: 51.9244, longitude: 4.4777, altitude: 1000 }}
        translationFactor={1000}
      />
    </Scene>
  );
}
```

World scale, with markers where the user taps, set up for both platforms:

```tsx
import { useState } from 'react';
import { Graphic, GraphicsOverlay, Scene, type Surface } from 'expo-arcgis';
import { WorldScaleSceneView } from 'expo-arcgis-toolkit';

const SURFACE: Surface = {
  elevationSources: [
    { url: 'https://elevation3d.arcgis.com/arcgis/rest/services/WorldElevation3D/Terrain3D/ImageServer' },
  ],
  opacity: 0,
  navigationConstraint: 'unconstrained',
};

export default function WorldScale() {
  const [markers, setMarkers] = useState<{ latitude: number; longitude: number }[]>([]);
  return (
    <Scene basemap="arcGISImagery" surface={SURFACE}>
      <WorldScaleSceneView
        style={{ flex: 1 }}
        clippingDistance={400}
        trackingMode="preferGeoTracking" // iOS
        worldScaleTrackingMode="world" // Android
        onTap={({ nativeEvent }) => setMarkers((current) => [...current, nativeEvent.mapPoint])}
      >
        <GraphicsOverlay>
          {markers.map((marker, index) => (
            <Graphic
              key={index}
              geometry={{ type: 'point', x: marker.longitude, y: marker.latitude }}
              symbol={{ type: 'simple-marker', style: 'circle', color: '#e53935', size: 16 }}
            />
          ))}
        </GraphicsOverlay>
      </WorldScaleSceneView>
    </Scene>
  );
}
```
