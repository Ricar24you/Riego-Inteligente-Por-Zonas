// Interfaz del gemelo. Solo pregunta al servidor Prolog y dibuja lo que
// responde. Aqui no hay reglas del riego: ni limites, ni prioridades,
// ni validaciones; todo eso lo contesta /api/.
const $ = (id) => document.getElementById(id);
let estado = null;
let k = 1;
let movidos = {};            // zona -> inicio propuesto por el usuario

async function api(ruta, cuerpo) {
  const opciones = cuerpo
    ? { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(cuerpo) }
    : {};
  const r = await fetch(ruta, opciones);
  const datos = await r.json();
  if (!r.ok) throw new Error(datos.error || "Error del servidor");
  return datos;
}

async function cargar() {
  try { pintar(await api(`/api/estado?k=${k}`)); } catch (e) { aviso(e.message); }
}

async function ajustar(cambios) {
  try { k = 1; pintar(await api("/api/ajustes", cambios)); } catch (e) { aviso(e.message); }
}

function aviso(texto) {
  $("alerta").textContent = texto;
  $("alerta").classList.toggle("oculto", !texto);
}

const pct = (m) => ((m - estado.ventana.inicio) / (estado.ventana.fin - estado.ventana.inicio)) * 100;
const chip = (clase, texto) => `<span class="chip ${clase}">${texto ?? clase}</span>`;
const lista = (xs) => (xs && xs.length ? `<ul>${xs.map((x) => `<li>${x}</li>`).join("")}</ul>` : "");

function pintar(e) {
  estado = e;
  movidos = {};
  aviso("");
  $("validacion").classList.add("oculto");
  // Encabezado y controles
  $("escenario").innerHTML = e.escenarios
    .map((s) => `<option value="${s.id}" ${s.id === e.escenario ? "selected" : ""}>${s.id.replaceAll("_", " ")}</option>`)
    .join("") + (e.escenario === "modificado" ? `<option selected>modificado</option>` : "");
  $("descripcion").textContent = e.descripcion;
  $("bomba").textContent = e.bomba;
  $("capacidad").textContent = `Lugares libres ahora: ${e.capacidad_util}`;
  $("eto").textContent = e.eto.hoy;
  $("eto-ref").textContent = `Referencia: ${e.eto.referencia}`;
  $("fin").textContent = e.ventana.hora_fin;
  $("ahora").textContent = `Ahora: ${e.ahora_hora} (minuto ${e.ahora})`;

  // Plan
  const p = e.plan;
  if (p.tipo === "calendario") {
    $("titulo-plan").textContent = "Calendario de la noche";
    $("pager").textContent = `Calendario ${p.k} de ${p.n}`;
  } else {
    $("titulo-plan").textContent = "El programa NO cabe";
    $("pager").textContent = "Plan con fallas";
    aviso(`El programa no cabe: se le falla a ${p.fallas.map((f) => f.zona).join(", ")}. Ver explicacion.`);
  }
  $("anterior").disabled = p.tipo !== "calendario" || p.k <= 1;
  $("siguiente").disabled = p.tipo !== "calendario" || p.k >= p.n;

  pintarLinea();
  pintarOcupacion();
  pintarExplicacion();
  pintarZonas();
}

