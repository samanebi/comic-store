# John's comic store

- **gameplay/** `comic-store-gameplay.md`: the full gameplay plan with all 100 levels, costs and XP.
- **designs/** pictures of the store: outside, inside, the map from above, and one moment from the playable version. The two files with `transparent` in the name have no background.
- **sprites/** John (`cashier`) and four customers. Each has one PNG and one JSON.
- **playable/** `comic-store-playable.html`: open it in a browser and play. Works without internet.
- **ios/** the iPhone and iPad game, in Swift, SwiftUI and Metal. It has all 10 chapters of the plan (levels 1 to 100). The browser version is older and has no gadgets.

## Running the iOS game

Open `ios/ComicStore.xcodeproj` in Xcode, pick an iPhone simulator with iOS 17 or newer and press Run. For a real iPhone, choose your own team under Signing & Capabilities first.

### The director

The director chooses customers, surprises, rush hours and what the shop offers. It uses [Google's Decision Maker](https://developers.google.com/edge/mediapipe/solutions/decision/decision_maker) on the phone. Xcode downloads both parts by itself: the kit (26 MB) when you open the project, and the model (165 MB) in the first build. So the first build needs internet and takes longer. The model is kept in `ios/Model`, which is not in the repository.

If the model cannot be downloaded, the build still works and shows a warning. The game then runs without the director, with its old random rules, and the next build tries again. You can also get the model without building:

```bash
ios/get-model.sh
```

The descriptions for the evening shop and the surprises are in `ios/ComicStore/Game/Prompts.swift`. The six questions of the day are taught with example moments. The rules and the examples are in `ios/director/teach.py`, which writes the small `director-*.head` files. Run it again after you change a rule, or a sentence in `Diary.swift` or `Habits.swift`.

The tester menu shows what the director decided last. Test builds also know these launch arguments:

| Argument | What it does |
|---|---|
| `-level 14` | starts a morning at this level (`-bare`: without any purchases) |
| `-auto` | John plays by himself |
| `-slow 5` | he takes at least 5 seconds between two jobs |
| `-old` | a day without the director |
| `-chore find` | opens the store and starts a small job: `leave`, `find` or `return` |
| `-trace` | writes every decision to `director.jsonl` in the app's Application Support folder |

### Tester menu

Test builds (the Debug configuration, which Run uses) have a small **TEST** tab at the left edge of the screen. It is not in Release builds. With it you can:

- jump to any level and any day, with everything bought or with your own things
- get money, full shelves, and every store item or gadget at any star, for free
- start the rush hour, the evening, the next day or a level up, and call in a thief, a nervous, rude or sorry person, or somebody who loves figures
- start a small job (a comic on the floor, somebody who looks for one, somebody who brings one back) or an event

Your own game is put aside before the first change. **Back to my own game** in the menu brings it back.

## Using the sprites

- Frame names look like `cashier/walk/SE/03`: character, animation, direction on screen, frame.
- Every walk is drawn in 8 directions. The playable store uses only SE, SW, NW and NE, because people walk in straight lines along the walls.
- Move the walk animation by distance, not by time, so the feet don't slide. `pixelsPerWalkCycle` in the JSON says how many store pixels one full walk cycle covers.
- `fps` in the JSON gives the speed of all other animations.
- Scale the pictures with nearest neighbor, or the pixels get blurry.
