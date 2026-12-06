-- Routing tiles for shortbread-router (schema v1).
--
-- Input is NOT a raw OSM extract but the annotated PBF written by the
-- shortbread-router preprocessor (packages/osm-graph):
--   * every way is one routing Edge, its OSM ID is the edge ID
--     (original way ID * 1024 + split index), tagged sr:edge=yes,
--     sr:from / sr:to (junction node IDs), sr:kind / sr:link (Shortbread
--     street kind, decided by the preprocessor) and sr:length_dm;
--   * every Junction node is tagged sr:junction=yes plus sr:lon_e7 / sr:lat_e7
--     holding the exact source coordinates.
-- The stock Shortbread basemap (config.json / process.lua) is untouched.
-- Kind values follow the Shortbread "streets" layer.

node_keys = { "sr:junction" }

function node_function()
  if Find("sr:junction") ~= "yes" then return end
  Layer("routing_junctions", false)
  Attribute("lon_e7", Find("sr:lon_e7"))
  Attribute("lat_e7", Find("sr:lat_e7"))
end

function way_function()
  if Find("sr:edge") ~= "yes" then return end
  Layer("routing_edges", false)
  Attribute("from", Find("sr:from"))
  Attribute("to", Find("sr:to"))
  Attribute("kind", Find("sr:kind"))
  if Find("sr:link") == "yes" then AttributeBoolean("link", true) end
  AttributeInteger("length_dm", tonumber(Find("sr:length_dm")) or 0)
end
