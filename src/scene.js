import * as THREE from 'three'
import { makeHorse } from './horse.js'

function makeShadow() {
  const material = new THREE.ShaderMaterial({
    transparent: true, depthWrite: false,
    uniforms: { feet: { value: [] } },
    vertexShader: `
      varying vec2 ground;
      void main() {
        ground = position.xz;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.);
      }
    `,
    fragmentShader: `
      uniform vec3 feet[4];
      varying vec2 ground;
      float ellipse(vec2 d, vec2 scale) {
        vec2 v = d / scale;
        return exp(-dot(v, v));
      }
      void main() {
        float a = .32 * ellipse(ground, vec2(1.1,.34));
        a += .26 * ellipse(ground - vec2(.42,.16), vec2(1.06,.42));
        for(int i = 0; i < 4; i++) {
          vec3 foot = feet[i];
          vec2 d = ground - foot.xz;
          float h = max(0.,foot.y);
          a += .63 * ellipse(d, vec2(.111,.076) + h*.33) * exp(-h*11.);
          a += .32 * ellipse(d - vec2(.085,.04), vec2(.19,.107) + h*.3) * exp(-h*4.);
        }
        gl_FragColor=vec4(.085,.04,.013,min(.9,a));
      }
    `
  })
  const plane = new THREE.PlaneGeometry(7, 5).rotateX(-Math.PI / 2)
  return new THREE.Mesh(plane, material)
}

