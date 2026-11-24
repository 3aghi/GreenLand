"""The GreenLand soundtrack — 10 area themes + a flight theme. All melodies are original compositions.

Each track is written as code: key/mode, tempo, chord progressions per section and hand-written melodies.
Melody syntax: "C5=1 E5=.5 r=1 |" -> note=duration in beats, r = rest, | = barline (checked!).
"""
from compose import *
from genesis import Lane
from patches import NOISE, P, PSG


def fm(name, level, pan=0.0, echo=None, human=0.0):
    return Lane("fm", P[name], level, pan, echo, human)


def psg(name, level, pan=0.0, echo=None):
    return Lane("psg", PSG[name], level, pan, echo, 0.0)


def nz(name, level, pan=0.0):
    return Lane("noise", NOISE[name], level, pan)


def dr(level):
    return Lane("drum", None, level, 0.0)


# =============================================================================================
# 1. Emerald Reach — C major, 126 BPM. Pastoral adventure: flute, plucked harp, bouncy slap bass.
# =============================================================================================
def t_emerald():
    t = Track("emerald", 126, 4, {
        "lead": fm("flute", .55, .10, (.75, .38, .20), 4), "harp": fm("pluck", .30, -.35, None, 3),
        "bass": fm("bass_slap", .50), "pad": fm("strings", .27), "spark": psg("sparkle", .17, .45),
        "drums": dr(.50)}, ("C", "major"))
    A = ("E5=1 G5=.5 E5=.5 C5=1 E5=1 | D5=1 G5=1 B4=1 D5=1 | C5=1 E5=.5 A5=.5 G5=1 E5=1 | G5=2 E5=1 B4=1 |"
         " A4=1 C5=.5 F5=.5 A5=1 G5=.5 F5=.5 | G5=1 E5=1 C5=1 E5=1 | F5=1 A5=.5 G5=.5 F5=1 D5=1 | D5=1.5 B4=.5 G4=1 B4=1")
    B = ("E5=2 A5=1 C6=1 | A5=1.5 G5=.5 F5=1 A5=1 | G5=1 E5=1 G5=1 C6=1 | B5=2 D6=1 B5=1 |"
         " C6=1.5 B5=.5 A5=1 E5=1 | F5=1 A5=1 C6=2 | D6=1 B5=1 G5=1 D5=1 | C5=1 E5=.5 G5=.5 C6=2")
    PA, PB = "C | G/B | Am | Em | F | C/E | Dm7 | G", "Am | F | C | G | Am | F | G | C"
    groove = dict(K="x.....x...x.....", S="....x.......x...", h="x.x.x.x.x.x.x.x.")
    fill = dict(K="x.....x...x.....", S="....x...x.x.xxxx", h="x.x.x.x.x.x.....")
    bs, hp, sp = bass("R.ro.fro"), arp("01232123", .5, 4), arp(".....4.5", .5, 5)
    t.section(4, "C | G | F | G", lead=mel("r=4 | r=4 | A5=2 C6=2 | B5=2 D6=2"), harp=arp("0123", .5, 4), pad=pad(3, .5),
              drums=drums(h="x...x...x...x...", R="..x...x...x...x."))
    t.section(8, PA, lead=mel(A), harp=hp, bass=bs, pad=pad(3, .45), spark=sp, drums=[crash(.7), drums(fill=fill, **groove)])
    t.section(8, PB, lead=mel(B), harp=hp, bass=bs, pad=pad(3, .5), spark=sp, drums=drums(fill=fill, **groove))
    t.section(8, PA, lead=mel(A), harp=hp, bass=bs, pad=pad(3, .45), spark=mel(A, .5, .8, 12), drums=[crash(.7), drums(fill=fill, **groove)])
    t.section(8, PB, lead=mel(B), harp=hp, bass=bs, pad=pad(3, .5), spark=mel(B, .5, .8, 12), drums=drums(fill=fill, **groove))
    return t


# =============================================================================================
# 2. Coral Shore — G major in 6/8, 112 BPM. Steel drums and marimba, lilting beach groove.
# =============================================================================================
def t_coral():
    t = Track("coral", 112, 3, {
        "lead": fm("steeldrum", .52, .15, (.75, .35, .16), 4), "marimba": fm("marimba", .36, -.35, None, 3),
        "bass": fm("bass_soft", .46), "pad": fm("glass_pad", .20), "spark": psg("sparkle", .15, .4),
        "bub": nz("bubble", .10, -.2), "drums": dr(.42)}, ("G", "major"))
    A = ("B4=.5 D5=.5 G5=1 D5=.5 B4=.5 | E5=1 G5=.5 B5=1 G5=.5 | C5=.5 E5=.5 G5=1 E5=.5 C5=.5 | D5=1 F#5=.5 A5=1.5 |"
         " B5=1 A5=.5 G5=1 D5=.5 | D5=.5 F#5=.5 B5=1 A5=.5 F#5=.5 | E5=.5 G5=.5 C6=1.5 B5=.5 | A5=1 F#5=1 D5=1")
    B = ("G5=1.5 E5=.5 B4=.5 E5=.5 | E5=1.5 G5=.5 C6=1 | D6=1 B5=.5 G5=1 B5=.5 | A5=1 F#5=1 A5=1 |"
         " B5=1 G5=.5 E5=1 G5=.5 | C6=1 G5=.5 E5=.5 G5=1 | D6=1 C6=.5 A5=.5 F#5=1 | G5=1.5 B5=.5 D6=1")
    PA, PB = "G | Em | C | D | G | Bm | C | D", "Em | C | G | D | Em | C | D | G"
    groove = dict(K="x.....", R="..x.x.", S="...x..", h="x.x.x.")
    fill = dict(K="x.....", R="..x.x.", S="...xxx", h="x.x.x.")
    bs, mr = bass("R.f.of", .5), arp("012321", .5, 4)
    t.section(4, "G | G | C | D", lead=mel("r=3 | r=3 | E5=1 G5=1 C6=1 | D6=1.5 A5=1.5"), marimba=arp("0123", .5, 4), pad=pad(3, .5),
              bub=noise_hits([(0, .1, .7), (4.5, .1, .5), (7.5, .1, .6)]), drums=drums(.5, h="x.x.x."))
    t.section(8, PA, lead=mel(A), marimba=mr, bass=bs, pad=pad(3, .4), spark=arp("..4.5.", .5, 5), drums=drums(.5, fill=fill, **groove))
    t.section(8, PB, lead=mel(B), marimba=mr, bass=bs, pad=pad(3, .45), spark=arp("..4.5.", .5, 5), drums=drums(.5, fill=fill, **groove))
    t.section(8, PA, lead=mel(A), marimba=mr, bass=bs, pad=pad(3, .4), spark=mel(A, .5, .8, 12), drums=drums(.5, fill=fill, **groove))
    t.section(8, PB, lead=mel(B), marimba=mr, bass=bs, pad=pad(3, .45), spark=mel(B, .5, .8, 12), drums=drums(.5, fill=fill, **groove))
    return t


