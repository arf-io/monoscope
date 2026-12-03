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
| Monochrome data monitors (Apple, Olivetti M24) are reported with a centre spot after switch-off. | [A] 7 |

## Switching on a raster tube

| Fact | Source |
|---|---|
| Cathodes of the 1960s and early 1970s took 20 to 30 seconds to give a picture. A low-mass cathode patented in 1976 gives a visible raster in about 6 seconds. | [P] 8 |
| Controlled warm-up valve heaters are quoted at 11 seconds, and the EHT rectifier heater starts later because the line output stage powers it. | [A] 9 |
| A flyback EHT supply cannot make EHT before the line scan runs, so an undeflected dot at switch-on is not possible on these sets. No account of one was found, and none of a line opening into a picture on a healthy set. | [D] |
| Width follows line drive over the square root of EHT. Both are low in a cold valve set, which gives a narrow, soft, dim picture that fills out. One owner describes a faint picture, then a narrow one, then a full one. | [D], [A] 10 |
| Automatic bias loops need 8 to 10 seconds to follow a warming tube. Sets without one show a colour cast until the guns agree. | [P] 11, [D] |
| Automatic degaussing reached the market in 1964. Earlier colour sets were degaussed by hand with an external coil. | [M] 12 |
| The coil runs for a second or two from cold and decays over several seconds. The shake is usually not seen because the tube is still dark. | [F] 13 |

## Displays that are not raster tubes

| Display | Fact | Source |
|---|---|---|
| XY monitor (Atari colour and monochrome) | A spot killer senses missing deflection and turns the beam off. On the monochrome type a capacitor also holds the cathode voltage up during power-down to prevent a burn. EHT comes from a free-running oscillator. | [M] 14, 15 |
| Vectrex | Owners report a dot after switch-off when brightness is set high. | [A] 16 |
| Storage tube (Tektronix 4010) | "The display screen attains a 'fully written' condition at turn-on. The screen must be erased before entering any data." The face is bright about 30 seconds after switch-on, then PAGE erases it. | [M] 17 |
| Storage tube, off | The flood guns hold the stored image. Without them it is lost. The speed of the fade is an estimate. | [D] |
| Plasma panel | No cathode and no deflection. Some drivers run an erase discharge before power is cut, so no old image appears at the next switch-on. Switch-on delay is an estimate. | [P] 18, [D] |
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
- The Sony TV8-301W is an all-transistor set but its preset uses the valve era,
  so it warms up like a valve set.
- The operator's PAGE key on a storage tube is pressed automatically.
- Switching back on within seconds resumes the warm-up where the cathode has
  cooled to. The cooling time is an estimate.
- The dossier on vector rendering calls collapse to a dot more authentic on a
  vector monitor. The monitor manuals describe a circuit that prevents it, and
  the sequence follows the manuals.

## Sources

1. C. E. Longhurst, "Elimination of switch-off spots in TV receivers",
   Mullard Technical Communications 66, August 1963, pages 170 to 172.
   https://frank.pocnet.net/other/Mullard/MullardTechnicalCommunications_66_1963-08.pdf
2. https://golbornevintageradio.co.uk/forum/showthread.php?tid=8598
3. https://repairfaq.org/samnew/tvfaq/tvslolatva.htm
4. https://repairfaq.org/samnew/tvfaq/tvcbspo.htm
5. https://www.radios-tv.co.uk/community/black-white-tvs/white-spot-on-the-screen-when-turning-of-tv-what-make/
6. US patent 5184225. https://patents.google.com/patent/US5184225A/en
7. https://www.applefritter.com/node/34121 and the classiccmp mailing list
   (search results only, pages not read)
8. US patent 4000435. https://patents.google.com/patent/US4000435A/en
9. https://www.vintage-radio.net/forum/showthread.php?t=154806
   (search extract only, page not readable)
10. https://groups.google.com/g/sci.electronics.repair/c/y5ilt9v0ZXk
    (search extract only; the set described may have been faulty)
11. US patent 5345267. https://patents.google.com/patent/US5345267A/en
12. RCA Engineer, April and May 1966.
    https://www.worldradiohistory.com/ARCHIVE-RCA/RCA-Engineer/1966-04-05.pdf
    (search extract only)
13. Sci.Electronics.Repair television FAQ, as summarised at second hand.
    https://repairfaq.org/sam/tvfaq.htm
14. Wells-Gardner 6100 FAQ 1.0, "Spot killer".
    https://www.arcade-museum.com/manuals-monitors/FAQ-Wells-Gardner-6100-Version-1.0-dated-1-Mar-02.pdf
15. Black and white XY FAQ 1.1, pages 6 and 7.
    https://www.arcade-museum.com/manuals-monitors/FAQ-Black-and-White-XY-Version-1.1-dated-7-Feb-02.pdf
16. https://atariage.com/forums/topic/118619-vectrex-display-problems-pics
    (search extract only)
17. Tektronix 4010 Maintenance Manual 070-1183-01 rev B, April 1976, page 6-18
    and the performance check.
    https://bitsavers.org/pdf/tektronix/401x/070-1183-01_Rev_B_4010_Maintenance_Manual_Apr_1976.pdf
18. EP 1684260. https://patents.google.com/patent/EP1684260A2
    (search extract only)
