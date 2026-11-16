import sys, numpy as np, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
sys.path.insert(0, __file__.rsplit("/", 1)[0])
from common import *
from landmarks import CHARACTERS

def skeleton_points(L):
    H = L["height"]
    f = lambda k: L[k] * H
    pts = {
        "ankle": (L["hip_x"] * H, f("ankle_y")), "knee": (L["hip_x"] * H, f("knee_y")), "hip": (L["hip_x"] * H, f("hip_y")),
        "waist": (0, f("waist_y")), "chest": (0, f("chest_y")), "neck": (0, f("neck_y")), "head": (0, f("head_y")),
        "shoulder": (L["shoulder_x"] * H, f("shoulder_y")),
    }
    return pts

if __name__ == "__main__":
    names = sys.argv[1:] or list(CHARACTERS)
    fig, ax = plt.subplots(2, len(names), figsize=(4.5 * len(names), 14), squeeze=False)
    for i, n in enumerate(names):
        L = CHARACTERS[n]
        P, N, UV, I = load_bin(f"/tmp/gl_in/{n}.bin")
        P, N, k = to_game_space(P, N, L["height"])
        s = np.arange(0, len(P), 5)
        ax[0, i].scatter(P[s, 0], P[s, 1], s=0.2, c="k"); ax[0, i].set_aspect("equal"); ax[0, i].set_title(n + " front (x)")
        ax[1, i].scatter(P[s, 2], P[s, 1], s=0.2, c="k"); ax[1, i].set_aspect("equal"); ax[1, i].set_title("side (z)")
        for nm, (x, y) in skeleton_points(L).items():
            ax[0, i].plot([x, -x], [y, y], "r.-", lw=0.5, ms=4)
            ax[0, i].text(x, y, nm, color="r", fontsize=6)
            ax[1, i].plot([0], [y], "r.", ms=4)
        ax[0, i].set_xlim(-0.8, 0.8)
        for yy in np.arange(0, L["height"] + 0.01, 0.1): ax[0, i].axhline(yy, color="b", lw=0.2)
    plt.tight_layout(); plt.savefig("/tmp/gl_in/lm.png", dpi=55)
