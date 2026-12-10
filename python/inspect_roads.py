import fiona

file_path = "data/dataraw/data/dataraw/GRID3_COD_roads_v1_0_8539984514024829388.gpkg"
layers = fiona.listlayers(file_path)

print("Available layers: ")
for layer in layers:
    print(layer)

    with fiona.open(file_path, layer=layers[0]) as src:
        print("\nsource crs:", src.crs)
        print("Total records:", len(src))
        print("\ncolumns:")

        for name, field_type in src.schema["properties"].itmems():
            print(name, field_type)