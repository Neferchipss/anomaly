extends Control
## Proof picture for task #1252: the sweep's result table (copied from the 2026-12-11 run in
## kb/research/bot-weakpoint-and-modes.md) next to the test's measured line.

const TEXT := """BOT SWEEP  accuracy 1.0, seeds 1252-1254, 50% vs 20% weakpoint share

Level  Arena                    @50%     @20%     Speed-up  Pistol      Rifle       Volley
1      l1_a1_dry_cistern        18.5 s   20.1 s    7.9%     62 (19%)    57 (17%)   211 (64%)   FAIL speed-up
2      l2_a1_crusher_pit       114.4 s  240.0 s   52.3%     44 (20%)    36 (16%)   139 (63%)   20% share not cleared
3      l3_a1_slanted_bazaar    212.0 s  240.0 s   11.7%     62 (17%)    91 (25%)   212 (58%)   FAIL speed-up
4      l4_a1_checkpoint_rampart 240.0 s 240.0 s    0.0%     75 (24%)    94 (30%)   147 (47%)   FAIL speed-up

Mode share: no mode under 15% of kills in any level.

test_bot_weakpoint_advantage.gd (Level 1 A1, 2 seeds), two runs, same seed:
  50% wp 19.68 s vs 20% wp 44.32 s  (speed-up 55.6%)   PASS
  50% wp 17.24 s vs 20% wp 41.28 s  (speed-up 58.2%)   PASS"""


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var label := Label.new()
	label.text = TEXT
	label.position = Vector2(30, 30)
	label.add_theme_font_size_override("font_size", 17)
	add_child(label)
