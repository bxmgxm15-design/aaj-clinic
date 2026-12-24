const FIREBASE_CONFIG = {
  apiKey: "AIzaSyAejC-nRtGLJwRxlr7lGMOiL6Zn8ux1MC0",
  authDomain: "yahyasapp-523e4.firebaseapp.com",
  projectId: "yahyasapp-523e4",
  storageBucket: "yahyasapp-523e4.firebasestorage.app",
  messagingSenderId: "423919613171",
  appId: "1:423919613171:web:4a02c9a24e3b52dddcb386",
  measurementId: "G-TD3Z2N2XW5"
};
const DESIGNER_WA = "963938666608";
const DELETE_PATIENT_PIN = "112255";

let db = null;
if (FIREBASE_CONFIG && window.firebase) {
  try { firebase.initializeApp(FIREBASE_CONFIG); db = firebase.firestore(); } catch {}
}

const K_DOCTORS = 'smilecare_doctors_v1';
const K_CODES   = 'smilecare_codes_v1';
const K_SESSION = 'smilecare_session_v1';
const K_DEVICE  = 'smilecare_device_id_v1';
const K_TX      = 'smilecare_tx_v1';
const K_PATS    = 'smilecare_patients_v1';
const K_APPTS   = 'smilecare_appts_v1';

const getLS = (k, d) => { try { const v = localStorage.getItem(k); return v ? JSON.parse(v) : d; } catch { return d; } };
const setLS = (k, v) => { try { localStorage.setItem(k, JSON.stringify(v)); } catch {} };

function getDeviceId() {
  let id = localStorage.getItem(K_DEVICE);
  if (!id) { id = 'AJ-' + Math.random().toString(36).slice(2, 8).toUpperCase(); localStorage.setItem(K_DEVICE, id); }
  return id;
}

const normPhone = (p) => String(p || '').replace(/[^\d]/g, '');

const RE_AR_TRIPLE_NAME = /^[\u0621-\u064A]+(?:\s+[\u0621-\u064A]+){2}$/;
const RE_SY_PHONE = /^09\d{8}$/;
const RE_NUMERIC_PASS = /^\d{6,}$/;
const cleanName = (s) => String(s || '').trim().replace(/\s+/g, ' ');

const BANNED_NAME_WORDS = new Set([
  'دكتور','الدكتور','طبيب','الطبيب','دكتورة','الدكتورة','طبيبة','مهندس','استاذ','أستاذ','الأستاذ','سيد','السيد','حاج','الحاج','شيخ','الشيخ','ابو','أبو','ام','أم',
  'تست','تيست','تجربة','تجريبي','مجهول','بدون','فلان','علان','اسم','الاسم','شخص','مريض','مدير','ادمن','أدمن','هنا','لا','نعم','كلا','صفر','واحد','رقم','مستخدم','حساب','وهمي','مزيف','تجريب','اختبار','غير','معروف','فارغ'
]);
const normArWord = (w) => String(w || '').replace(/[أإآ]/g, 'ا').replace(/ة$/g, 'ه').replace(/ى$/g, 'ي');
const normArFullName = (s) => cleanName(s).split(' ').map(normArWord).join(' ');

function enforceRegPhone(el) {
  el.value = String(el.value || '').replace(/[^0-9]/g, '').slice(0, 10);
  const cnt = document.getElementById('reg-phone-cnt');
  if (cnt) {
    const ok = /^09\d{8}$/.test(el.value);
    cnt.textContent = el.value.length + '/10';
    cnt.className = 'text-[10px] font-black ' + (ok ? 'text-emerald-700' : el.value.length === 10 ? 'text-rose-700' : 'text-[#7A8683]');
  }
}

function validateRealSyrianTripleName(raw) {
  const cleaned = cleanName(raw);
  if (!RE_AR_TRIPLE_NAME.test(cleaned)) {
    return { ok: false, msg: 'أدخل الاسم الثلاثي فقط وباللغة العربية (3 كلمات فقط، بدون ألقاب أو أرقام أو حروف إنجليزية).' };
  }
  const parts = cleaned.split(' ');
  const normed = parts.map(normArWord);
  // Each part at least 2 Arabic letters and at most 15
  if (parts.some(p => p.length < 2 || p.length > 15)) {
    return { ok: false, msg: 'كل جزء من الاسم الثلاثي يجب أن يكون اسماً حقيقياً (حرفين على الأقل).' };
  }
  // No repeated identical letters (e.g. ااا or ممم)
  if (parts.some(p => /(.)\1\1/.test(p))) {
    return { ok: false, msg: 'الاسم يحتوي على أحرف مكررة بشكل غير حقيقي. يرجى إدخال اسم عربي صحيح.' };
  }
  // No banned titles or fake/test words
  if (parts.some((p, i) => BANNED_NAME_WORDS.has(p) || BANNED_NAME_WORDS.has(normed[i]))) {
    return { ok: false, msg: 'يرجى كتابة الاسم الثلاثي الحقيقي فقط بدون ألقاب (مثل: دكتور) أو كلمات وهمية/تجريبية.' };
  }
  // No repeated words inside the triple name (e.g. أحمد أحمد أحمد or محمد محمد علي)
  if (new Set(normed).size < 3) {
    return { ok: false, msg: 'لا يُسمح بتكرار نفس الاسم ضمن الاسم الثلاثي. أدخل اسماً ثلاثياً حقيقياً.' };
  }
  return { ok: true, name: cleaned };
}


const waLink = (phone, text) => {
  let d = normPhone(phone);
  if (d.startsWith('09') && d.length === 10) d = '963' + d.slice(1);
  return 'https://wa.me/' + d + (text ? ('?text=' + encodeURIComponent(text)) : '');
};

const TOOTH_STATUSES = {
  healthy:   { label: 'سليم',         color: '#FFFDF9', stroke: '#6E7A78' },
  caries:    { label: 'نخر / تسوس',  color: '#FEF2F2', stroke: '#DC2626' },
  filling:   { label: 'حشوة',        color: '#EFF6FF', stroke: '#2563EB' },
  rct:       { label: 'علاج عصب',    color: '#F5F3FF', stroke: '#7C3AED' },
  crown:     { label: 'تاج / تلبيس', color: '#FFFBEB', stroke: '#B45309' },
  extract:   { label: 'قلع / مفقود', color: '#E8E4DA', stroke: '#475569' },
  implant:   { label: 'زراعة',       color: '#ECFDF5', stroke: '#059669' },
  scaling:   { label: 'تنظيف لثة',   color: '#ECFEFF', stroke: '#0284C7' }
};

let currentDoc = null;
let sessionUnsub = null;
let patientsUnlocked = true;
let activePatientId = null;
let pendingDeleteId = null;
let selectedTooth = null;
let apptFilterMode = 'today';
let rxPatientId = null;
let chartCashflow = null, chartExpenses = null, chartCases = null;

function showBox(id, msg, ok) {
  const el = document.getElementById(id);
  if (!el) return;
  el.textContent = msg;
  el.className = 'mt-3 p-2.5 rounded-xl text-[11px] font-bold border ' + (ok ? 'bg-emerald-50 border-emerald-200 text-emerald-800' : 'bg-rose-50 border-rose-200 text-rose-800');
  el.classList.remove('hidden');
}

function switchAuthTab(tab) {
  const isLogin = tab === 'login';
  document.getElementById('form-login').classList.toggle('hidden', !isLogin);
  document.getElementById('form-register').classList.toggle('hidden', isLogin);
  document.getElementById('tab-login').className = isLogin ? 'py-2 rounded-xl text-xs font-black bg-[#0B2524] text-[#E7CE98] shadow-sm transition' : 'py-2 rounded-xl text-xs font-black text-[#5B6866] transition';
  document.getElementById('tab-register').className = !isLogin ? 'py-2 rounded-xl text-xs font-black bg-[#0B2524] text-[#E7CE98] shadow-sm transition' : 'py-2 rounded-xl text-xs font-black text-[#5B6866] transition';
  document.getElementById('auth-msg').classList.add('hidden');
}

async function getDoctors() {
  if (db) {
    try {
      const snap = await db.collection('smilecare_doctors').get();
      const map = {}; snap.forEach(d => map[d.id] = { id: d.id, ...d.data() }); return map;
    } catch {}
  }
  return getLS(K_DOCTORS, {});
}
async function saveDoctor(docObj) {
  if (db) { try { await db.collection('smilecare_doctors').doc(docObj.id).set(docObj, { merge: true }); } catch {} }
  const all = getLS(K_DOCTORS, {}); all[docObj.id] = docObj; setLS(K_DOCTORS, all);
}

