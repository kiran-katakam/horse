// All ambience is generated locally. No audio context is created before a click.
export function createSound() {
  const audio = new AudioContext()
  const master = audio.createGain()
  master.gain.value = 0
  master.connect(audio.destination)

  const noise = audio.createBuffer(1, audio.sampleRate * 4, audio.sampleRate)
  const data = noise.getChannelData(0)
  for (let i = 0; i < data.length; i++) data[i] = Math.random() * 2 - 1

  function wind(frequency, rate, volume) {
    const air = audio.createBufferSource()
    air.buffer = noise
    air.loop = true
    const filter = audio.createBiquadFilter()
    filter.type = 'bandpass'
    filter.frequency.value = frequency
    filter.Q.value = .6
    const envelope = audio.createGain()
    envelope.gain.value = volume
    const wave = audio.createOscillator()
    wave.frequency.value = rate
    const depth = audio.createGain()
    depth.gain.value = volume * .48
    wave.connect(depth).connect(envelope.gain)
    air.connect(filter).connect(envelope).connect(master)
    wave.start()
    air.start()
  }
  wind(270, .12, .17)
  wind(1450, .19, .044)

  function hoof(gait) {
    const now = audio.currentTime
    const strike = audio.createBufferSource()
    strike.buffer = noise
    const filter = audio.createBiquadFilter()
    filter.type = 'lowpass'
    filter.frequency.value = 570 + Math.random() * 190
    filter.Q.value = 2
    const envelope = audio.createGain()
    envelope.gain.setValueAtTime(.8, now)
    envelope.gain.exponentialRampToValueAtTime(.0001, now + .11)
    strike.connect(filter).connect(envelope).connect(master)
    strike.start(now, Math.random() * 3, .12)

    const thud = audio.createOscillator()
    const gain = audio.createGain()
    thud.frequency.setValueAtTime(162 + Math.random() * 36, now)
    thud.frequency.exponentialRampToValueAtTime(68, now + .08)
    gain.gain.setValueAtTime(.085 + gait * .031, now)
    gain.gain.exponentialRampToValueAtTime(.0001, now + .16)
    thud.connect(gain).connect(master)
    thud.start(now)
    thud.stop(now + .17)
  }

  let enabled = false
  let last
  return {
    toggle() {
      enabled = !enabled
      if (enabled) audio.resume()
      master.gain.setTargetAtTime(enabled ? .87 : 0, audio.currentTime, .09)
      return enabled
    },
    step(pose, gait) {
      if (!enabled || !gait) { last = undefined; return }
      const landed = pose.feet.some((foot, i) => foot.y < .004 && last?.[i].y >= .004)
      if (landed) hoof(gait)
      last = pose.feet
    }
  }
}
