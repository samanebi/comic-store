# John's comic store

- **gameplay/** `comic-store-gameplay.md`: the full gameplay plan with all 100 levels, costs and XP.
- **designs/** pictures of the store: outside, inside, the map from above, and one moment from the playable version. The two files with `transparent` in the name have no background.
- **sprites/** John (`cashier`) and four customers. Each has one PNG and one JSON.
- **playable/** `comic-store-playable.html`: open it in a browser and play. Works without internet.
- **ios/** the iPhone and iPad game, in Swift, SwiftUI and Metal. It has chapters 1 to 3 of the plan. The browser version is older and has no gadgets.

## Running the iOS game

Open `ios/ComicStore.xcodeproj` in Xcode, pick an iPhone simulator with iOS 17 or newer and press Run. It needs no packages. For a real iPhone, choose your own team under Signing & Capabilities first.

## Using the sprites

- Frame names look like `cashier/walk/SE/03`: character, animation, direction on screen, frame.
- Every walk is drawn in 8 directions. The playable store uses only SE, SW, NW and NE, because people walk in straight lines along the walls.
- Move the walk animation by distance, not by time, so the feet don't slide. `pixelsPerWalkCycle` in the JSON says how many store pixels one full walk cycle covers.
- `fps` in the JSON gives the speed of all other animations.
- Scale the pictures with nearest neighbor, or the pixels get blurry.
