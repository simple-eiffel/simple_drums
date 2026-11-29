# Drum Sticking Research for simple_drums

Compiled 2026-11-29. Purpose: evidence for assigning hands and feet to a drum transcription (which drum, when) so the app can show a best-choice default sticking, suggest alternates, and keep user edits.

Evidence labels used throughout:

- **[opened]**: the page or PDF was fetched and read in this session.
- **[snippet]**: only a web-search result summary was seen; the page was not opened (or the fetch was blocked). Treat as unverified.
- **[unverified]**: could not be confirmed; stated as a gap.

Source numbers like [S12] point to the references list at the end.

---

## 0. One-screen summary

**Most useful rules found (all from sources below, none invented):**

1. Pedal limbs are fixed by instrument: kick and hi-hat pedal go to the feet and never compete for the hands [S1 Kragtwijk section 3.5; S2 Wood-Gaines hard-codes foot pedals in pass 1]. The KIST robot patent also fixes hi-hat to right hand and snare to left when simultaneous [S3].
2. Default time-keeping: right hand on hi-hat or ride, left hand on snare, for a right-handed player on a standard kit. Left-handed players either mirror the kit (still crossed) or play open-handed [S4 Wikipedia drum kit, S5 Wikipedia open-handed, S6 Melodics].
3. Alternate when notes are close together on the same drum: both academic hand-assignment systems use a time-gap trigger (Kragtwijk `minTimeGap`, per drum type; Wood-Gaines "notes within a certain distance in time go to different limbs") [S1, S2]. No source gives a tempo number in beats per minute; teachers only say "at fast tempos" [S7].
4. Avoid arm crossing; when a fill forces it, teachers switch to paradiddle-based sticking only for the problem notes [S8 drumscore.com, S9 onlinedrummer.com]. Going down the toms (high to low, left to right as seen by the player) the right stick leads; coming back up, move the left stick out of the way [S9].
5. Ending a fill: "if you hit the last note with your left hand you crash with your right" [S10 freedrumlessons.com]. Plan backward from the crash: the hand free at the downbeat takes the crash.
6. Two-pass or cost-based search beats pure rules: Kragtwijk's pairwise preference function plus per-drum default hand [S1], Wood-Gaines' multi-pass propagation [S2], and the KIST patent's proximity, alternation, collision and tom-order rules [S3] form a ready-made starting set of costs.

**Strongest sources:** [S1] Kragtwijk, Nijholt, Zwiers (University of Twente, 2001; hand assignment algorithm described in detail), [S2] Wood-Gaines Simon Fraser thesis (1997; only source that discusses fatigue, crossovers, production rules versus constraint satisfaction), [S3] KIST US patent 12569996 (granted 2026-03-10; explicit rules), [S11] PAS International Drum Rudiments (official list), [S12] Soundslice sticking documentation (the only mainstream notation product with native L/R/B sticking and MusicXML import rules).

