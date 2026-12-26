## Shared 1920x1080 seat / table geometry for the Lobby seat preview and the
## Game table (Heart hub): opponent ring on the top arc per player count, hub
## fixed at the table centre, own dock bottom-left, hand bottom-centre.
extends RefCounted

const SEAT_POS := {
	2: [Vector2(960, 190)],
	3: [Vector2(340, 250), Vector2(1580, 250)],
	4: [Vector2(280, 290), Vector2(960, 170), Vector2(1630, 290)],
}
const SELF_POS := Vector2(140, 958)
const SELF_DISCARD := Vector2(345, 992)
const HAND_ANCHOR := Vector2(960, 930)
const HAND_CENTER := Vector2(960, 868)
const DECK_POS := Vector2(960, 486)
const BURNED_POS := Vector2(1094, 512)
const FACE_UP_POS := [Vector2(878, 498), Vector2(828, 498), Vector2(778, 498)]
const CENTER := Vector2(960, 486)
const SEAT_R := 46.0
