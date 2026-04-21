
function setupPasswordToggle() {
    const toggleBtns = document.querySelectorAll('#togglePassword');

    toggleBtns.forEach((toggleBtn) => {
        const wrapper = toggleBtn.closest('.password-wrapper');
        const passwordInput = wrapper.querySelector('input[type="password"], input[type="text"]');
        const eyeIcon = toggleBtn.querySelector('i');

        if (toggleBtn && passwordInput && eyeIcon) {
            toggleBtn.addEventListener('click', () => {
                const isPassword = passwordInput.type === 'password';
                passwordInput.type = isPassword ? 'text' : 'password';

                eyeIcon.classList.toggle('fa-eye');
                eyeIcon.classList.toggle('fa-eye-slash');
            });
        }
    });
}

/* Fin de la sección para el ojo */
/* Fin de la sección para el ojo */


const STORAGE = {
  SESSION: "peje_session",
  EVENTS: "peje_events",
  TICKET_PRICES: "peje_ticket_prices"
};

const API_BASE =
  (typeof window !== "undefined" && window.PEJE_API_BASE) || "http://127.0.0.1:5000";

function apiUrl(path) {
  const p = path.startsWith("/") ? path : `/${path}`;
  return `${String(API_BASE).replace(/\/$/, "")}${p}`;
}

async function apiFetchJson(path, options = {}) {
  const url = apiUrl(path);
  const opts = { ...options };
  opts.headers = { ...(opts.headers || {}) };
  if (opts.body && typeof opts.body === "string" && !opts.headers["Content-Type"]) {
    opts.headers["Content-Type"] = "application/json";
  }
  const res = await fetch(url, opts);
  let data = null;
  try {
    const text = await res.text();
    if (text) data = JSON.parse(text);
  } catch {
    data = null;
  }
  return { res, data };
}

async function refreshEventsFromBackend() {
  try {
    const { res, data } = await apiFetchJson("/api/supervisar-eventos", { method: "POST" });
    if (res && res.ok && data && data.success && Array.isArray(data.data)) {
      const savedPrices = getSavedTicketPrices();
      state.events = data.data.map((e) => {
        const fechaRaw = e.fecha ?? e.Fecha;
        const catRaw = e.categoria ?? e.Categoria;
        const urlRaw =
          e.url ??
          e.URL ??
          e.evento_url ??
          e.EventoURL ??
          e.url_evento ??
          e.UrlEvento ??
          e.link ??
          e.Link;
        const rawPrice =
          e.precio_boleto ??
          e.PrecioBoleto ??
          e.precio ??
          e.Precio ??
          e.ticket_price ??
          e.TicketPrice ??
          e.precioTicket ??
          e.PrecioTicket;
        const eventId = e.id ?? e.ID;
        const parsedPrice = Number(rawPrice);
        const precioBoleto =
          Number.isFinite(parsedPrice) && parsedPrice > 0
            ? parsedPrice
            : Number(savedPrices[eventId]) > 0
              ? Number(savedPrices[eventId])
              : 0;
        return {
          id: eventId,
          nombre: (e.titulo ?? e.Titulo ?? e.nombre ?? e.Nombre ?? "").trim() || "—",
          fecha: normalizeFechaFromApiForState(fechaRaw),
          ubicacion: (e.ubicacion ?? e.Ubicacion ?? "").trim(),
          capacidad: Number(e.capacidad ?? e.Capacidad ?? 0) || 0,
          descripcion: (e.descripcion ?? e.Descripcion ?? "").trim(),
          categoria: String(catRaw != null ? catRaw : "").trim() || "General",
          url: String(urlRaw != null ? urlRaw : "").trim(),
          precioBoleto,
          // Esta es la línea clave para los boletos:
                    boletosGenerados: Number(e.boletos_generados ?? e.BoletosGenerados ?? 0)

        };
      });
    }
  } catch (e) {
    console.warn("Error cargando eventos desde BD:", e);
  }
}



/*boletos general*/
// --- API GENERAR BOLETOS ---
async function apiPostGenerarBoletos(eventoId, precio) {
  const { res, data } = await apiFetchJson("/api/generar-boletos", {
    method: "POST",
    body: JSON.stringify({
      evento_id: eventoId,
      precio: precio
    })
  });
  return { ok: res.ok, data };
}
/*boletos general*/






function mapApiUserToSession(apiUser) {
  if (!apiUser || typeof apiUser !== "object") return null;
  const email = String(apiUser.email ?? apiUser.correo ?? apiUser.Correo ?? "").trim();
  const tipoRaw = apiUser.tipo ?? apiUser.rol ?? apiUser.Tipo ?? apiUser.Rol ?? "";
  const role = String(tipoRaw).trim().toLowerCase();
  if (!email) return null;
  const idVal = apiUser.id ?? apiUser.idUsuario ?? apiUser.ID ?? apiUser.user_id;
  const userId = idVal != null && idVal !== "" ? Number(idVal) : NaN;
  return {
    email,
    role,
    userId: Number.isFinite(userId) ? userId : null
  };
}

function normalizeUsuarioRow(row) {
  if (!row || typeof row !== "object") {
    return { id: 0, nombre: "—", correo: "", rol: "usuario" };
  }
  const idVal = row.id ?? row.idUsuario ?? row.ID;
  let id = Number(idVal);
  if (!Number.isFinite(id)) id = 0;
  return {
    id,
    nombre: String(row.nombre ?? row.Nombre ?? "").trim() || "—",
    correo: String(row.correo ?? row.email ?? row.Correo ?? "").trim(),
    rol: String(row.tipo ?? row.rol ?? row.Tipo ?? "usuario").trim().toLowerCase()
  };
}

async function refreshUsersFromBackend() {
  const session = getSession();
  if (!session) return;
  try {
    const { res, data } = await apiFetchJson("/api/usuarios", { method: "GET" });
    if (!res.ok || !data || !data.success || !Array.isArray(data.data)) return;
    state.users = data.data.map(normalizeUsuarioRow);
    
  } catch (e) {
    console.warn("refreshUsersFromBackend", e);
    
    
  }
}

const EVENT_CATEGORY_PRESETS = [
  "General",
  "Concierto",
  "Deportes",
  "Teatro",
  "Conferencia",
  "Festival"
];

function normalizeFechaFromApiForState(raw) {
  if (raw == null || raw === "") return "";
  const s = String(raw).trim().replace("T", " ");
  if (/^\d{4}-\d{2}-\d{2}$/.test(s)) return `${s} 00:00:00`;
  if (/^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$/.test(s)) return `${s}:00`;
  return s;
}

function pad2(n) {
  return String(Math.max(0, Math.min(59, Number(n) || 0))).padStart(2, "0");
}

function pad2h(n) {
  return String(Math.max(0, Math.min(23, Number(n) || 0))).padStart(2, "0");
}

function parseDbDateTimeParts(raw) {
  if (raw == null || raw === "") return { ymd: "", hhmm: "12:00" };
  let s = String(raw).trim();
  if (typeof raw === "object" && raw instanceof Date && !Number.isNaN(raw.getTime())) {
    const y = raw.getFullYear();
    const mo = String(raw.getMonth() + 1).padStart(2, "0");
    const d = String(raw.getDate()).padStart(2, "0");
    const H = String(raw.getHours()).padStart(2, "0");
    const M = String(raw.getMinutes()).padStart(2, "0");
    return { ymd: `${y}-${mo}-${d}`, hhmm: `${H}:${M}` };
  }
  s = s.replace("T", " ").replace(/\.\d+/, "").replace(/Z$/i, "").trim();
  const dm = s.match(/(\d{4}-\d{2}-\d{2})/);
  const ymd = dm ? dm[1] : "";
  let hhmm = "12:00";
  const afterDate = dm ? s.slice(s.indexOf(dm[0]) + dm[0].length) : s;
  const tm = afterDate.match(/(\d{1,2}):(\d{2})(?::\d{2})?/);
  if (tm) hhmm = `${pad2h(tm[1])}:${pad2(tm[2])}`;
  return { ymd, hhmm };
}

function formatMysqlDatetime(ymd, hhmm) {
  const m = /^(\d{2}):(\d{2})$/.exec((hhmm || "00:00").trim());
  const h = m ? m[1] : "00";
  const min = m ? m[2] : "00";
  return `${ymd} ${h}:${min}:00`;
}

function getTodayYmdLocal() {
  const d = new Date();
  const y = d.getFullYear();
  const mo = String(d.getMonth() + 1).padStart(2, "0");
  const da = String(d.getDate()).padStart(2, "0");
  return `${y}-${mo}-${da}`;
}

function renderHour24SelectOptions() {
  return Array.from({ length: 24 }, (_, i) => {
    const v = pad2h(i);
    return `<option value="${v}">${v}</option>`;
  }).join("");
}

function renderMinuteSelectOptions() {
  return Array.from({ length: 60 }, (_, i) => {
    const v = pad2(i);
    return `<option value="${v}">${v}</option>`;
  }).join("");
}

function applyHour24ToBothUIs(hhmm) {
  if (!hhmm) return;
  const safeTime = hhmm.substring(0, 5);
  const parts = safeTime.split(":");
  const H = parts[0] != null && parts[0] !== "" ? parseInt(parts[0], 10) : 12;
  const M = parts[1] != null && parts[1] !== "" ? parseInt(parts[1], 10) : 0;
  const h = pad2h(Number.isFinite(H) ? H : 12);
  const m = pad2(Number.isFinite(M) ? M : 0);
  const hEl = $("#evHora24Hour");
  const mEl = $("#evHora24Minute");
  if (hEl) hEl.value = h;
  if (mEl) mEl.value = m;
}

function getHour24FromFormFields() {
  const hEl = $("#evHora24Hour");
  const mEl = $("#evHora24Minute");
  if (!hEl || !mEl) return "12:00";
  const H = parseInt(hEl.value, 10);
  const M = parseInt(mEl.value, 10);
  return `${pad2h(Number.isFinite(H) ? H : 12)}:${pad2(Number.isFinite(M) ? M : 0)}`;
}



function buildMysqlDatetimeFromForm() {
  const ymd = ($("#evFecha") && $("#evFecha").value) || "";
  if (!ymd) return "";
  return formatMysqlDatetime(ymd, getHour24FromFormFields());
}

function fillEventDatetimeFromDbString(raw) {
  const { ymd, hhmm } = parseDbDateTimeParts(raw);
  const y = $("#evFecha");
  const minYmd = getTodayYmdLocal();
  const safeYmd = ymd || (raw != null && String(raw).trim() !== "" ? extractYmdFromRaw(raw) : "");
  if (y) y.min = minYmd;
  if (y && safeYmd) {
    y.value = safeYmd;
    requestAnimationFrame(() => {
      const el = $("#evFecha");
      if (el) {
        el.min = minYmd;
        el.value = safeYmd;
      }
    });
  } else if (y) {
    y.value = safeYmd || "";
  }
  applyHour24ToBothUIs(hhmm);
}

function extractYmdFromRaw(raw) {
  const m = String(raw).match(/(\d{4}-\d{2}-\d{2})/);
  return m ? m[1] : "";
}

