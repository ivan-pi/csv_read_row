"""Write the benchmark CSV files: python3 make_data.py outdir"""
import sys
import numpy as np
out = sys.argv[1]
rng = np.random.default_rng(1)
def write(name, a, f):
    with open(f"{out}/{name}", "w") as h:
        for r in a.tolist():
            h.write(",".join(map(f, r)) + "\n")
write("real_full_10.csv", rng.standard_normal((100000, 10)), repr)
write("real_full_3.csv", rng.standard_normal((300000, 3)), repr)
write("real_short_10.csv", rng.uniform(-1000, 1000, (200000, 10)), lambda x: f"{x:.3f}")
write("int_10.csv", rng.integers(-10**6, 10**6, (200000, 10)), str)
