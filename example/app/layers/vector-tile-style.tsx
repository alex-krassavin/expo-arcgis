import { useEffect, useMemo, useRef, useState } from 'react';
import {
  Map,
  MapView,
  VectorTileLayer,
  type VectorTileLayerHandle,
  type VectorTileStyleLayer,
  type VectorTileStyleLayerChange,
} from 'expo-arcgis';
import { Button } from '../../components/ui/button';

import { SampleScreen } from '../../src/SampleScreen';

// Esri's World Basemap as a vector tile service (needs the app's API key).
const WORLD_BASEMAP =
  'https://basemaps.arcgis.com/arcgis/rest/services/World_Basemap_v2/VectorTileServer';

/** Groups of the style's layers, by what they draw. */
const GROUPS: { name: string; matches: (layer: VectorTileStyleLayer) => boolean }[] = [
  { name: 'Roads', matches: (layer) => layer.sourceLayerName.startsWith('Road') },
  { name: 'Places', matches: (layer) => layer.sourceLayerName.endsWith(' place') },
  { name: 'Labels', matches: (layer) => layer.type === 'symbol' },
];

/**
 * Shows and hides the layers of a vector tile style (ArcGIS 300.2): each button hides a group of
 * the style's layers, all in one batch update.
 */
export default function VectorTileStyleSample() {
  const layer = useRef<VectorTileLayerHandle>(null);
  const [styleLayers, setStyleLayers] = useState<VectorTileStyleLayer[]>([]);
  const [hidden, setHidden] = useState<string[]>([]);

  useEffect(() => {
    layer.current?.getStyleLayers().then(setStyleLayers, () => {});
  }, []);

  const changes = useMemo(() => {
    const result: Record<string, VectorTileStyleLayerChange> = {};
    for (const group of GROUPS.filter((g) => hidden.includes(g.name))) {
      for (const styleLayer of styleLayers.filter(group.matches)) {
        result[styleLayer.id] = { visible: false };
      }
    }
    return result;
  }, [hidden, styleLayers]);

  const total = styleLayers.length;
  return (
    <SampleScreen
      status={
        total
          ? `${total} style layers. Tap a group to hide its layers${hidden.length ? ` (hidden: ${hidden.join(', ')})` : ''}.`
          : 'Loading the style…'
      }
      controls={GROUPS.map(({ name }) => {
        const off = hidden.includes(name);
        return (
          <Button
            key={name}
            title={name}
            variant={off ? 'outline' : 'default'}
            onPress={() => setHidden((h) => (off ? h.filter((n) => n !== name) : [...h, name]))}
          />
        );
      })}
    >
      <Map initialViewpoint={{ latitude: 48.8566, longitude: 2.3522, scale: 25_000 }}>
        <VectorTileLayer ref={layer} url={WORLD_BASEMAP} styleLayers={changes} />
        <MapView style={{ flex: 1 }} />
      </Map>
    </SampleScreen>
  );
}