# =============================================================================================
# 3. Pine Highlands — A dorian, 96 BPM. Stately horns over drones, rim-click march.
# =============================================================================================
def t_pine():
    t = Track("pine", 96, 4, {
        "lead": fm("horn", .5, .10, (1.0, .30, .14), 5), "flute": fm("flute", .5, .10, (.75, .3, .15), 4),
        "harp": fm("pluck", .28, -.35, None, 3), "bass": fm("bass_soft", .52), "pad": fm("strings", .32),
        "drums": dr(.46)}, ("A", "dorian"))
    A = ("A4=1.5 C5=.5 E5=2 | F#5=1.5 E5=.5 D5=2 | C5=1 E5=1 A5=2 | F#5=1 A5=1 G5=1 F#5=1 |"
         " G5=1.5 B5=.5 D6=2 | C6=1 A5=1 F#5=2 | E5=1 G5=1 B5=1 G5=1 | A5=2 E5=1 A4=1")
    B = ("A5=1.5 G5=.5 F5=1 A5=1 | G5=1 E5=1 C5=2 | D5=1 G5=1 B5=2 | C6=1.5 B5=.5 A5=2 |"
         " F5=1 A5=1 C6=2 | E6=1.5 D6=.5 C6=2 | B5=1 D6=1 G5=2 | E5=1 A5=1 C6=1 E6=1")
    PA, PB = "Am | D | Am | D | G | D/F# | Em7 | Am", "F | C | G | Am | F | C | G | Am"
    groove = dict(K="x.......x.x.....", S="........x.......", R="x...x...x...x...", L="..............x.")
    fill = dict(K="x.......x.x.....", S="....x...x.x.xxxx", R="x...x...x...x...", T="..........xx....")
    bs, hp = bass("R..r..f.", .5), arp("0123210 1".replace(" ", ""), .5, 4)
    t.section(4, "Am | D | Am | D", pad=pad(3, .5), harp=arp("0.1.2.1.", .5, 4), drums=drums(R="x...x...x...x..."), bass=bass("R-------", .5))
    t.section(8, PA, lead=mel(A), harp=hp, bass=bs, pad=pad(3, .5), drums=[crash(.6), drums(fill=fill, **groove)])
    t.section(8, PB, flute=mel(B), harp=hp, bass=bs, pad=pad(3, .55), drums=drums(fill=fill, **groove))
    t.section(8, PA, lead=mel(A), flute=mel(A, .6, .94, 12), harp=hp, bass=bs, pad=pad(3, .5), drums=[crash(.6), drums(fill=fill, **groove)])
    t.section(8, PB, lead=mel(B, .8), flute=mel(B), harp=hp, bass=bs, pad=pad(3, .55), drums=drums(fill=fill, **groove))
    return t


# =============================================================================================
# 4. Ember Isles — E harmonic minor, 148 BPM. Gothic harpsichord + screaming FM guitar.
# =============================================================================================
def t_ember():
    t = Track("ember", 148, 4, {
        "lead": fm("guitar", .46, .12, (.75, .30, .14), 4), "harpsi": fm("harpsi", .32, -.35, None, 3),
        "brass": fm("brass", .30, .3), "bass": fm("bass_grit", .54), "pad": fm("organ", .20),
        "spark": psg("lead", .10, .4), "drums": dr(.60)}, ("E", "harmonic"))
    A = ("B4=.5 E5=.5 G5=.5 B5=.5 E6=1 B5=1 | A5=.5 G5=.5 F#5=.5 E5=.5 F#5=1 G5=1 | E5=.5 G5=.5 C6=1 B5=.5 G5=.5 E5=1 | D#5=.5 F#5=.5 B5=1 A5=.5 F#5=.5 D#5=1 |"
         " B5=.5 E6=.5 G6=1 F#6=.5 E6=.5 B5=1 | A5=.5 D6=.5 F#6=1 E6=.5 D6=.5 A5=1 | G5=.5 C6=.5 E6=1 D6=.5 C6=.5 G5=1 | D#6=1 B5=.5 A5=.5 F#5=1 D#5=1")
    B = ("A5=1 C6=1 E6=2 | E6=1.5 D6=.5 B5=2 | C6=1 A5=1 F5=2 | F#5=1 A5=1 D#6=2 |"
         " C6=.5 E6=.5 A6=1 G6=.5 E6=.5 C6=1 | A5=.5 C6=.5 F6=1 E6=.5 C6=.5 A5=1 | D#6=.5 F#6=.5 B6=1 A6=.5 F#6=.5 D#6=1 | E6=2 B5=1 E5=1")
    PA, PB = "Em | Em | C | B7 | Em | D | C | B7", "Am | Em | F | B7 | Am | F | B7 | Em"
    groove = dict(K="x.....x.x.x.....", S="....x.......x...", h="x.x.x.x.x.x.x.x.")
    fill = dict(K="x.....x.x.x.....", S="....x...x.xxxxxx", T="..........xx....", h="x.x.x.x.x.x.....")
    bs, hs = bass("RrRoRrRo", .5), arp("0242 1242 0242 1242", .25, 4)
    t.section(4, "Em | Em | C | B7", harpsi=arp("0242 1242 0242 1242", .25, 4), pad=pad(3, .5), bass=bass("R-------", .5),
              drums=drums(K="x...x...x...x...", h="x.x.x.x.x.x.x.x."))
    t.section(8, PA, lead=mel(A), harpsi=hs, bass=bs, pad=pad(3, .4), brass=stab("x.......", 1, 3, .5, .9), drums=[crash(.8), drums(fill=fill, **groove)])
    t.section(8, PB, lead=mel(B), harpsi=hs, bass=bs, pad=pad(3, .4), brass=stab("x.......", 1, 3, .5, .9), drums=drums(fill=fill, **groove))
    t.section(8, PA, lead=mel(A), spark=mel(A, .45, .8, 12), harpsi=hs, bass=bs, pad=pad(3, .4), drums=[crash(.8), drums(fill=fill, **groove)])
    t.section(8, PB, lead=mel(B), spark=mel(B, .45, .8, 12), harpsi=hs, bass=bs, pad=pad(3, .4), brass=stab("x.......", 1, 3, .5, .9), drums=drums(fill=fill, **groove))
    return t