function getCategoriaFromForm() {
  const sel = $("#evCategoriaSelect");
  const custom = $("#evCategoriaCustom");
  if (!sel) return "General";
  if (sel.value === "__otros__") {
    const t = (custom && custom.value.trim()) || "";
    return t || "General";
  }
  return (sel.value && sel.value.trim()) || "General";
}



function setCategoriaOnForm(val) {
  const sel = $("#evCategoriaSelect");
  const custom = $("#evCategoriaCustom");
  const wrap = $("#evCategoriaCustomWrap");
  const v = (val || "").trim();
  if (!sel) return;
  if (!v) {
    sel.value = "General";
    if (wrap) wrap.classList.add("hidden");
    if (custom) custom.value = "";
    return;
  }
  const match = EVENT_CATEGORY_PRESETS.includes(v);
  if (match) {
    sel.value = v;
    if (wrap) wrap.classList.add("hidden");
    if (custom) custom.value = "";
  } else {
    sel.value = "__otros__";
    if (custom) custom.value = v;
    if (wrap) wrap.classList.remove("hidden");
  }
}


async function apiCrearEventoOnServer(payload) {
  const session = getSession();
  const orgId = session && session.userId != null ? Number(session.userId) : null;
  const { res, data } = await apiFetchJson("/api/crear-evento", {
    method: "POST",
    body: JSON.stringify({
      titulo: payload.nombre,
      fecha: payload.fecha,
      ubicacion: payload.ubicacion,
      capacidad: payload.capacidad,
      descripcion: payload.descripcion,
      categoria: payload.categoria || "General",
      url: payload.url || "",
      org_id: Number.isFinite(orgId) ? orgId : null
    })
  });
  return { ok: res.ok && data && data.success, data };
}

async function apiEditarEventoOnServer(eventoId, nombre, fecha, ubicacion, capacidad, descripcion, categoria, url) {
  const { res, data } = await apiFetchJson("/api/editar-evento", {
    method: "POST",
    body: JSON.stringify({
      evento_id: eventoId,
      titulo: nombre,
      fecha,
      ubicacion,
      capacidad,
      descripcion,
      categoria,
      url: url || ""
    })
  });
  return { ok: res.ok && data && data.success, data };
}

async function apiEliminarEventoOnServer(eventoId) {
  const { res, data } = await apiFetchJson("/api/eliminar-evento", {
    method: "POST",
    body: JSON.stringify({ evento_id: eventoId })
  });
  return { ok: res.ok && data && data.success, data };
}

const ROLES = {
  ADMIN: "administrador",
  ORG: "organizador"
};

const VIEWS = [
  { key: "dashboard", label: "Dashboard", icon: "fa-chart-line" },
  { key: "usuarios", label: "Usuarios", icon: "fa-users" },
  { key: "registro", label: "Registro", icon: "fa-user-plus" },
  { key: "eventos", label: "Eventos", icon: "fa-calendar-days" },
  { key: "boletos", label: "Boletos", icon: "fa-ticket" },
  { key: "ordenes", label: "Órdenes", icon: "fa-receipt" },
  { key: "pagos", label: "Pagos", icon: "fa-credit-card" },
  { key: "reportes", label: "Reportes", icon: "fa-chart-column" }
];

const state = {
  currentView: "dashboard",
  currentReportType: null,
  currentReportPreviewUrl: "",
  events: [],
  soldValidByEvent: {},
  ticketPriceByEventFromDb: {},
  users: [],
  tickets: 0,
  orders: 0,
  payments: 3590
};
const ticketPriceDrafts = {};
const BOLETOS_COUNTER_REFRESH_MS = 15000;

const $ = (sel, root = document) => root.querySelector(sel);

function getSession() {
  try {
    const raw = localStorage.getItem(STORAGE.SESSION);
    if (!raw) return null;
    const data = JSON.parse(raw);
    if (!data || typeof data.email !== "string" || typeof data.role !== "string") return null;
    return data;
  } catch {
    return null;
  }
}

function saveSession(payload) {
  try {
    localStorage.setItem(STORAGE.SESSION, JSON.stringify(payload));
  } catch (e) {
    console.error(e);
    throw e;
  }
}

function clearSession() {
  try {
    localStorage.removeItem(STORAGE.SESSION);
  } catch (e) {
    console.error(e);
  }
}

function roleLabel(role) {
  if (role === ROLES.ADMIN) return "Administrador";
  if (role === ROLES.ORG) return "Organizador";
  return role;
}

function displayNameFromEmail(email) {
  if (!email || typeof email !== "string") return "Usuario";
  const local = email.split("@")[0];
  return local.replace(/[._-]/g, " ").replace(/\b\w/g, (c) => c.toUpperCase());
}

function viewsForRole(role) {
  // Si el rol es organizador (ORG), filtramos para que NO vea 'usuarios' ni 'registro'
  if (role === ROLES.ORG) {
    return VIEWS.filter((v) => v.key !== "usuarios" && v.key !== "registro");
  }
  // Si el rol es administrador (ADMIN), filtramos para que NO vea 'eventos'
  if (role === ROLES.ADMIN) {
    return VIEWS.filter((v) => v.key !== "eventos");
  }
  // Para otros casos, devuelve todas las opciones
  return VIEWS.slice();
}

function canAccessView(role, viewKey) {
  return viewsForRole(role).some((v) => v.key === viewKey);
}

function getSavedTicketPrices() {
  try {
    const raw = localStorage.getItem(STORAGE.TICKET_PRICES);
    const parsed = raw ? JSON.parse(raw) : {};
    return parsed && typeof parsed === "object" ? parsed : {};
  } catch {
    return {};
  }
}

function saveTicketPrice(eventId, price) {
  const id = Number(eventId);
  const numericPrice = Number(price);
  if (!Number.isFinite(id) || !Number.isFinite(numericPrice) || numericPrice <= 0) return;
  const prices = getSavedTicketPrices();
  prices[id] = Math.trunc(numericPrice);
  try {
    localStorage.setItem(STORAGE.TICKET_PRICES, JSON.stringify(prices));
  } catch (e) {
    console.warn("No se pudo guardar el precio del boleto.", e);
  }
  const eventItem = state.events.find((ev) => Number(ev.id) === id);
  if (eventItem) eventItem.precioBoleto = prices[id];
}

function hydrateEvents() {
  try {
    const raw = localStorage.getItem(STORAGE.EVENTS);
    if (raw) {
      const parsed = JSON.parse(raw);
      if (Array.isArray(parsed) && parsed.length > 0) return parsed;
    }
  } catch (e) {
    console.warn("No se pudieron leer eventos guardados.", e);
  }
  const initial = DEFAULT_EVENTS.map((e) => ({ ...e }));
  try {
    localStorage.setItem(STORAGE.EVENTS, JSON.stringify(initial));
  } catch (e) {
    console.warn("No se pudo persistir la lista inicial de eventos.", e);
  }
  return initial;
}

function persistEvents() {
  try {
    localStorage.setItem(STORAGE.EVENTS, JSON.stringify(state.events));
  } catch (e) {
    console.error(e);
    showToast("No se pudieron guardar los eventos. Revisa el almacenamiento del navegador.");
  }
}

let toastTimer = null;
function showToast(message, variant = "info") {
  const el = $("#toast");
  if (!el) {
    window.alert(message);
    return;
  }
  el.textContent = message;
  el.classList.remove("hidden", "toast-success", "toast-error");
  if (variant === "success") el.classList.add("toast-success");
  if (variant === "error") el.classList.add("toast-error");
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => {
    el.classList.add("hidden");
  }, 3800);
}

function showBoletosConfirmModal({ title, message, confirmText = "Aceptar", cancelText = "Cancelar" }) {
  return new Promise((resolve) => {
    const overlay = document.createElement("div");
    overlay.style.position = "fixed";
    overlay.style.inset = "0";
    overlay.style.background = "rgba(15, 23, 42, 0.45)";
    overlay.style.display = "flex";
    overlay.style.alignItems = "center";
    overlay.style.justifyContent = "center";
    overlay.style.padding = "16px";
    overlay.style.zIndex = "1200";

    const card = document.createElement("div");
    card.style.width = "100%";
    card.style.maxWidth = "480px";
    card.style.background = "#ffffff";
    card.style.border = "1px solid #e2e8f0";
    card.style.borderRadius = "14px";
    card.style.boxShadow = "0 18px 40px rgba(15, 23, 42, 0.22)";
    card.style.padding = "18px";

    const titleEl = document.createElement("h3");
    titleEl.textContent = title || "Confirmar acción";
    titleEl.style.margin = "0 0 10px 0";
    titleEl.style.fontSize = "1.05rem";
    titleEl.style.color = "#0f172a";

    const msgEl = document.createElement("p");
    msgEl.textContent = message || "";
    msgEl.style.margin = "0";
    msgEl.style.color = "#334155";
    msgEl.style.lineHeight = "1.45";
    msgEl.style.fontSize = "0.95rem";

    const actions = document.createElement("div");
    actions.style.display = "flex";
    actions.style.justifyContent = "flex-end";
    actions.style.gap = "10px";
    actions.style.marginTop = "16px";

    const cancelBtn = document.createElement("button");
    cancelBtn.type = "button";
    cancelBtn.className = "btn btn-secondary";
    cancelBtn.style.width = "auto";
    cancelBtn.textContent = cancelText;

    const confirmBtn = document.createElement("button");
    confirmBtn.type = "button";
    confirmBtn.className = "btn btn-primary";
    confirmBtn.style.width = "auto";
    confirmBtn.style.marginTop = "0";
    confirmBtn.textContent = confirmText;

    const cleanup = (result) => {
      document.removeEventListener("keydown", onKeyDown);
      overlay.remove();
      resolve(result);
    };

    const onKeyDown = (e) => {
      if (e.key === "Escape") cleanup(false);
      if (e.key === "Enter") cleanup(true);
    };

    cancelBtn.addEventListener("click", () => cleanup(false));
    confirmBtn.addEventListener("click", () => cleanup(true));
    overlay.addEventListener("click", (e) => {
      if (e.target === overlay) cleanup(false);
    });
    document.addEventListener("keydown", onKeyDown);

    actions.appendChild(cancelBtn);
    actions.appendChild(confirmBtn);
    card.appendChild(titleEl);
    card.appendChild(msgEl);
    card.appendChild(actions);
    overlay.appendChild(card);
    document.body.appendChild(overlay);
    confirmBtn.focus();
  });
}

function ensureValidView(session) {
  const allowed = viewsForRole(session.role).map((v) => v.key);
  if (!allowed.includes(state.currentView)) {
    state.currentView = "dashboard";
  }
}

