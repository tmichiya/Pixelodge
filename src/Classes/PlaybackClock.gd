class_name PlaybackClock
extends RefCounted
## Makes sure that a [Timer] that is started for every frame of an animation is not too slow.
##
## Timers can only time out when the application is drawn, which is usually a bit too late.
## Without this, the delays of all frames would add up, for example to 15 instead of 20 FPS.

## If a frame is later than this, the application was stuck. The missing time is not caught up.
const LONGEST_DELAY := 0.25
const SHORTEST_TIME := 0.001

var _end := 0  ## When the current frame should end, in microseconds.


## Has to be called after [param timer] was started for the first frame.
func begin(timer: Timer) -> void:
	_end = Time.get_ticks_usec() + int(timer.time_left * 1_000_000)


## Has to be called after [param timer] was started again when it timed out.
func proceed(timer: Timer) -> void:
	var now := Time.get_ticks_usec()
	if now - _end > LONGEST_DELAY * 1_000_000:
		_end = now
	_end += int(timer.wait_time * 1_000_000)
	timer.start(maxf((_end - now) / 1_000_000.0, SHORTEST_TIME))