# =============================================================================================
# 5. Mistwood Vale — F# minor, 76 BPM. Celesta in the fog, glass pads, hushed ticks.
# =============================================================================================
def t_mist():
    t = Track("mist", 76, 4, {
        "lead": fm("celesta", .48, .10, (.75, .45, .26), 5), "bell": fm("bell", .24, -.40, (1.5, .4, .20)),
        "pad": fm("glass_pad", .32), "voice": fm("voice", .26, -.1), "bass": fm("bass_soft", .46),
        "spark": psg("twinkle", .10, .5, (.75, .4, .3)), "drums": dr(.28)}, ("F#", "minor"))
    A = ("C#5=1 F#5=1 A5=1 C#6=1 | B5=2 A5=1 F#5=1 | E5=1 A5=1 C#6=2 | B5=1.5 G#5=.5 E5=2 |"
         " A5=1 C#6=1 F#6=2 | E6=1 D6=1 A5=1 F#5=1 | D6=1 B5=1 F#5=2 | E#5=1 G#5=1 B5=1 C#6=1")
    B = ("C#6=1.5 B5=.5 A5=1 E5=1 | E6=2 B5=1 G#5=1 | A5=1 C#6=1 F#6=2 | D6=1.5 C#6=.5 A5=2 |"
         " E6=1 C#6=1 A5=1 C#6=1 | B5=1 E6=1 G#6=2 | F#6=1.5 E6=.5 D6=1 A5=1 | G#5=1 B5=1 E#6=1 C#6=1")
    PA, PB = "F#m | D | A | E | F#m | D | Bm | C#7", "A | E | F#m | D | A | E | D | C#7"
    soft = dict(R="....x.......x...", h="g.g.g.g.g.g.g.g.")
    t.section(4, "F#m | D | A | E", pad=pad(3, .5), bell=arp("0.2.4.2.", .5, 5), bass=bass("R-------", .5, 2, .8))
    t.section(8, PA, lead=mel(A), bell=arp("0.2.4.2.", .5, 5), pad=pad(3, .5), bass=bass("R..r..f.", .5, 2, .8), spark=arp("......4.", .5, 6), drums=drums(**soft))
    t.section(8, PB, lead=mel(B), bell=arp("0.2.4.2.", .5, 5), pad=pad(3, .45), voice=pad(4, .45, (0, 1, 2)), bass=bass("R..r..f.", .5, 2, .8), spark=arp("..4...5.", .5, 6), drums=drums(**soft))
    t.section(8, PA, lead=mel(A), bell=arp("0.2.4.2.", .5, 5), pad=pad(3, .5), voice=pad(4, .4, (0, 1, 2)), bass=bass("R..r..f.", .5, 2, .8), spark=mel(A, .45, .8, 12), drums=drums(**soft))
    t.section(8, PB, lead=mel(B), bell=arp("0.2.4.2.", .5, 5), pad=pad(3, .45), voice=pad(4, .45, (0, 1, 2)), bass=bass("R..r..f.", .5, 2, .8), spark=mel(B, .45, .8, 12), drums=drums(**soft))
    return t


# =============================================================================================
# 6. Sunken Reefs — A-flat major waltz (3/4), 86 BPM. Underwater bells and a slow choir.
# =============================================================================================
def t_reefs():
    t = Track("reefs", 86, 3, {
        "lead": fm("bell", .50, .10, (.75, .42, .24), 4), "harp": fm("pluck", .28, -.35, None, 3),
        "voice": fm("voice", .30, -.10), "pad": fm("glass_pad", .26), "bass": fm("bass_soft", .46),
        "bub": nz("bubble", .10, .3), "drums": dr(.26)}, ("Ab", "major"))
    A = ("Eb5=1 Ab5=1 C6=1 | C6=1.5 Ab5=.5 F5=1 | Db6=1 F5=1 Ab5=1 | G5=2 Bb5=1 |"
         " C6=1 Eb6=1 Ab5=1 | G5=1 Eb5=1 C5=1 | F5=1 Ab5=1 Db6=1 | Db6=1.5 Bb5=.5 G5=1")
    B = ("Ab5=1 C6=1 F6=1 | F6=1.5 Eb6=.5 Db6=1 | C6=1 Eb6=1 Ab6=1 | G6=1.5 F6=.5 Eb6=1 |"
         " C6=1 F6=1 Ab6=1 | Bb5=1 Db6=1 F6=1 | Bb5=1 G5=1 Eb5=1 | Ab5=3")
    PA, PB = "Ab | Fm | Db | Eb | Ab | Cm | Db | Eb7", "Fm | Db | Ab | Eb | Fm | Db | Eb | Ab"
    soft = dict(R="..x..x", h="g.g.g.")
    bs, hp = bass("R.f.o.", .5, 2, .8), arp("012321", .5, 4)
    t.section(4, "Ab | Fm | Db | Eb", pad=pad(3, .5), harp=arp("012321", .5, 4), bub=noise_hits([(0, .1, .6), (5, .1, .5), (9, .1, .6)]))
    t.section(8, PA, lead=mel(A), harp=hp, pad=pad(3, .45), bass=bs, drums=drums(.5, **soft))
    t.section(8, PB, lead=mel(B), harp=hp, pad=pad(3, .4), voice=pad(4, .5, (0, 1, 2)), bass=bs, drums=drums(.5, **soft))
    t.section(8, PA, lead=mel(A), harp=hp, pad=pad(3, .45), voice=pad(4, .4, (0, 1, 2)), bass=bs, bub=noise_hits([(2, .1, .6), (14, .1, .5)]), drums=drums(.5, **soft))
    t.section(8, PB, lead=mel(B), harp=hp, pad=pad(3, .4), voice=pad(4, .5, (0, 1, 2)), bass=bs, drums=drums(.5, **soft))
    return t