function applyHashOrDefault(session) {
  const hash = (location.hash || "").replace(/^#/, "").trim();
  if (!hash) return;
  const exists = VIEWS.some((v) => v.key === hash);
  if (!exists) {
    try {
      history.replaceState(null, "", location.pathname + location.search);
    } catch { /* ignore */ }
    return;
  }
  if (canAccessView(session.role, hash)) {
    state.currentView = hash;
  } else {
    state.currentView = "dashboard";
    try {
      history.replaceState(null, "", location.pathname + location.search);
    } catch { /* ignore */ }
    showToast("No tienes permiso para acceder a esa sección.", "error");
  }
}

function renderMenu(session) {
  const menu = document.getElementById("menu") || $("#menu");
  if (!menu) return;
  const items = viewsForRole(session.role);
  menu.innerHTML = items
    .map((v) => {
      const isActive = state.currentView === v.key;
      return `
      <button type="button" 
        class="menu-item${isActive ? " active" : ""}" 
        data-view="${v.key}">
        <span class="menu-item-inner">
          <i class="fa-solid ${v.icon}"></i>
          <span class="menu-item-label">${v.label}</span>
        </span>
      </button>`;
    })
    .join("");
}


function updateTopbar(session) {
  const titleEl = $("#viewTitle");
  const current = VIEWS.find((v) => v.key === state.currentView);
  if (titleEl) titleEl.textContent = current ? current.label : "Dashboard";

  const nameEl = $("#userDisplayName");
  if (nameEl) {
    const name = displayNameFromEmail(session.email);
    nameEl.innerHTML = `<i class="fa-solid fa-user" aria-hidden="true"></i> ${escapeHtml(name)}`;
  }

  const emailEl = $("#userEmail");
  if (emailEl) {
    emailEl.textContent = session.email;
  }

  const pill = $("#userRolePill");
  if (pill) {
    pill.textContent = roleLabel(session.role);
    pill.classList.remove("pill-admin", "pill-org");
    pill.classList.add(session.role === ROLES.ADMIN ? "pill-admin" : "pill-org");
  }
}

function escapeHtml(text) {
  const div = document.createElement("div");
  div.textContent = text;
  return div.innerHTML;
}

function getEventIdFromCounterRow(row) {
  const eventId =
    row?.evento_id ??
    row?.EventoID ??
    row?.id_evento ??
    row?.IdEvento ??
    row?.event_id ??
    row?.EventID ??
    row?.id ??
    row?.ID;
  return eventId != null && eventId !== "" ? String(eventId) : "";
}

function getCounterValueFromRow(row) {
  const value =
    row?.boletos_validos ??
    row?.boletosVendidosValidos ??
    row?.boletos_vendidos_validos ??
    row?.vendidos_validos ??
    row?.cantidad ??
    row?.conteo ??
    row?.total;
  const parsed = Number(value);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : 0;
}

async function refreshBoletosValidosPorEvento() {
  try {
    const { res, data } = await apiFetchJson("/api/boletos-validos-por-evento", { method: "GET" });
    if (!res || !res.ok || !data || !data.success || !Array.isArray(data.data)) return;
    const map = {};
    data.data.forEach((row) => {
      const eventId = getEventIdFromCounterRow(row);
      if (!eventId) return;
      map[eventId] = getCounterValueFromRow(row);
    });
    state.soldValidByEvent = map;
    state.tickets = Object.values(map).reduce((acc, v) => acc + (Number(v) || 0), 0);
  } catch (e) {
    console.warn("No se pudo actualizar el conteo de boletos vendidos con asiento.", e);
  }
}

function getSoldValidCountByEvent(eventId) {
  const key = String(eventId);
  const value = Number(state.soldValidByEvent?.[key] ?? 0);
  return Number.isFinite(value) && value > 0 ? value : 0;
}

function getEventIdFromPriceRow(row) {
  const eventId =
    row?.evento_id ??
    row?.EventoID ??
    row?.id_evento ??
    row?.IdEvento ??
    row?.event_id ??
    row?.EventID ??
    row?.id ??
    row?.ID;
  return eventId != null && eventId !== "" ? String(eventId) : "";
}

function getPriceValueFromRow(row) {
  const value =
    row?.precio_actual ??
    row?.precioActual ??
    row?.precio ??
    row?.Precio ??
    row?.price ??
    row?.Price;
  const parsed = Number(value);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : 0;
}

async function refreshPrecioBoletosEventosFromBackend() {
  try {
    const { res, data } = await apiFetchJson("/api/precio-boletos-eventos", { method: "GET" });
    if (!res || !res.ok || !data || !data.success || !Array.isArray(data.data)) return;
    const map = {};
    data.data.forEach((row) => {
      const eventId = getEventIdFromPriceRow(row);
      if (!eventId) return;
      map[eventId] = getPriceValueFromRow(row);
    });
    state.ticketPriceByEventFromDb = map;
  } catch (e) {
    console.warn("No se pudo actualizar el precio oficial de boletos por evento.", e);
  }
}

function getDbTicketPriceByEvent(eventId) {
  const key = String(eventId);
  const value = Number(state.ticketPriceByEventFromDb?.[key] ?? 0);
  return Number.isFinite(value) && value > 0 ? value : 0;
}

async function refreshOrdersCountFromBackend() {
  try {
    const { res, data } = await apiFetchJson("/api/ordenes", {
      method: "POST",
      body: JSON.stringify({})
    });
    if (!res || !res.ok || !data || !data.success) return;
    const rows = Array.isArray(data.ordenes) ? data.ordenes : [];
    state.orders = rows.length;
  } catch (e) {
    console.warn("No se pudo actualizar el conteo real de órdenes.", e);
  }
}

async function refreshDashboardRealCounters() {
  await Promise.allSettled([refreshBoletosValidosPorEvento(), refreshOrdersCountFromBackend(), refreshUsersFromBackend()]);
}

function renderDashboard() {
  const session = getSession();
  const isAdmin = session && session.role === ROLES.ADMIN;

  // Aseguramos que si no hay datos, ponga un 0 y no se congele la página
  const totalEventos = state.events ? state.events.length : 0;
  const totalUsuarios = state.users ? state.users.length : 0;
  const totalBoletos = Number(state.tickets || 0).toLocaleString("es-MX");
  const totalOrdenes = Number(state.orders || 0).toLocaleString("es-MX");

  return `
    <h2 class="section-title">Resumen General</h2>
    <section class="cards">
      <article class="card">
        <p class="label">Eventos activos</p>
        <p class="value">${totalEventos}</p>
      </article>
      <article class="card">
        <p class="label">Usuarios registrados</p>
        <p class="value">${totalUsuarios}</p>
      </article>
      <article class="card">
        <p class="label">Boletos vendidos</p>
        <p class="value">${totalBoletos}</p>
      </article>
      <article class="card">
        <p class="label">Órdenes procesadas</p>
        <p class="value">${totalOrdenes}</p>
      </article>
    </section>
    <section class="panel">
      <h3>Actividad reciente</h3>
      <p class="muted" style="margin-top:8px;">
        Último pago conciliado hace 10 minutos. ${isAdmin ? "" : "Nuevo evento creado por organizador hace 25 minutos."}
      </p>
    </section>
  `;
}

function renderEventsTableRows() {
  return state.events
    .map(
      (e) => {
        // Solo formateamos hora en 24h si existe
        const hora = e.hora ? e.hora.substring(0, 5) : "";
        const imgUrl = (e.url || "").trim();
        const previewCell = imgUrl
          ? `<img src="${escapeHtml(imgUrl)}" alt="Imagen de ${escapeHtml(e.nombre)}" style="width:64px;height:64px;object-fit:cover;border-radius:8px;border:1px solid #e5e7eb;" loading="lazy" referrerpolicy="no-referrer" />`
          : `<span class="muted">Sin imagen</span>`;

        return `
    <tr data-event-id="${e.id}">
      <td>${escapeHtml(e.nombre)}</td>
      <td>${previewCell}</td>
      <td>
        ${escapeHtml(e.fecha)}
        ${hora ? ` ${hora}` : ""}
      </td>
      <td>${escapeHtml(e.ubicacion)}</td>
      <td>${e.capacidad.toLocaleString("es-MX")}</td>
      <td>${escapeHtml(e.descripcion || "")}</td>
      <td>${escapeHtml(e.categoria || "")}</td>
      <td class="table-actions">
        <button type="button" class="btn btn-secondary btn-sm btn-edit" data-id="${e.id}">
          <i class="fa-solid fa-pen"></i> Editar
        </button>
        <button type="button" class="btn btn-danger btn-sm btn-delete" data-id="${e.id}">
          <i class="fa-solid fa-trash"></i> Eliminar
        </button>
      </td>
    </tr>`;
      }
    )
    .join("");
}




function renderEvents() {
  return `
    <h2 class="section-title">Gestión de Eventos</h2>
    <div class="toolbar">
      <p class="muted">Administra y actualiza la cartelera de eventos Solo los organizador puede crear eventos si lo intentas saldra error en el  sistema .</p>
      <button type="button" id="btnNewEvent" class="btn btn-primary" style="width:auto;">
        <i class="fa-solid fa-plus"></i> Crear evento
      </button>
    </div>

    <div class="table-wrap">
      <table>
        <thead>
          <tr>
            <th>Nombre</th>
            <th>Imagen</th>
            <th>Fecha</th>
            <th>Ubicación</th>
            <th>Capacidad</th>
            <th>Descripción</th>
            <th>Categoría</th>
            <th>Acciones</th>
          </tr>
        </thead>
        <tbody>${renderEventsTableRows()}</tbody>
      </table>
    </div>

    <section id="eventFormPanel" class="panel hidden">
      <h3 id="eventFormTitle">Crear evento</h3>
      <p id="eventFormError" class="form-error hidden" role="alert"></p>

      <form id="eventForm" style="margin-top:10px;" novalidate>
        <input type="hidden" id="eventId" />

        <div class="form-row">
          <div class="field">
            <label for="evNombre">Nombre</label>
            <input id="evNombre" autocomplete="off" />
          </div>

          <div class="field event-datetime-stack">
            <!-- Se mantiene solo la indicación de 24h -->
            <div class="datetime-ux-hint-row">
              <span class="muted datetime-hint-text">
                Hora en formato 24 h (00 a 23 h).
              </span>
            </div>

            <label for="evFecha">Fecha</label>
            <input id="evFecha" type="date" min="${getTodayYmdLocal()}" />

            <div id="evTimeRow24" class="time-row" style="margin-top:10px;">
              <span class="time-24-label">Hora</span>
              <div class="time-24-inputs">
                <select id="evHora24Hour" aria-label="Hora de 0 a 23">${renderHour24SelectOptions()}</select>
                <span class="time-sep" aria-hidden="true">:</span>
                <select id="evHora24Minute" aria-label="Minutos de 0 a 59">${renderMinuteSelectOptions()}</select>
              </div>
            </div>

          
           </div>
           </div>

        <div class="form-row">
          <div class="field">
            <label for="evUbicacion">Ubicación</label>
            <input id="evUbicacion" autocomplete="off" />
          </div>
          <div class="field">
            <label for="evCapacidad">Capacidad</label>
            <input id="evCapacidad" type="number" min="1" step="1" />
          </div>
        </div>

        <div class="form-row" style="margin-top: 10px;">
          <div class="field field--full-row">
            <label for="evUrl">URL</label>
            <input
              id="evUrl"
              type="url"
              inputmode="url"
              autocomplete="off"
              placeholder="https://..."
            />
          </div>
        </div>

        <div class="form-row" style="margin-top: 10px;">
          <div class="field">
            <label for="evCategoriaSelect">Categoría</label>
            <p class="muted categoria-field-hint">
              Elige una opción del catálogo o «Otros» y escribe una categoría personalizada.
            </p>
            <select id="evCategoriaSelect">
              ${EVENT_CATEGORY_PRESETS.map(
                (p) => `<option value="${escapeHtml(p)}">${escapeHtml(p)}</option>`
              ).join("")}
              <option value="__otros__">Otros</option>
            </select>
          </div>

          <div id="evCategoriaCustomWrap" class="field hidden">
            <label for="evCategoriaCustom">Categoría personalizada</label>
            <input 
              id="evCategoriaCustom" 
              type="text" 
              autocomplete="off" 
              placeholder="Ej. Expo, Gala benéfica, Cine…" 
            />
          </div>
        </div>

        <div class="form-row">
          <div class="field field--full-row">
            <label for="evDescripcion">Descripción</label>
            <textarea id="evDescripcion" rows="3" class="textarea-block"></textarea>
          </div>
        </div>

        <div class="form-actions" style="margin-top: 15px;">
          <button type="button" id="btnCancelEvent" class="btn btn-secondary">
            Cancelar
          </button>
          <button type="submit" class="btn btn-primary" style="width:auto;">
            Guardar
          </button>
        </div>
      </form>
    </section>
  `;
}

function renderUsers() {
  const roleClass = (rol) => (rol === "administrador" ? "admin" : rol === "organizador" ? "org" : "user");
  
  const rows = state.users
    .map(
      (u) => `
    <tr class="user-row" data-rol="${u.rol}">
      <td>${escapeHtml(u.nombre)}</td>
      <td>${escapeHtml(u.correo)}</td>
      <td><span class="tag ${roleClass(u.rol)}">${escapeHtml(u.rol)}</span></td>
    </tr>`
    )
    .join("");

  return `
    <h2 class="section-title">Gestión de Usuarios</h2>
    
    <div class="filter-container" style="margin-bottom: 20px; display: flex; gap: 10px;">
      <button class="btn-filter" onclick="filterUsersByRole('todos')">Todos</button>
      <button class="btn-filter btn-admin" onclick="filterUsersByRole('administrador')">Administrador</button>
      <button class="btn-filter btn-org" onclick="filterUsersByRole('organizador')">Organizador</button>
      <button class="btn-filter btn-user" onclick="filterUsersByRole('cliente')">Cliente</button>
    </div>

    <div class="table-wrap">
      <table id="userTable">
        <thead>
          <tr>
            <th>Nombre</th>
            <th>Correo</th>
            <th>Rol</th>
          </tr>
        </thead>
        <tbody>${rows || '<tr><td colspan="3" style="text-align:center;">No hay usuarios registrados</td></tr>'}</tbody>
      </table>
    </div>
  `;
}

function filterUsersByRole(role) {
  const rows = document.querySelectorAll(".user-row");
  
  rows.forEach(row => {
    const userRole = row.getAttribute("data-rol");
    
    if (role === "todos" || userRole === role) {
      row.style.display = ""; // Mostrar
    } else {
      row.style.display = "none"; // Ocultar
    }
  });
}

function renderBoletosTableRows(filtro = 'todos') {
  // 1. Filtrar los eventos según la opción seleccionada
  const eventosFiltrados = state.events.filter(e => {
      const generados = e.boletosGenerados || 0;
      const faltantes = e.capacidad - generados;

      if (filtro === 'pendientes') return faltantes > 0;
      if (filtro === 'completos') return faltantes <= 0;
      return true; // 'todos'
  });

  if (eventosFiltrados.length === 0) {
      return '<tr><td colspan="5" style="text-align:center;">No hay eventos para esta categoría.</td></tr>';
  }

  // 2. Dibujar las filas con sus respectivos botones
  return eventosFiltrados.map(e => {
    const generados = e.boletosGenerados || 0;
    const vendidosValidos = getSoldValidCountByEvent(e.id);
    const faltantes = e.capacidad - generados;
    const precioGuardado = Number(e.precioBoleto || 0);
    const precioDbEvento = getDbTicketPriceByEvent(e.id);
    const precioActualEvento = precioDbEvento > 0 ? precioDbEvento : (Number.isFinite(precioGuardado) && precioGuardado > 0 ? precioGuardado : 0);
    const draftPrice = ticketPriceDrafts[e.id];
    const initialPrice = draftPrice != null ? String(draftPrice) : (precioGuardado > 0 ? String(Math.trunc(precioGuardado)) : "");
    const precioValue = initialPrice ? `value="${escapeHtml(initialPrice)}"` : "";
    let accionesHtml = "";

    if (faltantes === e.capacidad) {
      // ESTADO NORMAL: No se ha generado nada (Conserva tu función actual)
      accionesHtml = `
        <div class="input-group" style="display:flex; gap:5px; align-items:center;">
          <input type="number" step="1" min="1" placeholder="Precio $" 
                 class="input-precio-boleto" id="precio-${e.id}" ${precioValue}
                 style="width:80px; padding:5px; border-radius:4px; border:1px solid #ccc;">
          <button class="btn btn-primary btn-sm btn-ejecutar-generacion" 
                  data-id="${e.id}" data-nombre="${e.nombre}" data-capacidad="${e.capacidad}">
            Generar Boletos
          </button>
        </div>`;
    } 
    else if (faltantes === 0) {
      // ESTADO COMPLETADO: Capacidad alcanzada (Botón cambiado y bloqueado)
      accionesHtml = `
        <button class="btn btn-secondary btn-sm" disabled 
                style="cursor:not-allowed; opacity:0.7; background-color:#6c757d; color:white; border:none; padding:5px 10px; border-radius:4px;">
           Límite de boletos superado (Ya creados)
        </button>`;
    } 
   else if (faltantes > 0) {
      // ESTADO INCONSISTENCIA: Faltan algunos boletos (Se borraron de la BD)
      accionesHtml = `
        <div style="color: #d9534f; margin-bottom: 5px; font-size: 0.85em;">
          <strong>Faltan ${faltantes} boletos</strong>
        </div>
        <div style="margin-bottom: 6px; font-size: 0.85em; color: #1f2937;">
          <strong>Precio actual (boletos existentes):</strong>
          ${precioActualEvento > 0 ? `$${precioActualEvento.toLocaleString("es-MX", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}` : "No disponible"}
        </div>
        <div class="input-group" style="display:flex; gap:5px; align-items:center;">
          <input type="number" step="1" min="1" placeholder="Precio $" 
                 class="input-precio-boleto" id="precio-${e.id}" ${precioValue}
                 style="width:80px; padding:5px; border-radius:4px; border:1px solid #ccc;">
                 
          <button class="btn btn-warning btn-sm btn-ejecutar-generacion" 
                  data-id="${e.id}" data-nombre="${e.nombre}" data-capacidad="${faltantes}">
            Regenerar Faltantes
          </button>
        </div>`;
    }

    // Dibujamos la fila de la tabla
    return `
      <tr>
        <td>${escapeHtml(e.nombre)}</td>
        <td>${vendidosValidos.toLocaleString("es-MX")}</td>
        <td>${e.capacidad}</td>
        <td>${generados}</td>
        <td>${accionesHtml}</td>
      </tr>
    `;
  }).join("");
}

/**
 * Inicia la verificación automática cada 5 segundos
 */
function startBoletosPolling() {
  setInterval(async () => {
    if (state.currentView === "boletos") {
      await Promise.all([
        refreshEventsFromBackend(),
        refreshBoletosValidosPorEvento(),
        refreshPrecioBoletosEventosFromBackend()
      ]); // Solo lectura para refrescar contadores, eventos y precio oficial por evento
      const active = document.activeElement;
      const typingPrice = !!(active && active.classList && active.classList.contains("input-precio-boleto"));
      if (typingPrice) return; // Evita borrar lo que el usuario teclea por re-render automático
      const filtro = document.getElementById("filtroBoletos")?.value || document.getElementById("filtroEstadoBoletos")?.value || 'todos';
      const tbody = document.getElementById("tablaBoletosBody");
      if (tbody) tbody.innerHTML = renderBoletosTableRows(filtro);
    }
  }, BOLETOS_COUNTER_REFRESH_MS);
}




function renderReports() {
  
  
  
  return `
    <h2 class="section-title">Reportes Operativos</h2>
    <div class="grid-2">
      
      <section class="panel">
        <h3>Boletos vendidos por mes</h3>
        <div class="chart" id="chartBoletos">
          <p class="muted">Cargando gráfica...</p>
        </div>
      </section>

      <section class="panel">
        <h3>Resumen financiero</h3>


        <div class="print-controls" style="margin-top:20px; border-top: 1px solid #eee; padding-top:15px;">
          <label style="display:block; margin-bottom:8px; font-weight:bold;">Acciones de Reporte:</label>
          <p class="muted" style="margin-top:0; margin-bottom:12px;">Selecciona el tipo de reporte que deseas visualizar e imprimir.</p>

          <div style="display:grid; grid-template-columns: repeat(2, minmax(220px, 1fr)); gap:10px;">
            <button class="btn btn-secondary" onclick="mostrarVistaPrevia('ventas')">
              <i class="fa-solid fa-chart-line"></i> Reporte de Ventas
            </button>

            <button class="btn btn-secondary" onclick="mostrarVistaPrevia('pagos')">
              <i class="fa-solid fa-credit-card"></i> Reporte de Pagos
            </button>
          </div>
        </div>

      </section>
    </div>

    <div id="previewModal" class="modal hidden">
      <div class="modal-content" style="width:90%; max-width:1000px; height:90vh; display:flex; flex-direction:column;">
        
        <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:10px;">
          <h3>Vista Previa de Impresión</h3>
          
          <div style="gap:10px; display:flex;">
            <button class="btn btn-primary" onclick="imprimirVistaPreviaActual()">
              <i class="fa-solid fa-print"></i> Imprimir
            </button>
            <button class="btn btn-close" onclick="cerrarVistaPrevia()">Cerrar</button>
          </div>
        </div>

        <iframe id="printFrame" name="printFrame" style="flex-grow:1; border:1px solid #ccc; border-radius:4px;"></iframe>
      </div>
    </div>
  `;
}


async function imprimirReporte(tipoReporte) {
    try {
        const response = await fetch(apiUrl('/api/reportes/imprimir'), {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ tipo: tipoReporte }) // Enviamos el tipo (ventas o pagos)
        });

        if (response.ok) {
            // Esto descarga el PDF automáticamente
            const blob = await response.blob();
            const url = window.URL.createObjectURL(blob);
            const a = document.createElement('a');
            a.href = url;
            a.download = `reporte_${tipoReporte}.pdf`;
            document.body.appendChild(a);
            a.click();
            a.remove();
        } else {
            const errorData = await response.json();
            alert("Error: " + errorData.error);
        }
    } catch (error) {
        console.error("ERROR REAL:", error);
        alert(error);
    }
}

