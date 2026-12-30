extends RefCounted

# Joint positions in the sculpt's reference plane, at 500 units per metre.
const LIMBS := [
	[Vector2(505,492), Vector2(512,634), Vector2(514,821), Vector2(527,995), Vector2(503,1101)],
	[Vector2(1082,442), Vector2(1096,638), Vector2(1191,794), Vector2(1214,995), Vector2(1192,1101)]
]
const RATE := [0.0, 0.88, 1.34, 1.52]
const STANCE := [1.0, 0.63, 0.42, 0.265]
const REACH := [0.0, 0.265, 0.37, 0.5]
const LIFT := [0.0, 0.15, 0.27, 0.383]
const PHASE := [Vector4.ZERO, Vector4(0,0.5,0.75,0.25), Vector4(0,0.5,0.5,0), Vector4(0.42,0.57,0.02,0.16)]
const STANDING := Vector4(-0.028,-0.179,0.012,-0.253)

var bones: Array[Transform3D] = []
var feet: Array[Vector3] = []
var rest: Array[PackedVector3Array] = []
var time := 0.0
var rate := 0.0
var gait := 0
var phase := 0.0
var focus := 0.0
var attention := 0.0
var side := 1.0
var weights := Vector4(1,0,0,0)
var blink := 0.0
var next_blink := 3.7

func point(x: float, y: float, z := 0.0) -> Vector3:
	return Vector3(x - 710.0, 1102.0 - y, z) / 500.0

func _init():
	bones.resize(21)
	feet.resize(4)
	for leg in 4:
		var landmarks := PackedVector3Array()
		for marker in LIMBS[int(leg >= 2)]:
			landmarks.append(point(marker.x, marker.y, 84 if leg % 2 == 0 else -84))
		rest.append(landmarks)
	advance(0)

func call_horse(camera_yaw: float):
	attention = 2.65
	side = 1.0 if cos(camera_yaw) >= 0 else -1.0
	next_blink = time + 0.38

func rotate_at(origin: Vector3, pitch: float, yaw := 0.0, roll := 0.0) -> Transform3D:
	var rotation := Basis.from_euler(Vector3(roll, yaw, pitch))
	return Transform3D(rotation, origin - rotation * origin)

func align(a: Vector3, b: Vector3, start: Vector3, end: Vector3) -> Transform3D:
	var axis := end - start
	var initial := b - a
	var rotation := Basis(Vector3.BACK, atan2(axis.y, axis.x) - atan2(initial.y, initial.x))
	return Transform3D(rotation, start - rotation * a)

# Components represent forward travel, ground clearance and pastern flex.
func stride(leg: int, mode: int) -> Vector3:
	if mode == 0:
		return Vector3(STANDING[leg], 0, 0)
	var t := fposmod(phase + PHASE[mode][leg], 1.0)
	var stance: float = STANCE[mode]
	var reach: float = REACH[mode]
	if t <= stance:
		return Vector3(reach * (2 * t / stance - 1), 0, 0)
	var swing := (t - stance) / (1.0 - stance)
	var arc := sin(PI * swing)
	var rhythm := sin(TAU * swing)
	var extension := 0.365 if mode == 3 else reach * (0.18 if leg > 1 else 0.24)
	var travel := reach * cos(PI * swing) + extension * rhythm
	var height: float = LIFT[mode] * arc * (1 + 0.22 * rhythm) * (0.78 if leg > 1 else 1.0)
	var flex := arc * (0.42 + 0.63 * rhythm) * (0.63 if mode == 1 else 1.0)
	return Vector3(travel, height, flex)

