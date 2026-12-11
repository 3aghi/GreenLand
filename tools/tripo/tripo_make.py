#!/usr/bin/env python3
"""Make a textured 3D character (GLB) from 4 reference views with the official Tripo SDK.

Run it where the Tripo API is reachable (your PC, or Google Colab) - NOT in the Claude sandbox (host blocked).

  pip install tripo3d
  export TRIPO_API_KEY=...        # never commit the key; in Colab: os.environ["TRIPO_API_KEY"] = "..."
  python tripo_make.py front.png left.png back.png right.png  out_dir

Single image: python tripo_make.py front.png out_dir
Then send the downloaded .glb back to Claude to be rigged onto the GreenLand skeleton.
Reference images: ONE adult woman, A/T-pose, neutral face, plain grey background, even light,
base look only (minimal underwear covering just the sensitive areas) - outfits are built separately in the game.
"""
import asyncio, os, sys
from tripo3d import TripoClient

async def main(args):
    *imgs, out = args
    if not imgs: sys.exit(__doc__)
    async with TripoClient() as client:          # reads TRIPO_API_KEY
        if len(imgs) == 1:
            tid = await client.image_to_model(image=imgs[0])
        else:
            views = (imgs + [None] * 4)[:4]      # order: front, left, back, right
            tid = await client.multiview_to_model(images=views)
        task = await client.wait_for_task(tid, verbose=True)
        files = await client.download_task_models(task, out)
        print(files)

if __name__ == "__main__":
    asyncio.run(main(sys.argv[1:]))
