"""summarize_device.py FILE — timings, memory and self-check from an on-device benchmark run."""
import json, statistics as st, sys
r = json.load(open(sys.argv[1])); print(r["device"], r["system"], "|", r["units"], "|", r["check"], "| peak MB", round(r["peakMB"]))
ok = [x for x in r["rows"] if x["timings"]]
def line(n, v): v = sorted(v); print(f"{n:12s} median {st.median(v):.2f}  p90 {v[int(.9 * len(v))]:.2f}  max {v[-1]:.2f} s")
for k in ("person", "garments", "recognition"): line(k, [x["timings"][k] for x in ok if k in x["timings"]])
line("render", [x["render"] for x in ok]); line("end to end", [x["render"] + x["timings"]["total"] for x in ok])
print(len(ok), "of", len(r["rows"]), "photos processed; no person found in", [x["photo"] for x in r["rows"] if x.get("error")])
