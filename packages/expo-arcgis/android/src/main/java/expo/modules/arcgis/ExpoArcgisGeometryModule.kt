package expo.modules.arcgis

import com.arcgismaps.ArcGISEnvironment
import com.arcgismaps.httpcore.authentication.ArcGISCredentialStore
import com.arcgismaps.httpcore.authentication.NetworkCredentialStore
import com.arcgismaps.mapping.layers.GaussianSplatLayer
import expo.modules.kotlin.functions.Coroutine
import expo.modules.kotlin.modules.Module
import expo.modules.kotlin.modules.ModuleDefinition
import expo.modules.kotlin.modules.ModuleDefinitionBuilder

/**
 * Second native module hosting the GeometryEngine + CoordinateFormatter operations, exposed to
 * JS as `ExpoArcgisGeometry`. Split out of [ExpoArcgisModule] so that neither module's
 * `definition()` exceeds the JVM 64 KB method-size limit.
 */
class ExpoArcgisGeometryModule : Module() {
  override fun definition() = ModuleDefinition {
    Name("ExpoArcgisGeometry")

    // GeometryEngine — spatial operations exposed as the JS `geometryEngine` namespace.
    Function("geProject", ::geProject)
    Function("geBuffer", ::geBuffer)
    Function("geGeodeticBuffer", ::geGeodeticBuffer)
    Function("geArea", ::geArea)
    Function("geGeodeticArea", ::geGeodeticArea)
    Function("geLength", ::geLength)
    Function("geGeodeticLength", ::geGeodeticLength)
    Function("geDistance", ::geDistance)
    Function("geGeodeticDistance", ::geGeodeticDistance)
    Function("geUnion", ::geUnion)
    Function("geIntersection", ::geIntersection)
    Function("geDifference", ::geDifference)
    Function("geSymmetricDifference", ::geSymmetricDifference)
    Function("geClip", ::geClip)
    Function("geCut", ::geCut)
    Function("geConvexHull", ::geConvexHull)
    Function("geLabelPoint", ::geLabelPoint)
    Function("geNormalizeCentralMeridian", ::geNormalizeCentralMeridian)
    Function("geReshape", ::geReshape)
    Function("geIntersections", ::geIntersections)
    Function("geExtend", ::geExtend)
    Function("geAutoComplete", ::geAutoComplete)
    Function("geBoundary", ::geBoundary)
    Function("geSimplify", ::geSimplify)
    Function("geDensify", ::geDensify)
    Function("geGeneralize", ::geGeneralize)
    Function("geOffset", ::geOffset)
    Function("geCombineExtents", ::geCombineExtents)
    Function("geContains", ::geContains)
    Function("geCrosses", ::geCrosses)
    Function("geDisjoint", ::geDisjoint)
    Function("geEquals", ::geEquals)
    Function("geIntersects", ::geIntersects)
    Function("geOverlaps", ::geOverlaps)
    Function("geTouches", ::geTouches)
    Function("geWithin", ::geWithin)
    Function("geRelate", ::geRelate)
    Function("geIsSimple", ::geIsSimple)
    Function("geNearestCoordinate", ::geNearestCoordinate)
    Function("geNearestVertex", ::geNearestVertex)
    Function("geMove", ::geMove)
    Function("geRotate", ::geRotate)
    Function("geScale", ::geScale)
    Function("geEllipseGeodesic", ::geEllipseGeodesic)
    Function("geSectorGeodesic", ::geSectorGeodesic)
    Function("geWithZ", ::geWithZ)
    Function("geWithM", ::geWithM)
    Function("geWithZAndM", ::geWithZAndM)

    // CoordinateFormatter — point <-> notation strings, exposed as the JS `coordinateFormatter` namespace.
    Function("cfToLatLong", ::cfToLatLong)
    Function("cfFromLatLong", ::cfFromLatLong)
    Function("cfToMgrs", ::cfToMgrs)
    Function("cfFromMgrs", ::cfFromMgrs)
    Function("cfToUsng", ::cfToUsng)
    Function("cfFromUsng", ::cfFromUsng)
    Function("cfToUtm", ::cfToUtm)
    Function("cfFromUtm", ::cfFromUtm)

    // Geocoding — address <-> coordinates search, exposed as the JS `geocoder` namespace.
    AsyncFunction("geocode") Coroutine { searchText: String, params: Map<String, Any?> ->
      geocode(searchText, params)
    }
    AsyncFunction("reverseGeocode") Coroutine { point: Map<String, Any?>, params: Map<String, Any?> ->
      reverseGeocode(point, params)
    }
    AsyncFunction("suggest") Coroutine { searchText: String, params: Map<String, Any?> ->
      suggest(searchText, params)
    }
    // FLAG: ExpoArcgisGeometry is approaching 64 KB; if the module's definition() grows further,
    // relocate geocodeSuggestion (and the other geocoder AsyncFunctions) to ExpoArcgisExtrasModule.
    AsyncFunction("geocodeSuggestion") Coroutine { suggestionId: Int, params: Map<String, Any?> ->
      geocodeSuggestion(suggestionId, params)
    }

    // Routing — solve a route between stops, exposed as the JS `router` namespace.
    AsyncFunction("solveRoute") Coroutine { stops: List<Map<String, Any?>>, params: Map<String, Any?> ->
      solveRoute(stops, params)
    }

    // Service Area — compute reachable areas from facilities, exposed as the JS `serviceArea` namespace.
    AsyncFunction("serviceAreaSolve") Coroutine { params: Map<String, Any?> ->
      serviceAreaSolve(params)
    }

    // Geoprocessing — run a geoprocessing service, exposed as the JS `geoprocessor` namespace.
    AsyncFunction("executeGeoprocessing") Coroutine { serviceUrl: String, inputs: Map<String, Any?> ->
      executeGeoprocessing(appContext, serviceUrl, inputs)
    }

    // Job handle for long-running downloads — emits onProgress, awaits via result(), supports cancel().
    Class(JobRef::class) {
      Constructor { throw IllegalStateException("JobRef is returned by long-running operations and cannot be constructed from JavaScript.") }
      Events("onProgress")
      AsyncFunction("result") Coroutine { ref: JobRef -> ref.result() }
      AsyncFunction("cancel") Coroutine { ref: JobRef -> ref.cancel() }
    }

    // Extended operational layers from a service URL — registered here (not in the main module) to
    // keep ExpoArcgisModule's definition under the JVM 64 KB method limit. SharedObjects are global,
    // so a layer constructed via this module attaches to a `<MapView>` from the main module fine.
    Class(AnnotationLayerRef::class) {
      Constructor { props: Map<String, Any?> ->
        AnnotationLayerRef(appContext, props["url"] as? String ?: "").also { it.applyProps(props) }
      }
      Function("applyProps") { ref: AnnotationLayerRef, changed: Map<String, Any?> -> ref.applyProps(changed) }
    }
    Class(DimensionLayerRef::class) {
      Constructor { props: Map<String, Any?> ->
        DimensionLayerRef(appContext, props["url"] as? String ?: "").also { it.applyProps(props) }
      }
      Function("applyProps") { ref: DimensionLayerRef, changed: Map<String, Any?> -> ref.applyProps(changed) }
    }
    Class(BuildingSceneLayerRef::class) {
      Constructor { props: Map<String, Any?> ->
        BuildingSceneLayerRef(appContext, props["url"] as? String ?: "").also { it.applyProps(props) }
      }
      Function("applyProps") { ref: BuildingSceneLayerRef, changed: Map<String, Any?> -> ref.applyProps(changed) }
    }
    // ArcGIS 300.2 layers and their APIs, outside definition(): it is near the JVM's 64 KB method limit.
    orientedImageryDefinition(this@ExpoArcgisGeometryModule)
    gaussianSplatDefinition(this@ExpoArcgisGeometryModule)
    Class(SubtypeFeatureLayerRef::class) {
      Constructor { props: Map<String, Any?> ->
        SubtypeFeatureLayerRef(appContext, props["url"] as? String ?: "").also { it.applyProps(props) }
      }
      Function("applyProps") { ref: SubtypeFeatureLayerRef, changed: Map<String, Any?> -> ref.applyProps(changed) }
    }
    // GroupLayer — a container layer that hosts its own child layers (addLayer/removeLayer).
    Class(GroupLayerRef::class) {
      Constructor { props: Map<String, Any?> ->
        GroupLayerRef(appContext).also { it.applyProps(props) }
      }
      Function("applyProps") { ref: GroupLayerRef, changed: Map<String, Any?> -> ref.applyProps(changed) }
      Function("addLayer") { ref: GroupLayerRef, layer: LayerRef -> ref.addLayer(layer) }
      Function("removeLayer") { ref: GroupLayerRef, layer: LayerRef -> ref.removeLayer(layer) }
    }
    // FeatureLayerRef moved to the third module (ExpoArcgisExtras) to keep this module's
    // definition() under the 64 KB limit. SharedObjects are global, so it stays cross-module.
    // In-memory FeatureCollectionLayer — built from a client-side schema + features (no service).
    Class(FeatureCollectionLayerRef::class) {
      Constructor { props: Map<String, Any?> ->
        FeatureCollectionLayerRef(appContext, props).also { it.applyProps(props) }
      }
      Function("applyProps") { ref: FeatureCollectionLayerRef, changed: Map<String, Any?> -> ref.applyProps(changed) }
    }
    // GeoPackage layer — async-loads a local .gpkg, picks the feature table, wraps it in a FeatureLayer.
    Class(GeoPackageLayerRef::class) {
      Constructor { props: Map<String, Any?> ->
        GeoPackageLayerRef(
          appContext,
          props["path"] as? String ?: "",
          props["tableName"] as? String,
        ).also { it.applyProps(props) }
      }
      Function("applyProps") { ref: GeoPackageLayerRef, changed: Map<String, Any?> -> ref.applyProps(changed) }
    }

    // Auth — persistent credential stores (survive app restarts via Android encrypted storage): the
    // ArcGIS one and the network one. The options are the iOS keychain's.
    // Registered here (not in the main module) because the main module is at the JVM 64 KB limit.
    AsyncFunction("enablePersistentCredentialStore") Coroutine { _: Map<String, Any?>? ->
      val arcGISStore = ArcGISCredentialStore.createWithPersistence().getOrThrow()
      val networkStore = NetworkCredentialStore.createWithPersistence().getOrThrow()
      ArcGISEnvironment.authenticationManager.arcGISCredentialStore = arcGISStore
      ArcGISEnvironment.authenticationManager.networkCredentialStore = networkStore
    }
    AsyncFunction("clearCredentialStore") Coroutine { ->
      ArcGISEnvironment.authenticationManager.arcGISCredentialStore.removeAll()
      ArcGISEnvironment.authenticationManager.networkCredentialStore.removeAll().getOrThrow()
    }

    // Portal — search a Portal and fetch basemaps, exposed as the JS `portal` namespace.
    AsyncFunction("portalFindItems") Coroutine { params: Map<String, Any?> ->
      portalFindItems(params)
    }
    AsyncFunction("portalFetchBasemaps") Coroutine { params: Map<String, Any?> ->
      portalFetchBasemaps(params)
    }

    // Offline — take maps/data offline, exposed as the JS `offline` namespace.
    AsyncFunction("generateOfflineMap") Coroutine { portalItemId: String, areaOfInterest: Map<String, Any?>, downloadName: String, overrides: Map<String, Any?>? ->
      generateOfflineMap(appContext, appContext.reactContext?.filesDir, portalItemId, areaOfInterest, downloadName, overrides)
    }
    AsyncFunction("syncOfflineMap") Coroutine { mobileMapPackagePath: String ->
      syncOfflineMap(appContext, mobileMapPackagePath)
    }
    AsyncFunction("preplannedMapAreas") Coroutine { portalItemId: String ->
      preplannedMapAreas(portalItemId)
    }
    AsyncFunction("downloadPreplannedOfflineMap") Coroutine { portalItemId: String, areaIndex: Int, downloadName: String ->
      downloadPreplannedOfflineMap(appContext, appContext.reactContext?.filesDir, portalItemId, areaIndex, downloadName)
    }
    AsyncFunction("generateGeodatabase") Coroutine { featureServiceUrl: String, extent: Map<String, Any?>, downloadName: String ->
      generateGeodatabase(appContext, appContext.reactContext?.filesDir, featureServiceUrl, extent, downloadName)
    }
    AsyncFunction("syncGeodatabase") Coroutine { geodatabasePath: String, featureServiceUrl: String ->
      syncGeodatabase(appContext, geodatabasePath, featureServiceUrl)
    }
    AsyncFunction("exportTileCache") Coroutine { tileServiceUrl: String, areaOfInterest: Map<String, Any?>, downloadName: String ->
      exportTileCache(appContext, appContext.reactContext?.filesDir, tileServiceUrl, areaOfInterest, downloadName)
    }
    AsyncFunction("exportVectorTiles") Coroutine { vectorTileServiceUrl: String, areaOfInterest: Map<String, Any?>, downloadName: String ->
      exportVectorTiles(appContext, appContext.reactContext?.filesDir, vectorTileServiceUrl, areaOfInterest, downloadName)
    }
    AsyncFunction("estimateTileCacheSize") Coroutine { tileServiceUrl: String, areaOfInterest: Map<String, Any?>, minScale: Double?, maxScale: Double? ->
      estimateTileCacheSize(tileServiceUrl, areaOfInterest, minScale, maxScale)
    }
  }
}