async function handleRegister(e) {
  e.preventDefault();
  const name = document.getElementById('reg-name').value.trim();
  const phone = normPhone(document.getElementById('reg-phone').value);
  const clinic = document.getElementById('reg-clinic').value.trim() || 'عيادة عَاج لطب الأسنان';
  const pass = document.getElementById('reg-pass').value;
  const nameChk = validateRealSyrianTripleName(name);
  if (!nameChk.ok) return showBox('auth-msg', nameChk.msg, false);
  const cleanedName = nameChk.name;
  if (!RE_SY_PHONE.test(phone)) return showBox('auth-msg', 'يجب إدخال رقم هاتف سوري مكوّن من 10 أرقام ويبدأ بـ 09.', false);
  if (!RE_NUMERIC_PASS.test(pass)) return showBox('auth-msg', 'كلمة المرور يجب أن تكون أرقاماً فقط ومكوّنة من 6 أرقام أو أكثر.', false);
  const docs = await getDoctors();
  if (docs[phone]) return showBox('auth-msg', 'هذا الرقم مسجل مسبقاً. انتقل إلى تسجيل الدخول.', false);
  const _nKey = normArFullName(cleanedName);
  if (Object.values(docs).some(d => d && normArFullName(d.name) === _nKey)) {
    return showBox('auth-msg', 'هذا الاسم الثلاثي مسجّل مسبقاً لحساب آخر. يرجى التأكد من الاسم الكامل.', false);
  }
  const dev = getDeviceId();
  const docObj = { id: phone, name: cleanedName, phone, clinic, pass, activeDeviceId: dev, subscriptionExpiresAt: 0, activeCode: '', disabled: false, createdAt: Date.now(), lastLoginAt: Date.now() };
  await saveDoctor(docObj);
  currentDoc = docObj;
  setLS(K_SESSION, { id: phone, deviceId: dev });
  enterAfterAuth();
}

async function handleLogin(e) {
  e.preventDefault();
  const phone = normPhone(document.getElementById('login-phone').value);
  const pass = document.getElementById('login-pass').value.trim();
  if (!RE_SY_PHONE.test(phone)) return showBox('auth-msg', 'يجب إدخال رقم هاتف سوري مكوّن من 10 أرقام ويبدأ بـ 09.', false);
  if (!RE_NUMERIC_PASS.test(pass)) return showBox('auth-msg', 'كلمة المرور يجب أن تكون أرقاماً فقط ومكوّنة من 6 أرقام أو أكثر.', false);
  const docs = await getDoctors();
  const d = docs[phone];
  if (!d) return showBox('auth-msg', 'الحساب غير موجود. يمكنك إنشاء حساب طبيب جديد.', false);
  if (d.pass !== pass) return showBox('auth-msg', 'كلمة المرور غير صحيحة.', false);
  if (d.disabled) return showBox('auth-msg', 'تم إيقاف هذا الحساب من قِبل الإدارة.', false);
  const dev = getDeviceId();
  d.activeDeviceId = dev; d.lastLoginAt = Date.now();
  await saveDoctor(d);
  currentDoc = d;
  setLS(K_SESSION, { id: phone, deviceId: dev });
  enterAfterAuth();
}

function enterAfterAuth() {
  document.getElementById('auth-gate').classList.add('hidden');
  watchActiveSession();
  const now = Date.now();
  if (!currentDoc.subscriptionExpiresAt || currentDoc.subscriptionExpiresAt <= now) {
    showSubGate(currentDoc.subscriptionExpiresAt ? 'انتهت صلاحية اشتراكك الشهري. أدخل كود تجديد جديد.' : '');
    return;
  }
  document.getElementById('sub-gate').classList.add('hidden');
  document.getElementById('app-shell').classList.remove('hidden');
  const days = Math.max(1, Math.ceil((currentDoc.subscriptionExpiresAt - now) / 86400000));
  document.getElementById('hdr-clinic').textContent = currentDoc.clinic || 'عَاج — عيادة الأسنان';
  document.getElementById('hdr-doc').textContent = currentDoc.name + ' • ' + currentDoc.phone;
  document.getElementById('hdr-days-badge').textContent = 'متبقي ' + days + ' يوم';
  document.getElementById('acc-name').textContent = currentDoc.name;
  document.getElementById('acc-phone').textContent = currentDoc.phone;
  document.getElementById('acc-clinic').textContent = currentDoc.clinic;
  document.getElementById('acc-exp').textContent = new Date(currentDoc.subscriptionExpiresAt).toLocaleDateString('ar-SY');
  document.getElementById('acc-dev').textContent = getDeviceId();
  if (!document.getElementById('fin-month').value) {
    const t = new Date();
    document.getElementById('fin-month').value = t.toISOString().slice(0, 7);
    document.getElementById('tx-date').value = t.toISOString().slice(0, 10);
    const ad = document.getElementById('appt-date'); if (ad) ad.value = t.toISOString().slice(0, 10);
  }
  patientsUnlocked = true;
  syncPatientsLockUI();
  renderFinance();
}

let codeUnsub = null;
function watchActiveSession() {
  if (sessionUnsub) { try { sessionUnsub(); } catch {} sessionUnsub = null; }
  if (codeUnsub) { try { codeUnsub(); } catch {} codeUnsub = null; }
  if (codeUnsub) { try { codeUnsub(); } catch {} codeUnsub = null; }
  if (!db || !currentDoc) return;
  const myDev = getDeviceId();
  sessionUnsub = db.collection('smilecare_doctors').doc(currentDoc.id).onSnapshot(snap => {
    if (!snap || !snap.exists) {
      alert('تم حذف حسابك من قِبل الإدارة.');
      logoutDoctor();
      return;
    }
    const docData = snap.data() || {};
    currentDoc = { ...currentDoc, ...docData };
    const _allD = getLS(K_DOCTORS, {}); _allD[currentDoc.id] = currentDoc; setLS(K_DOCTORS, _allD);
    if (docData.disabled) {
      alert('تم إيقاف حسابك من قِبل الإدارة.');
      logoutDoctor();
      return;
    }
    if (docData.activeDeviceId && docData.activeDeviceId !== myDev) {
      alert('تم تسجيل الدخول إلى حسابك من جهاز آخر، لذلك نُقل الاشتراك تلقائياً إلى الجهاز الجديد.');
      logoutDoctor();
      return;
    }
    // Reverse sync: if subscription code/expiry is restored or renewed from admin
    if (docData.subscriptionExpiresAt && docData.subscriptionExpiresAt > Date.now()) {
      const sg = document.getElementById('sub-gate');
      if (sg && !sg.classList.contains('hidden') && !docData._codeBlocked) {
        enterAfterAuthUI();
      }
    }
  });

  if (currentDoc.activeCode) {
    const watchedCode = String(currentDoc.activeCode).toUpperCase();
    codeUnsub = db.collection('smilecare_codes').doc(watchedCode).onSnapshot(snap => {
      if (!currentDoc) return;
      if (!snap || !snap.exists) {
        currentDoc._codeBlocked = true;
        showSubGate('تم حذف كود التفعيل الخاص بك من الإدارة. يرجى إدخال كود جديد.');
        return;
      }
      const c = snap.data() || {};
      if (c.disabled) {
        currentDoc._codeBlocked = true;
        showSubGate('تم تعطيل كود التفعيل الخاص بك مؤقتاً من الإدارة.');
        return;
      }
      if (c.boundAccountId && c.boundAccountId !== currentDoc.id) {
        currentDoc._codeBlocked = true;
        showSubGate('تم فك ربط هذا الكود عن حسابك.');
        return;
      }
      // Reverse sync: admin re-enabled the code -> unlock app automatically!
      if (currentDoc._codeBlocked && c.expiresAt > Date.now()) {
        currentDoc._codeBlocked = false;
        currentDoc.subscriptionExpiresAt = c.expiresAt;
        enterAfterAuthUI();
      }
    });
  }
}

function enterAfterAuthUI() {
  const now = Date.now();
  document.getElementById('sub-gate').classList.add('hidden');
  document.getElementById('app-shell').classList.remove('hidden');
  const days = Math.max(1, Math.ceil((currentDoc.subscriptionExpiresAt - now) / 86400000));
  document.getElementById('hdr-days-badge').textContent = 'متبقي ' + days + ' يوم';
  document.getElementById('acc-exp').textContent = new Date(currentDoc.subscriptionExpiresAt).toLocaleDateString('ar-SY');
}

function showSubGate(expiredMsg) {
  document.getElementById('app-shell').classList.add('hidden');
  document.getElementById('sub-gate').classList.remove('hidden');
  document.getElementById('sub-gate-doc').textContent = currentDoc ? (currentDoc.name + ' • ' + currentDoc.phone) : '';
  const banner = document.getElementById('sub-expired-banner');
  if (expiredMsg) { banner.textContent = expiredMsg; banner.classList.remove('hidden'); }
  else banner.classList.add('hidden');
  const waMsg = `مرحباً الممرض يحيى، أرغب بطلب كود تفعيل شهري لتطبيق عَاج (5$).\nالاسم: ${currentDoc?.name || ''}\nالهاتف: ${currentDoc?.phone || ''}`;
  document.getElementById('btn-request-code-wa').href = waLink(DESIGNER_WA, waMsg);
}
function openRenewModal() { showSubGate(''); }

async function activateSubscriptionCode() {
  const code = document.getElementById('sub-code-input').value.trim().toUpperCase();
  if (!code) return showBox('sub-msg', 'أدخل كود التفعيل أولاً.', false);
  let rec = null;
  if (db) {
    try { const snap = await db.collection('smilecare_codes').doc(code).get(); if (snap.exists) rec = snap.data(); } catch {}
  }
  if (!rec) rec = getLS(K_CODES, {})[code] || null;
  if (!rec) return showBox('sub-msg', 'كود التفعيل غير صحيح.', false);
  if (rec.disabled) return showBox('sub-msg', 'هذا الكود معطّل من قِبل الإدارة.', false);
  if (rec.boundAccountId && rec.boundAccountId !== currentDoc.id) return showBox('sub-msg', 'هذا الكود مستخدم ومربوط بحساب طبيب آخر ولا يمكن مشاركته.', false);
  const days = Number(rec.days || 30);
  const now = Date.now();
  const base = (currentDoc.subscriptionExpiresAt && currentDoc.subscriptionExpiresAt > now) ? currentDoc.subscriptionExpiresAt : now;
  const newExp = rec.usedAt && rec.boundAccountId === currentDoc.id ? rec.expiresAt : (base + days * 86400000);
  const dev = getDeviceId();
  rec.boundAccountId = currentDoc.id; rec.boundDoctorName = currentDoc.name; rec.activeDeviceId = dev; rec.usedAt = rec.usedAt || now; rec.expiresAt = newExp;
  if (db) { try { await db.collection('smilecare_codes').doc(code).set(rec, { merge: true }); } catch {} }
  const codes = getLS(K_CODES, {}); codes[code] = rec; setLS(K_CODES, codes);
  currentDoc.activeCode = code; currentDoc.activeDeviceId = dev; currentDoc.subscriptionExpiresAt = newExp;
  await saveDoctor(currentDoc);
  document.getElementById('sub-code-input').value = '';
  enterAfterAuth();
}

