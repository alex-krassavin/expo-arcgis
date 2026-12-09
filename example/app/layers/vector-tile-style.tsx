import { useEffect, useMemo, useRef, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import {
  Map,
  MapView,
  VectorTileLayer,
  type VectorTileLayerHandle,
  type VectorTileStyleLayer,
  type VectorTileStyleLayerChange,
} from 'expo-arcgis';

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

  return (
    <Map initialViewpoint={{ latitude: 48.8566, longitude: 2.3522, scale: 25_000 }}>
      <VectorTileLayer ref={layer} url={WORLD_BASEMAP} styleLayers={changes} />
      <MapView style={{ flex: 1 }}>
        <View style={styles.bar}>
          <Text style={styles.label}>
            {styleLayers.length ? `${styleLayers.length} style layers` : 'Loading the style…'}
          </Text>
          {GROUPS.map(({ name }) => {
            const off = hidden.includes(name);
            return (
              <Pressable
                key={name}
                style={[styles.chip, off && styles.chipOff]}
                onPress={() => setHidden((h) => (off ? h.filter((n) => n !== name) : [...h, name]))}
              >
                <Text style={[styles.chipText, off && styles.chipTextOff]}>{name}</Text>
              </Pressable>
            );
          })}
        </View>
      </MapView>
    </Map>
  );
}

const styles = StyleSheet.create({
  bar: {
    position: 'absolute',
    top: 12,
    left: 12,
    right: 12,
    flexDirection: 'row',
    alignItems: 'center',
    flexWrap: 'wrap',
    gap: 8,
    padding: 10,
    borderRadius: 10,
    backgroundColor: 'rgba(255, 255, 255, 0.92)',
  },
  label: { flexBasis: '100%', fontSize: 15, fontWeight: '600', color: '#1f2937' },
  chip: { paddingHorizontal: 12, paddingVertical: 6, borderRadius: 14, backgroundColor: '#2563eb' },
  chipOff: { backgroundColor: '#e5e7eb' },
  chipText: { fontSize: 14, fontWeight: '600', color: 'white' },
  chipTextOff: { color: '#6b7280', textDecorationLine: 'line-through' },
});
