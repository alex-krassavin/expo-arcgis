import type {
  AnnotationLayerProps,
  BuildingSceneLayerProps,
  DimensionLayerProps,
  GeoPackageLayerProps,
  IntegratedMeshLayerProps,
  KmlLayerProps,
  KmlLayerHandle,
  Ogc3DTilesLayerProps,
  OgcFeatureLayerProps,
  OpenStreetMapLayerProps,
  OrientedImageryLayerProps,
  PointCloudLayerHandle,
  PointCloudLayerProps,
  RasterLayerHandle,
  RasterLayerProps,
  SubtypeFeatureLayerProps,
  FeatureCollectionLayerProps,
  GaussianSplatLayerProps,
  OrientedImageryLayerHandle,
  VectorTileLayerHandle,
  VectorTileLayerProps,
  WebTiledLayerProps,
  WfsLayerProps,
  WmsLayerProps,
  WmtsLayerProps,
} from './ExpoArcgis.types';
import ExpoArcgisModule from './ExpoArcgisModule';
import ExpoArcgisGeometryModule from './ExpoArcgisGeometryModule';
import { createLayerComponent } from './createLayerComponent';

/**
 * Declarative `ArcGISVectorTiledLayer` (vector tile service, style or TileJSON). 2D (and 3D).
 * `styleLayers` edits its style's layers; its ref lists them (`getStyleLayers`).
 */
export const VectorTileLayer = createLayerComponent<VectorTileLayerProps, VectorTileLayerHandle>(
  'VectorTileLayer',
  (props) => new ExpoArcgisModule.VectorTiledLayerRef(props)
);

/** Declarative `IntegratedMeshLayer` (3D integrated mesh from a scene service). */
export const IntegratedMeshLayer = createLayerComponent<IntegratedMeshLayerProps>(
  'IntegratedMeshLayer',
  (props) => new ExpoArcgisModule.IntegratedMeshLayerRef(props)
);

/**
 * Declarative `PointCloudLayer` (3D point cloud from a scene service).
 * `renderer` / `filters` mirror the point cloud rendering API added in ArcGIS Maps SDK 300.1.
 */
export const PointCloudLayer = createLayerComponent<PointCloudLayerProps, PointCloudLayerHandle>(
  'PointCloudLayer',
  (props) => new ExpoArcgisModule.PointCloudLayerRef(props)
);

/** Declarative OGC 3D Tiles layer (3D). */
export const Ogc3DTilesLayer = createLayerComponent<Ogc3DTilesLayerProps>(
  'Ogc3DTilesLayer',
  (props) => new ExpoArcgisModule.Ogc3DTilesLayerRef(props)
);

/** Declarative `WebTiledLayer` from a `{level}/{row}/{col}` tile URL template. */
export const WebTiledLayer = createLayerComponent<WebTiledLayerProps>(
  'WebTiledLayer',
  (props) => new ExpoArcgisModule.WebTiledLayerRef(props)
);

/** Declarative `OpenStreetMapLayer` (built-in OSM tiles as an operational layer). */
export const OpenStreetMapLayer = createLayerComponent<OpenStreetMapLayerProps>(
  'OpenStreetMapLayer',
  () => new ExpoArcgisModule.OpenStreetMapLayerRef()
);

/** Declarative WMS layer (Web Map Service: URL + visible layer names). */
export const WmsLayer = createLayerComponent<WmsLayerProps>(
  'WmsLayer',
  (props) => new ExpoArcgisModule.WmsLayerRef(props)
);

/** Declarative WMTS layer (Web Map Tile Service: URL + layer id). */
export const WmtsLayer = createLayerComponent<WmtsLayerProps>(
  'WmtsLayer',
  (props) => new ExpoArcgisModule.WmtsLayerRef(props)
);

/** Declarative `RasterLayer` from a remote image service or a local raster file. */
export const RasterLayer = createLayerComponent<RasterLayerProps, RasterLayerHandle>(
  'RasterLayer',
  (props) => new ExpoArcgisModule.RasterLayerRef(props)
);

/** Declarative `KmlLayer` from a remote `.kml`/`.kmz` URL or a local file. */
export const KmlLayer = createLayerComponent<KmlLayerProps, KmlLayerHandle>(
  'KmlLayer',
  (props) => new ExpoArcgisModule.KmlLayerRef(props)
);

/** Declarative WFS layer (Web Feature Service: URL + feature-type/table name). */
export const WfsLayer = createLayerComponent<WfsLayerProps>(
  'WfsLayer',
  (props) => new ExpoArcgisModule.WfsLayerRef(props)
);

/** Declarative OGC API - Features layer (landing-page URL + collection id). */
export const OgcFeatureLayer = createLayerComponent<OgcFeatureLayerProps>(
  'OgcFeatureLayer',
  (props) => new ExpoArcgisModule.OgcFeatureLayerRef(props)
);

