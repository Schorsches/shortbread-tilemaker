-- Routing tiles for shortbread-router (schema v11).
--
-- Input is NOT a raw OSM extract but the annotated PBF written by the
-- shortbread-router preprocessor (packages/osm-graph):
--   * every way is one routing Edge, tagged sr:edge=yes and sr:id (the
--     stable edge ID "<source way ID>:<split index>"),
--     sr:from / sr:to (junction node IDs), sr:kind / sr:link (Shortbread
--     street kind, decided by the preprocessor), sr:length_dm and the
--     Policy IDs sr:<mode>_fw / sr:<mode>_bw (mode car, bike or foot;
--     absent means 0, no access), sr:main_<mode>=yes for each Mode whose main
--     network it belongs to, plus its source way's street tags under
--     their OSM keys (highway, surface, bicycle, horse, tracktype, tunnel,
--     covered, bridge, service, layer, oneway, area, type) and, if the build asks for
--     names, name and ref; sr:athletics_track=yes marks a leisure=track way. An Edge
--     without any Policy ID is a Matching-only Edge: no Mode may route on it, and it
--     carries streets=false;
--   * every Junction node is tagged sr:junction=yes and sr:id (its OSM node
--     ID), plus sr:blocked_<mode>=yes for each Mode a barrier there stops; its
--     point geometry gives its position;
--   * every Turn restriction is a node at its first via Junction, tagged
--     sr:turn=yes, sr:id, sr:kind (no / only), sr:modes, sr:edges and
--     sr:junctions (comma-separated lists, see routing-tiles schema.ts);
--   * every Matching link is a node at its Junction, tagged sr:match_link=yes,
--     sr:junction_id, sr:edge (ID of a routable Edge) and sr:fraction_e6: a
--     Junction of a Matching-only Edge that lies part way along that routable Edge.
--     Routers skip its layer.
-- Members of the Coarse network (ADR 0008) are tagged sr:coarse=yes and are
-- written again at z11, with car attributes only: its Turn restrictions take
-- their Modes from sr:coarse_modes, and an Edge too short for a z11 line has
-- sr:coarse_point=yes.
-- Object IDs in that PBF are dense build-local numbers (tilemaker cannot hold
-- full-size OSM IDs), so stable IDs travel as attributes, never as MVT feature
-- IDs. tilemaker writes 32-bit integers only, so an ID is split into two words:
-- the low 31 bits under its name and the rest under <name>_hi, omitted when 0.
-- The stock Shortbread basemap (config.json / process.lua) is untouched.
-- Kind values follow the Shortbread "streets" layer, and every Edge carries the
-- attributes and feature order the stock process.lua gives a "streets" feature
-- at z14, so a Shortbread style can draw its streets from these tiles (ADR 0009).
-- StreetAttributes repeats process_streets and setZOrder from process.lua: keep
-- them in step (the region-pack streets test compares the two).

node_keys = { "sr:junction", "sr:turn", "sr:match_link" }

-- Policy ID attributes, schema v2 (see packages/routing-tiles schema.ts).
ACCESS_KEYS = { "car_fw", "car_bw", "bike_fw", "bike_bw", "foot_fw", "foot_bw" }

-- Barrier attributes on Junctions, schema v3.
BLOCKED_KEYS = { "blocked_car", "blocked_bike", "blocked_foot" }

-- Main network attributes on Edges, schema v9.
MAIN_KEYS = { "main_car", "main_bike", "main_foot" }

WORD = 2147483648

-- An integer ID held in a decimal string, as two integer attributes.
function IdAttribute(name, value)
  local id = tonumber(value)
  -- An ID beyond 2^53 would lose precision in the client's doubles.
  if id == nil or id ~= math.floor(id) or math.abs(id) > 9007199254740991 then
    error("routing tiles: " .. name .. " " .. tostring(value) .. " is not an ID")
  end
  local high = math.floor(id / WORD)
  AttributeInteger(name, id - high * WORD)
  if high ~= 0 then AttributeInteger(name .. "_hi", high) end
end

TURN_KEYS = { "id", "kind", "modes", "edges", "junctions" }

function node_function()
  local coarse = Find("sr:coarse") == "yes"
  if Find("sr:turn") == "yes" then
    Layer("routing_turns", false)
    for _, key in ipairs(TURN_KEYS) do Attribute(key, Find("sr:" .. key)) end
    if coarse then
      Layer("coarse_turns", false)
      for _, key in ipairs(TURN_KEYS) do
        if key == "modes" then
          Attribute(key, Find("sr:coarse_modes"))
        else
          Attribute(key, Find("sr:" .. key))
        end
      end
    end
    return
  end
  if Find("sr:match_link") == "yes" then
    Layer("matching_links", false)
    IdAttribute("junction", Find("sr:junction_id"))
    Attribute("edge", Find("sr:edge"))
    AttributeInteger("fraction_e6", tonumber(Find("sr:fraction_e6")))
    return
  end
  if Find("sr:junction") ~= "yes" then return end
  Layer("routing_junctions", false)
  IdAttribute("id", Find("sr:id"))
  for _, key in ipairs(BLOCKED_KEYS) do
    if Find("sr:" .. key) == "yes" then AttributeBoolean(key, true) end
  end
  if coarse then
    Layer("coarse_junctions", false)
    IdAttribute("id", Find("sr:id"))
    if Find("sr:blocked_car") == "yes" then AttributeBoolean("blocked_car", true) end
  end
