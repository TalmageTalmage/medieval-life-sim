class_name Weather
extends RefCounted
## The weather and the sky (GDD §4, §38). WeatherSystem draws each day's weather at
## midnight from its own random stream; everything else only asks questions of it.
##
##   Daylight: spring 12 h, summer 15 h, autumn 12 h, winter 9 h, centred on noon. The
##     first hour of daylight is dawn and the last is dusk.
##   Sky light (0-1): day 1.0, overcast (rain) 0.7, dawn and dusk 0.5, a moonlit night
##     0.25, a moonless one 0.1. Rain clouds hide the moon.
##   Temperature: each season has a day and a night temperature; it is coldest at
##     05:00 and warmest at 15:00. Below 0 °C there is frost.
##   Rain: a rainy day has one spell of rain, 3-10 hours long. Summer days can bring a
##     storm instead: rain with 0-2 lightning strikes (fires come in step 6e).
##   Dry spell: the third rainless day in a row and every one after it.
##   Wind: a direction and a strength (0-1), drawn each day, for fire (step 6e).
##   Moon: each night is moonlit or moonless.
##   Dev drought (the console's `drought`): until drought_until, each day's weather is drawn
##     as usual and then has its rain taken away, so wind and moon go on as they would have.

const DAYLIGHT_HOURS := [12.0, 15.0, 12.0, 9.0]
const DAY_TEMP_C := [12.0, 22.0, 12.0, 0.0]
const NIGHT_TEMP_C := [4.0, 12.0, 4.0, -6.0]
const COLDEST_HOUR := 5.0
const WARMEST_HOUR := 15.0
const FROST_BELOW_C := 0.0

## Chance that a day brings rain, by season. Not in the GDD yet: starting values.
const RAIN_CHANCE := [0.35, 0.2, 0.4, 0.3]
## Chance a summer day brings a storm (GDD §39). A storm day rains as well.
const STORM_CHANCE := [0.0, 0.1, 0.0, 0.0]
const MAX_STRIKES := 2
const RAIN_HOURS_MIN := 3
const RAIN_HOURS_MAX := 10
const MOONLIT_CHANCE := 0.5
const DRY_SPELL_DAYS := 3

const SKY_DAY := 1.0
const SKY_OVERCAST := 0.7
const SKY_DUSK := 0.5
const SKY_MOONLIT := 0.25
const SKY_MOONLESS := 0.1

## Walking on dirt (roads, fields, yards) in the rain is 10% slower.
const RAIN_DIRT_COST := 1.1

## The direction the wind blows from, clockwise from north (map north is up, -y).
const WIND_NAMES := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
const WIND_FROM := [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
	Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]

## The day this weather is for (-1 before the first draw).
var day: int = -1
## Today's rain, as ticks since the world began: it rains from rain_from until
## rain_until (both 0 on a dry day).
var rain_from: int = 0
var rain_until: int = 0
var storm: bool = false
## Ticks of today's lightning strikes.
var strikes: Array[int] = []
## Index into WIND_NAMES: where the wind comes from.
var wind_from: int = 6
var wind_strength: float = 0.0
## Tonight is the night that starts at today's sunset; last night ends at today's sunrise.
var moonlit_tonight: bool = false
var moonlit_last_night: bool = false
## Rainless days in a row, today included (0 on a rainy day).
var dry_days: int = 0
## Days before this one have no rain (a dev drought; 0 = none).
var drought_until: int = 0


# --- The calendar -------------------------------------------------------------------

static func season_of_tick(tick: int) -> int:
	return ((tick / SimClock.TICKS_PER_DAY) % SimClock.DAYS_PER_YEAR) / SimClock.DAYS_PER_SEASON


static func daylight_hours(season: int) -> float:
	return DAYLIGHT_HOURS[season]


static func sunrise(season: int) -> float:
	return 12.0 - daylight_hours(season) / 2.0


static func sunset(season: int) -> float:
	return 12.0 + daylight_hours(season) / 2.0


static func is_daylight(season: int, hour: float) -> bool:
	return hour >= sunrise(season) and hour < sunset(season)


## Temperature in °C at an hour of a day in a season: the night temperature at 05:00,
## the day temperature at 15:00, and a smooth curve between.
static func temperature_at(season: int, hour: float) -> float:
	var cold: float = NIGHT_TEMP_C[season]
	var warm: float = DAY_TEMP_C[season]
	var h := fposmod(hour - COLDEST_HOUR, 24.0)
	var rising := WARMEST_HOUR - COLDEST_HOUR
	var f := 0.0
	if h <= rising:
		f = 0.5 - 0.5 * cos(PI * h / rising)
	else:
		f = 0.5 + 0.5 * cos(PI * (h - rising) / (24.0 - rising))
	return cold + (warm - cold) * f


# --- Questions about now (the tick given is within the day drawn) ---------------------------

func is_raining(tick: int) -> bool:
	return tick >= rain_from and tick < rain_until


func rains_today() -> bool:
	return rain_until > rain_from


func is_dry_spell() -> bool:
	return dry_days >= DRY_SPELL_DAYS


func temperature(tick: int) -> float:
	return temperature_at(season_of_tick(tick), _hour(tick))


func is_frost(tick: int) -> bool:
	return temperature(tick) < FROST_BELOW_C


## Light from the sky alone, 0-1 (light sources add to it in step 6c).
func sky_light(tick: int) -> float:
	var season := season_of_tick(tick)
	var hour := _hour(tick)
	var raining := is_raining(tick)
	if is_daylight(season, hour):
		var level := SKY_DAY
		if hour < sunrise(season) + 1.0 or hour >= sunset(season) - 1.0:
			level = SKY_DUSK
		return minf(level, SKY_OVERCAST) if raining else level
	var moonlit := moonlit_last_night if hour < 12.0 else moonlit_tonight
	return SKY_MOONLIT if moonlit and not raining else SKY_MOONLESS