# =============================================================================================
# 7. Iron Ridges — D harmonic minor, 138 BPM. Martial brass and grinding guitar.
# =============================================================================================
def t_iron():
    t = Track("iron", 138, 4, {
        "lead": fm("brass", .46, .10, (.75, .28, .12), 4), "guitar": fm("guitar", .34, -.30),
        "bass": fm("bass_grit", .48), "pad": fm("organ", .20), "harpsi": fm("harpsi", .22, .35),
        "drums": dr(.64), "rumble": nz("rumble", .14)}, ("D", "harmonic"))
    A = ("D5=1 D5=.5 F5=.5 A5=2 | G5=1 F5=1 E5=1 D5=1 | F5=1 Bb5=1 D6=2 | C#6=1 E6=1 A5=2 |"
         " D6=1 C6=.5 A5=.5 F5=1 A5=1 | G5=1 Bb5=1 D6=2 | D6=1 C6=.5 Bb5=.5 F5=1 D5=1 | C#6=1 E6=1 G6=1 E6=1")
    B = ("D6=2 Bb5=1 G5=1 | A5=2 F5=1 D5=1 | D6=1 F6=1 Bb5=2 | E6=1.5 C#6=.5 A5=2 |"
         " G5=1 Bb5=1 D6=1 G6=1 | F6=1.5 E6=.5 D6=1 A5=1 | C#6=1 E6=1 A6=2 | D6=1 A5=1 F5=1 D5=1")
    PA, PB = "Dm | Dm | Bb | A | Dm | Gm | Bb | A", "Gm | Dm | Bb | A | Gm | Dm | A | Dm"
    groove = dict(K="x.....x.x...x...", S="....x.......x...", h="x.x.x.x.x.x.x.x.")
    fill = dict(K="x.....x.x...x...", S="....x...x.xxxxxx", T="..........xx....", h="x.x.x.x.x.x.....")
    bs, gt = bass("RrRrRrRr", .5), stab("x.x.xx..", .5, 3, .55, .7, (0, 2))
    t.section(4, "Dm | Dm | Bb | A", pad=pad(2, .5), rumble=noise_hits([(0, 4, .6)]), bass=bass("R-------", .5),
              drums=drums(K="x...x...x...x...", S=".......x.......x"))
    t.section(8, PA, lead=mel(A), guitar=gt, bass=bs, pad=pad(3, .4), drums=[crash(.8), drums(fill=fill, **groove)])
    t.section(8, PB, lead=mel(B), guitar=gt, bass=bs, pad=pad(3, .4), harpsi=arp("0.2.4.2.", .5, 4), drums=drums(fill=fill, **groove))
    t.section(8, PA, lead=mel(A), guitar=gt, bass=bs, pad=pad(3, .4), harpsi=arp("0.2.4.2.", .5, 5), drums=[crash(.8), drums(fill=fill, **groove)])
    t.section(8, PB, lead=mel(B), guitar=gt, bass=bs, pad=pad(3, .4), harpsi=arp("0242 1242 0242 1242", .25, 4), drums=drums(fill=fill, **groove))
    return t


# =============================================================================================
# 8. Frost Lotus Marsh — C lydian, 92 BPM. Music-box over glassy pads, icy twinkles.
# =============================================================================================
def t_frost():
    t = Track("frost", 92, 4, {
        "lead": fm("celesta", .50, .10, (.75, .42, .24), 5), "bell": fm("bell", .26, -.40, (1.5, .35, .18)),
        "pad": fm("glass_pad", .32), "voice": fm("voice", .22, .1), "bass": fm("bass_soft", .42),
        "spark": psg("twinkle", .11, .5, (.75, .4, .26)), "drums": dr(.28)}, ("C", "lydian"))
    A = ("E5=1 G5=1 B5=1 G5=1 | F#5=1 A5=1 D6=2 | G5=1 B5=1 E6=1 B5=1 | C6=2 B5=1 G5=1 |"
         " A5=1 C6=1 E6=2 | F#6=1.5 E6=.5 D6=2 | B5=1 G5=1 E5=1 G5=1 | D6=1 F#6=1 B5=2")
    B = ("G6=1 E6=1 C6=2 | D6=1 F#6=1 B5=2 | C6=1 E6=1 A5=2 | B5=1 D6=1 G5=2 |"
         " E6=2 G6=1 B6=1 | A6=1 F#6=1 D6=2 | E6=1 G6=1 B5=1 G5=1 | F#5=1 A5=1 D6=2")
    PA, PB = "Cmaj7 | D | Em7 | Cmaj7 | Am7 | D | Em7 | Bm7", "Cmaj7 | Bm7 | Am7 | G | Cmaj7 | D | Em7 | D"
    soft = dict(R="....x.......x...", h="g.g.g.g.g.g.g.g.")
    bs, bl = bass("R..r..f.", .5, 2, .75), arp("0.2.3.2.", .5, 5)
    t.section(4, "Cmaj7 | D | Cmaj7 | D", pad=pad(3, .5), bell=bl, bass=bass("R-------", .5, 2, .75))
    t.section(8, PA, lead=mel(A), bell=bl, pad=pad(3, .5), bass=bs, spark=arp("......4.", .5, 6), drums=drums(**soft))
    t.section(8, PB, lead=mel(B), bell=bl, pad=pad(3, .45), voice=pad(4, .45, (0, 1, 2)), bass=bs, spark=arp("..4...5.", .5, 6), drums=drums(**soft))
    t.section(8, PA, lead=mel(A), bell=bl, pad=pad(3, .5), voice=pad(4, .4, (0, 1, 2)), bass=bs, spark=mel(A, .45, .8, 12), drums=drums(**soft))
    t.section(8, PB, lead=mel(B), bell=bl, pad=pad(3, .45), voice=pad(4, .45, (0, 1, 2)), bass=bs, spark=mel(B, .45, .8, 12), drums=drums(**soft))
    return t