async function mostrarVistaPrevia(tipo) {
  if (tipo !== "ventas" && tipo !== "pagos") {
    showToast("Tipo de reporte no válido", "error");
    return;
  }

  // GUARDAMOS EL TIPO: Esto es lo que le faltaba al botón azul
  state.currentReportType = tipo; 

  const modal = document.getElementById('previewModal');
  const frame = document.getElementById('printFrame');

  modal.classList.remove('hidden');

  try {
    const response = await fetch(apiUrl('/api/reportes/imprimir'), {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ tipo: tipo })
    });

    if (response.ok) {
      const blob = await response.blob();
      const url = URL.createObjectURL(blob);
      if (state.currentReportPreviewUrl) {
        try {
          URL.revokeObjectURL(state.currentReportPreviewUrl);
        } catch {
          // noop
        }
      }
      state.currentReportPreviewUrl = url;
      frame.src = url;
    } else {
      showToast("Error al generar vista previa", "error");
    }
  } catch (error) {
    console.error(error);
    showToast("Error de conexión", "error");
  }
}

function imprimirVistaPreviaActual() {
  const frame = document.getElementById("printFrame");
  const previewUrl = state.currentReportPreviewUrl || (frame && frame.src) || "";
  if (!frame || !previewUrl) {
    showToast("Primero genera una vista previa para imprimir.", "error");
    return;
  }
  try {
    if (frame.contentWindow && typeof frame.contentWindow.print === "function") {
      frame.contentWindow.focus();
      frame.contentWindow.print();
      return;
    }
    throw new Error("Print iframe no disponible");
  } catch (error) {
    console.warn("Fallo impresión en iframe, usando ventana auxiliar.", error);
    try {
      const printWin = window.open(previewUrl, "_blank");
      if (!printWin) {
        showToast("No se pudo abrir la impresión. Permite ventanas emergentes.", "error");
        return;
      }
      printWin.addEventListener("load", () => {
        try {
          printWin.focus();
          printWin.print();
        } catch (e) {
          console.error(e);
          showToast("No se pudo abrir la impresión. Intenta nuevamente.", "error");
        }
      }, { once: true });
    } catch (e) {
      console.error(e);
      showToast("No se pudo abrir la impresión. Intenta nuevamente.", "error");
    }
  }
}

