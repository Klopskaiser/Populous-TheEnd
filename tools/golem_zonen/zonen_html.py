"""Draufsicht der Trefferzonen der Golemin aus der JSON von tests/diag_golem_zone_map.gd.

Aufruf: python tools/golem_zonen/zonen_html.py <zonen.json> <zonen.html>
Zwei Felder (Stehen, Sitzen) im selben Massstab, Blick nach oben, rechts = rechte Seite der Figur.
Je Zone Umriss und Werte; Zonen lassen sich in der Tabelle ein- und ausblenden, Hover hebt hervor.
Dazu das tretende Bein der Tritt-Clips (kick_fit): beim Treffer und alles, was es ueber den Clip ueberstreicht.
"""
import html
import json
import sys

GROUP_COLORS = {"legs": "#d9822b", "arms": "#2b7bd9", "big": "#8e44ad", "air": "#16a085"}
GROUP_NAMES = {"legs": "Beine", "arms": "Arme", "big": "Ganzkörper", "air": "Luft"}
PX_PER_M = 14.0
GRID = 5.0


def fmt(v, nd=2):
    return f"{v:.{nd}f}".replace(".", ",")


def bounds(panel):
    xs, ys = [], []
    for z in panel["zones"]:
        for x, y in z["poly"]:
            xs.append(x)
            ys.append(y)
    s = panel["silhouette"]
    c = s["cell"]
    for iy, runs in s["rows"]:
        for a, b in runs:
            xs += [a * c, (b + 1) * c]
            ys += [iy * c, (iy + 1) * c]
    r = panel["melee_ring"]
    xs += [-r, r]
    ys += [-r, r]
    return min(xs), max(xs), min(ys), max(ys)


def run_rects(rows, c, X, Y):
    out = []
    for iy, runs in rows:
        for a, b in runs:
            out.append(f'<rect x="{X(a * c):.1f}" y="{Y((iy + 1) * c):.1f}" width="{(b - a + 1) * c * PX_PER_M:.1f}" height="{c * PX_PER_M + 0.3:.1f}"/>')
    return "".join(out)


