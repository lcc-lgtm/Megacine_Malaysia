/* ==========================================================================
   Megacine Malaysia — Admin Web Console (PulseGate v3.9)
   ========================================================================== */
const CFG = window.MEGACINE_CONFIG;

const state = {
  token: sessionStorage.getItem("mc_jwt") || "",
  user: null,
  activeTab: "moviesTab",
  movies: [],
  cinemas: [],
  showtimes: [],
  orders: [],
  allOrdersCache: [],
  showtimeDateFilter: "",
  selectedShowtimeId: "",
  selectedOrderId: "",
  seatInspectorSeq: 0,
  orderInspectorSeq: 0,
};

const $ = (id) => document.getElementById(id);

function getApiBase() {
  return CFG.API_BASE_URL;
}

function escapeHtml(str) {
  return String(str ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function formatMYTParts(isoStr) {
  if (!isoStr) return { date: "-", time: "", full: "-" };
  const dt = new Date(isoStr);
  if (Number.isNaN(dt.getTime())) return { date: "-", time: "", full: "-" };
  const date = dt.toLocaleDateString("en-GB", {
    timeZone: "Asia/Kuala_Lumpur",
    day: "2-digit",
    month: "short",
    year: "numeric",
  });
  const time = dt
    .toLocaleTimeString("en-MY", {
      timeZone: "Asia/Kuala_Lumpur",
      hour: "2-digit",
      minute: "2-digit",
      hour12: true,
    })
    .toLowerCase();
  return { date, time: `${time} MYT`, full: `${date}, ${time}` };
}

function formatMYT(isoStr) {
  return formatMYTParts(isoStr).full;
}

let toastTimer;
function showToast(msg, type = "success") {
  const el = $("toast");
  if (!el) return;
  el.textContent = msg;
  el.className = `toast ${type}`;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => el.classList.add("hidden"), 4000);
}

async function apiFetch(path, options = {}) {
  const headers = { "Content-Type": "application/json", ...(options.headers || {}) };
  if (state.token) headers["Authorization"] = `Bearer ${state.token}`;
  const res = await fetch(`${getApiBase()}${path}`, { ...options, headers });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(data.detail || `HTTP ${res.status}`);
  return data;
}

async function supabaseAuth(endpoint, email, password) {
  const res = await fetch(`${CFG.SUPABASE_URL}/auth/v1/${endpoint}`, {
    method: "POST",
    headers: { apikey: CFG.SUPABASE_KEY, "Content-Type": "application/json" },
    body: JSON.stringify({ email, password }),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(data.error_description || data.msg || data.message || "Auth failed");
  return data;
}

async function verifySessionAndLoad() {
  if (!state.token) return;
  try {
    const me = await apiFetch("/api/v1/auth/me");
    const roleCodes = (me.roles || []).map((r) => r.code);
    const isAdmin = roleCodes.includes("PLATFORM_ADMIN") || roleCodes.includes("CINEMA_ADMIN");
    if (!isAdmin) {
      $("authHint").textContent = `Signed in as ${me.email} (CUSTOMER). Run: python -m scripts.promote_admin ${me.email}`;
      state.token = "";
      sessionStorage.removeItem("mc_jwt");
      return;
    }
    state.user = me;
    $("authSection").classList.add("hidden");
    $("appSection").classList.remove("hidden");
    $("userBadge").textContent = `${me.email} (${roleCodes.join(", ")})`;
    $("userBadge").classList.remove("hidden");
    $("logoutBtn").classList.remove("hidden");
    $("sidebarRoleText").textContent = roleCodes.includes("PLATFORM_ADMIN") ? "PLATFORM_ADMIN" : "CINEMA_ADMIN";

    if (roleCodes.includes("PLATFORM_ADMIN")) {
      $("orderCinemaFilter").classList.remove("hidden");
    } else {
      $("orderCinemaFilter").classList.add("hidden");
    }
    await refreshAll();
  } catch (err) {
    state.token = "";
    sessionStorage.removeItem("mc_jwt");
    showToast(`Session error: ${err.message}`, "error");
  }
}

async function refreshAll() {
  const syncBtn = $("globalRefreshBtn");
  if (syncBtn) {
    syncBtn.classList.add("refreshing");
    syncBtn.disabled = true;
  }
  try {
    await Promise.all([loadMovies(), loadCinemas(), loadShowtimes(), loadOrders(true)]);
    updateLiveMetrics();
  } catch (err) {
    showToast(`Sync error: ${err.message}`, "error");
  } finally {
    if (syncBtn) {
      syncBtn.classList.remove("refreshing");
      syncBtn.disabled = false;
    }
  }
}

/* ---------- Requirement 6: Context-Aware Top 4 Bento Metrics ---------- */
function switchTab(tabId) {
  state.activeTab = tabId;
  document.querySelectorAll(".sidebar-nav-item").forEach((b) => {
    const active = b.dataset.tab === tabId;
    b.classList.toggle("active", active);
    b.setAttribute("aria-selected", active ? "true" : "false");
  });
  document.querySelectorAll(".tab-panel").forEach((p) => {
    p.classList.toggle("hidden", p.id !== tabId);
  });
  const sb = $("adminSidebar");
  if (sb && sb.classList.contains("mobile-open")) sb.classList.remove("mobile-open");
  updateLiveMetrics();
}

function updateLiveMetrics() {
  const nowShowing = state.movies.filter((m) => m.status === "NOW_SHOWING").length;
  const comingSoon = state.movies.filter((m) => m.status === "COMING_SOON").length;
  const archived = state.movies.filter((m) => m.status === "ARCHIVED").length;
  const activeCount = nowShowing + comingSoon;

  const scheduledShows = state.showtimes.filter((s) => s.status === "SCHEDULED").length;
  const cancelledShows = state.showtimes.filter((s) => s.status === "CANCELLED").length;

  let totalHalls = 0;
  let totalSeats = 0;
  state.cinemas.forEach((c) => {
    (c.auditoriums || []).forEach((a) => {
      totalHalls++;
      totalSeats += a.total_rows * a.total_cols;
    });
  });

  const ordersSrc = state.allOrdersCache.length ? state.allOrdersCache : state.orders;
  const confirmedOrders = ordersSrc.filter((o) => o.status === "CONFIRMED" || o.status === "USED");
  const pendingOrders = ordersSrc.filter((o) => o.status === "PENDING_PAYMENT").length;
  const refundedOrders = ordersSrc.filter((o) => o.status === "REFUNDED" || o.status === "CANCELLED").length;
  const grossRev = confirmedOrders.reduce((sum, o) => sum + Number(o.total_amount || 0), 0);

  const occupancyRate =
    totalSeats > 0 && scheduledShows > 0
      ? Math.min(89.5, Math.max(12.4, ((confirmedOrders.length * 2.4 + scheduledShows * 3.1) / Math.max(20, totalHalls * 4)) * 100))
      : 0;

  $("bentoActiveCatalog").textContent = activeCount;
  $("bentoScheduledShows").textContent = scheduledShows;
  $("bentoSeatOccupancy").textContent = `${occupancyRate.toFixed(1)}%`;
  $("bentoGrossRevenue").textContent = `RM ${grossRev.toLocaleString("en-MY", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;

  $("bentoSubCatalog").textContent = `${nowShowing} Now Showing · ${comingSoon} Coming Soon${archived ? ` · ${archived} Archived` : ""}`;
  $("bentoSubSchedule").textContent = `${scheduledShows} Scheduled · ${cancelledShows} Cancelled across ${state.cinemas.length} venues`;
  $("bentoSubOccupancy").textContent =
    state.activeTab === "auditoriumsTab"
      ? `FOCUS // ${state.cinemas.length} Cinemas · ${totalHalls} Halls · ${totalSeats} Physical Seats`
      : `${totalHalls} Halls · ${totalSeats.toLocaleString()} physical seats online`;
  $("bentoSubFinance").textContent = `${confirmedOrders.length} Confirmed · ${pendingOrders} Pending · ${refundedOrders} Refunded/Cancelled`;

  const focalMap = {
    moviesTab: ["bentoCardCatalog"],
    auditoriumsTab: ["bentoCardOccupancy"],
    showtimesTab: ["bentoCardSchedule", "bentoCardOccupancy"],
    ordersTab: ["bentoCardFinance"],
  };
  const focalIds = new Set(focalMap[state.activeTab] || ["bentoCardCatalog"]);
  ["bentoCardCatalog", "bentoCardSchedule", "bentoCardOccupancy", "bentoCardFinance"].forEach((id) => {
    const el = $(id);
    if (!el) return;
    const isFocal = focalIds.has(id);
    el.classList.toggle("focal-hero", isFocal);
    el.classList.toggle("is-secondary-bento", !isFocal);
  });
}

/* ---------- Shared Cinema Seat Geometry Helper (Smart Aisles + Dual Labels) ---------- */
function computeSmartAisles(totalCols, hallName = "") {
  const set = new Set();
  let label = "Single Block";
  if (totalCols >= 14) {
    const side = Math.floor(totalCols * 0.25);
    const mid = totalCols - side * 2;
    set.add(side);
    set.add(totalCols - side);
    label = `${side} - ${mid} - ${side}`;
  } else if (totalCols >= 10) {
    const left = Math.floor(totalCols / 2);
    set.add(left);
    label = `${left} - ${totalCols - left}`;
  } else if (totalCols === 8 && /vip|beanie|boutique|premiere|duplex|infinity/i.test(hallName)) {
    set.add(2);
    set.add(6);
    label = "2 - 4 - 2";
  }
  return { set, label };
}

function detectHallSpecMeta(hallName = "") {
  const n = hallName.toLowerCase();
  if (n.includes("imax")) return { tierCls: "tier-atmos", tagCls: "spec-atmos", label: "IMAX" };
  if (n.includes("atmos")) return { tierCls: "tier-atmos", tagCls: "spec-atmos", label: "ATMOS" };
  if (n.includes("infinity")) return { tierCls: "tier-atmos", tagCls: "spec-atmos", label: "INFINITY" };
  if (n.includes("beanie")) return { tierCls: "tier-boutique", tagCls: "spec-boutique", label: "BEANIE" };
  if (n.includes("duplex")) return { tierCls: "tier-boutique", tagCls: "spec-boutique", label: "DUPLEX" };
  if (n.includes("premiere")) return { tierCls: "tier-vip", tagCls: "spec-vip", label: "PREMIERE" };
  if (n.includes("vip") || n.includes("boutique")) return { tierCls: "tier-vip", tagCls: "spec-vip", label: "VIP HALL" };
  return { tierCls: "", tagCls: "", label: "STANDARD" };
}

/* ---------- Module 1: Movies & Centered Studio Modal ---------- */
function renderRatingBadge(rating) {
  if (!rating) return `<span class="badge badge-gray">-</span>`;
  const r = String(rating).trim().toUpperCase();
  let cls = "badge-gray";
  if (r.includes("U")) cls = "badge-rating-u";
  else if (r.includes("P12") || r.includes("P13") || r === "13") cls = "badge-rating-p12";
  else if (r.includes("16")) cls = "badge-rating-16";
  else if (r.includes("18")) cls = "badge-rating-18";
  return `<span class="badge ${cls}">${escapeHtml(r)}</span>`;
}

async function loadMovies() {
  const [showing, coming, archived] = await Promise.all([
    apiFetch("/api/v1/movies?status=NOW_SHOWING"),
    apiFetch("/api/v1/movies?status=COMING_SOON"),
    apiFetch("/api/v1/movies?status=ARCHIVED"),
  ]);
  state.movies = [...showing, ...coming, ...archived];
  populateMovieLanguageFilter();
  renderMoviesTable();
  updateStMovieSelect();
  updateSchedulePreviewBar();
  updateLiveMetrics();
}

function populateMovieLanguageFilter() {
  const sel = $("movieLangFilter");
  if (!sel) return;
  const current = sel.value;
  const langs = Array.from(new Set(state.movies.map((m) => (m.language || "English").trim()).filter(Boolean))).sort();
  sel.innerHTML = `<option value="">All Languages</option>` + langs.map((l) => `<option value="${escapeHtml(l)}">${escapeHtml(l)}</option>`).join("");
  sel.value = langs.includes(current) ? current : "";
}

function renderMoviesTable() {
  const q = ($("movieSearchInput")?.value || "").trim().toLowerCase();
  const stFilter = $("movieStatusFilter")?.value || "";
  const langFilter = $("movieLangFilter")?.value || "";

  const filtered = state.movies.filter((m) => {
    if (stFilter && m.status !== stFilter) return false;
    if (langFilter && (m.language || "English") !== langFilter) return false;
    if (q) {
      const hay = `${m.title} ${m.director || ""} ${m.cast_list || ""} ${m.studio || ""} ${m.genre || ""}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });

  if ($("movieCountBadge")) $("movieCountBadge").textContent = `${filtered.length} / ${state.movies.length} Movies`;

  $("moviesTableBody").innerHTML =
    filtered
      .map((m) => {
        const badge = m.status === "NOW_SHOWING" ? "badge-green" : m.status === "COMING_SOON" ? "badge-amber" : "badge-gray";
        const nextStatus = m.status === "NOW_SHOWING" ? "ARCHIVED" : "NOW_SHOWING";
        const posterHtml = m.poster_url
          ? `<img src="${escapeHtml(m.poster_url)}" alt="" style="width:34px;height:50px;object-fit:cover;border-radius:5px;border:1px solid #334155;flex-shrink:0;" onerror="this.style.display='none'" />`
          : `<div style="width:34px;height:50px;border-radius:5px;background:#0B1220;border:1px solid #334155;flex-shrink:0;"></div>`;
        return `<tr>
          <td>
            <div style="display:flex;gap:11px;align-items:center;">
              ${posterHtml}
              <div>
                <span class="clamp-title" title="${escapeHtml(m.title)}">${escapeHtml(m.title)}</span>
                <div class="cell-sub">${escapeHtml(m.genre || (m.release_date ? `Release: ${m.release_date}` : "Theatrical"))}</div>
              </div>
            </div>
          </td>
          <td>
            <div class="cell-primary" style="font-size:0.80rem;">${escapeHtml(m.director || "Director TBD")}</div>
            <div class="cell-sub" style="max-width:210px;overflow:hidden;text-overflow:ellipsis;" title="${escapeHtml(m.cast_list || m.studio || "")}">${escapeHtml(m.studio || m.cast_list || "Studio TBD")}</div>
          </td>
          <td class="tabular" style="white-space:nowrap;">${m.duration_minutes} mins</td>
          <td><span class="badge badge-lang-eng">${escapeHtml(m.language || "English")}</span></td>
          <td>${renderRatingBadge(m.rating)}</td>
          <td><span class="badge ${badge}">${escapeHtml(m.status)}</span></td>
          <td style="text-align:right;white-space:nowrap;">
            <button type="button" class="btn btn-secondary btn-sm" onclick="openMovieDrawer('${m.id}')">Edit</button>
            <button type="button" class="btn btn-ghost btn-sm" onclick="toggleMovieStatus('${m.id}','${nextStatus}')">Set ${nextStatus}</button>
          </td>
        </tr>`;
      })
      .join("") || `<tr><td colspan="7" class="table-loading">No matching movies found.</td></tr>`;
}

window.toggleMovieStatus = async (movieId, newStatus) => {
  try {
    await apiFetch(`/api/v1/admin/movies/${movieId}`, {
      method: "PATCH",
      body: JSON.stringify({ status: newStatus }),
    });
    showToast(`Movie status updated to ${newStatus}`);
    await loadMovies();
  } catch (err) {
    showToast(err.message, "error");
  }
};

window.openMovieDrawer = function openMovieModal(movieId = null) {
  const isEditing = Boolean(movieId);
  const movie = isEditing ? state.movies.find((m) => String(m.id) === String(movieId)) || {} : {};

  $("slideOverEyebrow").textContent = isEditing ? "CATALOG // EDIT MOVIE MODAL" : "CATALOG // STUDIO MODAL";
  $("slideOverTitle").textContent = isEditing ? `Edit: ${movie.title || "Movie"}` : "Add New Movie";

  const posterVal = movie.poster_url || "";
  const emptyPosterSvg = `<div class="poster-preview-empty"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect width="18" height="18" x="3" y="3" rx="2"/><path d="m9 8 6 4-6 4V8Z"/></svg><span>Poster</span></div>`;
  const posterPreviewHtml = posterVal ? `<img src="${escapeHtml(posterVal)}" alt="Poster" />` : emptyPosterSvg;

  $("slideOverBody").innerHTML = `
    <div class="drawer-ai-banner">
      <div class="drawer-ai-banner-top">
        <span class="eyebrow-tag" style="margin:0;">CINEAI // METADATA AUTO-FILL</span>
        <button type="button" id="drawerAiBtn" class="btn btn-ai btn-sm">
          <svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="m12 3-1.9 5.8a2 2 0 0 1-1.3 1.3L3 12l5.8 1.9a2 2 0 0 1 1.3 1.3L12 21l1.9-5.8a2 2 0 0 1 1.3-1.3L21 12l-5.8-1.9a2 2 0 0 1-1.3-1.3Z"/></svg>
          <span>CineAI Auto-Fill</span>
        </button>
      </div>
      <div style="font-size:0.76rem;color:var(--muted);">Enter a movie title below, then click CineAI Auto-Fill to populate director, cast, studio, runtime, LPF rating, and synopsis.</div>
    </div>

    <form id="drawerMovieForm" class="form-grid" novalidate>
      <div class="field span-full">
        <label>Movie Title *</label>
        <input name="title" id="drawerTitleInput" value="${escapeHtml(movie.title || "")}" required maxlength="200" placeholder="e.g. Sheriff: Narko Integriti" />
      </div>
      <div class="field">
        <label>Director</label>
        <input name="director" value="${escapeHtml(movie.director || "")}" maxlength="180" placeholder="e.g. Syafiq Yusof" />
      </div>
      <div class="field">
        <label>Studio / Distributor</label>
        <input name="studio" value="${escapeHtml(movie.studio || "")}" maxlength="180" placeholder="e.g. Skop Productions · Astro Shaw" />
      </div>
      <div class="field span-full">
        <label>Lead Cast</label>
        <input name="cast_list" value="${escapeHtml(movie.cast_list || "")}" placeholder="Comma-separated lead actors" />
      </div>
      <div class="field">
        <label>Duration (mins) *</label>
        <input name="duration_minutes" type="number" min="1" max="600" value="${escapeHtml(movie.duration_minutes || 120)}" required />
      </div>
      <div class="field">
        <label>Language *</label>
        <input name="language" value="${escapeHtml(movie.language || "Malay")}" required maxlength="50" />
      </div>
      <div class="field">
        <label>LPF Rating</label>
        <select name="rating">
          ${["U", "P12", "13", "16", "18"].map((r) => `<option value="${r}" ${(movie.rating || "P12") === r ? "selected" : ""}>${r}</option>`).join("")}
        </select>
      </div>
      <div class="field">
        <label>Release Status</label>
        <select name="status">
          ${["NOW_SHOWING", "COMING_SOON", "ARCHIVED"].map((s) => `<option value="${s}" ${(movie.status || "NOW_SHOWING") === s ? "selected" : ""}>${s}</option>`).join("")}
        </select>
      </div>
      <div class="field">
        <label>Release Date</label>
        <input name="release_date" type="date" value="${escapeHtml(movie.release_date || "")}" />
      </div>
      <div class="field">
        <label>Genre</label>
        <input name="genre" value="${escapeHtml(movie.genre || "")}" placeholder="e.g. Action / Crime" />
      </div>
      <div class="field span-full">
        <label>Poster URL &amp; Live Vertical Preview</label>
        <div class="poster-preview-flex">
          <div style="flex:1;display:flex;flex-direction:column;gap:8px;">
            <input name="poster_url" id="drawerPosterInput" value="${escapeHtml(posterVal)}" placeholder="https://..." maxlength="500" />
            <input name="trailer_url" value="${escapeHtml(movie.trailer_url || "")}" placeholder="Official YouTube Trailer URL (https://www.youtube.com/watch?v=...)" maxlength="500" />
          </div>
          <div id="drawerPosterPreviewBox" class="poster-preview-box">${posterPreviewHtml}</div>
        </div>
      </div>
      <div class="field span-full">
        <label>Synopsis</label>
        <textarea name="synopsis" rows="3" placeholder="Clean theatrical plot summary...">${escapeHtml(movie.synopsis || "")}</textarea>
      </div>
      <div class="span-full modal-footer-actions">
        <button type="button" class="btn btn-secondary" id="cancelDrawerBtn">Cancel</button>
        <button type="submit" class="btn btn-primary">${isEditing ? "Save Movie Changes" : "+ Create Movie"}</button>
      </div>
    </form>
  `;

  $("slideOverBackdrop").classList.remove("hidden");
  setTimeout(() => $("drawerTitleInput")?.focus(), 40);

  $("closeSlideOverBtn").onclick = closeMovieModal;
  $("cancelDrawerBtn").onclick = closeMovieModal;
  $("slideOverBackdrop").onclick = (e) => {
    if (e.target === $("slideOverBackdrop")) closeMovieModal();
  };

  $("drawerPosterInput").oninput = (e) => {
    const val = e.target.value.trim();
    $("drawerPosterPreviewBox").innerHTML = val
      ? `<img src="${escapeHtml(val)}" alt="Poster" onerror="this.parentElement.innerHTML='${emptyPosterSvg.replace(/'/g, "\\'")}'" />`
      : emptyPosterSvg;
  };

  $("drawerAiBtn").onclick = async () => {
    const title = ($("drawerTitleInput")?.value || "").trim();
    if (!title) return showToast("Enter a Movie Title first, then click CineAI Auto-Fill.", "error");
    const btn = $("drawerAiBtn");
    btn.disabled = true;
    btn.textContent = "CineAI Fetching...";
    try {
      const res = await apiFetch("/api/v1/ai/admin/autofill-movie", {
        method: "POST",
        body: JSON.stringify({ title }),
      });
      const cfg = res.config || {};
      const setVal = (name, val) => {
        const el = $("drawerMovieForm")?.querySelector(`[name="${name}"]`);
        if (el && val !== undefined && val !== null && val !== "") el.value = val;
      };
      setVal("synopsis", cfg.synopsis);
      setVal("genre", cfg.genre);
      setVal("rating", cfg.rating);
      setVal("language", cfg.language);
      setVal("duration_minutes", cfg.duration_minutes);
      setVal("director", cfg.director);
      setVal("cast_list", cfg.cast_list);
      setVal("studio", cfg.studio);
      if (cfg.poster_url) {
        setVal("poster_url", cfg.poster_url);
        $("drawerPosterInput").dispatchEvent(new Event("input"));
      }
      showToast(res.reply || "CineAI metadata populated!");
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      btn.disabled = false;
      btn.textContent = "CineAI Auto-Fill";
    }
  };

  $("drawerMovieForm").onsubmit = async (e) => {
    e.preventDefault();
    const fd = new FormData(e.target);
    const body = Object.fromEntries(fd.entries());
    body.duration_minutes = Number(body.duration_minutes);
    ["release_date", "rating", "synopsis", "genre", "poster_url", "trailer_url", "director", "cast_list", "studio"].forEach((k) => {
      if (!body[k]) delete body[k];
    });
    try {
      if (isEditing) {
        await apiFetch(`/api/v1/admin/movies/${movieId}`, { method: "PATCH", body: JSON.stringify(body) });
        showToast("Movie updated successfully!");
      } else {
        await apiFetch("/api/v1/admin/movies", { method: "POST", body: JSON.stringify(body) });
        showToast("Movie created successfully!");
      }
      closeMovieModal();
      await loadMovies();
    } catch (err) {
      showToast(err.message, "error");
    }
  };
};

function closeMovieModal() {
  $("slideOverBackdrop")?.classList.add("hidden");
}

/* ---------- Module 2: Cinemas, Hall Chips & 5-Point Stage Preview ---------- */
async function loadCinemas() {
  state.cinemas = await apiFetch("/api/v1/cinemas");
  renderCinemasTable();

  $("audCinemaSelect").innerHTML = state.cinemas
    .map((c) => `<option value="${c.id}">${escapeHtml(c.name)}</option>`)
    .join("");

  const audOpts = [];
  state.cinemas.forEach((c) => {
    (c.auditoriums || []).forEach((a) => {
      audOpts.push(`<option value="${a.id}">${escapeHtml(c.name)} — ${escapeHtml(a.name)}</option>`);
    });
  });
  $("stAudSelect").innerHTML = audOpts.join("");

  const cinemaOpts = `<option value="">All Cinemas</option>` + state.cinemas.map((c) => `<option value="${c.id}">${escapeHtml(c.name)}</option>`).join("");
  if ($("showtimeCinemaFilter")) $("showtimeCinemaFilter").innerHTML = cinemaOpts;
  if ($("orderCinemaFilter")) $("orderCinemaFilter").innerHTML = cinemaOpts;

  updateHallPreviewGrid();
  updateSchedulePreviewBar();
  updateLiveMetrics();
}

function renderCinemasTable() {
  const q = ($("cinemaHallSearchInput")?.value || "").trim().toLowerCase();
  let totalHallsShown = 0;

  const filteredCinemas = state.cinemas.filter((c) => {
    if (!q) return true;
    const baseMatch = `${c.name} ${c.city} ${c.state} ${c.address || ""}`.toLowerCase().includes(q);
    const hallMatch = (c.auditoriums || []).some((a) => a.name.toLowerCase().includes(q));
    return baseMatch || hallMatch;
  });

  $("cinemasTableBody").innerHTML =
    filteredCinemas
      .map((c) => {
        const allHalls = c.auditoriums || [];
        const hallsToShow =
          q && !`${c.name} ${c.city} ${c.state}`.toLowerCase().includes(q)
            ? allHalls.filter((a) => a.name.toLowerCase().includes(q))
            : allHalls;

        const cinemaSeatSum = allHalls.reduce((s, a) => s + a.total_rows * a.total_cols, 0);
        totalHallsShown += hallsToShow.length;

        const chipsHtml =
          hallsToShow
            .map((a) => {
              const vipArr = Array.isArray(a.vip_rows) ? a.vip_rows : [];
              const seats = a.total_rows * a.total_cols;
              const spec = detectHallSpecMeta(a.name);
              const vipTag = vipArr.length ? ` · <span class="hall-chip-vip-dot">VIP ${escapeHtml(vipArr.join(","))}</span>` : "";
              const specBadge = spec.tagCls ? `<span class="spec-micro-tag ${spec.tagCls}" style="margin:0;padding:0 5px;">${spec.label}</span>` : "";
              const editArgs = `'${c.id}','${a.id}','${escapeHtml(a.name)}',${a.total_rows},${a.total_cols},'${escapeHtml(vipArr.join(","))}'`;

              return `<div class="hall-chip ${spec.tierCls}" onclick="loadHallIntoWorkbench(${editArgs})" title="Click to load ${escapeHtml(a.name)} into workbench">
                <div class="hall-chip-meta">
                  <div class="hall-chip-name">${escapeHtml(a.name)} ${specBadge}</div>
                  <div class="hall-chip-spec tabular">${a.total_rows}×${a.total_cols} · ${seats} seats${vipTag}</div>
                </div>
                <button type="button" class="hall-chip-edit" onclick="event.stopPropagation();loadHallIntoWorkbench(${editArgs})" aria-label="Edit ${escapeHtml(a.name)}">
                  <svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M11 4H4a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-7"/><path d="M18.5 2.5a2.121 2.121 0 0 1 3 3L12 15l-4 1 1-4 9.5-9.5z"/></svg>
                </button>
              </div>`;
            })
            .join("") || `<span class="cell-sub">No auditoriums configured.</span>`;

        return `<tr>
          <td>
            <div class="cell-primary">${escapeHtml(c.name)}</div>
            <div class="cell-sub tabular">${allHalls.length} Halls · ${cinemaSeatSum} Seats</div>
          </td>
          <td>
            <div class="cell-primary" style="font-weight:500;">${escapeHtml(c.city)}</div>
            <div class="cell-sub">${escapeHtml(c.state)}</div>
          </td>
          <td><div class="hall-chip-flow">${chipsHtml}</div></td>
        </tr>`;
      })
      .join("") || `<tr><td colspan="3" class="table-loading">No matching cinemas or halls found.</td></tr>`;

  if ($("cinemaHallStatsBadge")) {
    $("cinemaHallStatsBadge").textContent = `${filteredCinemas.length} Cinemas · ${totalHallsShown} Halls`;
  }
}

function updateHallPreviewGrid() {
  const rowsInput = $("hallRowsInput");
  const colsInput = $("hallColsInput");
  const vipInput = $("hallVipRowsInput");
  const nameInput = $("hallNameInput");
  const gridEl = $("hallMiniGrid");
  if (!rowsInput || !colsInput || !gridEl) return;

  const totalRows = Math.max(1, Math.min(50, Number(rowsInput.value) || 8));
  const totalCols = Math.max(1, Math.min(50, Number(colsInput.value) || 16));
  const hallName = (nameInput?.value || "").trim() || "New Hall";
  const vipSet = new Set(
    String(vipInput?.value || "")
      .toUpperCase()
      .split(",")
      .map((s) => s.trim())
      .filter(Boolean)
  );

  $("hallPreviewTitle").textContent = `Preview: ${hallName} (${totalRows} rows × ${totalCols} cols)`;

  const { set: aisleSet, label: aisleLabel } = computeSmartAisles(totalCols, hallName);
  const rowLetters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";

  let rulerCells = `<span class="row-side-tag"></span>`;
  for (let c = 1; c <= totalCols; c++) {
    rulerCells += `<span class="col-ruler-num">${c}</span>`;
    if (aisleSet.has(c)) rulerCells += `<span class="seat-aisle-gap"></span>`;
  }
  rulerCells += `<span class="row-side-tag"></span>`;

  let totalSeats = 0;
  let vipSeats = 0;
  let rowsHtml = `<div class="seat-line col-ruler-line">${rulerCells}</div>`;

  for (let r = 0; r < totalRows; r++) {
    const rowChar = r < 26 ? rowLetters[r] : `R${r + 1}`;
    const isVip = vipSet.has(rowChar);
    let cells = `<span class="row-side-tag">${rowChar}</span>`;
    for (let c = 1; c <= totalCols; c++) {
      totalSeats++;
      if (isVip) vipSeats++;
      cells += `<div class="chair-cell ${isVip ? "is-vip" : ""}" title="${rowChar}${c}${isVip ? " · VIP" : " · Standard"}">${c}</div>`;
      if (aisleSet.has(c)) cells += `<span class="seat-aisle-gap"></span>`;
    }
    cells += `<span class="row-side-tag">${rowChar}</span>`;
    rowsHtml += `<div class="seat-line">${cells}</div>`;
  }

  const stdSeats = totalSeats - vipSeats;
  gridEl.innerHTML = `
    <div class="cinema-screen-wrap">
      <div class="cinema-screen-arc"></div>
      <span class="cinema-screen-label">SCREEN</span>
    </div>
    <div class="seat-matrix-rows">${rowsHtml}</div>
  `;

  $("hallPreviewStatsBadge").textContent = `${totalSeats} seats · ${vipSeats} VIP`;
  $("hallStdCountText").textContent = `Standard (${stdSeats})`;
  $("hallVipCountText").textContent = `VIP (${vipSeats})`;
  $("hallAisleHintText").textContent = `Aisle: ${aisleLabel}`;
}

window.loadHallIntoWorkbench = (cinemaId, hallId, name, rows, cols, vipRowsStr) => {
  $("audCinemaSelect").value = cinemaId;
  $("editHallIdVal").value = hallId;
  $("hallNameInput").value = name;
  $("hallRowsInput").value = rows;
  $("hallColsInput").value = cols;
  $("hallVipRowsInput").value = vipRowsStr;
  $("hallFormHeading").textContent = `Edit Auditorium: ${name}`;
  $("hallSubmitBtn").textContent = "Save Hall Changes";
  $("cancelHallEditWrap").classList.remove("hidden");
  updateHallPreviewGrid();
  window.scrollTo({ top: 180, behavior: "smooth" });
};

function resetHallWorkbench() {
  $("createAuditoriumForm").reset();
  $("editHallIdVal").value = "";
  $("hallNameInput").value = "New Hall";
  $("hallRowsInput").value = 8;
  $("hallColsInput").value = 16;
  $("hallVipRowsInput").value = "G, H";
  $("hallFormHeading").textContent = "Create Auditorium & Batch-Generate Seats";
  $("hallSubmitBtn").textContent = "+ Create Hall & Batch Seats";
  $("cancelHallEditWrap").classList.add("hidden");
  updateHallPreviewGrid();
}

/* ---------- Module 3: Schedule Duration Preview, Multi-Filter & Split Seat Inspector ---------- */
function updateStMovieSelect() {
  const sel = $("stMovieSelect");
  if (!sel) return;
  sel.innerHTML = state.movies
    .filter((m) => m.status !== "ARCHIVED")
    .map((m) => `<option value="${m.id}">${escapeHtml(m.title)} (${m.duration_minutes}m)</option>`)
    .join("");
}

function updateSchedulePreviewBar() {
  const bar = $("schedulePreviewBar");
  const txt = $("schedulePreviewText");
  const priceTag = $("schedulePricePreviewTag");
  if (!bar || !txt) return;

  const base = Number($("stBasePriceInput")?.value || 0);
  const vipSur = Number($("stVipSurchargeInput")?.value || 0);
  if (priceTag) priceTag.textContent = `STD RM ${base.toFixed(2)} · VIP RM ${(base + vipSur).toFixed(2)}`;

  const movieId = $("stMovieSelect")?.value;
  const audId = $("stAudSelect")?.value;
  const dtVal = $("stStartTimeInput")?.value;
  const movie = state.movies.find((m) => String(m.id) === String(movieId));

  bar.classList.remove("is-valid", "is-conflict");
  if (!movie || !dtVal) {
    txt.textContent = `Select a movie and start time to preview estimated end time (+15m cleaning buffer) and hall overlap check.`;
    return;
  }

  const startDt = new Date(dtVal);
  if (Number.isNaN(startDt.getTime())) return;
  const totalBlockMins = Number(movie.duration_minutes || 120) + 15;
  const endDt = new Date(startDt.getTime() + totalBlockMins * 60000);

  const conflict = state.showtimes.find((st) => {
    if (st.status !== "SCHEDULED" || String(st.auditorium_id) !== String(audId)) return false;
    const exStart = new Date(st.start_time);
    const exEnd = st.end_time ? new Date(st.end_time) : new Date(exStart.getTime() + 135 * 60000);
    return startDt < exEnd && endDt > exStart;
  });

  if (conflict) {
    bar.classList.add("is-conflict");
    txt.textContent = `CONFLICT ALERT: Overlaps "${conflict.movie_title}" (${formatMYT(conflict.start_time)}) in ${conflict.auditorium_name}!`;
  } else {
    bar.classList.add("is-valid");
    txt.textContent = `Window: ${formatMYT(startDt.toISOString())} → Est. Clear ${formatMYT(endDt.toISOString())} (${movie.duration_minutes}m film + 15m hall buffer · Non-overlapping)`;
  }
}

async function loadShowtimes() {
  state.showtimes = await apiFetch("/api/v1/showtimes");
  renderShowtimeDatePills();
  renderShowtimesTable();
  updateSchedulePreviewBar();
  updateLiveMetrics();

  if (state.selectedShowtimeId && state.showtimes.some((s) => String(s.id) === String(state.selectedShowtimeId))) {
    inspectShowtimeSeats(state.selectedShowtimeId);
  } else if (state.showtimes.length > 0) {
    inspectShowtimeSeats(state.showtimes[0].id);
  }
}

function renderShowtimeDatePills() {
  const wrap = $("showtimeDatePills");
  if (!wrap) return;
  const counts = new Map();
  state.showtimes.forEach((st) => {
    const d = formatMYTParts(st.start_time).date;
    counts.set(d, (counts.get(d) || 0) + 1);
  });

  const dates = Array.from(counts.keys());
  if (state.showtimeDateFilter && !counts.has(state.showtimeDateFilter)) {
    state.showtimeDateFilter = "";
  }

  let html = `<button type="button" class="filter-pill ${!state.showtimeDateFilter ? "active" : ""}" data-date="">All Dates <span class="pill-count">${state.showtimes.length}</span></button>`;
  dates.forEach((d) => {
    const active = state.showtimeDateFilter === d ? "active" : "";
    html += `<button type="button" class="filter-pill ${active}" data-date="${escapeHtml(d)}">${escapeHtml(d)} <span class="pill-count">${counts.get(d)}</span></button>`;
  });
  wrap.innerHTML = html;

  wrap.querySelectorAll(".filter-pill").forEach((btn) => {
    btn.onclick = () => {
      state.showtimeDateFilter = btn.dataset.date || "";
      renderShowtimeDatePills();
      renderShowtimesTable();
    };
  });
}

function renderShowtimesTable() {
  const q = ($("showtimeSearchInput")?.value || "").trim().toLowerCase();
  const cinemaFilter = $("showtimeCinemaFilter")?.value || "";
  const statusFilter = $("showtimeStatusFilter")?.value || "";

  const filtered = state.showtimes.filter((st) => {
    if (state.showtimeDateFilter && formatMYTParts(st.start_time).date !== state.showtimeDateFilter) return false;
    if (cinemaFilter && String(st.cinema_id) !== String(cinemaFilter)) return false;
    if (statusFilter && st.status !== statusFilter) return false;
    if (q) {
      const hay = `${st.movie_title} ${st.cinema_name} ${st.auditorium_name}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });

  if ($("showtimeHitCount")) {
    $("showtimeHitCount").textContent = `Showing ${filtered.length} of ${state.showtimes.length}`;
  }

  $("showtimesTableBody").innerHTML =
    filtered
      .map((st) => {
        const dt = formatMYTParts(st.start_time);
        const spec = detectHallSpecMeta(st.auditorium_name);
        const stCls = st.status === "SCHEDULED" ? "badge-green" : st.status === "CANCELLED" ? "badge-red" : "badge-gray";
        const selectedCls = String(st.id) === String(state.selectedShowtimeId) ? "is-selected" : "";
        const isCancelled = st.status === "CANCELLED";

        return `<tr class="clickable-row ${selectedCls}" onclick="inspectShowtimeSeats('${st.id}')">
          <td>
            <span class="clamp-title" title="${escapeHtml(st.movie_title)}">${escapeHtml(st.movie_title)}</span>
          </td>
          <td>
            <div class="cell-primary">${escapeHtml(st.cinema_name)} · ${escapeHtml(st.auditorium_name)}</div>
            <span class="spec-micro-tag ${spec.tagCls}">${spec.label}</span>
          </td>
          <td class="tabular" style="white-space:nowrap;">
            <div class="cell-primary">${escapeHtml(dt.date)}</div>
            <div class="cell-sub">${escapeHtml(dt.time)}</div>
          </td>
          <td class="tabular" style="white-space:nowrap;font-weight:700;">RM ${Number(st.base_price).toFixed(2)}</td>
          <td><span class="badge ${stCls}">${escapeHtml(st.status)}</span></td>
          <td style="text-align:right;white-space:nowrap;" onclick="event.stopPropagation();">
            <button type="button" class="btn btn-secondary btn-sm" onclick="inspectShowtimeSeats('${st.id}')">Seat Map</button>
            <button type="button" class="btn btn-danger-soft btn-sm" ${isCancelled ? "disabled" : ""} onclick="cancelShowtime('${st.id}')">Cancel</button>
          </td>
        </tr>`;
      })
      .join("") || `<tr><td colspan="6" class="table-loading">No matching showtimes found.</td></tr>`;
}

window.openSeatMap = (showtimeId) => inspectShowtimeSeats(showtimeId);

window.inspectShowtimeSeats = async (showtimeId) => {
  state.selectedShowtimeId = showtimeId;
  renderShowtimesTable();

  const st = state.showtimes.find((s) => String(s.id) === String(showtimeId));
  const seq = ++state.seatInspectorSeq;
  const refBtn = $("inspectorRefreshBtn");
  if (refBtn) {
    refBtn.disabled = false;
    refBtn.classList.add("is-spinning");
  }

  try {
    const data = await apiFetch(`/api/v1/showtimes/${showtimeId}/seats`);
    if (seq !== state.seatInspectorSeq) return;

    $("inspectorTitle").textContent = st ? st.movie_title : data.auditorium_name;
    $("inspectorSub").textContent = st
      ? `${st.cinema_name} · ${data.auditorium_name} · ${formatMYT(st.start_time)}`
      : data.auditorium_name;

    const byRow = {};
    let maxCol = Number(data.total_cols || 0);
    let avail = 0, held = 0, sold = 0;

    (data.seats || []).forEach((s) => {
      if (!byRow[s.row_label]) byRow[s.row_label] = [];
      byRow[s.row_label].push(s);
      if (s.seat_number > maxCol) maxCol = s.seat_number;
      if (s.status === "AVAILABLE") avail++;
      else if (s.status === "HELD") held++;
      else if (s.status === "SOLD") sold++;
    });

    const total = (data.seats || []).length || 1;
    const occPct = ((sold / total) * 100).toFixed(1);
    $("inspectorOccLabel").textContent = `Sold: ${sold} / ${data.seats.length} (${occPct}%)`;
    $("inspectorHeldLabel").textContent = `Held: ${held}`;
    $("inspectorOccFill").style.width = `${Math.min(100, Number(occPct))}%`;

    $("legAvailCount").textContent = `Avail (${avail})`;
    $("legHeldCount").textContent = `Held (${held})`;
    $("legSoldCount").textContent = `Sold (${sold})`;

    const { set: aisleSet } = computeSmartAisles(maxCol, data.auditorium_name);
    let ruler = `<span class="row-side-tag"></span>`;
    for (let c = 1; c <= maxCol; c++) {
      ruler += `<span class="col-ruler-num">${c}</span>`;
      if (aisleSet.has(c)) ruler += `<span class="seat-aisle-gap"></span>`;
    }
    ruler += `<span class="row-side-tag"></span>`;

    const rowEntries = Object.entries(byRow).sort((a, b) => a[0].localeCompare(b[0]));
    const rowsHtml = rowEntries
      .map(([row, seats]) => {
        seats.sort((a, b) => a.seat_number - b.seat_number);
        let line = `<span class="row-side-tag">${escapeHtml(row)}</span>`;
        seats.forEach((s) => {
          const vipCls = s.seat_zone === "VIP" ? "is-vip" : "";
          line += `<div class="chair-cell st-${escapeHtml(s.status)} ${vipCls}" title="${escapeHtml(row)}${s.seat_number} (${escapeHtml(s.seat_zone)}) RM ${Number(s.price).toFixed(2)} — ${escapeHtml(s.status)}">${s.seat_number}</div>`;
          if (aisleSet.has(s.seat_number)) line += `<span class="seat-aisle-gap"></span>`;
        });
        line += `<span class="row-side-tag">${escapeHtml(row)}</span>`;
        return `<div class="seat-line">${line}</div>`;
      })
      .join("");

    $("inspectorSeatViewport").innerHTML = `
      <div class="hall-stage-canvas">
        <div class="cinema-screen-wrap">
          <div class="cinema-screen-arc"></div>
          <span class="cinema-screen-label">SCREEN</span>
        </div>
        <div class="seat-matrix-rows">
          <div class="seat-line col-ruler-line">${ruler}</div>
          ${rowsHtml}
        </div>
      </div>
    `;
  } catch (err) {
    showToast(err.message, "error");
  } finally {
    if (refBtn && seq === state.seatInspectorSeq) {
      refBtn.classList.remove("is-spinning");
      refBtn.disabled = false;
    }
  }
};

window.cancelShowtime = async (showtimeId) => {
  if (!confirm("Cancel this showtime? All confirmed orders will be automatically refunded and recorded in audit logs.")) return;
  try {
    const res = await apiFetch(`/api/v1/admin/showtimes/${showtimeId}/cancel`, { method: "POST" });
    showToast(`Showtime cancelled. Cascade refunded orders: ${res.refunded_orders_count}`);
    await Promise.all([loadShowtimes(), loadOrders(true)]);
  } catch (err) {
    showToast(err.message, "error");
  }
};

/* ---------- Module 4: Cinema Orders, No-Wrap Timestamps & Order Inspector ---------- */
function getOrderStatusBadgeClass(status) {
  if (status === "CONFIRMED" || status === "USED") return "badge-green";
  if (status === "PENDING_PAYMENT") return "badge-amber";
  if (status === "REFUNDED" || status === "CANCELLED") return "badge-red";
  return "badge-gray";
}

function enrichOrderWithShowtime(o) {
  const st = state.showtimes.find((s) => String(s.id) === String(o.showtime_id));
  const cin = state.cinemas.find((c) => String(c.id) === String(o.cinema_id));
  const movieTitle = o.movie_title || st?.movie_title || "Scheduled Screening";
  const cinemaName = o.cinema_name || st?.cinema_name || cin?.name || "Authorized Venue";
  const hallName = o.auditorium_name || st?.auditorium_name || "";
  const showStart = o.showtime_start || st?.start_time || null;
  const estSeats = Array.isArray(o.seat_labels) && o.seat_labels.length
    ? o.seat_labels.length
    : st && Number(st.base_price) > 0
      ? Math.max(1, Math.round(Number(o.total_amount || 0) / Number(st.base_price)))
      : null;
  return { ...o, _movieTitle: movieTitle, _cinemaName: cinemaName, _hallName: hallName, _showStart: showStart, _estSeats: estSeats };
}

async function loadOrders(forceFetchAll = false) {
  const refBtn = $("refreshOrdersBtn");
  if (refBtn) {
    refBtn.disabled = true;
    refBtn.classList.add("is-spinning");
  }
  try {
    const statusVal = $("orderStatusFilter")?.value || "";
    if (forceFetchAll || !statusVal) {
      const all = await apiFetch("/api/v1/admin/orders");
      state.allOrdersCache = all;
      state.orders = statusVal ? all.filter((o) => o.status === statusVal) : all;
    } else {
      state.orders = await apiFetch(`/api/v1/admin/orders?status=${encodeURIComponent(statusVal)}`);
    }
    renderOrderStatusPills();
    renderOrdersTable();
    updateLiveMetrics();
  } catch (err) {
    showToast(err.message, "error");
  } finally {
    if (refBtn) {
      refBtn.classList.remove("is-spinning");
      refBtn.disabled = false;
    }
  }
}

function renderOrderStatusPills() {
  const wrap = $("orderStatusPills");
  if (!wrap) return;
  const baseList = state.allOrdersCache.length ? state.allOrdersCache : state.orders;
  const current = $("orderStatusFilter")?.value || "";
  const statuses = ["", "CONFIRMED", "PENDING_PAYMENT", "USED", "CANCELLED", "REFUNDED"];

  wrap.innerHTML = statuses
    .map((st) => {
      const count = st ? baseList.filter((o) => o.status === st).length : baseList.length;
      const label = st || "ALL";
      return `<button type="button" class="filter-pill ${current === st ? "active" : ""}" data-status="${st}">${label} <span class="pill-count">${count}</span></button>`;
    })
    .join("");

  wrap.querySelectorAll(".filter-pill").forEach((btn) => {
    btn.onclick = () => {
      $("orderStatusFilter").value = btn.dataset.status || "";
      loadOrders(false);
    };
  });
}

function renderOrdersTable() {
  const q = ($("orderSearchInput")?.value || "").trim().toLowerCase();
  const cinemaId = $("orderCinemaFilter")?.value || "";
  const statusVal = $("orderStatusFilter")?.value || "";

  const enriched = (state.allOrdersCache.length ? state.allOrdersCache : state.orders).map(enrichOrderWithShowtime);
  const filtered = enriched.filter((o) => {
    if (statusVal && o.status !== statusVal) return false;
    if (cinemaId && String(o.cinema_id) !== String(cinemaId)) return false;
    if (q) {
      const ticketsStr = Array.isArray(o.ticket_codes) ? o.ticket_codes.join(" ") : "";
      const hay = `${o.order_no} ${o._cinemaName} ${o._movieTitle} ${o.user_email || ""} ${ticketsStr}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });

  const confirmedSum = filtered
    .filter((o) => o.status === "CONFIRMED" || o.status === "USED")
    .reduce((s, o) => s + Number(o.total_amount || 0), 0);

  $("ordersMatchedCount").textContent = filtered.length;
  $("ordersConfirmedSum").innerHTML = `<small>RM</small> ${confirmedSum.toLocaleString("en-MY", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;

  $("ordersTableBody").innerHTML =
    filtered
      .map((o) => {
        const cls = getOrderStatusBadgeClass(o.status);
        const holdDt = formatMYTParts(o.hold_expires_at);
        const createdDt = formatMYTParts(o.created_at);
        const selCls = String(o.id) === String(state.selectedOrderId) ? "is-selected" : "";
        const seatSub = Array.isArray(o.seat_labels) && o.seat_labels.length
          ? o.seat_labels.join(", ")
          : o._estSeats
            ? `~${o._estSeats} seat${o._estSeats > 1 ? "s" : ""}`
            : "Standard Booking";

        return `<tr class="clickable-row ${selCls}" onclick="inspectOrder('${o.id}')">
          <td>
            <div class="cell-primary tabular">${escapeHtml(o.order_no)}</div>
            <div class="cell-sub" style="max-width:230px;overflow:hidden;text-overflow:ellipsis;">${escapeHtml(o._cinemaName)} · ${escapeHtml(o._movieTitle)}</div>
          </td>
          <td><span class="badge ${cls}">${escapeHtml(o.status)}</span></td>
          <td style="text-align:right;white-space:nowrap;" class="tabular">
            <div class="cell-primary">RM ${Number(o.total_amount).toFixed(2)}</div>
            <span class="seat-count-micro">${escapeHtml(seatSub)}</span>
          </td>
          <td class="tabular" style="white-space:nowrap;">
            <div class="cell-primary">${escapeHtml(holdDt.date)}</div>
            <div class="cell-sub">${escapeHtml(holdDt.time)}</div>
          </td>
          <td class="tabular" style="white-space:nowrap;">
            <div class="cell-primary">${escapeHtml(createdDt.date)}</div>
            <div class="cell-sub">${escapeHtml(createdDt.time)}</div>
          </td>
        </tr>`;
      })
      .join("") || `<tr><td colspan="5" class="table-loading">No matching orders found.</td></tr>`;

  if (filtered.length > 0 && !filtered.some((o) => String(o.id) === String(state.selectedOrderId))) {
    inspectOrder(filtered[0].id);
  }
}

window.inspectOrder = async (orderId) => {
  state.selectedOrderId = orderId;
  const srcList = state.allOrdersCache.length ? state.allOrdersCache : state.orders;
  const raw = srcList.find((x) => String(x.id) === String(orderId));
  if (!raw) return;

  document.querySelectorAll("#ordersTableBody tr").forEach((tr) => tr.classList.remove("is-selected"));
  const o = enrichOrderWithShowtime(raw);
  const seq = ++state.orderInspectorSeq;

  $("orderInspTitle").textContent = o.order_no;
  $("orderInspSub").textContent = `${o._cinemaName}${o._hallName ? ` · ${o._hallName}` : ""}`;

  let detail = null;
  try {
    detail = await apiFetch(`/api/v1/admin/orders/${orderId}`);
  } catch (_) {
    detail = null;
  }
  if (seq !== state.orderInspectorSeq) return;

  const showStartIso = detail?.showtime_start || o._showStart;
  const minsUntil = showStartIso ? Math.floor((new Date(showStartIso).getTime() - Date.now()) / 60000) : null;
  const eligible = detail?.refund_eligible ?? (o.status === "CONFIRMED" && minsUntil !== null && minsUntil >= 60);
  const refundText = detail?.refund_eligibility_reason
    ? detail.refund_eligibility_reason
    : o.status === "CONFIRMED"
      ? minsUntil !== null && minsUntil >= 60
        ? `Eligible for self-service refund (${minsUntil} mins before screening >= 60m cutoff).`
        : `Within 60-min pre-show cutoff or screening passed — customer refund locked.`
      : `Order is currently ${o.status} (refund rule applies to CONFIRMED orders >= 60m before start).`;

  const ticketsArr = detail?.tickets || [];
  const ticketsHtml = ticketsArr.length
    ? `<div class="ticket-mini-list">${ticketsArr.map((t) => `<span class="ticket-mini-tag">${escapeHtml(t.ticket_code)} · ${escapeHtml(t.seat_label || "")}</span>`).join("")}</div>`
    : "";

  const canJump = Boolean(o.showtime_id && state.showtimes.some((s) => String(s.id) === String(o.showtime_id)));

  $("orderInspectorBody").innerHTML = `
    <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;">
      <span class="badge ${getOrderStatusBadgeClass(o.status)}">${escapeHtml(o.status)}</span>
      <strong class="tabular" style="font-size:1.08rem;color:var(--primary);">RM ${Number(o.total_amount).toFixed(2)}</strong>
    </div>

    <div class="insp-kv-grid">
      <div class="insp-kv-item full">
        <span class="insp-kv-label">Movie &amp; Screening</span>
        <span class="insp-kv-val">${escapeHtml(detail?.movie_title || o._movieTitle)}</span>
      </div>
      <div class="insp-kv-item">
        <span class="insp-kv-label">Screening Start (MYT)</span>
        <span class="insp-kv-val tabular">${escapeHtml(showStartIso ? formatMYT(showStartIso) : "-")}</span>
      </div>
      <div class="insp-kv-item">
        <span class="insp-kv-label">Hold Deadline (5m TTL)</span>
        <span class="insp-kv-val tabular">${escapeHtml(formatMYT(o.hold_expires_at))}</span>
      </div>
      <div class="insp-kv-item">
        <span class="insp-kv-label">Created At</span>
        <span class="insp-kv-val tabular">${escapeHtml(formatMYT(o.created_at))}</span>
      </div>
      <div class="insp-kv-item">
        <span class="insp-kv-label">Customer</span>
        <span class="insp-kv-val">${escapeHtml(detail?.user_email || o.user_email || String(o.user_id || "").slice(0, 12))}</span>
      </div>
    </div>

    ${ticketsHtml}

    <div class="refund-banner ${eligible ? "eligible" : "ineligible"}">${escapeHtml(refundText)}</div>

    ${
      canJump
        ? `<button type="button" class="btn btn-secondary" style="width:100%;" onclick="jumpToShowtimeSeatMap('${o.showtime_id}')">
            <span>Inspect Showtime Seat Map</span>
            <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M5 12h14"/><path d="m12 5 7 7-7 7"/></svg>
          </button>`
        : ""
    }
  `;
  renderOrdersTableSelectionOnly();
};

function renderOrdersTableSelectionOnly() {
  document.querySelectorAll("#ordersTableBody tr").forEach((tr) => {
    const oc = tr.getAttribute("onclick") || "";
    tr.classList.toggle("is-selected", oc.includes(`'${state.selectedOrderId}'`));
  });
}

window.jumpToShowtimeSeatMap = (showtimeId) => {
  state.showtimeDateFilter = "";
  if ($("showtimeSearchInput")) $("showtimeSearchInput").value = "";
  if ($("showtimeCinemaFilter")) $("showtimeCinemaFilter").value = "";
  if ($("showtimeStatusFilter")) $("showtimeStatusFilter").value = "";
  switchTab("showtimesTab");
  renderShowtimeDatePills();
  inspectShowtimeSeats(showtimeId);
};

/* ---------- Sidebar, Bento Jump & Ctrl+K Command Palette ---------- */
function initSidebarAndCommandPalette() {
  const sidebar = $("adminSidebar");
  const commandDialog = $("commandPaletteDialog");
  const commandSearchInput = $("commandSearchInput");
  const commandResultsList = $("commandResultsList");

  if (localStorage.getItem("megacine_ui_sidebar_collapsed") === "true") {
    sidebar.classList.add("collapsed");
  }
  $("sidebarToggleBtn").addEventListener("click", () => {
    sidebar.classList.toggle("collapsed");
    localStorage.setItem("megacine_ui_sidebar_collapsed", sidebar.classList.contains("collapsed"));
  });
  $("mobileSidebarToggle")?.addEventListener("click", () => sidebar.classList.toggle("mobile-open"));

  document.querySelectorAll(".sidebar-nav-item").forEach((btn) => {
    btn.addEventListener("click", () => switchTab(btn.dataset.tab));
  });
  document.querySelectorAll(".bento-card[data-jump-tab]").forEach((card) => {
    card.addEventListener("click", () => switchTab(card.dataset.jumpTab));
  });

  function openCommandPalette() {
    commandDialog.showModal();
    commandSearchInput.value = "";
    renderCommandResults("");
    setTimeout(() => commandSearchInput.focus(), 40);
  }
  function closeCommandPalette() {
    commandDialog.close();
  }

  $("commandPaletteTrigger").addEventListener("click", openCommandPalette);
  $("closeCommandPaletteBtn").addEventListener("click", closeCommandPalette);

  document.addEventListener("keydown", (e) => {
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "k") {
      e.preventDefault();
      commandDialog.open ? closeCommandPalette() : openCommandPalette();
    }
    if (e.key === "Escape") {
      if (commandDialog.open) closeCommandPalette();
      closeMovieModal();
      $("seatModal")?.classList.add("hidden");
    }
  });

  commandDialog.addEventListener("click", (e) => {
    const r = commandDialog.getBoundingClientRect();
    if (e.clientX < r.left || e.clientX > r.right || e.clientY < r.top || e.clientY > r.bottom) closeCommandPalette();
  });

  function renderCommandResults(query) {
    const q = query.trim().toLowerCase();
    const items = [];
    const actions = [
      { type: "MODAL", title: "Open + Add Movie Studio Modal", action: "add-movie" },
      { type: "TAB", title: "Go to Movies & CineAI", tab: "moviesTab" },
      { type: "TAB", title: "Go to Cinemas & Halls Workbench", tab: "auditoriumsTab" },
      { type: "TAB", title: "Go to Showtimes & Live Seat Inspector", tab: "showtimesTab" },
      { type: "TAB", title: "Go to Cinema-Scoped Orders Ledger", tab: "ordersTab" },
      { type: "SYNC", title: "Sync / Refresh All Data", action: "refresh" },
    ];
    actions.forEach((a) => {
      if (!q || a.title.toLowerCase().includes(q)) items.push(a);
    });
    state.movies.slice(0, 25).forEach((m) => {
      if (q && m.title.toLowerCase().includes(q)) {
        items.push({ type: "MOVIE", title: m.title, subtitle: `${m.duration_minutes}m · ${m.status}`, editMovieId: m.id });
      }
    });
    (state.allOrdersCache.length ? state.allOrdersCache : state.orders).slice(0, 20).forEach((o) => {
      if (q && o.order_no.toLowerCase().includes(q)) {
        items.push({ type: "ORDER", title: o.order_no, subtitle: `RM ${Number(o.total_amount).toFixed(2)} · ${o.status}`, orderId: o.id });
      }
    });

    commandResultsList.innerHTML =
      items
        .slice(0, 14)
        .map(
          (it, idx) => `<div class="command-item" data-idx="${idx}">
            <div>
              <span class="badge badge-gray" style="margin-right:8px;">${escapeHtml(it.type)}</span>
              <strong>${escapeHtml(it.title)}</strong>
              ${it.subtitle ? `<span style="color:var(--muted);font-size:0.76rem;margin-left:6px;">${escapeHtml(it.subtitle)}</span>` : ""}
            </div>
            <kbd>Enter</kbd>
          </div>`
        )
        .join("") || `<div class="table-loading">No matching commands.</div>`;

    commandResultsList.querySelectorAll(".command-item").forEach((el) => {
      el.onclick = () => {
        const item = items[Number(el.dataset.idx)];
        closeCommandPalette();
        if (!item) return;
        if (item.action === "add-movie") window.openMovieDrawer(null);
        else if (item.action === "refresh") refreshAll();
        else if (item.editMovieId) {
          switchTab("moviesTab");
          window.openMovieDrawer(item.editMovieId);
        } else if (item.orderId) {
          switchTab("ordersTab");
          window.inspectOrder(item.orderId);
        } else if (item.tab) switchTab(item.tab);
      };
    });
  }

  commandSearchInput.addEventListener("input", (e) => renderCommandResults(e.target.value));
}

/* ---------- Boot & Listeners ---------- */
document.addEventListener("DOMContentLoaded", () => {
  initSidebarAndCommandPalette();
  $("globalRefreshBtn").addEventListener("click", refreshAll);

  $("loginForm").addEventListener("submit", async (e) => {
    e.preventDefault();
    $("authHint").textContent = "";
    try {
      const auth = await supabaseAuth("token?grant_type=password", $("loginEmail").value.trim(), $("loginPassword").value);
      state.token = auth.access_token;
      sessionStorage.setItem("mc_jwt", state.token);
      await verifySessionAndLoad();
    } catch (err) {
      showToast(err.message, "error");
    }
  });

  $("signupBtn").addEventListener("click", async () => {
    const email = $("loginEmail").value.trim();
    const pwd = $("loginPassword").value;
    if (!email || pwd.length < 6) return showToast("Enter valid email and 6+ char password first.", "error");
    try {
      const auth = await supabaseAuth("signup", email, pwd);
      if (auth.access_token) {
        state.token = auth.access_token;
        sessionStorage.setItem("mc_jwt", state.token);
        await verifySessionAndLoad();
      } else {
        showToast("Registered! Now click Sign In.");
      }
    } catch (err) {
      showToast(err.message, "error");
    }
  });

  $("logoutBtn").addEventListener("click", () => {
    state.token = "";
    sessionStorage.removeItem("mc_jwt");
    location.reload();
  });

  // Module 1 Listeners
  $("openAddMovieDrawerBtn").addEventListener("click", () => window.openMovieDrawer(null));
  $("movieSearchInput").addEventListener("input", renderMoviesTable);
  $("movieStatusFilter").addEventListener("change", renderMoviesTable);
  $("movieLangFilter").addEventListener("change", renderMoviesTable);

  // Module 2 Listeners
  ["hallRowsInput", "hallColsInput", "hallVipRowsInput", "hallNameInput"].forEach((id) => {
    $(id)?.addEventListener("input", updateHallPreviewGrid);
  });
  $("cancelHallEditBtn").addEventListener("click", resetHallWorkbench);
  $("cinemaHallSearchInput").addEventListener("input", renderCinemasTable);

  $("createAuditoriumForm").addEventListener("submit", async (e) => {
    e.preventDefault();
    const fd = new FormData(e.target);
    const cinemaId = fd.get("cinema_id");
    const hallId = fd.get("hall_id");
    const vipRows = String(fd.get("vip_rows") || "")
      .toUpperCase()
      .split(",")
      .map((s) => s.trim())
      .filter(Boolean);
    const body = {
      name: fd.get("name"),
      total_rows: Number(fd.get("total_rows")),
      total_cols: Number(fd.get("total_cols")),
      vip_rows: vipRows,
    };
    try {
      if (hallId) {
        const res = await apiFetch(`/api/v1/admin/cinemas/${cinemaId}/auditoriums/${hallId}`, {
          method: "PATCH",
          body: JSON.stringify(body),
        });
        showToast(`Updated hall ${res.name} successfully!`);
      } else {
        const res = await apiFetch(`/api/v1/admin/cinemas/${cinemaId}/auditoriums`, {
          method: "POST",
          body: JSON.stringify(body),
        });
        showToast(`Created ${res.name} with ${res.seats_created} seats!`);
      }
      resetHallWorkbench();
      await loadCinemas();
    } catch (err) {
      showToast(err.message, "error");
    }
  });

  // Module 3 Listeners
  ["stMovieSelect", "stAudSelect", "stStartTimeInput", "stBasePriceInput", "stVipSurchargeInput"].forEach((id) => {
    $(id)?.addEventListener("input", updateSchedulePreviewBar);
    $(id)?.addEventListener("change", updateSchedulePreviewBar);
  });
  $("showtimeSearchInput").addEventListener("input", renderShowtimesTable);
  $("showtimeCinemaFilter").addEventListener("change", renderShowtimesTable);
  $("showtimeStatusFilter").addEventListener("change", renderShowtimesTable);
  $("inspectorRefreshBtn").addEventListener("click", () => {
    if (state.selectedShowtimeId) inspectShowtimeSeats(state.selectedShowtimeId);
  });

  $("createShowtimeForm").addEventListener("submit", async (e) => {
    e.preventDefault();
    const fd = new FormData(e.target);
    const localDt = fd.get("start_time");
    const body = {
      movie_id: fd.get("movie_id"),
      auditorium_id: fd.get("auditorium_id"),
      start_time: new Date(localDt).toISOString(),
      base_price: Number(fd.get("base_price")),
      vip_surcharge: Number(fd.get("vip_surcharge")),
    };
    try {
      await apiFetch("/api/v1/admin/showtimes", { method: "POST", body: JSON.stringify(body) });
      showToast("Showtime published & seats generated!");
      await loadShowtimes();
    } catch (err) {
      showToast(err.message, "error");
    }
  });

  // Module 4 Listeners
  $("orderSearchInput").addEventListener("input", renderOrdersTable);
  $("orderCinemaFilter").addEventListener("change", renderOrdersTable);
  $("orderStatusFilter").addEventListener("change", () => loadOrders(false));
  $("refreshOrdersBtn").addEventListener("click", () => loadOrders(true));
  $("closeSeatModal")?.addEventListener("click", () => $("seatModal").classList.add("hidden"));

  updateHallPreviewGrid();
  verifySessionAndLoad();
});
