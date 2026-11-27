const $ = (selector) => document.querySelector(selector);
let destinations = [], editingId = null, activeId = null, photoVersion = Date.now();
let isAdmin = false, setupRequired = false;
let pendingDelete = null, deleting = false;
let selectedCategory = 'all';
const money = new Intl.NumberFormat('en-PH', {style:'currency', currency:'PHP', maximumFractionDigits:2});
const escapeHTML = (value) => String(value).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const tourismFields = [['address','Address'],['directions','How to get there'],['opening_hours','Opening hours'],['entrance_fee','Entrance fees'],['contact_details','Contact details']];
const photoURL = row => `${row.photo}&v=${photoVersion}`;
let previewObjectURL = null, savedPhotoURL = '', toastTimer;

function notifySaved(name) {
  clearTimeout(toastTimer);
  $('#toast').hidden = false;
  $('#toast-message').textContent = `Destination saved: ${name}`;
  toastTimer = setTimeout(dismissToast, 8000);
}

function dismissToast() {
  clearTimeout(toastTimer);
  $('#toast').hidden = true;
  $('#toast-message').textContent = '';
}

function clearPreview() {
  if (previewObjectURL) URL.revokeObjectURL(previewObjectURL);
  previewObjectURL = null;
  $('#preview-image').removeAttribute('src');
  $('#photo-preview').hidden = true;
}

function validatePhoto(file) {
  if (file.size > 10000000) throw new Error('Choose a photo smaller than 10 MB.');
  if (!['image/jpeg','image/png','image/gif','image/bmp'].includes(file.type)) throw new Error('Choose a JPG, PNG, GIF, or BMP photo.');
}

function updatePreview() {
  clearPreview();
  const input = $('#image'), file = input.files[0];
  input.setCustomValidity('');
  $('#form-error').textContent = '';
  let source = $('#remove-photo').checked ? '' : savedPhotoURL;
  let caption = 'Current photo';
  if (file) {
    try { validatePhoto(file); }
    catch (error) {
      input.setCustomValidity(error.message);
      $('#form-error').textContent = error.message;
      return;
    }
    previewObjectURL = URL.createObjectURL(file);
    source = previewObjectURL;
    caption = `Selected: ${file.name} — saved when you click Save destination.`;
  }
  if (source) {
    $('#preview-image').src = source;
    $('#preview-caption').textContent = caption;
    $('#photo-preview').hidden = false;
  }
}

async function load() {
  const response = await fetch('/api/destinations');
  if (!response.ok) throw new Error('Could not load destinations. Check that the Prolog server is running.');
  const data = await response.json();
  destinations = data.destinations;
  if ($('#edit-category').options.length === 0) {
    for (const category of data.categories) {
      const label = category[0].toUpperCase() + category.slice(1);
      $('#edit-category').add(new Option(label, category));
    }
  }
  const categoryLabels = {all:'All',beach:'Beaches',nature:'Nature',heritage:'Heritage',city:'City',adventure:'Adventure'};
  $('#category-buttons').innerHTML = ['all', ...data.categories].map(value => '<button type="button" class="category-button" data-category="' + escapeHTML(value) + '" aria-pressed="false">' + escapeHTML(categoryLabels[value] || value) + '</button>').join('');
  render();
}

