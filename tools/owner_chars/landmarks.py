"""Per-character skeleton landmarks (fractions of the character height; game space: y up, front -Z, character's right = +X)
and provisional palettes. Tuned by eye with debug_landmarks.py overlays and in-engine renders (tools/shot)."""

COMMON = dict(
    ankle_y=0.070, knee_y=0.285, hip_y=0.515, hip_x=0.040,
    waist_y=0.600, chest_y=0.690, neck_y=0.800, head_y=0.830,
    shoulder_x=0.062, shoulder_y=0.770, hand_len=0.095,
    skirt_top_y=0.52, skirt_hem_y=0.20, arm_down_deg=16, kind="skirt", skin_leg_top=0.0,
)

CHARACTERS = {
    "Boy2": dict(COMMON, height=1.80, gender="male", uid="boy2", fa="پسر شب", en="Night Prince", kind="coat",
                 skirt_top_y=0.58, skirt_hem_y=0.25, arm_down_deg=14,
                 palette=dict(cloth="#3f5f9a", skin="#e9c3a6", hair="#3a2c3f", boots="#3a2f2a", trim="#d6b25a")),
    "Girl2": dict(COMMON, height=1.70, gender="female", uid="girl2", fa="دختر نقره‌ای", en="Silver Maiden",
                  skin_leg_top=0.50, hip_x=0.038, arm_down_deg=18, skirt_top_y=0.60, skirt_hem_y=0.50,
                  palette=dict(cloth="#8566c9", skin="#f2cdb6", hair="#f0ecfa", boots="#5a3f4f", trim="#f0b6d6")),
    "GoldenDressGirl": dict(COMMON, height=1.72, gender="female", uid="golden_girl", fa="بانوی طلایی", en="Golden Lady",
                            hip_x=0.037, skirt_hem_y=0.12, arm_down_deg=20, material=dict(metallic=0.25, roughness=0.5),
                            palette=dict(cloth="#d3a63a", skin="#f0c8ae", hair="#4a3224", boots="#6b4a1e", trim="#f2dc8a")),
    "WhiteWeddingDressGirl": dict(COMMON, height=1.70, gender="female", uid="white_bride", fa="عروس سفید", en="White Bride",
                                  hip_x=0.036, skirt_hem_y=0.15, arm_down_deg=24,
                                  palette=dict(cloth="#f2eee6", skin="#f3cfb8", hair="#c7a06a", boots="#d9d2c8", trim="#e8d9c0")),
}
