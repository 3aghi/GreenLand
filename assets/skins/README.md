# Green Land character wardrobe

The game has two base character bodies (male and female). The selection is saved in local settings and sent in the network HELLO handshake so other players can see the selected body and outfit.

`catalog.json` describes ten outfit concepts and intended unlock requirements. The included JPGs are full concept sheets supplied by the project owner. They are kept in `concepts/` as references; they are **not** imported as in-game 3D models, individual texture maps, or rigged outfits. The current runtime uses original procedural placeholder geometry and outfit palettes. Production-ready outfits still need separate front/back texture or mesh assets, a shared skeleton, and skinning/weight painting.

Unlock requirement IDs are design data for the upcoming authoritative crafting/unlock transaction. Do not grant premium outfits merely by changing a client-side setting in online play.