function render() {
  const query = $('#query').value.trim().toLowerCase(), category = selectedCategory;
  $('#category-buttons').querySelectorAll('[data-category]').forEach(button => button.setAttribute('aria-pressed', String(button.dataset.category === category)));
  const budget = $('#budget').value === '' ? Infinity : Number($('#budget').value);
  const rows = destinations.filter(r => `${r.name} ${r.province} ${r.category} ${r.description} ${r.address || ''} ${r.directions || ''}`.toLowerCase().includes(query) && (category === 'all' || r.category === category) && r.budget <= budget);
  const sort = $('#sort').value;
  const byName = (a, b) => a.name.localeCompare(b.name, 'en', {sensitivity:'base', numeric:true});
  rows.sort((a, b) => {
    if (sort === 'budget-asc') return a.budget - b.budget || byName(a, b);
    if (sort === 'budget-desc') return b.budget - a.budget || byName(a, b);
    return sort === 'name-desc' ? byName(b, a) : byName(a, b);
  });
  $('#count').textContent = `${rows.length} destination${rows.length === 1 ? '' : 's'} to discover`;
  $('#empty').hidden = rows.length !== 0;
  $('#cards').innerHTML = rows.map(r => `<article class="card"><div class="card-cover">${r.photo ? `<img src="${photoURL(r)}" alt="${escapeHTML(r.name)}" loading="lazy">` : '<span class="placeholder" aria-label="No photo">✳</span>'}<span class="tag">${escapeHTML(r.category)}</span></div><div class="card-body"><p class="location">${escapeHTML(r.province)} · Philippines</p><h3>${escapeHTML(r.name)}</h3><p class="description">${escapeHTML(r.description)}</p><div class="card-bottom"><span class="price">${money.format(r.budget)}<small>sample budget / person / day</small></span><button class="view" data-view="${r.id}" aria-label="View ${escapeHTML(r.name)}">View details</button></div></div></article>`).join('');
  $('#cards').querySelectorAll('img').forEach(img => img.addEventListener('error', () => { img.replaceWith(Object.assign(document.createElement('span'), {className:'placeholder', textContent:'✳', title:'Photo unavailable'})); }));
}

function visitorInformation(row, title, fields) {
  return '<section class="visitor-information detail-section" aria-label="' + title + '"><h3>' + title + '</h3><dl>' + fields.map(([key, label]) => {
    const value = row[key]?.trim();
    return '<div><dt>' + label + '</dt><dd' + (value ? '' : ' class="muted"') + '>' + escapeHTML(value || 'Not provided') + '</dd></div>';
  }).join('') + '</dl></section>';
}

function showDetails(id) {
  const r = destinations.find(row => row.id === id); if (!r) return;
  activeId = id;
  $('#detail-content').innerHTML = `${r.photo ? `<img class="detail-photo" src="${photoURL(r)}" alt="${escapeHTML(r.name)}" tabindex="0" role="button" aria-label="Enlarge photo of ${escapeHTML(r.name)}">` : ''}<div class="detail-heading"><p class="eyebrow">${escapeHTML(r.category)} / ${escapeHTML(r.province)}</p><h2>${escapeHTML(r.name)}</h2></div><section class="detail-section" aria-label="About"><h3>About</h3><p class="detail-text">${escapeHTML(r.description)}</p><div class="detail-meta"><div><small>Sample daily budget</small><strong>${money.format(r.budget)} / person</strong></div><div><small>Suggested timing</small><strong>${escapeHTML(r.best_time)}</strong></div></div></section>${visitorInformation(r, 'Getting there', tourismFields.slice(0,2))}${visitorInformation(r, 'Visitor information', [...tourismFields.slice(2), ['tips','Visitor tips']])}<p class="muted">Verify current prices, access, and conditions before travel.</p>${isAdmin ? '<div class="form-actions"><button class="secondary danger" id="delete">Delete destination</button><button class="primary" id="edit">Edit destination</button></div>' : ''}`;
  if (isAdmin) {
  $('#edit').onclick = () => { $('#details').close(); openEditor(r); };
  $('#delete').onclick = () => openDelete(r);
  }
  const photo = $('.detail-photo');
  if (photo) {
    const enlarge = () => { $('#full-photo').src = photoURL(r); $('#full-photo').alt = r.name; $('#photo-viewer').showModal(); };
    photo.onclick = enlarge;
    photo.onkeydown = event => { if (['Enter',' '].includes(event.key)) {event.preventDefault(); enlarge();} };
  }
  if (!$('#details').open) $('#details').showModal();
}

