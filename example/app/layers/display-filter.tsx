import { useState } from 'react';
import { Pressable, StyleSheet, Text } from 'react-native';
import { FeatureLayer, Map, MapView } from 'expo-arcgis';

const WORLD_CITIES =
  'https://sampleserver6.arcgisonline.com/arcgis/rest/services/SampleWorldCities/MapServer/0';

/**
 * A display filter hides features on the client without re-querying the service — here only
 * cities with a population over five million are drawn. `displayFilterEnabled` (ArcGIS 300.2)
 * switches it off and on without losing it.
 */
export default function DisplayFilter() {
  const [enabled, setEnabled] = useState(true);
  return (
    <Map basemap="arcGISDarkGray" initialViewpoint={{ latitude: 20, longitude: 0, scale: 160_000_000 }}>
      <FeatureLayer
        url={WORLD_CITIES}
        displayFilter={{ whereClause: 'POP > 5000000', name: 'Megacities' }}
        displayFilterEnabled={enabled}
      />
      <MapView style={{ flex: 1 }}>
        <Pressable style={styles.button} onPress={() => setEnabled((on) => !on)}>
          <Text style={styles.text}>{enabled ? 'Megacities only · show all' : 'All cities · filter'}</Text>
        </Pressable>
      </MapView>
    </Map>
  );
}

const styles = StyleSheet.create({
  button: {
    position: 'absolute',
    top: 12,
    left: 12,
    right: 12,
    padding: 10,
    borderRadius: 10,
    backgroundColor: 'rgba(255, 255, 255, 0.92)',
  },
  text: { fontSize: 15, fontWeight: '600', color: '#1f2937', textAlign: 'center' },
});
