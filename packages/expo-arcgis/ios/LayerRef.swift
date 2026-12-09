import ArcGIS
import ExpoModulesCore

/// Base SharedObject for an operational layer; the map reads `layer` by reference.
public class LayerRef: SharedObject {
  let layer: Layer

  init(layer: Layer) {
    self.layer = layer
    super.init()
  }

  func applyProps(_ changed: [String: Any]) {
    for (key, value) in changed {
      switch key {
      case "opacity":
        if let n = value as? NSNumber { layer.opacity = n.floatValue }
      case "visible":
        if let b = value as? Bool { layer.isVisible = b }
      case "minScale":
        if let n = value as? NSNumber { layer.minScale = n.doubleValue == 0 ? nil : n.doubleValue }
      case "maxScale":
        if let n = value as? NSNumber { layer.maxScale = n.doubleValue == 0 ? nil : n.doubleValue }
      default:
        break
      }
    }
  }
}

/// Operational FeatureLayer from a feature service URL, a portal item, or a local shapefile.
public final class FeatureLayerRef: LayerRef {
  /// The table this layer was built around, when one was supplied up front. A layer built from a
  /// portal item has none until it loads, so this is nil in that case — read `resolvedTable()`
  /// rather than this.
  private let providedTable: FeatureTable?
  /// Lazily-built branch-versioning handle for this layer's service geodatabase (cached).
  private var cachedServiceGeodatabase: ServiceGeodatabaseRef?

  init(props: [String: Any]) {
    if let item = portalItemFromDict(props["portalItem"]) {
      // The item carries its own layer definition — renderer, definition expression, popups — so
      // the SDK applies the symbology authored in ArcGIS Online rather than the service default.
      providedTable = nil
      if let layerID = (props["layerId"] as? NSNumber)?.intValue {
        super.init(layer: FeatureLayer(featureServiceItem: item, layerID: layerID))
      } else {
        super.init(layer: FeatureLayer(item: item))
      }
    } else {
      let table = featureTable(from: props)
      providedTable = table
      super.init(layer: FeatureLayer(featureTable: table))
    }
  }

  /// Wraps an existing feature table (e.g. one from a `ServiceGeodatabase` version or a local
  /// `Geodatabase`) so it can be displayed via `<FeatureLayer layer>` and edited.
  init(table: FeatureTable) {
    providedTable = table
    super.init(layer: FeatureLayer(featureTable: table))
  }

  /// A handle to a feature layer that already exists, such as a web map's (`FeatureRef.getLayer`).
  init(layer: FeatureLayer) {
    providedTable = layer.featureTable
    super.init(layer: layer)
  }

  /// The layer's feature table. A portal-item layer only gains one once it has loaded, so this
  /// loads it on first use; every caller is already async. Throws rather than returning nil so a
  /// caller cannot silently no-op on a layer that failed to load.
  private func resolvedTable() async throws -> FeatureTable {
    if let providedTable { return providedTable }
    guard let featureLayer = layer as? FeatureLayer else {
      throw NSError(
        domain: "ExpoArcgis", code: 8,
        userInfo: [NSLocalizedDescriptionKey: "Layer is not a feature layer"])
    }
    try await featureLayer.load()
    guard let table = featureLayer.featureTable else {
      throw NSError(
        domain: "ExpoArcgis", code: 9,
        userInfo: [NSLocalizedDescriptionKey: "Portal item has no feature table — check the item type and layerId"])
    }
    return table
  }

  /// Returns the features matching `query` (all features when nil). Loads attributes in full.
  func queryFeatures(_ query: [String: Any]?) async throws -> [[String: Any]] {
    let table = try await resolvedTable()
    let params = buildQueryParameters(query)
    let outFields = query?["outFields"] as? [String] ?? []
    let result: FeatureQueryResult
    if let serviceTable = table as? ServiceFeatureTable {
      result = try await serviceTable.queryFeatures(using: params, queryFeatureFields: .loadAll)
    } else {
      result = try await table.queryFeatures(using: params)
    }
    return result.features().map { serializeFeature($0, outFields: outFields) }
  }

  func queryFeatureCount(_ query: [String: Any]?) async throws -> Int {
    let table = try await resolvedTable()
    return try await table.queryFeatureCount(using: buildQueryParameters(query))
  }

  func queryExtent(_ query: [String: Any]?) async throws -> [String: Any] {
    let table = try await resolvedTable()
    return dictFromGeometry(try await table.queryExtent(using: buildQueryParameters(query)))
  }

  func queryStatistics(_ query: [String: Any]) async throws -> [[String: Any]] {
    let table = try await resolvedTable()
    let result = try await table.queryStatistics(using: buildStatisticsQueryParameters(query))
    return result.statisticRecords().map(serializeStatisticRecord)
  }

  /// Returns the table's editing templates (name + prototype attributes), for building edit UIs.
  func queryFeatureTemplates() async throws -> [[String: Any]] {
    let table = try await resolvedTable()
    try await table.load()
    let templates = (table as? ArcGISFeatureTable)?.featureTemplates ?? []
    return templates.map { template in
      ["name": template.name, "prototypeAttributes": template.prototypeAttributes.mapValues { $0 as Any }]
    }
  }

  /// Adds a feature created from the named template (inheriting its prototype attributes), then
  /// optionally applies `attributes` on top and sets `geometry`. When `apply` is not `false`,
  /// pushes the edit and returns the new object id; pass `apply: false` for a local-only edit.
  func addFeatureWithTemplate(_ templateName: String, _ attributes: [String: Any]?, _ geometry: [String: Any]?, _ apply: Bool?) async throws -> Int? {
    let table = try await resolvedTable()
    try await table.load()
    guard let arcGISTable = table as? ArcGISFeatureTable else {
      throw NSError(
        domain: "ExpoArcgis", code: 6,
        userInfo: [NSLocalizedDescriptionKey: "addFeatureWithTemplate requires an ArcGIS feature table (not a shapefile or WFS table)"])
    }
    guard let template = arcGISTable.featureTemplate(named: templateName) else {
      throw NSError(
        domain: "ExpoArcgis", code: 7,
        userInfo: [NSLocalizedDescriptionKey: "No feature template named '\(templateName)' found in the table"])
    }
    let geom = geometry.flatMap(geometryFromDict)
    let feature = arcGISTable.makeFeature(template: template, geometry: geom)
    if let attributes = attributes { applyAttributes(feature, attributes) }
    try await table.add(feature)
    if apply == false { return nil }
    return try await persistEdits()
  }

