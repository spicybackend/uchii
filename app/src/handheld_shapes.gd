class_name HandheldShapes
## The drawings of the handhelds, in a picture as large as Handheld.SIZE. They
## are ours, and only as close as a small drawing needs. Which makers' guides
## they follow is in Handheld. To be drawn by HandheldPicture.

## `body`: the big parts, each with the radius of its corners, clockwise from
## the top left. `keys`: the four this is about. `ways`: the line to each, from
## the side it comes from. `cards`: which are named on which side, from the top.
const LEGION_GO := {
	"body": [[Rect2(92, 10, 396, 246), [10, 10, 10, 10]], [Rect2(0, 0, 96, 270), [46, 8, 12, 54]], [Rect2(484, 0, 96, 270), [8, 46, 54, 12]]],
	"screen": Rect2(108, 24, 364, 218),
	"round": [[Vector2(34, 66), 21], [Vector2(513, 118), 21], [Vector2(542, 44), 8.5], [Vector2(524, 62), 8.5], [Vector2(560, 62), 8.5], [Vector2(542, 80), 8.5]],
	"cross": Rect2(38, 90, 48, 48),
	"soft": [Rect2(492, 150, 58, 56)],
	"keys": {"left": Rect2(58, 17, 28, 16), "menu": Rect2(50, 164, 30, 14), "view": Rect2(50, 196, 30, 14), "right": Rect2(494, 17, 28, 16)},
	"ways": {"left": [Vector2(58, 25)], "menu": [Vector2(50, 171)], "view": [Vector2(50, 203)], "right": [Vector2(522, 25)]},
	"cards": [["left", "menu", "view"], ["right"]],
}
const LEGION_GO_2 := {
	"body": [[Rect2(108, 29, 364, 238), [8, 8, 8, 8]], [Rect2(32, 30, 80, 236), [40, 6, 6, 48]], [Rect2(468, 30, 80, 236), [6, 40, 48, 6]]],
	"screen": Rect2(124, 43, 332, 208),
	"round": [[Vector2(58, 90), 18], [Vector2(495, 134), 18], [Vector2(516, 70), 8], [Vector2(501, 86), 8], [Vector2(531, 86), 8], [Vector2(516, 102), 8]],
	"cross": Rect2(58, 116, 44, 44),
	"soft": [Rect2(474, 164, 42, 42), Rect2(70, 172, 20, 9), Rect2(70, 195, 20, 9)],
	"keys": {"left": Rect2(87, 45, 20, 12), "view": Rect2(87, 63, 20, 12), "right": Rect2(473, 45, 20, 12), "menu": Rect2(473, 63, 20, 12)},
	"ways": {"left": [Vector2(97, 8), Vector2(97, 45)], "view": [Vector2(81, 18), Vector2(81, 69), Vector2(87, 69)], "right": [Vector2(483, 8), Vector2(483, 45)], "menu": [Vector2(500, 18), Vector2(500, 69), Vector2(493, 69)]},
	"cards": [["left", "view"], ["right", "menu"]],
}
const LEGION_GO_S := {
	"body": [[Rect2(22, 34, 536, 232), [70, 70, 96, 96]]],
	"screen": Rect2(136, 50, 308, 198),
	"round": [[Vector2(80, 94), 19], [Vector2(477, 148), 19], [Vector2(504, 77), 8], [Vector2(488, 94), 8], [Vector2(520, 94), 8], [Vector2(504, 111), 8]],
	"cross": Rect2(73, 125, 44, 44),
	"soft": [Rect2(466, 180, 22, 22)],
	"keys": {"left": Rect2(110, 57, 20, 12), "view": Rect2(110, 76, 20, 12), "right": Rect2(450, 57, 20, 12), "menu": Rect2(450, 76, 20, 12)},
	"ways": {"left": [Vector2(120, 8), Vector2(120, 57)], "view": [Vector2(104, 18), Vector2(104, 82), Vector2(110, 82)], "right": [Vector2(460, 8), Vector2(460, 57)], "menu": [Vector2(476, 18), Vector2(476, 82), Vector2(470, 82)]},
	"cards": [["left", "view"], ["right", "menu"]],
}
const ROG_ALLY := {
	"body": [[Rect2(20, 32, 540, 226), [78, 78, 104, 104]]],
	"screen": Rect2(142, 48, 296, 176),
	"round": [[Vector2(66, 78), 20], [Vector2(486, 128), 20], [Vector2(511, 53), 8.5], [Vector2(493, 72), 8.5], [Vector2(529, 72), 8.5], [Vector2(511, 91), 8.5]],
	"cross": Rect2(76, 102, 46, 46),
	"soft": [],
	"keys": {"view": Rect2(114, 61, 20, 12), "left": Rect2(114, 82, 20, 12), "menu": Rect2(446, 61, 20, 12), "right": Rect2(446, 82, 20, 12)},
	"ways": {"view": [Vector2(124, 8), Vector2(124, 61)], "left": [Vector2(100, 18), Vector2(100, 88), Vector2(114, 88)], "menu": [Vector2(456, 8), Vector2(456, 61)], "right": [Vector2(475, 18), Vector2(475, 88), Vector2(466, 88)]},
	"cards": [["view", "left"], ["menu", "right"]],
}
const ROG_XBOX_ALLY := {
	"body": [[Rect2(20, 32, 540, 226), [70, 70, 110, 110]]],
	"screen": Rect2(144, 48, 292, 172),
	"round": [[Vector2(70, 92), 19], [Vector2(472, 126), 19], [Vector2(503, 62), 8.5], [Vector2(486, 80), 8.5], [Vector2(520, 80), 8.5], [Vector2(503, 98), 8.5]],
	"cross": Rect2(90, 108, 44, 44),
	"soft": [Rect2(119, 58, 18, 11)],
	"keys": {"view": Rect2(119, 79, 18, 11), "left": Rect2(92, 63, 17, 17), "menu": Rect2(443, 79, 18, 11), "right": Rect2(443, 58, 18, 11)},
	"ways": {"view": [Vector2(114, 8), Vector2(114, 84), Vector2(119, 84)], "left": [Vector2(100, 18), Vector2(100, 63)], "right": [Vector2(452, 8), Vector2(452, 58)], "menu": [Vector2(469, 18), Vector2(469, 84), Vector2(461, 84)]},
	"cards": [["view", "left"], ["right", "menu"]],
}
## Seen in the makers' drawings on 2 January 2027, see Handheld. The Deck's are
## the same on LCD and OLED, and the four older Claws differ only in size.
const STEAM_DECK := {
	"body": [[Rect2(10, 34, 560, 220), [58, 58, 92, 92]]],
	"screen": Rect2(149, 56, 282, 177),
	"round": [[Vector2(98, 82), 18], [Vector2(482, 82), 18], [Vector2(536, 54), 8.5], [Vector2(519, 71), 8.5], [Vector2(553, 71), 8.5], [Vector2(536, 88), 8.5]],
	"cross": Rect2(24, 51, 42, 42),
	"soft": [Rect2(62, 112, 60, 60), Rect2(458, 112, 60, 60)],
	"keys": {"view": Rect2(70, 42, 20, 12), "left": Rect2(92, 181, 30, 14), "menu": Rect2(490, 42, 20, 12), "right": Rect2(458, 181, 30, 14)},
	"ways": {"view": [Vector2(80, 8), Vector2(80, 42)], "left": [Vector2(92, 188)], "menu": [Vector2(500, 8), Vector2(500, 42)], "right": [Vector2(488, 188)]},
	"cards": [["view", "left"], ["menu", "right"]],
}
const MSI_CLAW := {
	"body": [[Rect2(10, 30, 560, 238), [60, 60, 86, 86]]],
	"screen": Rect2(129, 46, 322, 201),
	"round": [[Vector2(56, 76), 20], [Vector2(503, 136), 20], [Vector2(521, 57), 9], [Vector2(503, 75), 9], [Vector2(539, 75), 9], [Vector2(521, 93), 9]],
	"cross": Rect2(51, 107, 46, 46),
	"soft": [],
	"keys": {"view": Rect2(99, 50, 11, 27), "left": Rect2(99, 80, 11, 27), "menu": Rect2(470, 50, 11, 27), "right": Rect2(470, 80, 11, 27)},
	"ways": {"view": [Vector2(104.5, 8), Vector2(104.5, 50)], "left": [Vector2(87, 18), Vector2(87, 93), Vector2(99, 93)], "menu": [Vector2(475.5, 8), Vector2(475.5, 50)], "right": [Vector2(488, 18), Vector2(488, 93), Vector2(481, 93)]},
	"cards": [["view", "left"], ["menu", "right"]],
}
const MSI_CLAW_EX := {
	"body": [[Rect2(10, 32, 560, 229), [84, 84, 104, 104]]],
	"screen": Rect2(139, 47, 302, 190),
	"round": [[Vector2(57, 82), 18], [Vector2(482, 125), 19], [Vector2(518, 67), 9], [Vector2(500, 85), 9], [Vector2(536, 85), 9], [Vector2(518, 103), 9]],
	"cross": Rect2(77, 102, 44, 44),
	"soft": [],
	"keys": {"view": Rect2(111, 54, 11, 18), "left": Rect2(111, 77, 11, 18), "menu": Rect2(458, 54, 11, 18), "right": Rect2(458, 77, 11, 18)},
	"ways": {"view": [Vector2(116.5, 8), Vector2(116.5, 54)], "left": [Vector2(98, 18), Vector2(98, 86), Vector2(111, 86)], "menu": [Vector2(463.5, 8), Vector2(463.5, 54)], "right": [Vector2(480, 18), Vector2(480, 86), Vector2(469, 86)]},
	"cards": [["view", "left"], ["menu", "right"]],
}
## The rings round the sticks can be turned. The small one beside MORE is HOME.
const ZOTAC_ZONE := {
	"body": [[Rect2(10, 28, 560, 237), [66, 66, 84, 84]]],
	"screen": Rect2(119, 43, 342, 192),
	"round": [[Vector2(86, 130), 25], [Vector2(86, 130), 16], [Vector2(494, 130), 25], [Vector2(494, 130), 16], [Vector2(526, 62), 8.5], [Vector2(507, 81), 8.5], [Vector2(545, 81), 8.5], [Vector2(526, 100), 8.5]],
	"cross": Rect2(28, 54, 48, 48),
	"soft": [Rect2(57, 162, 55, 45), Rect2(468, 162, 55, 45), Rect2(500, 214, 15, 12)],
	"keys": {"view": Rect2(101, 62, 11, 26), "left": Rect2(80, 214, 32, 13), "menu": Rect2(468, 62, 11, 26), "right": Rect2(468, 214, 28, 13)},
	"ways": {"view": [Vector2(106.5, 8), Vector2(106.5, 62)], "left": [Vector2(80, 220)], "menu": [Vector2(473.5, 8), Vector2(473.5, 62)], "right": [Vector2(482, 241), Vector2(482, 227)]},
	"cards": [["view", "left"], ["menu", "right"]],
}
const PREDATOR_ATLAS := {
	"body": [[Rect2(21, 30, 538, 237), [74, 74, 70, 70]]],
	"screen": Rect2(135, 47, 310, 194),
	"round": [[Vector2(75, 93), 20], [Vector2(480, 138), 20], [Vector2(506, 73), 9], [Vector2(488, 91), 9], [Vector2(524, 91), 9], [Vector2(506, 109), 9]],
	"cross": Rect2(80, 117, 44, 44),
	"soft": [],
	"keys": {"left": Rect2(113, 50, 11, 24), "view": Rect2(113, 79, 11, 24), "right": Rect2(456, 50, 11, 24), "menu": Rect2(456, 79, 11, 24)},
	"ways": {"left": [Vector2(118.5, 8), Vector2(118.5, 50)], "view": [Vector2(104, 18), Vector2(104, 91), Vector2(113, 91)], "right": [Vector2(461.5, 8), Vector2(461.5, 50)], "menu": [Vector2(473, 18), Vector2(473, 91), Vector2(467, 91)]},
	"cards": [["left", "view"], ["right", "menu"]],
}
## Any handheld: it does not show where the four are, so there are no lines.
const PLAIN := {
	"body": [[Rect2(20, 32, 540, 226), [78, 78, 104, 104]]],
	"screen": Rect2(136, 48, 308, 194),
	"round": [[Vector2(76, 88), 21], [Vector2(488, 152), 21], [Vector2(504, 66), 8.5], [Vector2(486, 84), 8.5], [Vector2(522, 84), 8.5], [Vector2(504, 102), 8.5]],
	"cross": Rect2(68, 130, 48, 48),
	"soft": [], "keys": {}, "ways": {},
	"cards": [["view", "menu"], ["left", "right"]],
}
