const $=s=>document.querySelector(s),$$=s=>[...document.querySelectorAll(s)];
const norm=s=>s.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
let filter=0,selected={};try{selected=JSON.parse(localStorage.getItem('jg-selection')||'{}')}catch{};
const rows=$$('.songs li'),blocks=$$('.artist');
// Disponibilidad real: se lee de Supabase (tabla settings). Mientras no se confirme, el envío queda bloqueado.
let requestAvailability='loading',sending=false;
const cfg=window.JG_SUPABASE,db=cfg&&window.supabase&&typeof window.supabase.createClient==='function'?window.supabase.createClient(cfg.url,cfg.publishableKey,{auth:{persistSession:false,autoRefreshToken:false,detectSessionInUrl:false}}):null;
const unspecifiedArtists=new Set(['Bailable','Bailable mexicano','Virgen Guadalupe','Segunda voz','Banda','Navidad','Popurrís','Cumpleaños','Madres','Padres','Merengues','Música llanera','Salsa','Bachata','Rancheras · sin artista indicado']);
const songCatalog=new Map(rows.map(row=>{const block=row.closest('.artist'),heading=block.querySelector('h3').textContent.trim();return [row.dataset.id,{title:row.querySelector('button').dataset.title,artist:heading==='De mi autoría'?'Jorge García':unspecifiedArtists.has(heading)?'Artista no indicado · '+heading:heading.replace(/^Vallenatos · /,'')}]}));
if(!selected||typeof selected!=='object'||Array.isArray(selected))selected={};
selected=Object.fromEntries(Object.keys(selected).filter(id=>songCatalog.has(id)).map(id=>[id,songCatalog.get(id).title]));
const availabilityText={
 loading:['Comprobando la recepción de solicitudes…','Comprobando la recepción de solicitudes…'],
 open:['Solicitudes abiertas. Elige tus canciones y envíalas desde «Mi selección».','Escribe tu nombre y envía tu selección.'],
 closed:['Actualmente no se están recibiendo peticiones. Puedes seguir consultando el repertorio.','Actualmente no se están recibiendo peticiones. Tu selección se conserva en este dispositivo.'],
 unknown:['No se pudo comprobar la recepción de solicitudes. Puedes explorar el repertorio y preparar tu selección.','No se pudo comprobar la recepción. Tu selección se conserva en este dispositivo.']
};
function setRequestAvailability(state){
 if(!availabilityText[state])throw new TypeError('Estado de disponibilidad no válido');
 requestAvailability=state;
 $('#request-availability').textContent=availabilityText[state][0];
 $('#request-note').textContent=availabilityText[state][1];
 rows.forEach(r=>r.querySelector('button').disabled=state==='closed');
 refreshSendState();
}
function refreshSendState(){$('#send-request').disabled=sending||requestAvailability!=='open'||!Object.keys(selected).length}
async function loadAvailability(){
 if(!db){setRequestAvailability('unknown');return}
 try{const {data,error}=await db.from('settings').select('accepting_requests').eq('id',1).maybeSingle();if(error||!data)throw error||new Error('Sin configuración');setRequestAvailability(data.accepting_requests===true?'open':'closed')}
 catch{setRequestAvailability('unknown')}
}

function apply(){const q=norm($('#search').value.trim());let count=0;blocks.forEach(b=>{let n=0;b.querySelectorAll('li').forEach(r=>{r.hidden=!(filter===0||+b.dataset.category===filter)||!r.dataset.search.includes(q);if(!r.hidden)n++});b.hidden=!n;count+=n});$('#results').textContent=`${count} ${count===1?'entrada':'entradas'} en el repertorio`;$('#empty').hidden=count>0;$$('[data-filter]').forEach(b=>b.setAttribute('aria-pressed',String(+b.dataset.filter===filter)))}
$('#search').addEventListener('input',apply);$$('[data-filter]').forEach(b=>b.onclick=()=>{filter=+b.dataset.filter;apply()});$('#clear').onclick=()=>{filter=0;$('#search').value='';apply();$('#search').focus()};
function author(){filter=0;$('#search').value='';apply()}$('#author-link').addEventListener('click',author);$('#hero-author').addEventListener('click',author);
function update(){rows.forEach(r=>{const b=r.querySelector('button'),on=!!selected[r.dataset.id];b.textContent=on?'✓':'+';b.setAttribute('aria-pressed',String(on));b.setAttribute('aria-label',`${on?'Quitar':'Añadir'} ${b.dataset.title} ${on?'de':'a'} mi selección`)});$$('.selected-count').forEach(c=>c.textContent=Object.keys(selected).length);try{localStorage.setItem('jg-selection',JSON.stringify(selected))}catch{}renderSelection();refreshSendState();$('#request-status').hidden=$('#request-error').hidden=true}
let timer;function toast(t){$('.toast').textContent=t;$('.toast').classList.add('show');clearTimeout(timer);timer=setTimeout(()=>$('.toast').classList.remove('show'),2200)}
rows.forEach(r=>r.querySelector('button').onclick=()=>{if(requestAvailability==='closed')return;let id=r.dataset.id;if(selected[id]){delete selected[id];toast('Canción retirada de tu selección')}else{selected[id]=r.querySelector('button').dataset.title;toast('Canción añadida a tu selección')}update()});
function renderSelection(){const list=$('#selection-list');list.replaceChildren();Object.entries(selected).forEach(([id,title])=>{const li=document.createElement('li'),span=document.createElement('span'),btn=document.createElement('button');const titleNode=document.createElement('strong'),artistNode=document.createElement('small');titleNode.textContent=title;artistNode.textContent=songCatalog.get(id).artist;span.className='selected-song';span.append(titleNode,artistNode);btn.textContent='Quitar';btn.setAttribute('aria-label','Quitar '+title);btn.onclick=()=>{delete selected[id];update()};li.append(span,btn);list.append(li)});if(!Object.keys(selected).length){let li=document.createElement('li');li.textContent='Aún no has elegido canciones. Añade tus favoritas con el botón +.';list.append(li)}$('#copy').disabled=!Object.keys(selected).length;$('#reset').disabled=!Object.keys(selected).length;$('#copy-status').textContent='';$('#copy-fallback').hidden=true}
$('.selection-open').onclick=()=>$('#selection').showModal();$('#close').onclick=()=>$('#selection').close();$('#selection').addEventListener('click',e=>{if(e.target===$('#selection')){const r=e.target.getBoundingClientRect();if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)e.target.close()}});$('#reset').onclick=()=>{selected={};update()};$('#copy').onclick=async()=>{const text='Mi selección — Jorge García, El Mariachi\n\n'+Object.keys(selected).map(id=>'• '+songCatalog.get(id).title+' — '+songCatalog.get(id).artist).join('\n');try{await navigator.clipboard.writeText(text);$('#copy-status').textContent='Selección copiada.'}catch{$('#copy-status').textContent='Puedes copiar tu selección desde este campo:';$('#copy-fallback').hidden=false;$('#copy-fallback').value=text;$('#copy-fallback').focus();$('#copy-fallback').select()}};update();
if('IntersectionObserver' in window){const observer=new IntersectionObserver(entries=>entries.forEach(e=>{if(e.isIntersecting){e.target.classList.add('revealed');observer.unobserve(e.target)}}),{threshold:.05});blocks.forEach(b=>observer.observe(b))}

