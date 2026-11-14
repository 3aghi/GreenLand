# GreenLand soundtrack (music as code)

Original compositions written in Python and rendered with a small **Mega Drive–style synth**:
4-operator FM with the 8 real YM2612 algorithms (feedback, envelopes, vibrato), an SN76489-like PSG
(square waves with 2 dB volume steps + LFSR noise) and 8-bit crushed DAC drums. No samples, no third-party music.

| file | role |
|---|---|
| `genesis.py` | synth engine + mixer (reverb, ping-pong echo, seamless loop fold) |
| `patches.py` | instrument bank (flute, brass, guitar, celesta, bells, basses, pads...) |
| `compose.py` | the language: melody strings, chord progressions, bass/arp/pad/stab/drum patterns |
| `tracks.py` | the 11 tracks: `map_1`..`map_10` (one per map in `data/maps.json`) and `flight` |
| `render_all.py` | renders `assets/audio/music/*.ogg` + `assets/audio/catalog.json` + a quality report |

```
pip install numpy scipy        # plus ffmpeg with libvorbis
python3 tools/music/render_all.py            # all tracks (≈40 s)
python3 tools/music/render_all.py flight     # one track
```
Output is deterministic. Melody syntax: `"C5=1 E5=.5 r=1 |"` (note=beats, `r` rest, `|` barline — bar lengths are verified,
out-of-key notes are reported). Edit `tracks.py`, re-render, commit the .ogg files.

In game: `src/client/music_director.gd` picks `map_<id>` from the player's map and crossfades to `flight` while riding a
flying mount above the ground; volume follows Settings → music.