function logoutDoctor() {
  if (sessionUnsub) { try { sessionUnsub(); } catch {} sessionUnsub = null; }
  localStorage.removeItem(K_SESSION);
  patientsUnlocked = false;
  currentDoc = null;
  document.getElementById('app-shell').classList.add('hidden');
  document.getElementById('sub-gate').classList.add('hidden');
  document.getElementById('auth-gate').classList.remove('hidden');
}

function switchView(v) {
  ['finance','appointments','patients','charts','account'].forEach(k => {
    document.getElementById('view-' + k).classList.toggle('hidden', k !== v);
    document.getElementById('nav-' + k).classList.toggle('active', k === v);
  });
  if (v === 'appointments') renderAppointments();
  if (v === 'patients') syncPatientsLockUI();
  if (v === 'charts') setTimeout(renderCharts, 50);
}

// ========== PATIENTS PRIVACY LOCK (SAME ACCOUNT PASSWORD) ==========
function syncPatientsLockUI() {
  patientsUnlocked = true;
  const pc = document.getElementById('patients-content');
  if (pc) pc.classList.remove('hidden');
  renderPatients();
}
function unlockPatientsView(e) {
  e.preventDefault();
  const val = document.getElementById('pat-unlock-pass').value;
  const err = document.getElementById('pat-unlock-err');
  if (!currentDoc || val !== currentDoc.pass) {
    err.textContent = 'كلمة المرور غير مطابقة لكلمة مرور حسابك.';
    err.classList.remove('hidden');
    return;
  }
  err.classList.add('hidden');
  document.getElementById('pat-unlock-pass').value = '';
  patientsUnlocked = true;
  syncPatientsLockUI();
}
function lockPatientsView() { syncPatientsLockUI(); }

// ========== CLINIC MONTHLY FINANCE ==========
function txKey() { return K_TX + '_' + (currentDoc?.id || 'local'); }
function patKey() { return K_PATS + '_' + (currentDoc?.id || 'local'); }
function apptKey() { return K_APPTS + '_' + (currentDoc?.id || 'local'); }

function addTransaction(e) {
  e.preventDefault();
  const type = document.getElementById('tx-type').value;
  const amount = Number(document.getElementById('tx-amount').value || 0);
  const cat = document.getElementById('tx-cat').value.trim() || (type === 'in' ? 'مقبوضات عيادة' : 'مصروف عيادة');
  const date = document.getElementById('tx-date').value;
  const note = document.getElementById('tx-note').value.trim();
  if (amount <= 0) return;
  const list = getLS(txKey(), []);
  list.unshift({ id: 'tx_' + Date.now(), type, amount, cat, date, note, createdAt: Date.now() });
  setLS(txKey(), list);
  document.getElementById('tx-amount').value = '';
  document.getElementById('tx-cat').value = '';
  document.getElementById('tx-note').value = '';
  renderFinance();
}
function deleteTx(id) {
  if (!confirm('حذف هذه الحركة المالية؟')) return;
  setLS(txKey(), getLS(txKey(), []).filter(x => x.id !== id));
  renderFinance();
}
function renderFinance() {
  const month = document.getElementById('fin-month').value || new Date().toISOString().slice(0, 7);
  const list = getLS(txKey(), []).filter(x => String(x.date || '').startsWith(month));
  let totalIn = 0, totalOut = 0;
  list.forEach(x => { if (x.type === 'in') totalIn += Number(x.amount); else totalOut += Number(x.amount); });
  document.getElementById('kpi-in').textContent = totalIn.toLocaleString('en-US');
  document.getElementById('kpi-out').textContent = totalOut.toLocaleString('en-US');
  const net = totalIn - totalOut;
  const netEl = document.getElementById('kpi-net');
  netEl.textContent = net.toLocaleString('en-US');
  netEl.className = 'text-base font-black mt-0.5 ' + (net >= 0 ? 'text-[#0B2524]' : 'text-rose-700');
  document.getElementById('tx-count').textContent = list.length + ' حركة';
  const box = document.getElementById('tx-list');
  if (!list.length) { box.innerHTML = '<div class="p-6 text-center text-xs font-bold text-[#8A9492]">لا توجد حركات مالية مسجّلة لهذا الشهر بعد.</div>'; renderLastMonthTable(); return; }
  box.innerHTML = list.map(x => `
    <div class="px-3.5 py-2.5 flex items-center justify-between gap-2">
      <div class="min-w-0">
        <div class="text-xs font-black text-[#0B2524] truncate">${x.type === 'in' ? '🟢' : '🔴'} ${x.cat}</div>
        <div class="text-[10px] font-bold text-[#64706E]">${x.date}${x.note ? ' • ' + x.note : ''}</div>
      </div>
      <div class="flex items-center gap-2 shrink-0">
        <span class="text-xs font-black ${x.type === 'in' ? 'text-emerald-700' : 'text-rose-700'}">${x.type === 'in' ? '+' : '-'}${Number(x.amount).toLocaleString('en-US')}</span>
        <button type="button" onclick="deleteTx('${x.id}')" class="text-[#94A09D] hover:text-rose-600 text-xs no-print">🗑️</button>
      </div>
    </div>`).join('');
  renderLastMonthTable();
}

function renderLastMonthTable() {
  const body = document.getElementById('tbl-30-body');
  const foot = document.getElementById('tbl-30-foot');
  const rng = document.getElementById('tbl-30-range');
  if (!body || !foot) return;
  const now = new Date();
  const cutoff = new Date(now.getTime() - 30 * 86400000).toISOString().slice(0, 10);
  const today = now.toISOString().slice(0, 10);
  if (rng) rng.textContent = cutoff + ' ← ' + today;
  const rows = getLS(txKey(), [])
    .filter(x => String(x.date || '') >= cutoff && String(x.date || '') <= today)
    .sort((a, b) => String(b.date || '').localeCompare(String(a.date || '')));
  if (!rows.length) {
    body.innerHTML = '<tr><td colspan="4" class="px-3 py-5 text-center text-[#8A9492]">لا توجد حركات وارد أو صادر خلال آخر 30 يوماً.</td></tr>';
    foot.innerHTML = '';
    return;
  }
  let sumIn = 0, sumOut = 0;
  body.innerHTML = rows.map(r => {
    const isIn = r.type === 'in';
    if (isIn) sumIn += Number(r.amount); else sumOut += Number(r.amount);
    return `<tr>
      <td class="px-2.5 py-2 whitespace-nowrap text-[#5B6866]" dir="ltr">${r.date}</td>
      <td class="px-2.5 py-2 text-[#0B2524]">${r.cat}${r.note ? ' <span class="text-[#7A8683]">(' + r.note + ')</span>' : ''}</td>
      <td class="px-2.5 py-2 text-emerald-700 whitespace-nowrap">${isIn ? Number(r.amount).toLocaleString('en-US') : '—'}</td>
      <td class="px-2.5 py-2 text-rose-700 whitespace-nowrap">${!isIn ? Number(r.amount).toLocaleString('en-US') : '—'}</td>
    </tr>`;
  }).join('');
  const net = sumIn - sumOut;
  foot.innerHTML = `<tr>
    <td colspan="2" class="px-2.5 py-2.5 text-[#0B2524]">الإجمالي (الصافي: ${net.toLocaleString('en-US')})</td>
    <td class="px-2.5 py-2.5 text-emerald-800 whitespace-nowrap">${sumIn.toLocaleString('en-US')}</td>
    <td class="px-2.5 py-2.5 text-rose-800 whitespace-nowrap">${sumOut.toLocaleString('en-US')}</td>
  </tr>`;
}