def svg_panel(pid, title, panel, box):
    x0, x1, y0, y1 = box
    pad = 2.0
    x0, x1, y0, y1 = x0 - pad, x1 + pad, y0 - pad, y1 + pad
    w, h = (x1 - x0) * PX_PER_M, (y1 - y0) * PX_PER_M

    def X(x):
        return (x - x0) * PX_PER_M

    def Y(y):
        return (y1 - y) * PX_PER_M   # forward = up

    out = [f'<svg id="{pid}" class="panel" width="{w:.0f}" height="{h:.0f}" viewBox="0 0 {w:.0f} {h:.0f}">']
    # grid
    g = []
    gx = GRID * int(x0 // GRID)
    while gx <= x1:
        cls = "axis" if abs(gx) < 1e-6 else "grid"
        g.append(f'<line class="{cls}" x1="{X(gx):.1f}" y1="0" x2="{X(gx):.1f}" y2="{h:.0f}"/>')
        gx += GRID
    gy = GRID * int(y0 // GRID)
    while gy <= y1:
        cls = "axis" if abs(gy) < 1e-6 else "grid"
        g.append(f'<line class="{cls}" x1="0" y1="{Y(gy):.1f}" x2="{w:.0f}" y2="{Y(gy):.1f}"/>')
        if abs(gy) > 1e-6:
            g.append(f'<text class="gridlabel" x="3" y="{Y(gy) - 2:.1f}">{int(gy):+d} m</text>')
        gy += GRID
    out.append('<g>' + "".join(g) + '</g>')
    # silhouette
    s = panel["silhouette"]
    c = s["cell"]
    rects = []
    for iy, runs in s["rows"]:
        for a, b in runs:
            rects.append(f'<rect x="{X(a * c):.1f}" y="{Y((iy + 1) * c):.1f}" width="{(b - a + 1) * c * PX_PER_M:.1f}" height="{c * PX_PER_M + 0.3:.1f}"/>')
    out.append('<g class="silhouette">' + "".join(rects) + '</g>')
    # kicking legs (hidden until switched on)
    for f in panel.get("kick_fit", []):
        out.append(f'<g class="kick sweep off" data-k="{pid}-sweep">' + run_rects(f["sweep"], f["cell"], X, Y) + '</g>')
    for f in panel.get("kick_fit", []):
        out.append(f'<g class="kick impact off" data-k="{pid}-impact">' + run_rects(f["leg_at_impact"], f["cell"], X, Y) + '</g>')
    # zones
    for i, z in enumerate(panel["zones"]):
        pts = " ".join(f"{X(x):.1f},{Y(y):.1f}" for x, y in z["poly"])
        col = GROUP_COLORS.get(z["group"], "#666")
        out.append(f'<polygon class="zone" data-z="{pid}-{i}" points="{pts}" style="fill:{col};stroke:{col}"><title>{html.escape(z["name"])}</title></polygon>')
    # circles
    tr, mr = panel["target_radius"], panel["melee_ring"]
    out.append(f'<circle class="target" cx="{X(0):.1f}" cy="{Y(0):.1f}" r="{tr * PX_PER_M:.1f}"><title>Zielkreis {fmt(tr)} m</title></circle>')
    out.append(f'<circle class="melee" cx="{X(0):.1f}" cy="{Y(0):.1f}" r="{mr * PX_PER_M:.1f}"><title>Nahkampfring {fmt(mr)} m</title></circle>')
    if "seat" in panel:
        pts = " ".join(f"{X(x):.1f},{Y(y):.1f}" for x, y in panel["seat"])
        out.append(f'<polygon class="seat" points="{pts}"><title>Sitzfläche</title></polygon>')
    if "trample_radius" in panel:
        r = panel["trample_radius"]
        out.append(f'<circle class="trample" cx="{X(0):.1f}" cy="{Y(0):.1f}" r="{r * PX_PER_M:.1f}"><title>Trampelradius {fmt(r)} m</title></circle>')
    out.append(f'<circle class="origin" cx="{X(0):.1f}" cy="{Y(0):.1f}" r="2.5"/>')
    out.append(f'<text class="dir" x="{X(0) + 6:.1f}" y="14">▲ Blick</text>')
    out.append('</svg>')
    return "".join(out)


def table(pid, panel):
    rows = []
    for i, z in enumerate(panel["zones"]):
        col = GROUP_COLORS.get(z["group"], "#666")
        extra = []
        for k, label in (("radius_m", "Radius"), ("flaeche_m", "Fläche"), ("vorn_m", "vorn"), ("hinten_m", "hinten"),
                         ("breite_m", "Breite"), ("versatz_m", "Versatz"), ("mitte_vorn_m", "Mitte vorn")):
            if k in z:
                extra.append(f"{label} {fmt(z[k], 1)} m")
        dps = z["damage"] / z["cooldown"] if z["cooldown"] > 0 else 0
        rows.append(
            f'<tr data-z="{pid}-{i}"><td><input type="checkbox" checked data-z="{pid}-{i}"></td>'
            f'<td><span class="sw" style="background:{col}"></span>{html.escape(z["name"])}</td>'
            f'<td class="n">{z["damage"]}</td><td class="n">{z["targets"]}</td><td class="n">{fmt(z["cooldown"])} s</td>'
            f'<td class="n">{fmt(z["windup"])} s</td><td class="n">{fmt(dps, 1)}</td><td>{", ".join(extra)}</td></tr>')
    return ('<table><thead><tr><th></th><th>Angriff</th><th>Schaden</th><th>Ziele</th><th>Abklingzeit</th>'
            '<th>Ausholen</th><th>Schaden/s je Ziel</th><th>Maße</th></tr></thead><tbody>' + "".join(rows) + '</tbody></table>')


def kick_table(pid, panel):
    fits = panel.get("kick_fit", [])
    if not fits:
        return ""
    rows = []
    for f in fits:
        z = f["zone"]
        xs = [p[0] for p in z["poly"]]
        ys = [p[1] for p in z["poly"]]
        li, sw = f["leg_impact_ext"], f["sweep_ext"]
        side = "rechts" if f["leg"] == "right" else "links"
        rows.append(f'<tr><td>{html.escape(f["clip"])} ({side})</td>'
                    f'<td class="n">{fmt(min(ys), 1)} … {fmt(max(ys), 1)}</td><td class="n">{fmt(li["y0"], 1)} … {fmt(li["y1"], 1)}</td>'
                    f'<td class="n">{fmt(sw["y0"], 1)} … {fmt(sw["y1"], 1)}</td>'
                    f'<td class="n">{fmt(min(xs), 1)} … {fmt(max(xs), 1)}</td><td class="n">{fmt(li["x0"], 1)} … {fmt(li["x1"], 1)}</td>'
                    f'<td class="n">{fmt(sw["x0"], 1)} … {fmt(sw["x1"], 1)}</td></tr>')
    return (f'<div class="kicksw"><label><input type="checkbox" data-k="{pid}-impact"> Bein beim Treffer</label>'
            f'<label><input type="checkbox" data-k="{pid}-sweep"> Bein über den ganzen Tritt</label></div>'
            '<table class="kt"><thead><tr><th>Tritt</th><th>Bahn längs</th><th>Bein Treffer</th><th>Bein ganz</th>'
            '<th>Bahn quer</th><th>Bein Treffer</th><th>Bein ganz</th></tr></thead><tbody>' + "".join(rows) + '</tbody></table>')


def main():
    src, dst = sys.argv[1], sys.argv[2]
    d = json.load(open(src, encoding="utf-8"))
    st, si = d["stand"], d["sit"]
    b1, b2 = bounds(st), bounds(si)
    box = (min(b1[0], b2[0]), max(b1[1], b2[1]), min(b1[2], b2[2]), max(b1[3], b2[3]))
    h = fmt(d["height_m"], 1)
    legend = "".join(f'<span><i style="background:{c}"></i>{GROUP_NAMES[g]}</span>' for g, c in GROUP_COLORS.items())

    def info(p, sit):
        parts = [f'Zielkreis <b>{fmt(p["target_radius"])} m</b>', f'Nahkampfring {fmt(p["melee_ring"])} m',
                 f'höchstens {p["melee_max"]} Nahkämpfer', f'Modell {fmt(p["silhouette"]["area_m2"], 1)} m²']
        if not sit:
            parts += [f'Trampelradius {fmt(p["trample_radius"])} m', f'Aggro-Radius {fmt(p["aggro_radius"], 1)} m']
        else:
            parts += [f'Reichweite der Sitzangriffe {fmt(p["reach"], 1)} m']
        return " · ".join(parts)

    modell = d.get("model", "")      # seit 2026-12-07 auch Daemon und Genesis (diag_golem_zone_map.gd, drittes Argument)
    wer, wer_gen = ("Dämonengolem", "des Dämonengolems") if "demon" in modell else ("Genesisgolem", "des Genesisgolems") if "genesis" in modell else ("Golemin", "der Golemin")
    page = f"""<!DOCTYPE html>
<html lang="de"><head><meta charset="utf-8"><title>Trefferzonen {wer} {h} m</title>
<style>
:root {{ --fg:#1d1d1f; --mut:#6b6b70; --bg:#fafaf8; --line:#e2e2de; }}
body {{ font: 14px/1.45 system-ui, sans-serif; color:var(--fg); background:var(--bg); margin:24px; }}
h1 {{ font-size:20px; margin:0 0 4px; }} h2 {{ font-size:16px; margin:0 0 4px; }}
.sub {{ color:var(--mut); margin-bottom:16px; }}
.wrap {{ display:flex; gap:28px; flex-wrap:wrap; align-items:flex-start; }}
.col {{ background:#fff; border:1px solid var(--line); border-radius:10px; padding:14px; }}
.info {{ color:var(--mut); font-size:13px; margin-bottom:8px; max-width:640px; }}
.legend span {{ margin-right:14px; font-size:13px; }} .legend i {{ display:inline-block; width:12px; height:12px; border-radius:3px; margin-right:5px; vertical-align:-1px; opacity:.8; }}
svg .grid {{ stroke:#eee; }} svg .axis {{ stroke:#ccc; }} svg .gridlabel {{ font-size:10px; fill:#aaa; }}
svg .silhouette rect {{ fill:#3a3a3c; opacity:.55; }}
svg .zone {{ fill-opacity:.16; stroke-width:1.5; cursor:pointer; transition: fill-opacity .1s; }}
svg .zone.hi {{ fill-opacity:.45; stroke-width:3; }} svg .zone.off {{ display:none; }}
svg .target {{ fill:none; stroke:#c0392b; stroke-width:2; stroke-dasharray:6 4; }}
svg .melee {{ fill:none; stroke:#c0392b; stroke-width:1; stroke-dasharray:2 3; opacity:.7; }}
svg .trample {{ fill:none; stroke:#555; stroke-width:1; stroke-dasharray:1 3; }}
svg .seat {{ fill:none; stroke:#111; stroke-width:1.2; }}
svg .kick.off {{ display:none; }} svg .kick.sweep rect {{ fill:#d9822b; opacity:.22; }} svg .kick.impact rect {{ fill:#8a3d00; opacity:.75; }}
.kicksw {{ margin-top:10px; font-size:13px; }} .kicksw label {{ margin-right:16px; cursor:pointer; }}
svg .origin {{ fill:#c0392b; }} svg .dir {{ font-size:11px; fill:var(--mut); }}
table {{ border-collapse:collapse; margin-top:10px; font-size:13px; }}
th, td {{ padding:3px 8px; border-bottom:1px solid var(--line); text-align:left; white-space:nowrap; }}
th {{ color:var(--mut); font-weight:500; }} td.n {{ text-align:right; font-variant-numeric: tabular-nums; }}
tr.hi td {{ background:#fff6dd; }} .sw {{ display:inline-block; width:10px; height:10px; border-radius:2px; margin-right:6px; opacity:.8; }}
.key {{ font-size:12px; color:var(--mut); margin-top:6px; }}
</style></head><body>
<h1>Trefferzonen {wer_gen} bei {h} m (Stufe {d["level"]})</h1>
<div class="sub">Draufsicht, Blick nach oben, rechts = rechte Seite der Figur, Raster 5 m, beide Felder im selben Maßstab.
Umrisse wie die Debugansicht im Spiel (Taste G); grau das Modell in derselben Pose (idle / sit_idle, Bild 0).
Grundzielzahl {d["max_targets"]}; Maßstab des Modells {fmt(d["model_scale"], 4)}, Breite der Balance {fmt(d["body_width_scale"], 4)}, Grundfläche ×{fmt(d["body_footprint_scale"])}.</div>
<div class="legend">{legend}<span style="color:#c0392b">- - Zielkreis</span><span style="color:#c0392b">··· Nahkampfring</span></div>
<div class="wrap">
<div class="col"><h2>Stehen</h2><div class="info">{info(st, False)}</div>{svg_panel("st", "Stehen", st, box)}{table("st", st)}{kick_table("st", st)}
<div class="key">Handschlag und Trommeln schlägt sie gebückt; der Luftschlag trifft nur Luftschiffe und erst, wenn sie dem Schiff zugewandt ist (bis 25°).</div></div>
<div class="col"><h2>Sitzen</h2><div class="info">{info(si, True)}</div>{svg_panel("si", "Sitzen", si, box)}{table("si", si)}{kick_table("si", si)}
<div class="key">Mittelpunkt = Mitte der Sitzfläche (schwarzes Rechteck); die Füße liegen {fmt(si["feet"][1], 1)} m davor.
Die Trittbahn endet mit Absicht ein Stück hinter der gestreckten Schuhspitze (0,14 Modellmeter, Spieltest 2026-11-18).</div></div>
</div>
<script>
const sel = (z) => document.querySelectorAll('[data-z="' + z + '"]');
document.querySelectorAll('[data-z]').forEach(el => {{
  const z = el.dataset.z;
  if (el.tagName === 'INPUT') {{
    el.addEventListener('change', () => document.querySelectorAll('polygon[data-z="' + z + '"]').forEach(p => p.classList.toggle('off', !el.checked)));
    return;
  }}
  el.addEventListener('mouseenter', () => sel(z).forEach(e => e.classList.add('hi')));
  el.addEventListener('mouseleave', () => sel(z).forEach(e => e.classList.remove('hi')));
}});
document.querySelectorAll('input[data-k]').forEach(el => el.addEventListener('change',
  () => document.querySelectorAll('g[data-k="' + el.dataset.k + '"]').forEach(g => g.classList.toggle('off', !el.checked))));
</script>
</body></html>"""
    open(dst, "w", encoding="utf-8").write(page)
    print("geschrieben:", dst)


if __name__ == "__main__":
    main()
