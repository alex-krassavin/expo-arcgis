import { useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { GaussianSplatLayer, LocalSceneView, Scene, type Camera } from 'expo-arcgis';

// Esri's public Gaussian splats of a site in Vilnius, from its "3D products" tutorial scene.
const SPLATS_ITEM_ID = 'f27aca1bb8754a93be6d513dc5188035';

const CAMERA: Camera = {
  position: { x: 24.93316, y: 54.65013, z: 416 },
  heading: 7,
  pitch: 56,
  roll: 0,
};

const BUDGETS = [0.5, 1, 2];

/**
 * A Gaussian splat layer (ArcGIS 300.2 on mobile): photo-real 3D from drone captures. It draws in a
 * `<LocalSceneView>` only. The splat budget, shared by every splat layer, trades detail for speed.
 */
export default function GaussianSplatSample() {
  const [budget, setBudget] = useState(GaussianSplatLayer.splatBudgetFactor);
  return (
    <Scene viewingMode="local" basemap="arcGISImagery">
      <GaussianSplatLayer portalItem={{ itemId: SPLATS_ITEM_ID }} />
      <LocalSceneView style={{ flex: 1 }} camera={CAMERA}>
        <View style={styles.bar}>
          <Text style={styles.label}>Splat budget</Text>
          {BUDGETS.map((factor) => (
            <Pressable
              key={factor}
              style={[styles.chip, budget === factor && styles.chipOn]}
              onPress={() => {
                GaussianSplatLayer.splatBudgetFactor = factor;
                setBudget(factor);
              }}
            >
              <Text style={[styles.chipText, budget === factor && styles.chipTextOn]}>×{factor}</Text>
            </Pressable>
          ))}
        </View>
      </LocalSceneView>
    </Scene>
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
    gap: 8,
    padding: 10,
    borderRadius: 10,
    backgroundColor: 'rgba(255, 255, 255, 0.92)',
  },
  label: { flex: 1, fontSize: 15, fontWeight: '600', color: '#1f2937' },
  chip: { paddingHorizontal: 12, paddingVertical: 6, borderRadius: 14, backgroundColor: '#e5e7eb' },
  chipOn: { backgroundColor: '#2563eb' },
  chipText: { fontSize: 14, fontWeight: '600', color: '#1f2937' },
  chipTextOn: { color: 'white' },
});
