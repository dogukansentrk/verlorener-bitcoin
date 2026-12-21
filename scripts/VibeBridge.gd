extends Node

# Bridge to VibeGames.space web SDK (window.VibeGames) with safe desktop fallback.

var _last_submit_ms: int = 0
var _last_submitted_score: int = -1

func is_web() -> bool:
	return OS.has_feature("web")

func submit_score(score_value: int, force: bool = false) -> void:
	var clean_score: int = maxi(0, score_value)
	var now_ms: int = Time.get_ticks_msec()
	if not force and (clean_score <= _last_submitted_score or (now_ms - _last_submit_ms) < 15000):
		return
	_last_submit_ms = now_ms
	_last_submitted_score = clean_score
	if not is_web():
		return
	var js_code: String = (
		"try { if (window.VibeGames && typeof window.VibeGames.submitScore === 'function') { "
		+ "window.VibeGames.submitScore(" + str(clean_score) + "); } } catch(e) {}"
	)
	JavaScriptBridge.eval(js_code)

func show_interstitial() -> void:
	if not is_web():
		return
	JavaScriptBridge.eval(
		"try { if (window.VibeGames && typeof window.VibeGames.showInterstitialAd === 'function') { "
		+ "window.VibeGames.showInterstitialAd(); } } catch(e) {}"
	)
