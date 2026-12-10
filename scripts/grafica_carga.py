"""scripts/grafica_carga.py: gráfica de la E06 (sesiones a la vez frente a p50 y p95) para el informe.

Lee la tabla de niveles de una evidencia de scripts/carga.sh y escribe un SVG sin dependencias
(solo la biblioteca estándar), con la línea del objetivo de CA3 (p95 < 200 ms).
Uso: python3 scripts/grafica_carga.py docs/evidencias/F6/F6-carga-buscar.txt docs/evidencias/F6/F6-usuarios-p95.svg
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

AZUL, NARANJA = "#257de0", "#f47230"          # series 1 y 2 de la paleta categórica
TEXTO, TEXTO2, REJILLA = "#191919", "#666666", "#e7e7e7"
W, H = 400, 300
X0, X1, Y0, Y1 = 46, 312, 262, 66               # área del gráfico (y crece hacia abajo)


def niveles(ruta: Path) -> list[tuple[int, float, float]]:
    """Filas «sesiones búsquedas p50 p95 …» del primer bloque de niveles (sin conflicto)."""
    filas, dentro = [], False
    for linea in ruta.read_text(encoding="utf-8").splitlines():
        if linea.lstrip().startswith("sesiones"):
            if filas:
                break
            dentro = True
            continue
        m = re.match(r"\s*(\d+)\s+\d+\s+([\d.]+)\s+([\d.]+)\s", linea)
        if dentro and m:
            filas.append((int(m[1]), float(m[2]) / 1000, float(m[3]) / 1000))
        elif dentro and filas:
            break
    return filas


def svg(filas: list[tuple[int, float, float]]) -> str:
    xmax = max(s for s, _, _ in filas)
    ymax = max(p95 for _, _, p95 in filas)
    paso = 5 if ymax > 10 else 2 if ymax > 4 else 1
    ytope = paso * (int(ymax / paso) + 1)
    x = lambda s: X0 + (X1 - X0) * s / xmax
    y = lambda v: Y0 - (Y0 - Y1) * v / ytope
    p = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
         f'font-family="Helvetica, Arial, sans-serif" role="img" '
         f'aria-label="Latencia p50 y p95 de la búsqueda según las sesiones a la vez">',
         f'<rect width="{W}" height="{H}" fill="#ffffff"/>',
         f'<text x="12" y="22" font-size="13" font-weight="bold" fill="{TEXTO}">Tiempo de búsqueda según las sesiones a la vez</text>',
         f'<text x="12" y="39" font-size="10" fill="{TEXTO2}">BUSCAR_HIBRIDA antes de F5 · Oracle Free (2 CPU) · segundos</text>']
    for v in range(0, ytope + 1, paso):                                   # rejilla y eje Y
        p.append(f'<line x1="{X0}" x2="{X1}" y1="{y(v):.1f}" y2="{y(v):.1f}" stroke="{REJILLA}" stroke-width="1"/>')
        p.append(f'<text x="{X0 - 6}" y="{y(v) + 3.5:.1f}" font-size="10" fill="{TEXTO2}" text-anchor="end">{v} s</text>')
    for s, _, _ in filas:                                                  # eje X
        p.append(f'<text x="{x(s):.1f}" y="{Y0 + 15}" font-size="10" fill="{TEXTO2}" text-anchor="middle">{s}</text>')
    p.append(f'<text x="{(X0 + X1) / 2:.0f}" y="{Y0 + 30}" font-size="10" fill="{TEXTO2}" text-anchor="middle">sesiones buscando a la vez</text>')
    yo = y(0.2)                                                           # objetivo de CA3
    p.append(f'<line x1="{X0}" x2="{X1}" y1="{yo:.1f}" y2="{yo:.1f}" stroke="{TEXTO2}" stroke-width="1.5" stroke-dasharray="4 3"/>')
    p.append(f'<text x="{X1 + 6}" y="{yo + 3.5:.1f}" font-size="10" fill="{TEXTO2}">objetivo 0,2 s</text>')
    for nombre, i, color in (("p95", 2, AZUL), ("p50", 1, NARANJA)):    # series con etiqueta al final
        puntos = " ".join(f"{x(f[0]):.1f},{y(f[i]):.1f}" for f in filas)
        p.append(f'<polyline points="{puntos}" fill="none" stroke="{color}" stroke-width="2" stroke-linejoin="round"/>')
        for f in filas:
            p.append(f'<circle cx="{x(f[0]):.1f}" cy="{y(f[i]):.1f}" r="4" fill="{color}" stroke="#ffffff" stroke-width="2"/>')
        ult = filas[-1]
        p.append(f'<text x="{X1 + 8}" y="{y(ult[i]) + 3.5:.1f}" font-size="10" fill="{TEXTO}">{nombre} {f"{ult[i]:.1f}".replace(".", ",")} s</text>')
    p.append(f'<rect x="12" y="49" width="10" height="3" fill="{AZUL}"/>'
             f'<text x="26" y="53" font-size="10" fill="{TEXTO}">p95</text>'
             f'<rect x="56" y="49" width="10" height="3" fill="{NARANJA}"/>'
             f'<text x="70" y="53" font-size="10" fill="{TEXTO}">p50</text>')
    p.append("</svg>")
    return "\n".join(p) + "\n"


def main() -> None:
    entrada, salida = Path(sys.argv[1]), Path(sys.argv[2])
    filas = niveles(entrada)
    if len(filas) < 2:
        sys.exit(f"No encuentro al menos dos niveles en {entrada}")
    salida.write_text(svg(filas), encoding="utf-8")
    print(f"{salida}: {len(filas)} niveles " + ", ".join(f"{s} ses. p95 {p95:.1f} s" for s, _, p95 in filas))


if __name__ == "__main__":
    main()
