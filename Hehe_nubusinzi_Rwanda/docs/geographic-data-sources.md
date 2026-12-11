# Rwanda District Geographic Data Sources

## Selected dataset

The project uses the simplified geoBoundaries Rwanda ADM2 GeoJSON for offline rendering:

`frontend/src/assets/rwanda-districts.json`

Although the source file is JSON, its content is a GeoJSON `FeatureCollection` so Vite can bundle it as a local JSON module without adding a mapping framework or external tile dependency.

- Provider: geoBoundaries, sourced from Open Data Rwanda.
- Metadata URL: https://www.geoboundaries.org/api/current/gbOpen/RWA/ADM2/
- Exact download URL: https://www.geoboundaries.org/data/snapshots/1c423398df24ddf6e730b116567d2181c9782778d0459c3f3b76ca2f9f12b6bc/gbOpen/RWA/ADM2/geoBoundaries-RWA-ADM2_simplified.geojson
- Boundary type: ADM2 district boundaries.
- Boundary reference year: 2012, according to the provider metadata.
- Source data update date: 2023-01-19, according to the provider metadata.
- License: Creative Commons Attribution 4.0 International (CC BY 4.0).
- Attribution: geoBoundaries / Open Data Rwanda; retain the provider attribution and license link when redistributing.
- Retrieval date: 2026-12-10.
- Original downloaded size: 288,454 bytes.
- Local bundled size: 288,454 bytes.
- Simplification: the provider's simplifiedGeometryGeoJSON was used; no additional simplification was applied.
- Coordinate reference system: CRS84/WGS84 longitude-latitude coordinates.

## Verification

The local file was checked before integration:

- 30 features.
- 30 unique district names.
- All expected districts matched with no missing or unexpected names.
- All geometries are Polygon features.
- 6,658 coordinate points were inspected recursively.
- Longitude range: approximately 28.8618 to 30.8997.
- Latitude range: approximately -2.8401 to -1.0472.
- No geographic statistics are embedded in the file.

The expected district names were matched explicitly by normalized district name, not by array position. Runtime statistics are joined from authorized application responses.

## Other sources investigated

The NISR 2022 service was inspected at:

https://gis-server.statistics.gov.rw/server/rest/services/Hosted/District_Boundary_2022/FeatureServer/0?f=pjson

Its metadata describes 30 districts, WGS 1984 decimal-degree geometry, district and province identifiers, and GeoJSON export support. The service metadata did not provide a sufficiently clear redistribution license for bundling the response directly, so it was not selected as the local asset.

Rwanda GeoData was also reviewed:

https://geodata.rw/server/rest/services/basemap/District_boundary/FeatureServer/0

It provides a district boundary service and GeoJSON support, but its redistribution terms were not sufficiently explicit in the reviewed metadata. It was not bundled.

## Implementation and privacy boundary

`frontend/src/RwandaDistrictMap.jsx` renders the local geographic polygons as responsive SVG paths. It does not use external tiles, paid APIs or API keys. District statistics are joined at runtime from authenticated API responses. Therefore, the GeoJSON is safe to keep offline and does not expose respondent records or national statistics to unauthorized users. OFFICER users retain the existing demographic endpoint denial and do not receive the map's national demographic data.
