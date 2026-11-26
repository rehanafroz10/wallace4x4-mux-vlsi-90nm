#!/usr/bin/env python3
"""Generate clean transistor-level CDL netlist from wallace4x4_mux_pnr.v + gsclib090.sp
(collapsing parasitic RC extraction nodes inside stdcells) and run Assura LVS on wallace4x4_mux_signoff.gds."""
import re
from pathlib import Path

PROJ = Path("/home/vlsi20/wallace4x4_project")
V_FILE = PROJ / "innovus/out/wallace4x4_mux_pnr.v"
SP_FILE = Path("/home/install/FOUNDRY/digital/90nm/dig/spice/gsclib090.sp")
OUT_DIR = PROJ / "layout/assura_gds/lvs_wallace4x4_mux"
OUT_DIR.mkdir(parents=True, exist_ok=True)
CDL_FILE = OUT_DIR / "wallace4x4_mux_pnr.cdl"

v_text = V_FILE.read_text()
sp_text = SP_FILE.read_text()

# Parse Verilog modules
mod_blocks = re.findall(r"module\s+(\w+)\s*\((.*?)\);\s*(.*?)endmodule", v_text, re.S)
subckt_ports = {}
for m in re.finditer(r"^\.SUBCKT\s+(\S+)\s+(.*)$", sp_text, re.M):
    subckt_ports[m.group(1)] = m.group(2).split()

mod_info = {}
for name, port_str, body in mod_blocks:
    ports_raw = [p.strip() for p in port_str.replace("\n", " ").split(",") if p.strip()]
    expanded = []
    for p in ports_raw:
        bm = re.search(rf"\b(?:input|output|inout)\s+\[(\d+):(\d+)\]\s+{re.escape(p)}\b", body)
        if bm:
            hi, lo = int(bm.group(1)), int(bm.group(2))
            step = -1 if hi >= lo else 1
            for idx in range(hi, lo + step, step):
                expanded.append(f"{p}[{idx}]")
        else:
            expanded.append(p)
    expanded += ["VDD", "VSS"]
    mod_info[name] = (expanded, body)
    subckt_ports[name] = expanded

def clean_net(tok: str) -> str:
    t = tok.strip()
    if t.startswith("\\"):
        t = t[1:].strip()
    return t.replace("[", "_").replace("]", "_")

def clean_stdcell_subckt(block: str) -> str:
    lines = block.splitlines()
    header = lines[0]
    ports = header.split()[2:]
    port_set = set(ports)

    # Merge continuation lines
    joined = []
    for line in lines[1:]:
        s = line.strip()
        if not s or s.startswith("*"):
            continue
        if s.startswith("+"):
            if joined:
                joined[-1] += " " + s[1:].strip()
        else:
            joined.append(s)

    parent = {}
    def find(x):
        while parent.get(x, x) != x:
            parent[x] = parent.get(parent[x], parent[x])
            x = parent[x]
        return x
    def union(a, b):
        ra, rb = find(a), find(b)
        if ra == rb:
            return
        # Prefer port name, then name without '#'
        if rb in port_set or ("#" in ra and "#" not in rb):
            ra, rb = rb, ra
        parent[rb] = ra

    mos_lines = []
    for s in joined:
        if s.startswith(".ENDS"):
            continue
        toks = s.split()
        lead = toks[0].upper()
        if lead.startswith("R"):
            union(toks[1], toks[2])
        elif lead.startswith("C"):
            continue
        elif lead.startswith("M"):
            mos_lines.append(toks)

    out = [header]
    for toks in mos_lines:
        # Mname d g s b model L=... W=...
        name = toks[0]
        d, g, src, b = [find(x) for x in toks[1:5]]
        model = toks[5]
        params = [t.lower() for t in toks[6:] if t.upper().startswith(("L=", "W="))]
        out.append(f"{name} {d} {g} {src} {b} {model} " + " ".join(params))
    out.append(".ENDS")
    return "\n".join(out)

cdl_lines = ["* Clean transistor-level CDL netlist for Assura LVS (wallace4x4_mux)\n"]

used_stdcells = ["AND2X1", "AND2XL", "AOI2BB1X1", "CLKXOR2X1", "INVXL", "MX2X1", "XOR2XL"]
for cell in used_stdcells:
    m = re.search(rf"(\.SUBCKT\s+{cell}\b.*?\.ENDS)", sp_text, re.S)
    assert m, f"Missing {cell} in gsclib090.sp"
    cdl_lines.append(clean_stdcell_subckt(m.group(1)) + "\n\n")

for name, (ports, body) in mod_info.items():
    is_top = (name == "wallace4x4_mux")
    port_list = [p.strip() if is_top else clean_net(p) for p in ports]
    cdl_lines.append(f".SUBCKT {name} " + " ".join(port_list) + "\n")
    body_clean = re.sub(r"//.*", "", body)
    body_clean = re.sub(r"\b(?:input|output|inout|wire)\b[^;]*;", "", body_clean)
    for im in re.finditer(r"(\w+)\s+(\S+)\s*\((.*?)\)\s*;", body_clean, re.S):
        ctype, iname, conns_str = im.group(1), im.group(2), im.group(3)
        conn_map = {"VDD": "VDD", "VSS": "VSS"}
        for pm in re.finditer(r"\.(\w+)\s*\(\s*([^)]+?)\s*\)", conns_str):
            pin_n, net_n = pm.group(1), pm.group(2).strip()
            if is_top and re.match(r"^[ABP]\[\d+\]$", net_n):
                conn_map[pin_n] = net_n
            else:
                conn_map[pin_n] = clean_net(net_n)
        ordered = [conn_map[p] for p in subckt_ports[ctype]]
        cdl_lines.append(f"X{iname} " + " ".join(ordered) + f" {ctype}\n")
    cdl_lines.append(".ENDS\n\n")

CDL_FILE.write_text("".join(cdl_lines))
print(f"Wrote clean CDL: {CDL_FILE} ({CDL_FILE.stat().st_size} bytes)")
