# 3D scenes and analysis

## Contents

- [`<Scene>`: the model](#scene-the-model)
- [`<SceneView>`: the global scene view](#sceneview-the-global-scene-view)
- [`<LocalSceneView>`](#localsceneview)
- [3D layers](#3d-layers)
- [Placing graphics and features in 3D](#placing-graphics-and-features-in-3d)
- [Cameras and camera controllers](#cameras-and-camera-controllers)
- [Analysis: viewshed, line of sight, distance](#analysis-viewshed-line-of-sight-distance)

## `<Scene>`: the model

`<Scene>` mirrors `ArcGISScene`. It is a separate model from `<Map>`: 3D views take a `<Scene>`,
never a `<Map>`.

| Prop (`SceneProps`) | Type | Notes |
|---|---|---|
| `basemap` | `BasemapStyle` | Default `'arcGISImagery'`. |
| `basemapLanguage`, `basemapWorldview` | `string` | As on `<Map>`. |
| `surface` | `Surface` | Terrain: `{ elevationSources?: { url }[], elevationExaggeration?, opacity?, navigationConstraint?: 'stayAbove' \| 'unconstrained' }`. Without it the ground is flat. |
| `camera` | `Camera` | Initial camera (preferred over `initialViewpoint` in 3D). |
| `initialViewpoint` | `Viewpoint` | Center and scale on first load. |
| `portalItem` | `PortalItem` | A web scene. Construction-only. |
| `viewingMode` | `'global' \| 'local'` | `'local'` for a `<LocalSceneView>`. Construction-only; a web scene brings its own. |
| `mobileScenePackagePath` | `string` | Local `.mspk`. |
| `bookmarks` | `{ name, viewpoint }[]` | As on `<Map>`. |

The usual terrain source is
`https://elevation3d.arcgis.com/arcgis/rest/services/WorldElevation3D/Terrain3D/ImageServer`.

## `<SceneView>`: the global scene view

| Prop (`SceneViewProps`) | Notes |
|---|---|
| `style` | Give it a size. |
| `camera` | Animates to the camera whenever the value changes. |
| `cameraController` | `{ type: 'orbitLocation', target: Point, distance }`, `{ type: 'orbitGeoElement', distance }` (with `orbitGraphic`), `{ type: 'globe' }`, or `null`. |
| `orbitGraphic` | The `GraphicRef` an `orbitGeoElement` controller follows. |
| `sunLighting` | `'off'` (default), `'light'`, `'lightAndShadows'`. |
| `sunTime` | Epoch ms (UTC); sets the sun position for shadows. Local noon in San Francisco in June is `Date.UTC(2024, 5, 21, 19)`. |
| `atmosphereEffect` | `'off'`, `'horizonOnly'` (default), `'realistic'`. |
| `timeExtent`, `grid` | As on `<MapView>`. |
| `onSceneLoaded`, `onSceneLoadError`, `onTap` | `({ nativeEvent }) => ...`, same payloads as the map view. |

Children: `<GraphicsOverlay>`, `<AnalysisOverlay>`, `<Callout>`, Toolkit components, your own
views. `<GeometryEditor>` and `<ImageOverlay>` do nothing here.

`SceneViewHandle` (ref): `identify`, `identifyPopups` (as on the map view),
`getElevation(point: Point)` (`Promise<number | null>`, meters), `getCamera()`
(`Promise<Camera | null>`, the camera as the user left it), `screenPoint(location: Point)`
(`Promise<{ x, y, visibility } | null>`, in iOS points or Android pixels), `retryLoad()`, `geoView`.

```tsx
import { Scene, SceneLayer, SceneView, type Camera, type SceneViewHandle } from 'expo-arcgis';
import { useRef, useState } from 'react';
import { Button, View } from 'react-native';

const BUILDINGS =
  'https://tiles.arcgis.com/tiles/z2tnIkrLQ2BRzr6P/arcgis/rest/services/SanFrancisco_Bldgs/SceneServer';
const START: Camera = { position: { x: -122.4, y: 37.78, z: 600 }, heading: 0, pitch: 65, roll: 0 };

export function Buildings() {
  const view = useRef<SceneViewHandle>(null);
  const [camera, setCamera] = useState<Camera>(START);

  async function turn() {
    const current = await view.current?.getCamera();
    if (current) setCamera({ ...current, heading: (current.heading ?? 0) + 90 });
  }

  return (
    <View style={{ flex: 1 }}>
      <Scene basemap="arcGISImagery" camera={START}>
        <SceneLayer url={BUILDINGS} />
        <SceneView
          ref={view}
          style={{ flex: 1 }}
          camera={camera}
          sunLighting="lightAndShadows"
          sunTime={Date.UTC(2024, 5, 21, 19)}
          atmosphereEffect="realistic"
          onTap={async ({ nativeEvent }) => {
            const [hit] = (await view.current?.identify(nativeEvent.screenPoint)) ?? [];
            console.log(hit?.layerName, hit?.features[0]?.attributes);
          }}
          onSceneLoadError={({ nativeEvent }) => console.warn(nativeEvent.message)}
        />
      </Scene>
      <Button title="Turn 90°" onPress={turn} />
    </View>
  );
}
```

A web scene: `<Scene portalItem={{ itemId }}><SceneView style={{ flex: 1 }} /></Scene>`; its
layers, camera and lighting come from the item.

## `<LocalSceneView>`

For a scene whose viewing mode is local: a local web scene, or `<Scene viewingMode="local">`.
Props: `style`, `camera`, `onSceneLoaded`, `onSceneLoadError`, `onTap`, `useSystemTextScale`
(Android). Its handle (`LocalSceneViewHandle`) has `retryLoad()`, `getCamera()` and `geoView`.
Since ArcGIS 300.2 it draws `<GraphicsOverlay>` children: point graphics, in dynamic rendering
mode. It has no analysis or image overlays, no geometry editor and no identify, so those
children do nothing.

```tsx
import { LocalSceneView, Scene } from 'expo-arcgis';

export function LocalWebScene({ itemId }: { itemId: string }) {
  return (
    <Scene portalItem={{ itemId }}>
      <LocalSceneView
        style={{ flex: 1 }}
        onTap={({ nativeEvent }) => console.log(nativeEvent.mapPoint)}
        onSceneLoadError={({ nativeEvent }) => console.warn(nativeEvent.message)}
      />
    </Scene>
  );
}
```

## 3D layers

All take `LayerProps` (`opacity`, `visible`, `minScale`, `maxScale`) and attach to the `<Scene>`.

| Component | Props | Ref |
|---|---|---|
| `<SceneLayer>` | `url` (`.../SceneServer`, 3D objects or mesh), `labelsEnabled?`, `labels?: LabelDefinition[]` (ArcGIS 300.2) | none |
| `<IntegratedMeshLayer>` | `url` | |
| `<PointCloudLayer>` | `url`, `altitudeOffset?`, `renderer?: PointCloudRenderer`, `filters?: PointCloudFilter[]` | `PointCloudLayerHandle`: `getAttributes()` |
| `<Ogc3DTilesLayer>` | `url` | |
| `<BuildingSceneLayer>` | `url` | |
| `<GaussianSplatLayer>` | `portalItem` or `url` (ArcGIS 300.2). Draws in a `<LocalSceneView>` only. `GaussianSplatLayer.splatBudgetFactor` is the budget all splat layers share. | none |

`<FeatureLayer>`, `<DynamicEntityLayer>` and the 2D layers also draw in a scene.

Point cloud renderers: `{ type: 'rgb' }`, `{ type: 'class-breaks', classBreaks: { minValue,
maxValue, color, label? }[] }`, `{ type: 'stretch', stops: { value, color }[] }`, `{ type:
'unique-value', uniqueValues: { values: string[], color, label? }[] }`, each with
`attributeName` and optional `sizeAlgorithm` (`{ type: 'fixed-size', size, sizeUnits? }` or
`{ type: 'splat', scaleFactor }`), `pointsPerInch`, `colorModulation`. Filters: `{ type: 'value',
attributeName, values: number[], mode? }`, `{ type: 'return', attributeName, includedReturns }`,
`{ type: 'bitfield', attributeName, requiredSetBits?, requiredClearBits? }`.

```tsx
import { PointCloudLayer, Scene, SceneView, type PointCloudLayerHandle } from 'expo-arcgis';
import { useRef } from 'react';

export function Lidar({ url }: { url: string }) {
  const cloud = useRef<PointCloudLayerHandle>(null);
  return (
    <Scene basemap="arcGISImagery">
      <PointCloudLayer
        ref={cloud}
        url={url}
        renderer={{
          type: 'unique-value',
          attributeName: 'CLASS_CODE',
          uniqueValues: [
            { values: ['2'], color: '#8d6e4a', label: 'Ground' },
            { values: ['5'], color: '#3f8f4a', label: 'Vegetation' },
          ],
          sizeAlgorithm: { type: 'splat', scaleFactor: 1 },
        }}
        filters={[{ type: 'value', attributeName: 'CLASS_CODE', values: [7], mode: 'exclude' }]}
      />
      <SceneView
        style={{ flex: 1 }}
        onSceneLoaded={async () => console.log(await cloud.current?.getAttributes())}
      />
    </Scene>
  );
}
```

## Placing graphics and features in 3D

`sceneProperties` on `<GraphicsOverlay>`, `<FeatureLayer>` and `<DynamicEntityLayer>` decides
how z is used (ignored in a `<MapView>`):

| `surfacePlacement` | Meaning |
|---|---|
| `'draped-billboarded'` | default: z ignored, drawn on the surface facing the camera |
| `'draped-flat'` | z ignored, lying on the surface |
| `'absolute'` | z is meters above sea level |
| `'relative'` | z is meters above the surface |
| `'relative-to-scene'` | z is above scene layers (buildings, meshes) where present |

`altitudeOffset` adds meters to every z. A marker left on the default placement can disappear
under an integrated mesh or a building layer: use `'absolute'` or `'relative-to-scene'`. With a
buildings layer, `'relative'` measures z from the terrain (a marker can end up inside a tall
building) and `'relative-to-scene'` from the roofs where there are any.

3D-only symbols: `'simple-marker-scene'` (a cone, cube, cylinder, diamond, sphere or tetrahedron
sized in meters), `'model-scene'` (a glTF / `.glb` model; the sample downloads it to a local file
with expo-file-system and passes the `file://` URI) and `'distance-composite-scene'` (different
symbols by camera distance). See [geometry-and-symbols.md](geometry-and-symbols.md).

```tsx
import { Graphic, GraphicsOverlay, Scene, SceneView } from 'expo-arcgis';

export function Floating() {
  return (
    <Scene basemap="arcGISImagery" camera={{ position: { x: -112.115, y: 35.95, z: 6000 }, heading: 0, pitch: 70 }}>
      <SceneView style={{ flex: 1 }}>
        <GraphicsOverlay sceneProperties={{ surfacePlacement: 'relative' }}>
          <Graphic
            geometry={{ type: 'point', x: -112.115, y: 36.1, z: 300 }}
            symbol={{ type: 'simple-marker-scene', style: 'sphere', color: '#ffd166', width: 200, height: 200, depth: 200 }}
          />
        </GraphicsOverlay>
      </SceneView>
    </Scene>
  );
}
```

## Cameras and camera controllers

`Camera` is `{ position: Point, heading?, pitch?, roll? }`. `position` is a `Point`: `x`
longitude, `y` latitude (WGS84 unless `spatialReference` says otherwise) and `z` the altitude in
meters. `heading` is the direction the camera faces, in degrees clockwise from north (0 looks
north, 180 looks south, so a camera placed north of a target looks at it with heading 180).
`pitch` is the tilt (0 looks straight down, 90 at the horizon). Set
the first view with `<Scene camera>` and keep that value constant: a changed `<Scene camera>` is
applied again and moves the view. Move later by changing `<SceneView camera>` (it animates).
`getCamera()` returns the user's current camera in the same shape.

Changing a `<Graphic>`'s `geometry` moves the same native graphic, so its `GraphicRef` stays
valid for an orbit camera, a callout or a GeoElement analysis that follows it.

Orbit a moving graphic: forward its ref into state, then point the controller at it.

```tsx
import { Graphic, GraphicsOverlay, Scene, SceneView, type GraphicRef } from 'expo-arcgis';
import { useState } from 'react';

export function OrbitGraphic() {
  const [target, setTarget] = useState<GraphicRef | null>(null);
  return (
    <Scene basemap="arcGISImagery">
      <SceneView
        style={{ flex: 1 }}
        cameraController={target ? { type: 'orbitGeoElement', distance: 4000 } : null}
        orbitGraphic={target}
      >
        <GraphicsOverlay sceneProperties={{ surfacePlacement: 'absolute' }}>
          <Graphic
            ref={setTarget}
            geometry={{ type: 'point', x: -112.115, y: 36.1, z: 2500 }}
            symbol={{ type: 'simple-marker', color: '#ffd166', size: 12 }}
          />
        </GraphicsOverlay>
      </SceneView>
    </Scene>
  );
}
```

`{ type: 'orbitLocation', target: { x, y, z? }, distance }` orbits a fixed point; `{ type: 'globe' }`
restores free navigation.

## Analysis: viewshed, line of sight, distance

Visual analyses are 3D only. Put an `<AnalysisOverlay visible?>` inside the `<SceneView>` and the
analyses inside it. Give the scene a `surface` so terrain blocks the view.

| Component | Props |
|---|---|
| `<Viewshed>` at a point | `location: PointGeometry`, `heading`, `pitch`, `horizontalAngle`, `verticalAngle`, `minDistance?`, `maxDistance?`, `frustumOutlineVisible?` |
| `<Viewshed>` following a graphic | `graphic: GraphicRef`, `headingOffset`, `pitchOffset`, `horizontalAngle`, `verticalAngle`, `minDistance?`, `maxDistance?`, `frustumOutlineVisible?` |
| `<LineOfSight>` between points | `observer: PointGeometry`, `target: PointGeometry`, `onTargetVisibilityChange?(visibility)` |
| `<LineOfSight>` between graphics | `observerGraphic: GraphicRef`, `targetGraphic: GraphicRef`, `onTargetVisibilityChange?` |
| `<DistanceMeasurement>` | `startLocation`, `endLocation` (`PointGeometry`), `onMeasurementChange?({ directDistance, horizontalDistance, verticalDistance })` |

`visibility` is `'visible' | 'obstructed' | 'unknown'`. A graphic-following `<Viewshed>` faces
the graphic's own heading plus `headingOffset` (and pitch plus `pitchOffset`); a plain point
graphic has no heading, so steer the viewshed by updating `headingOffset`, which applies live. The
`graphic` itself is construction-only: remount the `<Viewshed>` (new `key`) to follow another one.

```tsx
import { AnalysisOverlay, LineOfSight, Scene, SceneView, Viewshed, type Surface } from 'expo-arcgis';
import { useState } from 'react';
import { Text, View } from 'react-native';

const TERRAIN: Surface = {
  elevationSources: [
    { url: 'https://elevation3d.arcgis.com/arcgis/rest/services/WorldElevation3D/Terrain3D/ImageServer' },
  ],
};

export function Visibility() {
  const [visibility, setVisibility] = useState('unknown');
  return (
    <View style={{ flex: 1 }}>
      <Scene
        basemap="arcGISImagery"
        surface={TERRAIN}
        camera={{ position: { x: -118.804, y: 34.0, z: 5330 }, heading: 355, pitch: 72, roll: 0 }}
      >
        <SceneView style={{ flex: 1 }}>
          <AnalysisOverlay>
            <Viewshed
              location={{ type: 'point', x: -118.80657, y: 34.00059, z: 1200 }}
              heading={0}
              pitch={70}
              horizontalAngle={120}
              verticalAngle={90}
              maxDistance={4000}
            />
            <LineOfSight
              observer={{ type: 'point', x: -118.80657, y: 34.00059, z: 1200 }}
              target={{ type: 'point', x: -118.83, y: 34.012, z: 700 }}
              onTargetVisibilityChange={setVisibility}
            />
          </AnalysisOverlay>
        </SceneView>
      </Scene>
      <Text>Target is {visibility}</Text>
    </View>
  );
}
```

For a server-side viewshed on a 2D map, use `geoprocessor` (see
[geocoding-routing.md](geocoding-routing.md#geoprocessor)).