// ========== CHARTS (EXPENSES + PATIENTS BY CASE) ==========
function renderCharts() {
  if (typeof Chart === 'undefined') return;
  const txs = getLS(txKey(), []);
  const pats = getLS(patKey(), []);
  const selMonth = document.getElementById('fin-month').value || new Date().toISOString().slice(0, 7);

  // 1) Last 6 months In vs Out
  const months = [];
  const base = new Date();
  for (let i = 5; i >= 0; i--) {
    const d = new Date(base.getFullYear(), base.getMonth() - i, 1);
    months.push(d.toISOString().slice(0, 7));
  }
  const inData = months.map(m => txs.filter(t => t.type === 'in' && String(t.date||'').startsWith(m)).reduce((s, t) => s + Number(t.amount), 0));
  const outData = months.map(m => txs.filter(t => t.type === 'out' && String(t.date||'').startsWith(m)).reduce((s, t) => s + Number(t.amount), 0));

  if (chartCashflow) chartCashflow.destroy();
  chartCashflow = new Chart(document.getElementById('chart-cashflow'), {
    type: 'bar',
    data: {
      labels: months,
      datasets: [
        { label: 'الدخول', data: inData, backgroundColor: '#0E6B5C', borderRadius: 6 },
        { label: 'الخروج', data: outData, backgroundColor: '#C2414B', borderRadius: 6 }
      ]
    },
    options: { responsive: true, maintainAspectRatio: false, plugins: { legend: { position: 'bottom' } } }
  });

  // 2) Expense Categories (current month)
  const expMap = {};
  txs.filter(t => t.type === 'out' && String(t.date||'').startsWith(selMonth)).forEach(t => {
    expMap[t.cat || 'أخرى'] = (expMap[t.cat || 'أخرى'] || 0) + Number(t.amount);
  });
  const expLabels = Object.keys(expMap);
  const expVals = Object.values(expMap);
  if (chartExpenses) chartExpenses.destroy();
  chartExpenses = new Chart(document.getElementById('chart-expenses'), {
    type: 'doughnut',
    data: {
      labels: expLabels.length ? expLabels : ['لا توجد مصاريف'],
      datasets: [{ data: expVals.length ? expVals : [1], backgroundColor: expVals.length ? ['#C2414B','#C6A15B','#0B2524','#2563EB','#7C3AED','#059669'] : ['#E5E0D5'] }]
    },
    options: { responsive: true, maintainAspectRatio: false, plugins: { legend: { position: 'bottom' } } }
  });

  // 3) Patients / Teeth by Case
  const caseCounts = {};
  Object.keys(TOOTH_STATUSES).forEach(k => caseCounts[k] = 0);
  pats.forEach(p => {
    Object.values(p.teeth || {}).forEach(t => {
      if (t && t.status && caseCounts[t.status] !== undefined) caseCounts[t.status]++;
    });
  });
  const cKeys = Object.keys(caseCounts).filter(k => k !== 'healthy' || caseCounts[k] > 0);
  if (chartCases) chartCases.destroy();
  chartCases = new Chart(document.getElementById('chart-cases'), {
    type: 'bar',
    data: {
      labels: cKeys.map(k => TOOTH_STATUSES[k].label),
      datasets: [{ label: 'عدد الحالات المسجلة', data: cKeys.map(k => caseCounts[k]), backgroundColor: cKeys.map(k => TOOTH_STATUSES[k].stroke), borderRadius: 6 }]
    },
    options: { indexAxis: 'y', responsive: true, maintainAspectRatio: false, plugins: { legend: { display: false } }, scales: { x: { beginAtZero: true, ticks: { precision: 0 } } } }
  });
}

// ========== PATIENTS + VERIFIED DELETE (112255) ==========
function openPatientModal(id) {
  document.getElementById('pm-id').value = id || '';
  if (id) {
    const p = getLS(patKey(), []).find(x => x.id === id);
    if (p) {
      document.getElementById('pm-name').value = p.name;
      document.getElementById('pm-phone').value = p.phone;
      document.getElementById('pm-age').value = p.age || '';
      document.getElementById('pm-notes').value = p.notes || '';
      document.getElementById('pm-total').value = p.totalDue || '';
      document.getElementById('pm-paid').value = p.paidAmount || '';
    }
  } else { ['pm-name','pm-phone','pm-age','pm-notes','pm-total','pm-paid'].forEach(k => document.getElementById(k).value = ''); }
  document.getElementById('modal-patient').classList.remove('hidden');
}
function closeModal(id) { document.getElementById(id).classList.add('hidden'); }

function savePatient(e) {
  e.preventDefault();
  const id = document.getElementById('pm-id').value || ('pat_' + Date.now());
  const list = getLS(patKey(), []);
  const idx = list.findIndex(x => x.id === id);
  const base = idx >= 0 ? list[idx] : { id, teeth: {}, history: [], createdAt: Date.now() };
  base.name = document.getElementById('pm-name').value.trim();
  const _pPhone = normPhone(document.getElementById('pm-phone').value);
  if (!RE_SY_PHONE.test(_pPhone)) { alert('يرجى إدخال رقم هاتف سوري صحيح مكوّن من 10 أرقام ويبدأ بـ 09.'); return; }
  base.phone = _pPhone;
  base.age = document.getElementById('pm-age').value;
  base.notes = document.getElementById('pm-notes').value.trim();
  base.totalDue = Number(document.getElementById('pm-total').value || 0);
  base.paidAmount = Number(document.getElementById('pm-paid').value || 0);
  base.payments = base.payments || [];
  if (idx >= 0) list[idx] = base; else list.unshift(base);
  setLS(patKey(), list);
  closeModal('modal-patient');
  renderPatients();
}

function promptDeletePatient(id) {
  const p = getLS(patKey(), []).find(x => x.id === id);
  if (!p) return;
  pendingDeleteId = id;
  document.getElementById('del-pat-label').textContent = `سيتم حذف ملف المريض «${p.name}» ومخطط أسنانه نهائياً.`;
  document.getElementById('del-pat-code').value = '';
  document.getElementById('del-pat-err').classList.add('hidden');
  document.getElementById('modal-del-pat').classList.remove('hidden');
}
function confirmDeletePatient(e) {
  e.preventDefault();
  const code = document.getElementById('del-pat-code').value.trim();
  const err = document.getElementById('del-pat-err');
  if (code !== DELETE_PATIENT_PIN) {
    err.textContent = 'كلمة التحقق غير صحيحة.';
    err.classList.remove('hidden');
    return;
  }
  setLS(patKey(), getLS(patKey(), []).filter(x => x.id !== pendingDeleteId));
  closeModal('modal-del-pat');
  closeModal('modal-chart');
  renderPatients();
}

function renderPatients() {
  const allPats = getLS(patKey(), []);
  const q = (document.getElementById('pat-search').value || '').trim().toLowerCase();
  const list = allPats.filter(p => !q || p.name.toLowerCase().includes(q) || String(p.phone).includes(q));
  const totalDebt = allPats.reduce((sum, p) => sum + Math.max(0, Number(p.totalDue || 0) - Number(p.paidAmount || 0)), 0);
  const cEl = document.getElementById('pat-kpi-count');
  const dEl = document.getElementById('pat-kpi-debt');
  if (cEl) cEl.textContent = allPats.length;
  if (dEl) dEl.textContent = totalDebt.toLocaleString('en-US');

  const box = document.getElementById('pat-list');
  if (!list.length) {
    box.innerHTML = '<div class="atelier-card p-8 text-center text-xs font-bold text-[#8A9492]">لا يوجد مرضى مسجلون بعد. اضغط «مريض جديد» للبدء.</div>';
    return;
  }
  box.innerHTML = list.map(p => {
    const tot = Number(p.totalDue || 0), paid = Number(p.paidAmount || 0), rem = Math.max(0, tot - paid);
    const balBadge = tot > 0
      ? (rem > 0
          ? `<span class="px-1.5 py-0.5 rounded bg-rose-50 border border-rose-200 text-rose-700 text-[10px] font-black">متبقي: ${rem.toLocaleString('en-US')}</span>`
          : `<span class="px-1.5 py-0.5 rounded bg-emerald-50 border border-emerald-200 text-emerald-700 text-[10px] font-black">مسدّد ✓</span>`)
      : '';
    return `<div class="atelier-card p-3 flex items-center justify-between gap-2">
      <div class="min-w-0">
        <button type="button" onclick="openDentalChart('${p.id}')" class="text-right text-sm font-black text-[#0B2524] hover:text-[#9A7A3A] truncate block w-full">${p.name}</button>
        <div class="flex items-center gap-2 mt-0.5 flex-wrap">
          <a href="${waLink(p.phone, 'مرحباً ' + p.name + '، نتواصل معك من ' + (currentDoc?.clinic || 'عيادة عَاج'))}" target="_blank" rel="noopener noreferrer" class="text-[11px] font-black text-emerald-700 hover:underline" dir="ltr">💬 ${p.phone}</a>
          ${p.age ? `<span class="text-[10px] font-bold text-[#7A8683]">العمر: ${p.age}</span>` : ''}
          ${balBadge}
        </div>
      </div>
      <div class="flex items-center gap-1 shrink-0">
        <button type="button" onclick="openStatementModal('${p.id}')" class="p-2 rounded-xl bg-[#EFECE3] text-[#0B2524] text-xs" title="كشف حساب">📄</button>
        <button type="button" onclick="openPaymentModal('${p.id}')" class="p-2 rounded-xl bg-emerald-50 text-emerald-800 text-xs" title="تسجيل دفعة">💵</button>
        <button type="button" onclick="openRxModal('${p.id}')" class="p-2 rounded-xl bg-[#F3EAD6] text-[#7D6129] text-xs" title="وصفة طبية">💊</button>
        <button type="button" onclick="openPatientModal('${p.id}')" class="p-2 rounded-xl bg-[#F2EDE1] text-[#0B2524] text-xs" title="تعديل">✏️</button>
        <button type="button" onclick="promptDeletePatient('${p.id}')" class="p-2 rounded-xl bg-rose-50 text-rose-700 text-xs" title="حذف">🗑️</button>
      </div>
    </div>`;
  }).join('');
}