function cerrarVistaPrevia() {
    const modal = document.getElementById("previewModal");
    const frame = document.getElementById("printFrame");
    if (modal) modal.classList.add("hidden");
    if (frame) frame.src = "";
    if (state.currentReportPreviewUrl) {
      try {
        URL.revokeObjectURL(state.currentReportPreviewUrl);
      } catch {
        // noop
      }
      state.currentReportPreviewUrl = "";
    }
}
/*asta cadura lo de pdf*/





function renderSimple(title, desc) {
  return `
    <h2 class="section-title">${escapeHtml(title)}</h2>
    <section class="panel">
      <p class="muted">${escapeHtml(desc)}</p>
    </section>
  `;
}

function validateEventPayload(nombre, fechaMysql, ubicacion, capacidadNum, _descripcion, _categoria) {
  const errors = [];
  if (!nombre) errors.push("El nombre es obligatorio.");
  if (!ubicacion) errors.push("La ubicación es obligatoria.");
  if (!fechaMysql || !String(fechaMysql).trim()) errors.push("La fecha y la hora son obligatorias.");
  const forParse = String(fechaMysql || "").replace(" ", "T");
  const t = Date.parse(forParse);
  if (fechaMysql && Number.isNaN(t)) errors.push("La fecha u hora no son válidas.");
  const ymdMatch = String(fechaMysql || "").match(/^(\d{4}-\d{2}-\d{2})\b/);
  if (ymdMatch && ymdMatch[1] < getTodayYmdLocal()) {
    errors.push("No se permiten fechas anteriores a la fecha actual.");
  }
  if (!Number.isFinite(capacidadNum) || capacidadNum <= 0) errors.push("La capacidad debe ser un número mayor que 0.");
  return errors;
}

function showEventFormError(msg) {
  const el = $("#eventFormError");
  if (!el) return;
  if (!msg) {
    el.textContent = "";
    el.classList.add("hidden");
    return;
  }
  el.textContent = msg;
  el.classList.remove("hidden");
}

function resetEventForm() {
  const form = $("#eventForm");
  if (form) form.reset();
  const hid = $("#eventId");
  if (hid) hid.value = "";
  const title = $("#eventFormTitle");
  if (title) title.textContent = "Crear evento";
  setCategoriaOnForm("General");
  const y = $("#evFecha");
  if (y) {
    y.min = getTodayYmdLocal();
    y.value = "";
  }
  applyHour24ToBothUIs("12:00");
  showEventFormError("");
}

function nextEventId() {
  const ids = state.events.map((e) => e.id);
  return ids.length ? Math.max(...ids) + 1 : 1;
}


function renderView(session) {
  // Nota: Si usas jQuery en tu proyecto, mantén $("#content"). Si usas Vanilla JS, cámbialo a document.getElementById("content")

  const content = document.getElementById("content") || $("#content"); 
  if (!content) return;


  content.innerHTML = ""; 

  

  const s = session || getSession();
  if (!s) return;

  // Validación de acceso
  if (!canAccessView(s.role, state.currentView)) {
    state.currentView = "dashboard";
  }

  try {
    // UNIFICADO EN UN SOLO SWITCH
    switch (state.currentView) {
      case "dashboard":
        content.innerHTML = renderDashboard();
        refreshDashboardRealCounters()
          .then(() => {
            if (state.currentView !== "dashboard") return;
            const liveContent = document.getElementById("content") || $("#content");
            if (liveContent) liveContent.innerHTML = renderDashboard();
          })
          .catch(() => {});
        break;

      case "eventos":
        content.innerHTML = renderEvents();
        break;

      case "usuarios":
        content.innerHTML = renderUsers();
        break;

      case "reportes":
        
        
  content.innerHTML =
   renderReports();
        cargarGraficaBoletos(); 

        
        break;

      case "boletos":
        content.innerHTML = `
          <h2 class="section-title">Control de Capacidad</h2>
          <div style="margin-bottom:15px; background:#f9f9f9; padding:10px; border-radius:5px; border:1px solid #eee;">
            <label>Ver:</label>
            <select id="filtroBoletos" style="padding:5px; border-radius:4px;">
              <option value="todos">Todos los eventos</option>
              <option value="pendientes">Pendientes / Con errores</option>
              <option value="completos">Completos</option>
            </select>
          </div>
          <div class="table-wrap">
            <table>
              <thead>
                <tr><th>Evento</th><th>Boletos vendidos</th><th>Capacidad</th><th>Creados</th><th>Acciones</th></tr>
              </thead>
              <tbody id="tablaBoletosBody">${renderBoletosTableRows('todos')}</tbody>
            </table>
          </div>`;
        
        // Activar el filtro inmediatamente
        setTimeout(() => {
          const f = document.getElementById("filtroBoletos");
          if(f) f.onchange = (ev) => {
            document.getElementById("tablaBoletosBody").innerHTML = renderBoletosTableRows(ev.target.value);
          };
          Promise.all([
            refreshEventsFromBackend(),
            refreshBoletosValidosPorEvento(),
            refreshPrecioBoletosEventosFromBackend()
          ])
            .then(() => {
              const filtroActual = document.getElementById("filtroBoletos")?.value || "todos";
              const body = document.getElementById("tablaBoletosBody");
              if (body) body.innerHTML = renderBoletosTableRows(filtroActual);
            })
            .catch(() => {});
        }, 0);
        break;

      case "ordenes":
        cargarOrdenes();        break;

      case "pagos":
        content.innerHTML = renderPagos();
        break;

      case "registro":
        content.innerHTML = `
          <div class="view-header">
              <h2 class="section-title">Gestión de Usuarios</h2>
          </div>
          <div class="panel-container">
              <div class="login-card" style="box-shadow:none; border:1px solid #eee; margin: 0 auto; max-width:500px; padding: 2rem; border-radius: 8px;">
                  
                  <div class="brand" style="text-align: center; margin-bottom: 1rem;">
                      <img class="brand-logo" src="Logo peje tickets.png" alt="Logo PEJE TICKETS" style="max-width: 150px; margin: 0 auto; display: block;" />
                  </div>
                  <p class="subtitle" style="text-align: center; color: #666; margin-bottom: 1.5rem;">Crea una nueva cuenta de organizador.</p>
                  
                  <form id="registerForm" class="login-form" novalidate>
                      <p id="registerError" class="form-error hidden" role="alert"></p>
                      
                      <div class="field" style="margin-bottom: 1rem;">
                          <label for="nombre" style="display: block; margin-bottom: 0.5rem; font-weight: 500;">Nombre completo</label>
                          <input id="nombre" name="nombre" type="text" placeholder="Ej. Juan Pérez" style="width: 100%; padding: 0.75rem; border: 1px solid #ccc; border-radius: 4px; box-sizing: border-box;" />
                      </div>

                      <div class="field" style="margin-bottom: 1rem;">
                          <label for="email" style="display: block; margin-bottom: 0.5rem; font-weight: 500;">Correo</label>
                          <input id="email" name="email" type="text" placeholder="nuevo@pejetickets.com" style="width: 100%; padding: 0.75rem; border: 1px solid #ccc; border-radius: 4px; box-sizing: border-box;" />
                      </div>

                      <div class="field" style="margin-bottom: 1rem;">
                          <label for="password" style="display: block; margin-bottom: 0.5rem; font-weight: 500;">Contraseña</label>
                          <div class="password-wrapper" style="position: relative; display: flex; align-items: center;">
                              <input id="password" name="password" type="password" placeholder="********" style="width: 100%; padding: 0.75rem; padding-right: 40px; border: 1px solid #ccc; border-radius: 4px; box-sizing: border-box;" />
                              <button type="button" id="togglePassword" style="position: absolute; right: 10px; top: 50%; transform: translateY(-50%); background: none; border: none; cursor: pointer; color: #666; padding: 0; display: flex; align-items: center; justify-content: center; z-index: 10;">
                                               <i class="fa-solid fa-eye" id="eyeIcon"></i>

                              </button>
                          </div>
                      </div>

                      <div class="field" style="margin-bottom: 1.5rem;">
                          <label for="rol" style="display: block; margin-bottom: 0.5rem; font-weight: 500;">Tipo de cuenta</label>
                          <select id="rol" name="rol" style="width: 100%; padding: 0.75rem; border: 1px solid #ccc; border-radius: 4px; font-family: inherit; box-sizing: border-box;">
                              <option value="organizador">Organizador</option>
                          </select>
                      </div>

                      <button class="btn btn-primary" type="submit" style="width: 100%; padding: 0.75rem; border-radius: 4px; font-weight: bold; cursor: pointer;">
                          <i class="fa-solid fa-user-plus"></i> Registrarse
                      </button>
                  </form>
              </div>
          </div>
        `;

        // El setTimeout es vital para que el navegador "dibuje" el HTML antes de intentar buscar los IDs con JS
        setTimeout(() => {
          initRegisterPage();    // Activa la lógica de envío del formulario
          setupPasswordToggle(); // Activa la funcionalidad del ojo
        }, 0); 
        break;

      default:
        // Por si algo falla, regresamos al dashboard por defecto
        content.innerHTML = renderDashboard();
        break;
    }
  } catch (e) {
    console.error(e);
    state.currentView = "dashboard";
    content.innerHTML = renderDashboard();
    showToast("Hubo un problema al mostrar la vista. Se mostró el Dashboard.", "error");
  }

  // Renderizamos el menú lateral para reflejar la pestaña activa
  renderMenu(s);
}