# =============================================================================================
# 9. Storm Capes — C# minor, 164 BPM. Driving guitar and brass under rolling thunder.
# =============================================================================================
def t_storm():
    t = Track("storm", 164, 4, {
        "lead": fm("guitar", .44, .12, (.75, .28, .12), 3), "brass": fm("brass", .30, .3),
        "arp": fm("harpsi", .24, -.35), "bass": fm("bass_grit", .48), "pad": fm("strings", .28),
        "drums": dr(.64), "thunder": nz("rumble", .16)}, ("C#", "minor"))
    A = ("C#5=.5 E5=.5 G#5=.5 C#6=.5 B5=1 G#5=1 | A5=.5 C#6=.5 E6=.5 C#6=.5 A5=1 E5=1 | G#5=.5 B5=.5 E6=.5 G#6=.5 E6=1 B5=1 | D#6=.5 F#6=.5 B6=.5 F#6=.5 D#6=1 B5=1 |"
         " E6=1 C#6=1 G#5=1 C#6=1 | A5=1 C#6=1 E6=2 | F#6=1 A5=.5 C#6=.5 F#6=2 | D#6=1 B#5=1 F#5=1 G#5=1")
    B = ("E6=2 C#6=1 A5=1 | G#5=1 B5=1 E6=2 | A5=1 C#6=1 F#6=2 | F#6=1 D#6=1 B#5=2 |"
         " C#6=1.5 E6=.5 A6=2 | D#6=1 F#6=1 B6=2 | B#5=1 D#6=1 G#6=2 | C#6=1 G#5=1 E5=1 C#5=1")
    PA, PB = "C#m | A | E | B | C#m | A | F#m | G#7", "A | E | F#m | G#7 | A | B | G#7 | C#m"
    groove = dict(K="x.x...x.x.x...x.", S="....x.......x...", h="x.x.x.x.x.x.x.x.")
    fill = dict(K="x.x...x.x.x.....", S="....x...x.xxxxxx", T="..........xxxx..", h="x.x.x.x.x.x.....")
    bs, ar = bass("RrRrRrRr", .5), arp("0246 5642 0246 5642", .25, 4)
    t.section(4, "C#m | A | E | B", pad=pad(3, .5), thunder=noise_hits([(0, 4, .7), (8, 4, .6)]), bass=bass("R-------", .5),
              drums=drums(K="x...x...x...x...", S=".......x.......x"))
    t.section(8, PA, lead=mel(A), arp=ar, bass=bs, pad=pad(3, .4), drums=[crash(.9), drums(fill=fill, **groove)], thunder=noise_hits([(0, 3, .6)]))
    t.section(8, PB, lead=mel(B), brass=mel(B, .5, .94, -12), arp=ar, bass=bs, pad=pad(3, .4), drums=drums(fill=fill, **groove))
    t.section(8, PA, lead=mel(A), brass=stab("x...x...x...x...", .5, 3, .45, .9), arp=ar, bass=bs, pad=pad(3, .4), drums=[crash(.9), drums(fill=fill, **groove)], thunder=noise_hits([(0, 3, .6)]))
    t.section(8, PB, lead=mel(B), brass=mel(B, .5, .94, -12), arp=ar, bass=bs, pad=pad(3, .4), drums=drums(fill=fill, **groove), thunder=noise_hits([(28, 4, .5)]))
    return t


# =============================================================================================
# 10. Origin Peak — D major to B minor, 116 BPM. Grand pipe organ, brass fanfare, choir.
# =============================================================================================
def t_origin():
    t = Track("origin", 116, 4, {
        "lead": fm("brass", .48, .10, (.75, .28, .15), 4), "pipe": fm("pipe", .30, -.1), "voice": fm("voice", .30, .1),
        "pad": fm("strings", .30), "guitar": fm("guitar", .28, -.3), "bass": fm("bass_synth", .52),
        "harp": fm("pluck", .26, .35), "drums": dr(.52), "swish": nz("swish", .12)}, ("D", "major"))
    A = ("D5=1 F#5=1 A5=2 | E5=1 A5=1 C#6=2 | D6=1.5 B5=.5 F#5=2 | A5=1 C#6=1 F#6=2 |"
         " B5=1 D6=1 G6=2 | A5=1 D6=1 F#6=2 | G6=1.5 F#6=.5 E6=1 B5=1 | E6=1 C#6=1 A5=1 E5=1")
    B = ("B5=2 D6=1 F#6=1 | G6=1.5 F#6=.5 D6=2 | A5=1 D6=1 F#6=2 | E6=1.5 C#6=.5 A5=2 |"
         " D6=1 F#6=1 B6=2 | B5=1 D6=1 G6=2 | G6=1 E6=1 B5=1 G5=1 | C#6=1 E6=1 A6=2")
    PA, PB = "D | A/C# | Bm | F#m | G | D/F# | Em7 | A", "Bm | G | D | A | Bm | G | Em | A"
    groove = dict(K="x.....x.x.......", S="........x.......", L="..x.....x.....x.", h="x.x.x.x.x.x.x.x.")
    fill = dict(K="x.....x.x.......", S="....x...x.xxxxxx", T="..........xxxx..", h="x.x.x.x.x.x.....")
    bs, hp = bass("R..r.f.o", .5), arp("0123 2123 0123 2123", .25, 4)
    t.section(4, "D | A/C# | Bm | G", pipe=pad(3, .6), pad=pad(3, .4), swish=noise_hits([(0, 4, .6)]), bass=bass("R-------", .5),
              drums=drums(L="x.......x.......", R="..x...x...x...x."))
    t.section(8, PA, lead=mel(A), pipe=pad(3, .5), pad=pad(3, .4), harp=hp, bass=bs, drums=[crash(.9), drums(fill=fill, **groove)])
    t.section(8, PB, lead=mel(B), pipe=pad(3, .5), pad=pad(3, .4), voice=pad(4, .5, (0, 1, 2)), harp=hp, bass=bs, drums=drums(fill=fill, **groove))
    t.section(8, PA, lead=mel(A), voice=mel(A, .5, .96, 12), pipe=pad(3, .55), pad=pad(3, .4), guitar=stab("x.x.x.x.", .5, 3, .5, .7, (0, 2)), harp=hp, bass=bs,
              drums=[crash(.9), drums(fill=fill, **groove)])
    t.section(8, PB, lead=mel(B), voice=mel(B, .5, .96, 12), pipe=pad(3, .55), pad=pad(3, .4), guitar=stab("x.x.x.x.", .5, 3, .5, .7, (0, 2)), harp=hp, bass=bs,
              drums=[crash(.9), drums(fill=fill, **groove)], swish=noise_hits([(28, 4, .6)]))
    return t