// ========== REALISTIC ANATOMICAL TOOTH SVG + PROCEDURE OVERLAYS ==========
function toothNameAr(n) {
  const names = ['قاطع مركزي','قاطع جانبي','ناب','ضاحك أول','ضاحك ثانٍ','رحى أولى','رحى ثانية','رحى ثالثة (عقل)'];
  let q = '', pos = 0;
  if (n >= 1 && n <= 8) { q = 'علوي أيمن'; pos = 9 - n; }
  else if (n >= 9 && n <= 16) { q = 'علوي أيسر'; pos = n - 8; }
  else if (n >= 17 && n <= 24) { q = 'سفلي أيسر'; pos = 25 - n; }
  else if (n >= 25 && n <= 32) { q = 'سفلي أيمن'; pos = n - 24; }
  return `السن #${n}: ${names[pos-1] || ''} — ${q}`;
}

function getToothType(n) {
  const pos = (n <= 8) ? (9 - n) : (n <= 16) ? (n - 8) : (n <= 24) ? (25 - n) : (n - 24);
  if (pos <= 2) return 'incisor';
  if (pos === 3) return 'canine';
  if (pos <= 5) return 'premolar';
  return 'molar';
}

function buildToothSVG(svgId, nums, isUpper, teethMap) {
  const svg = document.getElementById(svgId);
  let html = '';
  nums.forEach((n, idx) => {
    const cx = 24 + idx * 44.5;
    const type = getToothType(n);
    const stKey = (teethMap[n] && teethMap[n].status) || 'healthy';
    const st = TOOTH_STATUSES[stKey] || TOOTH_STATUSES.healthy;
    const isSel = selectedTooth === n;
    const hw = type === 'molar' ? 17 : type === 'premolar' ? 13 : type === 'canine' ? 12 : 11;
    const stroke = isSel ? '#C6A15B' : st.stroke;
    const sw = isSel ? 2.6 : 1.5;

    // Anatomical crown & root paths centered at cx, flipped vertically for lower arch
    const crownPath = type === 'molar'
      ? `M${cx-hw},54 C${cx-hw-2},44 ${cx-hw+2},38 ${cx-7},39 C${cx-3},40 ${cx-1},42 ${cx},42 C${cx+1},42 ${cx+3},40 ${cx+7},39 C${cx+hw-2},38 ${cx+hw+2},44 ${cx+hw},54 C${cx+hw-1},66 ${cx+hw-4},74 ${cx+10},74 C${cx+4},74 ${cx+2},71 ${cx},71 C${cx-2},71 ${cx-4},74 ${cx-10},74 C${cx-hw+4},74 ${cx-hw+1},66 ${cx-hw},54 Z`
      : type === 'premolar'
        ? `M${cx-hw},54 C${cx-hw-1},43 ${cx-6},37 ${cx},37 C${cx+6},37 ${cx+hw+1},43 ${cx+hw},54 C${cx+hw-1},67 ${cx+7},75 ${cx},75 C${cx-7},75 ${cx-hw+1},67 ${cx-hw},54 Z`
        : type === 'canine'
          ? `M${cx-hw},56 C${cx-hw},45 ${cx-5},34 ${cx},32 C${cx+5},34 ${cx+hw},45 ${cx+hw},56 C${cx+hw-1},68 ${cx+6},75 ${cx},75 C${cx-6},75 ${cx-hw+1},68 ${cx-hw},56 Z`
          : `M${cx-hw},53 C${cx-hw},42 ${cx-hw+2},37 ${cx},37 C${cx+hw-2},37 ${cx+hw},42 ${cx+hw},53 C${cx+hw-1},66 ${cx+6},74 ${cx},74 C${cx-6},74 ${cx-hw+1},66 ${cx-hw},53 Z`;

    const rootPath = type === 'molar'
      ? `M${cx-12},71 C${cx-14},86 ${cx-12},102 ${cx-7},108 C${cx-4},102 ${cx-2},87 ${cx},80 C${cx+2},87 ${cx+4},102 ${cx+7},108 C${cx+12},102 ${cx+14},86 ${cx+12},71 Z`
      : `M${cx-hw+3},71 C${cx-hw+4},88 ${cx-4},104 ${cx},111 C${cx+4},104 ${cx+hw-4},88 ${cx+hw-3},71 Z`;

    // Clinical Procedure Overlay drawn DIRECTLY on top of the tooth!
    let overlay = '';
    if (stKey === 'caries') {
      overlay = `<circle cx="${cx-2}" cy="55" r="6" fill="#B91C1C" opacity="0.85"/><circle cx="${cx+4}" cy="59" r="3" fill="#7F1D1D" opacity="0.9"/>`;
    } else if (stKey === 'filling') {
      overlay = `<ellipse cx="${cx}" cy="55" rx="${hw-5}" ry="6" fill="#2563EB" opacity="0.72" stroke="#1E3A8A" stroke-width="1"/>`;
    } else if (stKey === 'rct') {
      overlay = type === 'molar'
        ? `<path d="M${cx-7},52 L${cx-7},103 M${cx+7},52 L${cx+7},103" stroke="#7C3AED" stroke-width="2.6" stroke-linecap="round"/><circle cx="${cx}" cy="52" r="4.5" fill="#7C3AED"/>`
        : `<path d="M${cx},50 L${cx},104" stroke="#7C3AED" stroke-width="2.8" stroke-linecap="round"/><circle cx="${cx}" cy="50" r="4.2" fill="#7C3AED"/>`;
    } else if (stKey === 'crown') {
      overlay = `<path d="${crownPath}" fill="rgba(198,161,91,0.38)" stroke="#B45309" stroke-width="2.4"/><path d="M${cx-6},45 Q${cx},42 ${cx+6},45" stroke="#FEF3C7" stroke-width="2" fill="none" stroke-linecap="round"/>`;
    } else if (stKey === 'extract') {
      overlay = `<line x1="${cx-12}" y1="40" x2="${cx+12}" y2="74" stroke="#B91C1C" stroke-width="3.2" stroke-linecap="round"/><line x1="${cx+12}" y1="40" x2="${cx-12}" y2="74" stroke="#B91C1C" stroke-width="3.2" stroke-linecap="round"/>`;
    } else if (stKey === 'implant') {
      overlay = `<rect x="${cx-4.5}" y="72" width="9" height="34" rx="2.5" fill="#64748B" stroke="#1E293B" stroke-width="1"/><path d="M${cx-5},79 H${cx+5} M${cx-5},86 H${cx+5} M${cx-5},93 H${cx+5} M${cx-5},100 H${cx+5}" stroke="#E2E8F0" stroke-width="1.3"/><circle cx="${cx}" cy="54" r="5" fill="#059669" opacity="0.6"/>`;
    } else if (stKey === 'scaling') {
      overlay = `<path d="M${cx-hw},71 Q${cx},77 ${cx+hw},71" stroke="#0284C7" stroke-width="3" fill="none" stroke-linecap="round"/><circle cx="${cx+hw-4}" cy="44" r="2.2" fill="#0EA5E9"/>`;
    }

    const transform = isUpper ? `translate(0, 148) scale(1, -1)` : ``;
    const numY = isUpper ? 118 : 22;

    html += `<g class="tooth-node ${isSel ? 'selected' : ''}" onclick="selectTooth(${n})">
      <g transform="${transform}">
        <path d="${rootPath}" fill="${stKey === 'implant' ? 'rgba(100,116,139,0.2)' : '#F1EDE2'}" stroke="${stroke}" stroke-width="${sw-0.2}" opacity="${stKey === 'extract' ? 0.35 : 1}"/>
        <path d="${crownPath}" fill="${st.color}" stroke="${stroke}" stroke-width="${sw}" opacity="${stKey === 'extract' ? 0.4 : 1}"/>
        ${overlay}
      </g>
      <text x="${cx}" y="${numY}" text-anchor="middle" font-size="11.5" font-weight="900" fill="${isSel ? '#9A7A3A' : '#0B2524'}">${n}</text>
    </g>`;
  });
  svg.innerHTML = html;
}

function openDentalChart(patId) {
  activePatientId = patId;
  selectedTooth = null;
  const p = getLS(patKey(), []).find(x => x.id === patId);
  if (!p) return;
  document.getElementById('ch-pat-name').textContent = 'بطاقة المريض: ' + p.name;
  const wa = document.getElementById('ch-pat-wa');
  wa.textContent = '💬 واتساب: ' + p.phone;
  wa.href = waLink(p.phone, 'مرحباً ' + p.name);
  document.getElementById('ch-pat-meta').textContent = p.age ? ('العمر: ' + p.age + ' سنة') : '';
  const nBox = document.getElementById('ch-pat-notes');
  if (p.notes) { nBox.textContent = 'ملاحظات طبية: ' + p.notes; nBox.classList.remove('hidden'); }
  else nBox.classList.add('hidden');

  document.getElementById('tooth-legend').innerHTML = Object.values(TOOTH_STATUSES).map(s =>
    `<span class="px-2 py-0.5 rounded-full border" style="background:${s.color};border-color:${s.stroke}">${s.label}</span>`
  ).join('');
  document.getElementById('te-status').innerHTML = Object.entries(TOOTH_STATUSES).map(([k,v]) => `<option value="${k}">${v.label}</option>`).join('');

  // Populate Year selector
  const cy = new Date().getFullYear();
  document.getElementById('te-year').innerHTML = [cy-2, cy-1, cy, cy+1, cy+2].map(y =>
    `<option value="${y}" ${y === cy ? 'selected' : ''}>السنة: ${y}</option>`
  ).join('');

  document.getElementById('te-controls').classList.add('hidden');
  document.getElementById('te-title').textContent = 'اضغط على أي سن من المخطط لتسجيل حالة أو إجراء علاجي';
  updateChartBalanceBar(p);
  renderChartView(p);
  renderPatientMedia(p);
  document.getElementById('modal-chart').classList.remove('hidden');
}