// Busca donde generas el menú lateral en app.js
function renderSidebar(role) {
  let html = `...`; 
  if (role === 'administrador') {
    // Usamos una clase o un onclick que no recargue la página
    html += `
      <button class="nav-item" onclick="cambiarSeccion('registro')">
        <i class="fa-solid fa-user-shield"></i> Registro
      </button>
    `;
  }
  return html;
}

async function cargarGraficaBoletos() {
  let sales = [];

  try {
    const response = await fetch(apiUrl("/api/grafica-boletos"));
    const result = await response.json();
    if (result.success) {
      sales = result.data;
    }
  } catch (error) {
    console.error("Error cargando gráfica:", error);
  }

  const container = document.getElementById("chartBoletos");
  if (!container) return;

  const fechaActual = new Date();
  const mesActualIndex = fechaActual.getMonth(); 
  const opcionesFecha = { weekday: 'long', year: 'numeric', month: 'long', day: 'numeric' };
  const fechaFormateada = fechaActual.toLocaleDateString('es-ES', opcionesFecha);

  const nombresMeses = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"];

  const mesesAVisualizar = nombresMeses.slice(0, mesActualIndex + 1).map(nombreMes => {
    const datoReal = sales.find(s => s.mes.toLowerCase().startsWith(nombreMes.toLowerCase().substring(0, 3)));
    return {
      mes: nombreMes,
      valor: datoReal ? datoReal.valor : 0
    };
  });

  // AJUSTE DE ESCALA: Si el valor máximo es menor a 10, usamos 10 como referencia
  // para que las barras no se vean gigantes con números pequeños.
  const maxReal = Math.max(...mesesAVisualizar.map(s => s.valor), 0);
  const techoEscala = Math.max(maxReal, 10); 
  
  const alturaGraficaEfectiva = 140; 

  container.innerHTML = `
    <div style="display: flex; align-items: flex-end; justify-content: flex-start; gap: 12px; height: 210px; padding: 25px 15px 10px 15px; border-bottom: 2px solid #f0f0f0; background: #fff; border-radius: 8px; box-sizing: border-box;">
      ${mesesAVisualizar.map(s => {
        // Ahora dividimos por el techoEscala (mínimo 10)
        const alturaCalculada = techoEscala > 0 ? (s.valor / techoEscala) * alturaGraficaEfectiva : 0;
        
        return `
          <div class="bar-col" style="display: flex; flex-direction: column; align-items: center; width: 45px; position: relative;">
            <span style="font-size: 11px; font-weight: bold; color: #4A90E2; margin-bottom: 5px;">
              ${s.valor}
            </span>
            
            <div class="bar" style="
              height: ${alturaCalculada + 5}px; 
              width: 100%; 
              background: linear-gradient(to top, #4A90E2, #63a4ff); 
              border-radius: 6px 6px 0 0; 
              transition: height 0.5s ease-out;
              box-shadow: 2px 0 5px rgba(0,0,0,0.05);
            "></div>
            
            <div style="margin-top: 10px; font-size: 12px; color: #777; font-weight: 600;">
              ${s.mes}
            </div>
          </div>
        `;
      }).join("")}
    </div>
    
    <div style="margin-top: 50px; padding-top: 10px; border-top: 1px dashed #eee;">
      <div style="width: 100%; text-align: left; padding-left: 5px; font-size: 13px; color: #888; font-style: italic; border-left: 3px solid #4A90E2; padding-left: 10px;">
        Hoy es ${fechaFormateada.charAt(0).toUpperCase() + fechaFormateada.slice(1)}
      </div>
    </div>
  `;
}

async function cargarOrdenes() {
    const content = document.getElementById("content");
    content.innerHTML = "<h2>Órdenes</h2><p>Cargando información...</p>";

    try {
        const response = await fetch(apiUrl("/api/ordenes"), {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({})
        });
        
        const data = await response.json();

        if (data.success) {
            let html = `
                <div style="padding: 20px;">
                    <h2 style="color: #333; margin-bottom: 20px;">Historial de Órdenes</h2>
                    <table style="width: 100%; border-collapse: collapse; background: white; border-radius: 8px; overflow: hidden; box-shadow: 0 4px 6px rgba(0,0,0,0.1);">
                        <thead style="background-color: #2980b9; color: white;">
                            <tr>
                                <th style="padding: 12px; text-align: left;">ID Orden</th>
                                <th style="padding: 12px; text-align: left;">ID Usuario</th>
                                <th style="padding: 12px; text-align: left;">Total</th>
                                <th style="padding: 12px; text-align: left;">Estado</th>
                                <th style="padding: 12px; text-align: left;">Fecha</th>
                            </tr>
                        </thead>
                        <tbody>
            `;

            data.ordenes.forEach((o, index) => {
                const rowBg = index % 2 === 0 ? "#ffffff" : "#f8f9fa";
                html += `
                    <tr style="background-color: ${rowBg}; border-bottom: 1px solid #eee;">
                        <td style="padding: 12px; font-weight: bold;">#${o.id}</td>
                        <td style="padding: 12px;">${o.usuario_id}</td>
                        <td style="padding: 12px; color: #2c3e50; font-weight: bold;">$${o.total}</td>
                        <td style="padding: 12px;">
                             <span style="background: ${o.estado === 'Pagado' ? '#d4edda' : '#fff3cd'}; color: ${o.estado === 'Pagado' ? '#155724' : '#856404'}; padding: 4px 10px; border-radius: 20px; font-size: 0.85em;">
                                ${o.estado}
                             </span>
                        </td>
                        <td style="padding: 12px;">${o.fecha}</td>
                    </tr>
                `;
            });

            html += "</tbody></table></div>";
            content.innerHTML = html;

        } else {
            content.innerHTML = `<p style="color:red; padding: 20px;">Error: ${data.error}</p>`;
        }
    } catch (error) {
        content.innerHTML = `<p style="color:red; padding: 20px;">Error en la conexión</p>`;
    }
}


function renderPagos() {
    cargarPagos();
    return "<h2>Pagos</h2><p>Cargando información de pagos...</p>";
}

async function cargarPagos() {
    const content = document.getElementById("content");
    content.innerHTML = "<h2>Pagos</h2><p>Cargando información...</p>";

    try {
        const response = await fetch(apiUrl("/api/pagos"), {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({})
        });
        
        const data = await response.json();

        if (data.success) {
            let html = `
                <div style="padding: 20px;">
                    <h2 style="color: #333; margin-bottom: 20px;">Historial de Pagos</h2>
                    <table style="width: 100%; border-collapse: collapse; background: white; border-radius: 8px; overflow: hidden; box-shadow: 0 4px 6px rgba(0,0,0,0.1);">
                        <thead style="background-color: #2c3e50; color: white;">
                            <tr>
                                <th style="padding: 12px; text-align: left;">ID</th>
                                <th style="padding: 12px; text-align: left;">Orden</th>
                                <th style="padding: 12px; text-align: left;">Método</th>
                                <th style="padding: 12px; text-align: left;">Estado</th>
                                <th style="padding: 12px; text-align: left;">Monto</th>
                                <th style="padding: 12px; text-align: left;">Referencia</th>
                                <th style="padding: 12px; text-align: left;">Fecha</th>
                            </tr>
                        </thead>
                        <tbody>
            `;

            data.pagos.forEach((p, index) => {
                const rowBg = index % 2 === 0 ? "#ffffff" : "#f8f9fa";
                html += `
                    <tr style="background-color: ${rowBg}; border-bottom: 1px solid #eee;">
                        <td style="padding: 12px; font-weight: bold;">#${p.id}</td>
                        <td style="padding: 12px;">${p.orden_id}</td>
                        <td style="padding: 12px;"><span style="background: #e9ecef; padding: 4px 8px; border-radius: 4px;">${p.metodo}</span></td>
                        <td style="padding: 12px;">
                            <span style="color: ${p.estado === 'Completado' ? '#27ae60' : '#f39c12'}; font-weight: bold;">
                                ● ${p.estado}
                            </span>
                        </td>
                        <td style="padding: 12px; color: #2c3e50; font-weight: bold;">$${p.monto}</td>
                        <td style="padding: 12px; color: #7f8c8d;">${p.referenciaTransaccion || 'N/A'}</td>
                        <td style="padding: 12px;">${p.fechaPago}</td>
                    </tr>
                `;
            });

            html += "</tbody></table></div>";
            content.innerHTML = html;

        } else {
            content.innerHTML = `<p style="color:red; padding: 20px;">Error: ${data.error}</p>`;
        }
    } catch (error) {
        content.innerHTML = `<p style="color:red; padding: 20px;">Error en la conexión con el servidor</p>`;
    }
}

window.cambiarSeccion = (vista) => {
  const session = getSession();
  if (!session) {
    window.location.href = "login.html";
    return;
  }

  if (!canAccessView(session.role, vista)) {
    state.currentView = "dashboard";
    showToast("No tienes permiso para acceder a esa sección.", "error");
  } else {
    state.currentView = vista;
  }

  const finishNav = () => {
    renderView(session);
    updateTopbar(session);
    closeMobileNav();
  };

  if (state.currentView === "usuarios" && session.role === ROLES.ADMIN) {
    refreshUsersFromBackend().then(finishNav).catch(() => finishNav());
  } else if (state.currentView === "eventos") {
    refreshEventsFromBackend().then(finishNav).catch(() => finishNav());
  } else if (state.currentView === "dashboard") {
    refreshDashboardRealCounters().then(finishNav).catch(() => finishNav());
  } else {
    finishNav();
  }
};




function closeMobileNav() {
  const sidebar = $("#sidebar");
  const backdrop = $("#sidebarBackdrop");
  const toggle = $("#mobileToggle");
  if (sidebar) sidebar.classList.remove("open");
  if (backdrop) backdrop.classList.remove("is-visible");
  if (toggle) toggle.setAttribute("aria-expanded", "false");
}

function setupMenuDelegation() {
  const menu = $("#menu");
  if (!menu || menu.dataset.bound === "1") return;
  menu.dataset.bound = "1";
  menu.addEventListener("click", (e) => {
    const btn = e.target.closest("button[data-view]");
    if (!btn) return;
    
    const view = btn.dataset.view;
    window.cambiarSeccion(view);
  });
}




function setupContentDelegation() {
  const app = $("#app");
  if (!app || app.dataset.eventsDelegation === "1") return;
  app.dataset.eventsDelegation = "1";

  app.addEventListener("change", (e) => {
    if (e.target.id !== "evCategoriaSelect") return;
    const wrap = $("#evCategoriaCustomWrap");
    const custom = $("#evCategoriaCustom");
    if (e.target.value === "__otros__") {
      if (wrap) wrap.classList.remove("hidden");
      if (custom) custom.focus();
    } else {
      if (wrap) wrap.classList.add("hidden");
      if (custom) custom.value = "";
    }
  });

  app.addEventListener("input", (e) => {
    const priceInput = e.target.closest(".input-precio-boleto");
    if (!priceInput || !priceInput.id) return;
    const match = String(priceInput.id).match(/^precio-(.+)$/);
    if (!match) return;
    ticketPriceDrafts[match[1]] = priceInput.value;
  });

  app.addEventListener("click", (e) => {
    const session = getSession();
    if (!session) {
      window.location.href = "login.html";
      return;
    }

    const t = e.target;

    const btnEjecutar = t.closest(".btn-ejecutar-generacion");
    if (btnEjecutar) {
      const id = btnEjecutar.dataset.id;
      const nombre = btnEjecutar.dataset.nombre;
      const capacidad = btnEjecutar.dataset.capacidad;
      
      const inputPrecio = document.getElementById(`precio-${id}`);
      const evento = state.events.find((ev) => String(ev.id) === String(id));
      const precioCapturado = parseInt(inputPrecio ? inputPrecio.value : 0, 10);
      const precioGuardado = Number(evento && evento.precioBoleto ? evento.precioBoleto : 0);
      const precioBase = Number.isFinite(precioCapturado) && precioCapturado > 0 ? precioCapturado : precioGuardado;
      const precioValor = Number(Number(precioBase).toFixed(2));
      const generadosActual = Number(evento && evento.boletosGenerados ? evento.boletosGenerados : 0);
      const capacidadActual = Number(evento && evento.capacidad ? evento.capacidad : 0);
      const faltantesActual = capacidadActual - generadosActual;
      const precioReferenciaDb = getDbTicketPriceByEvent(id);

      if (inputPrecio && inputPrecio.value) {
        const asInt = parseInt(inputPrecio.value, 10);
        if (!Number.isFinite(asInt) || asInt <= 0 || String(asInt) !== String(inputPrecio.value).trim()) {
          showToast("El precio debe ser un número entero mayor a 0.", "error");
          inputPrecio.focus();
          return;
        }
      }

      if (!precioValor || precioValor <= 0) {
        showToast("Por favor, ingresa un precio válido.", "error");
        if (inputPrecio) inputPrecio.focus();
        return;
      }

      // Precio libre solo en primera generación real: sin precio previo y sin boletos creados.
      const tienePrecioPrevio = (Number.isFinite(precioGuardado) && precioGuardado > 0) || (precioReferenciaDb > 0);
      const hayBoletosPrevios = generadosActual > 0;
      const esPrimeraGeneracionSinHistorial = !tienePrecioPrevio && !hayBoletosPrevios;

      // Fuera de primera generación, el precio obligatorio es el oficial proveniente del SP.
      if (!esPrimeraGeneracionSinHistorial) {
        
        // --- NUEVA CONDICIÓN: Si no hay precio en la BD (ej. se borró todo) ---
        if (!precioReferenciaDb || precioReferenciaDb <= 0) {
          
          // Solo verificamos que el usuario haya escrito algo válido en el input
          if (!inputPrecio || !inputPrecio.value || Number(inputPrecio.value) <= 0) {
            showToast("No hay un precio previo registrado. Por favor, ingresa un precio mayor a 0.", "error");
            if (inputPrecio) inputPrecio.focus();
            return;
          }
          // Al pasar esta validación, el código continuará y usará el precio que escribiste (precioValor)

        } else {
          
          // --- LÓGICA ESTRICTA ORIGINAL (Solo aplica si la BD sí devuelve un precio > 0) ---
          if (!inputPrecio || !inputPrecio.value || !inputPrecio.value.trim()) {
            showToast("Debes capturar el precio oficial para regenerar faltantes.", "error");
            if (inputPrecio) inputPrecio.focus();
            return;
          }
          const precioIngresado = Number(inputPrecio.value);
          const referenciaNormalizada = Number(Number(precioReferenciaDb).toFixed(2));
          const ingresadoNormalizado = Number(Number(precioIngresado).toFixed(2));
          
          if (!Number.isFinite(precioIngresado) || ingresadoNormalizado !== referenciaNormalizada) {
            showToast(
              `Precio inválido. Para "${nombre}" debe ser $${referenciaNormalizada.toLocaleString("es-MX", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}.`,
              "error"
            );
            if (inputPrecio) inputPrecio.focus();
            return;
          }
        }
      }

      (async () => {
        const accionBoletos = faltantesActual > 0 ? "Regenerar faltantes" : "Generar boletos";
        const accepted = await showBoletosConfirmModal({
          title: "Confirmar operación de boletos",
          message: `${accionBoletos} para "${nombre}"\nCantidad: ${capacidad}\nPrecio: $${precioValor}`,
          confirmText: "Aceptar",
          cancelText: "Cancelar"
        });
        if (!accepted) return;

        showToast("Generando boletos...", "info");
        try {
          const { ok, data } = await apiPostGenerarBoletos(id, precioValor);
          if (ok && data.success) {
            saveTicketPrice(id, precioValor);
            ticketPriceDrafts[id] = String(Math.trunc(precioValor));
            showToast(`Operación completada: boletos generados correctamente.`, "success");
            if (inputPrecio) inputPrecio.value = String(Math.trunc(precioValor));
          } else {
            showToast("Hubo un problema al generar/actualizar boletos: " + (data.error || "No se pudo completar."), "error");
          }
        } catch (err) {
          showToast("Hubo un problema al generar/actualizar boletos: error de conexión.", "error");
        }
      })();
      return;
    }

    const modeBtn = t.closest(".btn-time-mode");
    if (modeBtn) {
      const mode = modeBtn.dataset.mode;
      renderDashboard(session, mode);
      return;
    }

    
  });



  app.addEventListener("click", (e) => {
    const session = getSession();
    if (!session) {
      window.location.href = "login.html";
      return;
    }

    const t = e.target;

    if (t.closest("#btnNewEvent")) {
      const panel = $("#eventFormPanel");
      resetEventForm();
      const ft = $("#eventFormTitle");
      if (ft) ft.textContent = "Nuevo evento";
      if (panel) panel.classList.remove("hidden");
      return;
    }

    if (t.closest("#btnCancelEvent")) {
      const panel = $("#eventFormPanel");
      resetEventForm();
      if (panel) panel.classList.add("hidden");
      return;
    }

    const editBtn = t.closest(".btn-edit");
    if (editBtn) {
      const id = Number(editBtn.dataset.id);
      const item = state.events.find((ev) => ev.id == id);
      if (!item) return;
      const panel = $("#eventFormPanel");
      const hid = $("#eventId");
      if (hid) hid.value = String(item.id);
      const n = $("#evNombre");
      const u = $("#evUbicacion");
      const c = $("#evCapacidad");
      const d = $("#evDescripcion");
      const urlEl = $("#evUrl");
      const ft = $("#eventFormTitle");
      if (n) n.value = item.nombre;
      fillEventDatetimeFromDbString(item.fecha || "");
      if (u) u.value = item.ubicacion;
      if (c) c.value = String(item.capacidad);
      if (d) d.value = item.descripcion || "";
      if (urlEl) urlEl.value = item.url || "";
      setCategoriaOnForm(item.categoria || "General");
      if (ft) ft.textContent = "Editar evento";
      showEventFormError("");
      if (panel) panel.classList.remove("hidden");
      return;
    }

    const delBtn = t.closest(".btn-delete");
    if (delBtn) {
      const id = Number(delBtn.dataset.id);
      if (!Number.isFinite(id)) return;
      if (!window.confirm("¿Seguro que deseas eliminar este evento de la base de datos?")) return;
      (async () => {
        try {
          const { ok, data } = await apiEliminarEventoOnServer(id);
          if (!ok) {
            showToast((data && data.error) || "No se pudo eliminar del servidor.", "error");
            return;
          }
          showToast("Evento eliminado con éxito.", "success");
          await refreshEventsFromBackend();
          persistEvents();
          renderView(getSession());
          updateTopbar(getSession());
        } catch (err) {
          console.error(err);
          showToast("Error al conectar con el servidor.", "error");
        }
      })();
    }
  });





  
  app.addEventListener("submit", (e) => {
    if (e.target.id !== "eventForm") return;
    e.preventDefault();

    const session = getSession();
    if (!session) {
      window.location.href = "login.html";
      return;
    }

    const idRaw = ($("#eventId") && $("#eventId").value) || "";
    const id = idRaw ? Number(idRaw) : 0;
    const nombre = ($("#evNombre") && $("#evNombre").value.trim()) || "";
    const fecha = buildMysqlDatetimeFromForm();
    const ubicacion = ($("#evUbicacion") && $("#evUbicacion").value.trim()) || "";
    const capacidadNum = Number($("#evCapacidad") && $("#evCapacidad").value);
    const descripcion = ($("#evDescripcion") && $("#evDescripcion").value.trim()) || "";
    const url = ($("#evUrl") && $("#evUrl").value.trim()) || "";

    const catSel = $("#evCategoriaSelect");
    if (catSel && catSel.value === "__otros__") {
      const customTxt = ($("#evCategoriaCustom") && $("#evCategoriaCustom").value.trim()) || "";
      if (!customTxt) {
        showToast("Si eliges «Otros», escribe la categoría personalizada.", "error");
        return;
      }
    }
    const categoria = getCategoriaFromForm();

    const errs = validateEventPayload(nombre, fecha, ubicacion, capacidadNum, descripcion, categoria);
    if (errs.length) {
      showEventFormError(errs[0]);
      showToast(errs[0], "error");
      return;
    }
    showEventFormError("");

    const payload = {
      id: id || nextEventId(),
      nombre,
      fecha,
      ubicacion,
      capacidad: capacidadNum,
      descripcion,
      categoria,
      url
    };

    (async () => {
      try {
        if (id) {
          const { ok, data } = await apiEditarEventoOnServer(
            id,
            nombre,
            fecha,
            ubicacion,
            capacidadNum,
            descripcion,
            categoria,
            url
          );
          if (!ok) {
            showToast((data && data.error) || "Error al actualizar.", "error");
            return;
          }
          showToast("Evento actualizado en la base de datos.", "success");
          resetEventForm();
          const panel = $("#eventFormPanel");
          if (panel) panel.classList.add("hidden");
          await refreshEventsFromBackend();
          persistEvents();
          renderView(session);
          updateTopbar(session);
        } else {
          const confirmarEvento = await showBoletosConfirmModal({
            title: "Confirmar creación de evento",
            message: `Se creará un nuevo evento:\nNombre: ${nombre}\nUbicación: ${ubicacion}\nCapacidad: ${capacidadNum}`,
            confirmText: "Aceptar",
            cancelText: "Cancelar"
          });
          if (!confirmarEvento) return;

          const { ok, data } = await apiCrearEventoOnServer(payload);
          if (!ok) {
            showToast((data && data.error) || "No se pudo crear el evento en el servidor.", "error");
            return;
          }
          await refreshEventsFromBackend();
          persistEvents();
          resetEventForm();
          const panel = $("#eventFormPanel");
          if (panel) panel.classList.add("hidden");
          renderView(session);
          updateTopbar(session);
          showToast("Evento guardado correctamente.", "success");
        }
      } catch (err) {
        console.error(err);
        showToast("Ocurrió un error al guardar.", "error");
      }
    })();
  });
}


async function initDashboard() {
  const app = $("#app");
  if (!app) return;
  


  const session = getSession();
  if (!session) {
    window.location.href = "login.html";
    return;
  }

  // Configuración de interfaz
  state.events = hydrateEvents();
  applyHashOrDefault(session);
  ensureValidView(session);

  setupMenuDelegation();
  setupContentDelegation();
  setupMobileMenu();
  setupLogout();

  // --- CORRECCIÓN AQUÍ ---
  // Descargamos los datos del servidor SIEMPRE al iniciar
  try {
    await Promise.all([refreshEventsFromBackend(), refreshDashboardRealCounters()]);
    persistEvents();
    renderView(session);
    updateTopbar(session);

    // Activamos el verificador automático de boletos
    startBoletosPolling(); 
  } catch (err) {
    console.error("Error al cargar datos iniciales:", err);
  }

  if (session.role === ROLES.ADMIN) {
    refreshUsersFromBackend().then(() => {
      renderView(session);
      updateTopbar(session);
    });
  }
}

function setupMobileMenu() {
  const toggle = $("#mobileToggle");
  const sidebar = $("#sidebar");
  const backdrop = $("#sidebarBackdrop");
  if (!toggle || toggle.dataset.bound === "1") return;
  toggle.dataset.bound = "1";
  toggle.addEventListener("click", () => {
    if (!sidebar) return;
    const willOpen = !sidebar.classList.contains("open");
    sidebar.classList.toggle("open", willOpen);
    if (backdrop) backdrop.classList.toggle("is-visible", willOpen);
    toggle.setAttribute("aria-expanded", willOpen ? "true" : "false");
  });

  if (backdrop && backdrop.dataset.bound !== "1") {
    backdrop.dataset.bound = "1";
    backdrop.addEventListener("click", closeMobileNav);
  }

  window.addEventListener("resize", () => {
    if (window.innerWidth > 800) closeMobileNav();
  });
}

function setupLogout() {
  const btn = $("#btnLogout");
  if (!btn || btn.dataset.bound === "1") return;
  btn.dataset.bound = "1";
  btn.addEventListener("click", async () => {
    try {
      const session = getSession();
      if (session && session.userId != null && Number.isFinite(Number(session.userId))) {
        try {
          await apiFetchJson("/api/logout", {
            method: "POST",
            body: JSON.stringify({ user_id: Number(session.userId) })
          });
        } catch (e) {
          console.warn(e);
        }
      }
      clearSession();
    } finally {
      window.location.href = "login.html";
    }
  });
}



function validateLoginEmailInput(raw) {
  const email = (raw || "").trim();
  if (!email) {
    return { ok: false, message: "Ingresa tu correo electrónico.", fields: ["email"] };
  }
  if (!email.includes("@")) {
    return {
      ok: false,
      message: 'El correo debe incluir el símbolo "@". Ejemplo: usuario@empresa.com',
      fields: ["email"]
    };
  }
  const parts = email.split("@");
  if (parts.length !== 2 || !parts[0] || !parts[1]) {
    return {
      ok: false,
      message: "El formato del correo no es válido. Revisa que tenga texto antes y después de @.",
      fields: ["email"]
    };
  }
  if (!parts[1].includes(".")) {
    return {
      ok: false,
      message: "El dominio del correo parece incompleto. Usa un formato como nombre@dominio.com",
      fields: ["email"]
    };
  }
  return { ok: true, email };
}

function clearLoginFieldErrors() {
  const form = $("#loginForm");
  if (form) form.classList.remove("login-form--invalid");
  ["email", "password"].forEach((id) => {
    const el = document.getElementById(id);
    if (!el) return;
    el.classList.remove("input-invalid");
    el.removeAttribute("aria-invalid");
  });
  const errEl = $("#loginError");
  if (errEl) {
    errEl.textContent = "";
    errEl.classList.add("hidden");
  }
}

function showLoginValidationError(message, fieldIds) {
  const errEl = $("#loginError");
  if (errEl) {
    errEl.textContent = message;
    errEl.classList.remove("hidden");
  }
  const form = $("#loginForm");
  if (form) form.classList.add("login-form--invalid");
  (fieldIds || []).forEach((id) => {
    const el = document.getElementById(id);
    if (el) {
      el.classList.add("input-invalid");
      el.setAttribute("aria-invalid", "true");
    }
  });
}

function initRegisterPage() {
  const form = document.getElementById("registerForm");
  if (!form) return;

  // Quitamos cualquier listener previo para evitar registros duplicados
  const newForm = form.cloneNode(true);
  form.parentNode.replaceChild(newForm, form);
  setupPasswordToggle();

  newForm.addEventListener("submit", async (e) => {
    e.preventDefault();

    const errorEl = document.getElementById("registerError");
    if (errorEl) errorEl.classList.add("hidden");

    // Recogemos los datos usando los IDs de tu HTML
    const formData = {
      nombre: document.getElementById("nombre").value.trim(),
      correo: document.getElementById("email").value.trim(), // 'email' del HTML -> 'correo' para Python
      password: document.getElementById("password").value.trim(),
      tipo: document.getElementById("rol").value            // 'rol' del HTML -> 'tipo' para Python
    };

    if (!formData.nombre || !formData.correo || !formData.password || !formData.tipo) {
      if (errorEl) {
        errorEl.textContent = "Todos los campos son obligatorios.";
        errorEl.classList.remove("hidden");
      }
      return;
    }

    const confirmarUsuario = await showBoletosConfirmModal({
      title: "Confirmar creación de usuario",
      message: `Se creará un nuevo usuario:\nNombre: ${formData.nombre}\nCorreo: ${formData.correo}\nRol: ${formData.tipo}`,
      confirmText: "Aceptar",
      cancelText: "Cancelar"
    });
    if (!confirmarUsuario) return;

    try {
      // CAMBIO: La ruta debe ser /api/usuarios para que app.py la reciba
      const { res, data } = await apiFetchJson("/api/usuarios", {
        method: "POST",
        body: JSON.stringify(formData)
      });

      if (res.ok && data.success) {
        showToast("Usuario creado correctamente.", "success");
        newForm.reset();
      } else {
        if (errorEl) {
          errorEl.textContent = data.error || "Error al registrar usuario.";
          errorEl.classList.remove("hidden");
        }
      }
    } catch (err) {
      console.error(err);
      if (errorEl) {
        errorEl.textContent = "Error de conexión con el servidor.";
        errorEl.classList.remove("hidden");
      }
    }
  });


  const showRegErr = (msg) => {
    const el = $("#registerError");
    if (el) {
      el.textContent = msg;
      el.classList.remove("hidden");
    } else {
      window.alert(msg);
    }
  };

  const clearRegErr = () => {
    const el = $("#registerError");
    if (el) {
      el.textContent = "";
      el.classList.add("hidden");
    }
  };

  form.addEventListener("input", clearRegErr);
  form.addEventListener("change", clearRegErr);

  form.addEventListener("submit", async (e) => {
    e.preventDefault();
    clearRegErr();

    const nombre = (($("#nombre") && $("#nombre").value) || "").trim();
    const emailRaw = (($("#email") && $("#email").value) || "").trim();
    const passVal = (($("#password") && $("#password").value) || "").trim();
    const tipo = (($("#rol") && $("#rol").value) || "").trim();

    if (!nombre) {
      showRegErr("Ingresa tu nombre completo.");
      return;
    }
    const emailCheck = validateLoginEmailInput(emailRaw);
    if (!emailCheck.ok) {
      showRegErr(emailCheck.message);
      return;
    }
    if (!passVal) {
      showRegErr("Ingresa una contraseña.");
      return;
    }
    if (!tipo) {
      showRegErr("Selecciona el tipo de cuenta.");
      return;
    }






    
    try {
     

      if (res.ok && data && data.success) {
        showToast("Cuenta creada. Ahora puedes iniciar sesión.", "success");
        try {
          window.location.href = "login.html";
        } catch {
          window.location.replace("login.html");
        }
      } else {
        const msg =
          (data && typeof data === "object" && (data.error || data.message)) ||
          "No se pudo completar el registro.";
        showRegErr(String(msg));
      }
    } catch (err) {
      console.error(err);
      showRegErr("Error al conectar con el servidor. Intenta más tarde.");
    }
  });
}

function initLoginPage() {
  const form = $("#loginForm");
  if (!form || form.dataset.bound === "1") return;
  form.dataset.bound = "1";

  const session = getSession();
  if (session) {
    try {
      window.location.replace("dashboard.html");
    } catch {
      window.location.href = "dashboard.html";
    }
    return;
  }

  form.addEventListener("input", clearLoginFieldErrors);
  form.addEventListener("change", clearLoginFieldErrors);

  form.addEventListener("submit", async (e) => {
    e.preventDefault();
    clearLoginFieldErrors();

    const emailRaw = ($("#email") && $("#email").value) || "";
    const passVal = ($("#password") && $("#password").value) || "";

    if (!emailRaw.trim() && !passVal) {
      showLoginValidationError("Ingresa correo y contraseña para continuar.", ["email", "password"]);
      return;
    }
    if (!emailRaw.trim()) {
      showLoginValidationError("Ingresa tu correo electrónico.", ["email"]);
      return;
    }
    if (!passVal.trim()) {
      showLoginValidationError("Ingresa tu contraseña.", ["password"]);
      return;
    }

    const emailCheck = validateLoginEmailInput(emailRaw);
    if (!emailCheck.ok) {
      showLoginValidationError(emailCheck.message, emailCheck.fields);
      return;
    }

    try {
      const { res, data } = await apiFetchJson("/api/login", {
        method: "POST",
        body: JSON.stringify({ email: emailCheck.email, password: passVal })
      });

      if (!data || typeof data !== "object") {
        showLoginValidationError("Respuesta inválida del servidor.", ["email", "password"]);
        return;
      }

      if (res.ok && data.success && data.user) {
        const mapped = mapApiUserToSession(data.user);
        if (!mapped) {
          showLoginValidationError("Respuesta del servidor incompleta.", ["email", "password"]);
          return;
        }
        if (mapped.role !== ROLES.ADMIN && mapped.role !== ROLES.ORG) {
          showLoginValidationError("Rol de usuario no reconocido en el sistema.", ["email", "password"]);
          return;
        }
        const sessionPayload = { email: mapped.email, role: mapped.role };
        if (mapped.userId != null) sessionPayload.userId = mapped.userId;
        try {
          saveSession(sessionPayload);
        } catch {
          showLoginValidationError("No se pudo guardar la sesión. Revisa el almacenamiento del navegador.", [
            "email",
            "password"
          ]);
          return;
        }
        try {
          window.location.replace("dashboard.html");
        } catch {
          window.location.href = "dashboard.html";
        }
      } else {
        const msg =
          (data && typeof data === "object" && (data.message || data.error || data.msg)) ||
          "Credenciales incorrectas.";
        showLoginValidationError(String(msg), ["email", "password"]);
      }
    } catch (err) {
      console.error(err);
      showLoginValidationError("Error al conectar con el servidor. Intenta más tarde.", ["email", "password"]);
    }
  });
}

document.addEventListener("DOMContentLoaded", () => {
  try {
    setupPasswordToggle();
    if (document.getElementById("loginForm")) {
      initLoginPage();
    } else if (document.getElementById("registerForm")) {
      initRegisterPage();
    }
    initDashboard();
  } catch (e) {
    console.error(e);
  }

});


