import { requireNativeView } from 'expo';
import {
  useGeoViewRef,
  type GeoViewHandle,
  type Viewpoint,
} from 'expo-arcgis';
import type { RefObject } from 'react';
import type { NativeSyntheticEvent, ViewProps } from 'react-native';

import { registryId } from './registryId';

/** A bookmark: a name and the viewpoint it goes to. */
export type Bookmark = {
  name: string;
  viewpoint?: Viewpoint;
};

export type BookmarksProps = ViewProps & {
  /** The bookmarks to list. @default the bookmarks of the view's map or scene */
  bookmarks?: Bookmark[];
  /**
   * The view the bookmarks belong to, which moves to the one picked: a `<MapView>`, `<SceneView>` or
   * `<LocalSceneView>` ref. @default the view the bookmarks are placed in
   */
  geoView?: RefObject<GeoViewHandle | null>;
  /** Called with the bookmark picked. */
  onSelectionChange?: (bookmark: Bookmark) => void;
  /**
   * Called with `false` when the bookmarks ask to be hidden: after a pick, or on Done.
   * @platform ios — the Kotlin Toolkit's list isn't presented and has no Done.
   */
  onIsPresentedChange?: (isPresented: boolean) => void;
};

type NativeBookmarksProps = Omit<BookmarksProps, 'geoView' | 'onSelectionChange' | 'onIsPresentedChange'> & {
  /** expo-arcgis's GeoViewRef of the view, by registry id. */
  geoView: unknown;
  onSelectionChange?: (event: NativeSyntheticEvent<{ bookmark: Bookmark }>) => void;
  onIsPresentedChange?: (event: NativeSyntheticEvent<{ isPresented: boolean }>) => void;
};

const NativeBookmarks = requireNativeView<NativeBookmarksProps>('ExpoArcgisToolkit', 'BookmarksView');

/**
 * The ArcGIS Toolkit's bookmarks: the bookmarks of a view's map or scene (a web map's, say), or the
 * ones given. Picking one moves the view to it. A panel: place it inside the `<MapView>` /
 * `<SceneView>` / `<LocalSceneView>` and lay it out over the map, or anywhere else with the view's
 * ref as `geoView`. On Android it is the Kotlin Toolkit's bookmarks list, new in ArcGIS 300.2.
 *
 * ```tsx
 * <MapView style={{ flex: 1 }}>
 *   <Bookmarks style={{ position: 'absolute', top: 16, right: 16, width: 280, height: 320 }} />
 * </MapView>
 * ```
 */
export function Bookmarks({ geoView, onSelectionChange, onIsPresentedChange, ...props }: BookmarksProps) {
  const ref = useGeoViewRef(geoView);
  return (
    <NativeBookmarks
      {...props}
      geoView={registryId(ref)}
      onSelectionChange={(event) => onSelectionChange?.(event.nativeEvent.bookmark)}
      onIsPresentedChange={(event) => onIsPresentedChange?.(event.nativeEvent.isPresented)}
    />
  );
}