function renderChartView(p) {
  buildToothSVG('svg-upper', [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16], true, p.teeth || {});
  buildToothSVG('svg-lower', [32,31,30,29,28,27,26,25,24,23,22,21,20,19,18,17], false, p.teeth || {});
  const hBox = document.getElementById('ch-history');
  const hist = p.history || [];
  if (!hist.length) { hBox.innerHTML = '<div class="p-4 text-center text-[#8A9492] font-bold">لا توجد إجراءات مسجلة بعد.</div>'; return; }
  hBox.innerHTML = hist.map(h => `
    <div class="px-3.5 py-2 flex items-center justify-between gap-2">
      <div>
        <div class="font-black text-[#0B2524]">السن #${h.tooth} — ${TOOTH_STATUSES[h.status]?.label || h.status} ${h.year ? `<span class="px-1.5 py-0.5 rounded bg-[#F3EAD6] text-[#7D6129] text-[10px]">${h.year}</span>` : ''}</div>
        <div class="text-[10px] font-bold text-[#64706E]">${h.date}${h.note ? ' • ' + h.note : ''}</div>
      </div>
      ${h.cost ? `<span class="font-black text-emerald-700">${Number(h.cost).toLocaleString('en-US')}</span>` : ''}
    </div>`).join('');
}

function selectTooth(n) {
  selectedTooth = n;
  const p = getLS(patKey(), []).find(x => x.id === activePatientId);
  if (!p) return;
  document.getElementById('te-title').textContent = toothNameAr(n);
  document.getElementById('te-status').value = (p.teeth && p.teeth[n] && p.teeth[n].status) || 'healthy';
  document.getElementById('te-note').value = (p.teeth && p.teeth[n] && p.teeth[n].note) || '';
  document.getElementById('te-cost').value = '';
  document.getElementById('te-controls').classList.remove('hidden');
  renderChartView(p);
}

function saveToothProcedure() {
  if (!activePatientId || !selectedTooth) return;
  const list = getLS(patKey(), []);
  const p = list.find(x => x.id === activePatientId);
  if (!p) return;
  const status = document.getElementById('te-status').value;
  const year = document.getElementById('te-year').value;
  const note = document.getElementById('te-note').value.trim();
  const cost = Number(document.getElementById('te-cost').value || 0);
  const date = new Date().toISOString().slice(0, 10);
  p.teeth = p.teeth || {};
  p.teeth[selectedTooth] = { status, note, year, updatedAt: Date.now() };
  p.history = p.history || [];
  p.history.unshift({ tooth: selectedTooth, status, note, year, cost, date });
  setLS(patKey(), list);
  if (cost > 0 && document.getElementById('te-add-income').checked) {
    const txs = getLS(txKey(), []);
    txs.unshift({ id: 'tx_' + Date.now(), type: 'in', amount: cost, cat: `${TOOTH_STATUSES[status]?.label || ''} (السن #${selectedTooth})`, date, note: `المريض: ${p.name} (${year})`, createdAt: Date.now() });
    setLS(txKey(), txs);
    renderFinance();
  }
  renderChartView(p);
}

(function boot() {
  const s = getLS(K_SESSION, null);
  if (!s || !s.id) return;
  const cached = getLS(K_DOCTORS, {})[s.id];
  const myDev = getDeviceId();
  // Instant 0ms open from local cache, then verify silently via Firestore onSnapshot!
  if (cached && !cached.disabled && cached.activeDeviceId === myDev) {
    currentDoc = cached;
    enterAfterAuth();
    return;
  }
  // Fallback background lookup if cache was cleared
  getDoctors().then(docs => {
    const d = docs[s.id];
    if (d && !d.disabled && d.activeDeviceId === myDev) {
      const all = getLS(K_DOCTORS, {}); all[d.id] = d; setLS(K_DOCTORS, all);
      currentDoc = d;
      enterAfterAuth();
    }
  });
})();

// ========== BALANCE HELPER ==========
function updateChartBalanceBar(p) {
  const tot = Number(p.totalDue || 0), paid = Number(p.paidAmount || 0), rem = Math.max(0, tot - paid);
  const tEl = document.getElementById('ch-bal-total');
  const pEl = document.getElementById('ch-bal-paid');
  const rEl = document.getElementById('ch-bal-rem');
  if (tEl) tEl.textContent = tot.toLocaleString('en-US');
  if (pEl) pEl.textContent = paid.toLocaleString('en-US');
  if (rEl) rEl.textContent = rem.toLocaleString('en-US');
}

// ========== PAYMENTS / INSTALLMENTS ==========
function openPaymentModal(patId) {
  const p = getLS(patKey(), []).find(x => x.id === patId);
  if (!p) return;
  const tot = Number(p.totalDue || 0), paid = Number(p.paidAmount || 0), rem = Math.max(0, tot - paid);
  document.getElementById('pay-pat-id').value = patId;
  document.getElementById('pay-pat-summary').textContent = `${p.name} — الكلي: ${tot.toLocaleString('en-US')} | المدفوع: ${paid.toLocaleString('en-US')} | المتبقي: ${rem.toLocaleString('en-US')}`;
  document.getElementById('pay-amount').value = rem > 0 ? rem : '';
  document.getElementById('pay-date').value = new Date().toISOString().slice(0, 10);
  document.getElementById('pay-note').value = '';
  document.getElementById('modal-payment').classList.remove('hidden');
}

function savePatientPayment(e) {
  e.preventDefault();
  const patId = document.getElementById('pay-pat-id').value;
  const amount = Number(document.getElementById('pay-amount').value || 0);
  const date = document.getElementById('pay-date').value;
  const note = document.getElementById('pay-note').value.trim();
  if (amount <= 0) return;
  const list = getLS(patKey(), []);
  const p = list.find(x => x.id === patId);
  if (!p) return;
  p.paidAmount = Number(p.paidAmount || 0) + amount;
  if (Number(p.totalDue || 0) < p.paidAmount) p.totalDue = p.paidAmount;
  p.payments = p.payments || [];
  p.payments.unshift({ id: 'pay_' + Date.now(), amount, date, note });
  setLS(patKey(), list);
  if (document.getElementById('pay-add-income').checked) {
    const txs = getLS(txKey(), []);
    txs.unshift({ id: 'tx_' + Date.now(), type: 'in', amount, cat: 'دفعة مريض: ' + p.name, date, note: note || 'قسط / دفعة علاجية', createdAt: Date.now() });
    setLS(txKey(), txs);
    renderFinance();
  }
  closeModal('modal-payment');
  renderPatients();
  if (activePatientId === patId) updateChartBalanceBar(p);
}

// ========== APPOINTMENTS ==========
function autoFillApptPhone() {
  const name = (document.getElementById('appt-name').value || '').trim();
  const p = getLS(patKey(), []).find(x => x.name === name);
  if (p && p.phone) document.getElementById('appt-phone').value = p.phone;
}

function setApptFilter(mode) {
  apptFilterMode = mode;
  document.getElementById('appt-flt-today').className = mode === 'today' ? 'px-3 py-1.5 rounded-xl bg-[#0B2524] text-[#E7CE98] text-[11px] font-black' : 'px-3 py-1.5 rounded-xl bg-[#EFECE3] text-[#4A5957] text-[11px] font-black';
  document.getElementById('appt-flt-all').className = mode === 'all' ? 'px-3 py-1.5 rounded-xl bg-[#0B2524] text-[#E7CE98] text-[11px] font-black' : 'px-3 py-1.5 rounded-xl bg-[#EFECE3] text-[#4A5957] text-[11px] font-black';
  renderAppointments();
}

function addAppointment(e) {
  e.preventDefault();
  const name = document.getElementById('appt-name').value.trim();
  const phone = normPhone(document.getElementById('appt-phone').value);
  if (!RE_SY_PHONE.test(phone)) { alert('يرجى إدخال رقم هاتف سوري صحيح مكوّن من 10 أرقام ويبدأ بـ 09.'); return; }
  const date = document.getElementById('appt-date').value;
  const time = document.getElementById('appt-time').value;
  const note = document.getElementById('appt-note').value.trim();
  if (!name || !date || !time) return;
  const list = getLS(apptKey(), []);
  list.unshift({ id: 'ap_' + Date.now(), name, phone, date, time, note, status: 'booked', createdAt: Date.now() });
  setLS(apptKey(), list);
  document.getElementById('appt-name').value = '';
  document.getElementById('appt-phone').value = '';
  document.getElementById('appt-note').value = '';
  renderAppointments();
}

function updateApptStatus(id, status) {
  const list = getLS(apptKey(), []);
  const a = list.find(x => x.id === id);
  if (!a) return;
  a.status = status;
  setLS(apptKey(), list);
  renderAppointments();
}

function deleteAppointment(id) {
  if (!confirm('حذف هذا الموعد؟')) return;
  setLS(apptKey(), getLS(apptKey(), []).filter(x => x.id !== id));
  renderAppointments();
}

