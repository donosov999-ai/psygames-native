# Diagram covers

These vectors are the editable sources of the two replacement hub thumbnails.

- `015.svg`: a partial number-placement example. The left clue 7 counts 2 and 5, skipping the cross. No level solution is shown.
- `042.svg`: the starting 2 × 6 station graph, with five square circuits and a sample route. The board in the game is unchanged.

On macOS, export each SVG with `sips -s format png <source.svg> --out <render.png>`, then encode the 384 × 384 crop with `cwebp -q 92 <render.png> -o assets/hub_art/puzzle_covers/<id>.webp`. The asset IDs and their consuming routes stay fixed.