  /// Adds a feature created from the named subtype (sets the subtype field and inherits its
  /// default attribute values), then optionally applies `attributes` on top and sets `geometry`.
  /// When `apply` is not `false`, pushes the edit and returns the new object id; pass
  /// `apply: false` for a local-only edit.
  func addFeatureWithSubtype(_ subtypeName: String, _ attributes: [String: Any]?, _ geometry: [String: Any]?, _ apply: Bool?) async throws -> Int? {
    let table = try await resolvedTable()
    try await table.load()
    guard let arcGISTable = table as? ArcGISFeatureTable else {
      throw NSError(
        domain: "ExpoArcgis", code: 6,
        userInfo: [NSLocalizedDescriptionKey: "addFeatureWithSubtype requires an ArcGIS feature table (not a shapefile or WFS table)"])
    }
    guard let subtype = arcGISTable.featureSubtypes.first(where: { $0.name == subtypeName }) else {
      throw NSError(
        domain: "ExpoArcgis", code: 7,
        userInfo: [NSLocalizedDescriptionKey: "No feature subtype named '\(subtypeName)' found in the table"])
    }
    let geom = geometry.flatMap(geometryFromDict)
    let feature = arcGISTable.makeFeature(subtype: subtype, geometry: geom)
    if let attributes = attributes { applyAttributes(feature, attributes) }
    try await table.add(feature)
    if apply == false { return nil }
    return try await persistEdits()
  }

  /// Adds a feature. When `apply` is not `false`, pushes the edit and returns the new object id;
  /// pass `apply: false` to make a local-only edit (batch with `applyEdits`).
  func addFeature(_ attributes: [String: Any], _ geometry: [String: Any]?, _ apply: Bool?) async throws -> Int? {
    let table = try await resolvedTable()
    let feature = table.makeFeature()
    applyAttributes(feature, attributes)
    if let geometry = geometry.flatMap(geometryFromDict) { feature.geometry = geometry }
    try await table.add(feature)
    if apply == false { return nil }
    return try await persistEdits()
  }

  /// Updates the feature with `objectId`. Pass `apply: false` for a local-only edit.
  func updateFeature(_ objectId: Int, _ changes: [String: Any], _ apply: Bool?) async throws {
    let table = try await resolvedTable()
    guard let feature = try await featureByObjectId(objectId) else { return }
    if let attributes = changes["attributes"] as? [String: Any] { applyAttributes(feature, attributes) }
    if let geometry = (changes["geometry"] as? [String: Any]).flatMap(geometryFromDict) { feature.geometry = geometry }
    try await table.update(feature)
    if apply != false { _ = try await persistEdits() }
  }

  /// Deletes the feature with `objectId`. Pass `apply: false` for a local-only edit.
  func deleteFeature(_ objectId: Int, _ apply: Bool?) async throws {
    let table = try await resolvedTable()
    guard let feature = try await featureByObjectId(objectId) else { return }
    try await table.delete(feature)
    if apply != false { _ = try await persistEdits() }
  }

  /// Pushes all pending local edits to the service in one batch; returns each edit's result.
  func applyEdits() async throws -> [[String: Any]] {
    let table = try await resolvedTable()
    guard let serviceTable = table as? ServiceFeatureTable else { return [] }
    return try await serviceTable.applyEdits().map {
      ["objectId": $0.objectID, "completedWithErrors": $0.didCompleteWithErrors]
    }
  }

  /// Discards all pending local edits (since the last `applyEdits`).
  func undoLocalEdits() async throws {
    let table = try await resolvedTable()
    guard let serviceTable = table as? ServiceFeatureTable else { return }
    try await serviceTable.undoLocalEdits()
  }

  /// Returns the branch-versioning handle for this layer's service geodatabase. Loads the table
  /// first (so the geodatabase is populated). Throws if the layer is not backed by a feature
  /// service. The same handle is returned on repeat calls.
  func getServiceGeodatabase() async throws -> ServiceGeodatabaseRef {
    // Check the cache before resolving: on a portal-item layer `resolvedTable()` loads the layer,
    // which is wasted work once the handle is already built.
    if let cached = cachedServiceGeodatabase { return cached }
    let table = try await resolvedTable()
    guard let serviceTable = table as? ServiceFeatureTable else {
      throw NSError(
        domain: "ExpoArcgis", code: 4,
        userInfo: [NSLocalizedDescriptionKey: "Layer is not backed by a service feature table"])
    }
    try await serviceTable.load()
    guard let geodatabase = serviceTable.serviceGeodatabase else {
      throw NSError(
        domain: "ExpoArcgis", code: 5,
        userInfo: [NSLocalizedDescriptionKey: "Service geodatabase unavailable for this layer"])
    }
    if let cached = cachedServiceGeodatabase { return cached }  // guard the load race
    let ref = ServiceGeodatabaseRef(geodatabase: geodatabase)
    cachedServiceGeodatabase = ref
    return ref
  }

  /// The UI schema of the layer's dictionary-renderer style (ArcGIS 300.1), or nil when the layer
  /// has no dictionary renderer. Lists the style's configuration rules and each symbology field's
  /// allowed values — the input for building a symbol picker instead of typing raw codes.
  /// Swift hands the schema over as `Data`; Kotlin as a `String`. JS sees a string either way.
  func getDictionarySymbolStyleSchema() async throws -> String? {
    guard let featureLayer = layer as? FeatureLayer,
      let style = (featureLayer.renderer as? DictionaryRenderer)?.dictionarySymbolStyle
    else { return nil }
    try await style.load()
    return String(data: style.uiSchemaJSON, encoding: .utf8)
  }

  /// Queries features related to `objectId` (across all relationships); returns groups by relationship.
  func queryRelatedFeatures(_ objectId: Int) async throws -> [[String: Any]] {
    let table = try await resolvedTable()
    guard let arcgisTable = table as? ArcGISFeatureTable,
      let feature = try await featureByObjectId(objectId) as? ArcGISFeature
    else { return [] }
    let results = try await arcgisTable.queryRelatedFeatures(to: feature)
    return results.map { result in
      [
        "relationshipId": result.relationshipInfo?.id ?? -1,
        "features": Array(result.features()).map(serializeFeature),
      ]
    }
  }

