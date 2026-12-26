# Native runner pilots

One shared Flutter screen manages the clock, input lifecycle, pause,
progress, and result. A run owns the game rules and the viewer only paints
the state. The road pilot uses the existing fixed-step road simulator and
its native mesh renderer, without changing the default Number Run palette.
The flight pilot uses a separate 3D rule adapter (X/Y, forward depth,
projectiles and collision) in the same screen.

| Hub | Pilot | First level |
| --- | --- | --- |
| Languages | Vocab SRS · 3D Runner | Select a lane to fly the paper bird through the English translation. Three word stations, two correct answers to win. |
| Spatial | Orbit · 3D Flight | Pilot a four-wing ship through a 3D refinery. It fires automatically; steer on X/Y, collect points/shields and choose at least two of three matching shape gates. |
| Counting | Math Sprint · 3D Runner | Use the original arithmetic generator, one minute for sixteen gates; twelve correct answers to win. |
| Counting | Build the Sum · 3D Runner | Tap a row and toggle a real tile by crossing its gate. Any total that reaches the target counts; eight of ten 15-second rounds to pass. |
| Counting | Mines · 3D Runner | Tap a row segment and drive through the cell gate to open, flag or chord. The original 9×9 board owns safe departure, flood reveal and completion. |
| Counting | Guess the Code · 3D Runner | Fill three slots by carrying four possible colors through gates, keep or clear a peg, then use a separate send gate. Native feedback and eight attempts. |
| Sudoku | Classic Sudoku · 3D Runner | Place the runner's digit in one of three highlighted cells. The authentic 9×9 puzzle has 27 groups; unfinished groups come back without resetting the road. |
| Sudoku | Unruly / Singles | Pick a cell on its ranked first board. Gates place a binary digit, shade, circle, or erase according to the actual game. All constraints are checked natively. |
| Sudoku | Undead / Keen | Pick a cell and cross a monster or numeral gate. Pencil-note mode keeps candidates separate from real guesses, and the original mirrors/counts or arithmetic cages determine victory. |
| Sudoku | Filling / Tents | Mark one or several cells and drive through a digit gate (1–9), or place tents and mark grass with a single-cell or strip gesture. Fixed clues and trees cannot be edited. |
| Sudoku | Rectangles / Palisade | Choose opposite corners and drive to draw or clear a rectangle, or choose a cell and drive through a directional gate to mark a fence or opening. The native rules determine when the board is complete. |
| Sudoku | Mosaic / Nonogram / Range | Cross a shade, white, or erase gate. Mosaic counts the 3×3 neighbourhood; Nonogram supports a line gesture; Range counts unobstructed sight lines and keeps all white cells connected. |
| Sudoku | Light Up / Magnets | Light an open cell or mark a no-lamp note; walls block rays and lamps cannot see one another. In Magnets, select a pair and use a gate for polarity, neutrality, or an exclusion note. |
| Sudoku | Skyscrapers / Inequalities / Killer / Junior | Carry a freely chosen digit or animal, tap a segment, and cross the matching cell gate. The first real 4×4 board displays the original visibility numbers, inequality signs, cage sums, or animal symbols. An incorrect placement is visible and costs a try. |
| Sudoku | Samurai / Fractal | Carry a digit through a cell gate. The Samurai cross has five views into one grid; Fractal opens child boards at their original thresholds and feeds digits to the root. Undo reverses the actual linked move. |
| Sudoku | Cats | Pick a row segment and cross a gate to toggle a pencil note or permanently reveal a cell. The original 4×4 board requires one cat in every region, row and column, with no touching cats. |
| Sorting | Goods Sort · 3D Runner | Deliver a carried item to the shelf where it makes a triple; a wrong gate leaves the board untouched. Clear four triples on level 1 from the bundled Goods trail. |
| Sorting | Water Sort · 3D Runner | Choose a source tube and drive through any legal destination gate; the original engine limits the volume and decides completion. Undo restores the previous tubes without stopping the road. |
| Sorting | Ball Sort / Nut Sort | Separate runner entrances, native moving sphere / hollow hex nut, bundled pieces and original stack-transfer engine. |
| Sorting | Hanoi · 3D Runner | Choose a peg and carry its top disc through any legal gate. Win by building the full stack on C. |
| Spatial | Mental Rotation · 3D Flight | The four-wing ship flies through a rotated copy of the displayed polycube. The original rotation generator provides three trials, including rejected foils. |
| Visual Search | Visual Search · 3D Runner | Inspect three windows from the original search generator and ride through the corresponding lettered 3D gate. |
| Hearing | Minimal Pairs · 3D Runner | Hear the full offline clip before the road moves. Choose one of two competing words; at least six of eight. |
| Hearing | Chinese Tones | Hear a bundled Mandarin syllable, then cross one of four tone gates. Eight original trials; two errors allowed. |
| Hearing | Pseudoword Echo | Hear a generated pseudoword via an installed voice and cross its spelling gate. Eight first-level trials, at most one error. |
| Hearing | Dictation | Hear each of four source phrases. Cross gates to submit short input segments; use source typing rules and hints. The source threshold is 90%. |
| Hearing | Rhythm and Pitch | Hear the first-level rhythm pattern, then tap in time. A final gate submits the original tap timestamps; travel does not add timing error. |
| Memory Span | Digit Span · 3D Runner | Memorise a row, then enter a digit at each gate. Only the whole completed row is judged. |
| Attention | Flanker · 3D Runner | Wait for fixation, then read the central arrow and steer. Sixteen of twenty to clear. |
| Mnemonics | Word Pairs · 3D Runner | Study all four pairs. Each matching gate commits one pair; time is unlimited until choosing, and a mistake keeps that item in play. |
| Relaxation | Breathing · 3D Walk | Follow the original four cycles, crossing quiet markers without any required steering, sound, or haptics. |
| Chess | Scholar's Mate · 3D Runner | Select a piece on the real board, then cross a gate to make the legal move. Eight authentic puzzles, six mates needed, 20 seconds each. |
| Counting | Number Patterns · 3D Runner | The track waits for your choice to continue a real number sequence. Ten attempts and seven hits to clear. |
| Counting | Math Slider · 3D Runner | Steer continuously along the source number line; the physical crossing is the estimate. One practice run, eight scored estimates and 90% average accuracy. |
| Words | Word or Not? · 3D Runner | Classify fourteen English words and pseudowords within the original three-second window. The centre is a timeout, not a third response. |
| Search | Schulte · 3D Runner | Find all numbers on the original complete 5×5 table. Pick a row and cross one of all five column gates. A wrong cell leaves the target unchanged. |
| Search | Find Differences | Compare both original scenes and select a row. The world-space gates are column coordinates. Find two differences in each of three 40-second rounds. |
| Search | Find the Odd One | Inspect five original 3×3 grids without a sample or timer. Visit the odd cell by crossing its column gate; a wrong choice does not consume the board. |
| Search | SET | Select a row and take or return a card through its column gate. The native source checks all four attributes across six full tables. |
| Search | Mahjong | Stage a tile and cross the numbered partner gate. Use the source two-layer first board and its real freedom, matching, undo and shuffle rules. |
| Attention | Stroop · 3D Runner | Read the ink, not the word. All four colours are physical gates, using the source 3.5-second window and 17/20 pass threshold. |
| Spatial | Sokoban · 3D Runner | Cross an arrow gate to send one real native move. A practice push opens the full 10×8 authored board; undo and winning are decided by its engine. |
| Words | Word Sorting · 3D Runner | Deliver ten actual English words to one of two dictionary categories. The road waits for the choice and eight correct deliveries clear the level. |
| Sorting | Flood · 3D Runner | Cross a colour-and-symbol arch to recolour the connected corner region. The first native 12×12 puzzle has a nine-move budget. |
| Sorting | Same Game · 3D Runner | Select a row and drive through one of five column gates to remove the connected group. Tiles fall and empty columns compact; undo can rescue a dead end. |
| Sorting | Cake Sort / Pizza Sort | Choose a plate and any slice type it holds, not just the top. Carry the distinct 3D slice through a destination gate. The original five-plate deal clears three full circles; undo restores the complete previous state. |
| Sorting | Cake Place | Carry a whole 3D platter from the hand, choose a row and cross a free cell's gate. The original 3×3 board animates neighbouring transfers in order. Collect two full circles. |
| Sorting | Tower of London | Carry the selected top ball through the destination peg. The real peg capacities and all five authored level-one targets apply; the source scores the total excess moves. |
| Sorting | Animal Queue | Keep all original clues visible and bring the three animals to the door in order. Failed crossings do not change the queue. |
| Sorting | Colours and Shapes | Carry 12 original shape cards to two unchanged gate baskets. The rule changes silently; the source counts per-phase errors and perseveration. |
| Sorting | Klondike | Draw one card from the source stock, choose a face-up card or stack, and drive through the column or foundation gate. All 52 cards, recycling, undo and source hints apply. |
| Spatial | Sliding Tiles · 3D Runner | Four numbered gates represent the tiles on lines through the gap. A gate may slide more than one tile; clear the original 3×3 board. |
| Spatial | Flip · 3D Runner | Select a row and cross a column gate to apply that tile's printed flip pattern. Finish when the native board is all light. |
| Words | Cloze Phrases · 3D Runner | Six original English prompts; choose from four source words within 14 seconds. Five phrases to pass. A timeout generates no ghost crossing. |
| Search | Symbol → Digit · 3D Runner | Use the reshuffled five-pair SDMT legend and enter matching number gates. Finish the 60-second session with at least 14 hits and 80% accuracy. |
| Attention | Posner · 3D Runner | Wait for the target after the border cue and blank, then cross the target-side gate. 20/24 to pass; do not write steering latency as a reaction measurement. |
| Memory Span | N-back Positions · 3D Runner | First flash is reference only. Signal a same-square match through the equals gate and pass straight for nonmatches. Twenty source flashes with jittered gaps. |
| Memory Span | Position Matrix · 3D Runner | Memorise the real 3×3 pattern, then recover it via row and column gates. Pass nine of ten rounds, without a deadline on recall. |
| Memory Span | Reading Span · 3D Runner | Decide if each of three original sentences makes sense, then recall the last words in order using the original shuffled word tiles. A separate gate submits the complete row. |
| Memory Span | OSpan · 3D Runner | Judge three original equations; each crossing shows one letter for 1.1 seconds. Collect letters from the full locale alphabet and submit a row. Only exact recall passes; arithmetic is counted separately. |
| Memory Span | Listening Span · 3D Runner | Hear two original three-word rounds without written hints. The six word gates appear only after offline audio and the prescribed gaps. Each wrong order ends its round; at most one error. |
| Memory Span | Picture Pairs · 3D Runner | Preview the first authored two-pair board for 2.8 seconds. Drive through card-number gates to reveal one card at a time. Collect both pairs using native flips, timing, moves and scoring. |
| Memory Span | Targets · 3D Runner | Compare the avatar colour and number to two square gates. Either duplicate matches; take the centre tunnel for a safe bypass when there is no match. Ten source windows of 1.99 seconds, four lives. |
| Memory Span | Mnemonics: Order · 3D Runner | Study five source words until crossing the departure gate, then collect them in order at shuffled gates. An incorrect choice leaves the same slot open and adds the source 15-second penalty. |
| Relaxation | Eye Exercises · 3D Walk | The original eleven steps move a real 3D sphere through the original pursuit patterns. Far focus and palming remove the marker; steering is not required. |
| Relaxation | Pause · 3D Walk | Read the original two-minute muscle-relaxation cues while the road moves on its own. The original plan decides completion. |
| Attention | Continuous Attention · 3D Runner | Cross on the flashed source X and bypass distractors. The ninety-second source clock, short reveal and jitter remain independent of driving. |
| Attention | Stop and Inhibit · 3D Runner | Run on go, withhold on red, and brake before the gate when a late stop interrupts an approach. Twenty mixed source trials. |
| Attention | WCST Rules · 3D Runner | Select among four displayed references. Source matching and unannounced rule changes govern all 24 trials. |
| Attention | Reversal Learning · 3D Runner | Choose A/B, see the source probabilistic payout, and adapt when the better gate reverses. Thirty trials. |
| Attention | Roll and Bank · 3D Race | The die gate rolls and the flag gate banks. A one loses unbanked distance; the native rival takes its own turn. Reach 20 first. |
| Words | Anagrams · 3D Run | Collect one letter per gate, use each tile once, and validate the finished word against the source classic bank. Ten deals, no time limit, and five accepted words to pass. |
| Mnemonics | Read the Emotion · 3D Run | Look at the original offline eye image and cross one of all four source-caption gates. Answer at least six of nine correctly. |
| Mnemonics | Memory Palace · 3D Run | Visit the five source landmarks, place one chosen item at each, and study your own layout. Recall it forward and backward with all seven source candidates accessible across two pages; recall does not reveal correctness until the end. |
| Mnemonics | Faces and Names · 3D Run | Study both original synthetic portraits and names, cross an arithmetic gate, then recognise each face and recall its name separately. The source per-skill pass thresholds apply. |
| Spatial | Number Turns / Pipe Network | Pick a 2×2 block or one unlocked pipe on its level-one board, then cross a gate to turn it a quarter turn. The original numerical ordering or leak-free connectivity determines victory. |
| Spatial | Number Shift / Pipe Shift | Select a tile on the original board and drive through one of four gates to wrap the row or column. In Pipe Shift, the water source moves with its tile. |
| Spatial | Clear the Way | Select a car on the original first parking board. A gate commits one whole legal displacement, with source move counting and undo. |
| Spatial | Connect the Dots | Choose a coloured endpoint and drive through cardinal gates to draw individual segments. Connect all four pairs and cover all 25 cells. |
| Spatial | One Line | Enter the starting vertex gate, then navigate the actual graph edges until the continuous line covers all seven original edges. |
| Spatial | Connect the Chain | Six simultaneously available gates are ordered by the source scatter. Follow numbers 1–6 within the original 16 seconds with at most two errors. |
| Spatial | Navigator | Study the authentic first map, depart through a gate, then recall the route with directional gates. Wrong turns count but do not move the marker. |
| Spatial | Sliding Blocks | Select a real piece and cross the gate corresponding to one of its reachable marked destinations. The native drag decides the new position. |
| Spatial | Slant / Closed Loop | Select a source cell or edge, then drive through a gate to set or clear its mark. The native board checks all corner/edge clues and the complete solution. |
| Spatial | Galaxies | Choose a square and take a side gate to toggle a real galaxy boundary. The engine checks point symmetry and every region centre. |
| Spatial | Pearl Loop | Enter a direction gate to lay a loop segment or mark it out using the original two tools. The native pearl rules decide completion. |
| Spatial | Bridges | Select an island; direction gates send an actual drag toward the closest island. Repeat to cycle bridge count, or use the centre gate to lock the selected island. |
| Spatial | Tracks | Choose a square. Direction gates operate on rail edges and the centre gate marks the square; switch between laying rail and excluding it. |
| Spatial | Untangle | Stage a vertex and its new position, then cross an arch to perform the original drag. Uncross the complete graph on the first six-vertex board. |
| Spatial | Rolling Cube | Four arrow gates roll the real cube across its 4×4 grid. A coloured floor square trades paint with the bottom face; all six faces must be painted. |
| Spatial | Black Box | Pick an edge and cross the ray gate for the source clue; choose a square and cross the ball gate to toggle a guess. Once three balls are marked, check through the third gate. Inconsistent guesses produce the native clue rather than a false win. |
| Visual Search | Object Tracker | Memorize the target, follow the original motion in a 3D arena, then cross the gate for the tracked ball and confirm at the check gate. |
| Visual Search | Find the Trait | Inspect six original monster cards. Cross gates to mark or unmark them; the exact set wins and marking an extra ends the attempt. |
| Visual Search | Who Is Hidden? | Ask a real trait question by crossing its gate. Use its answer to narrow the eight source portraits, then cross the selected suspect's letter once. |
| Visual Search | Proofreading | Scan the original 8×8 field for its two target letters. Select one half of a row and cross a column gate. The source 64-second deadline, hints and threshold are preserved. |
| Visual Search | Sea Battle | Select half a row on the original 6×6 sea chart and cross the coordinate gate. Hits, reconnaissance misses and the shot budget belong to the source game. |
| Visual Search | Map Colouring | Pick a region and choose a pigment gate. Drives the actual native colour drag and supports pencil, erase and undo. |
| Visual Search | Dominosa | Pick one cell, then choose the shared edge with a direction gate. The original marks, matches, conflicts and final validation remain native. |
| Chess | Pegs, Signpost, Inertia | Use the original first puzzle: legal two-cell jumps; native arrow links and chain removal; or eight-way gliding, gems, mines and undo. |
| Chess | Find the Move, Solitaire Chess, Knights and Queens | Play the full introductory deck of each original game, with its source clock, hints and clean-solve threshold. The default Queens mode is the first level of Knights and Queens. |
| Chess | Blindfold Board | Memorize the source position for eight seconds, watch the move under masks, then answer the three original questions by crossing one of their choice gates. |
| Words | Story Recall | Study a real story, traverse arithmetic gates before each of the two open-text recalls, and then drive through the submit gate. Immediate and delayed detail counts stay separate. |
| Words | Verbal Fluency | Input your own word for a source letter, then cross the gate to submit. Source validation and duplicate detection apply until the original 60-second clock ends; there is no artificial pass quota. |

