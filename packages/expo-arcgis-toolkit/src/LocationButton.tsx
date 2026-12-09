import type { LocationDisplayAutoPanMode } from 'expo-arcgis';

import ExpoArcgisToolkit from './ExpoArcgisToolkitModule';
import { availableOn } from './availableOn';
import type { AccessoryAlignment } from './types';
import { useAccessory } from './useAccessory';

export type LocationButtonProps = {
  /** Where in the map view the button sits. @default 'topLeading' */
  alignment?: AccessoryAlignment;
  /**
   * The auto-pan modes a tap cycles through while the location shows; a long press lists them.
   * @default the Toolkit's modes
   */
  autoPanModes?: LocationDisplayAutoPanMode[];
  /**
   * Whether the long-press menu offers "Hide Location", which stops the location display. Turn it
   * off when the location must stay on. ArcGIS Toolkit 300.2. @default true
   */
  allowsHidingLocationDisplay?: boolean;
};

/**
 * The ArcGIS Toolkit's location button, drawn over its `<MapView>`. A tap starts the map's location
 * display, then cycles through its auto-pan modes. It drives the same location display as the
 * `<MapView>`'s `locationDisplay` prop. Place it inside the `<MapView>`.
 *
 * ```tsx
 * <MapView style={{ flex: 1 }}>
 *   <LocationButton autoPanModes={['recenter', 'compassNavigation']} />
 * </MapView>
 * ```
 *
 * @platform ios — the Kotlin Toolkit has no location button; on Android it renders nothing.
 */
export function LocationButton(props: LocationButtonProps) {
  return availableOn('ios', '<LocationButton>') ? <LocationButtonAccessory {...props} /> : null;
}

function LocationButtonAccessory({
  alignment = 'topLeading',
  autoPanModes,
  allowsHidingLocationDisplay = true,
}: LocationButtonProps) {
  useAccessory(() => new ExpoArcgisToolkit.LocationButtonAccessory(), {
    alignment,
    autoPanModes,
    allowsHidingLocationDisplay,
  });
  return null;
}
