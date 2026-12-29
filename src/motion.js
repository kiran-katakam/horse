import { Matrix4, Vector3, Quaternion, Euler, MathUtils, BufferAttribute } from 'three'

// The sculpt and all joint landmarks share a left-facing, 500 units/meter plate.
export const point = (x, y, z = 0) => new Vector3((x - 710) / 500, (1102 - y) / 500, z / 500)
export const blend = (a, b, v) => MathUtils.smoothstep(v, a, b)
const mix = MathUtils.lerp
const tau = Math.PI * 2
const identity = new Matrix4()
const one = new Vector3(1, 1, 1)
const pivot = point(770, 490)
const withers = point(533, 437)
const poll = point(265, 163)
const joints = [
  [[505, 492], [512, 634], [514, 821], [527, 995], [503, 1101]],
  [[1082, 442], [1096, 638], [1191, 794], [1214, 995], [1192, 1101]]
]
const legs = [0, 1, 2, 3].map(i => {
  const rear = i > 1
  const side = i % 2 ? -1 : 1
  const rest = joints[Number(rear)].map(([x, y]) => point(x, y, side * 84))
  return { rear, side, rest, first: 5 + i * 4 }
})

// Four weighted joints per vertex. The shoulder and haunch fade into the barrel.
export function influences(x, y, z) {
  if (x < 595 && y < 530) {
    const neck = (1 - blend(495, 761, x + y * .56)) * (1 - blend(401, 530, y))
    const skull = 1 - blend(280, 354, x + (y - 164) * .16)
    const ear = blend(21, 38, Math.abs(z)) * (1 - blend(60, 91, y)) * (1 - blend(244, 262, x))
    return [[0, 1, 2, z > 0 ? 3 : 4],
      [1 - neck, neck * (1 - skull), neck * skull * (1 - ear), neck * skull * ear]]
  }
  const rear = x > 780
  const leg = legs[(rear ? 2 : 0) + (z < 0 ? 1 : 0)]
  const i = leg.first
  const split = blend(0, 65, Math.abs(z))
  const reach = rear ? blend(925, 1020, x) : 1 - blend(558, 655, x)
  const limb = reach * blend(rear ? 405 : 530, 674, y) * mix(split, 1, blend(640, 710, y))
  const lower = blend(568, 707, y)
  if (y < 720) return [[0, i, i + 1, 0], [1 - limb, limb * (1 - lower), limb * lower, 0]]
  const kneeY = rear ? 794 : 821
  const knee = blend(kneeY - 52, kneeY + 48, y)
  const foot = blend(964, 1023, y)
  return [[i + 1, i + 2, i + 3, 0], [1 - knee, knee - foot, foot, 0]]
}

export function weightGeometry(geometry) {
  const positions = geometry.getAttribute('position')
  const indices = new Uint8Array(positions.count * 4)
  const weights = new Float32Array(positions.count * 4)
  for (let i = 0; i < positions.count; i++) {
    const [joints, values] = influences(710 + 500 * positions.getX(i),
      1102 - 500 * positions.getY(i), 500 * positions.getZ(i))
    indices.set(joints, i * 4)
    weights.set(values, i * 4)
  }
  geometry.setAttribute('joints', new BufferAttribute(indices, 4))
  geometry.setAttribute('weights', new BufferAttribute(weights, 4))
}

function transform(source, target, rotation) {
  const offset = target.clone().sub(source.clone().applyQuaternion(rotation))
  return new Matrix4().compose(offset, rotation, one)
}

function rotateAt(parent, origin, pitch, yaw = 0, roll = 0) {
  const turn = new Quaternion().setFromEuler(new Euler(roll, yaw, pitch, 'YXZ'))
  return transform(origin, origin, turn).premultiply(parent)
}

function align(start, end, a, b) {
  const from = end.clone().sub(start)
  const to = b.clone().sub(a)
  const rotation = Math.atan2(to.y, to.x) - Math.atan2(from.y, from.x)
  return transform(start, a, new Quaternion().setFromAxisAngle(new Vector3(0, 0, 1), rotation))
}

const presets = [
  { rate: 0, stance: 1, reach: 0, lift: 0, bob: 0, phases: [0, 0, 0, 0] },
  { rate: .88, stance: .63, reach: .265, lift: .15, bob: .012, phases: [0, .5, .75, .25] },
  { rate: 1.34, stance: .42, reach: .37, lift: .27, bob: .048, phases: [0, .5, .5, 0] },
  { rate: 1.52, stance: .265, reach: .5, lift: .383, bob: .082, phases: [.42, .57, .02, .16] }
]

function stepCycle(index, phase, gait) {
  const { stance, reach, lift, phases } = presets[gait]
  if (!gait) return { travel: [-.028, -.179, .012, -.253][index], height: 0, flex: 0 }
  const t = (phase + phases[index]) % 1
  if (t <= stance) return { travel: (t * 2 / stance - 1) * reach, height: 0, flex: 0 }
  const swing = (t - stance) / (1 - stance)
  const arc = Math.sin(Math.PI * swing)
  const rear = index > 1
  // The extended gallop continues beyond the stance limits in flight.
  const extension = gait === 3 ? .365 : reach * (rear ? .18 : .24)
  const travel = reach * Math.cos(Math.PI * swing) + extension * Math.sin(tau * swing)
  const height = lift * arc * (1 + .22 * Math.sin(tau * swing)) * (rear ? .78 : 1)
  const flex = arc * (.42 + .63 * Math.sin(tau * swing)) * (gait === 1 ? .63 : 1)
  return { travel, height, flex }
}