# =============================================================================================
# 11. Wings Over the World (flight) — D lydian/major, 144 BPM. Soaring lead, shimmering arpeggios.
# =============================================================================================
def t_wings():
    t = Track("wings", 144, 4, {
        "lead": fm("synth_lead", .50, .05, (.75, .36, .22), 3), "arp": fm("pluck", .30, -.45),
        "psgl": psg("arp", .12, -.6), "psgr": psg("arp", .12, .6), "pad": fm("strings", .34),
        "voice": fm("voice", .22, 0), "brass": fm("brass", .28, .25), "bass": fm("bass_synth", .50),
        "drums": dr(.46), "wind": nz("wind", .14, .2)}, ("D", "lydian"))
    A = ("A5=2 D6=1 F#6=1 | E6=1.5 B5=.5 G#5=2 | B5=1 D6=1 G6=2 | F#6=2 A6=2 |"
         " A5=1 D6=1 F#6=1 A6=1 | G#6=1.5 F#6=.5 E6=2 | D6=1 G6=1 B6=2 | E6=1 C#6=1 A5=2")
    B = ("F#6=2 D6=1 B5=1 | B5=1 D6=1 G6=2 | A5=1 D6=1 F#6=2 | E6=2 C#6=1 A5=1 |"
         " D6=1 F#6=1 B6=2 | D6=1.5 B5=.5 G5=2 | G#5=1 B5=1 E6=2 | E6=1 A6=1 C#7=2")
    PA, PB = "D | E | G | D | D | E | G | A", "Bm | G | D | A | Bm | G | E | A"
    groove = dict(K="x...x...x...x...", S="....x.......x...", h="..x...x...x...x.", R="x.x.x.x.x.x.x.x.")
    fill = dict(K="x...x...x...x...", S="....x...x.xxxxxx", h="..x...x...x...x.", T="..........xxxx..")
    bs = bass("RrRoRrRo", .5)
    fast_l = arp("0 . 2 . 4 . 2 . 0 . 2 . 4 . 5 .".replace(" ", ""), .25, 5)
    fast_r = arp(". 1 . 3 . 5 . 3 . 1 . 3 . 5 . 4".replace(" ", ""), .25, 5)
    ar = arp("0 2 4 2 3 2 4 2".replace(" ", ""), .5, 4)
    t.section(4, "D | E | G | A", pad=pad(3, .5), wind=noise_hits([(0, 4, .7), (8, 4, .6)]), arp=arp("0123", .5, 4), psgl=arp("..4...5.", .5, 6),
              drums=drums(R="x.x.x.x.x.x.x.x.", h="..x...x...x...x."))
    t.section(8, PA, lead=mel(A), arp=ar, psgl=fast_l, psgr=fast_r, pad=pad(3, .5), bass=bs, drums=[crash(.9), drums(fill=fill, **groove)])
    t.section(8, PB, lead=mel(B), arp=ar, psgl=fast_l, psgr=fast_r, pad=pad(3, .5), voice=pad(4, .5, (0, 1, 2)), bass=bs, drums=drums(fill=fill, **groove))
    t.section(8, PA, lead=mel(A), voice=mel(A, .5, .96, 12), arp=ar, psgl=fast_l, psgr=fast_r, pad=pad(3, .5), bass=bs, brass=stab("x...x...x...x...", .5, 3, .4, .9),
              drums=[crash(.9), drums(fill=fill, **groove)], wind=noise_hits([(0, 4, .5)]))
    t.section(8, PB, lead=mel(B), voice=mel(B, .5, .96, 12), arp=ar, psgl=fast_l, psgr=fast_r, pad=pad(3, .5), bass=bs, brass=stab("x...x...x...x...", .5, 3, .4, .9),
              drums=[crash(.9), drums(fill=fill, **groove)], wind=noise_hits([(28, 4, .6)]))
    return t


# =============================================================================================
# 11. Lumera Sky Isles — D lydian, 120 BPM. Bright flute and bells drifting over cloud islands.
# =============================================================================================
def t_sky():
    t = Track("sky", 120, 4, {
        "lead": fm("flute", .52, .10, (.75, .40, .22), 4), "bell": fm("bell", .26, -.40, (1.5, .4, .20)),
        "pad": fm("glass_pad", .30), "bass": fm("bass_soft", .46), "spark": psg("twinkle", .12, .5, (.75, .4, .3)),
        "drums": dr(.34)}, ("D", "lydian"))
    A = ("F#5=1 A5=1 D6=2 | C#6=1 B5=1 A5=2 | G#5=1 B5=1 E6=2 | D6=1 C#6=1 B5=2 |"
         " F#5=1 A5=1 D6=1 F#6=1 | E6=2 C#6=2 | B5=1 A5=1 G#5=1 B5=1 | A5=4")
    B = ("A5=2 F#5=2 | B5=2 D6=2 | C#6=1 E6=1 G#6=2 | F#6=2 D6=2 |"
         " E6=1.5 D6=.5 C#6=1 B5=1 | A5=1 B5=1 C#6=2 | D6=1 F#6=1 A6=2 | A6=4")
    PA, PB = "D | A | E | Bm | Bm | A | E | D", "Bm | A | E | F#m | Bm | A | E | D"
    groove = dict(K="x.......x.......", S="....x.......x...", h="x.x.x.x.x.x.x.x.")
    bs, bl = bass("R..r..f.", .5, 2, .8), arp("0.2.4.2.", .5, 5)
    t.section(4, "D | A | E | Bm", pad=pad(3, .5), bell=bl, bass=bass("R-------", .5, 2, .8))
    t.section(8, PA, lead=mel(A), bell=bl, pad=pad(3, .45), bass=bs, spark=arp("......4.", .5, 6), drums=drums(**groove))
    t.section(8, PB, lead=mel(B), bell=bl, pad=pad(3, .45), bass=bs, spark=arp("..4...5.", .5, 6), drums=drums(**groove))
    t.section(8, PA, lead=mel(A), bell=bl, pad=pad(3, .45), bass=bs, spark=mel(A, .45, .8, 12), drums=drums(**groove))
    t.section(8, PB, lead=mel(B), bell=bl, pad=pad(3, .45), bass=bs, spark=mel(B, .45, .8, 12), drums=drums(**groove))
    return t


# =============================================================================================
# 12. Tarnus Ember Deep — D minor, 144 BPM. Brass and grinding bass in the volcano.
# =============================================================================================
def t_deep():
    t = Track("deep", 144, 4, {
        "lead": fm("brass", .46, .12, (.75, .30, .14), 4), "harpsi": fm("harpsi", .30, -.35, None, 3),
        "gtr": fm("guitar", .30, .3), "bass": fm("bass_grit", .54), "pad": fm("organ", .20),
        "spark": psg("lead", .10, .4), "drums": dr(.60)}, ("D", "minor"))
    A = ("D5=.5 F5=.5 A5=1 D6=2 | C6=1 Bb5=1 A5=2 | G5=.5 Bb5=.5 D6=1 C6=1 Bb5=1 | A5=2 G5=1 F5=1 |"
         " D5=.5 F5=.5 A5=1 D6=1 F6=1 | E6=1 D6=1 C6=2 | Bb5=1 C6=1 D6=1 E6=1 | D6=3 A5=1")
    B = ("F6=1 E6=1 D6=2 | Bb5=1 D6=1 F6=2 | E6=1 G6=1 C6=2 | A5=1 C6=1 E6=2 |"
         " D6=.5 F6=.5 A6=1 G6=1 F6=1 | E6=2 D6=1 C6=1 | Bb5=1 D6=1 G6=1 F6=1 | D6=4")
    PA, PB = "Dm | Bb | Gm | C | Dm | Bb | Gm | Dm", "Dm | Bb | C | Am | Dm | Bb | Gm | Dm"
    groove = dict(K="x.....x.x.x.....", S="....x.......x...", h="x.x.x.x.x.x.x.x.")
    fill = dict(K="x.....x.x.x.....", S="....x...x.xxxxxx", T="..........xx....", h="x.x.x.x.x.x.....")
    bs, hs = bass("RrRoRrRo", .5), arp("0242 1242 0242 1242", .25, 4)
    t.section(4, "Dm | Bb | Gm | C", harpsi=arp("0242 1242 0242 1242", .25, 4), pad=pad(3, .5), bass=bass("R-------", .5),
              drums=drums(K="x...x...x...x...", h="x.x.x.x.x.x.x.x."))
    t.section(8, PA, lead=mel(A), harpsi=hs, bass=bs, pad=pad(3, .4), gtr=stab("x.......", 1, 3, .5, .9), drums=[crash(.8), drums(fill=fill, **groove)])
    t.section(8, PB, lead=mel(B), harpsi=hs, bass=bs, pad=pad(3, .4), gtr=stab("x.......", 1, 3, .5, .9), drums=drums(fill=fill, **groove))
    t.section(8, PA, lead=mel(A), spark=mel(A, .45, .8, 12), harpsi=hs, bass=bs, pad=pad(3, .4), drums=[crash(.8), drums(fill=fill, **groove)])
    t.section(8, PB, lead=mel(B), spark=mel(B, .45, .8, 12), harpsi=hs, bass=bs, pad=pad(3, .4), gtr=stab("x.......", 1, 3, .5, .9), drums=drums(fill=fill, **groove))
    return t