# Work up from each planted hoof. The two possible IK solutions correspond
# to a forward-folding carpus and a backward-folding hock.
func pose_leg(leg: int, step: Vector3):
	var landmarks := rest[leg]
	var rear := leg > 1
	var root := bones[0] * landmarks[0]
	var foot := landmarks[4] + Vector3(step.x, step.y, 0)
	var angle := step.z + step.x * (0.47 if rear else 0.37)
	var hoof := rotate_at(landmarks[4], angle)
	hoof.origin += foot - landmarks[4]
	var ankle := hoof * landmarks[3]
	var joint := bones[0] * landmarks[1]
	joint.x += step.x * (0.48 if rear else 0.56) - step.y * (0.87 if rear else 0.58)
	joint.y += step.y * 0.32
	if not rear:
		joint += Vector3(0.215, 0.115, 0) * smoothstep(0.42, 0.73, -step.x)
	var upper := landmarks[1].distance_to(landmarks[2])
	var lower := landmarks[2].distance_to(landmarks[3])
	var length := clampf(joint.distance_to(ankle), absf(upper - lower) + 0.001, upper + lower - 0.0003)
	var line := joint.direction_to(ankle)
	joint = ankle - length * line
	var along := (upper * upper - lower * lower + length * length) / (2 * length)
	var across := sqrt(maxf(0, upper * upper - along * along)) * (1 if rear else -1)
	var bend := joint + along * line + across * Vector3(-line.y, line.x, 0)
	var first := 5 + 4 * leg
	bones[first] = align(landmarks[0], landmarks[1], root, joint)
	bones[first+1] = align(landmarks[1], landmarks[2], joint, bend)
	bones[first+2] = align(landmarks[2], landmarks[3], bend, ankle)
	bones[first+3] = hoof
	feet[leg] = foot

func advance(dt: float):
	time += dt
	var target := Vector4.ZERO
	target[gait] = 1.0
	weights = weights.lerp(target, 1.0 - exp(-7.0 * dt))
	rate = weights.dot(Vector4(RATE[0], RATE[1], RATE[2], RATE[3]))
	phase = fposmod(phase + rate * dt, 1.0)
	var beat := TAU * phase
	var gallop := weights.w
	var cadence := cos(beat * 2 - 0.85)
	var rise := weights.dot(Vector4(0,0.012,0.048,0.082)) * lerpf(-cadence, -cos(beat-1.4), gallop)
	var pitch := 0.084 * gallop * sin(beat - 1.5) + 0.009 * sin(beat) * weights.y
	bones[0] = rotate_at(point(770,490), pitch)
	bones[0].origin.y += rise + sin(time * 1.95) * 0.005 * weights.x
	var dip := 0.044 + 0.035 * sin(0.86 * time) + 0.019 * sin(1.85 * time)
	var nod := weights.dot(Vector4(dip, 0.095 + 0.064 * cadence, 0.035 + 0.024 * cadence, 0.19 + 0.105 * cos(beat)))
	attention = maxf(0, attention - dt)
	focus = lerpf(focus, side if attention > 0 else 0.0, 1 - exp(-3.8 * dt))
	var turn := 0.055 + weights.x * (0.05 + 0.065 * sin(time * 0.63))
	turn += (0.42 if side > 0 else 0.68) * focus
	bones[1] = bones[0] * rotate_at(point(533,437), nod - 0.10 * absf(focus), turn * 0.32)
	bones[2] = bones[1] * rotate_at(point(265,163), -0.5 * nod + 0.018 * sin(2*time), turn, -0.05 * focus)
	for ear in 2:
		var sign_side := 1 - 2 * ear
		var flick := pow(maxf(0, cos(1.15 * time + sign_side)), 24.0)
		bones[3+ear] = bones[2] * rotate_at(point(233,79,43 * sign_side), -0.45 * flick, 0, sign_side * flick * 0.35)
	blink = 1.0 - smoothstep(0.0, 0.12, absf(time - next_blink))
	if time > next_blink + 0.2:
		next_blink = time + 3.7 + 1.2 * sin(2.8*time)
	for leg in 4:
		var step := Vector3.ZERO
		for mode in 4:
			if weights[mode] > 0.00001:
				step += weights[mode] * stride(leg, mode)
		pose_leg(leg, step)