// Solve a planted hoof upward. Front knees fold forward, hocks fold back.
function poseLeg(bones, leg, step) {
  const { rear, rest, first } = leg
  const [root, elbow, knee, ankle, toe] = rest
  const start = root.clone().applyMatrix4(bones[0])
  const end = toe.clone()
  end.x += step.travel
  end.y += step.height
  const angle = step.flex + step.travel * (rear ? .47 : .37)
  const footRotation = new Quaternion().setFromEuler(new Euler(0, 0, angle))
  const foot = transform(toe, end, footRotation)
  const fetlock = ankle.clone().applyMatrix4(foot)
  const joint = elbow.clone().applyMatrix4(bones[0])
  joint.x += step.travel * (rear ? .48 : .56) - step.height * (rear ? .87 : .58)
  joint.y += step.height * .32
  if (!rear) {
    const extension = blend(.42, .73, -step.travel)
    joint.x += .215 * extension
    joint.y += .115 * extension
  }
  const upper = elbow.distanceTo(knee)
  const lower = knee.distanceTo(ankle)
  const line = fetlock.clone().sub(joint)
  const length = Math.min(upper + lower - .0003, line.length())
  line.normalize()
  joint.copy(fetlock).addScaledVector(line, -length)
  const along = (upper * upper - lower * lower + length * length) / (2 * length)
  const across = Math.sqrt(Math.max(0, upper * upper - along * along)) * (rear ? 1 : -1)
  const bend = joint.clone().addScaledVector(line, along)
  bend.x -= line.y * across
  bend.y += line.x * across
  bones[first].copy(align(root, elbow, start, joint))
  bones[first + 1].copy(align(elbow, knee, joint, bend))
  bones[first + 2].copy(align(knee, ankle, bend, fetlock))
  bones[first + 3].copy(foot)
  return end
}

export function createMotion() {
  const bones = Array.from({ length: 21 }, () => new Matrix4())
  let phase = 0
  let elapsed = 0
  const amounts = [1, 0, 0, 0]
  let attention = 0
  let look = 0
  let direction = 1
  function update(delta, gait) {
    elapsed += delta
    const t = elapsed
    let speed = 0
    let bob = 0
    for (const [i, preset] of presets.entries()) {
      amounts[i] = MathUtils.damp(amounts[i], Number(i === gait), 7, delta)
      speed += amounts[i] * preset.rate
      bob += amounts[i] * preset.bob
    }
    phase = (phase + delta * speed) % 1
    const beat = tau * phase
    const gallop = amounts[3]
    const idle = amounts[0]
    const stride = Math.cos(beat * 2 - .85)
    const rise = bob * mix(-stride, -Math.cos(beat - 1.4), gallop)
    const pitch = .084 * gallop * Math.sin(beat - 1.5) + .009 * Math.sin(beat) * amounts[1]
    const breath = Math.sin(t * 1.95) * .005 * idle
    bones[0].copy(rotateAt(identity, pivot, pitch))
    bones[0].elements[13] += rise + breath
    const dip = .044 + .035 * Math.sin(.86 * t) + .019 * Math.sin(1.85 * t)
    const nod = idle * dip + amounts[1] * (.095 + .064 * stride)
      + amounts[2] * (.035 + .024 * stride) + gallop * (.19 + .105 * Math.cos(beat))
    attention = Math.max(0, attention - delta)
    look = MathUtils.damp(look, attention > 0 ? direction : 0, 3.8, delta)
    const turn = .055 + idle * (.05 + .065 * Math.sin(t * .63)) + (direction > 0 ? .42 : .68) * look
    bones[1].copy(rotateAt(bones[0], withers, nod - .1 * Math.abs(look), turn * .32))
    bones[2].copy(rotateAt(bones[1], poll, -.5 * nod + .018 * Math.sin(2 * t), turn, -.05 * look))
    for (const side of [1, -1]) {
      const flick = Math.pow(Math.max(0, Math.cos(1.15 * t + side)), 24)
      bones[side > 0 ? 3 : 4].copy(rotateAt(bones[2], point(233, 79, 43 * side), -.45 * flick, 0, side * flick * .35))
    }
    const feet = legs.map((leg, index) => {
      const step = { travel: 0, height: 0, flex: 0 }
      for (let i = 0; i < amounts.length; i++) {
        const pose = stepCycle(index, phase, i)
        for (const key in step) step[key] += amounts[i] * pose[key]
      }
      return poseLeg(bones, leg, step)
    })
    return { feet, speed, time: t, phase }
  }
  return { bones, update, call: side => { attention = 2.4; direction = side } }
}
