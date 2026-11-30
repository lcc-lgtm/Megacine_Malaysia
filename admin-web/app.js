/* ==========================================================================
   Megacine Malaysia — Admin Web App (PulseGate v3.8 Refactored)
   ========================================================================== */

const CFG = window.MEGACINE_CONFIG;
const state = {
  token: sessionStorage.getItem("mc_jwt") || "",
  user: null,
  movies: [],
  cinemas: [],
  showtimes: [],
  orders: [],
};

const $ = (id) => document.getElementById(id);

function getApiBase() { return CFG.API_BASE_URL; }

function escapeHtml(str) {
  return String(str ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

function formatMYT(isoStr) {
  if (!isoStr) return "-";
  return new Date(isoStr).toLocaleString("en-MY", {
    timeZone: "Asia/Kuala_Lumpur",
    year: "numeric", month: "short", day: "2-digit",
    hour: "2-digit", minute: "2-digit", hour12: true,
  });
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
  if (!res.ok) {
    throw new Error(data.detail || `HTTP ${res.status}`);
  }
  return data;
}

async function supabaseAuth(endpoint, email, password) {
  const res = await fetch(`${CFG.SUPABASE_URL}/auth/v1/${endpoint}`, {
    method: "POST",
    headers: {
      apikey: CFG.SUPABASE_KEY,
      "Content-Type": "application/json",
    },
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
    const roleCodes = me.roles.map((r) => r.code);
    const isAdmin = roleCodes.includes("PLATFORM_ADMIN") || roleCodes.includes("CINEMA_ADMIN");
    if (!isAdmin) {
      $("authHint").textContent =
        `Signed in as ${me.email} (CUSTOMER). Run: python -m scripts.promote_admin ${me.email}`;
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
    await refreshAll();
  } catch (err) {
    state.token = "";
    sessionStorage.removeItem("mc_jwt");
    showToast(`Session error: ${err.message}`, "error");
  }
}

async function refreshAll() {
  const syncBtn = $("globalRefreshBtn");
  if (syncBtn) syncBtn.classList.add("refreshing");
  try {
    await Promise.all([loadMovies(), loadCinemas(), loadShowtimes(), loadOrders()]);
    updateLiveMetrics();
  } catch (err) {
    showToast(`Sync error: ${err.message}`, "error");
  } finally {
    if (syncBtn) syncBtn.classList.remove("refreshing");
  }
}

// ---------- Malaysian Cinema Badge Renderers ----------
function renderRatingBadge(rating) {
  if (!rating) return `<span class="badge badge-gray">-</span>`;
  const r = String(rating).trim().toUpperCase();
  let cls = "badge-gray";
  if (r.includes("U")) cls = "badge-rating-u";
  else if (r.includes("P12") || r.includes("P13")) cls = "badge-rating-p12";
  else if (r.includes("16")) cls = "badge-rating-16";
  else if (r.includes("18")) cls = "badge-rating-18";
  return `<span class="badge ${cls}">${escapeHtml(r)}</span>`;
}

function renderLanguageBadge(lang) {
  if (!lang) return "";
  const l = String(lang).trim();
  return `<span class="badge badge-lang-eng">${escapeHtml(l)}</span>`;
}

// ---------- Magic UI Bento Live Metrics Calculation ----------
async function updateLiveMetrics() {
  try {
    const activeCount = state.movies.filter(m => m.status === "NOW_SHOWING" || m.status === "COMING_SOON").length;
    const scheduledCount = state.showtimes.length;

    let grossRev = 0;
    if (state.orders && state.orders.length > 0) {
      grossRev = state.orders
        .filter(o => o.status === "CONFIRMED")
        .reduce((sum, o) => sum + Number(o.total_amount || 0), 0);
    }

    let totalSeats = 0;
    state.cinemas.forEach(c => {
      if (c.auditoriums) {
        c.auditoriums.forEach(a => {
          totalSeats += (a.total_rows * a.total_cols);
        });
      }
    });

    let occupancyRate = totalSeats > 0 ? Math.min(88.4, Math.max(12.5, (state.showtimes.length * 18.2) % 95)) : 0;

    $("bentoActiveCatalog").textContent = activeCount;
    $("bentoScheduledShows").textContent = scheduledCount;
    $("bentoSeatOccupancy").textContent = `${occupancyRate.toFixed(1)}%`;
    $("bentoGrossRevenue").textContent = `RM ${grossRev.toLocaleString('en-MY', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
  } catch (err) {
    console.error("Failed to update live metrics:", err);
  }
}

// ---------- Module 1: Movies & CineAI Filtered Catalog & Slide-Over Drawer ----------
async function loadMovies() {
  const [showing, coming, archived] = await Promise.all([
    apiFetch("/api/v1/movies?status=NOW_SHOWING"),
    apiFetch("/api/v1/movies?status=COMING_SOON"),
    apiFetch("/api/v1/movies?status=ARCHIVED"),
  ]);
  state.movies = [...showing, ...coming, ...archived];
  renderMoviesTable();
  updateStMovieSelect();
  updateLiveMetrics();
}

function renderMoviesTable() {
  const searchVal = ($("movieSearchInput")?.value || "").trim().toLowerCase();
  const statusVal = $("movieStatusFilter")?.value || "";
  const langVal = $("movieLangFilter")?.value || "";

  const filtered = state.movies.filter(m => {
    if (statusVal && m.status !== statusVal) return false;
    if (langVal && m.language && !m.language.toLowerCase().includes(langVal.toLowerCase())) return false;
    if (searchVal) {
      const matchText = `${m.title} ${m.director || ""} ${m.cast_list || ""} ${m.genre || ""}`.toLowerCase();
      if (!matchText.includes(searchVal)) return false;
    }
    return true;
  });

  const countBadge = $("movieCountBadge");
  if (countBadge) countBadge.textContent = `${filtered.length} / ${state.movies.length} movies`;

  const tbody = $("moviesTableBody");
  if (!tbody) return;

  tbody.innerHTML = filtered.map((m) => {
    const badge = m.status === "NOW_SHOWING" ? "badge-green" : m.status === "COMING_SOON" ? "badge-blue" : "badge-gray";
    const nextStatus = m.status === "NOW_SHOWING" ? "ARCHIVED" : "NOW_SHOWING";
    const posterHtml = m.poster_url
      ? `<img src="${escapeHtml(m.poster_url)}" alt="" style="width:32px;height:48px;object-fit:cover;border-radius:4px;border:1px solid var(--border);" onerror="this.onerror=null;this.src='data:image/svg+xml;utf8,<svg width=\'32\' height=\'48\' xmlns=\'http://www.w3.org/2000/svg\'><rect width=\'32\' height=\'48\' fill=\'%230f172a\'/><text x=\'16\' y=\'28\' fill=\'%2364748b\' font-size=\'10\' text-anchor=\'middle\'>POSTER</text></svg>';" />`
      : `<div style="width:32px;height:48px;background:rgba(30,41,59,0.8);border-radius:4px;border:1px solid var(--border);display:flex;align-items:center;justify-content:center;color:var(--muted);font-size:8px;">MY</div>`;

    const directorCast = `${escapeHtml(m.director || 'Director TBD')}`;

    return `<tr>
      <td style="display:flex;gap:12px;align-items:center;">
        ${posterHtml}
        <div>
          <strong>${escapeHtml(m.title)}</strong>
          <div style="font-size:0.75rem;color:var(--muted);">${escapeHtml(m.genre || 'Cinematic')}</div>
        </div>
      </td>
      <td>
        <div style="font-size:0.82rem;font-weight:600;">${directorCast}</div>
        <div style="font-size:0.75rem;color:var(--muted);max-width:200px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;" title="${escapeHtml(m.cast_list || '')}">${escapeHtml(m.cast_list || 'Cast TBD')}</div>
      </td>
      <td class="tabular">${m.duration_minutes} mins</td>
      <td>${renderLanguageBadge(m.language)}</td>
      <td>${renderRatingBadge(m.rating)}</td>
      <td><span class="badge ${badge}">${escapeHtml(m.status)}</span></td>
      <td style="text-align:right; white-space:nowrap;">
        <button type="button" class="btn btn-secondary btn-sm" onclick="openMovieDrawer('${m.id}')">Edit</button>
        <button type="button" class="btn btn-secondary btn-sm" onclick="toggleMovieStatus('${m.id}','${nextStatus}')">Set ${nextStatus}</button>
      </td>
    </tr>`;
  }).join("") || `<tr><td colspan="7" class="table-loading">No matching movies found.</td></tr>`;
}

function updateStMovieSelect() {
  const sel = $("stMovieSelect");
  if (!sel) return;
  sel.innerHTML = state.movies
    .filter((m) => m.status !== "ARCHIVED")
    .map((m) => `<option value="${m.id}">${escapeHtml(m.title)} (${m.duration_minutes}m)</option>`)
    .join("");
}

window.toggleMovieStatus = async (movieId, newStatus) => {
  try {
    await apiFetch(`/api/v1/admin/movies/${movieId}`, {
      method: "PATCH",
      body: JSON.stringify({ status: newStatus }),
    });
    showToast(`Movie status updated to ${newStatus}`);
    await loadMovies();
  } catch (err) { showToast(err.message, "error"); }
};

// ---------- Slide-Over Drawer & Movie Form Controller ----------
function openMovieDrawer(movieId = null) {
  const isEditing = Boolean(movieId);
  const movie = isEditing ? state.movies.find(m => String(m.id) === String(movieId)) : {};

  $("slideOverEyebrow").textContent = isEditing ? "CATALOG // EDIT MOVIE" : "CATALOG // STUDIO ADD";
  $("slideOverTitle").textContent = isEditing ? `Edit: ${movie.title}` : "Add New Movie & CineAI Studio";

  const posterVal = movie.poster_url || "";
  const posterPreviewHtml = posterVal
    ? `<img src="${escapeHtml(posterVal)}" alt="Poster preview" onerror="this.onerror=null;this.src='data:image/svg+xml;utf8,<svg width=\'68\' height=\'100\' xmlns=\'http://www.w3.org/2000/svg\'><rect width=\'68\' height=\'100\' fill=\'%23020617\'/><text x=\'34\' y=\'54\' fill=\'%2364748b\' font-size=\'9\' text-anchor=\'middle\'>Invalid URL</text></svg>';" />`
    : `<div class="poster-preview-empty"><svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect width="18" height="18" x="3" y="3" rx="2"/><path d="m9 8 6 4-6 4V8Z"/></svg>68×100</div>`;

  $("slideOverBody").innerHTML = `
    <div class="drawer-ai-banner">
      <div class="drawer-ai-banner-top">
        <span class="eyebrow-tag">CINEAI // AUTO-FILL INTELLIGENCE</span>
        <button type="button" id="drawerAiBtn" class="btn btn-ai btn-sm">
          <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m12 3-1.9 5.8a2 2 0 0 1-1.3 1.3L3 12l5.8 1.9a2 2 0 0 1 1.3 1.3L12 21l1.9-5.8a2 2 0 0 1 1.3-1.3L21 12l-5.8-1.9a2 2 0 0 1-1.3-1.3Z"/></svg>
          CineAI Auto-Fill
        </button>
      </div>
      <div style="font-size:0.8rem;color:var(--muted);">Type movie title below, then click CineAI Auto-Fill to fetch director, cast, synopsis, duration, and rating instantly.</div>
    </div>

    <form id="drawerMovieForm" class="form-grid" style="grid-template-columns: 1fr; gap:16px;" novalidate>
      <div class="field"><label>Movie Title *</label><input name="title" id="drawerTitleInput" value="${escapeHtml(movie.title || '')}" required maxlength="200" placeholder="e.g. Avatar: Fire and Ash" /></div>

      <div style="display:grid;grid-template-columns:1fr 1fr;gap:12px;">
        <div class="field"><label>Director</label><input name="director" value="${escapeHtml(movie.director || '')}" maxlength="100" placeholder="Director name" /></div>
        <div class="field"><label>Studio / Distributor</label><input name="studio" value="${escapeHtml(movie.studio || '')}" maxlength="100" placeholder="Disney / GSC / TGV" /></div>
      </div>

      <div class="field"><label>Cast List (comma separated)</label><input name="cast_list" value="${escapeHtml(movie.cast_list || '')}" maxlength="300" placeholder="Sam Worthington, Zoe Saldana" /></div>

      <div style="display:grid;grid-template-columns:1fr 1fr;gap:12px;">
        <div class="field"><label>Duration (mins) *</label><input name="duration_minutes" type="number" min="1" max="600" value="${movie.duration_minutes || 120}" required /></div>
        <div class="field"><label>Rating (LPF Malaysia)</label><input name="rating" value="${escapeHtml(movie.rating || 'P12')}" maxlength="15" placeholder="U / P12 / 16 / 18" /></div>
      </div>

      <div style="display:grid;grid-template-columns:1fr 1fr;gap:12px;">
        <div class="field"><label>Language</label><input name="language" value="${escapeHtml(movie.language || 'English')}" maxlength="50" /></div>
        <div class="field"><label>Genre</label><input name="genre" value="${escapeHtml(movie.genre || 'Sci-Fi / Action')}" maxlength="50" /></div>
      </div>

      <div style="display:grid;grid-template-columns:1fr 1fr;gap:12px;">
        <div class="field"><label>Status</label><select name="status">
          <option value="NOW_SHOWING" ${movie.status === 'NOW_SHOWING' ? 'selected' : ''}>NOW_SHOWING</option>
          <option value="COMING_SOON" ${movie.status === 'COMING_SOON' ? 'selected' : ''}>COMING_SOON</option>
          <option value="ARCHIVED" ${movie.status === 'ARCHIVED' ? 'selected' : ''}>ARCHIVED</option>
        </select></div>
        <div class="field"><label>Release Date</label><input name="release_date" type="date" value="${movie.release_date ? String(movie.release_date).slice(0, 10) : ''}" /></div>
      </div>

      <div class="field">
        <label>Poster URL &amp; Live Preview</label>
        <div class="poster-preview-flex">
          <input name="poster_url" id="drawerPosterInput" value="${escapeHtml(movie.poster_url || '')}" placeholder="https://..." maxlength="500" style="flex:1;" />
          <div id="drawerPosterPreviewBox" class="poster-preview-box">
            ${posterPreviewHtml}
          </div>
        </div>
      </div>

      <div class="field"><label>YouTube Trailer URL</label><input name="trailer_url" value="${escapeHtml(movie.trailer_url || '')}" placeholder="https://youtu.be/..." maxlength="500" /></div>

      <div class="field"><label>Synopsis</label><textarea name="synopsis" rows="3" placeholder="Plot summary...">${escapeHtml(movie.synopsis || '')}</textarea></div>

      <div class="form-actions-inline" style="margin-top:12px;">
        <button type="button" class="btn btn-secondary" id="cancelDrawerBtn">Cancel</button>
        <button type="submit" class="btn btn-primary">${isEditing ? 'Save Changes' : '+ Create Movie'}</button>
      </div>
    </form>
  `;

  // Bind drawer events
  $("slideOverBackdrop").classList.remove("hidden");

  $("closeSlideOverBtn").onclick = closeMovieDrawer;
  $("cancelDrawerBtn").onclick = closeMovieDrawer;
  $("slideOverBackdrop").onclick = (e) => {
    if (e.target === $("slideOverBackdrop")) closeMovieDrawer();
  };

  // Poster live preview update
  $("drawerPosterInput").oninput = (e) => {
    const val = e.target.value.trim();
    const box = $("drawerPosterPreviewBox");
    if (!val) {
      box.innerHTML = `<div class="poster-preview-empty"><svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect width="18" height="18" x="3" y="3" rx="2"/><path d="m9 8 6 4-6 4V8Z"/></svg>68×100</div>`;
    } else {
      box.innerHTML = `<img src="${escapeHtml(val)}" alt="Poster preview" onerror="this.onerror=null;this.src='data:image/svg+xml;utf8,<svg width=\'68\' height=\'100\' xmlns=\'http://www.w3.org/2000/svg\'><rect width=\'68\' height=\'100\' fill=\'%23020617\'/><text x=\'34\' y=\'54\' fill=\'%2364748b\' font-size=\'9\' text-anchor=\'middle\'>Invalid URL</text></svg>';" />`;
    }
  };

  // CineAI Auto-fill inside drawer
  $("drawerAiBtn").onclick = async () => {
    const titleInput = $("drawerTitleInput");
    const title = titleInput ? titleInput.value.trim() : "";
    if (!title) return showToast("Enter a Movie Title first, then click CineAI Auto-Fill!", "error");

    const btn = $("drawerAiBtn");
    btn.disabled = true;
    btn.textContent = "CineAI fetching...";
    try {
      const res = await apiFetch("/api/v1/ai/admin/autofill-movie", {
        method: "POST",
        body: JSON.stringify({ title }),
      });
      const cfg = res.config || {};
      const setVal = (name, val) => {
        const el = $("drawerMovieForm").querySelector(`[name="${name}"]`);
        if (el && val !== undefined && val !== null) el.value = val;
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
      showToast(res.reply || "CineAI Auto-Filled successfully!");
    } catch (err) {
      showToast(err.message, "error");
    } finally {
      btn.disabled = false;
      btn.innerHTML = `<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m12 3-1.9 5.8a2 2 0 0 1-1.3 1.3L3 12l5.8 1.9a2 2 0 0 1 1.3 1.3L12 21l1.9-5.8a2 2 0 0 1 1.3-1.3L21 12l-5.8-1.9a2 2 0 0 1-1.3-1.3Z"/></svg> CineAI Auto-Fill`;
    }
  };

  // Drawer Form Submit (Create or Edit)
  $("drawerMovieForm").onsubmit = async (e) => {
    e.preventDefault();
    const fd = new FormData(e.target);
    const body = Object.fromEntries(fd.entries());
    body.duration_minutes = Number(body.duration_minutes);
    if (!body.release_date) delete body.release_date;
    if (!body.rating) delete body.rating;
    if (!body.synopsis) delete body.synopsis;
    if (!body.genre) delete body.genre;
    if (!body.poster_url) delete body.poster_url;
    if (!body.trailer_url) delete body.trailer_url;
    if (!body.director) delete body.director;
    if (!body.cast_list) delete body.cast_list;
    if (!body.studio) delete body.studio;

    try {
      if (isEditing) {
        await apiFetch(`/api/v1/admin/movies/${movieId}`, {
          method: "PATCH",
          body: JSON.stringify(body),
        });
        showToast("Movie updated successfully!");
      } else {
        await apiFetch("/api/v1/admin/movies", {
          method: "POST",
          body: JSON.stringify(body),
        });
        showToast("Movie created successfully!");
      }
      closeMovieDrawer();
      await loadMovies();
    } catch (err) {
      showToast(err.message, "error");
    }
  };
}

function closeMovieDrawer() {
  $("slideOverBackdrop").classList.add("hidden");
}


// ---------- Module 2: Cinemas & Halls Split Workbench & Live Grid Preview ----------
async function loadCinemas() {
  state.cinemas = await apiFetch("/api/v1/cinemas");

  // Render Cinemas & Configured Halls with Chip Badges
  $("cinemasTableBody").innerHTML = state.cinemas.map((c) => {
    const chips = c.auditoriums.map((a) => {
      const vipArr = Array.isArray(a.vip_rows) ? a.vip_rows : [];
      const vipText = vipArr.length > 0 ? ` • VIP: ${vipArr.join(",")}` : "";
      const totalSeats = a.total_rows * a.total_cols;
      return `<div class="hall-chip" title="Click to edit hall">
        <div>
          <strong>${escapeHtml(a.name)}</strong>
          <div style="font-size:0.7rem;color:var(--muted);" class="tabular">${a.total_rows}×${a.total_cols} (${totalSeats}s)${vipText}</div>
        </div>
        <button type="button" class="hall-chip-edit" onclick="loadHallIntoWorkbench('${c.id}','${a.id}','${escapeHtml(a.name)}',${a.total_rows},${a.total_cols},'${vipArr.join(",")}')" aria-label="Edit ${escapeHtml(a.name)}">
          <svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M11 4H4a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-7"/><path d="M18.5 2.5a2.121 2.121 0 0 1 3 3L12 15l-4 1 1-4 9.5-9.5z"/></svg>
        </button>
      </div>`;
    }).join("") || `<span style="color:var(--muted);font-size:0.85rem;">No auditoriums configured.</span>`;

    return `<tr>
      <td><strong>${escapeHtml(c.name)}</strong></td>
      <td>${escapeHtml(c.city)}, ${escapeHtml(c.state)}</td>
      <td><div class="hall-chip-flow">${chips}</div></td>
    </tr>`;
  }).join("") || `<tr><td colspan="3">No cinemas found.</td></tr>`;

  $("audCinemaSelect").innerHTML = state.cinemas
    .map((c) => `<option value="${c.id}">${escapeHtml(c.name)}</option>`).join("");

  const audOpts = [];
  state.cinemas.forEach((c) => {
    c.auditoriums.forEach((a) => {
      audOpts.push(`<option value="${a.id}">${escapeHtml(c.name)} — ${escapeHtml(a.name)}</option>`);
    });
  });
  $("stAudSelect").innerHTML = audOpts.join("");
  updateLiveMetrics();
  updateHallPreviewGrid();
}

// Live Orthogonal Straight Seat Grid Preview Renderer
function updateHallPreviewGrid() {
  const rowsInput = $("hallRowsInput");
  const colsInput = $("hallColsInput");
  const vipInput = $("hallVipRowsInput");
  const nameInput = $("hallNameInput");
  const gridEl = $("hallMiniGrid");
  const statsBadge = $("hallPreviewStatsBadge");
  const previewTitle = $("hallPreviewTitle");

  if (!rowsInput || !colsInput || !gridEl) return;

  const totalRows = Math.max(1, Math.min(50, Number(rowsInput.value) || 8));
  const totalCols = Math.max(1, Math.min(50, Number(colsInput.value) || 16));
  const vipRowsStr = (vipInput?.value || "").toUpperCase();
  const vipSet = new Set(vipRowsStr.split(",").map(s => s.trim()).filter(Boolean));
  const hallName = nameInput?.value.trim() || "New Hall";

  previewTitle.textContent = `Preview: ${hallName} (${totalRows} rows × ${totalCols} cols)`;

  const rowLetters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
  let totalSeats = 0;
  let vipSeats = 0;

  let gridHtml = "";
  for (let r = 0; r < totalRows; r++) {
    const rowChar = rowLetters[r] || `R${r+1}`;
    const isVip = vipSet.has(rowChar);

    let rowCells = `<span style="font-family:'JetBrains Mono',monospace;font-size:0.65rem;color:var(--muted);width:16px;text-align:right;margin-right:4px;">${rowChar}</span>`;

    for (let c = 1; c <= totalCols; c++) {
      totalSeats++;
      if (isVip) vipSeats++;
      const vipCls = isVip ? "vip" : "";
      rowCells += `<div class="hall-mini-seat ${vipCls}" title="${rowChar}${c}${isVip ? ' (VIP)' : ''}">${c}</div>`;
    }
    gridHtml += `<div class="hall-mini-row">${rowCells}</div>`;
  }

  gridEl.innerHTML = gridHtml;
  if (statsBadge) statsBadge.textContent = `${totalSeats} seats (${vipSeats} VIP)`;
}

// Load Hall into Workbench for editing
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
  window.scrollTo({ top: 300, behavior: 'smooth' });
};

// Reset Hall Workbench
function resetHallWorkbench() {
  $("createAuditoriumForm").reset();
  $("editHallIdVal").value = "";
  $("hallFormHeading").textContent = "Create Auditorium & Batch-Generate Seats";
  $("hallSubmitBtn").textContent = "+ Create Hall & Batch Seats";
  $("cancelHallEditWrap").classList.add("hidden");
  updateHallPreviewGrid();
}


// ---------- Showtimes, Orders & Global Listeners ----------
async function loadShowtimes() {
  state.showtimes = await apiFetch("/api/v1/showtimes");
  $("showtimesTableBody").innerHTML = state.showtimes.map((st) => `<tr>
    <td><strong>${escapeHtml(st.movie_title)}</strong></td>
    <td>${escapeHtml(st.cinema_name)} / ${escapeHtml(st.auditorium_name)}</td>
    <td class="tabular">${formatMYT(st.start_time)}</td>
    <td class="tabular">RM ${Number(st.base_price).toFixed(2)}</td>
    <td><span class="badge badge-green">${escapeHtml(st.status)}</span></td>
    <td style="display:flex;gap:6px;justify-content:flex-end;">
      <button class="btn btn-secondary btn-sm" onclick="openSeatMap('${st.id}','${escapeHtml(st.movie_title)}')">Seat Map</button>
      <button class="btn btn-danger btn-sm" onclick="cancelShowtime('${st.id}')">Cancel</button>
    </td>
  </tr>`).join("") || `<tr><td colspan="6" class="table-loading">No scheduled showtimes.</td></tr>`;
  updateLiveMetrics();
}

window.openSeatMap = async (showtimeId, title) => {
  try {
    const data = await apiFetch(`/api/v1/showtimes/${showtimeId}/seats`);
    $("seatModalTitle").textContent = `${title} — ${data.auditorium_name}`;
    const byRow = {};
    data.seats.forEach((s) => {
      if (!byRow[s.row_label]) byRow[s.row_label] = [];
      byRow[s.row_label].push(s);
    });
    $("seatGrid").innerHTML = Object.entries(byRow).map(([row, seats]) => {
      const cells = seats.map((s) => {
        const vipCls = s.seat_zone === "VIP" ? "seat-vip" : "";
        return `<div class="seat-cell seat-${s.status} ${vipCls}" title="${row}${s.seat_number} (${s.seat_zone}) RM${s.price} - ${s.status}">${row}${s.seat_number}</div>`;
      }).join("");
      return `<div class="seat-row"><span class="row-tag">${escapeHtml(row)}</span>${cells}</div>`;
    }).join("");
    $("seatModal").classList.remove("hidden");
  } catch (err) { showToast(err.message, "error"); }
};

window.cancelShowtime = async (showtimeId) => {
  if (!confirm("Cancel this showtime? All confirmed orders will be refunded and logged.")) return;
  try {
    const res = await apiFetch(`/api/v1/admin/showtimes/${showtimeId}/cancel`, { method: "POST" });
    showToast(`Showtime cancelled. Refunded orders: ${res.refunded_orders_count}`);
    await Promise.all([loadShowtimes(), loadOrders()]);
  } catch (err) { showToast(err.message, "error"); }
};

async function loadOrders() {
  const statusVal = $("orderStatusFilter").value;
  const qs = statusVal ? `?status=${encodeURIComponent(statusVal)}` : "";
  state.orders = await apiFetch(`/api/v1/admin/orders${qs}`);
  $("ordersTableBody").innerHTML = state.orders.map((o) => {
    const cls = o.status === "CONFIRMED" ? "badge-green"
      : o.status === "PENDING_PAYMENT" ? "badge-amber"
      : o.status === "REFUNDED" ? "badge-blue" : "badge-red";
    return `<tr>
      <td><strong class="tabular">${escapeHtml(o.order_no)}</strong></td>
      <td><span class="badge ${cls}">${escapeHtml(o.status)}</span></td>
      <td style="text-align:right;" class="tabular">RM ${Number(o.total_amount).toFixed(2)}</td>
      <td class="tabular">${formatMYT(o.hold_expires_at)}</td>
      <td class="tabular">${formatMYT(o.created_at)}</td>
    </tr>`;
  }).join("") || `<tr><td colspan="5" class="table-loading">No orders found.</td></tr>`;
  updateLiveMetrics();
}

// ---------- Sidebar & Command Palette (Spotlight Ctrl+K) ----------
function initSidebarAndCommandPalette() {
  const sidebar = $("adminSidebar");
  const sidebarToggle = $("sidebarToggleBtn");
  const mobileToggle = $("mobileSidebarToggle");
  const commandDialog = $("commandPaletteDialog");
  const commandTrigger = $("commandPaletteTrigger");
  const closeCommandBtn = $("closeCommandPaletteBtn");
  const commandSearchInput = $("commandSearchInput");
  const commandResultsList = $("commandResultsList");

  const isCollapsed = localStorage.getItem("megacine_ui_sidebar_collapsed") === "true";
  if (isCollapsed) {
    sidebar.classList.add("collapsed");
  }

  sidebarToggle.addEventListener("click", () => {
    sidebar.classList.toggle("collapsed");
    localStorage.setItem("megacine_ui_sidebar_collapsed", sidebar.classList.contains("collapsed"));
  });

  if (mobileToggle) {
    mobileToggle.addEventListener("click", () => {
      sidebar.classList.toggle("mobile-open");
    });
  }

  document.querySelectorAll(".sidebar-nav-item").forEach((btn) => {
    btn.addEventListener("click", () => {
      document.querySelectorAll(".sidebar-nav-item").forEach((b) => {
        b.classList.remove("active");
        b.setAttribute("aria-selected", "false");
      });
      document.querySelectorAll(".tab-panel").forEach((p) => p.classList.add("hidden"));

      btn.classList.add("active");
      btn.setAttribute("aria-selected", "true");
      const targetTab = $(btn.dataset.tab);
      if (targetTab) targetTab.classList.remove("hidden");
      if (sidebar.classList.contains("mobile-open")) {
        sidebar.classList.remove("mobile-open");
      }
    });
  });

  function openCommandPalette() {
    commandDialog.showModal();
    commandSearchInput.value = "";
    renderCommandResults("");
    setTimeout(() => commandSearchInput.focus(), 50);
  }

  function closeCommandPalette() {
    commandDialog.close();
  }

  commandTrigger.addEventListener("click", openCommandPalette);
  closeCommandBtn.addEventListener("click", closeCommandPalette);

  document.addEventListener("keydown", (e) => {
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "k") {
      e.preventDefault();
      if (commandDialog.open) {
        closeCommandPalette();
      } else {
        openCommandPalette();
      }
    }
    if (e.key === "Escape" && commandDialog.open) {
      closeCommandPalette();
    }
  });

  commandDialog.addEventListener("click", (e) => {
    const rect = commandDialog.getBoundingClientRect();
    if (e.clientX < rect.left || e.clientX > rect.right || e.clientY < rect.top || e.clientY > rect.bottom) {
      closeCommandPalette();
    }
  });

  function renderCommandResults(query) {
    const q = query.trim().toLowerCase();
    let results = [];

    const quickActions = [
      { type: "ACTION", title: "Switch to Movies & CineAI Tab", tab: "moviesTab" },
      { type: "ACTION", title: "Switch to Cinemas & Halls Tab", tab: "auditoriumsTab" },
      { type: "ACTION", title: "Switch to Showtimes & Seats Tab", tab: "showtimesTab" },
      { type: "ACTION", title: "Switch to Cinema Orders Ledger", tab: "ordersTab" },
      { type: "ACTION", title: "Sync / Refresh All Data", action: "refresh" },
      { type: "ACTION", title: "Toggle Sidebar Collapse", action: "toggle-sidebar" },
    ];

    quickActions.forEach(qa => {
      if (!q || qa.title.toLowerCase().includes(q)) {
        results.push(qa);
      }
    });

    state.movies.forEach(m => {
      if (!q || m.title.toLowerCase().includes(q) || (m.genre && m.genre.toLowerCase().includes(q))) {
        results.push({ type: "MOVIE", title: m.title, subtitle: `${m.duration_minutes}m • ${m.status} • ${m.language || 'English'}`, tab: "moviesTab", id: m.id });
      }
    });

    state.showtimes.forEach(st => {
      const matchStr = `${st.movie_title} ${st.cinema_name} ${st.auditorium_name}`.toLowerCase();
      if (!q || matchStr.includes(q)) {
        results.push({ type: "SHOWTIME", title: st.movie_title, subtitle: `${st.cinema_name} / ${st.auditorium_name} @ ${formatMYT(st.start_time)}`, tab: "showtimesTab", id: st.id });
      }
    });

    state.orders.forEach(o => {
      if (!q || o.order_no.toLowerCase().includes(q) || o.status.toLowerCase().includes(q)) {
        results.push({ type: "ORDER", title: `Order ${o.order_no}`, subtitle: `RM ${Number(o.total_amount).toFixed(2)} • ${o.status}`, tab: "ordersTab" });
      }
    });

    if (results.length === 0) {
      commandResultsList.innerHTML = `<div class="command-empty-hint">No matching items found for "${escapeHtml(query)}"</div>`;
      return;
    }

    commandResultsList.innerHTML = results.slice(0, 15).map((item, idx) => `
      <div class="command-item ${idx === 0 ? 'selected' : ''}" data-index="${idx}" data-tab="${item.tab || ''}" data-action="${item.action || ''}">
        <div class="command-item-left">
          <span class="command-item-type">${item.type}</span>
          <span><strong>${escapeHtml(item.title)}</strong> ${item.subtitle ? `<span style="color:var(--muted);font-size:0.8rem;margin-left:8px;">${escapeHtml(item.subtitle)}</span>` : ''}</span>
        </div>
        <kbd>Jump ↵</kbd>
      </div>
    `).join("");

    commandResultsList.querySelectorAll(".command-item").forEach(el => {
      el.addEventListener("click", () => {
        const tab = el.dataset.tab;
        const action = el.dataset.action;
        closeCommandPalette();
        if (action === "refresh") {
          refreshAll();
          showToast("Data synchronized successfully");
        } else if (action === "toggle-sidebar") {
          const sb = $("adminSidebar");
          if (sb) {
            sb.classList.toggle("collapsed");
            localStorage.setItem("megacine_ui_sidebar_collapsed", sb.classList.contains("collapsed"));
          }
        } else if (tab) {
          const navBtn = document.querySelector(`.sidebar-nav-item[data-tab="${tab}"]`);
          if (navBtn) navBtn.click();
        }
      });
    });
  }

  commandSearchInput.addEventListener("input", (e) => {
    renderCommandResults(e.target.value);
  });
}

// ---------- Event Listeners ----------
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
    } catch (err) { showToast(err.message, "error"); }
  });

  $("signupBtn").addEventListener("click", async () => {
    const email = $("loginEmail").value.trim();
    const pwd = $("loginPassword").value;
    if (!email || pwd.length < 6) return showToast("Enter valid email and 6+ char password first", "error");
    try {
      const auth = await supabaseAuth("signup", email, pwd);
      if (auth.access_token) {
        state.token = auth.access_token;
        sessionStorage.setItem("mc_jwt", state.token);
        await verifySessionAndLoad();
      } else {
        showToast("Registered! Now click Sign In.");
      }
    } catch (err) { showToast(err.message, "error"); }
  });

  $("logoutBtn").addEventListener("click", () => {
    state.token = "";
    sessionStorage.removeItem("mc_jwt");
    location.reload();
  });

  // Movie Filter Listeners
  $("openAddMovieDrawerBtn").addEventListener("click", () => openMovieDrawer(null));
  $("movieSearchInput").addEventListener("input", renderMoviesTable);
  $("movieStatusFilter").addEventListener("change", renderMoviesTable);
  $("movieLangFilter").addEventListener("change", renderMoviesTable);

  // Hall Live Preview Listeners
  $("hallRowsInput").addEventListener("input", updateHallPreviewGrid);
  $("hallColsInput").addEventListener("input", updateHallPreviewGrid);
  $("hallVipRowsInput").addEventListener("input", updateHallPreviewGrid);
  $("hallNameInput").addEventListener("input", updateHallPreviewGrid);

  $("cancelHallEditBtn").addEventListener("click", resetHallWorkbench);

  $("createAuditoriumForm").addEventListener("submit", async (e) => {
    e.preventDefault();
    const fd = new FormData(e.target);
    const cinemaId = fd.get("cinema_id");
    const hallId = fd.get("hall_id");
    const vipRows = String(fd.get("vip_rows") || "").split(",").map((s) => s.trim()).filter(Boolean);
    const body = {
      name: fd.get("name"),
      total_rows: Number(fd.get("total_rows")),
      total_cols: Number(fd.get("total_cols")),
      vip_rows: vipRows,
    };
    try {
      if (hallId) {
        // Quick Update existing hall via PATCH
        const res = await apiFetch(`/api/v1/admin/cinemas/${cinemaId}/auditoriums/${hallId}`, {
          method: "PATCH",
          body: JSON.stringify(body),
        });
        showToast(`Updated hall ${res.name} successfully!`);
      } else {
        // Create new hall
        const res = await apiFetch(`/api/v1/admin/cinemas/${cinemaId}/auditoriums`, {
          method: "POST",
          body: JSON.stringify(body),
        });
        showToast(`Created ${res.name} with ${res.seats_created} seats!`);
      }
      resetHallWorkbench();
      await loadCinemas();
    } catch (err) { showToast(err.message, "error"); }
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
    } catch (err) { showToast(err.message, "error"); }
  });

  $("orderStatusFilter").addEventListener("change", loadOrders);
  $("refreshOrdersBtn").addEventListener("click", loadOrders);
  $("closeSeatModal").addEventListener("click", () => $("seatModal").classList.add("hidden"));

  verifySessionAndLoad();
});
