class_name SimClock
extends RefCounted
## The world's calendar and fixed simulation tick (GDD §3, §41).
## One tick is 0.1 real seconds at 1x speed, which is 3.6 in-game seconds.
## A day is 24,000 ticks (40 real minutes); a season is 4 days; a year is 16 days.

enum Season { SPRING, SUMMER, AUTUMN, WINTER }

const TICK_REAL_SECONDS := 0.1
const GAME_SECONDS_PER_TICK := 3.6
const TICKS_PER_HOUR := 1000
const HOURS_PER_DAY := 24
const TICKS_PER_DAY := TICKS_PER_HOUR * HOURS_PER_DAY
const DAYS_PER_SEASON := 4
const SEASONS_PER_YEAR := 4
const DAYS_PER_YEAR := DAYS_PER_SEASON * SEASONS_PER_YEAR
const TICKS_PER_YEAR := TICKS_PER_DAY * DAYS_PER_YEAR
const SEASON_NAMES := ["Spring", "Summer", "Autumn", "Winter"]

## A new world starts at dawn on day 1 of spring, year 1 (GDD §26).
const START_HOUR := 6

## Ticks since midnight at the start of year 1, day 1.
var tick: int = 0


func _init(start_tick: int = START_HOUR * TICKS_PER_HOUR) -> void:
	tick = start_tick


## Days since the world began, counting from 0.
func day_index() -> int:
	return tick / TICKS_PER_DAY


func year() -> int:
	return day_index() / DAYS_PER_YEAR + 1


## 1 to 16.
func day_of_year() -> int:
	return day_index() % DAYS_PER_YEAR + 1


func season() -> int:
	return (day_index() % DAYS_PER_YEAR) / DAYS_PER_SEASON


func season_name() -> String:
	return SEASON_NAMES[season()]


## 1 to 4.
func day_of_season() -> int:
	return day_index() % DAYS_PER_SEASON + 1


func tick_of_day() -> int:
	return tick % TICKS_PER_DAY


func hour() -> int:
	return tick_of_day() / TICKS_PER_HOUR


func minute() -> int:
	return (tick % TICKS_PER_HOUR) * 60 / TICKS_PER_HOUR


## Hours since midnight as a decimal, e.g. 6.5 at 06:30.
func hour_of_day() -> float:
	return float(tick_of_day()) / TICKS_PER_HOUR


func time_string() -> String:
	return "%02d:%02d" % [hour(), minute()]


func date_string() -> String:
	return date_string_for_day(day_index())


func ticks_until_next_day() -> int:
	return TICKS_PER_DAY - tick_of_day()


static func date_string_for_day(day: int) -> String:
	var season_index := (day % DAYS_PER_YEAR) / DAYS_PER_SEASON
	return "Year %d, %s day %d" % [day / DAYS_PER_YEAR + 1, SEASON_NAMES[season_index], day % DAYS_PER_SEASON + 1]


static func hours_to_ticks(hours: float) -> int:
	return roundi(hours * TICKS_PER_HOUR)


func get_state() -> Dictionary:
	return {"tick": tick}


func set_state(state: Dictionary) -> void:
	tick = int(state["tick"])
