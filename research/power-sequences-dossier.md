# Power sequences dossier

What real displays do when they are switched on and off, and how that maps to
the power sequences in `templates/phosphor-state.glsl.tmpl`.

Each fact is marked with the kind of source behind it:

- **[M]** manufacturer manual, application note or trade journal
- **[P]** patent
- **[F]** repair FAQ
- **[A]** anecdote from a forum, kept only where several accounts agree or
  where a stronger source gives the mechanism
- **[D]** derived from circuit physics, with no account of the picture found

## Switching off a raster tube

| Fact | Source |
|---|---|
| The EHT capacitance keeps its charge after switch-off and the cathode stays hot, so electrons go on landing. With no deflection left they hit the centre as a bright spot "of diminishing luminance". | [M] 1 |
| In most valve receivers the vertical oscillator is fed from the line stage boost supply, so losing the line stage stops the frame scan. | [M] 1 |
| Frame collapse is immediate at switch-off and the spot follows a fraction of a second later. The spot defocuses and fades over several seconds. Early sets (Pye, 1951) had a very intense one. | [A] 2 |
| Some colour sets show three coloured circles instead of one. They are images of the three hot cathodes and can last minutes. | [A] 2, [F] 3 |
| Makers removed the spot by driving the tube hard on, which empties the EHT while there is still some scan. | [M] 1 |
| Depending on the design, the result is a white flash or a bright line. | [F] 4, [A] 5 |
| A Thomson design of about 1990 keeps the line scan running for about 121 ms while the raster shrinks, with the green gun held on to drain the EHT. The picture itself may be black, so it cannot be relied on to do this. | [P] 6 |
| Other late sets blank the guns at once and let the EHT decay behind a dark screen. | [F] 4 |
| An Apple II monochrome monitor shows a bright centre spot for several seconds after switch-off. Its schematic has no EHT bleeder and no grid cut-off. | [A] 7 |
| Valve colour sets lose the spot sooner than monochrome ones, and a data monitor's frame scan stops between two fields. | [D] |

## Switching on a raster tube

| Fact | Source |
|---|---|
| Cathodes of the 1960s and early 1970s took 20 to 30 seconds to give a picture. A low-mass cathode patented in 1976 gives a visible raster in about 6 seconds. | [P] 8 |
| The EHT rectifier heater is fed by the line output stage, so it starts after the valves. | [D] |
| A flyback EHT supply cannot make EHT before the line scan runs, so an undeflected dot at switch-on is not possible on these sets. No account of one was found, and none of a line opening into a picture on a healthy set. | [D] |
| Width follows line drive over the square root of EHT. Both are low in a cold valve set, which gives a narrow, soft, dim picture that fills out. | [D] |
| A broadcast set with valve oscillators rolls until the frame oscillator is warm enough to lock. | [D] |
| Automatic bias loops are held to half range for the first 8 to 10 seconds, while the tube warms. | [P] 8a |
| Sets without one show a colour cast until the guns agree. Late grille sets come up quickly and balanced. | [D] |
| Automatic degaussing reached the industry in 1964 and runs each time the set is switched on. Before that a serviceman did it. | [M] 9 |
| A thermistor ramps the coil current down. It has to cool for about 20 minutes before the coil can do its full work again. | [F] 10 |
| The shake is mostly over before a cold tube lights. | [D] |

## Displays that are not raster tubes

| Display | Fact | Source |
|---|---|---|
| XY monitor (Atari colour and monochrome) | A spot killer senses missing deflection and turns the beam off. On the monochrome type a capacitor also holds the cathode voltage up during power-down to prevent a burn. EHT comes from a free-running oscillator. | [M] 11, 12 |
| Vectrex | A faint dot is left after switch-off. | [D] |
| Storage tube (Tektronix 4010) | "The display screen attains a 'fully written' condition at turn-on. The screen must be erased before entering any data." The face is bright about 30 seconds after switch-on, then PAGE erases it. | [M] 13 |
| Storage tube, off | The flood guns hold the stored image. Without them it is lost. The speed of the fade is an estimate. | [D] |
| Plasma panel | No cathode and no deflection. Some drivers run a short erase discharge before power is cut, so no old image appears at the next switch-on. Switch-on delay is an estimate. | [P] 14, [D] |
| Electrostatic scope tube | Deflection goes as 1/V, so the trace grows slightly while the accelerating voltage falls. | [D] |

