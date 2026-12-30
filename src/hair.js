import * as THREE from 'three'
import { influences, point, blend } from './motion.js'

// Camera-facing tapered fibers, bound at their roots to the same rig as the coat.
const vertexShader = `
  attribute vec3 fiber;
  attribute vec3 tangent;
  attribute float tail;
  varying vec3 tone;
  uniform float time, speed;
  uniform vec4 coats;
  void main() {
    mat4 transform = modelMatrix * skinMatrix();
    float t = fiber.y;
    vec3 strand = normalize(mat3(transform)*tangent);
    vec3 p = (transform * vec4(position, 1.)).xyz;
    float breeze = sin(3.6*time - 4.*t + position.x*5.);
    float flag = pow(t,1.6);
    p.x += flag * (.012*breeze + .028*speed);
    p.z += flag * .014 * sin(3.*time + position.y*6.);
    if (tail > .5) {
      float flick = pow(max(0.,sin(time * 1.37)), 6.);
      p.x += (.18*speed + .044*sin(time*1.9 - t*3.) + .10*flick) * flag;
      p.z += flag * (.11*sin(2.*time - t*4.) + .38*flick*sin(4.4*time - 3.*t));
      p.y += flag * (.09*speed + .06*flick);
    }
    vec3 v = normalize(cameraPosition-p);
    vec3 right = normalize(cross(strand, v));
    p += right * fiber.x;
    float d = dot(strand, normalize(v + vec3(-.9,.8,-.45)));
    float sheen = pow(max(0.,1.-d*d), 15.);
    float l = fiber.z * (.76 + .47 * sheen + .27 * t);
    tone = vec3(1.,.82,.72) * l + vec3(.024,.024,.027);
    tone += vec3(.044,.033,.025)*sheen;
    tone *= 1. - .17 * coats.y;
    tone += coats.z * vec3(.24,.09,.028)*(.45+l*3.);
    tone += coats.w * vec3(.40,.39,.36)*(.55+l*2.);
    gl_Position = projectionMatrix * viewMatrix * vec4(p,1.);
  }
`

function randomSource() {
  let seed = 1989
  return () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0
    return seed / 4294967296
  }
}

const crest = new THREE.CatmullRomCurve3([
  [220, 67], [258, 63], [309, 71], [363, 92], [409, 117], [453, 157],
  [493, 198], [537, 244], [571, 268], [610, 292]
].map(([x, y]) => new THREE.Vector3(x, y, 0)))

export function makeHair(skin, uniforms, lightweight, density = 1) {
  const random = randomSource()
  const jitter = () => random() - .5
  const positions = [], tangents = [], fibers = [], joints = [], weights = [], tails = [], indices = []
  function lock(path, count, radius, kind) {
    const isTail = kind === 'tail'
    const segments = isTail ? 18 : 11
    count = lightweight ? (isTail ? 5 : 6) : Math.round(count * density)
    const curve = new THREE.CatmullRomCurve3(path.map(p => new THREE.Vector3(...p)))
    const center = curve.getPoints(segments)
    const root = center[0]
    const [bone, weight] = influences(root.x, root.y + 16, 0)
    const color = .045 + random() * .072
    for (let strand = 0; strand < count; strand++) {
      const a = jitter() * 2
      const b = jitter() * 2
      const noise = jitter() * 2
      const width = strand < count * .43 ? 2.1 + random() * 3.8 : .55 + random() * 1.43
      const lightness = color * (.52 + random() * 1.1) + (random() > .94 ? random() * .136 : 0)
      const samples = []
      for (let i = 0; i <= segments; i++) {
        const t = i / segments
        const spread = radius * (.38 + .85 * t)
        const wave = noise * Math.sin(9 * t + a) * t
        const { x, y, z } = center[i]
        samples.push(point(x + spread * (a + wave * .23),
          y + spread * (noise * t + .25 * wave), z + spread * (b + wave * .32)))
      }
      for (let i = 0; i <= segments; i++) {
        const t = i / segments
        const w = width * (lightweight ? 1.15 : 1 / Math.sqrt(density)) * (1 - t * t * t) / 1000
        const dir = samples[Math.min(i + 1,segments)].clone().sub(samples[Math.max(i - 1,0)]).normalize()
        const k = positions.length / 3
        for (const sign of [-1, 1]) {
          positions.push(...samples[i])
          tangents.push(...dir)
          fibers.push(w * sign, t, lightness)
          tails.push(Number(isTail))
          joints.push(...bone)
          weights.push(...weight)
        }
        if (i) indices.push(k - 2, k - 1, k, k, k - 1, k + 1)
      }
    }
  }
  for (let i = 0; i < 95; i++) {
    const t = i / 95
    const { x, y } = crest.getPointAt(t)
    const side = random() > .21 ? 1 : -1
    const depth = (78 + 61 * t + 17 * random()) * side
    const length = (92 + random() * 82) * (1 - .50 * blend(.61, 1, t)) * (.74 + .29 * Math.sin(t * 4))
    const c = 25 * jitter()
    const fall = 1 - .75 * blend(.55, 1, t)
    lock([
      [x - 7, y + 14, 0], [x + 7, y - 10 - 9 * random(), 9 * side],
      [x + (39 + c)*fall, y + 8, depth * .59], [x + 53*fall, y + length * .46, depth * .92],
      [x + (58 + c)*fall, y + length * .81, depth * 1.1], [x + (83 + c * 2)*fall, y + length * 1.16, depth * 1.05]
    ], 9, 12, 'mane')
  }
  for (let i = 0; i < 21; i++) {
    const z = jitter() * 51
    lock([[227, 79, z], [210, 63 + jitter() * 13, z], [187, 76+ jitter() * 12, z * 1.3],
      [171, 98, z * 1.45], [134 + random() * 35, 118 + random() * 32, z * 1.65]], 7, 6, 'fringe')
  }
  for (let i = 0; i < 57; i++) {
    const z = jitter() * 88
    const spread = jitter() * 126
    const drop = 885 + random() * 182 - Math.abs(spread) * .84
    const curl = jitter() * 41
    lock([
      [1149, 369, 0], [1209, 372 + jitter() * 35, z * .46], [1256 + spread * .26, 433, z * .82],
      [1288 + spread * .62, 544, z], [1294 + spread * .84 + curl, 676, z + curl],
      [1303 + spread, 788, z * 1.09], [1301 + spread + curl, (788 + drop) / 2, z - curl],
      [1316 + spread * 1.23 + curl * 1.22, drop, z * 1.1]
    ], 10, 17, 'tail')
  }
  const geo = new THREE.BufferGeometry()
  for (const [key, data, size] of [
    ['position',positions,3], ['fiber',fibers,3], ['tail',tails,1], ['tangent',tangents,3],
    ['joints',joints,4], ['weights',weights,4]
  ]) geo.setAttribute(key, new THREE.Float32BufferAttribute(data, size))
  geo.setIndex(indices)
  const material = new THREE.ShaderMaterial({
    uniforms, vertexShader: skin + vertexShader, side: THREE.DoubleSide,
    fragmentShader: 'varying vec3 tone; void main(){gl_FragColor=vec4(tone,1.);}'
  })
  const mesh = new THREE.Mesh(geo, material)
  mesh.frustumCulled = false
  return mesh
}