function openEditor(row) {
  if (!isAdmin) { openLogin(); return; }
  editingId = row?.id ?? null;
  $('#destination-form').reset(); $('#form-error').textContent = '';
  $('#form-title').textContent = row ? 'Edit destination' : 'Add a new discovery';
  for (const name of ['name','province','category','budget','description','best_time','tips']) {
    if (row) $('#destination-form').elements[name].value = row[name];
  }
  for (const [key] of tourismFields) $('#destination-form').elements[key].value = row?.[key] || '';
  $('#remove-photo').parentElement.hidden = !row?.photo;
  savedPhotoURL = row?.photo ? photoURL(row) : '';
  updatePreview();
  $('#editor').showModal();
}

function openDelete(row) {
  if (!isAdmin || deleting) return;
  pendingDelete = row;
  $('#delete-name').textContent = row.name;
  $('#delete-error').textContent = '';
  $('#delete-dialog').showModal();
  $('#delete-cancel').focus();
}

$('#delete-dialog').addEventListener('cancel', event => {
  if (deleting) event.preventDefault();
});
$('#delete-dialog').addEventListener('close', () => { pendingDelete = null; });
$('#delete-confirm').onclick = async () => {
  if (!isAdmin || !pendingDelete || deleting) return;
  const row = pendingDelete;
  deleting = true;
  $('#delete-confirm').disabled = true;
  $('#delete-cancel').disabled = true;
  $('#delete-confirm').textContent = 'Deleting…';
  $('#delete-error').textContent = '';
  try {
    await mutate({action:'delete', id:row.id});
    $('#delete-dialog').close();
    $('#details').close();
    // Remove the deleted card immediately, even if reloading fails.
    destinations = destinations.filter(item => item.id !== row.id);
    render();
    $('#status').textContent = '';
    await load();
  } catch (error) {
    if ($('#delete-dialog').open) $('#delete-error').textContent = error.message;
    else $('#status').textContent = error.message;
  } finally {
    deleting = false;
    $('#delete-confirm').disabled = false;
    $('#delete-cancel').disabled = false;
    $('#delete-confirm').textContent = 'Delete destination';
  }
};

$('#category-buttons').onclick = event => {
  const button = event.target.closest('[data-category]');
  if (!button) return;
  selectedCategory = button.dataset.category;
  $('#status').textContent = '';
  render();
};

async function mutate(body) {
  const response = await fetch('/api/destinations', {method:'POST', headers:{'Content-Type':'application/json','X-Tourism-Client':'lakbay'}, body:JSON.stringify(body)});
  const result = await response.json();
  if (response.status === 401) { applyAccess({role:'tourist'}); }
  if (!response.ok) throw new Error(result.error || 'Unable to save changes.');
  photoVersion = Date.now();
}

$('#destination-form').addEventListener('submit', async event => {
  event.preventDefault(); $('#form-error').textContent = '';
  $('#save').disabled = true;
  try {
    const body = Object.fromEntries(new FormData(event.target));
    for (const key of ['name','province','description','best_time','tips']) {
      body[key] = body[key].trim(); if (!body[key]) throw new Error('Please complete all required text fields.');
    }
    for (const [key] of tourismFields) body[key] = body[key].trim();
    body.action = 'save'; body.id = editingId; body.budget = Number(body.budget);
    body.remove_photo = $('#remove-photo').checked;
    const file = $('#image').files[0];
    if (file) {
      validatePhoto(file);
      body.image = await new Promise((resolve,reject) => { const reader = new FileReader(); reader.onload = () => resolve(reader.result); reader.onerror = () => reject(new Error('Could not read this photo.')); reader.readAsDataURL(file); });
    }
    await mutate(body); $('#editor').close(); $('#filters').reset();
    $('#status').textContent = '';
    notifySaved(body.name);
    await load();
  } catch (error) { if ($('#editor').open) $('#form-error').textContent = error.message; else $('#status').textContent = error.message; }
  finally { $('#save').disabled = false; }
});

