import { createScene } from './scene.js'
import { createSound } from './sound.js'

const get = selector => document.querySelector(selector)
const canvas = get('#viewer')
const guide = get('dialog')
const status = get('.status')
const sound = get('#sound')
const screen = get('#fullscreen')
const playback = get('#play')
let ambience

function label(button, active, description) {
  button.classList.toggle('enabled', active)
  button.title = description
  button.setAttribute('aria-label', description)
}

function choices(selector, change) {
  const items = [...document.querySelectorAll(selector)]
  const select = index => {
    items.forEach((button, i) => button.setAttribute('aria-pressed', String(i === index)))
    change(index, items[index])
  }
  items.forEach((button, i) => button.addEventListener('click', () => select(i)))
  return select
}

if (!window.AudioContext) sound.hidden = true
sound.onclick = () => {
  ambience ??= createSound()
  const enabled = ambience.toggle()
  label(sound, enabled, enabled ? 'Mute sound' : 'Turn sound on')
}

if (!document.fullscreenEnabled) screen.hidden = true
document.addEventListener('fullscreenchange', () => {
  label(screen, !!document.fullscreenElement, document.fullscreenElement ? 'Exit fullscreen' : 'Enter fullscreen')
})
screen.onclick = async () => {
  try {
    if (document.fullscreenElement) await document.exitFullscreen()
    else await document.documentElement.requestFullscreen()
  } catch {
    screen.hidden = true
  }
}

get('#help').onclick = () => guide.showModal()
get('#close').onclick = () => guide.close()
guide.onclick = event => {
  const bounds = guide.getBoundingClientRect()
  if (event.clientX < bounds.left || event.clientX > bounds.right ||
    event.clientY < bounds.top || event.clientY > bounds.bottom) guide.close()
}

function bindViewer(viewer) {
  function playbackState() {
    label(playback, !viewer.playing, viewer.playing ? 'Pause animation' : 'Play animation')
  }
  playbackState()
  get('.panel').addEventListener('click', event => {
    if (event.detail > 0) canvas.focus({ preventScroll: true })
  })
  playback.onclick = () => {
    viewer.pause(viewer.playing)
    playbackState()
  }

  const setGait = choices('.gaits button', index => {
    viewer.gait(index)
    playbackState()
  })
  choices('.swatches button', (index, button) => {
    get('#coat-name').textContent = button.getAttribute('aria-label')
    viewer.coat(index)
  })
  get('#reset').onclick = viewer.reset
  get('#plus').onclick = () => viewer.zoom(1.22)
  get('#minus').onclick = () => viewer.zoom(1 / 1.22)
  const keys = {
    ArrowLeft: () => viewer.orbit(-30, 0),
    ArrowRight: () => viewer.orbit(30, 0),
    ArrowUp: () => viewer.orbit(0, 15),
    ArrowDown: () => viewer.orbit(0, -15),
    r: viewer.reset,
    c: () => { viewer.call(); playbackState() },
    '+': get('#plus').onclick,
    '=': get('#plus').onclick,
    '-': get('#minus').onclick,
    ' ': playback.onclick
  }
  document.addEventListener('keydown', event => {
    if (guide.open || event.altKey || event.ctrlKey || event.metaKey) return
    if (event.key === ' ' && event.target instanceof HTMLButtonElement) return
    const key = event.key.length === 1 ? event.key.toLowerCase() : event.key
    if (keys[key]) {
      event.preventDefault()
      keys[key]()
    } else if (/^[1-4]$/.test(key)) {
      setGait(Number(key) - 1)
    }
  })
}

try {
  const viewer = await createScene(canvas, (pose, gait) => ambience?.step(pose, gait), () => {
    viewer.call()
    label(playback, false, 'Pause animation')
  })
  bindViewer(viewer)
  get('.panel').hidden = false
  status.hidden = true
} catch (error) {
  console.error(error)
  status.textContent = canvas.getContext('webgl2') ? 'The horse could not load.' : 'Enable WebGL 2 to view the horse.'
  const retry = document.createElement('button')
  retry.textContent = 'Retry'
  retry.onclick = () => location.reload()
  status.append(retry)
}