## "dawn", "day", "dusk" or "night".
func part_of_day(tick: int) -> String:
	var season := season_of_tick(tick)
	var hour := _hour(tick)
	if not is_daylight(season, hour):
		return "night"
	if hour < sunrise(season) + 1.0:
		return "dawn"
	if hour >= sunset(season) - 1.0:
		return "dusk"
	return "day"


## Where the wind blows toward, one tile step (for fire spread).
func wind_toward() -> Vector2i:
	return -WIND_FROM[wind_from]


func wind_name() -> String:
	return WIND_NAMES[wind_from]


## "rain" (or "snow" below freezing) or "storm" while it falls, else "dry".
func precipitation(tick: int) -> String:
	if not is_raining(tick):
		return "dry"
	if storm:
		return "storm"
	return "snow" if temperature(tick) < FROST_BELOW_C else "rain"


## One line for the HUD and the headless sim.
func describe(tick: int) -> String:
	var parts := PackedStringArray()
	parts.append("%.0f °C" % temperature(tick))
	var start := SimClock.TICKS_PER_DAY * (tick / SimClock.TICKS_PER_DAY)
	if rains_today():
		var what := "storm" if storm else ("snow" if temperature(rain_from) < FROST_BELOW_C else "rain")
		parts.append("%s %02d:00-%02d:00%s" % [what, (rain_from - start) / SimClock.TICKS_PER_HOUR,
			(rain_until - start) / SimClock.TICKS_PER_HOUR, " (now)" if is_raining(tick) else ""])
	else:
		parts.append("dry day %d%s" % [dry_days, " (dry spell)" if is_dry_spell() else ""])
	if day < drought_until:
		parts.append("dev drought: no rain before day %d" % (drought_until + 1))
	if not strikes.is_empty():
		parts.append("%d lightning" % strikes.size())
	parts.append("wind %s %.1f" % [wind_name(), wind_strength])
	parts.append("%s, sky light %.2f" % [part_of_day(tick), sky_light(tick)])
	if part_of_day(tick) == "night":
		var moonlit := moonlit_last_night if _hour(tick) < 12.0 else moonlit_tonight
		parts.append("moonlit" if moonlit else "moonless")
	return ", ".join(parts)


# --- Drawing a day ------------------------------------------------------------------

## A dev drought from now for `days` days (today's included): any rain left today stops,
## and the dry spell starts at once. 0 days ends a drought from tomorrow.
func start_drought(tick: int, days: int) -> void:
	var today := tick / SimClock.TICKS_PER_DAY
	drought_until = today + days if days > 0 else 0
	if days <= 0:
		return
	if rain_until > tick:
		rain_until = maxi(rain_from, tick)
		if rain_from >= rain_until:
			rain_from = 0
			rain_until = 0
	storm = storm and rain_until > 0
	var kept: Array[int] = []
	for t in strikes:
		if t < tick:
			kept.append(t)
	strikes = kept
	dry_days = maxi(dry_days, DRY_SPELL_DAYS)


## Draws the weather for the day `day_index` from `rng` (WeatherSystem's stream).
func draw_day(day_index: int, rng: RandomNumberGenerator) -> void:
	var season := (day_index % SimClock.DAYS_PER_YEAR) / SimClock.DAYS_PER_SEASON
	var start := day_index * SimClock.TICKS_PER_DAY
	storm = rng.randf() < float(STORM_CHANCE[season])
	var rains := storm or rng.randf() < float(RAIN_CHANCE[season])
	rain_from = 0
	rain_until = 0
	strikes = []
	if rains:
		var hours := rng.randi_range(RAIN_HOURS_MIN, RAIN_HOURS_MAX)
		rain_from = start + rng.randi_range(0, SimClock.HOURS_PER_DAY - hours) * SimClock.TICKS_PER_HOUR
		rain_until = rain_from + hours * SimClock.TICKS_PER_HOUR
		if storm:
			for i in rng.randi_range(0, MAX_STRIKES):
				strikes.append(rng.randi_range(rain_from, rain_until - 1))
			strikes.sort()
	if day_index < drought_until:
		rains = false
		storm = false
		rain_from = 0
		rain_until = 0
		strikes = []
	dry_days = 0 if rains else dry_days + 1
	wind_from = rng.randi_range(0, WIND_NAMES.size() - 1)
	wind_strength = rng.randf()
	moonlit_last_night = moonlit_tonight
	moonlit_tonight = rng.randf() < MOONLIT_CHANCE
	day = day_index


static func _hour(tick: int) -> float:
	return float(tick % SimClock.TICKS_PER_DAY) / SimClock.TICKS_PER_HOUR


func get_state() -> Dictionary:
	return {"day": day, "rain_from": rain_from, "rain_until": rain_until, "storm": storm, "strikes": strikes,
		"wind_from": wind_from, "wind_strength": wind_strength, "moonlit_tonight": moonlit_tonight,
		"moonlit_last_night": moonlit_last_night, "dry_days": dry_days, "drought_until": drought_until}


func set_state(state: Dictionary) -> void:
	day = int(state["day"])
	rain_from = int(state["rain_from"])
	rain_until = int(state["rain_until"])
	storm = bool(state["storm"])
	strikes = []
	for t in state["strikes"]:
		strikes.append(int(t))
	wind_from = int(state["wind_from"])
	wind_strength = float(state["wind_strength"])
	moonlit_tonight = bool(state["moonlit_tonight"])
	moonlit_last_night = bool(state["moonlit_last_night"])
	dry_days = int(state["dry_days"])
	drought_until = int(state.get("drought_until", 0))