**Closest existing systems:** Kragtwijk's 3D virtual drummer [S1] and Wood-Gaines' SMED [S2] are the nearest to simple_drums: both turn MIDI drum events into animated hands with automatic hand assignment. Neither offers alternates or user overrides as a product feature (SMED's score text format allowed hand assignments to be hand edited [S2, line "so that hand assignments can be modified by the user"]). Drummit (iOS) shows "recommended stickings" for its packs but does not say how they are produced [S13]. Aered tags sticking manually [S14].

**Gaps nobody covers (as far as this search found):**

- No published, evaluated method that assigns sticking to arbitrary transcribed songs and ranks alternates. [unverified: not found in Google-style searches, arXiv, ISMIR; a paper may exist that the search engine did not surface.]
- No dataset of drum performances with per-stroke hand labels at song scale. The labeled sets found are small, rudiment-only, or not released (section 8).
- No numeric tempo threshold for switching from one-handed to alternating 16ths in any opened source.
- No standard MusicXML element for drum sticking; applications put R/L in text or lyrics (section 7).
- Open-handed versus crossed assignment as a user-level setting in an automatic assigner: only Melodics mentions a left-hand layout toggle, and only for layout [S6].

---

## 1. Grooves (time-keeping patterns)

### 1.1 Which hand plays what

| Claim | Source and label |
|---|---|
| Most drummers play hi-hat with right hand, snare with left, "crossing their arms over each other" ("cross-handed"); left-handed players find the reverse easier, called "open-handed". | Melodics beginners guide [S6, opened] |
| Hi-hats are "played by the right stick of a right-handed drummer"; the main ride sits "near their dominant hand"; the non-dominant hand "supplies strong regular accents" (the backbeat). | Wikipedia Drum kit [S4, opened] |
| Open-handed drumming: hands not crossed when playing hi-hat (or ride) and snare simultaneously; traditional playing uses crossed hands as the basic position. Advantages listed: full snare arm range, rimshots easier, floor tom reachable while playing hi-hat. Wikipedia carries maintenance tags (possible original research), so treat as soft. | Wikipedia Open-handed drumming [S5, opened] |
| Left-handed examples: Dennis Wilson "felt more comfortable leading with that hand"; Lenny White played open-handed with traditional grip on a right-handed kit. | [S5, opened] |
| Traditional hi-hat is the right hand (Smith, Thigpen, Erskine named), "but using the left hand has some advantages": avoids crossing and hitting the snare hand. | Wood-Gaines thesis [S2, opened; scan text has OCR errors] |
| In simple repeated grooves, limbs are "stationed": one hand (usually the left) hovers near the snare while the other plays hi-hat or ride. | [S2, opened] |
| Melodics: "All Melodics content can be learned left or right handed"; a "Left hand drums" setting flips the layout. | [S6, opened] |
| Drummit offers a right-handed or left-handed option next to "Show Sticking". | [S13, opened] |

**Lead hand:** The word is used by teachers for the hand that starts a fill or plays the main pulse; the open-handed Wikipedia article ties it to the dominant hand for left-handed players [S5]. A Mixdown column treats leading with the non-dominant hand as an exercise to "work on your weaker hand" and lists right-hand-led and left-hand-led versions of single strokes, double strokes, paradiddles and six-stroke rolls [S15, opened].

### 1.2 8th, 16th and shuffle hi-hat

| Pattern | What sources say | Label |
|---|---|---|
| 8th-note hi-hat | Right hand alone (default in all assignment systems). Kragtwijk: hi-hat default hand is right; both hands only "in very demanding situations (fast rolls)". | [S1, opened] |
| 16th hi-hat, one hand | A standard exercise: right hand plays all 16ths on hi-hat so snare and hi-hat can sound together; the Funky Drummer lesson uses 59 to 60 beats per minute for the one-handed 16ths exercise (a practice tempo, not a limit). Drum! magazine frames continuous one-handed 16ths as "a crutch for many young players". | Mixdown [S16, opened]; funkydrummer.com [S17, opened]; Drum! [S18, opened] |
| 16th hi-hat, alternating | "Two-handed hi-hat patterns" are needed in songs where "it's prohibitive to play them with only one hand" because of fast tempos; exercises are a 16th single-stroke roll split between hi-hat and snare. Mixdown also shows a two-hand variation in which the right hand alternates on hats and also comes down for the backbeat. | drumlessons.com (Drumeo) [S7, opened]; [S16, opened] |
| Shuffle hi-hat | Skip-note pattern: start on the second note of the first triplet then play every other triplet; ride/hi-hat shuffle is built from quarter-note triplets with the "let" notes added; snare on 2 and 4 added last. | Drumeo skip-note and cursa lesson, [snippet only] [S19]; not opened |

**Tempo thresholds:** No opened source states a beats-per-minute switching point. The search found only qualitative statements ("fast tempos", "some threshold" in Wood-Gaines [S2]). The Melodics Moeller article mentions 200 BPM only as a story example, not a threshold [S20, opened]. [unverified: numeric threshold; any number the app uses must be labeled a tunable default, not a sourced fact.]

**Data point for software designers:** Kragtwijk expresses the threshold per drum as a time gap (`minTimeGap`, different for each event type because "the tendency to alternate hands varies from one drum type to another": hi-hat rarely alternates, high tom often) [S1, opened]. This is tempo-independent in seconds, so it scales with song tempo automatically.

---

## 2. Fills and tom movement

| Principle | Source and label |
|---|---|
| Alternating single strokes (RLRL) are the default for 16th-note tom fills; "hand alternation ... is commonly observed while sixteenth-note hihats or tom fills are played". | Wood-Gaines [S2, opened] |
| Alternation is not strict: "alternation is not a strict rule" (same source). | [S2, opened] |
| Written fill example: a 16th fill that alternates throughout, starting right hand (R L R L R L R L). Other examples start with the right hand. | freedrumlessons.com Rock Fills lesson 1 [S10, opened] |
| Right hand leads around the drums; going down the toms the right stick leads; going back up the sticks can cross, so move the left stick out of the way. | onlinedrummer.com (search-result text; the page fetch did not show this) [snippet] [S9]; treat as unverified; see S8 for opened evidence |
| Arm crossing "is to be avoided at all costs as it can cause the hands to knock into each other"; paradiddle sticking "switches hands" so awkward moves such as floor tom to snare feel easier. Fix example: floor tom on "a" of beat 3 then snare on beat 4 with singles forces left-hand then right-hand and the left gets in the way; use first half of a paradiddle for beat 3. | drumscore.com 271 [S8, opened] |
| Use paradiddle sticking only on the problem beat; beats 1 and 2 can stay single strokes. For 16th floor toms to 16th snares, playing singles requires crossing, doubles clash with the straight roll, so play a full paradiddle over two beats. | [S8, opened] |
| Re-orchestrating a groove around toms keeps the groove's sticking: "the rhythm (and stick patterns) remains exactly the same as in the main beat". | onlinedrummer.com Moving Hands [S21, opened] |
| Crossover when fill goes from high tom to mid tom to floor tom as 16ths followed by snare: forward propagation of an alternating assignment made the left hand on the high tom get "crossed-over by the right hand playing the snare"; crossovers are "visually interesting. However, they would not be suitable in an educational setting." | Wood-Gaines Figure 4.22 [S2, opened] |
| Tom-order constraint in a robot patent: after a hand switch the second hand's possible toms are limited by the first hand's tom; for example if the left hand strikes the mid tom the right hand can only strike the mid or floor tom. | KIST patent US12569996B2 [S3, opened] |
| Robot Drummer (reinforcement learning) discovered "cross-arm strikes" and "adaptive stick assignments"; example: right stick on snare normally, but left stick on snare when a cymbal follows immediately so the right hand stays free for the cymbal. | arXiv 2507.11498 [S22, opened via pdftotext] |

### 2.1 Landing on the downbeat or crash

| Statement | Source and label |
|---|---|
| "If you hit the last note with your left hand you crash with your right." Also valid to end right and crash with the right. | freedrumlessons.com [S10, opened] |
| For odd-length groups (search-result paraphrase): play RLL or RRL then crash. | [snippet] [S10 search result]; not confirmed on opened page (page does not mention odd groupings) |
| A right-side crash is preferred "to end fills from the floor tom"; six-stroke roll as built "can really only come out of the fill crashing on the right hand"; left-led variations end with a left-hand crash. | Mixdown On the other hand [S15, opened] |
| Many drummers play kick with the crash on beat 1. | native-instruments.com blog [snippet] [S23] |
| Floor-tom endings: downbeat easier on the ride than on a crash located left of the kit. | [snippet] [S24 gear4music] |

**Rule candidate (derived from the above, not itself a source claim):** plan fills backward from the target crash: the hand that must play the crash is the hand that must be free on the downbeat, so the preceding stroke should be the opposite hand (when alternating), or a doubled/paradiddle pattern should be inserted to flip parity.

---

## 3. Rudiments

### 3.1 PAS International Drum Rudiments (official)

- Official page: https://pas.org/resources/rudiments (families listed: Rolls, Paradiddles, Flams, Drags; copyright (c) 1984 Percussive Arts Society; audio recordings (c) 2005 Alfred) [S11, opened].
- Official PDF: https://pas.org/wp-content/uploads/2024/04/pas-rudiments.pdf [S25, opened and text-extracted]. The names are text; the stickings are notation graphics inside the PDF, so a program cannot read them from the official file. Stickings below come from a text copy [S26] and Wikipedia [S27] and are shown only where the text layer was clean.
- PAS history (1979 committee, adopted 1984; 26 traditional plus 14 added): search-result text [snippet] [S28].

The 40 names (from the official PDF text, numbered as PAS numbers them; * = also in the original 26 American rudiments):

| Group | Numbers and names |
|---|---|
| I. Roll: single stroke | 1 Single Stroke Roll*, 2 Single Stroke Four, 3 Single Stroke Seven |
| I. Roll: multiple bounce | 4 Multiple Bounce Roll, 5 Triple Stroke Roll |
| I. Roll: double stroke open | 6 Double Stroke Open Roll*, 7 Five Stroke Roll*, 8 Six Stroke Roll, 9 Seven Stroke Roll*, 10 Nine Stroke Roll*, 11 Ten Stroke Roll*, 12 Eleven Stroke Roll*, 13 Thirteen Stroke Roll*, 14 Fifteen Stroke Roll*, 15 Seventeen Stroke Roll |
| II. Diddle | 16 Single Paradiddle*, 17 Double Paradiddle*, 18 Triple Paradiddle, 19 Single Paradiddle-diddle |
| III. Flam | 20 Flam*, 21 Flam Accent*, 22 Flam Tap*, 23 Flamacue*, 24 Flam Paradiddle*, 25 Single Flammed Mill, 26 Flam Paradiddle-diddle*, 27 Pataflafla, 28 Swiss Army Triplet, 29 Inverted Flam Tap, 30 Flam Drag |
| IV. Drag | 31 Drag*, 32 Single Drag Tap*, 33 Double Drag Tap*, 34 Lesson 25*, 35 Single Dragadiddle, 36 Drag Paradiddle #1*, 37 Drag Paradiddle #2*, 38 Single Ratamacue*, 39 Double Ratamacue*, 40 Triple Ratamacue* |

Stickings I could read cleanly (text layer of [S26], a copy of the PAS chart; lowercase grace notes lost in the text layer, so only the main strokes are certain):

| # | Rudiment | Sticking (first bar, then mirrored bar starting on the other hand) |
|---|---|---|
| 1 | Single stroke roll | R L R L R L R L (alternating) |
| 6 | Double stroke open roll | RR LL RR LL |
| 16 | Single paradiddle | R L R R / L R L L (Wikipedia gives "RLRR" or "LRLL" [S27]) |
| 17 | Double paradiddle | R L R L R R / L R L R L L |
| 18 | Triple paradiddle | R L R L R L R R / L R L R L R L L |
| 19 | Single paradiddle-diddle | R L R R L L / L R L L R R |
| 20 | Flam | grace note on the opposite hand: "rL" or "lR" in Wikipedia [S27]; the PDF text shows "L R / R L" |
| 31 | Drag | two grace strokes then main stroke: PDF text "LLR RRL" (lowercase grace strokes lost) |

[unverified: exact stickings for the other 32 rudiments from a machine-readable source. A program that needs them should type them from the printed PAS chart or a published chart and record the source.] Wikipedia's Drum rudiment article [S27, opened] listed stickings for only a few rudiments (single stroke roll RLRL; single paradiddle RLRR/LRLL; flam rL/lR; single flammed mill RRLR and LLRL described as an inverted paradiddle).

### 3.2 Stick Control (George Lawrence Stone)

- Published 1935 (Wikipedia) [S29, opened]. Joe Morello added accents to the exercises (same article).
- Not read directly. Teachers describe it as single-stroke sticking combinations, each repeated 20 times, with the first pages exercises such as RLRR LRLL; practice slowly with even volume then add accents and dynamics, ideally with a click [search results summarizing Bob Armstrong's Scribd notes and Modern Drummer] [snippet] [S30].
- Application to the kit (Rich Redmond, Modern Drummer March 2017): takes the Stick Control sticking RLRR LRRL and turns it into grooves; "clearly articulate the difference in dynamics between the accented and unaccented notes". The article body is paywalled; only the introduction was readable [S31, opened intro only].
- Forum suggestion (search result, not opened): play R as an alternating stroke and L as kick drum so Stick Control patterns become hand-and-foot patterns [snippet] [S30].

**Principle to take from this:** Stick Control patterns are a library of sticking cells (4 to 8 notes, mostly mirrored left/right); a recognizer can match a note run against these cells and use the cell's sticking as the preferred assignment. Wood-Gaines names this approach "pattern matching" and notes its weakness: "limited to pieces consisting solely of patterns in the database", and it can produce awkward moves between patterns [S2, opened].

### 3.3 Rudiments inside grooves and fills

| Idea | Source and label |
|---|---|
| Paradiddle in fills used to avoid arm crossing (section 2) | [S8] |
| Linear drumming: "no drum, cymbal, or other drum component hits simultaneously"; "no particular sticking is required"; common fill is single/double stroke rudiments between hands and feet in 16ths or triplets. | Wikipedia Linear drumming [S32, opened] |
| Gadd-style linear groove written with kick (K) and hands: KLRRLK RLRRLK (paradiddle-style in 16th triplets). | Mixdown via search summary [snippet] [S33] |
| Groove built on a rudiment cell: ride/hi-hat hand = the sticking's accented hand; the other hand = ghost/backbeat. | Redmond [S31 intro] and Stick Control teaching [S30] (snippets) |

---

## 4. Simultaneous hits

| Case | Evidence | Label |
|---|---|---|
| Hi-hat plus snare together | Right hand hi-hat, left hand snare (default, same as groove convention); patent rule: "For simultaneous hi-hat and snare hits, the hi-hat goes to the right hand and the snare to the left." | [S3, opened] |
| Ride plus hi-hat open together | Kragtwijk: "whenever RIDE and HIHATOPEN are played together, the RIDE is played with the right hand and the HIHAT with the left" because the default right/right rule would put the ride on the left and cross the arms. | [S1, opened] |
| Snare plus crash together | "SNARE+CRASH can be played as left-right just as easy as right-left"; so this pair preference should be weak. | [S1, opened] |
| Two toms together (both default right hand) | The first simple algorithm deleted one event; fixed in the improved algorithm by using the pair preference function (value in -1..1: strictly left-right, don't care, strictly right-left). | [S1, opened] |
| More than two simultaneous hand events | First algorithm deletes all but two ("No more than two events, that are played with the hands, can have the same time stamp"). Practical rule: a person has two hands; extra voices must be feet or dropped/ghosted. | [S1, opened] |
| Crash with kick | Common; kick is the right foot, so the crash is a hand event plus a foot event with no conflict. | Native Instruments blog [snippet] [S23]; Mixdown [S15] on crash hand |
| Flams | Grace note from the opposite hand: "rL" or "lR". For a flam on a drum while another hand holds a crash/hi-hat, the main-note hand is the one on the drum; no source opened addresses flam plus crash plus kick together. | [S27, opened]; [unverified: flam plus crash plus kick] |
| Unison/both hands | Soundslice notation uses "B" for both hands; unison hits (both hands same rhythm) appear as a fill type. | [S12, opened]; [S10, opened] |

---

## 5. Feet

| Fact | Source and label |
|---|---|
| Hand-event model treats kick (BASS) and hi-hat pedal (HIHATPEDAL) as foot-only; "all events except BASS and HIHATPEDAL" can be played by either hand. Foot events go to separate lists for the left leg and right leg. | Kragtwijk [S1, opened] |
| Which foot is which: the Wikipedia Drum kit article does not say; the Melodics page says "Position your hi-hat and kick pedals directly under your feet" and lists heel-up and heel-down kick techniques. The usual convention (right foot kick, left foot hi-hat pedal) is common knowledge but no opened source states it; search summaries from Drumeo describe the left foot as the hi-hat foot and as the lead foot in double bass lessons. | [S4, S6 opened]; Drumeo foot-technique page [S34, opened] |
| Double bass: "most commonly, with simple alternating single strokes"; heel-toe gives "two hits with one foot movement"; options are two bass drums, a double pedal (second footplate and beater on one drum), or single-pedal doubles by slide, swivel or heel-toe. | Wikipedia Double bass drumming [S35, opened] |
| With a double pedal the hi-hat foot moves to the second bass pedal, so the hi-hat stays open unless a drop clutch keeps it closed. | [S35, opened] |
| Lead foot: Wikipedia does not say. Drumeo lessons discuss leading double bass runs with the left foot and building the main foot's double strokes. Famularo: "learn to play with your feet what you play with your hands." | [S34, opened] |
| Foot alternation at speed: alternate feet (RLRL for feet) for fast sixteenths; double strokes with one foot for single-pedal players. | [S35]; Mixdown alternate single-stroke roll lesson (search result, RLRL between hands and feet) [snippet] [S36] |
| Alternation of hand and foot as a Stick Control technique: hands and feet share a sticking cell. | [snippet] [S30] |

[unverified: a source giving a tempo threshold at which double-kick passages must alternate feet instead of using heel-toe doubles. Not found.]

---

## 6. Existing work on automatic sticking assignment

### 6.1 Research and prior art

| Work | What it does | Method described? | License/code | Label |
|---|---|---|---|---|
| **Kragtwijk, Nijholt, Zwiers, "Implementation of a 3D Virtual Drummer" (University of Twente, 2001)** [S1] | Audio to MIDI to 3D animated drummer. Hand assignment: (1) per-event-type default hand (snare and rim default left, everything else right) plus `minTimeGap`; first algorithm (Algorithm 3.1) triples with same hand and short gaps alternate; (2) improved: pair-preference function `pair(a,b)` in [-1,1], blended with default hands by a decaying exponential in the time gap; averages the two pair values per event. Notes that shortest-path (generate all 2^n assignments, distance function, lowest cost) was considered but not implemented. | Yes, full pseudo-code and formulas | No code license found in the paper. Not confirmed whether source was released. | [opened] |
| **Wood-Gaines, "Modelling Expressive Movement of Musicians" (Simon Fraser University MSc thesis, 1997), system SMED** [S2] | MIDI drum score to animated drummer. Hand assignment (section 4.2.2): goals are minimize hand travel and crossovers; considered pattern matching, production rules with weights, and constraint satisfaction (hands as resources, strokes as tasks); implemented multi-pass limb assignment: pass 1 hard-coded (pedals, hi-hat, crash and low tom to right arm in one version), pass 2 notes within a time window on different drums go to different limbs, pass 3 backward propagation, pass 4 fixed-limb notes, default is the opposite limb of the previous note. Score is a text format so hand assignment "can be modified by the user". | Yes | Thesis; code license not stated | [opened; OCR text poor] |
| **KIST patent US12569996B2, "Method and apparatus for automatically generating drum play motion of robot"** (Korea Institute of Science and Technology; priority 2023-07-03, granted 2026-03-10) [S3] | Assigns notes to the robot's hands by a "play pattern rule": proximity (closest hand to the target drum), alternation (prefer the hand that did not play the previous note), collision avoidance, and tom-sequence constraints (example above). Then swing-time rules per hand. | Yes (patent description, via Google Patents) | Patent, expires 2044 per Google (assumption); not open code. Freedom-to-operate is a legal question for Larry. | [opened] |
| **Robot Drummer (Shahid, Braghin, Roveda), arXiv 2507.11498** [S22] | Humanoid drumming by reinforcement learning on a "Rhythmic Contact Chain"; hand assignment is learned (emergent), not specified. | Learned policy; not an explicit assignment algorithm | Paper CC BY 4.0; code and license: project page [S37] does not mention a code release | [opened] |
| **Iñesta et al., "Generalized Audio-Driven Synthesis of Precise Drummer Motion", arXiv 2608.19055 (Disney Research, August 2026)** [S38] | Diffusion model from audio to drummer motion; no code or dataset link on the arXiv page. Search-result text (not verified in the paper) says lack of hand-specific labels is the bottleneck and that they recorded about 3.5 hours of optical motion capture [snippet] | Motion generation, not sticking labels | arXiv non-exclusive license; no code listed | [abstract opened; rest snippet] |
| **Kyriakou, Charalambous, Aristidou, "DRUMS: Drummer Reconstruction Using Midi Sequences" (ACM SIGGRAPH MIG 2025, DOI 10.1145/3769047.3769066)** [S39] | Title and keywords confirm MIDI-to-motion drumming animation; the ACM page returned 403 and the abstract was not obtained. | [unverified] whether and how it assigns hands | [unverified] | [metadata only, via Crossref and author bibtex page] |
| **Hochenbaum and Kapur, "Drum Stroke Computing", NIME 2012** [S40] | Classifies left versus right hand for each snare hit from a mono microphone, with training labels from accelerometers on both hands. 2917 snare hits from two performers playing four PAS rudiments (single stroke roll, double stroke open roll, single paradiddle, double paradiddle); MLP accuracy 84.93 and 84.96 percent; accelerometer onset accuracy 99 percent. States that "it is nearly impossible to determine which hand is hitting a drum from a monophonic audio recording alone" and that "a key element that has been missing up until now is transcribing which hand performed a particular drum hit". | Yes | Paper; data/code license not stated | [opened] |
| **Sporka (and others), "The Drum Set Tutorial System by Means of Inverse Kinematics" (CEMVR 2005)** | Search-result text: a "motion scheduler" decides which hand plays each event using drum-set layout, common practice, and per-drum hand priorities; "usually correct but sometimes not". | Partly (snippet) | [unverified] | [snippet only; the PDF returned 403] |
| **Nakamura, Saito, Yoshii, "Statistical Learning and Estimation of Piano Fingering", arXiv 1904.10237** [S41] | Not drums. Same problem class (assign a finger to each note) solved with HMMs and high-order extensions; best results from high-order HMMs; compares deep networks and constraint methods. Useful as a model for how a data-driven sticking assigner could be built if labeled data existed. | Yes | Paper; arXiv license; code not linked | [opened abstract] |
| **Other items returned by the search that are not sticking assignment:** drum transcription (no hand labels) such as arXiv 2105.05791, 2407.19823, 2509.24853, STAR Drums; ISMIR 2011 robotics paper (checked: about frame-drum robots and controller mapping, not sticking) [S42]; US 11404034 (robotic drumming actuators driven by MIDI; only the title and a snippet were seen). | | | | [titles seen only, except S42 opened] |

Search coverage note: Google Scholar itself cannot be queried by this tool; searches were run through a general web search with terms like "drum sticking", "hand assignment drum", "playability drum", "automatic sticking", "limb assignment". No ISMIR or arXiv paper whose main topic is automatic sticking assignment for arbitrary songs was found. [unverified: absence.]

### 6.2 Products

| Product | Shows sticking? | How sticking is produced | Label |
|---|---|---|---|
| **Soundslice** | Yes: native L, R, B sticking row below notation, smaller for flams; viewers can toggle it. | Entered by hand per note; MusicXML import recognizes "L", "R", "B" text or lyrics on percussion staves. | [S12, S43 opened] |
| **Drummit (iOS)** | "Show Sticking" toggle in Settings: "recommended stickings for selected packs"; right/left-handed option. | Not described; probably authored with each pack. Free app with in-app purchases ($4.99 and $29.99 Pro subscription, $49.99 lifetime). | [S13, opened] |
| **Aered (Aerodrums)** | Yes: tag notes with U (right) or Y (left) in the editor; right-hand notes orange, left green; labels appear under the staff. | Manual only. | [S14, opened] |
| **MuseScore** | Sticking is a text item (Add > Text > Sticking) or fingering-panel request; no automatic assignment. A forum request asks for predefined L, R and F (foot) marks. | Manual. | [snippet] [S44]; MuseScore pages returned 403 when opened |
| **Guitar Pro 8** | Docs mention only MIDI mapping, stroke type, and hi-hat articulations; MIDI 44 = "Pedal Hi-hat", MIDI 31 = "Sticks"; no sticking or hand notation. | None. | [S45, opened] |
| **Melodics** | Hand assignment explained in beginner text (right hi-hat, left snare, left-hand layout setting); "does not discuss sticking." | Not shown. | [S6, opened] |
| **Drumeo, Songsterr, Moises, Clone Hero, Rock Band** | No evidence found that any shows sticking. Searches for each returned nothing relevant. | n/a | [unverified for each; not opened] |
| **Musition (MusicFirst)** | Teaches sticking: tap a four-16th group with correct sticking such as RLRR. | Authored exercises. | [snippet] [S46] |
| **Drumline Break Creator, Drum Roll Pls** | Manual sticking entry; random roll generator with sticking schemes. | Manual/random. | [snippet] [S47] |

---

## 7. Notation for sticking

| Format | What exists | Label |
|---|---|---|
| Printed drum notation | R and L letters (often lowercase for grace notes) above or below the notes; F or foot marks occasionally requested; B for both hands in Soundslice. | [S12, S27, S44] |
| MusicXML 4.0 | No sticking element found. `<fingering>` is valid in `<technical>` (and `<frame-note>`), content type is a string ("typically indicated 1,2,3,4,5" but not limited to numbers), with optional `placement` (above/below), `alternate` and `substitution` attributes. So `<technical><fingering>R</fingering></technical>` is schema-valid, but no opened source shows an application that reads it as sticking. `<stick>` exists but describes the stick type used (example: soft timpani stick, tip up) in a `<percussion>` direction, not which hand. `<stick-location>` is for stick positions on the instrument. | `<fingering>`: [S48, opened]; `<stick>`: [S49, opened]; `<stick-location>`: [S50, snippet] |
| MusicXML in practice | Soundslice: "MusicXML doesn't natively support sticking, so notation software usually stores it as lyrics or generic text"; its importer looks for "L", "R" or "B" in lyrics or text on percussion staves. A LilyPond list post argued "sticking is fingering for percussion". | [S12, S43 opened]; LilyPond list [snippet] [S51] |
| Drum notes in MusicXML | `<unpitched>` with `<display-step>`/`<display-octave>`, `<instrument id>` linking to `<midi-unpitched>` on channel 10, hi-hat as a separate instrument with `x` notehead; the tutorial does not mention a hi-hat pedal, sticking or fingering. | [S52, opened] |
| MIDI | General MIDI drum map has hi-hat pedal (44), closed (42), open (46), kick (36); no field for hand. A MuseScore forum issue "Roland DT-1 MIDI sticking annotation" exists but could not be opened. | [S45 for 44/31]; MuseScore issue [snippet] [S53] |
| Guitar Pro | Drum tablature maps MIDI numbers; no sticking in the docs opened. | [S45, opened] |

**Practical import/export approach supported by the evidence:** write sticking as `<fingering>` (valid XML) and also as a lyric/text "R"/"L"/"B" so Soundslice-style importers see it; on import accept both. Whether MuseScore or Guitar Pro round-trip `<fingering>` on unpitched notes was not verified. [unverified]

---

## 8. Datasets with hand labels or motion

| Dataset | Content | Hand labels? | License and URL | Label |
|---|---|---|---|---|
| Hochenbaum and Kapur NIME 2012 data | 2917 snare hits, two performers, accelerometer-derived left/right labels, four rudiments | Yes, but data release not mentioned | Paper only: https://www.nime.org/proceedings/2012/nime2012_82.pdf; [unverified] data availability | [S40, opened] |
| Snare Drum Motion Capture Dataset (Van Rooyen, Schloss, Tzanetakis, NIME 2015) | video, audio and discrete two-dimensional motion data for forty standardized rudiments | Not stated; rudiment structure implies the sticking is known by design, but no label file was seen | DOI https://doi.org/10.5281/zenodo.1179168 ; license: the NIME page does not state one, Zenodo record not opened. Related paper "Pragmatic Drum Motion Capture System" (Zenodo 1181400) is CC BY 4.0, a different item | [S54, opened; license unverified] |
| MMIP dataset (used by DRUMS, MIG 2025) | full-body mocap, MIDI, audio, multi-angle video (search-result text) | [unverified] | [unverified] | [snippet] |
| ENST-Drums | 3 drummers, 8 audio tracks, 2 camera views, annotated onsets by instrument class | No hand label found | User licence required; https://adasp.telecom-paris.fr/resources/2009-11-25-enst-drums | [snippet] [S55] |
| E-GMD / Groove MIDI Dataset | 444.5 hours, 45,537 sequences, MIDI plus audio, 43 kits | No (metadata: drummer, session, style, BPM, beat/fill, time signature, duration, split, kit) | CC BY 4.0; https://magenta.tensorflow.org/datasets/e-gmd | [S56, opened] |
| arXiv 2608.19055 drummer motion set | about 3.5 hours optical mocap (snippet) | Said to lack hand labels as a bottleneck; dataset not released on the arXiv page | none listed | [S38; snippet] |

Conclusion: no opened, publicly released dataset gives per-stroke hand labels for full-song drumming. A learned assigner is not feasible from public data found here; a rule or cost system is the only supported approach, with user overrides (which simple_drums stores) as future training data.

---

## 9. Ergonomic principles usable as costs

Each row is something a named source says. The "cost idea" column is the translation, not a source claim.

| Principle | What the source says | Cost idea | Source and label |
|---|---|---|---|
| Alternate to reduce fatigue | "A common technique drummers use to reduce fatigue is to alternate hands while playing"; ease of execution, accuracy, repeatability, fatigue and response characterize a musician's actions. | Penalize the same hand twice in a row when the gap is small. | [S2, opened] |
| One-hand speed limit differs by drum | Per-event-type `minTimeGap`; hi-hat tolerates fast repetition by one hand, high tom much less. | Gap threshold per drum, in seconds. | [S1, opened] |
| Developed technique raises the threshold | "Developed muscular control allows advanced drummers to quickly and repeatedly play the hihat or ride with one hand, but there is typically some 'threshold' at which the left hand will alternate". | Skill level as a parameter (beginner, advanced). | [S2, opened] |
| Hand travel distance | "minimize the distance hands need to move". | Distance between consecutive targets for the same hand. | [S2, opened]; proximity rule in [S3] |
| Crossovers | "reduce the number of crossovers (where the left hand is playing to the right of the right hand)"; "arm crossing ... to be avoided at all costs"; acceptable in demonstrations but "not suitable in an educational setting". | Large penalty when the left hand target lies to the right of the right hand's target (for a right-handed, standard-layout kit). | [S2, S8, opened]; Kragtwijk: hand assignment ensures "the arms will not cross" [S1] |
| Collision | Assignments accepted only if the hands are unlikely to collide. | Hard constraint on the pair of simultaneous targets. | [S3, opened] |
| Hand stationed near a drum | Left hand hovers near the snare while the right plays the time-keeper. | Reward keeping each hand on its default drum; penalize stealing the hand from its station. | [S2, opened] |
| Keep a hand free for the next important target | Robot learned to use the left stick on snare so the right is free for an immediately following cymbal. | Look-ahead: reserve the hand needed by the next accent or cymbal. | [S22, opened] |
| Lead hand lands on the accent/downbeat/crash | "If you hit the last note with your left hand you crash with your right." | Backward planning from the target stroke; parity of alternation. | [S10, opened] |
| Do not mix hand and kit position randomly | Hi-hats played by the left hand for a measure then switching to the right "may produce odd" assignment; production rules can create a feasible but odd assignment. | Penalize changes of the time-keeping hand (switch cost) and use phrase-level consistency. | [S2, opened] |
| Preserve a pattern's sticking when moving around the kit | "the rhythm (and stick patterns) remains exactly the same". | Match known cells (rudiment library), reward consistency across repeats of the same pattern. | [S21, opened] |
| Tom order | Moving high to low (left to right for the player's view) with the right hand leading avoids crossing; the return trip needs care. | Penalize a hand reaching past the other hand's last target. | [S9 snippet; S3 opened (tom constraint)] |
| Hi-hat open/closed and pedal | The hi-hat pedal is a foot event; open hi-hat held by foot; with a double pedal the hi-hat foot goes to the second kick pedal. | Foot-conflict check: hi-hat foot busy if double kick passage is footed with the left foot. | [S1, S35, opened] |
| Weak-hand training | Left-led versions of fills are valid practice material. | Offer an alternate sticking that starts with the other hand ("mirror"). | [S15, opened] |

### 9.1 Methods compared in the sources (useful when choosing an algorithm)

| Method | Pros (as stated) | Cons (as stated) | Source |
|---|---|---|---|
| Pattern matching against a database of patterns with stored sticking | Uses known good stickings | Only works if the song is made of known patterns; awkward joints | [S2] |
| Weighted production rules | Easy to add, remove, modify | Feasible but "odd" results; weights hard to set; timing, position and fatigue all matter | [S2] |
| Constraint satisfaction (hands are resources, strokes are tasks) | Clean model; body limits as constraints | Hard to state constraints so the optimum is chosen | [S2] |
| Shortest path (all 2^n assignments, distance function, lowest cost) | General | "Problems lie in the design of a good distance function, and in the large number of possible solutions" (2^n) | [S1] (not implemented there) |
| Pairwise preference plus defaults with time-decay blending | Implemented and tested; handles simultaneous events and avoids needless crossing | A heuristic; no global optimum | [S1] |
| HMM (data-driven, piano fingering) | Learns from labeled data | Needs labels that do not exist for drums | [S41] |

Dynamic programming (Viterbi) over a two-state-per-note lattice is a standard way to get a global optimum with costs; none of the opened sources does it for drums. [unverified: published drum implementation.]

---

## Gap list for the design stage (what has to be decided without a source)

1. Numeric tempo/time-gap thresholds for each drum (hi-hat, ride, snare, toms): no source gives numbers; use tunable defaults and record them as unsourced.
2. Cost weights: none are published. Kragtwijk's blending constant and Wood-Gaines' window are described but their values were not extracted.
3. Complete machine-readable stickings for all 40 PAS rudiments: type from the printed chart.
4. Flam plus crash plus kick, and ghost-note stickings in shuffles: not found.
5. Round-trip of `<fingering>` through MuseScore and Guitar Pro: not tested.
6. Whether DRUMS (MIG 2025) assigns hands: the full text was not reached.

---

## References (every URL, what it gave)

Opened = fetched and read. Snippet = search result text only. 403 = fetch blocked.

| ID | URL | What it gave | Status |
|---|---|---|---|
| S1 | https://ris.utwente.nl/ws/files/83238062/Kragtwijk2001implementation.pdf | Kragtwijk, Nijholt, Zwiers, Implementation of a 3D Virtual Drummer; hand assignment algorithms, pair function, default hands, minTimeGap | opened (pdftotext) |
| S2 | https://summit.sfu.ca/_flysystem/fedora/sfu_migrate/7221/b1841638x.pdf | Wood-Gaines, Modelling Expressive Movement of Musicians (SFU, 1997), SMED hand assignment, fatigue, crossovers | opened (pdftotext, poor OCR) |
| S3 | https://patents.google.com/patent/US12569996B2/en | KIST patent; play pattern rules for hand assignment | opened |
| S4 | https://en.wikipedia.org/wiki/Drum_kit | Hi-hat right stick for right-handed player; backbeat by non-dominant hand; double pedal | opened (first 100000 characters) |
| S5 | https://en.wikipedia.org/wiki/Open-handed_drumming | Open-handed definition, advantages, players, left-handed examples | opened |
| S6 | https://support.melodics.com/en/articles/6782770-beginners-guide-to-drums | Cross-handed vs open-handed, left-hand layout setting | opened |
| S7 | https://www.drumlessons.com/drum-lessons/rock-drumming/two-handed-hi-hat-drum-beats | Two-handed hi-hat needed at fast tempos; single-stroke roll split between hi-hat and snare | opened |
| S8 | https://drumscore.com/271-paradiddle-switch-around-fill | Avoid crossing arms; paradiddle switch in fills | opened |
| S9 | https://onlinedrummer.com/sixteenth-note-triplet-fills-and-exercises (and the Moving Hands page S21) | Right stick leads down toms; move left stick out of the way (from search result text) | snippet |
| S10 | https://freedrumlessons.com/free-series/rock-fills/lesson-1.php | Alternating 16th fill; crash hand rule | opened |
| S11 | https://pas.org/resources/rudiments | Official PAS 40 International Drum Rudiments page, copyright, families | opened |
| S12 | https://soundslice.com/help/en/creating/notations/279/drum-sticking | Soundslice sticking L, R, B; MusicXML import via text or lyrics | opened |
| S13 | https://apps.apple.com/au/app/drummit/id1508218193 | Drummit "Show Sticking" recommended stickings | opened |
| S14 | https://aerodrums.com/sticking-and-line-breaks-in-aered | Aered manual sticking tags and colors | opened |
| S15 | https://mixdownmag.com.au/features/columns/on-the-other-hand/ | Left-led versions of fills, crash hand | opened |
| S16 | https://mixdownmag.com.au/features/columns/straight-up-independence/ | One-handed vs alternating 16th hi-hat | opened |
| S17 | https://funkydrummer.com/school-of-funk/lesson-9 | One-handed 16ths at 59 to 60 beats per minute exercise | opened |
| S18 | https://drummagazine.com/lesson-how-to-get-that-tasty-16th-note-hi-hat-feel/ | One-handed 16th hi-hat "a crutch for many young players" | opened |
| S19 | https://www.drumeo.com/beat/?p=14067 and https://cursa.app/en/page/shuffle-feel-on-drum-set-triplet-grid-and-classic-blues-shuffle-patterns | Shuffle hi-hat skip-note description | snippet |
| S20 | https://support.melodics.com/en/articles/6782775-the-moeller-method | No tempo threshold (checked) | opened |
| S21 | https://onlinedrummer.com/blogs/drum-lessons/moving-hands-simple-drum-fill-technique | Re-orchestrating a beat around toms keeps sticking | opened |
| S22 | https://arxiv.org/pdf/2507.11498 | Robot Drummer; emergent cross-arm and stick reassignment | opened (pdftotext) |
| S23 | https://www.native-instruments.com/blogs/blog/drum-fills | Kick with crash on beat 1 | snippet |
| S24 | https://www.gear4music.com/blog/drum-fills/ | Floor tom endings, ride vs crash | snippet |
| S25 | https://pas.org/wp-content/uploads/2024/04/pas-rudiments.pdf | Official PAS rudiment names (stickings are graphics) | opened (pdftotext) |
| S26 | https://www.coloradomesa.edu/marching-band/documents/rudiments.pdf | Copy of the PAS chart with text-layer stickings | opened (pdftotext) |
| S27 | https://en.wikipedia.org/wiki/Drum_rudiment | Rudiment list; a few stickings | opened |
| S28 | https://pas.org/publication-articles/the-history-of-the-40-international-drum-rudiments-20-years-later-the-adoption-debate-continues/ | History (1979 committee, 1984 adoption) | snippet |
| S29 | https://en.wikipedia.org/wiki/George_Lawrence_Stone | Stick Control 1935; Morello accents | opened |
| S30 | https://groups.google.com/g/rec.music.makers.percussion/c/WWhYU3H57rM and https://www.scribd.com/document/415639920/edoc-pub-stick-control-pdf | Stick Control practice and kit application | snippet |
| S31 | https://www.moderndrummer.com/article/march-2017-stickings-rock-part-1-hand-pattern-groove/ | Redmond: Stick Control sticking RLRR LRRL to grooves (paywalled) | opened (intro only) |
| S32 | https://en.wikipedia.org/wiki/Linear_drumming | Linear drumming definition and examples | opened |
| S33 | https://mixdownmag.com.au/features/columns/drum-lesson-linear-grooves/ | Gadd-style linear groove KLRRLK RLRRLK | snippet |
| S34 | https://www.drumeo.com/beat/technique/foot-technique | Foot technique lesson index: double bass, left-foot lead, left-foot hi-hat | opened |
| S35 | https://en.wikipedia.org/wiki/Double_bass_drumming | Alternating feet, heel-toe, double pedal, hi-hat foot conflict | opened |
| S36 | https://mixdownmag.com.au/features/columns/drum-lesson-the-alternate-single-stroke-roll/index.php?p=frontpage | RLRL between hands and feet | snippet |
| S37 | https://robotdrummer.github.io | Robot Drummer project page: no code/dataset/license | opened |
| S38 | https://arxiv.org/abs/2608.19055 | Iñesta et al., Disney Research drummer motion from audio | opened (abstract) |
| S39 | https://andreasaristidou.com/publications/bibtex/DRUMS.html and https://api.crossref.org/works/10.1145%2F3769047.3769066 | DRUMS metadata (authors, MIG 2025, keywords) | opened (metadata only) |
| S40 | https://www.nime.org/proceedings/2012/nime2012_82.pdf | Hochenbaum and Kapur, left/right hand recognition 84.95 percent | opened (pdftotext) |
| S41 | https://arxiv.org/abs/1904.10237 | Piano fingering HMM (analogous problem) | opened |
| S42 | https://archives.ismir.net/ismir2011/paper/000101.pdf | ISMIR 2011 music robotics paper; not about sticking | opened (pdftotext) |
| S43 | https://soundslice.com/blog/212/native-support-for-drum-sticking | Soundslice announcement, MusicXML detection of L/R in percussion staves | opened |
| S44 | https://musescore.org/en/node/50351 and https://musescore.org/en/node/291902 | MuseScore sticking as text; request for predefined marks | snippet (403 when opened) |
| S45 | https://www.guitar-pro.com/docs/gp8/score/drums | Guitar Pro 8 drums: no sticking; MIDI 31, 44 | opened |
| S46 | https://www.musicfirst.com/blog/practicing-drum-sticking-musition | Musition sticking exercises | snippet |
| S47 | https://apps.apple.com/us/app/id1507832622 | Drumline Break Creator sticking | snippet |
| S48 | https://www.w3.org/2021/06/musicxml40/musicxml-reference/elements/fingering | MusicXML `<fingering>` definition | opened |
| S49 | https://www.w3.org/2021/06/musicxml40/musicxml-reference/examples/stick-element/ | MusicXML `<stick>` example | opened |
| S50 | https://www.w3.org/2021/06/musicxml40/musicxml-reference/elements/stick-location | `<stick-location>` description | snippet |
| S51 | https://lists.gnu.org/archive/html/lilypond-user/2011-02/msg00203.html | LilyPond list: sticking as fingering | snippet |
| S52 | https://www.w3.org/2021/06/musicxml40/tutorial/percussion | MusicXML percussion tutorial; no sticking | opened |
| S53 | https://musescore.org/en/node/273724 | Roland DT-1 MIDI sticking issue | snippet (403) |
| S54 | https://nime.org/proc/nime2015_rvanrooyen/ and https://zenodo.org/records/1181400 | Snare Drum Motion Capture Dataset; related Pragmatic Drum Motion Capture System (CC BY 4.0) | opened |
| S55 | https://adasp.telecom-paris.fr/resources/2009-11-25-enst-drums | ENST-Drums | snippet |
| S56 | https://magenta.tensorflow.org/datasets/e-gmd | E-GMD size, CC BY 4.0, metadata fields | opened |

Source count: 56 reference entries (about 40 opened and read; the rest snippet-only or metadata-only, labeled above).