$('#cards').onclick = event => { const button = event.target.closest('[data-view]'); if (button) showDetails(Number(button.dataset.view)); };
$('#add').onclick = () => openEditor();
$('#sort').onchange = render;
$('#dismiss-toast').onclick = dismissToast;
$('#image').onchange = () => {
  if ($('#image').files.length) $('#remove-photo').checked = false;
  updatePreview();
};
$('#remove-photo').onchange = () => {
  if ($('#remove-photo').checked) $('#image').value = '';
  updatePreview();
};
$('#preview-image').onerror = () => {
  $('#photo-preview').hidden = true;
  if ($('#image').files.length) {
    const message = 'This photo could not be opened. Choose another image.';
    $('#image').setCustomValidity(message);
    $('#form-error').textContent = message;
  } else {
    $('#form-error').textContent = 'Current photo is unavailable. You can choose a replacement.';
  }
};
$('#editor').addEventListener('close', clearPreview);
document.querySelectorAll('[data-close]').forEach(button => button.onclick = () => $(`#${button.dataset.close}`).close());
$('#filters').onsubmit = event => { event.preventDefault(); render(); };
$('#filters').oninput = () => { $('#status').textContent = ''; render(); };
$('#filters').onreset = () => { selectedCategory = 'all'; $('#status').textContent = ''; setTimeout(render, 0); };
load().catch(error => { $('#status').textContent = error.message; $('#count').textContent = 'Directory unavailable'; });

function applyAccess(state) {
  isAdmin = state.role === 'admin';
  setupRequired = Boolean(state.setup_required);
  $('#admin-banner').hidden = !isAdmin;
  $('#admin-message').textContent = isAdmin ? 'Signed in as ' + state.username + '. You can add, edit, and delete destinations.' : '';
  if (!isAdmin && $('#delete-dialog').open) $('#delete-dialog').close();
  $('#add').hidden = !isAdmin;
  $('#logout').hidden = !isAdmin;
  $('#login').hidden = isAdmin;
  $('#access-label').textContent = isAdmin ? 'Admin: ' + state.username : 'Tourist access';
  if (!isAdmin && $('#editor').open) $('#editor').close();
  if ($('#details').open) showDetails(activeId);
}
async function authRequest(body) {
  const options = body ? {method:'POST',headers:{'Content-Type':'application/json','X-Tourism-Client':'lakbay'},body:JSON.stringify(body)} : {cache:'no-store'};
  const response = await fetch('/api/auth',options);
  const state = await response.json();
  if (!response.ok) throw new Error(state.error || 'Login service unavailable.');
  applyAccess(state);
}
async function openLogin() {
  $('#login-form').reset(); $('#login-error').textContent = '';
  try { await authRequest(); } catch (error) { $('#status').textContent = error.message; return; }
  if (isAdmin) return;
  $('#setup-code-label').hidden = !setupRequired;
  $('#setup-code').required = setupRequired;
  $('#password').minLength = setupRequired ? 12 : 1;
  $('#password').autocomplete = setupRequired ? 'new-password' : 'current-password';
  $('#login-title').textContent = setupRequired ? 'Create admin account' : 'Admin login';
  $('#login-submit').textContent = setupRequired ? 'Create account' : 'Log in';
  $('#login-help').textContent = setupRequired ? 'Enter the setup code from the Prolog server terminal, then choose a username and a password of at least 12 characters.' : 'Tourists can explore destinations without an account.';
  $('#login-dialog').showModal();
}
$('#login').onclick = openLogin;
$('#login-form').addEventListener('submit', async event => {
  event.preventDefault(); $('#login-submit').disabled = true; $('#login-error').textContent = '';
  try {
    await authRequest({action:setupRequired ? 'setup' : 'login',username:$('#username').value,password:$('#password').value,code:$('#setup-code').value.trim()});
    $('#login-dialog').close(); $('#status').textContent = '';
  } catch (error) { $('#login-error').textContent = error.message; }
  finally { $('#password').value = ''; $('#login-submit').disabled = false; }
});
$('#login-dialog').addEventListener('close', () => $('#login-form').reset());
$('#logout').onclick = async () => {
  $('#logout').disabled = true;
  try { await authRequest({action:'logout'}); dismissToast(); }
  catch (error) { $('#status').textContent = error.message; }
  finally { $('#logout').disabled = false; }
};
authRequest().catch(error => { $('#status').textContent = error.message; });