## How a preset chooses its sequence

No preset names a sequence. The shader works it out:

| Property | What it decides |
|---|---|
| `phosphor`, `vector_mode`, `geom_mode` | Raster tube, XY tube, instrument tube, storage tube or plasma panel |
| `era` | Valve, early solid state or late regulated supply |
| monochrome or colour | Degaussing, three separate guns, whether the EHT is dumped |
| `curve_radius` | Age of the tube: longer heating, a longer dot, and no built-in degaussing on colour tubes rounder than 1.8 |
| `hv_breathing` | EHT regulation: size settling, length of the flash, and whether a late set blanks cleanly or shrinks |
| `mask_type` | Gun layout of the coloured spots, and clean blanking on late grille tubes |
| `interlace` | Broadcast sets pull in vertical sync while warming. Monitors do not. |
| `burnin_vintage` | A tired cathode lights late, unevenly and out of focus |
| phosphor decay and `persistence` | How long the line, the dot and the old picture stay |
| `warmup_time_scale` | Heating and cooling. The collapse always runs in real time. |

The order in which the three guns warm is fixed for each preset. Each switch
operation also varies by a few per cent.

## Approximations

- `curve_radius` stands in for the age of the set. A portable with flat glass
  would be read as newer than it is.
- The operator's PAGE key on a storage tube is pressed automatically.
- Switching back on within seconds resumes the warm-up where the cathode has
  cooled to. The cooling time is an estimate.
- The dossier on vector rendering calls collapse to a dot more authentic on a
  vector monitor. The monitor manuals describe a circuit that prevents it, and
  the sequence follows the manuals.

## Each set's own values

Every preset now writes its power behaviour out in full, so that a set can be
adjusted without reading the shader. The values below are the ones the shader
derives from the set's technology, era, phosphor, curvature and wear; a preset
that leaves them at zero or `auto` gets the same result. FIRST LIGHT is the time
from the switch to the first visible light, FULL PICTURE the further time to
full brightness, both at a WARM-UP RATE of 1. TUBE AGE is the age of the tube's
design, from 0 for the flat glass of the 1990s to 1 for the round tubes of about
1950, and lengthens the times and the switch-off dot of older designs. Automatic
degaussing is fitted to colour sets with a tube younger than about 1964 and is
absent from monochrome sets, whose tube has no shadow mask to magnetise.