function renderAppointments() {
  const dl = document.getElementById('appt-pat-suggestions');
  if (dl) {
    dl.innerHTML = getLS(patKey(), []).map(p => `<option value="${p.name}"></option>`).join('');
  }
  const today = new Date().toISOString().slice(0, 10);
  const all = getLS(apptKey(), []);
  const todayCount = all.filter(a => a.date === today && a.status !== 'cancelled').length;
  const tb = document.getElementById('appt-today-badge');
  if (tb) tb.textContent = `اليوم: ${todayCount} موعد`;

  const pickedDate = document.getElementById('appt-filter-date')?.value || today;
  const filtered = all.filter(a => {
    if (apptFilterMode === 'today') return a.date === today;
    if (apptFilterMode === 'date') return a.date === pickedDate;
    return true;
  }).sort((a, b) => (a.date + ' ' + a.time).localeCompare(b.date + ' ' + b.time));

  const box = document.getElementById('appt-list');
  if (!box) return;
  if (!filtered.length) {
    box.innerHTML = '<div class="atelier-card p-7 text-center text-xs font-bold text-[#8A9492]">لا توجد مواعيد مطابقة للفلتر الحالي.</div>';
    return;
  }
  const stLabels = {
    booked: { t: 'محجوز', cls: 'bg-amber-50 text-amber-800 border-amber-200' },
    done: { t: 'حضر ✓', cls: 'bg-emerald-50 text-emerald-800 border-emerald-200' },
    cancelled: { t: 'أُلغي', cls: 'bg-rose-50 text-rose-700 border-rose-200' }
  };
  box.innerHTML = filtered.map(a => {
    const st = stLabels[a.status] || stLabels.booked;
    const msg = `مرحباً ${a.name}، نذكّرك بموعدك في ${currentDoc?.clinic || 'عيادة عَاج'} مع ${currentDoc?.name || 'الطبيب'} يوم ${a.date} الساعة ${a.time}${a.note ? ' (' + a.note + ')' : ''}. نرجو تأكيد الحضور.`;
    return `<div class="atelier-card p-3 space-y-2">
      <div class="flex items-start justify-between gap-2">
        <div class="min-w-0">
          <div class="text-sm font-black text-[#0B2524] truncate">${a.name}</div>
          <div class="text-[11px] font-bold text-[#64706E]" dir="ltr">${a.date} • ${a.time}${a.note ? ' — ' + a.note : ''}</div>
        </div>
        <span class="px-2 py-0.5 rounded-full border text-[10px] font-black shrink-0 ${st.cls}">${st.t}</span>
      </div>
      <div class="flex items-center justify-between gap-1.5 flex-wrap pt-1.5 border-t border-[#EFEADF]">
        <div class="flex items-center gap-1">
          <select onchange="updateApptStatus('${a.id}', this.value)" class="px-2 py-1 rounded-lg bg-[#F6F3EC] border border-[#DDD4BF] text-[10px] font-black text-[#0B2524]">
            <option value="booked" ${a.status === 'booked' ? 'selected' : ''}>محجوز</option>
            <option value="done" ${a.status === 'done' ? 'selected' : ''}>حضر</option>
            <option value="cancelled" ${a.status === 'cancelled' ? 'selected' : ''}>أُلغي</option>
          </select>
          <a href="${waLink(a.phone, msg)}" target="_blank" rel="noopener noreferrer" class="px-2.5 py-1 rounded-lg bg-emerald-600 text-white text-[10px] font-black">💬 تذكير واتساب</a>
        </div>
        <button type="button" onclick="deleteAppointment('${a.id}')" class="px-2 py-1 rounded-lg bg-rose-50 text-rose-700 text-[10px] font-black">🗑️</button>
      </div>
    </div>`;
  }).join('');
}

// ========== PRESCRIPTION (RX) ==========
function openRxModal(patId) {
  rxPatientId = patId;
  const p = getLS(patKey(), []).find(x => x.id === patId);
  if (!p) return;
  document.getElementById('rx-clinic').textContent = currentDoc?.clinic || 'عيادة عَاج لطب الأسنان';
  document.getElementById('rx-doc').textContent = currentDoc?.name || '';
  document.getElementById('rx-date').textContent = new Date().toISOString().slice(0, 10);
  document.getElementById('rx-pat-name').textContent = p.name;
  document.getElementById('rx-pat-age').textContent = p.age ? ('العمر: ' + p.age) : '';
  document.getElementById('rx-body').value = '';
  document.getElementById('rx-notes').value = '';
  document.getElementById('modal-rx').classList.remove('hidden');
}

function closeRxModal() {
  document.body.classList.remove('printing-rx');
  closeModal('modal-rx');
}

function appendRxMed(line) {
  const ta = document.getElementById('rx-body');
  const lines = ta.value.trim() ? ta.value.trim().split('\n') : [];
  lines.push((lines.length + 1) + '. ' + line);
  ta.value = lines.join('\n');
}

function printRx() {
  document.body.classList.add('printing-rx');
  window.print();
  setTimeout(() => document.body.classList.remove('printing-rx'), 600);
}

function sendRxWhatsApp() {
  const p = getLS(patKey(), []).find(x => x.id === rxPatientId);
  if (!p) return;
  const body = document.getElementById('rx-body').value.trim();
  const notes = document.getElementById('rx-notes').value.trim();
  if (!body) return alert('اكتب الأدوية في الوصفة أولاً.');
  const msg = `وصفة طبية — ${currentDoc?.clinic || 'عيادة عَاج'}\nد. ${currentDoc?.name || ''}\nالمريض: ${p.name}\nالتاريخ: ${new Date().toISOString().slice(0, 10)}\n\n${body}${notes ? '\n\nملاحظات: ' + notes : ''}`;
  window.open(waLink(p.phone, msg), '_blank', 'noopener,noreferrer');
}

// ========== BACKUP EXPORT / IMPORT (JSON) ==========
function exportClinicBackup() {
  const payload = {
    app: 'aaj-clinic',
    version: 2,
    doctorId: currentDoc?.id || 'local',
    doctorName: currentDoc?.name || '',
    clinic: currentDoc?.clinic || '',
    exportedAt: new Date().toISOString(),
    transactions: getLS(txKey(), []),
    patients: getLS(patKey(), []),
    appointments: getLS(apptKey(), [])
  };
  const blob = new Blob([JSON.stringify(payload, null, 2)], { type: 'application/json' });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = `aaj-backup-${currentDoc?.id || 'clinic'}-${new Date().toISOString().slice(0, 10)}.json`;
  a.click();
  URL.revokeObjectURL(a.href);
  showBox('backup-msg', 'تم تصدير النسخة الاحتياطية بنجاح ✓', true);
}

function importClinicBackup(event) {
  const file = event.target.files && event.target.files[0];
  if (!file) return;
  const reader = new FileReader();
  reader.onload = () => {
    try {
      const data = JSON.parse(String(reader.result || '{}'));
      if (data.app !== 'aaj-clinic') throw new Error('invalid');
      if (!confirm('سيتم استبدال بيانات المرضى والمصاريف والمواعيد الحالية بهذه النسخة الاحتياطية. متابعة؟')) return;
      if (Array.isArray(data.transactions)) setLS(txKey(), data.transactions);
      if (Array.isArray(data.patients)) setLS(patKey(), data.patients);
      if (Array.isArray(data.appointments)) setLS(apptKey(), data.appointments);
      renderFinance();
      if (patientsUnlocked) renderPatients();
      renderAppointments();
      showBox('backup-msg', 'تم استيراد النسخة الاحتياطية واستعادة البيانات بنجاح ✓', true);
    } catch {
      showBox('backup-msg', 'ملف النسخة الاحتياطية غير صالح.', false);
    } finally {
      event.target.value = '';
    }
  };
  reader.readAsText(file);
}


// ========== INSTANT OFFLINE GATE ==========
(function initOfflineGate() {
  function ensureGate() {
    if (document.getElementById('aaj-offline-gate')) return;
    const g = document.createElement('div');
    g.id = 'aaj-offline-gate';
    g.innerHTML =
      '<div id="aaj-offline-card">' +
        '<div id="aaj-offline-icon">📡</div>' +
        '<h2 id="aaj-offline-title">لا يوجد اتصال بالإنترنت</h2>' +
        '<p id="aaj-offline-desc">يتطلب تطبيق عَاج اتصالاً نشطاً بالإنترنت للمتابعة ومزامنة البيانات بأمان. يرجى تفعيل الواي فاي أو بيانات الهاتف ثم إعادة المحاولة.</p>' +
        '<button id="aaj-offline-btn" type="button">🔄 إعادة المحاولة الآن</button>' +
        '<div id="aaj-offline-status"></div>' +
      '</div>';
    document.body.appendChild(g);
    document.getElementById('aaj-offline-btn').addEventListener('click', function () {
      var st = document.getElementById('aaj-offline-status');
      if (navigator.onLine) {
        st.textContent = '';
        g.classList.remove('show');
      } else {
        st.textContent = 'ما زال الاتصال غير متوفر — تحقق من الشبكة.';
      }
    });
  }
  function syncOnlineState() {
    ensureGate();
    var g = document.getElementById('aaj-offline-gate');
    var st = document.getElementById('aaj-offline-status');
    if (navigator.onLine) {
      g.classList.remove('show');
      if (st) st.textContent = '';
    } else {
      g.classList.add('show');
    }
  }
  window.addEventListener('online', syncOnlineState);
  window.addEventListener('offline', syncOnlineState);
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', syncOnlineState);
  } else {
    syncOnlineState();
  }
})();

// Register Service Worker for instant cached startup
if ('serviceWorker' in navigator && location.protocol.startsWith('http')) {
  window.addEventListener('load', function () {
    navigator.serviceWorker.register('./sw.js').catch(function () {});
  });
}


// Hide instant branded splash the moment app is mounted
(function hideAajSplash() {
  var sp = document.getElementById('aaj-splash');
  if (!sp) return;
  sp.classList.add('hide');
  setTimeout(function () { if (sp && sp.parentNode) sp.parentNode.removeChild(sp); }, 230);
})();


