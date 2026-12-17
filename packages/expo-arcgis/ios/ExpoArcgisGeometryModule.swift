import ArcGIS
import ExpoModulesCore

/// Second native module hosting the GeometryEngine + CoordinateFormatter operations, exposed to
/// JS as `ExpoArcgisGeometry`. Kept separate from `ExpoArcgisModule` for parity with Android,
/// where splitting these out avoids the JVM 64 KB method-size limit.
public class ExpoArcgisGeometryModule: Module {
  public func definition() -> ModuleDefinition {
    Name("ExpoArcgisGeometry")

    // GeometryEngine — spatial operations exposed as the JS `geometryEngine` namespace.
    Function("geProject", geProject)
    Function("geBuffer", geBuffer)
    Function("geGeodeticBuffer", geGeodeticBuffer)
    Function("geArea", geArea)
    Function("geGeodeticArea", geGeodeticArea)
    Function("geLength", geLength)
    Function("geGeodeticLength", geGeodeticLength)
    Function("geDistance", geDistance)
    Function("geGeodeticDistance", geGeodeticDistance)
    Function("geUnion", geUnion)
    Function("geIntersection", geIntersection)
    Function("geDifference", geDifference)
    Function("geSymmetricDifference", geSymmetricDifference)
    Function("geClip", geClip)
    Function("geCut", geCut)
    Function("geConvexHull", geConvexHull)
    Function("geLabelPoint", geLabelPoint)
    Function("geNormalizeCentralMeridian", geNormalizeCentralMeridian)
    Function("geReshape", geReshape)
    Function("geIntersections", geIntersections)
    Function("geExtend", geExtend)
    Function("geAutoComplete", geAutoComplete)
    Function("geBoundary", geBoundary)
    Function("geSimplify", geSimplify)
    Function("geDensify", geDensify)
    Function("geGeneralize", geGeneralize)
    Function("geOffset", geOffset)
    Function("geCombineExtents", geCombineExtents)
    Function("geContains", geContains)
    Function("geCrosses", geCrosses)
    Function("geDisjoint", geDisjoint)
    Function("geEquals", geEquals)
    Function("geIntersects", geIntersects)
    Function("geOverlaps", geOverlaps)
    Function("geTouches", geTouches)
    Function("geWithin", geWithin)
    Function("geRelate", geRelate)
    Function("geIsSimple", geIsSimple)
    Function("geNearestCoordinate", geNearestCoordinate)
    Function("geNearestVertex", geNearestVertex)
    Function("geMove", geMove)
    Function("geRotate", geRotate)
    Function("geScale", geScale)
    Function("geEllipseGeodesic", geEllipseGeodesic)
    Function("geSectorGeodesic", geSectorGeodesic)
    Function("geWithZ", geWithZ)
    Function("geWithM", geWithM)
    Function("geWithZAndM", geWithZAndM)

    // CoordinateFormatter — point <-> notation strings, exposed as the JS `coordinateFormatter` namespace.
    Function("cfToLatLong", cfToLatLong)
    Function("cfFromLatLong", cfFromLatLong)
    Function("cfToMgrs", cfToMgrs)
    Function("cfFromMgrs", cfFromMgrs)
    Function("cfToUsng", cfToUsng)
    Function("cfFromUsng", cfFromUsng)
    Function("cfToUtm", cfToUtm)
    Function("cfFromUtm", cfFromUtm)

    // Geocoding — address <-> coordinates search, exposed as the JS `geocoder` namespace.
    AsyncFunction("geocode") { (searchText: String, params: [String: Any]) in
      try await geocode(searchText, params)
    }
    AsyncFunction("reverseGeocode") { (point: [String: Any], params: [String: Any]) in
      try await reverseGeocode(point, params)
    }
    AsyncFunction("suggest") { (searchText: String, params: [String: Any]) in
      try await suggest(searchText, params)
    }
    // FLAG: ExpoArcgisGeometry is approaching 64 KB; if the module's definition() grows further,
    // relocate geocodeSuggestion (and the other geocoder AsyncFunctions) to ExpoArcgisExtrasModule.
    AsyncFunction("geocodeSuggestion") { (suggestionId: Int, params: [String: Any]) in
      try await geocodeSuggestion(suggestionId, params)
    }

    // Routing — solve a route between stops, exposed as the JS `router` namespace.
    AsyncFunction("solveRoute") { (stops: [[String: Any]], params: [String: Any]) in
      try await solveRoute(stops, params)
    }

    // Service Area — compute reachable areas from facilities, exposed as the JS `serviceArea` namespace.
    AsyncFunction("serviceAreaSolve") { (params: [String: Any]) in
      try await serviceAreaSolve(params)
    }

    // Geoprocessing — run a geoprocessing service, exposed as the JS `geoprocessor` namespace.
    AsyncFunction("executeGeoprocessing") { (serviceUrl: String, inputs: [String: Any]) in
      try await executeGeoprocessing(serviceUrl, inputs)
    }

    // Job handle for long-running downloads — emits onProgress, awaits via result(), supports cancel().
    Class(JobRef.self) {
      AsyncFunction("result") { (ref: JobRef) in try await ref.result() }
      AsyncFunction("cancel") { (ref: JobRef) in await ref.cancel() }
    }

    // Extended operational layers from a service URL — registered here (not in the main module) to
    // keep ExpoArcgisModule's definition under the JVM 64 KB method limit. SharedObjects are global,
    // so a layer constructed via this module attaches to a `<MapView>` from the main module fine.
    Class(AnnotationLayerRef.self) {
      Constructor { (props: [String: Any]) -> AnnotationLayerRef in
        let ref = AnnotationLayerRef(url: props["url"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: AnnotationLayerRef, changed: [String: Any]) in ref.applyProps(changed) }
    }
    Class(DimensionLayerRef.self) {
      Constructor { (props: [String: Any]) -> DimensionLayerRef in
        let ref = DimensionLayerRef(url: props["url"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: DimensionLayerRef, changed: [String: Any]) in ref.applyProps(changed) }
    }
    Class(BuildingSceneLayerRef.self) {
      Constructor { (props: [String: Any]) -> BuildingSceneLayerRef in
        let ref = BuildingSceneLayerRef(url: props["url"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: BuildingSceneLayerRef, changed: [String: Any]) in ref.applyProps(changed) }
    }
    Class(OrientedImageryLayerRef.self) {
      Constructor { (props: [String: Any]) -> OrientedImageryLayerRef in
        let ref = OrientedImageryLayerRef(url: props["url"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: OrientedImageryLayerRef, changed: [String: Any]) in ref.applyProps(changed) }
      // ArcGIS 300.2: image search, sequences and footprints.
      AsyncFunction("searchImages") { (ref: OrientedImageryLayerRef, location: [String: Any], parameters: [String: Any]?) in
        try await ref.imagery.searchImages(location, parameters)
      }
      AsyncFunction("getImageForFeature") { (ref: OrientedImageryLayerRef, feature: FeatureRef) in
        try await ref.imagery.getImageForFeature(feature)
      }
      AsyncFunction("getAdjacentImage") { (ref: OrientedImageryLayerRef, image: OrientedImageRef, step: String) in
        try await ref.imagery.getAdjacentImage(image, step)
      }
      AsyncFunction("supportsSequentialNavigation") { (ref: OrientedImageryLayerRef) in
        try await ref.imagery.supportsSequentialNavigation()
      }
      // The images come as a typed list beside the rest of each footprint: a shared object nested
      // in a plain object doesn't reach native code as itself. JS's `setVisibleFootprints` splits them.
      AsyncFunction("setVisibleFootprintsOfImages") { (ref: OrientedImageryLayerRef, images: [OrientedImageRef], footprints: [[String: Any]]) in
        try await ref.imagery.setVisibleFootprints(images, footprints)
      }
    }
    // One image of an oriented imagery layer: comes in search results, never built from JS.
    Class(OrientedImageRef.self) {
      AsyncFunction("imageToLocation") { (ref: OrientedImageRef, coordinate: [String: Any]) in
        try await ref.imageToLocation(coordinate)
      }
      AsyncFunction("locationToImage") { (ref: OrientedImageRef, location: [String: Any]) in
        try await ref.locationToImage(location)
      }
      AsyncFunction("load") { (ref: OrientedImageRef) in
        try await ref.load()
      }
      Property("dataUrl") { (ref: OrientedImageRef) in ref.dataUrl }
    }
    // GaussianSplatLayer (ArcGIS 300.2) — 3D Gaussian splats from a scene service or portal item.
    Class(GaussianSplatLayerRef.self) {
      Constructor { (props: [String: Any]) throws -> GaussianSplatLayerRef in
        let ref = try GaussianSplatLayerRef(props: props)
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: GaussianSplatLayerRef, changed: [String: Any]) in ref.applyProps(changed) }
    }
    // The splat budget is a static of the SDK class, shared by every Gaussian splat layer.
    Function("getGaussianSplatBudgetFactor") { Double(GaussianSplatLayer.splatBudgetFactor) }
    Function("setGaussianSplatBudgetFactor") { (factor: Double) in GaussianSplatLayer.splatBudgetFactor = Float(factor) }
    Class(SubtypeFeatureLayerRef.self) {
      Constructor { (props: [String: Any]) -> SubtypeFeatureLayerRef in
        let ref = SubtypeFeatureLayerRef(url: props["url"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: SubtypeFeatureLayerRef, changed: [String: Any]) in ref.applyProps(changed) }
    }
    // GroupLayer — a container layer that hosts its own child layers (addLayer/removeLayer).
    Class(GroupLayerRef.self) {
      Constructor { (props: [String: Any]) -> GroupLayerRef in
        let ref = GroupLayerRef()
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: GroupLayerRef, changed: [String: Any]) in ref.applyProps(changed) }
      Function("addLayer") { (ref: GroupLayerRef, layer: LayerRef) in ref.addLayer(layer) }
      Function("removeLayer") { (ref: GroupLayerRef, layer: LayerRef) in ref.removeLayer(layer) }
    }
    // FeatureLayerRef moved to the third module (ExpoArcgisExtras) to keep this module's
    // definition() under the 64 KB limit. SharedObjects are global, so it stays cross-module.
    // In-memory FeatureCollectionLayer — built from a client-side schema + features (no service).
    Class(FeatureCollectionLayerRef.self) {
      Constructor { (props: [String: Any]) -> FeatureCollectionLayerRef in
        let ref = FeatureCollectionLayerRef(props: props)
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: FeatureCollectionLayerRef, changed: [String: Any]) in ref.applyProps(changed) }
    }
    // GeoPackage layer — async-loads a local .gpkg, picks the feature table, wraps it in a FeatureLayer.
    Class(GeoPackageLayerRef.self) {
      Constructor { (props: [String: Any]) -> GeoPackageLayerRef in
        let ref = GeoPackageLayerRef(
          path: props["path"] as? String ?? "",
          tableName: props["tableName"] as? String
        )
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: GeoPackageLayerRef, changed: [String: Any]) in ref.applyProps(changed) }
    }

    // Auth — persistent credential stores (survive app restarts via iOS Keychain): the ArcGIS one
    // and the network one, as the Swift Toolkit's `setupPersistentCredentialStorage` makes them.
    // Registered here (not in the main module) because the main module is at the JVM 64 KB limit.
    AsyncFunction("enablePersistentCredentialStore") { (options: [String: Any]?) -> Void in
      let access = keychainAccess(options?["access"] as? String)
      let synchronizesWithiCloud = options?["synchronizesWithiCloud"] as? Bool ?? false
      let arcGISStore = try await ArcGISCredentialStore.makePersistent(
        access: access, synchronizesWithiCloud: synchronizesWithiCloud
      )
      let networkStore = try await NetworkCredentialStore.makePersistent(
        access: access, synchronizesWithiCloud: synchronizesWithiCloud
      )
      ArcGISEnvironment.authenticationManager.arcGISCredentialStore = arcGISStore
      await ArcGISEnvironment.authenticationManager.setNetworkCredentialStore(networkStore)
    }
    AsyncFunction("clearCredentialStore") { () -> Void in
      ArcGISEnvironment.authenticationManager.arcGISCredentialStore.removeAll()
      await ArcGISEnvironment.authenticationManager.networkCredentialStore.removeAll()
    }

    // Portal — search a Portal and fetch basemaps, exposed as the JS `portal` namespace.
    AsyncFunction("portalFindItems") { (params: [String: Any]) in
      try await portalFindItems(params)
    }
    AsyncFunction("portalFetchBasemaps") { (params: [String: Any]) in
      try await portalFetchBasemaps(params)
    }

    // Offline — take maps/data offline, exposed as the JS `offline` namespace.
    AsyncFunction("generateOfflineMap") { (portalItemId: String, areaOfInterest: [String: Any], downloadName: String, overrides: [String: Any]?) in
      try await generateOfflineMap(portalItemId, areaOfInterest, downloadName, overrides)
    }
    AsyncFunction("syncOfflineMap") { (mobileMapPackagePath: String) in
      try await syncOfflineMap(mobileMapPackagePath)
    }
    AsyncFunction("preplannedMapAreas") { (portalItemId: String) in
      try await preplannedMapAreas(portalItemId)
    }
    AsyncFunction("downloadPreplannedOfflineMap") { (portalItemId: String, areaIndex: Int, downloadName: String) in
      try await downloadPreplannedOfflineMap(portalItemId, areaIndex, downloadName)
    }
    AsyncFunction("generateGeodatabase") { (featureServiceUrl: String, extent: [String: Any], downloadName: String) in
      try await generateGeodatabase(featureServiceUrl, extent, downloadName)
    }
    AsyncFunction("syncGeodatabase") { (geodatabasePath: String, featureServiceUrl: String) in
      try await syncGeodatabase(geodatabasePath, featureServiceUrl)
    }
    AsyncFunction("exportTileCache") { (tileServiceUrl: String, areaOfInterest: [String: Any], downloadName: String) in
      try await exportTileCache(tileServiceUrl, areaOfInterest, downloadName)
    }
    AsyncFunction("exportVectorTiles") { (vectorTileServiceUrl: String, areaOfInterest: [String: Any], downloadName: String) in
      try await exportVectorTiles(vectorTileServiceUrl, areaOfInterest, downloadName)
    }
    AsyncFunction("estimateTileCacheSize") { (tileServiceUrl: String, areaOfInterest: [String: Any], minScale: Double?, maxScale: Double?) in
      try await estimateTileCacheSize(tileServiceUrl, areaOfInterest, minScale, maxScale)
    }
  }
}