| Preset | Display | ERA | Tube age | First light | Full picture | Switch-off | Degauss at on |
|---|---|---|---|---|---|---|---|
| `amdek-video300-1982` | raster | ss80s | 0.55 | 8 s | 6 s | hold | off |
| `amdek-video300a-1983` | raster | ss80s | 0.55 | 8 s | 6 s | hold | off |
| `apple-monitor-iii-1980` | raster | ss80s | 0.55 | 8 s | 6.5 s | hold | off |
| `applecolor-rgb-1987` | raster | modern90s | 0.00 | 4 s | 1 s | blank | on |
| `asteroids-dvg-1979` | xy | tube60s | 0.00 | 8.5 s | 6.5 s | auto | off |
| `bw-tv-p4` | raster | tube60s | 0.30 | 14 s | 9.5 s | dot | off |
| `commodore-1084-1988` | raster | modern90s | 0.10 | 3 s | 2.5 s | blank | on |
| `commodore-1702-1983` | raster | ss80s | 0.30 | 7 s | 5 s | dump | on |
| `conrac-reference-1978` | raster | ss80s | 0.00 | 7 s | 5 s | dump | on |
| `consumer-slot-tv` | raster | ss80s | 0.00 | 7 s | 5 s | dump | on |
| `delta-arcade` | raster | tube60s | 0.20 | 13 s | 9 s | dot | on |
| `electrohome-g07-1981` | raster | ss80s | 0.55 | 8.5 s | 7 s | dump | on |
| `hitachi-19in-1980` | raster | ss80s | 0.30 | 7 s | 5 s | dump | on |
| `ibm-5151-mda-1981` | raster | ss80s | 0.30 | 8 s | 6.5 s | hold | off |
| `ibm-5153-cga-1983` | raster | ss80s | 0.30 | 7 s | 5 s | dump | on |
| `ibm-8513-vga-1987` | raster | modern90s | 0.00 | 3 s | 2.5 s | blank | on |
| `ibm5151-green` | raster | ss80s | 0.00 | 7 s | 5 s | hold | off |
| `ikegami-htm1990r-2003` | raster | modern90s | 0.00 | 3 s | 2.5 s | blank | on |
| `lowend-igpu` | raster | modern90s | 0.00 | 3 s | 2.5 s | blank | on |
| `lunar-lander-1979` | xy | tube60s | 0.00 | 8 s | 6 s | auto | off |
| `macintosh-128k-1984` | raster | ss80s | 0.00 | 8 s | 6 s | hold | off |
| `mil-ppi-radar-p7` | instrument | tube60s | 1.00 | 19.5 s | 14 s | auto | off |
| `nec-jc1201-1981` | raster | ss80s | 0.55 | 7 s | 5 s | dump | on |
| `nec-multisync-1986` | raster | modern90s | 0.10 | 3 s | 2.5 s | blank | on |
| `panasonic-edtv-2000` | plasma | modern90s | 0.00 | 7 s | 0.12 s | auto | off |
| `panasonic-zt60-2013` | plasma | modern90s | 0.00 | 7 s | 0.12 s | auto | off |
| `paperwhite` | raster | modern90s | 0.00 | 3 s | 2.5 s | blank | off |
| `pioneer-kuro-2008` | plasma | modern90s | 0.00 | 7 s | 0.12 s | auto | off |
| `radar-p7` | instrument | tube60s | 0.00 | 12 s | 8 s | auto | off |
| `rca-ct100-1954` | raster | tube60s | 1.00 | 18 s | 13 s | dot | off |
| `rca-tm21-broadcast-1965` | raster | tube60s | 0.90 | 17.5 s | 12.5 s | dot | off |
| `rca-xl100-1971` | raster | ss80s | 0.70 | 7 s | 5 s | dump | on |
| `sanyo-21t50-1978` | raster | ss80s | 0.55 | 7 s | 5 s | dump | on |
| `smartdark-creme` | raster | modern90s | 0.00 | 4 s | 1 s | blank | on |
| `sony-bvm-d24-2000` | raster | modern90s | 0.00 | 4 s | 1 s | blank | on |
| `sony-gdm-fw900-2000` | raster | modern90s | 0.00 | 4 s | 1 s | blank | on |
| `sony-kv1210-trinitron-1969` | raster | tube60s | 0.00 | 12 s | 8 s | dot | on |
| `sony-kv1926-1975` | raster | ss80s | 0.00 | 7 s | 5 s | dump | on |
| `sony-pvm1954q-1990` | raster | modern90s | 0.00 | 4 s | 1 s | blank | on |
| `sony-tv8-301w-1960` | raster | ss80s | 0.90 | 7 s | 5 s | hold | off |
| `starwars-amplifone-1983` | xy | ss80s | 0.00 | 7.5 s | 5.5 s | auto | on |
| `tandy-cm11-1988` | raster | modern90s | 0.30 | 3 s | 2.5 s | blank | on |
| `tandy-cm5-1987` | raster | modern90s | 0.45 | 3 s | 2.5 s | blank | on |
| `tandy-vm5-green-1988` | raster | modern90s | 0.45 | 3.5 s | 2.5 s | blank | off |
| `tek4010-storage` | storage | modern90s | 0.00 | 16 s | 10 s | auto | off |
| `tek4014-storage` | storage | modern90s | 0.00 | 16 s | 10 s | auto | off |
| `tek4054-opt31` | storage | modern90s | 0.00 | 16 s | 10 s | auto | off |
| `tektronix-465-scope` | instrument | ss80s | 0.00 | 7.5 s | 5.5 s | auto | off |
| `tempest-wg6100-1981` | xy | ss80s | 0.00 | 7.5 s | 5.5 s | auto | on |
| `terminal-green-p31` | raster | modern90s | 0.00 | 3 s | 2.5 s | blank | off |
| `toshiba-blackstripe-1976` | raster | ss80s | 0.55 | 7 s | 5 s | dump | on |
| `trinitron-pvm` | raster | modern90s | 0.00 | 4 s | 1 s | blank | on |
| `trs80-model1-1977` | raster | ss80s | 0.70 | 7.5 s | 5.5 s | hold | off |
| `vector-p31-scope` | instrument | tube60s | 0.00 | 12 s | 8 s | auto | off |
| `vectrex-1982` | xy | tube60s | 0.30 | 7.5 s | 5.5 s | auto | off |
| `vt-amber` | raster | ss80s | 0.00 | 7 s | 5 s | hold | off |
| `wells-gardner-k4600-1979` | raster | ss80s | 0.70 | 8.5 s | 7 s | dump | on |
| `what-if-crts-won-2026` | raster | modern90s | 0.00 | 4 s | 1 s | blank | on |
| `wornout-office` | raster | ss80s | 0.00 | 10 s | 9 s | dump | on |
| `zenith-chromacolor-1971` | raster | tube60s | 0.70 | 16 s | 11.5 s | dot | on |
| `zenith-porthole-1949` | raster | tube60s | 1.00 | 18 s | 13 s | dot | off |
| `zenith-system3-1978` | raster | ss80s | 0.30 | 7 s | 5 s | dump | on |