end

-- As process.lua's toTunnelBool and toBridgeBool.
function IsTunnel(tunnel, covered)
  return tunnel == "yes" or tunnel == "culvert" or tunnel == "building_passage" or covered == "yes"
end

function IsBridge(bridge)
  return bridge == "yes" or bridge == "viaduct" or bridge == "boardwalk" or bridge == "cantilever"
    or bridge == "covered" or bridge == "low_water_crossing" or bridge == "movable" or bridge == "trestle"
end

-- Z order of a street as process.lua's setZOrder gives it. There the bridge and tunnel
-- terms call toBridgeBool and toTunnelBool without arguments, so they never apply.
HIGHWAY_CLASS = {
  motorway = 10, trunk = 9, primary = 8, secondary = 7, tertiary = 6,
  unclassified = 5, residential = 5, road = 5, motorway_link = 5, trunk_link = 5,
  primary_link = 5, secondary_link = 5, tertiary_link = 5, busway = 5, bus_guideway = 5,
  living_street = 4, pedestrian = 4, service = 3,
  footway = 2, bridleway = 2, cycleway = 2, path = 2, track = 2,
  steps = 1, platform = 1,
}

-- The highway values process_streets gives a kind; others get no streets feature.
STREET_HIGHWAYS = {
  motorway = true, motorway_link = true, trunk = true, trunk_link = true, primary = true,
  primary_link = true, secondary = true, secondary_link = true, tertiary = true,
  tertiary_link = true, unclassified = true, residential = true, bus_guideway = true,
  busway = true, living_street = true, pedestrian = true, track = true, service = true,
  footway = true, steps = true, path = true, cycleway = true,
}

-- Whether process.lua writes a streets feature for this way: it skips ways tagged as areas
-- (process.lua's area_yes_multi_boundary) and highways it gives no kind.
function IsStreet()
  local t = Find("type")
  return STREET_HIGHWAYS[Find("highway")] and Find("area") ~= "yes"
    and t ~= "multipolygon" and t ~= "boundary"
end

-- The streets attributes, or streets=false for an Edge the stock basemap draws no street for,
-- so a style drawing its streets from these tiles can leave it out.
function StreetAttributes()
  if not IsStreet() then
    AttributeBoolean("streets", false)
    return
  end
  local oneway = Find("oneway")
  Attribute("surface", Find("surface"))
  Attribute("bicycle", Find("bicycle"))
  Attribute("horse", Find("horse"))
  AttributeBoolean("tunnel", IsTunnel(Find("tunnel"), Find("covered")))
  AttributeBoolean("bridge", IsBridge(Find("bridge")))
  AttributeBoolean("oneway", oneway == "yes" or oneway == "1" or oneway == "true" or oneway == "-1")
  AttributeBoolean("oneway_reverse", oneway == "-1")
  local tracktype = Find("tracktype")
  if tracktype ~= "" then Attribute("tracktype", tracktype) end
  AttributeBoolean("rail", false)
  local service = Find("service")
  if service ~= "" then Attribute("service", service) end
  local layer = tonumber(Find("layer"))
  local z = 0
  if layer ~= nil then z = math.max(-7, math.min(7, layer)) * 14 end
  ZOrder(z + (HIGHWAY_CLASS[Find("highway")] or 0))
  local name = Find("name")
  if name ~= "" then Attribute("name", name) end
  local ref = Find("ref")
  if ref ~= "" then Attribute("ref", ref) end
end

-- Start an Edge feature in a layer; a line shorter than a tile pixel would be
-- dropped, so it is kept as a point.
function EdgeLayer(layer, point)
  if point then LayerAsCentroid(layer) else Layer(layer, false) end
end

-- The topology and cost attributes of an Edge, with the given Policy ID keys.
function EdgeAttributes(accessKeys)
  local way, split = string.match(Find("sr:id"), "^(-?%d+):(%d+)$")
  IdAttribute("way", way)
  if tonumber(split) ~= 0 then AttributeInteger("split", tonumber(split)) end
  IdAttribute("from", Find("sr:from"))
  IdAttribute("to", Find("sr:to"))
  Attribute("kind", Find("sr:kind"))
  AttributeBoolean("link", Find("sr:link") == "yes")
  AttributeInteger("length_dm", tonumber(Find("sr:length_dm")) or 0)
  for _, key in ipairs(accessKeys) do
    local id = tonumber(Find("sr:" .. key))
    if id then AttributeInteger(key, id) end
  end
end

CAR_ACCESS_KEYS = { "car_fw", "car_bw" }

function way_function()
  if Find("sr:edge") ~= "yes" then return end
  EdgeLayer("routing_edges", Find("sr:point") == "yes")
  EdgeAttributes(ACCESS_KEYS)
  for _, key in ipairs(MAIN_KEYS) do
    if Find("sr:" .. key) == "yes" then AttributeBoolean(key, true) end
  end
  if Find("sr:athletics_track") == "yes" then AttributeBoolean("athletics_track", true) end
  StreetAttributes()
  if Find("sr:coarse") == "yes" then
    EdgeLayer("coarse_edges", Find("sr:coarse_point") == "yes")
    EdgeAttributes(CAR_ACCESS_KEYS)
  end
end
