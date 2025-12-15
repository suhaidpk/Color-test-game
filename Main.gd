extends Node2D

# -----------------------------------
# CONFIG / GAME DATA
# -----------------------------------
const GAME_LENGTH := 60.0
const BASE_POINTS := 100
const WRONG_PENALTY := 50
const MAX_DOTS := 5

const MAX_SCORES := 5
const SAVE_PATH := "user://leaderboard.json"

var color_names := ["Red","Black","Yellow","Blue"]
var color_values := {
	"Red": Color(1,0,0),
	"Black": Color(0,0,0),
	"Yellow": Color(1.0, 0.871, 0.129, 1.0),
	"Blue": Color(0.0, 0.467, 1.0, 1.0)
}

# runtime state
var score : int = 0
var combo : int = 1
var time_left : float = GAME_LENGTH
var leaderboard : Array = []

# cache current round info (avoid meta on nodes)
var current_top_text := ""
var current_bottom_color_name := ""

# -----------------------------------
# UI REFERENCES (update paths if your nodes differ)
# -----------------------------------
@onready var ui_root            = $UI
@onready var game_ui            = $UI/GameUI
@onready var pause_panel        = $UI/PausePanel
@onready var leaderboard_panel  = $UI/LeaderboardPanel
@onready var final_panel        = $UI/FinalScorePanel

@onready var label1             = $UI/GameUI/CenterArea/VBoxContainer/Box1/Label1
@onready var label2             = $UI/GameUI/CenterArea/VBoxContainer/Box2/Label2
@onready var timer_label        = $UI/GameUI/TimerLabel
@onready var score_label        = $UI/GameUI/ScoreLabel
@onready var pause_button       = $UI/GameUI/PauseButton
@onready var yes_button         = $UI/GameUI/ButtonRow/YesButton
@onready var no_button          = $UI/GameUI/ButtonRow/NoButton

@onready var combo_dots_label   = $UI/GameUI/ComboPanel/HBoxContainer/ComboDotsLabel
@onready var combo_count_label  = $UI/GameUI/ComboPanel/HBoxContainer/ComboCountsLabel

# Pause panel buttons
@onready var resume_button      = $UI/PausePanel/ResumeButton
@onready var restart_button     = $UI/PausePanel/RestartButton
@onready var leaderboard_button = $UI/PausePanel/LeaderboardButton
@onready var quit_button        = $UI/PausePanel/QuitButton

# Leaderboard panel
@onready var lb_label           = $UI/LeaderboardPanel/LeaderboardLabel
@onready var lb_close_button    = $UI/LeaderboardPanel/CloseLeaderboardButton

# Final panel UI
@onready var final_label        = $UI/FinalScorePanel/FinalScoreLabel
@onready var final_ok_button    = $UI/FinalScorePanel/OkButton


# -----------------------------------
# READY
# -----------------------------------
func _ready():
	randomize()
	# load saved leaderboard
	_load_leaderboard()

	# initial visuals/state
	_reset_game_state()
	_update_score_ui()
	_update_combo_ui()
	new_round()

	# connect gameplay buttons (these should exist)
	yes_button.pressed.connect(_on_yes_pressed)
	no_button.pressed.connect(_on_no_pressed)
	pause_button.pressed.connect(_on_pause_pressed)

	# connect pause menu buttons
	resume_button.pressed.connect(_on_resume_button_pressed)
	restart_button.pressed.connect(_on_restart_button_pressed)
	leaderboard_button.pressed.connect(_on_leaderboard_button_pressed)
	quit_button.pressed.connect(_on_quit_button_pressed)

	# connect leaderboard close
	lb_close_button.pressed.connect(_on_close_leaderboard_pressed)

	# final score OK
	final_ok_button.pressed.connect(_on_final_ok_pressed)

	# Ensure pause-panel UI remains interactive while the tree is paused
	# (set process_mode to ALWAYS for pause/leaderboard/final panel and pause_button)
	pause_button.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	leaderboard_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	final_panel.process_mode = Node.PROCESS_MODE_ALWAYS

	# ensure the child buttons of those panels also are processed while paused
	for node in [resume_button, restart_button, leaderboard_button, quit_button, lb_close_button, final_ok_button]:
		if node:
			node.process_mode = Node.PROCESS_MODE_ALWAYS

	# hide panels initially
	pause_panel.visible = false
	leaderboard_panel.visible = false
	final_panel.visible = false


# -----------------------------------
# PROCESS (timer)
# -----------------------------------
func _process(delta: float) -> void:
	if time_left > 0.0 and not get_tree().paused:
		time_left -= delta
		if time_left < 0.0:
			time_left = 0.0
		timer_label.text = str(int(time_left))
		if time_left <= 0.0:
			_end_game()





# -----------------------------------
# ROUND / RANDOMIZATION
# -----------------------------------
func new_round() -> void:
	# top text (word)
	current_top_text = color_names[randi() % color_names.size()]
	label1.text = current_top_text
	# optionally give label1 a random color for visual confusion:
	var top_color = color_values[color_names[randi() % color_names.size()]]
	label1.add_theme_color_override("font_color", top_color)

	# bottom text and bottom text color
	var bottom_text = color_names[randi() % color_names.size()]
	var make_match := randf() < 0.6  # 60% chance correct

	var bottom_color_name := ""
	if make_match:
		bottom_color_name = current_top_text
	else:
		# pick a different color
		var choices := color_names.duplicate()
		choices.erase(current_top_text)
		bottom_color_name = choices[randi() % choices.size()]

	var bottom_color = color_values[bottom_color_name]

	label2.text = bottom_text
	label2.add_theme_color_override("font_color", bottom_color)

	# store bottom color name for fast checking
	current_bottom_color_name = bottom_color_name