// ========== PATIENT ACCOUNT STATEMENT ==========
let stmtPatientId = null;
function openStatementModal(patId) {
  stmtPatientId = patId;
  const p = getLS(patKey(), []).find(x => x.id === patId);
  if (!p) return;
  const tot = Number(p.totalDue || 0), paid = Number(p.paidAmount || 0), rem = Math.max(0, tot - paid);
  document.getElementById('stmt-clinic').textContent = currentDoc?.clinic || 'عيادة عَاج لطب الأسنان';
  document.getElementById('stmt-doc').textContent = currentDoc?.name || '';
  document.getElementById('stmt-date').textContent = new Date().toISOString().slice(0, 10);
  document.getElementById('stmt-pat-name').textContent = p.name;
  document.getElementById('stmt-pat-phone').textContent = p.phone || '';
  document.getElementById('stmt-total').textContent = tot.toLocaleString('en-US');
  document.getElementById('stmt-paid').textContent = paid.toLocaleString('en-US');
  document.getElementById('stmt-rem').textContent = rem.toLocaleString('en-US');

  const hBox = document.getElementById('stmt-history');
  const hist = p.history || [];
  hBox.innerHTML = hist.length
    ? hist.map(h => `<div class="px-3 py-2 flex items-center justify-between gap-2"><div><div class="font-black text-[#0B2524]">السن #${h.tooth} — ${TOOTH_STATUSES[h.status]?.label || h.status}</div><div class="text-[10px] font-bold text-[#64706E]">${h.date || ''}${h.note ? ' • ' + h.note : ''}</div></div><span class="font-black text-[#0B2524]">${h.cost ? Number(h.cost).toLocaleString('en-US') : '—'}</span></div>`).join('')
    : '<div class="px-3 py-3 text-center text-[#8A9492] font-bold">لا توجد إجراءات مسجّلة.</div>';

  const pBox = document.getElementById('stmt-payments');
  const pays = p.payments || [];
  pBox.innerHTML = pays.length
    ? pays.map(pay => `<div class="px-3 py-2 flex items-center justify-between gap-2"><div><div class="font-black text-emerald-800">${pay.note || 'دفعة / قسط'}</div><div class="text-[10px] font-bold text-[#64706E]">${pay.date || ''}</div></div><span class="font-black text-emerald-700">+${Number(pay.amount || 0).toLocaleString('en-US')}</span></div>`).join('')
    : '<div class="px-3 py-3 text-center text-[#8A9492] font-bold">لا توجد دفعات مفصّلة مسجّلة.</div>';

  document.getElementById('modal-statement').classList.remove('hidden');
}

function closeStatementModal() {
  document.body.classList.remove('printing-stmt');
  closeModal('modal-statement');
}

function printStatement() {
  document.body.classList.add('printing-stmt');
  window.print();
  setTimeout(() => document.body.classList.remove('printing-stmt'), 600);
}

function sendStatementWhatsApp() {
  const p = getLS(patKey(), []).find(x => x.id === stmtPatientId);
  if (!p) return;
  const tot = Number(p.totalDue || 0), paid = Number(p.paidAmount || 0), rem = Math.max(0, tot - paid);
  const msg = `كشف حساب — ${currentDoc?.clinic || 'عيادة عَاج'}\nالمريض: ${p.name}\nالتاريخ: ${new Date().toISOString().slice(0, 10)}\n• المبلغ المتفق عليه: ${tot.toLocaleString('en-US')}\n• المدفوع: ${paid.toLocaleString('en-US')}\n• المتبقي: ${rem.toLocaleString('en-US')}\nشكراً لتعاونكم.`;
  window.open(waLink(p.phone, msg), '_blank', 'noopener,noreferrer');
}

// ========== PATIENT X-RAY & BEFORE/AFTER PHOTOS ==========
const MEDIA_LABELS = { xray: '🩻 أشعة', before: '📷 قبل العلاج', after: '✨ بعد العلاج' };

function renderPatientMedia(p) {
  const grid = document.getElementById('ch-media-grid');
  const cnt = document.getElementById('ch-media-count');
  if (!grid) return;
  const items = p.media || [];
  if (cnt) cnt.textContent = items.length + ' صورة';
  if (!items.length) {
    grid.innerHTML = '<div class="col-span-full py-4 text-center text-[11px] font-bold text-[#8A9492]">لا توجد صور مضافة بعد لهذا المريض.</div>';
    return;
  }
  grid.innerHTML = items.map(m => {
    const lbl = MEDIA_LABELS[m.type] || 'صورة';
    const cap = `${lbl}${m.note ? ' — ' + m.note : ''} (${m.date || ''})`;
    return `<div class="rounded-xl overflow-hidden border border-[#DDD4BF] bg-[#F6F3EC] flex flex-col">
      <button type="button" onclick="openMediaLightbox('${m.id}')" class="block w-full aspect-[4/3] bg-black/5 overflow-hidden">
        <img src="${m.src}" alt="${lbl}" loading="lazy" class="w-full h-full object-cover" />
      </button>
      <div class="p-1.5 flex items-center justify-between gap-1 text-[10px] font-bold">
        <div class="min-w-0">
          <div class="font-black text-[#0B2524] truncate">${lbl}</div>
          <div class="text-[#64706E] truncate">${m.note || m.date || ''}</div>
        </div>
        <button type="button" onclick="deletePatientMedia('${m.id}')" class="p-1 text-rose-700 shrink-0" title="حذف">🗑️</button>
      </div>
    </div>`;
  }).join('');
}

function addPatientMediaFile(event) {
  const file = event.target.files && event.target.files[0];
  if (!file || !activePatientId) return;
  const reader = new FileReader();
  reader.onload = () => {
    const img = new Image();
    img.onload = () => {
      const maxDim = 900;
      let w = img.width, h = img.height;
      if (w > maxDim || h > maxDim) {
        const ratio = Math.min(maxDim / w, maxDim / h);
        w = Math.round(w * ratio); h = Math.round(h * ratio);
      }
      const cv = document.createElement('canvas');
      cv.width = w; cv.height = h;
      cv.getContext('2d').drawImage(img, 0, 0, w, h);
      const dataUrl = cv.toDataURL('image/jpeg', 0.72);
      savePatientMediaItem(dataUrl);
    };
    img.src = String(reader.result || '');
  };
  reader.readAsDataURL(file);
  event.target.value = '';
}

function addPatientMediaUrl() {
  if (!activePatientId) return;
  const url = (prompt('الصق رابط الصورة المباشر (https://...):') || '').trim();
  if (!url || !/^https?:\/\//i.test(url)) return;
  savePatientMediaItem(url);
}

function savePatientMediaItem(src) {
  const list = getLS(patKey(), []);
  const p = list.find(x => x.id === activePatientId);
  if (!p) return;
  const type = document.getElementById('med-type')?.value || 'xray';
  const note = (document.getElementById('med-note')?.value || '').trim();
  p.media = p.media || [];
  p.media.unshift({ id: 'md_' + Date.now(), type, note, date: new Date().toISOString().slice(0, 10), src });
  try {
    setLS(patKey(), list);
    if (document.getElementById('med-note')) document.getElementById('med-note').value = '';
    renderPatientMedia(p);
  } catch {
    alert('الذاكرة المحلية ممتلئة — احذف بعض الصور القديمة أو استخدم رابط صورة.');
  }
}

function deletePatientMedia(mediaId) {
  if (!confirm('حذف هذه الصورة؟')) return;
  const list = getLS(patKey(), []);
  const p = list.find(x => x.id === activePatientId);
  if (!p) return;
  p.media = (p.media || []).filter(x => x.id !== mediaId);
  setLS(patKey(), list);
  renderPatientMedia(p);
}

function openMediaLightbox(mediaId) {
  const p = getLS(patKey(), []).find(x => x.id === activePatientId);
  const item = p && (p.media || []).find(x => x.id === mediaId);
  if (!item) return;
  document.getElementById('img-view-src').src = item.src;
  const lbl = MEDIA_LABELS[item.type] || 'صورة';
  document.getElementById('img-view-cap').textContent = `${lbl}${item.note ? ' — ' + item.note : ''} (${item.date || ''})`;
  document.getElementById('modal-img-view').classList.remove('hidden');
}

// ========== IN-APP ACCOUNT DELETION (GOOGLE PLAY POLICY) ==========
function openDeleteSelfModal() {
  document.getElementById('del-self-pass').value = '';
  document.getElementById('del-self-err').classList.add('hidden');
  document.getElementById('modal-del-self').classList.remove('hidden');
}

async function confirmDeleteMyAccount(e) {
  e.preventDefault();
  const pass = document.getElementById('del-self-pass').value.trim();
  const err = document.getElementById('del-self-err');
  if (!currentDoc || pass !== String(currentDoc.pass || '')) {
    err.textContent = 'كلمة المرور غير صحيحة.';
    err.classList.remove('hidden');
    return;
  }
  const id = currentDoc.id;
  if (db) {
    try { await db.collection('smilecare_doctors').doc(id).delete(); } catch {}
  }
  try {
    const all = getLS(K_DOCTORS, {}); delete all[id]; setLS(K_DOCTORS, all);
    localStorage.removeItem(txKey());
    localStorage.removeItem(patKey());
    localStorage.removeItem(apptKey());
  } catch {}
  closeModal('modal-del-self');
  logoutDoctor();
}
