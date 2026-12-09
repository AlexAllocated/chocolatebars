"""Render original logo-free Tartarus housing artwork in HandCaster layout coordinates."""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1] / "Media"
ROOT.mkdir(exist_ok=True)

def render(name, height, shapes, lines):
    width = 8.15
    size = 1024
    canvas = Image.new("RGBA", (size, size))
    draw = ImageDraw.Draw(canvas)
    def points(poly):
        return [(round(x * size / width), round(y * size / height)) for x, y in poly]
    for poly, fill, outline in shapes:
        p = points(poly)
        draw.polygon(p, fill=fill)
        draw.line(p + [p[0]], fill=outline, width=5, joint="curve")
    for path, color, weight in lines:
        draw.line(points(path), fill=color, width=weight, joint="curve")
    if name == "Tartarus":
        # The inset wheel and circular thumb hub remain visible between input zones.
        wheel = points([(4.59, 3.34), (5.68, 4.84)])
        draw.rounded_rectangle(wheel, radius=30, fill="#10161c", outline="#596771", width=4)
        for step in range(11):
            y = 3.42 + 0.123 * step
            draw.line(points([(4.66, y), (5.58, y)]), fill="#53616a", width=4)
        for radius, fill, edge in [(0.87, "#161f26", "#6b7c83"), (0.68, "#26343e", "#43535d"),
                                   (0.35, "#34464b", "#7c9296"), (0.21, "#26363c", "#52686c")]:
            draw.ellipse(points([(6.77-radius, 4.20-radius), (6.77+radius, 4.20+radius)]),
                         fill=fill, outline=edge, width=5)
        for x, y in [(0.35, 0.64), (5.43, 0.26), (5.43, 4.96), (7.80, 5.66)]:
            draw.ellipse(points([(x-.05, y-.05), (x+.05, y+.05)]), fill="#10171c", outline="#76818a", width=2)
    canvas.resize((512, 512), Image.Resampling.LANCZOS).save(ROOT / (name + ".tga"))

shell = [(0.10,.60),(.23,.42),(2.4,.12),(5.45,.06),(5.72,.25),(5.74,1.75),(6.19,1.8),(7.20,2.27),(7.76,3.18),(8.0,4.57),(7.86,5.14),(8.01,5.68),(7.47,6.47),(6.10,6.56),(5.69,6.03),(5.35,5.38),(4.73,5.12),(2.14,5.10),(1.25,5.39),(.73,4.99),(.50,3.87)]
deck = [(.23,.72),(.34,.52),(2.15,.29),(5.37,.18),(5.56,.32),(5.52,4.9),(4.94,4.99),(2.14,4.97),(1.23,5.21),(.81,4.83)]
thumb = [(5.8,2.14),(6.28,2.07),(7.02,2.43),(7.59,3.16),(7.83,4.47),(7.66,5.22),(7.24,5.23),(5.74,5.04)]
render("Tartarus", 6.64, [(shell,"#171e26","#77828b"),(deck,"#252f39","#465360"),(thumb,"#29343c","#52616a")],
       [([(0.82,4.72),(1.23,5.03),(2.10,4.83),(4.95,4.85)],"#758891",3),
        ([(5.72,1.98),(5.64,4.98),(5.81,5.36)],"#91a8b0",3),
        ([(6.75,2.58),(7.08,2.78)],"#62c7b4",4)])
palm = [(.83,3.76),(1.26,3.35),(2.32,3.07),(4.46,3.04),(5.23,3.26),(5.50,3.77),(5.64,7.69),(5.42,8.24),(4.95,8.57),(3.94,8.77),(2.18,8.77),(1.28,8.54),(.71,8.15),(.51,7.53)]
rest = [(.85,6.48),(1.28,6.69),(2.75,6.89),(4.04,6.86),(5.21,6.66),(5.32,7.59),(5.10,8.05),(4.66,8.30),(3.96,8.45),(2.30,8.43),(1.44,8.23),(.99,7.90),(.82,7.51)]
render("Palm",8.92,[(palm,"#1c242c","#52616c"),(rest,"#273039","#626e77")],
       [([(1.4,7.1),(2.68,7.30),(4.15,7.26),(4.84,7.12)],"#343f49",3)])
