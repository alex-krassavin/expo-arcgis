# Popups and forms: PopupView, FeatureFormView

## Contents

- Where they come from
- PopupView
- FeatureFormView
- Applying a form's edits to the service
- Examples

## Where they come from

Both are panels that show one thing the user tapped, found by a view's ref (`MapViewHandle` or
`SceneViewHandle` from expo-arcgis). Lay them out anywhere: below the map, in a sheet, over the
map. Give them a size with `style`.

| Panel | Prop | Comes from |
|---|---|---|
| `PopupView` | `popup: PopupRef` | `result.ref` of a result of `view.identifyPopups(screenPoint, options?)` |
| `FeatureFormView` | `feature: FeatureRef` | `feature.ref` of a feature in `result.features` of a result of `view.identify(screenPoint, options?)` |

- Call them from the view's `onTap` with `nativeEvent.screenPoint`.
- `options` is `{ tolerance?, maxResults? }`.
- Both return an array; it is empty when nothing is there, so clear the panel then.
- `identifyPopups` needs layers with popups enabled (a web map's authored popups, say).
- `FeatureFormView` needs a feature of a feature layer that defines a form.

Render the panel only while there is something to show (`{popup && <PopupView popup={popup} />}`),
and clear it in `onDismiss`.

## PopupView

The popup's title, fields, media, attachments and related records, with its expressions
evaluated.

| Prop | Type | Default | Platform |
|---|---|---|---|
| `popup` | `PopupRef` (required) | | both |
| `onDismiss` | `() => void`: the user closed it. On iOS, the close button shows only when this is set. | | both |
| `onPopupChange` | `(popup: { title: string }) => void`: it showed another popup (following a utility network association) | | both |
| `showCloseIcon` | `boolean` | `true` | Android |

## FeatureFormView

Edits the feature's attributes, attachments and related records with the form its layer defines
(field types, domains, Arcade expressions, validation), with the form's own Save and Discard.
Attachments and barcodes use the camera and microphone: the toolkit's config plugin adds their iOS
descriptions by default.

| Prop | Type | Default | Platform |
|---|---|---|---|
| `feature` | `FeatureRef` (required) | | both |
| `onEditingEvent` | `(event: FeatureFormEditingEvent) => void`: the user saved or discarded | | both |
| `onDismiss` | `() => void`: the user closed it. On iOS, the close button shows only when this is set. | | both |
| `validationErrorVisibility` | `'automatic' \| 'visible'` | `'automatic'` (once a field is touched or a save is tried) | both |
| `isNavigationEnabled` | `boolean`: opens related records' forms and utility network associations | `true` | both |
| `editingButtons` | `'automatic' \| 'visible' \| 'hidden'`: Save and Discard | `'automatic'` (once there are edits) | iOS |
| `showFormActions` | `boolean`: the save and discard actions | `true` | Android |
| `showCloseIcon` | `boolean` | `true` | Android |

`FeatureFormEditingEvent` is `{ type: 'savedEdits' | 'discardedEdits'; willNavigate: boolean }`.
`willNavigate` is `true` when the form moves on to another form (a related record's) after it.

To hide the save buttons on both platforms, pass both `editingButtons="hidden"` and
`showFormActions={false}`.

## Applying a form's edits to the service

Save keeps the edits on the feature's table only; nothing reaches the service until the app applies
them. Do it on `'savedEdits'`, as the Toolkit's examples do: `feature.getLayer()`, then
`applyEdits()` on the layer's service geodatabase, or on the layer when it has none.

```ts
import type { FeatureRef } from 'expo-arcgis';

export async function applyFormEdits(feature: FeatureRef): Promise<void> {
  const layer = await feature.getLayer();
  if (!layer) return;
  const database = await layer.getServiceGeodatabase().catch(() => null);
  await (database ?? layer).applyEdits();
}
```

## Examples

A popup on tap, below the map:

```tsx
import { useRef, useState } from 'react';
import { View } from 'react-native';
import { Map, MapView, type MapViewHandle, type PopupRef } from 'expo-arcgis';
import { PopupView } from 'expo-arcgis-toolkit';

export default function PopupOnTap() {
  const mapView = useRef<MapViewHandle>(null);
  const [popup, setPopup] = useState<PopupRef | null>(null);

  async function showPopupAt(screenPoint: { x: number; y: number }) {
    const [result] = (await mapView.current?.identifyPopups(screenPoint, { tolerance: 12 })) ?? [];
    setPopup(result?.ref ?? null);
  }

  return (
    <View style={{ flex: 1 }}>
      <Map portalItem={{ itemId: '<web map with popups>' }}>
        <MapView ref={mapView} style={{ flex: 1 }} onTap={({ nativeEvent }) => showPopupAt(nativeEvent.screenPoint)} />
      </Map>
      {popup && (
        <PopupView popup={popup} onDismiss={() => setPopup(null)} style={{ height: 380, backgroundColor: 'white' }} />
      )}
    </View>
  );
}
```

A feature form on tap, applying the edits on Save:

```tsx
import { useRef, useState } from 'react';
import { View } from 'react-native';
import { Map, MapView, type FeatureRef, type MapViewHandle } from 'expo-arcgis';
import { FeatureFormView } from 'expo-arcgis-toolkit';

export default function EditOnTap() {
  const mapView = useRef<MapViewHandle>(null);
  const [feature, setFeature] = useState<FeatureRef | null>(null);

  async function editFeatureAt(screenPoint: { x: number; y: number }) {
    const results = (await mapView.current?.identify(screenPoint, { tolerance: 12 })) ?? [];
    const hit = results.flatMap((result) => result.features)[0];
    setFeature(hit?.ref ?? null);
  }

  async function applyEdits(edited: FeatureRef) {
    const layer = await edited.getLayer();
    if (!layer) return;
    const database = await layer.getServiceGeodatabase().catch(() => null);
    await (database ?? layer).applyEdits();
  }

  return (
    <View style={{ flex: 1 }}>
      <Map portalItem={{ itemId: '<web map with feature forms>' }}>
        <MapView ref={mapView} style={{ flex: 1 }} onTap={({ nativeEvent }) => editFeatureAt(nativeEvent.screenPoint)} />
      </Map>
      {feature && (
        <FeatureFormView
          feature={feature}
          onEditingEvent={(event) => {
            if (event.type === 'savedEdits') void applyEdits(feature);
          }}
          onDismiss={() => setFeature(null)}
          style={{ height: 420, backgroundColor: 'white' }}
        />
      )}
    </View>
  );
}
```
