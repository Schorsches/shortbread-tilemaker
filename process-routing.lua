-- Routing tiles for shortbread-router (schema v7).
--
-- Input is NOT a raw OSM extract but the annotated PBF written by the
-- shortbread-router preprocessor (packages/osm-graph):
--   * every way is one routing Edge, tagged sr:edge=yes and sr:id (the
--     stable edge ID "<source way ID>:<split index>"),
--     sr:from / sr:to (junction node IDs), sr:kind / sr:link (Shortbread
--     street kind, decided by the preprocessor), sr:length_dm and the
--     Policy IDs sr:<mode>_fw / sr:<mode>_bw (mode car, bike or foot;
--     absent means 0, no access);
--   * every Junction node is tagged sr:junction=yes and sr:id (its OSM node
--     ID), plus sr:blocked_<mode>=yes for each Mode a barrier there stops; its
--     point geometry gives its position;
--   * every Turn restriction is a node at its first via Junction, tagged
--     sr:turn=yes, sr:id, sr:kind (no / only), sr:modes, sr:edges and
--     sr:junctions (comma-separated lists, see routing-tiles schema.ts).
-- Object IDs in that PBF are dense build-local numbers (tilemaker cannot hold
-- full-size OSM IDs), so stable IDs travel as attributes, never as MVT feature
-- IDs. tilemaker writes 32-bit integers only, so an ID is split into two words:
-- the low 31 bits under its name and the rest under <name>_hi, omitted when 0.
-- The stock Shortbread basemap (config.json / process.lua) is untouched.
-- Kind values follow the Shortbread "streets" layer.

node_keys = { "sr:junction", "sr:turn" }

-- Policy ID attributes, schema v2 (see packages/routing-tiles schema.ts).
ACCESS_KEYS = { "car_fw", "car_bw", "bike_fw", "bike_bw", "foot_fw", "foot_bw" }

-- Barrier attributes on Junctions, schema v3.
BLOCKED_KEYS = { "blocked_car", "blocked_bike", "blocked_foot" }

WORD = 2147483648

-- An integer ID held in a decimal string, as two integer attributes.
function IdAttribute(name, value)
  local id = tonumber(value)
  local high = math.floor(id / WORD)
  AttributeInteger(name, id - high * WORD)
  if high ~= 0 then AttributeInteger(name .. "_hi", high) end
end

function node_function()
  if Find("sr:turn") == "yes" then
    Layer("routing_turns", false)
    for _, key in ipairs({ "id", "kind", "modes", "edges", "junctions" }) do
      Attribute(key, Find("sr:" .. key))
    end
    return
  end
  if Find("sr:junction") ~= "yes" then return end
  Layer("routing_junctions", false)
  IdAttribute("id", Find("sr:id"))
  for _, key in ipairs(BLOCKED_KEYS) do
    if Find("sr:" .. key) == "yes" then AttributeBoolean(key, true) end
  end
end

function way_function()
  if Find("sr:edge") ~= "yes" then return end
  -- A line shorter than a tile pixel would be dropped: keep it as a point.
  if Find("sr:point") == "yes" then
    LayerAsCentroid("routing_edges")
  else
    Layer("routing_edges", false)
  end
  local way, split = string.match(Find("sr:id"), "^(-?%d+):(%d+)$")
  IdAttribute("way", way)
  if tonumber(split) ~= 0 then AttributeInteger("split", tonumber(split)) end
  IdAttribute("from", Find("sr:from"))
  IdAttribute("to", Find("sr:to"))
  Attribute("kind", Find("sr:kind"))
  if Find("sr:link") == "yes" then AttributeBoolean("link", true) end
  AttributeInteger("length_dm", tonumber(Find("sr:length_dm")) or 0)
  for _, key in ipairs(ACCESS_KEYS) do
    local id = tonumber(Find("sr:" .. key))
    if id then AttributeInteger(key, id) end
  end
end
