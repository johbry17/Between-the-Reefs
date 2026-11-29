library(echor)
meta <- echoWaterGetMeta()
fac_cols <- meta[grepl("FAC_LAT|FAC_LON|REGISTRY|FAC_LONG", meta$ColumnName, ignore.case = TRUE), ]
print(fac_cols)