function pintarLinea() {
  const e = estado;
  let horas = "";
  for (let m = e.ventana.inicio; m <= e.ventana.fin; m += 60) {
    const h = (e.ocupacion.find((o) => o.minuto === m) || {}).hora || "";
    if (h) horas += `<span style="left:${pct(m)}%">${h}</span>`;
  }
  $("horas").innerHTML = horas;
  const filas = e.zonas.map((z) => ({ id: z.zona, etiqueta: `<b>${z.zona}</b>ramal ${z.ramal}` }));
  if (e.plan.barras.some((b) => b.zona === "fuga")) filas.push({ id: "fuga", etiqueta: "<b>fuga</b>linea" });
  $("lineas").innerHTML = filas
    .map((f) => {
      const barras = e.plan.barras.filter((b) => b.zona === f.id);
      const html = barras
        .map((b) => {
          const ini = movidos[b.zona] ?? b.inicio;
          const fin = ini + (b.fin - b.inicio);
          const mover = b.tipo === "completo"
            ? `<button data-z="${b.zona}" data-d="-15" aria-label="antes">&lsaquo;</button>` : "<span></span>";
          const mover2 = b.tipo === "completo"
            ? `<button data-z="${b.zona}" data-d="15" aria-label="despues">&rsaquo;</button>` : "<span></span>";
          return `<div class="turno ${b.tipo} ${movidos[b.zona] !== undefined ? "movido" : ""}"
                       style="left:${pct(ini)}%;width:${pct(fin) - pct(ini)}%"
                       title="${b.zona}: ${b.hora_inicio}-${b.hora_fin} (${b.tipo})">
                    ${mover}<span>${b.hora_inicio}</span>${mover2}</div>`;
        })
        .join("");
      const ahora = e.ahora > e.ventana.inicio ? `<div class="ahora" style="left:${pct(e.ahora)}%"></div>` : "";
      return `<div class="fila-linea"><div class="etiqueta">${f.etiqueta}</div><div class="carril">${html}${ahora}</div></div>`;
    })
    .join("");
  document.querySelectorAll(".turno button").forEach((btn) =>
    btn.addEventListener("click", () => mover(btn.dataset.z, Number(btn.dataset.d))));
}

function pintarOcupacion() {
  $("ocupacion").innerHTML = estado.ocupacion
    .map((o) => {
      const clase = o.abiertas > o.bomba ? "exceso" : o.abiertas === o.bomba ? "lleno" : `n${o.abiertas}`;
      return `<div class="celda ${clase}" title="${o.hora}: ${o.abiertas} de ${o.bomba} (${o.zonas.join(", ")})"></div>`;
    })
    .join("");
}

function pintarExplicacion() {
  $("explicacion").innerHTML = estado.plan.explicacion
    .map((x) => {
      const falla = estado.plan.fallas.some((f) => f.zona === x.zona);
      const clase = x.zona === "programa" ? "programa" : falla ? "falla" : "";
      return `<div class="expl ${clase}"><strong>${x.zona}</strong>${x.lineas.map((l) => `<p>${l}</p>`).join("")}</div>`;
    })
    .join("");
  const linea = estado.linea
    .map((s) => `<div class="expl programa"><strong>Linea: ${s.situacion.replaceAll("_", " ")}</strong>${s.evidencia.map((l) => `<p>${l}</p>`).join("")}</div>`)
    .join("");
  const abrir = `<p class="ayuda">Se puede abrir ahora sin pasar la bomba: <b>${estado.abrir_ahora.si.join(", ") || "ninguna"}</b>.
                 No: ${estado.abrir_ahora.no.join(", ") || "-"}.</p>`;
  $("explicacion").innerHTML += linea + abrir;
}

function pintarZonas() {
  $("zonas").innerHTML = estado.zonas
    .map((z) => {
      const acc = z.decision.accion.split("(")[0];
      const lluvia = z.lluvia
        ? `<div class="dato">Lluvia: ${chip(z.lluvia.resultado)}</div>${lista(z.lluvia.evidencia.slice(1))}` : "";
      const riego = z.riego
        ? `<div class="dato">Rego de verdad: ${chip(z.riego.clase)} ${z.riego.minimo}-${z.riego.maximo} min</div>${lista(z.riego.evidencia)}` : "";
      const reclamo = z.reclamo ? `<div class="dato">Reclamo del dueno: ${chip("no_se_sabe", z.reclamo.replaceAll("_", " "))}</div>` : "";
      return `<div class="zona">
        <h4>${z.zona} <small>ramal ${z.ramal}</small></h4>
        <div class="dato">${z.cultivo.replaceAll("_", " ")} - ${z.dueno.replaceAll("_", " ")}${z.cubierta ? " - bajo cubierta" : ""}</div>
        <div class="dato">Hoy necesita <b>${z.dosis} min</b></div>
        <div class="edit">
          <input type="number" min="0" max="600" value="${z.requiere}" id="req-${z.zona}" title="minutos base (ETo de referencia)">
          <select id="pri-${z.zona}">${["alta", "media", "baja"].map((p) => `<option ${p === z.prioridad ? "selected" : ""}>${p}</option>`).join("")}</select>
          <button data-guardar="${z.zona}">Guardar</button>
        </div>
        <div class="dato">Valvula: ${chip(z.valvula.estado)}</div>${lista(z.valvula.evidencia)}
        ${lluvia}${riego}${reclamo}
        <div class="dato">Decision: ${chip(acc, acc.replaceAll("_", " "))}</div><div class="dato">${z.decision.texto}</div>
        <div class="dato"><b>Que falta:</b></div>${lista(z.que_falta)}
      </div>`;
    })
    .join("");
  document.querySelectorAll("[data-guardar]").forEach((b) =>
    b.addEventListener("click", () => {
      const z = b.dataset.guardar;
      ajustar({ requiere: { [z]: Number($(`req-${z}`).value) }, prioridad: { [z]: $(`pri-${z}`).value } });
    }));
}