# =============================================================================================
# 13. Colora Sunken Reach — E minor, 72 BPM. Slow choir and bells in deep water.
# =============================================================================================
def t_deepsea():
    t = Track("deepsea", 72, 4, {
        "lead": fm("bell", .50, .10, (.75, .42, .24), 4), "harp": fm("pluck", .26, -.35, None, 3),
        "voice": fm("voice", .30, -.10), "pad": fm("glass_pad", .30), "bass": fm("bass_soft", .46),
        "bub": nz("bubble", .10, .3), "drums": dr(.22)}, ("E", "minor"))
    A = ("B4=1 E5=1 G5=2 | F#5=1 E5=1 D5=2 | C5=1 E5=1 G5=2 | B4=2 A4=1 B4=1 |"
         " E5=1 G5=1 B5=2 | A5=1 G5=1 F#5=2 | E5=1 D5=1 C5=1 D5=1 | E5=4")
    B = ("G5=2 B5=2 | A5=1 F#5=1 D5=2 | E5=1 G5=1 C6=2 | B5=2 G5=2 |"
         " A5=1 C6=1 E6=2 | D6=1 B5=1 F#5=2 | G5=1 A5=1 B5=1 C6=1 | B5=4")
    PA, PB = "Em | Em | C | G | Em | D | C | Em", "Em | D | C | G | Am | Bm | C | Em"
    soft = dict(R="....x.......x...", h="g.g.g.g.g.g.g.g.")
    bs, hp = bass("R..r..f.", .5, 2, .8), arp("0.2.4.2.", .5, 4)
    t.section(4, "Em | Em | C | G", pad=pad(3, .5), harp=hp, bub=noise_hits([(0, .1, .6), (5, .1, .5), (9, .1, .6)]))
    t.section(8, PA, lead=mel(A), harp=hp, pad=pad(3, .45), bass=bs, drums=drums(**soft))
    t.section(8, PB, lead=mel(B), harp=hp, pad=pad(3, .4), voice=pad(4, .5, (0, 1, 2)), bass=bs, drums=drums(**soft))
    t.section(8, PA, lead=mel(A), harp=hp, pad=pad(3, .45), voice=pad(4, .4, (0, 1, 2)), bass=bs, bub=noise_hits([(2, .1, .6), (14, .1, .5)]), drums=drums(**soft))
    t.section(8, PB, lead=mel(B), harp=hp, pad=pad(3, .4), voice=pad(4, .5, (0, 1, 2)), bass=bs, drums=drums(**soft))
    return t



# =============================================================================================
# 14. Dragon Tree Isle — D dorian, 84 BPM. Warm, ancient grove: flute over a soft harp and strings.
# =============================================================================================
def t_grove():
    t = Track("grove", 84, 4, {
        "lead": fm("flute", .50, .10, (.75, .40, .22), 4), "harp": fm("harpsi", .26, -.35, (.75, .3, .2), 3),
        "pad": fm("strings", .30), "bass": fm("bass_soft", .42), "bell": fm("bell", .18, .4, (1.5, .35, .18)), "drums": dr(.18)}, ("D", "dorian"))
    A = ("D5=1 F5=1 A5=2 | G5=1 F5=1 E5=2 | D5=1 F5=1 B5=1 A5=1 | G5=2 E5=2 |"
         " F5=1 A5=1 C6=2 | B5=1 A5=1 G5=2 | E5=1 G5=1 A5=1 F5=1 | D5=4")
    B = ("A5=2 F5=2 | G5=1 B5=1 D6=2 | C6=1 B5=1 A5=2 | G5=1 A5=1 B5=2 |"
         " C6=2 E6=2 | D6=1 C6=1 B5=2 | A5=1 G5=1 F5=1 E5=1 | D5=4")
    PA, PB = "Dm | G | C | Dm | F | C | G | Dm", "Dm | G | C | G | F | C | G | Dm"
    soft = dict(R="x.......x.......", h="..g...g...g...g.")
    bs, hs = bass("R--r----", .5, 2, .7), arp("0.2.3.2.", .5, 4)
    t.section(4, "Dm | G | C | Dm", pad=pad(3, .5), harp=hs, bass=bass("R-------", .5, 2, .7))
    t.section(8, PA, lead=mel(A), harp=hs, pad=pad(3, .45), bass=bs, drums=drums(**soft))
    t.section(8, PB, lead=mel(B), harp=hs, pad=pad(3, .45), bass=bs, bell=arp("..4...5.", .5, 6), drums=drums(**soft))
    t.section(8, PA, lead=mel(A), harp=hs, pad=pad(3, .45), bass=bs, bell=mel(A, .4, .8, 12), drums=drums(**soft))
    t.section(8, PB, lead=mel(B), harp=hs, pad=pad(3, .45), bass=bs, bell=mel(B, .4, .8, 12), drums=drums(**soft))
    return t