// Annotation / dimension / building-scene / oriented-imagery / subtype layers are registered on the
// secondary native module (ExpoArcgisGeometry) to keep the main module under the JVM 64 KB limit.
/** Declarative annotation layer (map text as annotation features) from a feature service URL. */
export const AnnotationLayer = createLayerComponent<AnnotationLayerProps>(
  'AnnotationLayer',
  (props) => new ExpoArcgisGeometryModule.AnnotationLayerRef(props)
);

/** Declarative dimension layer (engineering/measurement dimensions) from a feature service URL. */
export const DimensionLayer = createLayerComponent<DimensionLayerProps>(
  'DimensionLayer',
  (props) => new ExpoArcgisGeometryModule.DimensionLayerRef(props)
);

/** Declarative 3D building scene layer from a scene service URL. */
export const BuildingSceneLayer = createLayerComponent<BuildingSceneLayerProps>(
  'BuildingSceneLayer',
  (props) => new ExpoArcgisGeometryModule.BuildingSceneLayerRef(props)
);

/**
 * Declarative oriented imagery layer (positioned/oriented photos) from a feature service URL. Its
 * ref finds the images that show a place, a feature's image and the next one along a capture path,
 * and draws their footprints (ArcGIS 300.2).
 */
export const OrientedImageryLayer = createLayerComponent<
  OrientedImageryLayerProps,
  OrientedImageryLayerHandle
>('OrientedImageryLayer', (props) => {
  const ref = new ExpoArcgisGeometryModule.OrientedImageryLayerRef(props);
  // A shared object nested in a plain object doesn't reach native code as itself, so each
  // footprint's image goes down as a typed list beside the rest of its options.
  ref.setVisibleFootprints = (footprints) =>
    ref.setVisibleFootprintsOfImages(
      footprints.map((footprint) => footprint.image),
      footprints.map(({ image: _image, ...options }) => options)
    );
  return ref;
});

const GaussianSplatLayerComponent = createLayerComponent<GaussianSplatLayerProps>(
  'GaussianSplatLayer',
  (props) => new ExpoArcgisGeometryModule.GaussianSplatLayerRef(props)
);

/**
 * Declarative `GaussianSplatLayer` (3D, ArcGIS 300.2 on mobile): a captured scene drawn as
 * Gaussian splats, from a `portalItem` or a service `url`. Place it in a local `<Scene>`: the SDK
 * draws these layers in a `<LocalSceneView>` only.
 *
 * `GaussianSplatLayer.splatBudgetFactor`, as in the SDK, is the splat budget every Gaussian splat
 * layer shares: higher keeps more detail and costs more rendering work, lower the reverse.
 *
 * ```tsx
 * GaussianSplatLayer.splatBudgetFactor = 0.5; // a lighter load on older phones
 *
 * <Scene viewingMode="local" basemap="arcGISImagery">
 *   <GaussianSplatLayer portalItem={{ itemId: 'f27aca1bb8754a93be6d513dc5188035' }} />
 *   <LocalSceneView style={{ flex: 1 }} />
 * </Scene>
 * ```
 */
export const GaussianSplatLayer = Object.defineProperty(
  GaussianSplatLayerComponent,
  'splatBudgetFactor',
  {
    get: () => ExpoArcgisGeometryModule.getGaussianSplatBudgetFactor(),
    set: (factor: number) => ExpoArcgisGeometryModule.setGaussianSplatBudgetFactor(factor),
    enumerable: true,
  }
) as typeof GaussianSplatLayerComponent & {
  /** The splat budget every Gaussian splat layer shares (`GaussianSplatLayer.splatBudgetFactor`). */
  splatBudgetFactor: number;
};

/** Declarative subtype feature layer (one sublayer per subtype) from a feature service URL. */
export const SubtypeFeatureLayer = createLayerComponent<SubtypeFeatureLayerProps>(
  'SubtypeFeatureLayer',
  (props) => new ExpoArcgisGeometryModule.SubtypeFeatureLayerRef(props)
);

/** In-memory `FeatureCollectionLayer` — built from a client-side `fields` schema + `features`. */
export const FeatureCollectionLayer = createLayerComponent<FeatureCollectionLayerProps>(
  'FeatureCollectionLayer',
  (props) => new ExpoArcgisGeometryModule.FeatureCollectionLayerRef(props)
);

/**
 * Declarative layer from a local GeoPackage (`.gpkg`) file. Opens the file asynchronously,
 * picks the feature table by `tableName` (or the first table when omitted), and displays it
 * once loaded. `path` and `tableName` are construction-only; remount to change.
 */
export const GeoPackageLayer = createLayerComponent<GeoPackageLayerProps>(
  'GeoPackageLayer',
  (props) => new ExpoArcgisGeometryModule.GeoPackageLayerRef(props)
);