# -----------------------------------
# INPUT HANDLERS (YES / NO)
# -----------------------------------
func _on_yes_pressed():
	_check_answer(true)

func _on_no_pressed():
	_check_answer(false)


func _check_answer(user_said_yes: bool) -> void:
	if time_left <= 0.0 or get_tree().paused:
		return
	
	var btn = yes_button if user_said_yes else no_button
	var is_match := (current_top_text == current_bottom_color_name)

	if is_match == user_said_yes:
		# Correct
		score += combo * BASE_POINTS
		combo += 1
		glow_button(btn, Color(0, 1, 0)) # green glow
	else:
		# Wrong
		score = max(score - WRONG_PENALTY, 0)
		combo = 1
		glow_button(btn, Color(1, 0, 0)) # red glow

	_update_score_ui()
	_update_combo_ui()
	new_round()



# -----------------------------------
# UI UPDATES
# -----------------------------------
func _update_score_ui() -> void:
	if score_label:
		score_label.text = " SCORE:   " + (str(score))

func _update_combo_ui() -> void:
	if combo_count_label:
		combo_count_label.text = "x" + str(combo)

	# dots
	if combo_dots_label:
		var filled = clamp(combo - 1, 0, MAX_DOTS)
		var s := ""
		for i in range(MAX_DOTS):
			if i < filled:
				s += "● "
			else:
				s += "○ "
		combo_dots_label.text = s.strip_edges()


# -----------------------------------
# PAUSE / RESUME / RESTART / QUIT / LEADERBOARD
# -----------------------------------
func _on_pause_pressed():
	# keep single entry point if user used pause button or key
	if not get_tree().paused:
		_pause_game()
	else:
		_resume_game()

# exposed to connect
func _on_pause_button_pressed():
	_on_pause_pressed()

func _pause_game() -> void:
	# Pause game logic and hide gameplay UI, show pause menu
	get_tree().paused = true
	game_ui.visible = false
	pause_panel.visible = true
	leaderboard_panel.visible = false
	final_panel.visible = false
	# change the pause button text to indicate paused state
	pause_button.text = "||"

func _resume_game() -> void:
	# resume helper (keeps panels hidden as needed)
	get_tree().paused = false
	game_ui.visible = true
	pause_panel.visible = false
	# ensure leaderboard/final are hidden on resume
	leaderboard_panel.visible = false
	final_panel.visible = false
	pause_button.text = "||"

# connected signals (button presses)
func _on_resume_button_pressed():
	_resume_game()

func _on_restart_button_pressed():
	# restart: unpause and reload scene
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_leaderboard_button_pressed():
	# Hide pause panel fully so nothing shows behind
	pause_panel.visible = false
	game_ui.visible = false
	final_panel.visible = false

	leaderboard_panel.visible = true
	_update_leaderboard_label()

func _on_quit_button_pressed():
	get_tree().quit()

func _on_close_leaderboard_pressed():
	leaderboard_panel.visible = false
	pause_panel.visible = true   # Show pause panel again


# Final panel OK pressed
func _on_final_ok_pressed():
	# here we restart for convenience; you can change to go to main menu if you have one
	get_tree().reload_current_scene()


# -----------------------------------
# GAME END / FINAL SCORE
# -----------------------------------
func _end_game() -> void:
	# Called when timer hits zero
	time_left = 0.0
	_update_score_ui()
	_update_combo_ui()
	# stop input and show final panel
	get_tree().paused = true
	game_ui.visible = false
	pause_panel.visible = false
	leaderboard_panel.visible = false

	# show final score
	final_label.text = "TIME'S UP\nFinal Score: " + str(score)
	final_panel.visible = true
	# save score to leaderboard
	_save_score(score)


# -----------------------------------
# LEADERBOARD SAVE/LOAD
# -----------------------------------
func _load_leaderboard() -> void:
	leaderboard = []
	if FileAccess.file_exists(SAVE_PATH):
		var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f:
			var data = f.get_as_text()
			f.close()
			var parsed = JSON.parse_string(data)
			if typeof(parsed) == TYPE_ARRAY:
				leaderboard = parsed.duplicate()
			# else keep empty

func _save_score(new_score: int) -> void:
	leaderboard.append(new_score)
	leaderboard.sort()
	leaderboard.reverse() # highest first
	if leaderboard.size() > MAX_SCORES:
		leaderboard = leaderboard.slice(0, MAX_SCORES)
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(leaderboard))
		f.close()

func _update_leaderboard_label() -> void:
	var text := "[center][b][font_size=30]TOP SCORES\n\n"
	for i in range(leaderboard.size()):
		text += str(i + 1) + ". " + str(leaderboard[i]) + "\n\n"
	text += "[/font_size][/b][/center]"
	
	lb_label.text = text

# -----------------------------------
# UTIL
# -----------------------------------
func _reset_game_state() -> void:
	score = 0
	combo = 1
	time_left = GAME_LENGTH
	game_ui.visible = true
	pause_panel.visible = false
	leaderboard_panel.visible = false
	final_panel.visible = false
func glow_button(button: Button, color: Color):
	var tween = get_tree().create_tween()
	tween.tween_property(button, "modulate", color, 0.1)
	tween.tween_property(button, "modulate", Color.WHITE, 0.2)