# =============================================================================================
# 15. Valhalla Heights — A minor, 98 BPM. Brass and choir over a slow war drum, snow and iron.
# =============================================================================================
def t_valhalla():
    t = Track("valhalla", 98, 4, {
        "lead": fm("brass", .46, .10, (.75, .35, .18), 4), "horn": fm("horn", .28, -.3, (.75, .3, .2), 3),
        "pad": fm("voice", .30), "str": fm("strings", .22), "bass": fm("bass_grit", .48), "drums": dr(.46)}, ("A", "minor"))
    A = ("A4=1 C5=1 E5=2 | D5=1 C5=1 B4=2 | C5=1 E5=1 A5=2 | G5=2 E5=2 |"
         " F5=1 A5=1 C6=2 | B5=1 A5=1 G5=2 | E5=1 G5=1 B5=1 G5=1 | A5=4")
    B = ("E6=2 C6=1 A5=1 | D6=2 B5=2 | C6=1 E6=1 G6=2 | F6=2 D6=2 |"
         " E6=1 D6=1 C6=1 B5=1 | A5=2 C6=2 | B5=1 D6=1 E6=1 G5=1 | A5=4")
    PA, PB = "Am | G | F | Em | Dm | Am | F | Am", "Am | G | F | Dm | Am | F | G | Am"
    war = dict(K="x.......x...x...", S="........x.......", T="..x.......x.....", h="x...x...x...x...")
    bs = bass("R--r--R-", .5, 2, .85)
    t.section(4, "Am | G | F | Em", pad=pad(3, .5), bass=bass("R-------", .5, 2, .85), drums=drums(K="x.......x.......", h="x...x...x...x..."))
    t.section(8, PA, lead=mel(A), horn=stab("x.......", 1, 3, .5, .9), pad=pad(3, .45), bass=bs, drums=[crash(.8), drums(**war)])
    t.section(8, PB, lead=mel(B), horn=stab("x.......", 1, 3, .5, .9), pad=pad(3, .45), str=pad(4, .4), bass=bs, drums=drums(**war))
    t.section(8, PA, lead=mel(A), horn=stab("x.......", 1, 3, .5, .9), pad=pad(3, .45), str=pad(4, .4), bass=bs, drums=[crash(.8), drums(**war)])
    t.section(8, PB, lead=mel(B), horn=stab("x.......", 1, 3, .5, .9), pad=pad(3, .45), str=pad(4, .4), bass=bs, drums=drums(**war))
    return t


# =============================================================================================
# 16. Boss fight — D minor, 152 BPM. Played while a boss is close: brass stabs and a pounding kit.
# =============================================================================================
def t_boss():
    t = Track("boss", 152, 4, {
        "lead": fm("brass", .48, .10, (.75, .30, .14), 4), "harpsi": fm("harpsi", .28, -.35, None, 3),
        "gtr": fm("guitar", .30, .3), "bass": fm("bass_grit", .56), "pad": fm("organ", .20), "drums": dr(.66)}, ("D", "minor"))
    A = ("D5=.5 D5=.5 F5=1 A5=.5 G5=.5 F5=1 | E5=1 D5=1 C5=2 | D5=.5 D5=.5 F5=1 A5=1 C6=1 | Bb5=2 A5=2 |"
         " G5=.5 A5=.5 Bb5=1 A5=1 G5=1 | F5=1 E5=1 D5=2 | C5=1 E5=1 G5=1 Bb5=1 | A5=4")
    PA = "Dm | Bb | Gm | A | Dm | Bb | C | A"
    groove = dict(K="x...x...x..x....", S="....x.......x...", h="x.x.x.x.x.x.x.x.")
    fill = dict(K="x...x...x..x....", S="....x...x.xxxxxx", T="..........xx....", h="x.x.x.x.x.x.....")
    bs, hs = bass("RrRoRrRo", .5), arp("0242 1242 0242 1242", .25, 4)
    t.section(4, "Dm | Bb | Gm | A", harpsi=hs, pad=pad(3, .5), bass=bass("R-------", .5), drums=drums(K="x...x...x...x...", h="x.x.x.x.x.x.x.x."))
    for _ in range(4):
        t.section(8, PA, lead=mel(A), harpsi=hs, bass=bs, pad=pad(3, .4), gtr=stab("x.......", 1, 3, .5, .9), drums=[crash(.8), drums(fill=fill, **groove)])
    return t


# =============================================================================================
# 17. Night — A minor (aeolian), 58 BPM. No drums: warm pad, sparse harp and a lone soft flute, for calm nights.
# =============================================================================================
def t_night():
    t = Track("night", 58, 4, {
        "lead": fm("flute", .34, .12, (.9, .5, .3), 4), "harp": fm("harpsi", .20, -.3, (.9, .4, .3), 3),
        "pad": fm("strings", .30), "bass": fm("bass_soft", .30), "bell": fm("bell", .14, .4, (1.8, .4, .2))}, ("A", "minor"))
    A = ("E5=2 C5=2 | D5=3 B4=1 | C5=2 E5=2 | A4=4 |"
         " F5=2 E5=2 | D5=2 C5=2 | B4=2 E5=2 | A4=4")
    B = ("A5=3 G5=1 | E5=4 | F5=2 A5=2 | E5=4 |"
         " D5=2 F5=2 | C5=2 E5=2 | B4=2 G4=2 | A4=4")
    PA, PB = "Am | G | F | Am | Dm | C | E | Am", "Am | Em | F | C | Dm | Am | E | Am"
    hs, bs = arp("0.2.1.2.", .5, 4), bass("R-------", .5, 2, .6)
    t.section(4, "Am | G | F | E", pad=pad(3, .5), bell=arp("..4.....", .5, 6))
    t.section(8, PA, lead=mel(A), harp=hs, pad=pad(3, .5), bass=bs)
    t.section(8, PB, lead=mel(B), harp=hs, pad=pad(3, .5), bass=bs, bell=arp("..4...5.", .5, 6))
    t.section(8, PA, lead=mel(A), harp=hs, pad=pad(3, .5), bass=bs, bell=mel(A, .4, .8, 12))
    return t


TRACKS = {
    "map_1": t_emerald, "map_2": t_coral, "map_3": t_pine, "map_4": t_ember, "map_5": t_mist,
    "map_6": t_reefs, "map_7": t_iron, "map_8": t_frost, "map_9": t_storm, "map_10": t_origin,
    "map_11": t_sky, "map_12": t_deep, "map_13": t_deepsea,
    "grove": t_grove, "valhalla": t_valhalla, "boss": t_boss,
    "flight": t_wings, "night": t_night,
}
TITLES = {
    "map_1": "Emerald Reach", "map_2": "Coral Shore", "map_3": "Pine Highlands", "map_4": "Ember Isles",
    "map_5": "Mistwood Vale", "map_6": "Sunken Reefs", "map_7": "Iron Ridges", "map_8": "Frost Lotus Marsh",
    "map_9": "Storm Capes", "map_10": "Origin Peak", "map_11": "Lumera Sky Isles", "map_12": "Tarnus Ember Deep", "map_13": "Colora Sunken Reach", "grove": "Dragon Tree Grove", "valhalla": "Valhalla Heights", "boss": "Boss Fight", "night": "Quiet Night", "flight": "Wings Over the World",
}
