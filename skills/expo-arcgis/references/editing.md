# Editing

## Contents

- [Edit features](#edit-features)
- [Batch edits](#batch-edits)
- [Templates, subtypes and contingent values](#templates-subtypes-and-contingent-values)
- [Attachments](#attachments)
- [Sketch with `<GeometryEditor>`](#sketch-with-geometryeditor)
- [Branch versioning](#branch-versioning)
- [Local geodatabase transactions](#local-geodatabase-transactions)

## Edit features

Edits go through the `FeatureLayerHandle` of an editable `<FeatureLayer>` (a feature service with
editing enabled, a mobile geodatabase table, a shapefile). Secured services need a credential
first ([authentication.md](authentication.md)).

| Method | Returns |
|---|---|
| `addFeature(attributes, geometry?, apply = true)` | `Promise<number \| null>`: the new object id (null for a local edit or a non-service table) |
| `updateFeature(objectId, { attributes?, geometry? }, apply = true)` | `Promise<void>` |
| `deleteFeature(objectId, apply = true)` | `Promise<void>` |

By default each call pushes the edit to the service at once.

```tsx
import { FeatureLayer, Map, MapView, type FeatureLayerHandle } from 'expo-arcgis';
import { useRef, useState } from 'react';
import { Button, View } from 'react-native';

const WILDFIRE = 'https://sampleserver6.arcgisonline.com/arcgis/rest/services/Wildfire/FeatureServer/0';

export function EditPoints() {
  const layer = useRef<FeatureLayerHandle>(null);
  const [pin, setPin] = useState<{ latitude: number; longitude: number } | null>(null);
  const [lastId, setLastId] = useState<number | null>(null);

  async function add() {
    if (!pin) return;
    const id = await layer.current?.addFeature({}, { type: 'point', x: pin.longitude, y: pin.latitude });
    setLastId(id ?? null);
  }
  async function move() {
    if (lastId == null || !pin) return;
    await layer.current?.updateFeature(lastId, { geometry: { type: 'point', x: pin.longitude, y: pin.latitude } });
  }
  async function remove() {
    if (lastId == null) return;
    await layer.current?.deleteFeature(lastId);
    setLastId(null);
  }

  return (
    <View style={{ flex: 1 }}>
      <Map basemap="arcGISTopographic" initialViewpoint={{ latitude: 34.05, longitude: -117.18, scale: 1_000_000 }}>
        <FeatureLayer ref={layer} url={WILDFIRE} />
        <MapView style={{ flex: 1 }} onTap={({ nativeEvent }) => setPin(nativeEvent.mapPoint)} />
      </Map>
      <Button title="Add here" onPress={add} />
      <Button title="Move here" onPress={move} />
      <Button title="Delete" onPress={remove} />
    </View>
  );
}
```

## Batch edits

Pass `apply: false` to keep edits local, then push them together or discard them:

```ts
import type { FeatureLayerHandle } from 'expo-arcgis';

export async function addMany(layer: FeatureLayerHandle, points: { x: number; y: number }[]) {
  try {
    for (const p of points) {
      await layer.addFeature({ STATUS: 'new' }, { type: 'point', ...p }, false);
    }
    const results = await layer.applyEdits(); // { objectId, completedWithErrors }[]
    return results.filter((r) => r.completedWithErrors).length;
  } catch (e) {
    await layer.undoLocalEdits();
    throw e;
  }
}
```

## Templates, subtypes and contingent values

- `queryFeatureTemplates()` lists the table's templates (`{ name, prototypeAttributes }`).
- `addFeatureWithTemplate(templateName, attributes?, geometry?, apply?)` creates a feature from a
  template, with `attributes` applied on top.
- `addFeatureWithSubtype(subtypeName, attributes?, geometry?, apply?)` does the same from a subtype.
- `contingentValues(attributes, fieldName)` returns the valid coded values (`{ name, code }[]`)
  for a field given the other attribute values, for building form pickers;
  `getContingentValues(objectId, fieldName)` does it for an existing feature and returns
  `{ fieldName, contingentValues }`.

These need an ArcGIS feature table (service or mobile geodatabase); shapefile and WFS tables
reject them. For a ready-made attribute form, use the Toolkit's `<FeatureFormView>`.

## Attachments

Attachment data travels as base64 strings (for example from an image picker with `base64: true`).
Each call persists immediately.

| Method | Returns |
|---|---|
| `queryAttachments(objectId)` | `Promise<{ id, name, contentType, size }[]>` |
| `addAttachment(objectId, name, contentType, dataBase64)` | `Promise<void>` |
| `fetchAttachment(objectId, attachmentId)` | `Promise<string>` (base64) |
| `updateAttachment(objectId, attachmentId, name, contentType, dataBase64)` | `Promise<void>` |
| `deleteAttachment(objectId, attachmentId)` | `Promise<void>` |

```ts
import type { FeatureLayerHandle } from 'expo-arcgis';

export async function attachPhoto(layer: FeatureLayerHandle, objectId: number, base64Jpeg: string) {
  await layer.addAttachment(objectId, 'photo.jpg', 'image/jpeg', base64Jpeg);
  const [first] = await layer.queryAttachments(objectId);
  return first ? `data:${first.contentType};base64,${await layer.fetchAttachment(objectId, first.id)}` : null;
}
```

## Sketch with `<GeometryEditor>`

Place `<GeometryEditor>` inside a `<MapView>` (it does nothing in a scene view). The user sketches;
the component reports the geometry.

| Prop (`GeometryEditorProps`) | Notes |
|---|---|
| `type` | `'point' \| 'multipoint' \| 'polyline' \| 'polygon' \| 'envelope'` |
| `active` | default `true`; `false` stops editing |
| `tool` | `'vertex'` (default), `'freehand'`, `'reticleVertex'`, or a shape tool: `'arrow'`, `'ellipse'`, `'rectangle'`, `'triangle'` |
| `onGeometryChange` | `(geometry: Geometry \| null) => void`, after each committed edit |
| `onInteractionPreview` | `(preview \| null) => void` while a drag is in flight: `{ geometry, interactionType, elementKind }` |

The ref is a `GeometryEditorHandle`: `undo()`, `redo()`, `clear()`, `deleteSelectedElement()`,
`stop()` (returns the final `Geometry | null`).

```tsx
import {
  FeatureLayer,
  GeometryEditor,
  Map,
  MapView,
  geometryEngine,
  type FeatureLayerHandle,
  type Geometry,
  type GeometryEditorHandle,
} from 'expo-arcgis';
import { useRef, useState } from 'react';
import { Button, Text, View } from 'react-native';

export function SketchAndSave({ serviceUrl }: { serviceUrl: string }) {
  const editor = useRef<GeometryEditorHandle>(null);
  const layer = useRef<FeatureLayerHandle>(null);
  const [sketch, setSketch] = useState<Geometry | null>(null);
  const [editing, setEditing] = useState(true);

  async function save() {
    const geometry = editor.current?.stop() ?? sketch;
    setEditing(false);
    if (geometry) await layer.current?.addFeature({ NAME: 'Sketched area' }, geometry);
  }

  const area = sketch ? Math.abs(geometryEngine.geodesicArea(sketch, 'hectares')) : 0;
  return (
    <View style={{ flex: 1 }}>
      <Map basemap="arcGISTopographic" initialViewpoint={{ latitude: 34.0, longitude: -118.81, scale: 80_000 }}>
        <FeatureLayer ref={layer} url={serviceUrl} />
        <MapView style={{ flex: 1 }}>
          <GeometryEditor ref={editor} type="polygon" active={editing} onGeometryChange={setSketch} />
        </MapView>
      </Map>
      <Text>{area.toFixed(2)} ha</Text>
      <Button title="Undo" onPress={() => editor.current?.undo()} />
      <Button title="Save" onPress={save} />
    </View>
  );
}
```

## Branch versioning

On an ArcGIS Enterprise branch-versioned service, `await layer.getServiceGeodatabase()` returns a
`ServiceGeodatabaseHandle`:

| Method | |
|---|---|
| `fetchVersions()` | `Promise<{ name, description, access, isOwner, versionId? }[]>` |
| `createVersion({ name, description?, access? })` | `access`: `'public' \| 'protected' \| 'private'` |
| `switchVersion(name)` | rejects while there are local edits |
| `applyEdits()` / `undoLocalEdits()` | all connected tables' local edits |
| `refresh()` | re-reads the version state (Enterprise 12.0+) |
| `getSharedTemplates()` | templates that create several related features |
| `hasLocalEdits()`, `getVersionName()`, `getDefaultVersionName()`, `supportsBranchVersioning()` | synchronous |
| `getFeatureLayer(layerId)` | a `FeatureLayerHandle` for `<FeatureLayer layer>` |

Edit through the layer with `apply: false`, then call the service geodatabase's `applyEdits()`
to push them to the active version.

## Local geodatabase transactions

`await offline.openGeodatabase(path)` opens a `.geodatabase` (for example one downloaded with
`offline.generateGeodatabase`, see [offline.md](offline.md)) and returns a `GeodatabaseHandle`:

```tsx
import { FeatureLayer, Map, MapView, offline, type FeatureLayerHandle, type GeodatabaseHandle } from 'expo-arcgis';
import { useEffect, useState } from 'react';

// Shows the geodatabase's first table on the map; edits made in a transaction show up live.
export function LocalTable({ path, onOpen }: { path: string; onOpen: (gdb: GeodatabaseHandle) => void }) {
  const [table, setTable] = useState<FeatureLayerHandle | null>(null);
  useEffect(() => {
    offline.openGeodatabase(path).then((gdb) => {
      onOpen(gdb);
      const [first] = gdb.getFeatureTableNames();
      if (first) setTable(gdb.getFeatureLayer(first));
    });
  }, [path, onOpen]);
  return (
    <Map basemap="arcGISTopographic">
      {table && <FeatureLayer layer={table} />}
      <MapView style={{ flex: 1 }} />
    </Map>
  );
}

export async function addNote(gdb: GeodatabaseHandle, tableName: string) {
  await gdb.beginTransaction();
  try {
    await gdb.addFeature(tableName, { NAME: 'Field note' }, { type: 'point', x: -118.24, y: 34.05 });
    await gdb.commitTransaction(); // or rollbackTransaction() to discard the batch
  } catch (e) {
    await gdb.rollbackTransaction();
    throw e;
  }
}
```

`isInTransaction()` and `queryFeatureCount(tableName, whereClause?)` are also on the handle. Push
local changes back to the service with `offline.syncGeodatabase(path, featureServiceUrl)`.
