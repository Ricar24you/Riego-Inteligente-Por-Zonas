"""Grafica del calendario. La llama Prolog con Janus (py_call/2).

Python solo dibuja: recibe las barras y las horas ya calculadas por
Prolog. No decide nada del riego.
"""
import matplotlib

matplotlib.use("Agg")  # sin pantalla: dibuja directo a un archivo
import matplotlib.pyplot as plt

COLORES = {
    "completo": "#2D6A4F",
    "recortada": "#8A5300",
    "atorada": "#BA1A1A",
    "supuesta_abierta": "#707973",
    "abierta": "#4C6357",
    "fuga": "#BA1A1A",
}


def dibujar(barras, marcas, ruta):
    """barras: [[zona, ramal, inicio, fin, tipo], ...]
    marcas: [[minuto, "22:00"], ...]   ruta: archivo PNG de salida."""
    filas = sorted({(str(b[1]), str(b[0])) for b in barras})
    y_de = {fila: i for i, fila in enumerate(filas)}
    fig, ax = plt.subplots(figsize=(9, 0.55 * len(filas) + 1.4))
    for zona, ramal, inicio, fin, tipo in barras:
        y = y_de[(str(ramal), str(zona))]
        ax.barh(y, fin - inicio, left=inicio, height=0.6,
                color=COLORES.get(str(tipo), "#2D6A4F"))
        ax.text(inicio + 3, y, f"{zona}", va="center", color="white", fontsize=8)
    ax.set_yticks(range(len(filas)))
    ax.set_yticklabels([f"ramal {r} / {z}" for r, z in filas])
    ax.invert_yaxis()
    ax.set_xticks([m for m, _ in marcas])
    ax.set_xticklabels([h for _, h in marcas], fontsize=8)
    ax.set_xlim(marcas[0][0], marcas[-1][0])
    ax.grid(axis="x", alpha=0.3)
    ax.set_title("Calendario de riego (calculado por el gemelo en Prolog)")
    fig.tight_layout()
    fig.savefig(ruta, dpi=110)
    plt.close(fig)
    return True