export async function createScene(canvas, onStride, onCall) {
  const renderer = new THREE.WebGLRenderer({ canvas, alpha: true, antialias: false, powerPreference: 'high-performance' })
  const scene = new THREE.Scene()
  const camera = new THREE.PerspectiveCamera(23, 1, .1, 50)
  const gl = renderer.getContext()
  const debug = gl.getExtension('WEBGL_debug_renderer_info')
  const software = debug && /swiftshader|llvmpipe|software/i.test(gl.getParameter(debug.UNMASKED_RENDERER_WEBGL))
  const horse = await makeHorse(software)
  const shadow = makeShadow()
  scene.add(horse.group, shadow)

  const defaults = { yaw: -.27, pitch: .086, zoom: 1, offsetX: 0, offsetY: 0 }
  const view = { ...defaults }
  const target = { ...view }
  const background = document.querySelector('.meadow')
  let distance, vertical, groundOffset
  let dirty = 1
  function resize() {
    const { clientWidth: width, clientHeight: height } = canvas
    camera.aspect = width / height
    const phone = width <= 760 && height >= width
    const short = height <= 590 && width > height
    // Leave clearance above the playback controls even on short displays.
    const fraction = phone ? Math.min(.54, camera.aspect * .728)
      : Math.min(short ? .625 : .69, camera.aspect * .705, Math.max(.35, 1 - (short ? 100 : 240) / height))
    const footLine = phone ? Math.min(.65, 1 - 204 / height) : short ? .756 : Math.min(.802, 1 - 155 / height)
    vertical = footLine - fraction * .52
    groundOffset = phone ? (footLine - .64) * 100 : (footLine - .80) * 100
    dirty = 1
    distance = 2.2 / (fraction * 2 * Math.tan(camera.fov * Math.PI / 360))
    camera.updateProjectionMatrix()
    renderer.setPixelRatio(Math.min(2, Math.max(software ? 1.2 : 1.5, window.devicePixelRatio), (software ? 1760 : 2700) / width))
    renderer.setSize(width, height, false)
  }
  new ResizeObserver(resize).observe(canvas)
  resize()
  let playing = !matchMedia('(prefers-reduced-motion: reduce)').matches
  let gait = 0
  let previous = performance.now()
  function frame(now) {
    const dt = THREE.MathUtils.clamp((now - previous) / 1000, 0, .1)
    previous = now
    if (!playing && dirty < 0) return
    dirty -= dt
    for (const key in view) view[key] = THREE.MathUtils.damp(view[key], target[key], 14, dt)
    const pose = horse.update(dt, gait, playing)
    shadow.material.uniforms.feet.value = pose.feet
    const radius = distance / view.zoom
    const focus = new THREE.Vector3(
      view.offsetX * Math.cos(view.yaw),
      1.09 + view.offsetY,
      -view.offsetX * Math.sin(view.yaw)
    )
    camera.position.setFromSphericalCoords(radius, Math.PI / 2 - view.pitch, view.yaw).add(focus)
    camera.lookAt(focus)
    camera.projectionMatrix.elements[9] = vertical * 2 - 1
    const dx = Math.sin(view.yaw + .27) * -2
    const dy = groundOffset - (view.pitch - .086) * 24 + Math.min(0,view.zoom - 1) * 28
    background.style.transform = `translate(${dx}%, ${dy}%) scale(${1.05 + Math.abs(dy) / 44 + Math.max(0, view.zoom - 1) * .14})`
    renderer.render(scene, camera)
    onStride(pose, playing ? gait : 0)
  }
  renderer.setAnimationLoop(frame)
  const clamp = THREE.MathUtils.clamp
  function orbit(dx, dy) {
    target.yaw -= dx * .008
    target.pitch = clamp(target.pitch + dy * .005, .027, .48)
    dirty = 1
  }
  function pan(dx, dy) {
    const extra = Math.max(0, 1 - 1 / target.zoom)
    const unitsPerPixel = 2 * distance * Math.tan(camera.fov * Math.PI / 360) / canvas.clientHeight
    target.offsetX = clamp(target.offsetX - dx * unitsPerPixel / target.zoom, -1.65 * extra, 1.65 * extra)
    target.offsetY = clamp(target.offsetY + dy * unitsPerPixel / target.zoom, -1.24 * extra, 1.24 * extra)
    dirty = 1
  }
  function zoom(scale, x = canvas.clientWidth * .5, y = canvas.clientHeight * .36) {
    const prev = target.zoom
    target.zoom = clamp(target.zoom * scale, .8, 2.6)
    // Keep the area under the wheel or the center of the pinch in view.
    const delta = 1 - target.zoom / prev
    pan((x - canvas.clientWidth / 2) * delta, (y - canvas.clientHeight * vertical) * delta)
  }
  function reset() {
    view.yaw = defaults.yaw + Math.atan2(Math.sin(view.yaw - defaults.yaw), Math.cos(view.yaw - defaults.yaw))
    Object.assign(target, defaults)
    dirty = 1
  }

  const pointers = new Map()
  const gap = () => {
    const [a,b] = [...pointers.values()]
    return Math.hypot(a.x - b.x, a.y - b.y)
  }
  let travel = 0
  canvas.addEventListener('pointerdown', e => {
    if (e.button !== 0 && e.button !== 2) return
    canvas.setPointerCapture(e.pointerId)
    pointers.set(e.pointerId, { x: e.clientX, y: e.clientY })
    travel = pointers.size > 1 || e.button === 2 ? 100 : 0
  })
  canvas.addEventListener('pointermove', e => {
    const p = pointers.get(e.pointerId)
    if (!p) return
    const dx = e.clientX - p.x, dy = e.clientY - p.y
    travel += Math.hypot(dx, dy)
    const old = pointers.size === 2 && gap()
    Object.assign(p, { x: e.clientX, y: e.clientY })
    if (old) {
      const [a, b] = [...pointers.values()]
      zoom(gap() / old, (a.x + b.x) / 2, (a.y + b.y) / 2)
      pan(dx / 2, dy / 2)
    } else if (e.shiftKey || e.buttons === 2) {
      pan(dx, dy)
    } else if (pointers.size === 1) {
      orbit(dx, dy)
    }
  })
  canvas.addEventListener('pointerup', e => {
    if (pointers.has(e.pointerId) && travel < 6) onCall()
    pointers.delete(e.pointerId)
  })
  canvas.addEventListener('lostpointercapture', e => pointers.delete(e.pointerId))
  canvas.addEventListener('contextmenu', e => e.preventDefault())
  canvas.addEventListener('wheel', e => {
    e.preventDefault()
    zoom(Math.exp(-e.deltaY * (e.deltaMode ? .042 : .0013)), e.clientX, e.clientY)
  }, { passive: false })
  canvas.addEventListener('dblclick', reset)

  return {
    reset, zoom, orbit,
    get playing() { return playing },
    pause(value) { playing = !value; dirty = 1 },
    gait(index) { gait = index; playing = true },
    coat(index) { horse.coat(index); dirty = 1 },
    call() { horse.call(Math.cos(view.yaw) < 0 ? -1 : 1); playing = true }
  }
}
