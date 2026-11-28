const $=s=>document.querySelector(s),$$=s=>[...document.querySelectorAll(s)];
const norm=s=>s.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
let filter=0,selected={};try{selected=JSON.parse(localStorage.getItem('jg-selection')||'{}')}catch{};
const rows=$$('.songs li'),blocks=$$('.artist');
// UI only: a future real service must supply availability and handle submission.
// Unknown is intentional; do not claim requests are open before integration.
let requestAvailability='unknown';
const unspecifiedArtists=new Set(['Bailable','Bailable mexicano','Virgen Guadalupe','Segunda voz','Banda','Navidad','Popurrís','Cumpleaños','Madres','Padres','Merengues','Música llanera','Salsa','Bachata','Rancheras · sin artista indicado']);
const songCatalog=new Map(rows.map(row=>{const block=row.closest('.artist'),heading=block.querySelector('h3').textContent.trim();return [row.dataset.id,{title:row.querySelector('button').dataset.title,artist:heading==='De mi autoría'?'Jorge García':unspecifiedArtists.has(heading)?'Artista no indicado · '+heading:heading.replace(/^Vallenatos · /,'')}]}));
if(!selected||typeof selected!=='object'||Array.isArray(selected))selected={};
selected=Object.fromEntries(Object.keys(selected).filter(id=>songCatalog.has(id)).map(id=>[id,songCatalog.get(id).title]));
function setRequestAvailability(state){
 if(!['open','closed','unknown'].includes(state))throw new TypeError('Estado de disponibilidad no válido');
 requestAvailability=state;
 const text=state==='closed'?'Actualmente no se están recibiendo peticiones. Puedes seguir consultando el repertorio.':state==='open'?'Solicitudes abiertas. El envío estará disponible cuando se complete la conexión.':'El envío de solicitudes todavía no está disponible. Puedes explorar el repertorio y preparar tu selección.';
 $('#request-availability').textContent=text;
 $('#request-note').textContent=state==='closed'?text:'El envío todavía no está disponible. Tu selección se conserva en este dispositivo.';
 rows.forEach(r=>r.querySelector('button').disabled=state==='closed');
 $('#send-request').disabled=true; // Enable only with a real submission service.
}
window.jorgeRequestsUI=Object.freeze({setAvailability:setRequestAvailability});

function apply(){const q=norm($('#search').value.trim());let count=0;blocks.forEach(b=>{let n=0;b.querySelectorAll('li').forEach(r=>{r.hidden=!(filter===0||+b.dataset.category===filter)||!r.dataset.search.includes(q);if(!r.hidden)n++});b.hidden=!n;count+=n});$('#results').textContent=`${count} ${count===1?'entrada':'entradas'} en el repertorio`;$('#empty').hidden=count>0;$$('[data-filter]').forEach(b=>b.setAttribute('aria-pressed',String(+b.dataset.filter===filter)))}
$('#search').addEventListener('input',apply);$$('[data-filter]').forEach(b=>b.onclick=()=>{filter=+b.dataset.filter;apply()});$('#clear').onclick=()=>{filter=0;$('#search').value='';apply();$('#search').focus()};
function author(){filter=0;$('#search').value='';apply()}$('#author-link').addEventListener('click',author);$('#hero-author').addEventListener('click',author);
function update(){rows.forEach(r=>{const b=r.querySelector('button'),on=!!selected[r.dataset.id];b.textContent=on?'✓':'+';b.setAttribute('aria-pressed',String(on));b.setAttribute('aria-label',`${on?'Quitar':'Añadir'} ${b.dataset.title} ${on?'de':'a'} mi selección`)});$$('.selected-count').forEach(c=>c.textContent=Object.keys(selected).length);try{localStorage.setItem('jg-selection',JSON.stringify(selected))}catch{}renderSelection()}
let timer;function toast(t){$('.toast').textContent=t;$('.toast').classList.add('show');clearTimeout(timer);timer=setTimeout(()=>$('.toast').classList.remove('show'),2200)}
rows.forEach(r=>r.querySelector('button').onclick=()=>{if(requestAvailability==='closed')return;let id=r.dataset.id;if(selected[id]){delete selected[id];toast('Canción retirada de tu selección')}else{selected[id]=r.querySelector('button').dataset.title;toast('Canción añadida a tu selección')}update()});
function renderSelection(){const list=$('#selection-list');list.replaceChildren();Object.entries(selected).forEach(([id,title])=>{const li=document.createElement('li'),span=document.createElement('span'),btn=document.createElement('button');const titleNode=document.createElement('strong'),artistNode=document.createElement('small');titleNode.textContent=title;artistNode.textContent=songCatalog.get(id).artist;span.className='selected-song';span.append(titleNode,artistNode);btn.textContent='Quitar';btn.setAttribute('aria-label','Quitar '+title);btn.onclick=()=>{delete selected[id];update()};li.append(span,btn);list.append(li)});if(!Object.keys(selected).length){let li=document.createElement('li');li.textContent='Aún no has elegido canciones. Añade tus favoritas con el botón +.';list.append(li)}$('#copy').disabled=!Object.keys(selected).length;$('#reset').disabled=!Object.keys(selected).length;$('#copy-status').textContent='';$('#copy-fallback').hidden=true}
$('.selection-open').onclick=()=>$('#selection').showModal();$('#close').onclick=()=>$('#selection').close();$('#selection').addEventListener('click',e=>{if(e.target===$('#selection')){const r=e.target.getBoundingClientRect();if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)e.target.close()}});$('#reset').onclick=()=>{selected={};update()};$('#copy').onclick=async()=>{const text='Mi selección — Jorge García, El Mariachi\n\n'+Object.keys(selected).map(id=>'• '+songCatalog.get(id).title+' — '+songCatalog.get(id).artist).join('\n');try{await navigator.clipboard.writeText(text);$('#copy-status').textContent='Selección copiada.'}catch{$('#copy-status').textContent='Puedes copiar tu selección desde este campo:';$('#copy-fallback').hidden=false;$('#copy-fallback').value=text;$('#copy-fallback').focus();$('#copy-fallback').select()}};update();
if('IntersectionObserver' in window){const observer=new IntersectionObserver(entries=>entries.forEach(e=>{if(e.isIntersecting){e.target.classList.add('revealed');observer.unobserve(e.target)}}),{threshold:.05});blocks.forEach(b=>observer.observe(b))}

setRequestAvailability('unknown');
$('#request-form').addEventListener('submit',event=>{
 event.preventDefault();
 // No network, fake receipt, timers or success transition before real integration.
 const error=$('#request-error');
 error.textContent=requestAvailability==='closed'?'Actualmente no se están recibiendo peticiones.':'No se ha enviado ninguna solicitud: el servicio de envío aún no está conectado.';
 error.hidden=false;
});
$('#request-name').addEventListener('input',()=>$('#request-name').setCustomValidity($('#request-name').value.trim()?'':'Escribe tu nombre.'));