// Mover un turno y preguntar al gemelo si el calendario sigue siendo valido.
async function mover(zona, delta) {
  const b = estado.plan.barras.find((x) => x.zona === zona);
  movidos[zona] = (movidos[zona] ?? b.inicio) + delta;
  const guardados = { ...movidos };
  pintarLinea();
  const turnos = estado.plan.barras
    .filter((x) => x.tipo === "completo")
    .map((x) => ({ zona: x.zona, inicio: guardados[x.zona] ?? x.inicio }));
  try {
    const r = await api("/api/validar", { turnos });
    $("validacion").innerHTML =
      `<strong>${r.valido ? "El gemelo dice: calendario valido" : "El gemelo dice: NO es valido"}</strong>` +
      r.condiciones.map((c) => `<div class="cond">${chip(c.resultado, c.resultado.replaceAll("_", " "))}<span><b>${c.condicion}:</b> ${c.detalle}</span></div>`).join("") +
      `<p class="ayuda">Es solo una prueba: para volver al calendario del gemelo, cambia de calendario o de noche.</p>`;
    $("validacion").classList.remove("oculto");
  } catch (e) { aviso(e.message); }
}

// Controles
$("escenario").addEventListener("change", async (ev) => {
  try { k = 1; pintar(await api("/api/escenario", { nombre: ev.target.value })); } catch (e) { aviso(e.message); }
});
$("bomba-menos").onclick = () => ajustar({ bomba: estado.bomba - 1 });
$("bomba-mas").onclick = () => ajustar({ bomba: estado.bomba + 1 });
$("eto-menos").onclick = () => ajustar({ eto_hoy: estado.eto.hoy - 0.5 });
$("eto-mas").onclick = () => ajustar({ eto_hoy: estado.eto.hoy + 0.5 });
$("fin-menos").onclick = () => ajustar({ ventana_fin: estado.ventana.fin - 30 });
$("fin-mas").onclick = () => ajustar({ ventana_fin: estado.ventana.fin + 30 });
$("anterior").onclick = () => { k -= 1; cargar(); };
$("siguiente").onclick = () => { k += 1; cargar(); };
$("hip-btn").onclick = async () => {
  try {
    const r = await api(`/api/hipotesis?eto=${$("hip-eto").value}`);
    $("hip-res").innerHTML = `Hoy: ${r.antes}<br>Con ETo ${$("hip-eto").value}: ${r.despues}<br>(Los hechos no cambian.)`;
  } catch (e) { aviso(e.message); }
};
$("graf-btn").onclick = async () => {
  const img = $("grafica");
  const r = await fetch(`/api/grafica.png?k=${k}&t=${Date.now()}`);
  if (!r.ok) { $("graf-msg").textContent = (await r.json()).error; return; }
  img.src = URL.createObjectURL(await r.blob());
  img.classList.remove("oculto");
  $("graf-msg").textContent = "Prolog calculo el calendario; Python solo lo dibujo.";
};

cargar();