Content can be supplied as a new `GateLesson` and `RunnerRoadTheme`, or a new
`SpaceFlightLevel`. Puzzles with changing board state implement
`LanePilotRun` using `LiveLaneRun` and project a new question after every crossing. Pilots do not mutate the
SRS review schedule or the hub's standard trail progression.

An optional `answerMask` records all legal lanes in the road's answer event.
It is absent on existing single-answer rows. The native renderer refreshes
only the uncommitted station when a puzzle source changes.

Games publish confirmed `RunnerCue` events. The same event feeds the visual
badge, optional scene burst, short native SFX and haptic feedback. Both
preferences are independent; hearing mode keeps the voice channel clean
and relaxation can use visual-only cues. The motion setting replaces
animated bursts with static indicators. No presentation code decides scoring.

See [the thirteen-hub handoff and roster](HANDOFF.md).

The vocabulary pilot's lantern market has its own actual geometry, slate
surface relief, animated water normals, emissive lanterns and an articulated
bird. All visual movement is separate from hit testing. The sea and lantern
motion are cosmetic; the bird's flap and banking respect reduced motion.

The handoff contains a standalone native picker, not full-app hub
registrations. It runs without the hybrid shell, WebView or a release flag:

```sh
cd flutter
# On a new iOS simulator checkout, build the app's existing puzzle dependency:
tool/build_tatham_ios.sh sim
flutter run -d <device-id> -t lib/runner_pilot_preview.dart
flutter test test/runner_pilot_test.dart test/number_run_core_test.dart
flutter test -d <device-id> integration_test/runner_pilot_native_test.dart
```

Use an iOS or Android GPU-capable device. There is no WebView or 2D fallback
for these pilot screens. The standalone picker defaults to Russian; set
`--dart-define=RUNNER_PREVIEW_LOCALE=en` for English.

See [asset provenance](../../../assets/runner_pilot/SOURCES.md).