  /// Queries the attachments for the feature with `objectId`; returns `[{id, name, contentType, size}]`.
  func queryAttachments(_ objectId: Int) async throws -> [[String: Any]] {
    guard let feature = try await featureByObjectId(objectId) as? ArcGISFeature else { return [] }
    return try await feature.attachments.map { attachment in
      [
        "id": attachment.id,
        "name": attachment.name,
        "contentType": attachment.contentType,
        "size": attachment.size,
      ]
    }
  }

  /// Decodes `dataBase64`, adds it as an attachment to the feature, then persists the edit.
  func addAttachment(
    _ objectId: Int, _ name: String, _ contentType: String, _ dataBase64: String
  ) async throws {
    guard let feature = try await featureByObjectId(objectId) as? ArcGISFeature else { return }
    guard let data = Data(base64Encoded: dataBase64) else {
      throw NSError(domain: "ExpoArcgis", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid base64 data"])
    }
    _ = try await feature.addAttachment(named: name, contentType: contentType, data: data)
    _ = try await persistEdits()
  }

  /// Fetches the binary data for the attachment with `attachmentId` and returns it as base64.
  func fetchAttachment(_ objectId: Int, _ attachmentId: Int) async throws -> String {
    guard let feature = try await featureByObjectId(objectId) as? ArcGISFeature else {
      throw NSError(domain: "ExpoArcgis", code: 2, userInfo: [NSLocalizedDescriptionKey: "Feature not found"])
    }
    let attachments = try await feature.attachments
    guard let attachment = attachments.first(where: { $0.id == attachmentId }) else {
      throw NSError(domain: "ExpoArcgis", code: 3, userInfo: [NSLocalizedDescriptionKey: "Attachment not found"])
    }
    let data = try await attachment.data
    return data.base64EncodedString()
  }

  /// Deletes the attachment with `attachmentId` from the feature with `objectId`, then persists.
  func deleteAttachment(_ objectId: Int, _ attachmentId: Int) async throws {
    guard let feature = try await featureByObjectId(objectId) as? ArcGISFeature else {
      throw NSError(domain: "ExpoArcgis", code: 2, userInfo: [NSLocalizedDescriptionKey: "Feature not found"])
    }
    let attachments = try await feature.attachments
    guard let attachment = attachments.first(where: { $0.id == attachmentId }) else {
      throw NSError(domain: "ExpoArcgis", code: 3, userInfo: [NSLocalizedDescriptionKey: "Attachment not found"])
    }
    try await feature.deleteAttachment(attachment)
    _ = try await persistEdits()
  }

  /// Updates the attachment with `attachmentId` on the feature with `objectId`, then persists.
  /// Decodes `dataBase64` and calls `updateAttachment(_:name:contentType:data:)`.
  func updateAttachment(
    _ objectId: Int, _ attachmentId: Int,
    _ name: String, _ contentType: String, _ dataBase64: String
  ) async throws {
    guard let feature = try await featureByObjectId(objectId) as? ArcGISFeature else {
      throw NSError(domain: "ExpoArcgis", code: 2, userInfo: [NSLocalizedDescriptionKey: "Feature not found"])
    }
    let attachments = try await feature.attachments
    guard let attachment = attachments.first(where: { $0.id == attachmentId }) else {
      throw NSError(domain: "ExpoArcgis", code: 3, userInfo: [NSLocalizedDescriptionKey: "Attachment not found"])
    }
    guard let data = Data(base64Encoded: dataBase64) else {
      throw NSError(domain: "ExpoArcgis", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid base64 data"])
    }
    try await feature.updateAttachment(attachment, name: name, contentType: contentType, data: data)
    _ = try await persistEdits()
  }

  /// Returns the valid coded values for `fieldName` given a feature's current `attributes`.
  /// Use this to drive editing-form dropdowns: pass the feature's current attribute state and the
  /// name of the field being edited; returns `[{ name, code }]` for coded values that satisfy all
  /// contingent-value constraints defined on the table.
  ///
  /// Loads the table and its `contingentValuesDefinition`, builds a temporary `ArcGISFeature` from
  /// `attributes` (using `makeFeature(attributes:)`), then calls `contingentValues(with:forFieldNamed:)`.
  /// Non-coded contingent values (`ContingentRangeValue`, `ContingentNullValue`, `ContingentAnyValue`)
  /// are omitted from the result — only `ContingentCodedValue` entries are returned.
  ///
  /// Requires an `ArcGISFeatureTable`; throws for shapefiles and WFS tables.
  /// Returns an empty array when no constraints are defined for `fieldName`.
  func contingentValues(_ attributes: [String: Any], _ fieldName: String) async throws -> [[String: Any]] {
    let table = try await resolvedTable()
    try await table.load()
    guard let arcGISTable = table as? ArcGISFeatureTable else {
      throw NSError(
        domain: "ExpoArcgis", code: 8,
        userInfo: [NSLocalizedDescriptionKey: "contingentValues requires an ArcGIS feature table (not a shapefile or WFS table)"])
    }
    try await arcGISTable.contingentValuesDefinition.load()
    let sendableAttrs: [String: any Sendable] = attributes.reduce(into: [:]) { acc, pair in
      if let s = sendableValue(pair.value) { acc[pair.key] = s }
    }
    let feature = arcGISTable.makeFeature(attributes: sendableAttrs) as! ArcGISFeature
    guard let result = arcGISTable.contingentValues(with: feature, forFieldNamed: fieldName) else {
      return []
    }
    return result.contingentValuesByFieldGroup.flatMap { (_, values) in
      values.compactMap { cv -> [String: Any]? in
        guard let coded = cv as? ContingentCodedValue else { return nil }
        let cv2 = coded.codedValue
        let codeValue: Any = cv2.code ?? NSNull()
        return ["name": cv2.name, "code": codeValue]
      }
    }
  }

  /// Returns the valid contingent values for `fieldName` on the feature with `objectId`.
  /// Requires the table to be an `ArcGISFeatureTable`; throws otherwise. Returns `nil` when
  /// the feature is not found or the table has no contingent-values definition for that field.
  /// Result shape: `{ fieldName, contingentValues: [{ type, ... }] }` where each entry is either
  /// `{ type: "coded", codedValue: { name, code } }` or `{ type: "range", min, max }`.
  /// Exotic subtypes (`ContingentAnyValue`, `ContingentNullValue`) are serialized as
  /// `{ type: "any" }` / `{ type: "null" }` — consumers should treat them as "any value allowed".
  func getContingentValues(_ objectId: Int, _ fieldName: String) async throws -> [String: Any] {
    let table = try await resolvedTable()
    try await table.load()
    guard let arcGISTable = table as? ArcGISFeatureTable else {
      throw NSError(
        domain: "ExpoArcgis", code: 8,
        userInfo: [NSLocalizedDescriptionKey: "getContingentValues requires an ArcGIS feature table (not a shapefile or WFS table)"])
    }
    guard let feature = try await featureByObjectId(objectId) as? ArcGISFeature else {
      throw NSError(
        domain: "ExpoArcgis", code: 9,
        userInfo: [NSLocalizedDescriptionKey: "Feature not found for objectId \(objectId)"])
    }
    guard let result = arcGISTable.contingentValues(with: feature, forFieldNamed: fieldName) else {
      return ["fieldName": fieldName, "contingentValues": [] as [[String: Any]]]
    }
    let serialized: [[String: Any]] = result.contingentValuesByFieldGroup.flatMap { (groupName, values) in
      values.map { cv in serializeContingentValue(cv, groupName: groupName) }
    }
    return ["fieldName": fieldName, "contingentValues": serialized]
  }

  private func featureByObjectId(_ objectId: Int) async throws -> Feature? {
    let table = try await resolvedTable()
    let params = QueryParameters()
    params.addObjectIDs([objectId])
    return Array(try await table.queryFeatures(using: params).features()).first
  }

  /// Selects the features with `objectIds`, replacing any current selection. The SDK draws the
  /// selection highlight above the layer — something a `<Graphic>` in an overlay cannot be made to
  /// do, since overlays and layers are depth-sorted against each other in a scene.
  func selectFeatures(_ objectIds: [Int]) async throws {
    guard let featureLayer = layer as? FeatureLayer else { return }
    let params = QueryParameters()
    params.addObjectIDs(objectIds)
    _ = try await featureLayer.selectFeatures(using: params, mode: .new)
  }

  /// Clears the layer's selection.
  func clearSelection() {
    (layer as? FeatureLayer)?.clearSelection()
  }

  /// Pushes pending local edits to the feature service (no-op for non-service tables).
  private func persistEdits() async throws -> Int? {
    let table = try await resolvedTable()
    guard let serviceTable = table as? ServiceFeatureTable else { return nil }
    return try await serviceTable.applyEdits().first?.objectID
  }

  override func applyProps(_ changed: [String: Any]) {
    super.applyProps(changed)
    guard let featureLayer = layer as? FeatureLayer else { return }
    if changed.keys.contains("renderer") {
      featureLayer.renderer = (changed["renderer"] as? [String: Any]).flatMap(buildRenderer)
    }
    if changed.keys.contains("dictionaryRenderer") {
      if let dict = changed["dictionaryRenderer"] as? [String: Any] {
        applyDictionaryRenderer(featureLayer, dict)
      } else {
        featureLayer.renderer = nil
      }
    }
    if let labelsEnabled = changed["labelsEnabled"] as? Bool {
      featureLayer.labelsAreEnabled = labelsEnabled
    }
    if changed.keys.contains("labels") {
      featureLayer.removeAllLabelDefinitions()
      for case let labelDict as [String: Any] in (changed["labels"] as? [Any] ?? []) {
        featureLayer.addLabelDefinition(buildLabelDefinition(labelDict))
      }
    }
    if changed.keys.contains("featureReduction") {
      featureLayer.featureReduction = (changed["featureReduction"] as? [String: Any]).flatMap(buildFeatureReduction)
    }
    if changed.keys.contains("displayFilter") {
      if let filterDict = changed["displayFilter"] as? [String: Any],
        let whereClause = filterDict["whereClause"] as? String
      {
        let name = filterDict["name"] as? String ?? ""
        let filter = DisplayFilter(name: name, whereClause: whereClause)
        featureLayer.displayFilterDefinition = ManualDisplayFilterDefinition(
          activeFilter: filter, availableFilters: [filter])
      } else {
        featureLayer.displayFilterDefinition = nil
      }
    }
    // ArcGIS 300.2: switch the filter off without losing it (a web map's `disableDisplayFilter`).
    if let enabled = changed["displayFilterEnabled"] as? Bool {
      featureLayer.displayFilterIsEnabled = enabled
    }
    if changed.keys.contains("scaleDisplayFilter") {
      if let entries = changed["scaleDisplayFilter"] as? [Any], !entries.isEmpty {
        let scaleFilters: [ScaleRangeDisplayFilter] = entries.compactMap { entry in
          guard let dict = entry as? [String: Any],
            let whereClause = dict["whereClause"] as? String
          else { return nil }
          let minScale = (dict["minScale"] as? NSNumber).map { $0.doubleValue == 0 ? nil : $0.doubleValue } ?? nil
          let maxScale = (dict["maxScale"] as? NSNumber).map { $0.doubleValue == 0 ? nil : $0.doubleValue } ?? nil
          return ScaleRangeDisplayFilter(name: "", whereClause: whereClause, minScale: minScale, maxScale: maxScale)
        }
        featureLayer.displayFilterDefinition = ScaleDisplayFilterDefinition(filters: scaleFilters)
      } else {
        featureLayer.displayFilterDefinition = nil
      }
    }
    if changed.keys.contains("refreshInterval") {
      let seconds = (changed["refreshInterval"] as? NSNumber)?.doubleValue ?? 0
      featureLayer.refreshInterval = seconds > 0 ? TimeInterval(seconds) : nil
    }
    if changed.keys.contains("sceneProperties") {
      applySceneProperties(featureLayer.sceneProperties, changed["sceneProperties"] as? [String: Any])
    }
  }
}

/// Applies a JS `sceneProperties` dict onto a layer's or overlay's `LayerSceneProperties`.
/// Clearing the prop (`nil`) restores the SDK defaults; otherwise only keys that are present and
/// understood are applied. An unrecognised `surfacePlacement` is left alone rather than coerced to
/// the default, so a typo can't quietly drape a layer that asked to sit at an absolute height.
func applySceneProperties(_ target: LayerSceneProperties, _ dict: [String: Any]?) {
  guard let dict else {
    target.surfacePlacement = .drapedBillboarded
    target.altitudeOffset = 0
    return
  }
  if let placement = surfacePlacement(dict["surfacePlacement"] as? String) {
    target.surfacePlacement = placement
  }
  if let offset = (dict["altitudeOffset"] as? NSNumber)?.doubleValue {
    target.altitudeOffset = offset
  }
}

private func surfacePlacement(_ value: String?) -> SurfacePlacement? {
  switch value {
  case "draped-billboarded": return .drapedBillboarded
  case "draped-flat": return .drapedFlat
  case "absolute": return .absolute
  case "relative": return .relative
  case "relative-to-scene": return .relativeToScene
  default: return nil
  }
}

/// Builds a `PortalItem` from a `dictionaryRenderer` prop dict:
///   - `portalItemUrl`: extract item id from the `id=` query parameter; use the URL's host as portal.
///   - `styleName`: treat the value as the portal item id on ArcGIS Online (anonymous).
/// Returns `nil` when neither key is present or the input is unusable.
private func portalItemFromDictionaryRendererDict(_ dict: [String: Any]) -> PortalItem? {
  // portalItemUrl takes precedence — extract item id from `id=` query parameter
  if let portalItemUrl = dict["portalItemUrl"] as? String,
    let url = URL(string: portalItemUrl),
    let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
    let itemId = components.queryItems?.first(where: { $0.name == "id" })?.value,
    let itemIdValue = Item.ID(rawValue: itemId)
  {
    // Derive portal base URL from scheme+host (e.g. https://www.arcgis.com)
    var portalComponents = URLComponents()
    portalComponents.scheme = url.scheme ?? "https"
    portalComponents.host = url.host ?? "www.arcgis.com"
    let portalURL = portalComponents.url ?? URL(string: "https://www.arcgis.com")!
    let portal = Portal(url: portalURL, connection: .anonymous)
    return PortalItem(portal: portal, id: itemIdValue)
  }
  // styleName: treat as portal item id on ArcGIS Online (anonymous)
  if let styleName = dict["styleName"] as? String,
    let itemIdValue = Item.ID(rawValue: styleName)
  {
    let portal = Portal(url: URL(string: "https://www.arcgis.com")!, connection: .anonymous)
    return PortalItem(portal: portal, id: itemIdValue)
  }
  return nil
}

/// Loads a `DictionarySymbolStyle` asynchronously and sets it as the layer's renderer.
/// If the style fails to load, the layer renderer is left unchanged (error is logged to console).
private func applyDictionaryRenderer(_ featureLayer: FeatureLayer, _ dict: [String: Any]) {
  guard let portalItem = portalItemFromDictionaryRendererDict(dict) else { return }
  let style = DictionarySymbolStyle(portalItem: portalItem)
  Task { [weak featureLayer] in
    do {
      try await style.load()
      featureLayer?.renderer = DictionaryRenderer(dictionarySymbolStyle: style)
    } catch {
      print("[ExpoArcgis] DictionarySymbolStyle load failed: \(error)")
    }
  }
}

/// Serializes a single `ContingentValue` to a JS-friendly dict, tagging it by type.
/// - coded: `{ type: "coded", fieldGroupName, codedValue: { name, code } }`
/// - range: `{ type: "range", fieldGroupName, min, max }`
/// - any:   `{ type: "any", fieldGroupName }` — any value is valid for the field
/// - null:  `{ type: "null", fieldGroupName }` — null/empty is a valid contingent value
private func serializeContingentValue(_ cv: ContingentValue, groupName: String) -> [String: Any] {
  var dict: [String: Any] = ["fieldGroupName": groupName]
  if let coded = cv as? ContingentCodedValue {
    dict["type"] = "coded"
    let cv = coded.codedValue
    var codeValue: Any = NSNull()
    if let code = cv.code {
      codeValue = code
    }
    dict["codedValue"] = ["name": cv.name, "code": codeValue]
  } else if let range = cv as? ContingentRangeValue {
    dict["type"] = "range"
    dict["min"] = range.minValue
    dict["max"] = range.maxValue
  } else if cv is ContingentNullValue {
    dict["type"] = "null"
  } else {
    // ContingentAnyValue or unknown future subtype — treat as "any value allowed"
    dict["type"] = "any"
  }
  return dict
}

/// Builds a `FeatureTable` from a JS source: `{ type:"shapefile", path }` or a service URL
/// (via `source: { type:"service", url }` or the `url` shorthand).
func featureTable(from props: [String: Any]) -> FeatureTable {
  if let source = props["source"] as? [String: Any] {
    if (source["type"] as? String) == "shapefile", let path = source["path"] as? String {
      return ShapefileFeatureTable(fileURL: URL(fileURLWithPath: path))
    }
    if let url = source["url"] as? String {
      return ServiceFeatureTable(url: URL(string: url)!)
    }
  }
  return ServiceFeatureTable(url: URL(string: props["url"] as? String ?? "")!)
}

/// Operational tiled layer backed by a tiled map service URL.
public final class TiledLayerRef: LayerRef {
  init(url: String) {
    super.init(layer: ArcGISTiledLayer(url: URL(string: url)!))
  }
}

/// Operational map image layer backed by a dynamic map service URL.
public final class MapImageLayerRef: LayerRef {
  init(url: String) {
    super.init(layer: ArcGISMapImageLayer(url: URL(string: url)!))
  }
}

/// Operational 3D scene layer (3D objects / integrated mesh) backed by a scene service URL.
public final class SceneLayerRef: LayerRef {
  private let sceneLayer: ArcGISSceneLayer

  init(url: String) {
    let layer = ArcGISSceneLayer(url: URL(string: url)!)
    sceneLayer = layer
    super.init(layer: layer)
  }

  override func applyProps(_ changed: [String: Any]) {
    super.applyProps(changed)
    // ArcGIS 300.1 turns labels on at load for any scene layer that carries them, so this is the
    // only way back to the pre-300.1 look.
    if let labelsEnabled = changed["labelsEnabled"] as? Bool {
      sceneLayer.labelsAreEnabled = labelsEnabled
    }
    // ArcGIS 300.2 gave scene layers label definitions, as feature layers have.
    if changed.keys.contains("labels") {
      sceneLayer.removeAllLabelDefinitions()
      for case let labelDict as [String: Any] in (changed["labels"] as? [Any] ?? []) {
        sceneLayer.addLabelDefinition(buildLabelDefinition(labelDict))
      }
    }
  }
}

/// Operational vector tiled layer backed by a vector tile service, style or TileJSON URL.
public final class VectorTiledLayerRef: LayerRef {
  private let vectorTiledLayer: ArcGISVectorTiledLayer
  /// The style layers `styleLayers` changed last time, which go back to the style's look when dropped.
  private var editedStyleLayers = Set<String>()

  init(url: String) {
    let layer = ArcGISVectorTiledLayer(url: URL(string: url)!)
    vectorTiledLayer = layer
    super.init(layer: layer)
  }

  override func applyProps(_ changed: [String: Any]) {
    super.applyProps(changed)
    if changed.keys.contains("styleLayers") {
      let edits = changed["styleLayers"] as? [String: Any] ?? [:]
      // The style exists once the layer has loaded; until then there is nothing to edit.
      Task { @MainActor [weak self] in
        guard let self, (try? await self.vectorTiledLayer.load()) != nil else { return }
        self.applyStyleLayers(edits)
      }
    }
  }

  /// ArcGIS 300.2: edits the style's layers by id, in one batch update.
  private func applyStyleLayers(_ edits: [String: Any]) {
    guard let style = vectorTiledLayer.style else { return }
    let byId = Dictionary(style.styleLayers.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    style.beginBatchUpdate()
    // A style layer edited before and no longer listed goes back to the style's own look.
    for id in editedStyleLayers.subtracting(edits.keys) { byId[id]?.reset() }
    for (id, value) in edits {
      guard let styleLayer = byId[id], let edit = value as? [String: Any] else { continue }
      styleLayer.reset()
      if let visible = edit["visible"] as? Bool { styleLayer.layoutProperties.isVisible = visible }
      if edit.keys.contains("filterExpression") {
        if let expression = edit["filterExpression"] as? String {
          if let filter = try? VectorTileStyleLayer.FilterExpression(expression) { styleLayer.filterExpression = filter }
        } else {
          styleLayer.filterExpression = nil
        }
      }
    }
    style.commitBatchUpdate()
    editedStyleLayers = Set(edits.keys)
  }

  /// The layers of the style, in drawing order; loads the layer first.
  func getStyleLayers() async throws -> [[String: Any]] {
    try await vectorTiledLayer.load()
    return (vectorTiledLayer.style?.styleLayers ?? []).map { styleLayer in
      [
        "id": styleLayer.id,
        "type": jsName(styleLayer.type),
        "sourceName": styleLayer.sourceName,
        "sourceLayerName": styleLayer.sourceLayerName,
        "visible": styleLayer.layoutProperties.isVisible,
        "filterExpression": styleLayer.filterExpression?.expression as Any,
        "isModified": styleLayer.isModified,
      ]
    }
  }
}

/// Operational 3D integrated mesh layer backed by a scene service URL.
public final class IntegratedMeshLayerRef: LayerRef {
  init(url: String) {
    super.init(layer: IntegratedMeshLayer(url: URL(string: url)!))
  }
}

/// Operational 3D point cloud layer backed by a scene service URL. `renderer` / `filters` use the
/// point cloud rendering API added in ArcGIS Maps SDK 300.1 (see PointCloudFactory.swift).
public final class PointCloudLayerRef: LayerRef {
  private let pointCloudLayer: PointCloudLayer

  init(url: String) {
    let layer = PointCloudLayer(url: URL(string: url)!)
    pointCloudLayer = layer
    super.init(layer: layer)
  }

  override func applyProps(_ changed: [String: Any]) {
    super.applyProps(changed)
    if let n = changed["altitudeOffset"] as? NSNumber {
      pointCloudLayer.altitudeOffset = n.doubleValue
    }
    // A null/absent renderer clears ours and lets the service-authored one show again.
    if changed.keys.contains("renderer") {
      pointCloudLayer.renderer = pointCloudRenderer(changed["renderer"])
    }
    if changed.keys.contains("filters") {
      pointCloudLayer.removeAllFilters()
      pointCloudLayer.addFilters(pointCloudFilters(changed["filters"]))
    }
  }

  /// Attributes available for rendering/filtering; loads the layer first.
  func getAttributes() async throws -> [[String: Any]] {
    try await pointCloudLayer.load()
    return pointCloudLayer.attributes.map {
      ["name": $0.name, "valueType": $0.valueType.jsName, "valuesPerElement": $0.valuesPerElement]
    }
  }
}

private extension PointCloudAttribute.ValueType {
  /// Lowercase names matching the JS `PointCloudAttribute.valueType` strings.
  var jsName: String {
    switch self {
    case .int8: return "int8"
    case .uint8: return "uint8"
    case .int16: return "int16"
    case .uint16: return "uint16"
    case .int32: return "int32"
    case .uint32: return "uint32"
    case .float32: return "float32"
    case .float64: return "float64"
    @unknown default: return "unknown"
    }
  }
}

/// Operational OGC 3D Tiles layer backed by a 3D Tiles service URL.
public final class Ogc3DTilesLayerRef: LayerRef {
  init(url: String) {
    super.init(layer: OGC3DTilesLayer(url: URL(string: url)!))
  }
}

/// Operational web tiled layer backed by a `{level}/{row}/{col}` URL template.
public final class WebTiledLayerRef: LayerRef {
  init(urlTemplate: String) {
    super.init(layer: WebTiledLayer(urlTemplate: urlTemplate))
  }
}

/// Operational OpenStreetMap tiled layer.
public final class OpenStreetMapLayerRef: LayerRef {
  init() {
    super.init(layer: OpenStreetMapLayer())
  }
}

/// Operational WMS layer (Web Map Service) backed by a service URL + visible layer names.
public final class WmsLayerRef: LayerRef {
  init(url: String, layerNames: [String]) {
    super.init(layer: WMSLayer(url: URL(string: url)!, layerNames: layerNames))
  }
}

/// Operational WMTS layer (Web Map Tile Service) backed by a service URL + layer id.
public final class WmtsLayerRef: LayerRef {
  init(url: String, layerID: String) {
    super.init(layer: WMTSLayer(url: URL(string: url)!, layerID: layerID))
  }
}

/// Operational raster layer from a remote image service or a local raster file.
public final class RasterLayerRef: LayerRef {
  private let rasterLayer: RasterLayer

  init(source: [String: Any], rasterFunction rasterFunctionJSON: String? = nil) {
    let layer = RasterLayer(raster: rasterFromSource(source, rasterFunctionJSON: rasterFunctionJSON))
    rasterLayer = layer
    super.init(layer: layer)
  }

  /// The layer's pyramid overviews once it has loaded. Throws if the layer has no raster at all.
  private func pyramids() async throws -> RasterPyramids? {
    try await rasterLayer.load()
    return rasterLayer.raster?.pyramids
  }

  /// The raster's pyramid overviews, or nil when it has none (ArcGIS 300.1).
  func getPyramidInfo() async throws -> [String: Any]? {
    try await pyramids()?.info.map(serializePyramidInfo)
  }

  /// Builds sidecar `.ovr` overviews and resolves once they are written (ArcGIS 300.1).
  func buildPyramids(_ parameters: [String: Any]?) async throws -> [String: Any] {
    guard let pyramids = try await pyramids() else {
      throw NSError(
        domain: "ExpoArcgis", code: 10,
        userInfo: [NSLocalizedDescriptionKey: "Layer has no raster to build pyramids for"])
    }
    let operation = try pyramids.build(using: buildPyramidsParameters(parameters))
    return serializePyramidInfo(try await operation.result)
  }

  /// Deletes the external `.ovr` overviews (ArcGIS 300.1). Embedded ones cannot be removed.
  func deletePyramids() async throws {
    try await pyramids()?.delete()
  }

  /// Releases the raster's native file handles (ArcGIS 300.1). Call before deleting or replacing
  /// the underlying file; the layer stops drawing afterwards.
  func closeRaster() { rasterLayer.raster?.close() }
}

/// Builds a `Raster` from a JS source dict: `{ type: "imageService", url }` or `{ type: "file", path }`.
/// When `rasterFunctionJSON` is supplied, wraps the base raster in a `RasterFunction` pipeline:
/// `RasterFunction.fromJSON` → wire source raster as first raster argument → `Raster(rasterFunction:)`.
/// Falls back to the plain source raster if parsing fails or no raster argument is found.
func rasterFromSource(_ s: [String: Any], rasterFunctionJSON: String? = nil) -> Raster {
  let base: Raster
  if (s["type"] as? String) == "file", let path = s["path"] as? String {
    base = Raster(fileURL: URL(fileURLWithPath: path))
  } else {
    base = ImageServiceRaster(url: URL(string: s["url"] as? String ?? "")!)
  }
  guard let json = rasterFunctionJSON,
        let data = json.data(using: .utf8),
        let fn = try? RasterFunction.fromJSON(data),
        let args = fn.arguments,
        let firstName = args.rasterNames.first
  else { return base }
  args.setRaster(base, forArgumentNamed: firstName)
  return Raster(rasterFunction: fn)
}

/// Operational KML layer from a remote `.kml`/`.kmz` URL or local file.
public final class KmlLayerRef: LayerRef {
  private let dataset: KMLDataset
  /// Lazily-created controller; held for the lifetime of the ref so play/pause/reset are idempotent.
  private var tourController: KMLTourController?

  init(url: String) {
    let dataset = KMLDataset(url: URL(string: url)!)
    self.dataset = dataset
    super.init(layer: KMLLayer(dataset: dataset))
  }

  /// Loads the KML and returns its node tree (`{ name, visible, type, children? }`, recursing into
  /// container nodes like documents / folders).
  func getNodes() async throws -> [[String: Any]] {
    try await dataset.load()
    return dataset.rootNodes.map { serializeKmlNode($0) }
  }

  /// Returns the existing controller, or creates one attached to the first `KMLTour` found in the
  /// layer's node tree. Returns `nil` if the dataset has no tour.
  private func controller() -> KMLTourController? {
    if let existing = tourController { return existing }
    guard let tour = findFirstTour(in: dataset.rootNodes) else { return nil }
    let ctrl = KMLTourController(tour: tour)
    tourController = ctrl
    return ctrl
  }

  /// Starts or resumes playback of the first KML tour. No-ops if no tour exists.
  func playTour() { controller()?.play() }
  /// Pauses playback of the first KML tour. No-ops if no tour exists.
  func pauseTour() { controller()?.pause() }
  /// Resets playback of the first KML tour to the beginning. No-ops if no tour exists.
  func resetTour() { controller()?.reset() }
}

/// Depth-first search for the first `KMLTour` in a list of KML nodes.
private func findFirstTour(in nodes: [KMLNode]) -> KMLTour? {
  for node in nodes {
    if let tour = node as? KMLTour { return tour }
    if let container = node as? KMLContainer,
       let found = findFirstTour(in: container.childNodes) { return found }
  }
  return nil
}

/// Serializes a KML node, recursing into container nodes (documents / folders).
func serializeKmlNode(_ node: KMLNode) -> [String: Any] {
  var dict: [String: Any] = [
    "name": node.name,
    "visible": node.isVisible,
    "type": String(describing: type(of: node)),
  ]
  if let container = node as? KMLContainer {
    dict["children"] = container.childNodes.map { serializeKmlNode($0) }
  }
  return dict
}

/// Operational WFS layer — a `FeatureLayer` over a `WFSFeatureTable` (Web Feature Service).
public final class WfsLayerRef: LayerRef {
  init(url: String, tableName: String) {
    let table = WFSFeatureTable(url: URL(string: url)!, tableName: tableName)
    table.featureRequestMode = .onInteractionCache
    super.init(layer: FeatureLayer(featureTable: table))
  }
}

/// Operational OGC API - Features layer — a `FeatureLayer` over an `OGCFeatureCollectionTable`.
public final class OgcFeatureLayerRef: LayerRef {
  init(url: String, collectionID: String) {
    let table = OGCFeatureCollectionTable(url: URL(string: url)!, collectionID: collectionID)
    table.featureRequestMode = .onInteractionCache
    super.init(layer: FeatureLayer(featureTable: table))
  }
}

/// Operational annotation layer (map text stored as annotation features) from a feature service URL.
public final class AnnotationLayerRef: LayerRef {
  init(url: String) { super.init(layer: AnnotationLayer(url: URL(string: url)!)) }
}

/// Operational dimension layer (engineering/measurement dimensions) from a feature service URL.
public final class DimensionLayerRef: LayerRef {
  init(url: String) { super.init(layer: DimensionLayer(url: URL(string: url)!)) }
}

/// Operational 3D building scene layer (disciplines + building levels) from a scene service URL.
public final class BuildingSceneLayerRef: LayerRef {
  init(url: String) { super.init(layer: BuildingSceneLayer(url: URL(string: url)!)) }
}

/// Operational oriented imagery layer (photos with position/orientation) from a feature service URL.
public final class OrientedImageryLayerRef: LayerRef {
  /// Image search, sequences and footprints (ArcGIS 300.2).
  let imagery: OrientedImagery

  init(url: String) {
    let layer = OrientedImageryLayer(url: URL(string: url)!)
    imagery = OrientedImagery(layer: layer)
    super.init(layer: layer)
  }
}

/// Operational Gaussian splat layer (ArcGIS 300.2) from a scene service layer URL or a portal item.
/// Its splat budget is shared by every such layer: `GaussianSplatLayer.splatBudgetFactor`.
public final class GaussianSplatLayerRef: LayerRef {
  init(props: [String: Any]) throws {
    if let url = (props["url"] as? String).flatMap(URL.init(string:)) {
      super.init(layer: GaussianSplatLayer(url: url))
    } else if let item = portalItemFromDict(props["portalItem"]) {
      super.init(layer: GaussianSplatLayer(item: item))
    } else {
      throw Exception(name: "InvalidGaussianSplatLayer", description: "<GaussianSplatLayer> needs a url or a portalItem.")
    }
  }
}

/// Operational subtype feature layer (one sublayer per subtype) from a feature service URL.
public final class SubtypeFeatureLayerRef: LayerRef {
  init(url: String) {
    super.init(layer: SubtypeFeatureLayer(featureTable: ServiceFeatureTable(url: URL(string: url)!)))
  }
}

/// Container layer (`GroupLayer`) — holds child layers as a single unit. Acts as a layer host for
/// its declared children (they add themselves to the group instead of the map).
public final class GroupLayerRef: LayerRef {
  private let group: GroupLayer

  init() {
    let group = GroupLayer()
    self.group = group
    super.init(layer: group)
  }

  func addLayer(_ ref: LayerRef) { group.addLayer(ref.layer) }

  func removeLayer(_ ref: LayerRef) { group.removeLayer(ref.layer) }
}

/// In-memory `FeatureCollectionLayer` — a layer built from a client-side schema (`fields`) and
/// `features` (no service). Features become graphics in a `FeatureCollectionTable`.
public final class FeatureCollectionLayerRef: LayerRef {
  private let table: FeatureCollectionTable

  init(props: [String: Any]) {
    let fields = (props["fields"] as? [[String: Any]] ?? []).map(makeFeatureCollectionField)
    let graphics = (props["features"] as? [[String: Any]] ?? []).map { spec -> Graphic in
      let geometry = (spec["geometry"] as? [String: Any]).flatMap(geometryFromDict)
      let graphic = Graphic(geometry: geometry)
      for (key, value) in spec["attributes"] as? [String: Any] ?? [:] {
        graphic.setAttributeValue(sendableValue(value), forKey: key)
      }
      return graphic
    }
    let table = FeatureCollectionTable(geoElements: graphics, fields: fields)
    table.renderer = (props["renderer"] as? [String: Any]).flatMap(buildRenderer)
    self.table = table
    super.init(
      layer: FeatureCollectionLayer(featureCollection: FeatureCollection(featureCollectionTables: [table]))
    )
  }

  override func applyProps(_ changed: [String: Any]) {
    super.applyProps(changed)
    if changed.keys.contains("renderer") {
      table.renderer = (changed["renderer"] as? [String: Any]).flatMap(buildRenderer)
    }
  }
}

private func makeFeatureCollectionField(_ d: [String: Any]) -> ArcGIS.Field {
  let name = d["name"] as? String ?? ""
  return ArcGIS.Field(
    type: featureCollectionFieldType(d["type"] as? String),
    name: name,
    alias: d["alias"] as? String ?? name,
    length: (d["length"] as? NSNumber)?.intValue ?? 255
  )
}

private func featureCollectionFieldType(_ value: String?) -> ArcGIS.FieldType {
  switch value {
  case "int16": return .int16
  case "integer": return .int32
  case "long": return .int64
  case "double": return .float64
  case "date": return .date
  default: return .text
  }
}

/// Operational layer loaded from a local GeoPackage (`.gpkg`) file. Opens the GeoPackage
/// asynchronously, picks the feature table by `tableName` (or the first table when omitted),
/// wraps it in a `FeatureLayer`, and attaches it to the placeholder `GroupLayer` once ready.
public final class GeoPackageLayerRef: LayerRef {
  private let group: GroupLayer
  private let path: String
  private let tableName: String?

  init(path: String, tableName: String?) {
    self.path = path
    self.tableName = tableName
    let group = GroupLayer()
    self.group = group
    super.init(layer: group)
    loadAsync()
  }

  private func loadAsync() {
    Task { [weak self] in
      guard let self else { return }
      let pkg = GeoPackage(fileURL: URL(fileURLWithPath: self.path))
      do {
        try await pkg.load()
      } catch {
        return
      }
      let tables = pkg.featureTables
      guard !tables.isEmpty else { return }
      let table: GeoPackageFeatureTable
      if let name = self.tableName {
        guard let found = tables.first(where: { $0.tableName == name }) else { return }
        table = found
      } else {
        table = tables[0]
      }
      let featureLayer = FeatureLayer(featureTable: table)
      self.group.addLayer(featureLayer)
    }
  }
}
