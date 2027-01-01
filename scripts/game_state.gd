[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/lobby.gd" id="1"]

[node name="Lobby" type="Control"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
script = ExtResource("1")

[node name="BG" type="ColorRect" parent="."]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
color = Color(0.06, 0.03, 0.04, 1)

[node name="Panel" type="PanelContainer" parent="."]
layout_mode = 1
anchors_preset = 8
anchor_left = 0.5
anchor_top = 0.5
anchor_right = 0.5
anchor_bottom = 0.5
offset_left = -360.0
offset_top = -290.0
offset_right = 360.0
offset_bottom = 290.0

[node name="VBox" type="VBoxContainer" parent="Panel"]
layout_mode = 2
theme_override_constants/separation = 12

[node name="Title" type="Label" parent="Panel/VBox"]
layout_mode = 2
theme_override_colors/font_color = Color(0.92, 0.22, 0.26, 1)
theme_override_font_sizes/font_size = 34
text = "GRANNY-CH-2  (LAN)"
horizontal_alignment = 1

[node name="Sub" type="Label" parent="Panel/VBox"]
layout_mode = 2
theme_override_colors/font_color = Color(0.75, 0.72, 0.72, 1)
text = "Ad-Free • Zero Login • Wi-Fi / Hotspot Multiplayer"
horizontal_alignment = 1

[node name="NameRow" type="HBoxContainer" parent="Panel/VBox"]
layout_mode = 2

[node name="NameLabel" type="Label" parent="Panel/VBox/NameRow"]
layout_mode = 2
text = "Your Name:  "

[node name="NameInput" type="LineEdit" parent="Panel/VBox/NameRow"]
layout_mode = 2
size_flags_horizontal = 3
placeholder_text = "Enter player name"
max_length = 16

[node name="SettingsRow" type="HBoxContainer" parent="Panel/VBox"]
layout_mode = 2
theme_override_constants/separation = 10

[node name="EnemyOption" type="OptionButton" parent="Panel/VBox/SettingsRow"]
layout_mode = 2
size_flags_horizontal = 3

[node name="DiffOption" type="OptionButton" parent="Panel/VBox/SettingsRow"]
layout_mode = 2
size_flags_horizontal = 3

[node name="ModeRow" type="HBoxContainer" parent="Panel/VBox"]
layout_mode = 2
theme_override_constants/separation = 14

[node name="HostBtn" type="Button" parent="Panel/VBox/ModeRow"]
custom_minimum_size = Vector2(0, 50)
layout_mode = 2
size_flags_horizontal = 3
text = "HOST ROOM"

[node name="JoinBtn" type="Button" parent="Panel/VBox/ModeRow"]
custom_minimum_size = Vector2(0, 50)
layout_mode = 2
size_flags_horizontal = 3
text = "JOIN (SCAN LAN)"

[node name="IpRow" type="HBoxContainer" parent="Panel/VBox"]
layout_mode = 2
theme_override_constants/separation = 8

[node name="IpInput" type="LineEdit" parent="Panel/VBox/IpRow"]
layout_mode = 2
size_flags_horizontal = 3
placeholder_text = "Or type Host IP (e.g. 192.168.43.1)"

[node name="DirectJoinBtn" type="Button" parent="Panel/VBox/IpRow"]
layout_mode = 2
text = "JOIN IP"

[node name="StatusLabel" type="Label" parent="Panel/VBox"]
layout_mode = 2
theme_override_colors/font_color = Color(0.95, 0.8, 0.45, 1)
text = "Enter your name, then tap HOST or JOIN."
horizontal_alignment = 1

[node name="PlayersLabel" type="Label" parent="Panel/VBox"]
layout_mode = 2
text = "Players: (not in a room)"
horizontal_alignment = 1

[node name="RoomsBox" type="VBoxContainer" parent="Panel/VBox"]
layout_mode = 2
theme_override_constants/separation = 6

[node name="StartBtn" type="Button" parent="Panel/VBox"]
custom_minimum_size = Vector2(0, 54)
layout_mode = 2
text = "START MATCH"

[node name="LeaveBtn" type="Button" parent="Panel/VBox"]
custom_minimum_size = Vector2(0, 42)
layout_mode = 2
text = "LEAVE ROOM"