/** `<OrientedImageryLayer>` and the images it hands out (ArcGIS 300.2: search, sequences, footprints). */
private fun ModuleDefinitionBuilder.orientedImageryDefinition(module: Module) {
  Class(OrientedImageryLayerRef::class) {
    Constructor { props: Map<String, Any?> ->
      OrientedImageryLayerRef(module.appContext, props["url"] as? String ?: "").also { it.applyProps(props) }
    }
    Function("applyProps") { ref: OrientedImageryLayerRef, changed: Map<String, Any?> -> ref.applyProps(changed) }
    // ArcGIS 300.2: image search, sequences and footprints.
    AsyncFunction("searchImages") Coroutine { ref: OrientedImageryLayerRef, location: Map<String, Any?>, parameters: Map<String, Any?>? ->
      ref.imagery.searchImages(location, parameters)
    }
    AsyncFunction("getImageForFeature") Coroutine { ref: OrientedImageryLayerRef, feature: FeatureRef ->
      ref.imagery.getImageForFeature(feature)
    }
    AsyncFunction("getAdjacentImage") Coroutine { ref: OrientedImageryLayerRef, image: OrientedImageRef, step: String ->
      ref.imagery.getAdjacentImage(image, step)
    }
    AsyncFunction("supportsSequentialNavigation") Coroutine { ref: OrientedImageryLayerRef ->
      ref.imagery.supportsSequentialNavigation()
    }
    // The images come as a typed list beside the rest of each footprint: a shared object nested in
    // a plain object doesn't reach native code as itself. JS's `setVisibleFootprints` splits them.
    AsyncFunction("setVisibleFootprintsOfImages") Coroutine { ref: OrientedImageryLayerRef, images: List<OrientedImageRef>, footprints: List<Map<String, Any?>> ->
      ref.imagery.setVisibleFootprints(images, footprints)
    }
  }
  // One image of an oriented imagery layer: comes in search results, never built from JS.
  Class(OrientedImageRef::class) {
    Constructor {
      throw IllegalStateException("OrientedImageRef comes from an <OrientedImageryLayer>'s searches and cannot be constructed from JavaScript.")
    }
    AsyncFunction("imageToLocation") Coroutine { ref: OrientedImageRef, coordinate: Map<String, Any?> ->
      ref.imageToLocation(coordinate)
    }
    AsyncFunction("locationToImage") Coroutine { ref: OrientedImageRef, location: Map<String, Any?> ->
      ref.locationToImage(location)
    }
    AsyncFunction("load") Coroutine { ref: OrientedImageRef ->
      ref.load()
    }
    Property("dataUrl") { ref: OrientedImageRef -> ref.dataUrl }
  }
}

/** `<GaussianSplatLayer>` (ArcGIS 300.2) and its shared splat budget. */
private fun ModuleDefinitionBuilder.gaussianSplatDefinition(module: Module) {
  // GaussianSplatLayer (ArcGIS 300.2) — 3D Gaussian splats from a scene service or portal item.
  Class(GaussianSplatLayerRef::class) {
    Constructor { props: Map<String, Any?> ->
      GaussianSplatLayerRef(module.appContext, props).also { it.applyProps(props) }
    }
    Function("applyProps") { ref: GaussianSplatLayerRef, changed: Map<String, Any?> -> ref.applyProps(changed) }
  }
  // The splat budget is a static of the SDK class, shared by every Gaussian splat layer.
  Function("getGaussianSplatBudgetFactor") { GaussianSplatLayer.splatBudgetFactor.toDouble() }
  Function("setGaussianSplatBudgetFactor") { factor: Double -> GaussianSplatLayer.splatBudgetFactor = factor.toFloat() }
}
