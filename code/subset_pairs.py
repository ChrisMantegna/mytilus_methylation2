#!/usr/bin/env python3
import gzip, sys
r1,r2,o1,o2,n=sys.argv[1:]
n=int(n)
def read_record(f):
    lines=[f.readline() for _ in range(4)]
    if not lines[0]:
        if any(lines): raise ValueError("Truncated FASTQ")
        return None
    if not all(lines) or not lines[0].startswith("@") or not lines[2].startswith("+") or len(lines[1].rstrip())!=len(lines[3].rstrip()):
        raise ValueError("Malformed FASTQ record")
    return lines
def name(h):
    return h.split()[0].removesuffix("/1").removesuffix("/2")
with gzip.open(r1,"rt") as a, gzip.open(r2,"rt") as b, gzip.open(o1,"wt") as c, gzip.open(o2,"wt") as d:
    for i in range(n):
        x,y=read_record(a),read_record(b)
        if x is None or y is None or name(x[0])!=name(y[0]): raise ValueError(f"Missing or nonmatching pair {i+1}")
        c.writelines(x); d.writelines(y)
print(f"Validated {n} synchronized FASTQ pairs")
