# Local audio takes

The game ships with original procedural audio, including a formant-synthesized
ring voice in English and Spanish. No field recordings or speech service are required.
To use your own recordings, close the game and put WAV files under
`user://audio/` (on Linux, normally
`~/.local/share/godot/app_userdata/Rob Fighting/audio/`). Restart to reload.
Only use recordings you have permission to use.

Use **mono 24,000 Hz signed 16-bit PCM** with a standard 44-byte little-endian
RIFF/WAVE header (no metadata chunks), 50 ms to 8 s. Missing or unsupported
files fall back to synthesis. For example, convert your own take locally:

```sh
ffmpeg -i my-take.wav -map_metadata -1 -fflags +bitexact -ac 1 -ar 24000 -c:a pcm_s16le -t 8 drive.wav
```

- **Effects:** `drive.wav`, `jet.wav`, `rotor.wav`, `stall.wav`, `gate.wav` layer
  over 1.4 s loops. `slam.wav`, `break.wav`, `piston.wav`, `landing.wav` layer
  over 620 ms one-shots; `scrape.wav` is 320 ms. Align the attack at the start.
- **Ambience:** `workshop.wav` (6 s), `crowd.wav` (4 s) and `cheer.wav` (2 s).
  The first two loop. Like effects, layers trim to the synthesized length;
  a shorter take leaves the rest procedural. The loop seam crossfades.
- **Speech:** `fight.wav` (“Fight!”), `ko.wav` (“K.O.!”), `draw.wav` (“Draw!”),
  `time.wav` (“Time!”) and `win.wav` (“Win!”) replace individual synthetic
  calls. Prefix Spanish takes with `es_`, for example `es_fight.wav`.
  Keep them brief. One announcer speaks at a time.
- **Music:** two generated, synchronized rhythmic layers; no samples needed.

Set **Settings & controls → Sound mix** independently for each channel.
**Sound → Quiet** lowers all channels by 12 dB; **Off** silences them.
Both retain the mix. Replays are always silent.
