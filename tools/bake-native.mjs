// Rebuild the native GPU resources from the shared high-detail sculpt and groom.
// Run from the checkout root with Node, npm dependencies and Godot installed.
import { readFileSync, writeFileSync, mkdtempSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import { execFileSync } from 'node:child_process'
import { BufferGeometry, BufferAttribute } from 'three'
import { weightGeometry } from '../src/motion.js'
import { makeHair } from '../src/hair.js'

const source = readFileSync('public/stallion.glb')
const end = 20 + source.readUInt32LE(12)
const model = JSON.parse(source.subarray(20, end))
const body = model.meshes[0].primitives[0]
function view(index) {
  const { byteOffset = 0, byteLength } = model.bufferViews[index]
  return source.subarray(end + 8 + byteOffset, end + 8 + byteOffset + byteLength)
}
function read(index) {
  const { bufferView, componentType } = model.accessors[index]
  const bytes = view(bufferView)
  const type = componentType === 5123 ? Uint16Array : Float32Array
  return new type(bytes.buffer, bytes.byteOffset, bytes.length / type.BYTES_PER_ELEMENT)
}
const geometry = new BufferGeometry()
geometry.setAttribute('position', new BufferAttribute(read(body.attributes.POSITION), 3))
weightGeometry(geometry)
const hair = makeHair('', {}, false, 2.2).geometry
const fur = hair.attributes
const working = mkdtempSync(join(tmpdir(), 'equus-'))

function save(name, positions, normals, uv, weights, indices) {
  // Godot uses clockwise triangle winding.
  const faces = Int32Array.from(indices)
  for (let i = 0; i < faces.length; i += 3) {
    [faces[i], faces[i + 1]] = [faces[i + 1], faces[i]]
  }
  const blocks = [
    Int32Array.of(positions.length / 3, faces.length), positions, normals, uv,
    Float32Array.from(weights.joints.array), weights.weights.array, faces
  ]
  writeFileSync(join(working, name), Buffer.concat(blocks.map(a => Buffer.from(a.buffer, a.byteOffset, a.byteLength))))
}

try {
  writeFileSync('native/assets/bay.jpg', view(model.images[0].bufferView))
  save('horse', geometry.attributes.position.array, read(body.attributes.NORMAL),
    read(body.attributes.TEXCOORD_0), geometry.attributes, read(body.indices))
  const fibers = new Float32Array(fur.position.count * 4)
  for (let i = 0; i < fur.position.count; i++) {
    fibers.set([fur.fiber.getX(i), fur.fiber.getY(i)], i * 2)
    fibers.set([fur.fiber.getZ(i), fur.tail.getX(i)], (fur.position.count + i) * 2)
  }
  save('mane', fur.position.array, fur.tangent.array, fibers, fur, hair.index.array)
  execFileSync('godot', ['--headless', '--path', 'native', '--script',
    resolve('tools/bake_mesh.gd'), '--', working], { stdio: 'inherit' })
} finally {
  rmSync(working, { recursive: true, force: true })
}
