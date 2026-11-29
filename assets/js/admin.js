// Panel de gestión: autenticación con Supabase Auth, recepción de solicitudes y estados.
// Los permisos reales los imponen las políticas RLS y public.is_admin() en la base de datos.
(() => {
  const $ = s => document.querySelector(s);
  const cfg = window.JG_SUPABASE;
  const loginSection = $('#login-section'), dashboard = $('#dashboard'), notice = $('#admin-notice');
  const loginForm = $('#login-form'), loginButton = $('#login-button'), loginNote = $('#login-note');
  const logoutButton = $('#logout'), sw = $('#availability-switch');
  const DEFAULT_NOTE = 'Acceso exclusivo para el administrador.';

  let db = null, channel = null, accepting = null, activeUserId = null, refreshTimer = null, loadSeq = 0;

  function showNotice(text) { notice.textContent = text; notice.hidden = !text; }
  let toastTimer;
  function toast(text) { const t = $('.toast'); t.textContent = text; t.classList.add('show'); clearTimeout(toastTimer); toastTimer = setTimeout(() => t.classList.remove('show'), 2200); }

  if (!cfg || !window.supabase || typeof window.supabase.createClient !== 'function') {
    showNotice('No se pudo cargar la conexión con el servicio. Revisa tu conexión a internet y recarga la página.');
    return;
  }
  db = window.supabase.createClient(cfg.url, cfg.publishableKey);

  // ---------- Vistas ----------
  function showLogin(message) {
    stopLive();
    activeUserId = null;
    dashboard.hidden = true; logoutButton.hidden = true; loginSection.hidden = false;
    loginNote.textContent = message || DEFAULT_NOTE;
    setLoginBusy(false);
  }
  function showDashboard() {
    loginSection.hidden = true; dashboard.hidden = false; logoutButton.hidden = false;
    loginForm.reset();
  }
  function setLoginBusy(busy) {
    loginButton.disabled = busy; $('#email').readOnly = busy; $('#password').readOnly = busy;
    loginButton.textContent = busy ? 'Iniciando sesión…' : 'Iniciar sesión';
  }

  // ---------- Autenticación ----------
  async function handleSession(session) {
    if (!session) { if (loginSection.hidden) showLogin(); return; }
    if (session.user.id === activeUserId) return; // misma sesión (p. ej. renovación del token)
    const { data: isAdmin, error } = await db.rpc('is_admin');
    if (error) {
      await db.auth.signOut();
      showLogin('No se pudo verificar el acceso.');
      showNotice(/is_admin|function/i.test(error.message || '')
        ? 'Falta aplicar la configuración de seguridad en Supabase (supabase/01-seguridad-solicitudes.sql).'
        : 'No se pudo verificar el acceso. Inténtalo de nuevo.');
      return;
    }
    if (isAdmin !== true) {
      await db.auth.signOut();
      showLogin('Esta cuenta no tiene acceso al panel.');
      return;
    }
    showNotice('');
    activeUserId = session.user.id;
    showDashboard();
    startLive();
  }

  loginForm.addEventListener('submit', async e => {
    e.preventDefault();
    const email = $('#email').value.trim(), password = $('#password').value;
    if (!email || !password) { loginNote.textContent = 'Escribe tu correo y tu contraseña.'; return; }
    setLoginBusy(true);
    loginNote.textContent = 'Verificando…';
    const { error } = await db.auth.signInWithPassword({ email, password });
    if (error) {
      setLoginBusy(false);
      $('#password').value = '';
      loginNote.textContent = /invalid login credentials/i.test(error.message) ? 'Correo o contraseña incorrectos.'
        : /email not confirmed/i.test(error.message) ? 'El correo de esta cuenta aún no está confirmado.'
        : 'No se pudo iniciar sesión. Revisa tu conexión e inténtalo de nuevo.';
    }
    // Si hay éxito, onAuthStateChange muestra el panel.
  });

  logoutButton.addEventListener('click', async () => {
    logoutButton.disabled = true;
    await db.auth.signOut();
    logoutButton.disabled = false;
    showLogin('Sesión cerrada.');
  });

  db.auth.onAuthStateChange((event, session) => {
    // Se difiere para no llamar a Supabase dentro del propio callback de Auth.
    setTimeout(() => handleSession(session), 0);
  });

  // ---------- Recepción de solicitudes ----------
  function renderAvailability(value) {
    accepting = value;
    sw.setAttribute('aria-checked', String(value === true));
    sw.disabled = value === null;
    $('#availability-label').textContent = value === null ? 'Sin conexión' : value ? 'Abierta' : 'Cerrada';
    $('#availability-note').textContent = value === null ? 'No se pudo consultar el estado.'
      : value ? 'Recibiendo solicitudes. El público puede enviar su selección.'
      : 'Recepción cerrada. El público solo puede consultar el repertorio.';
  }
  async function loadAvailability() {
    const { data, error } = await db.from('settings').select('accepting_requests').eq('id', 1).maybeSingle();
    renderAvailability(error || !data ? null : data.accepting_requests === true);
  }
  sw.addEventListener('click', async () => {
    if (accepting === null) return;
    const next = !accepting;
    sw.disabled = true;
    $('#availability-label').textContent = 'Guardando…';
    const { data, error } = await db.from('settings').update({ accepting_requests: next }).eq('id', 1).select('accepting_requests');
    if (error || !data || !data.length) {
      renderAvailability(accepting);
      toast('No se pudo cambiar la recepción');
      await loadAvailability();
      return;
    }
    renderAvailability(data[0].accepting_requests === true);
    toast(next ? 'Recepción abierta' : 'Recepción cerrada');
  });

  // ---------- Solicitudes ----------
  const timeFmt = new Intl.DateTimeFormat('es', { hour: '2-digit', minute: '2-digit' });
  const dateTimeFmt = new Intl.DateTimeFormat('es', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' });
  function formatTime(iso) {
    const d = new Date(iso);
    return d.toDateString() === new Date().toDateString() ? timeFmt.format(d) : dateTimeFmt.format(d);
  }
  function countLabel(n) { return n === 1 ? '1 solicitud' : n + ' solicitudes'; }

  function requestCard(req) {
    const article = document.createElement('article');
    article.className = 'request-card';
    const top = document.createElement('div'); top.className = 'request-top';
    const name = document.createElement('h3'); name.textContent = req.customer_name;
    const time = document.createElement('span'); time.textContent = formatTime(req.created_at);
    top.append(name, time);
    const list = document.createElement('ul'); list.className = 'request-songs';
    (Array.isArray(req.songs) ? req.songs : []).forEach(s => {
      const li = document.createElement('li');
      const title = document.createElement('strong'); title.textContent = s && s.title ? s.title : 'Canción sin título';
      const artist = document.createElement('span'); artist.textContent = s && s.artist ? s.artist : '';
      li.append(title, artist); list.append(li);
    });
    article.append(top, list);
    if (req.status === 'pending') {
      const btn = document.createElement('button');
      btn.type = 'button'; btn.className = 'button attended-button'; btn.textContent = 'Marcar como atendida';
      btn.setAttribute('aria-label', 'Marcar como atendida la solicitud de ' + req.customer_name);
      btn.addEventListener('click', () => markAttended(req.id, btn));
      article.append(btn);
    } else {
      const label = document.createElement('p'); label.className = 'muted request-done-label'; label.textContent = 'Atendida';
      article.append(label);
    }
    return article;
  }

  async function loadRequests() {
    const seq = ++loadSeq;
    const [pending, done] = await Promise.all([
      db.from('requests').select('id,created_at,customer_name,songs,status').eq('status', 'pending').order('created_at', { ascending: true }),
      db.from('requests').select('id,created_at,customer_name,songs,status').eq('status', 'attended').order('created_at', { ascending: false }).limit(50)
    ]);
    if (seq !== loadSeq || dashboard.hidden) return; // llegó una respuesta más reciente o se cerró la sesión
    if (pending.error || done.error) { showNotice('No se pudieron cargar las solicitudes. Se reintentará automáticamente.'); return; }
    showNotice('');
    $('#pending-list').replaceChildren(...pending.data.map(requestCard));
    $('#done-list').replaceChildren(...done.data.map(requestCard));
    $('#pending-empty').hidden = pending.data.length > 0;
    $('#done-empty').hidden = done.data.length > 0;
    $('#pending-count').textContent = countLabel(pending.data.length);
    $('#done-count').textContent = done.data.length >= 50 ? 'Últimas 50' : countLabel(done.data.length);
  }

  async function markAttended(id, btn) {
    btn.disabled = true; btn.textContent = 'Guardando…';
    const { data, error } = await db.from('requests').update({ status: 'attended' }).eq('id', id).eq('status', 'pending').select('id');
    if (error) { btn.disabled = false; btn.textContent = 'Marcar como atendida'; toast('No se pudo actualizar la solicitud'); return; }
    if (data && data.length) toast('Solicitud atendida');
    await loadRequests();
  }

  // ---------- Actualización automática ----------
  function startLive() {
    stopLive();
    loadAvailability();
    loadRequests();
    channel = db.channel('jg-admin')
      .on('postgres_changes', { event: '*', schema: 'public', table: 'requests' }, () => loadRequests())
      .on('postgres_changes', { event: 'UPDATE', schema: 'public', table: 'settings', filter: 'id=eq.1' }, p => {
        if (p.new && typeof p.new.accepting_requests === 'boolean') renderAvailability(p.new.accepting_requests);
      })
      .subscribe(status => { if (status === 'SUBSCRIBED') { loadRequests(); loadAvailability(); } });
    // Respaldo por si se pierde la conexión en tiempo real.
    refreshTimer = setInterval(() => { if (document.visibilityState === 'visible') { loadRequests(); loadAvailability(); } }, 30000);
  }
  function stopLive() {
    if (channel) { db.removeChannel(channel); channel = null; }
    clearInterval(refreshTimer); refreshTimer = null;
  }
  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'visible' && !dashboard.hidden) { loadRequests(); loadAvailability(); }
  });
})();