// Envío real de solicitudes a Supabase (tabla requests). La base de datos valida y rechaza envíos con la recepción cerrada.
function showRequestMessage(kind,content){
 const status=$('#request-status'),error=$('#request-error');
 status.hidden=error.hidden=true;status.replaceChildren();error.textContent='';
 if(kind==='status'){status.append(content);status.hidden=false}
 if(kind==='error'){error.textContent=content;error.hidden=false}
}
const fromTemplate=id=>$('#'+id).content.cloneNode(true);
setRequestAvailability('loading');
loadAvailability();
if(db){
 db.channel('jg-settings').on('postgres_changes',{event:'UPDATE',schema:'public',table:'settings',filter:'id=eq.1'},p=>{if(!sending&&p.new&&typeof p.new.accepting_requests==='boolean')setRequestAvailability(p.new.accepting_requests?'open':'closed')}).subscribe();
 setInterval(()=>{if(!sending&&document.visibilityState==='visible')loadAvailability()},60000);
 document.addEventListener('visibilitychange',()=>{if(!sending&&document.visibilityState==='visible')loadAvailability()});
}
$('#request-form').addEventListener('submit',async event=>{
 event.preventDefault();
 if(sending)return; // evita envíos duplicados
 const input=$('#request-name'),name=input.value.trim(),ids=Object.keys(selected);
 if(requestAvailability!=='open'){showRequestMessage('error',availabilityText[requestAvailability][1]);return}
 if(!ids.length){showRequestMessage('error','Añade al menos una canción a tu selección.');return}
 if(!name){input.setCustomValidity('Escribe tu nombre.');input.reportValidity();return}
 sending=true;refreshSendState();input.readOnly=true;
 showRequestMessage('status',fromTemplate('request-loading-state'));
 const songs=ids.map(id=>({id,title:songCatalog.get(id).title,artist:songCatalog.get(id).artist}));
 let error=null;
 try{({error}=await db.from('requests').insert({customer_name:name,songs}))}catch(e){error=e}
 sending=false;input.readOnly=false;
 if(!error){
  selected={};update();input.value='';
  showRequestMessage('status',fromTemplate('request-success-state'));
  toast('Solicitud enviada');
  return;
 }
 const msg=error.message||'';
 if(/RECEPCION_CERRADA|row-level security/i.test(msg)){
  setRequestAvailability('closed');
  showRequestMessage('error','Actualmente no se están recibiendo peticiones. Tu selección sigue aquí.');
  return;
 }
 showRequestMessage('error',
  /DEMASIADAS_SOLICITUDES/.test(msg)?'Se han recibido muchas solicitudes en poco tiempo. Espera unos minutos e inténtalo de nuevo. Tu selección sigue aquí.':
  /SOLICITUD_DUPLICADA/.test(msg)?'Esta solicitud ya se envió hace poco con el mismo nombre y las mismas canciones.':
  /CANCION_NO_VALIDA|CANCIONES_NO_VALIDAS/.test(msg)?'Alguna canción de tu selección no es válida. Actualiza la página e inténtalo de nuevo.':
  /NOMBRE_NO_VALIDO/.test(msg)?'Revisa tu nombre e inténtalo de nuevo.':
  $('#request-error-state').content.textContent);
 refreshSendState();
});
$('#request-name').addEventListener('input',()=>$('#request-name').setCustomValidity($('#request-name').value.trim()?'':'Escribe tu nombre.'));