## Sources

1. C. E. Longhurst, "Elimination of switch-off spots in TV receivers",
   Mullard Technical Communications 66, August 1963, pages 170 to 172.
   https://frank.pocnet.net/other/Mullard/MullardTechnicalCommunications_66_1963-08.pdf
2. https://golbornevintageradio.co.uk/forum/showthread.php?tid=8598
3. https://repairfaq.org/samnew/tvfaq/tvslolatva.htm
4. https://repairfaq.org/samnew/tvfaq/tvcbspo.htm
5. https://www.radios-tv.co.uk/community/black-white-tvs/white-spot-on-the-screen-when-turning-of-tv-what-make/
6. US patent 5184225. https://patents.google.com/patent/US5184225A/en
7. https://www.applefritter.com/node/34121
8. US patent 4000435. https://patents.google.com/patent/US4000435A/en
   8a. US patent 5345267. https://patents.google.com/patent/US5345267A/en
9. RCA Engineer, April and May 1966, "Automatic degaussing".
   https://www.worldradiohistory.com/ARCHIVE-RCA/RCA-Engineer/1966-04-05.pdf
10. https://www.repairfaq.org/sam/tvfaq.htm, "Degaussing" and the section on
    posistors
11. Wells-Gardner 6100 FAQ 1.0, "Spot killer".
    https://www.arcade-museum.com/manuals-monitors/FAQ-Wells-Gardner-6100-Version-1.0-dated-1-Mar-02.pdf
12. Black and white XY FAQ 1.1, pages 6 and 7.
    https://www.arcade-museum.com/manuals-monitors/FAQ-Black-and-White-XY-Version-1.1-dated-7-Feb-02.pdf
13. Tektronix 4010 Maintenance Manual 070-1183-01 rev B, April 1976, page 6-18
    and the performance check.
    https://bitsavers.org/pdf/tektronix/401x/070-1183-01_Rev_B_4010_Maintenance_Manual_Apr_1976.pdf
14. EP 1684260. https://patents.google.com/patent/EP1684260A2/en
