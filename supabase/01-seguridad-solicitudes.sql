-- =====================================================================
-- Jorge García — El Mariachi · Seguridad de solicitudes musicales (definitivo)
-- Ejecutar manualmente en Supabase → SQL Editor. Es idempotente: puede
-- ejecutarse de nuevo sin duplicar nada.
--
-- ANTES DE EJECUTAR: escribe el correo del administrador en la línea
-- marcada con ► (sección 1). No guardes el correo real en el repositorio.
--
-- Todo se ejecuta en una sola transacción. Si algo falla (correo inexistente,
-- autoprueba fallida…), no se aplica ningún cambio.
--
-- Qué hace:
--   1. Administrador: comprueba que el correo existe y está confirmado en
--      Authentication y lo deja como único administrador autorizado.
--   2. Catálogo: carga las 690 canciones (id, título, artista) tal como las
--      envía la landing, para validar cada solicitud contra él.
--   3. Solicitudes: estados 'pending' | 'attended', validación completa y
--      protección sencilla contra envíos masivos y duplicados.
--   4. Permisos: revoca todos los permisos anteriores (tabla y columna) y
--      sustituye todas las políticas RLS por un conjunto mínimo.
--   5. Realtime para requests y settings.
--   6. Autoprueba como visitante (se deshace sola) y resumen de verificación.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- 1. Administrador autorizado
-- ---------------------------------------------------------------------
create table if not exists public.admins (
  user_id uuid primary key references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);

do $$
declare
  -- ► Escribe aquí el correo del administrador:
  v_email text := btrim('CORREO_DEL_ADMINISTRADOR');
  v_user auth.users%rowtype;
begin
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'Escribe el correo del administrador en la línea marcada con ► (valor actual: %).', v_email;
  end if;

  select * into v_user from auth.users where lower(email) = lower(v_email);
  if not found then
    raise exception 'El correo % no existe en Authentication → Users. Revisa que esté escrito igual.', v_email;
  end if;
  if v_user.email_confirmed_at is null then
    raise exception 'El usuario % existe pero su correo no está confirmado. Confírmalo en Authentication → Users.', v_email;
  end if;
  if v_user.banned_until is not null and v_user.banned_until > now() then
    raise exception 'El usuario % está bloqueado en Authentication.', v_email;
  end if;

  insert into public.admins (user_id) values (v_user.id) on conflict (user_id) do nothing;
  delete from public.admins where user_id <> v_user.id;  -- único administrador autorizado
end $$;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.admins where user_id = (select auth.uid()));
$$;

-- ---------------------------------------------------------------------
-- 2. Catálogo de canciones (690 entradas de index.html / data/repertoire.json)
--    El artista es el que muestra y envía la landing (assets/js/app.js).
-- ---------------------------------------------------------------------
create table if not exists public.songs (
  id text primary key check (id ~ '^s[0-9]{1,4}$'),
  title text not null,
  artist text not null
);

create temporary table jg_songs_seed (id text primary key, title text not null, artist text not null) on commit drop;
insert into jg_songs_seed (id, title, artist) values
  ('s1', 'Allá en el rancho', 'Vicente Fernández'),
  ('s2', 'Amor de los dos', 'Vicente Fernández'),
  ('s3', 'Como un rey', 'Vicente Fernández'),
  ('s4', 'Paloma errante', 'Vicente Fernández'),
  ('s5', 'El cantador', 'Vicente Fernández'),
  ('s6', 'Cuando manda el corazón', 'Vicente Fernández'),
  ('s7', 'Ay amigo', 'Vicente Fernández'),
  ('s8', 'Caminos de Michoacan', 'Vicente Fernández'),
  ('s9', 'A mi manera', 'Vicente Fernández'),
  ('s10', 'Por tu maldito amor', 'Vicente Fernández'),
  ('s11', 'Hoy platique con mi gallo', 'Vicente Fernández'),
  ('s12', 'La muerte', 'Vicente Fernández'),
  ('s13', 'La misma tijera', 'Vicente Fernández'),
  ('s14', 'La tragedia de un vaquero', 'Vicente Fernández'),
  ('s15', 'Palabra de rey', 'Vicente Fernández'),
  ('s16', 'Paloma querida', 'Vicente Fernández'),
  ('s17', 'Que chulada de mujer', 'Vicente Fernández'),
  ('s18', 'Que te vas te vas', 'Vicente Fernández'),
  ('s19', 'Señora bonita', 'Vicente Fernández'),
  ('s20', 'Señora de tal', 'Vicente Fernández'),
  ('s21', 'Tu ingratitud', 'Vicente Fernández'),
  ('s22', 'A pesar de todo', 'Vicente Fernández'),
  ('s23', 'Cruz de olvido', 'Vicente Fernández'),
  ('s24', 'De un rancho a otro', 'Vicente Fernández'),
  ('s25', 'La misma', 'Vicente Fernández'),
  ('s26', 'La ruleta del amor', 'Vicente Fernández'),
  ('s27', 'Los tiros de mi canana', 'Vicente Fernández'),
  ('s28', 'Paloma negra', 'Vicente Fernández'),
  ('s29', 'Tu voz', 'Vicente Fernández'),
  ('s30', 'El chofer', 'Vicente Fernández'),
  ('s31', 'La caminera', 'Vicente Fernández'),
  ('s32', 'Procuro olvidarte', 'Vicente Fernández'),
  ('s33', 'La ley del monte', 'Vicente Fernández'),
  ('s34', 'El rey', 'Vicente Fernández'),
  ('s35', 'Me voy a quitar del medio', 'Vicente Fernández'),
  ('s36', 'Entre el amor y yo', 'Vicente Fernández'),
  ('s37', 'Mujeres divinas', 'Vicente Fernández'),
  ('s38', 'Las botas de charro', 'Vicente Fernández'),
  ('s39', 'La ley de la vida', 'Vicente Fernández'),
  ('s40', 'Hermoso cariño', 'Vicente Fernández'),
  ('s41', 'Sublime mujer', 'Vicente Fernández'),
  ('s42', 'El tahúr', 'Vicente Fernández'),
  ('s43', 'Aca entre nos', 'Vicente Fernández'),
  ('s44', 'Miseria', 'Vicente Fernández'),
  ('s45', 'Bohemio de afición', 'Vicente Fernández'),
  ('s46', 'Que te vaya bonito', 'Vicente Fernández'),
  ('s47', 'Motivos', 'Vicente Fernández'),
  ('s48', 'De que manera te olvidó', 'Vicente Fernández'),
  ('s49', 'Que de raro tiene', 'Vicente Fernández'),
  ('s50', 'Lástima que seas ajena', 'Vicente Fernández'),
  ('s51', 'Volver volver', 'Vicente Fernández'),
  ('s52', 'El hijo del pueblo', 'Vicente Fernández'),
  ('s53', 'No me sé rajar', 'Vicente Fernández'),
  ('s54', 'La muerte de un gallero', 'Vicente Fernández'),
  ('s55', 'Dime a que santo le rezas', 'Vicente Fernández'),
  ('s56', 'No no y no', 'Vicente Fernández'),
  ('s57', 'La tienda', 'Vicente Fernández'),
  ('s58', 'El arracadas', 'Vicente Fernández'),
  ('s59', 'Nos estorbó la ropa', 'Vicente Fernández'),
  ('s60', 'Nuestro juramento', 'Vicente Fernández'),
  ('s61', 'El hombre que más te amo', 'Vicente Fernández'),
  ('s62', 'Camino al cielo', 'Vicente Fernández'),
  ('s63', 'Estos celos', 'Vicente Fernández'),
  ('s64', 'El ayudante', 'Vicente Fernández'),
  ('s65', 'La derrota', 'Vicente Fernández'),
  ('s66', 'Para siempre', 'Vicente Fernández'),
  ('s67', 'Sangre de indio', 'Vicente Fernández'),
  ('s68', 'Pica que pica', 'Vicente Fernández'),
  ('s69', 'Miraron llorar a un hombre', 'Vicente Fernández'),
  ('s70', 'La mitad que me faltaba', 'Vicente Fernández'),
  ('s71', 'Urge', 'Vicente Fernández'),
  ('s72', 'Lejos de mi tierra', 'Vicente Fernández'),
  ('s73', 'Aunque mal paguen ellas', 'Vicente Fernández'),
  ('s74', 'Mi querido viejo', 'Vicente Fernández'),
  ('s75', 'Piel de niña', 'Alejandro Fernández'),
  ('s76', 'Procuro olvidarte', 'Alejandro Fernández'),
  ('s77', 'Mátalas', 'Alejandro Fernández'),
  ('s78', 'Paso del norte', 'Alejandro Fernández'),
  ('s79', 'Es la mujer', 'Alejandro Fernández'),
  ('s80', 'Que seas muy feliz', 'Alejandro Fernández'),
  ('s81', 'Como quien pierde una estrella', 'Alejandro Fernández'),
  ('s82', 'Nuestro gran secreto', 'Alejandro Fernández'),
  ('s83', 'A una señora', 'Alejandro Fernández'),
  ('s84', 'No', 'Alejandro Fernández'),
  ('s85', 'Contigo aprendi', 'Alejandro Fernández'),
  ('s86', 'Hoy tengo ganas de ti', 'Alejandro Fernández'),
  ('s87', 'A que sabe el olvido', 'Alejandro Fernández'),
  ('s88', 'Abrazame', 'Alejandro Fernández'),
  ('s89', 'No lo beses', 'Alejandro Fernández'),
  ('s90', 'Me dedique a perderte', 'Alejandro Fernández'),
  ('s91', 'Tu maniqui', 'Alejandro Fernández'),
  ('s92', 'Canta corazon', 'Alejandro Fernández'),
  ('s93', 'Cobijas ajenas', 'Alejandro Fernández'),
  ('s94', 'Fue tan poco tu cariño', 'Alejandro Fernández'),
  ('s95', 'La mujer ideal', 'Alejandro Fernández'),
  ('s96', 'Que digan misa', 'Alejandro Fernández'),
  ('s97', 'Sin tantita pena', 'Alejandro Fernández'),
  ('s98', 'La mesa veinte', 'Alejandro Fernández'),
  ('s99', 'Caballero', 'Alejandro Fernández'),
  ('s100', 'Granada', 'Alejandro Fernández'),
  ('s101', 'Te olvide', 'Alejandro Fernández'),
  ('s102', 'Nube viajera', 'Alejandro Fernández'),
  ('s103', 'Felicidades', 'Alejandro Fernández'),
  ('s104', 'Ojo por ojo', 'Alejandro Fernández'),
  ('s105', 'El ultimo trago', 'José Alfredo Jiménez'),
  ('s106', 'Ella', 'José Alfredo Jiménez'),
  ('s107', 'Caminos de Guanajuato', 'José Alfredo Jiménez'),
  ('s108', 'El perro negro', 'José Alfredo Jiménez'),
  ('s109', 'Gracias', 'José Alfredo Jiménez'),
  ('s110', 'Llego borracho el borracho', 'José Alfredo Jiménez'),
  ('s111', 'Te solte la rienda', 'José Alfredo Jiménez'),
  ('s112', 'Si nos dejan', 'José Alfredo Jiménez'),
  ('s113', 'El 7 mares', 'José Alfredo Jiménez'),
  ('s114', 'No me amenaces', 'José Alfredo Jiménez'),
  ('s115', 'La mano de Dios', 'José Alfredo Jiménez'),
  ('s116', 'La enorme distancia', 'José Alfredo Jiménez'),
  ('s117', 'Vamonos', 'José Alfredo Jiménez'),
  ('s118', 'El caballo blanco', 'José Alfredo Jiménez'),
  ('s119', 'La media vuelta', 'José Alfredo Jiménez'),
  ('s120', 'Serenata huasteca', 'José Alfredo Jiménez'),
  ('s121', 'Tu recuerdo y yo', 'José Alfredo Jiménez'),
  ('s122', 'Que bonito amor', 'José Alfredo Jiménez'),
  ('s123', 'El cobarde', 'José Alfredo Jiménez'),
  ('s124', 'Camino viejo', 'José Alfredo Jiménez'),
  ('s125', 'Camino de Sacromonte', 'José Alfredo Jiménez'),
  ('s126', 'El crucifijo de piedra', 'Miguel Aceves Mejía'),
  ('s127', 'La malagueña', 'Miguel Aceves Mejía'),
  ('s128', 'Cucurrucucu paloma', 'Miguel Aceves Mejía'),
  ('s129', 'El pastor', 'Miguel Aceves Mejía'),
  ('s130', 'Cielo rojo', 'Miguel Aceves Mejía'),
  ('s131', 'Sin verte', 'Pedro Fernández'),
  ('s132', 'Mi forma de sentir', 'Pedro Fernández'),
  ('s133', 'Yo no fui', 'Pedro Fernández'),
  ('s134', 'Amarte a la antigua', 'Pedro Fernández'),
  ('s135', 'Los hombres no deben llorar', 'Pedro Fernández'),
  ('s136', 'Quien', 'Pedro Fernández'),
  ('s137', 'Puño de tierra', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s138', 'Sin testigos', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s139', 'Mal pago', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s140', 'El sinaloense', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s141', 'La cigarra', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s142', 'Madrigal', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s143', 'Como voy a olvidarte', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s144', 'Y volveré', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s145', 'México lindo y querido', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s146', 'El ausente', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s147', 'Ay Jalisco no te rajes', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s148', 'Me encantas', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s149', 'Yo no fui', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s150', 'Novia mia', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s151', 'Los laureles', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s152', 'La basurita', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s153', 'El amor mas grande del planeta', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s154', 'Anoche hablamos del amor', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s155', 'Le hace falta un beso', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s156', 'La noche perfecta', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s157', 'El tiempo no perdona', 'Artista no indicado · Rancheras · sin artista indicado'),
  ('s158', 'La chancla', 'Antonio Aguilar'),
  ('s159', 'Caballo prieto azabache', 'Antonio Aguilar'),
  ('s160', 'El hijo desobediente', 'Antonio Aguilar'),
  ('s161', 'La Martina', 'Antonio Aguilar'),
  ('s162', 'Y andale', 'Antonio Aguilar'),
  ('s163', 'Cuatro meses', 'Antonio Aguilar'),
  ('s164', 'Pelea de gallos', 'Antonio Aguilar'),
  ('s165', 'Juan Charrasqueado', 'Antonio Aguilar'),
  ('s166', 'Echale cinco al piano', 'Antonio Aguilar'),
  ('s167', 'Adolorido', 'Antonio Aguilar'),
  ('s168', 'Me importa poco', 'Antonio Aguilar'),
  ('s169', 'Sentimiento de dolor', 'Antonio Aguilar'),
  ('s170', 'Bala perdida', 'Antonio Aguilar'),
  ('s171', 'El corrido de Chihuahua', 'Antonio Aguilar'),
  ('s172', 'Caballo de patas blancas', 'Antonio Aguilar'),
  ('s173', 'Hay Chavela', 'Antonio Aguilar'),
  ('s174', 'El aventurero', 'Antonio Aguilar'),
  ('s175', 'La Elisa', 'Antonio Aguilar'),
  ('s176', 'El bravero', 'Antonio Aguilar'),
  ('s177', 'El dicharachero', 'Antonio Aguilar'),
  ('s178', 'Llego borracho el borracho', 'Antonio Aguilar'),
  ('s179', 'La enorme distancia', 'Antonio Aguilar'),
  ('s180', 'Triste recuerdo', 'Antonio Aguilar'),
  ('s181', 'Que falta me hace mi padre', 'Antonio Aguilar'),
  ('s182', 'Mi gusto es', 'Antonio Aguilar'),
  ('s183', 'A los cuatro vientos', 'Antonio Aguilar'),
  ('s184', 'Copitas de mezcal', 'Antonio Aguilar'),
  ('s185', 'Albur de amor', 'Antonio Aguilar'),
  ('s186', 'Se te olvida', 'Javier Solís'),
  ('s187', 'Cuando sale la luna', 'Javier Solís'),
  ('s188', 'Silverio', 'Javier Solís'),
  ('s189', 'Julia', 'Javier Solís'),
  ('s190', 'Tu voz', 'Javier Solís'),
  ('s191', 'Te amaré toda la vida', 'Javier Solís'),
  ('s192', 'A pesar de todo', 'Javier Solís'),
  ('s193', 'Renunciación', 'Javier Solís'),
  ('s194', 'Sombras', 'Javier Solís'),
  ('s195', 'Payaso', 'Javier Solís'),
  ('s196', 'Las rejas no matan', 'Javier Solís'),
  ('s197', 'El loco', 'Javier Solís'),
  ('s198', 'Esclavo y amo', 'Javier Solís'),
  ('s199', 'Que se mueran de envidia', 'Javier Solís'),
  ('s200', 'En mi viejo San Juan', 'Javier Solís'),
  ('s201', 'Luz de luna', 'Javier Solís'),
  ('s202', 'Cenizas', 'Javier Solís'),
  ('s203', 'Lamento borincano', 'Javier Solís'),
  ('s204', 'Moliendo cafe', 'Javier Solís'),
  ('s205', 'Pa’ todo el año', 'Javier Solís'),
  ('s206', 'Escandalo', 'Javier Solís'),
  ('s207', 'Entrega total', 'Javier Solís'),
  ('s208', 'Mal pago', 'Javier Solís'),
  ('s209', 'La sinvergüenza', 'Cristian Nodal'),
  ('s210', 'Adiós amor', 'Cristian Nodal'),
  ('s211', 'De los besos que te di', 'Cristian Nodal'),
  ('s212', 'No te contaron mal', 'Cristian Nodal'),
  ('s213', 'Botella tras botella', 'Cristian Nodal'),
  ('s214', 'Aqui abajo', 'Cristian Nodal'),
  ('s215', 'Ya no somos ni seremos', 'Cristian Nodal'),
  ('s216', 'Ame', 'Cristian Nodal'),
  ('s217', 'Poco', 'Cristian Nodal'),
  ('s218', '50 años', 'Joan Sebastián'),
  ('s219', 'Me gustas', 'Joan Sebastián'),
  ('s220', 'Tatuajes', 'Joan Sebastián'),
  ('s221', 'Un idiota', 'Joan Sebastián'),
  ('s222', 'Una noche mas', 'Joan Sebastián'),
  ('s223', 'Ojitos de golondrina', 'Joan Sebastián'),
  ('s224', 'Y las mariposas', 'Joan Sebastián'),
  ('s225', '25 rosas', 'Joan Sebastián'),
  ('s226', 'El peor de tus amigos', 'Joan Sebastián'),
  ('s227', 'Eso y mas', 'Joan Sebastián'),
  ('s228', 'El ilegal', 'Joan Sebastián'),
  ('s229', 'Michoacan', 'Joan Sebastián'),
  ('s230', 'Hasta que amanezca', 'Joan Sebastián'),
  ('s231', 'Pirata', 'Joan Sebastián'),
  ('s232', 'Te ira mejor sin mi', 'Joan Sebastián'),
  ('s233', 'Rumores', 'Joan Sebastián'),
  ('s234', 'Mi complice', 'Joan Sebastián'),
  ('s235', 'Sentimental', 'Joan Sebastián'),
  ('s236', 'Lobo domesticado', 'Joan Sebastián'),
  ('s237', 'Diseñame', 'Joan Sebastián'),
  ('s238', 'Bandido de amores', 'Joan Sebastián'),
  ('s239', 'Alma de niña', 'Joan Sebastián'),
  ('s240', 'Amor limosnero', 'Joan Sebastián'),
  ('s241', 'El primer tonto', 'Joan Sebastián'),
  ('s242', 'Asi fue', 'Juan Gabriel'),
  ('s243', 'Que seas muy feliz', 'Juan Gabriel'),
  ('s244', 'Siempre en mi mente', 'Juan Gabriel'),
  ('s245', 'Te lo pido por favor', 'Juan Gabriel'),
  ('s246', 'Noah Noah', 'Juan Gabriel'),
  ('s247', 'Ya lo se que tu te vas', 'Juan Gabriel'),
  ('s248', 'Hasta que te conoci', 'Juan Gabriel'),
  ('s249', 'Destino', 'Juan Gabriel'),
  ('s250', 'Querida', 'Juan Gabriel'),
  ('s251', 'La nave del olvido', 'José José'),
  ('s252', 'Lo que un día fue no será', 'José José'),
  ('s253', 'Amar y querer', 'José José'),
  ('s254', 'El triste', 'José José'),
  ('s255', 'A esa', 'José José'),
  ('s256', 'Si me dejas ahora', 'José José'),
  ('s257', 'Gavilan o paloma', 'José José'),
  ('s258', 'Almohada', 'José José'),
  ('s259', 'Lo pasado pasado', 'José José'),
  ('s260', 'Mexico en la piel', 'Luis Miguel'),
  ('s261', 'Échame a mi la culpa', 'Luis Miguel'),
  ('s262', 'Sabes una cosa', 'Luis Miguel'),
  ('s263', 'La bikina', 'Luis Miguel'),
  ('s264', 'Mi eterno amor secreto', 'Marco Antonio Solís'),
  ('s265', 'La venia bendita', 'Marco Antonio Solís'),
  ('s266', 'Dios bendiga nuestro amor', 'Marco Antonio Solís'),
  ('s267', 'Himno a la humildad', 'Marco Antonio Solís'),
  ('s268', 'Y ahora te vas', 'Marco Antonio Solís'),
  ('s269', 'Tu carcel', 'Marco Antonio Solís'),
  ('s270', 'Navidad sin ti', 'Marco Antonio Solís'),
  ('s271', 'Mas que tu amigo', 'Marco Antonio Solís'),
  ('s272', 'Si no te hubieras ido', 'Marco Antonio Solís'),
  ('s273', 'La verdolaga', 'Pedro Infante'),
  ('s274', 'Amorcito corazón', 'Pedro Infante'),
  ('s275', 'Cien años', 'Pedro Infante'),
  ('s276', 'Cielito lindo', 'Pedro Infante'),
  ('s277', 'Mi tierra es Leon', 'Gerardo Reyes'),
  ('s278', 'Guanajuato', 'Gerardo Reyes'),
  ('s279', 'Libro abierto', 'Gerardo Reyes'),
  ('s280', 'Sin fortuna', 'Gerardo Reyes'),
  ('s281', 'Paso a la reina', 'Gerardo Reyes'),
  ('s282', 'Me sacaron del Tenampa', 'Cornelio Reina'),
  ('s283', 'Me caí de la nube', 'Cornelio Reina'),
  ('s284', 'Tu', 'Carin León'),
  ('s285', 'No es por aca', 'Carin León'),
  ('s286', 'Si una vez', 'Carin León'),
  ('s287', 'Primera cita', 'Carin León'),
  ('s288', 'Quisiera saber', 'Carin León'),
  ('s289', 'El amor de su vida', 'Grupo Frontera'),
  ('s290', 'Que vuelvas', 'Grupo Frontera'),
  ('s291', 'No se va', 'Grupo Frontera'),
  ('s292', 'El envidioso', 'Dos Canales'),
  ('s293', 'El borracho', 'Dos Canales'),
  ('s294', 'Soy rico', 'Dos Canales'),
  ('s295', 'Vida ventajosa', 'Dos Canales'),
  ('s296', 'Cabron y vago', 'Dos Canales'),
  ('s297', 'Olvido intencional', 'Espinoza Paz'),
  ('s298', 'Perdí la pose', 'Espinoza Paz'),
  ('s299', 'El soltero feliz', 'Espinoza Paz'),
  ('s300', 'Que te lo crea tu madre', 'Espinoza Paz'),
  ('s301', 'Que casualidad', 'Ramon Ayala'),
  ('s302', 'Tragos amargos', 'Ramon Ayala'),
  ('s303', 'Chaparra de mi amor', 'Ramon Ayala'),
  ('s304', 'Una guitarra llora', 'Los Temerarios'),
  ('s305', 'Botella envenenada', 'Los Temerarios'),
  ('s306', 'La mujer que soñé', 'Los Temerarios'),
  ('s307', 'Nieves de enero', 'Chalino Sanchez'),
  ('s308', 'Alma enamorada', 'Chalino Sanchez'),
  ('s309', 'Los chismes', 'Chalino Sanchez'),
  ('s310', 'Juan Colorado', 'Tierra Cali'),
  ('s311', 'La culebra', 'Banda Machos'),
  ('s312', 'Besame morenita', 'Elegantes'),
  ('s313', 'El pavido navido', 'Chalino Sanchez'),
  ('s314', 'El querreque', 'Formula Musica'),
  ('s315', 'El huitlacoche', 'Carin Leon'),
  ('s316', 'Sangoloteadito', 'Joan Sebastián'),
  ('s317', 'La iguana', 'Rickin y Los Astros'),
  ('s318', 'Rakititiki', 'Los Karkis'),
  ('s319', 'Todo me gusta de ti', 'Artista no indicado · Bailable'),
  ('s320', 'Nunca es suficiente', 'Artista no indicado · Bailable'),
  ('s321', 'Cumbia triste', 'Artista no indicado · Bailable'),
  ('s322', 'El columpio', 'Artista no indicado · Bailable'),
  ('s323', 'Sangre de indio', 'Artista no indicado · Bailable'),
  ('s324', 'Que nadie sepa mi sufrir', 'Artista no indicado · Bailable'),
  ('s325', 'Tonta', 'Artista no indicado · Bailable'),
  ('s326', 'Llorar', 'Artista no indicado · Bailable'),
  ('s327', 'Amaneciendo', 'Artista no indicado · Bailable'),
  ('s328', 'Amor de mis amores', 'Artista no indicado · Bailable'),
  ('s329', 'Brisas del valle', 'Artista no indicado · Bailable'),
  ('s330', 'La suavecita', 'Artista no indicado · Bailable'),
  ('s331', 'Cumbia cafetera', 'Artista no indicado · Bailable'),
  ('s332', 'Cumbia con luna', 'Artista no indicado · Bailable'),
  ('s333', 'Dame tu mujer Jose', 'Artista no indicado · Bailable'),
  ('s334', 'El bailador', 'Artista no indicado · Bailable'),
  ('s335', 'El porro', 'Artista no indicado · Bailable'),
  ('s336', 'Golpe con golpe', 'Artista no indicado · Bailable'),
  ('s337', 'Que no quede huella', 'Artista no indicado · Bailable'),
  ('s338', 'La negra Tomasa', 'Artista no indicado · Bailable'),
  ('s339', 'La cadenita', 'Artista no indicado · Bailable'),
  ('s340', 'Tabaco y ron', 'Artista no indicado · Bailable'),
  ('s341', 'El negro Jose', 'Artista no indicado · Bailable'),
  ('s342', 'Volvere', 'Artista no indicado · Bailable'),
  ('s343', 'Pajaro amarillo', 'Artista no indicado · Bailable'),
  ('s344', 'Cumbia del rio', 'Artista no indicado · Bailable'),
  ('s345', 'La saporrita', 'Artista no indicado · Bailable'),
  ('s346', 'Las caleñas', 'Artista no indicado · Bailable'),
  ('s347', 'Hagamos un trato', 'Artista no indicado · Bailable'),
  ('s348', 'Oye traicionera', 'Artista no indicado · Bailable'),
  ('s349', 'El humo del cigarrillo', 'Artista no indicado · Bailable'),
  ('s350', 'Palmira señorial', 'Artista no indicado · Bailable'),
  ('s351', 'Colegiala', 'Artista no indicado · Bailable'),
  ('s352', 'El hijo ausente', 'Artista no indicado · Bailable'),
  ('s353', 'Tus jefes no me quieren', 'Artista no indicado · Bailable'),
  ('s354', 'Cumbia del castor', 'Artista no indicado · Bailable'),
  ('s355', 'Golpes en el corazón', 'Los Tigres del Norte'),
  ('s356', 'Si te pudiera mentir', 'Los Tigres del Norte'),
  ('s357', 'A mi modo', 'Los Tigres del Norte'),
  ('s358', 'Ni parientes somos', 'Los Tigres del Norte'),
  ('s359', 'Acuarela potosina', 'Los Tigres del Norte'),
  ('s360', 'La carta', 'Los Tigres del Norte'),
  ('s361', 'Cuestión olvidada', 'Los Tigres del Norte'),
  ('s362', 'La mesa del rincón', 'Los Tigres del Norte'),
  ('s363', 'La puerta negra', 'Los Tigres del Norte'),
  ('s364', 'La mesera', 'Los Tigres del Norte'),
  ('s365', 'Que agonia', 'Los Tigres del Norte'),
  ('s366', 'Gallo de pelea', 'Los Tigres del Norte'),
  ('s367', 'Piensa en mi', 'Los Tigres del Norte'),
  ('s368', 'Mi credo', 'Los Tigres del Norte'),
  ('s369', 'Compre una cantidad', 'Los Tigres del Norte'),
  ('s370', 'Flor de capomo', 'Artista no indicado · Bailable mexicano'),
  ('s371', 'Provocame', 'Artista no indicado · Bailable mexicano'),
  ('s372', 'Billete verde', 'Artista no indicado · Bailable mexicano'),
  ('s373', 'Tan bella y presumida', 'Artista no indicado · Bailable mexicano'),
  ('s374', 'Un rinconcito en el cielo', 'Artista no indicado · Bailable mexicano'),
  ('s375', 'Y por esa calle vive', 'Artista no indicado · Bailable mexicano'),
  ('s376', 'A la antiguita', 'Artista no indicado · Bailable mexicano'),
  ('s377', 'El tucanazo', 'Artista no indicado · Bailable mexicano'),
  ('s378', 'El muchacho alegre', 'Artista no indicado · Bailable mexicano'),
  ('s379', 'Coqueta', 'Artista no indicado · Bailable mexicano'),
  ('s380', 'La niña fresa', 'Artista no indicado · Bailable mexicano'),
  ('s381', 'La noche perfecta', 'Artista no indicado · Bailable mexicano'),
  ('s382', 'La del moño colorado', 'Artista no indicado · Bailable mexicano'),
  ('s383', 'Juana la cubana', 'Artista no indicado · Bailable mexicano'),
  ('s384', 'Compre una cantina', 'Artista no indicado · Bailable mexicano'),
  ('s385', 'Eslabon por eslabon', 'Artista no indicado · Bailable mexicano'),
  ('s386', 'Chiquilla cariñosa', 'Artista no indicado · Bailable mexicano'),
  ('s387', 'Pajarillo', 'Artista no indicado · Bailable mexicano'),
  ('s388', 'Aguanta corazón', 'Artista no indicado · Bailable mexicano'),
  ('s389', 'El carrito', 'Artista no indicado · Bailable mexicano'),
  ('s390', 'La vecina', 'Artista no indicado · Bailable mexicano'),
  ('s391', 'Belleza de cantina', 'Artista no indicado · Bailable mexicano'),
  ('s392', 'El palomito', 'Artista no indicado · Bailable mexicano'),
  ('s393', 'La chona', 'Artista no indicado · Bailable mexicano'),
  ('s394', 'Alla en el rancho grande', 'Artista no indicado · Bailable mexicano'),
  ('s395', 'Me hace falta un beso', 'Artista no indicado · Bailable mexicano'),
  ('s396', 'Mi complice', 'Artista no indicado · Bailable mexicano'),
  ('s397', 'Micaela', 'Artista no indicado · Bailable mexicano'),
  ('s398', 'Muchacha triste', 'Artista no indicado · Bailable mexicano'),
  ('s399', 'Tao tao', 'Artista no indicado · Bailable mexicano'),
  ('s400', 'Bonita', 'Artista no indicado · Bailable mexicano'),
  ('s401', 'La nena', 'Artista no indicado · Bailable mexicano'),
  ('s402', 'La vaca', 'Artista no indicado · Bailable mexicano'),
  ('s403', 'La yaquesita', 'Artista no indicado · Bailable mexicano'),
  ('s404', 'Suavecito', 'Artista no indicado · Bailable mexicano'),
  ('s405', 'No hay novedad', 'Artista no indicado · Bailable mexicano'),
  ('s406', 'Luces de New York', 'Artista no indicado · Bailable mexicano'),
  ('s407', 'Mi ranchito', 'Artista no indicado · Bailable mexicano'),
  ('s408', 'Sopa de caracol', 'Artista no indicado · Bailable mexicano'),
  ('s409', 'Y como es el', 'Artista no indicado · Bailable mexicano'),
  ('s410', 'Mi juventud a los 40', 'Artista no indicado · Bailable mexicano'),
  ('s411', 'Luna', 'Ana Gabriel'),
  ('s412', 'Cigarrillo', 'Ana Gabriel'),
  ('s413', 'Buenos dias paloma blanca', 'Artista no indicado · Virgen Guadalupe'),
  ('s414', 'La guada lupana', 'Artista no indicado · Virgen Guadalupe'),
  ('s415', 'Virgen ranchera', 'Artista no indicado · Virgen Guadalupe'),
  ('s416', 'Mañanitas a la virgen', 'Artista no indicado · Virgen Guadalupe'),
  ('s417', 'Himno a la humildad', 'Artista no indicado · Virgen Guadalupe'),
  ('s418', 'Nos dieron las diez', 'Rocio Durcal'),
  ('s419', 'La gata bajo la lluvia', 'Rocio Durcal'),
  ('s420', 'Me nace del corazon', 'Rocio Durcal'),
  ('s421', 'El destino', 'Rocio Durcal'),
  ('s422', 'El destino', 'Artista no indicado · Segunda voz'),
  ('s423', 'Alma corazon y vida', 'Los Panchos'),
  ('s424', 'Besame mucho', 'Los Panchos'),
  ('s425', 'Quizas, quizas, quizas', 'Los Panchos'),
  ('s426', 'La tequilera popurri', 'Angela Aguilar'),
  ('s427', 'Llorona', 'Angela Aguilar'),
  ('s428', 'El tiempo no perdona', 'Alex Fernandez'),
  ('s429', 'Gabino Barrera', 'Artista no indicado · Banda'),
  ('s430', 'Puño de tierra', 'Artista no indicado · Banda'),
  ('s431', 'En vida', 'Artista no indicado · Banda'),
  ('s432', 'Mi ultimo deseo', 'Artista no indicado · Banda'),
  ('s433', 'No llega el olvido', 'Artista no indicado · Banda'),
  ('s434', 'A traves del vaso', 'Artista no indicado · Banda'),
  ('s435', 'Mi razon de ser', 'Artista no indicado · Banda'),
  ('s436', 'Chale', 'Artista no indicado · Banda'),
  ('s437', 'Dame un beso y dime adios', 'Artista no indicado · Banda'),
  ('s438', 'Felicidad', 'Artista no indicado · Banda'),
  ('s439', 'En tu perra vida', 'Artista no indicado · Banda'),
  ('s440', 'Segun quien', 'Artista no indicado · Banda'),
  ('s441', 'El color de tus ojos', 'Artista no indicado · Banda'),
  ('s442', 'El toxico', 'Artista no indicado · Banda'),
  ('s443', 'Te quise olvidar', 'Artista no indicado · Banda'),
  ('s444', 'Ya superame', 'Artista no indicado · Banda'),
  ('s445', 'La cama de piedra', 'Cuco Sanchez'),
  ('s446', 'El herradero', 'Banda Cuisillos'),
  ('s447', 'Una pagina mas', 'Ezequiel Peña'),
  ('s448', 'Rey de mil coronas', 'Lalo Mora'),
  ('s449', 'Los dos amigos', 'Cadetes de Linares'),
  ('s450', 'Ella baila sola', 'Peso Pluma'),
  ('s451', 'Amigos con derechos', 'Jhon Alex Castaño'),
  ('s452', 'De bar en bar', 'Jhon Alex Castaño'),
  ('s453', 'Dos razones', 'Jhon Alex Castaño'),
  ('s454', 'Déjala que se vaya', 'Jhon Alex Castaño'),
  ('s455', 'Por culpa del licor', 'Jhon Alex Castaño'),
  ('s456', 'El último no', 'Jessi Uribe'),
  ('s457', 'Ellas así son', 'Jessi Uribe'),
  ('s458', 'El alumno', 'Jessi Uribe'),
  ('s459', 'El bochinchero', 'Jessi Uribe'),
  ('s460', 'Dulce pecado', 'Jessi Uribe'),
  ('s461', 'La culpa', 'Jessi Uribe'),
  ('s462', 'Matemos las ganas', 'Jessi Uribe'),
  ('s463', 'Repitela', 'Jessi Uribe'),
  ('s464', 'Sobrevivire', 'Jessi Uribe'),
  ('s465', 'Si ya me voy', 'Jessi Uribe'),
  ('s466', 'Guaro remix', 'Jessi Uribe'),
  ('s467', 'Entre comillas', 'Dario Gomez'),
  ('s468', 'Nadie es eterno', 'Dario Gomez'),
  ('s469', 'Aqui sobro yo', 'Dario Gomez'),
  ('s470', 'Corazon resentido', 'Dario Gomez'),
  ('s471', 'La tirana', 'Dario Gomez'),
  ('s472', 'Maldita traición', 'Alzate'),
  ('s473', 'Mi venganza', 'Alzate'),
  ('s474', 'Quererte fue un error', 'Charrito Negro'),
  ('s475', 'Bendecida', 'Yeson Jimenez'),
  ('s476', 'Aventurero', 'Yeson Jimenez'),
  ('s477', 'Tenias razon', 'Yeson Jimenez'),
  ('s478', 'Ya no mi amor', 'Yeson Jimenez'),
  ('s479', 'Mi venganza', 'Yeson Jimenez'),
  ('s480', 'El precio de tu error', 'Luis Alfonso'),
  ('s481', 'Mi historia entre tus dedos', 'Luis Alfonso'),
  ('s482', 'Si supieras', 'Luisito Muñoz'),
  ('s483', 'Angel o demonio', 'Luisito Muñoz'),
  ('s484', 'Me salio maestra', 'Luis Alberto Posada'),
  ('s485', 'Me tomas y me dejas', 'Luis Alberto Posada'),
  ('s486', 'Rondando tu esquina', 'Julio Jaramillo'),
  ('s487', 'Cinco centavitos', 'Julio Jaramillo'),
  ('s488', 'No me toquen ese vals', 'Julio Jaramillo'),
  ('s489', 'Odiame', 'Julio Jaramillo'),
  ('s490', 'Reminicencias', 'Julio Jaramillo'),
  ('s491', 'Bohemio y galan', 'Fernando Burbano'),
  ('s492', 'Historia de taxi', 'Ricardo Arjona'),
  ('s493', 'Mojado', 'Ricardo Arjona'),
  ('s494', 'Señora de las cuatro décadas', 'Ricardo Arjona'),
  ('s495', 'Mi novia se me esta poniendo vieja', 'Ricardo Arjona'),
  ('s496', 'Mujeres', 'Ricardo Arjona'),
  ('s497', 'Te conozco', 'Ricardo Arjona'),
  ('s498', 'El problema', 'Ricardo Arjona'),
  ('s499', 'La rubia del cabaret', 'Leonardo Favio'),
  ('s500', 'Hoy corte una flor', 'Leonardo Favio'),
  ('s501', 'Fuiste mía un verano', 'Leonardo Favio'),
  ('s502', 'Ella ya me olvidó', 'Leonardo Favio'),
  ('s503', 'O quiza simplemente te regale una rosa', 'Leonardo Favio'),
  ('s504', 'Dos gardenias', 'Leonardo Favio'),
  ('s505', 'Cama y mesa', 'Roberto Carlos'),
  ('s506', 'Ese tipo soy yo', 'Roberto Carlos'),
  ('s507', 'La promesa', 'Melendi'),
  ('s508', 'Cheque al portador', 'Melendi'),
  ('s509', 'Un violinista en tu tejado', 'Melendi'),
  ('s510', 'Amigo', 'Leo Dan'),
  ('s511', 'Te he prometido', 'Leo Dan'),
  ('s512', 'Esa pared', 'Leo Dan'),
  ('s513', 'El lado oscuro', 'Jarabe de Palo'),
  ('s514', 'La flaca', 'Jarabe de Palo'),
  ('s515', 'El ultimo beso', 'Alci Acosta'),
  ('s516', 'La copa rota', 'Alci Acosta'),
  ('s517', 'No renunciare', 'Alci Acosta'),
  ('s518', 'Devuelveme a mi chica', 'Los Hombres G'),
  ('s519', 'Ya me entere', 'Reik'),
  ('s520', 'Creo en ti', 'Reik'),
  ('s521', 'Yo te amo', 'Sandro'),
  ('s522', 'Cuánto te debo', 'Ricardo Fuentes'),
  ('s523', 'Dos amantes', 'Danny Rivera'),
  ('s524', 'En vida', 'Segundo Rosero'),
  ('s525', 'Hola soledad', 'Rolando La Serie'),
  ('s526', 'Morir de amor', 'Miguel Bosé'),
  ('s527', 'Evocación', 'Carlos Arturo'),
  ('s528', 'Mujer divina', 'Joe Cuba'),
  ('s529', 'Sabrás', 'Herencia de Timbiqui'),
  ('s530', 'Penas y alegrías del amor', 'Mario A. Quiroga'),
  ('s531', 'Tabaco y Chanel', 'Bacilos'),
  ('s532', 'Todo me gusta de ti', 'Danny Frank'),
  ('s533', '100 años', 'Carlos Rivera - Maluma'),
  ('s534', 'Para ti', 'Carlos Rivera - Maluma'),
  ('s535', 'Dos gardenias', 'Insolina'),
  ('s536', 'Madrigal', 'Insolina'),
  ('s537', 'Cariño malo', 'Los Kipus'),
  ('s538', 'Besame mucho', 'Armando Manzanero'),
  ('s539', 'La queria', 'Andi Lucas'),
  ('s540', 'No sufriré por nadie', 'Maicol Roser'),
  ('s541', 'La cantina', 'Hernan Gomez'),
  ('s542', 'El niño del tambor', 'Artista no indicado · Navidad'),
  ('s543', 'Feliz Navidad', 'Artista no indicado · Navidad'),
  ('s544', 'Navidad sin ti', 'Artista no indicado · Navidad'),
  ('s545', 'Los peces en el rio', 'Artista no indicado · Navidad'),
  ('s546', 'Mi burrito sabanero', 'Artista no indicado · Navidad'),
  ('s547', 'Noche de paz', 'Artista no indicado · Navidad'),
  ('s548', 'El año viejo', 'Artista no indicado · Navidad'),
  ('s549', 'Popurrí Juan Gabriel', 'Artista no indicado · Popurrís'),
  ('s550', 'Popurrí Nicky Jam', 'Artista no indicado · Popurrís'),
  ('s551', 'Popurrí Colombia', 'Artista no indicado · Popurrís'),
  ('s552', 'Despacito', 'Artista no indicado · Popurrís'),
  ('s553', 'Happy birthday', 'Artista no indicado · Cumpleaños'),
  ('s554', 'Las mañanitas', 'Artista no indicado · Cumpleaños'),
  ('s555', 'Las nochecitas', 'Artista no indicado · Cumpleaños'),
  ('s556', 'En tu día', 'Artista no indicado · Cumpleaños'),
  ('s557', 'Que Dios te bendiga', 'Artista no indicado · Cumpleaños'),
  ('s558', 'Novia mía', 'Artista no indicado · Cumpleaños'),
  ('s559', 'Quince primaveras', 'Artista no indicado · Cumpleaños'),
  ('s560', 'De niña a mujer', 'Artista no indicado · Cumpleaños'),
  ('s561', 'Mi niña bonita', 'Artista no indicado · Cumpleaños'),
  ('s562', 'Quince años llaneros', 'Artista no indicado · Cumpleaños'),
  ('s563', 'Motivos', 'Artista no indicado · Cumpleaños'),
  ('s564', 'Embrujo', 'Artista no indicado · Cumpleaños'),
  ('s565', 'No crezcas mas', 'Artista no indicado · Cumpleaños'),
  ('s566', 'Aunque no sea el mes de mayo', 'Artista no indicado · Madres'),
  ('s567', 'A la sombra de mamá', 'Artista no indicado · Madres'),
  ('s568', 'Es mi madre', 'Artista no indicado · Madres'),
  ('s569', 'Mujeres divinas', 'Artista no indicado · Madres'),
  ('s570', 'Canto a la madre', 'Artista no indicado · Madres'),
  ('s571', 'El camino de la vida', 'Artista no indicado · Madres'),
  ('s572', 'Los caminos de la vida', 'Artista no indicado · Madres'),
  ('s573', 'El tiempo no perdona', 'Artista no indicado · Madres'),
  ('s574', 'Cuando yo quería ser grande', 'Artista no indicado · Padres'),
  ('s575', 'Mi querido viejo', 'Artista no indicado · Padres'),
  ('s576', 'Mi vejez', 'Artista no indicado · Padres'),
  ('s577', 'Amigo', 'Artista no indicado · Padres'),
  ('s578', 'Que me digan viejo', 'Artista no indicado · Padres'),
  ('s579', 'El tiempo no perdona', 'Artista no indicado · Padres'),
  ('s580', 'El hombre que más te amo', 'Artista no indicado · Padres'),
  ('s581', 'Ya es tarde', 'Jorge García'),
  ('s582', 'Mi soledad', 'Jorge García'),
  ('s583', 'Mi realidad', 'Jorge García'),
  ('s584', 'Caídas', 'Jorge García'),
  ('s585', 'No solo a mi', 'Jorge García'),
  ('s586', 'Me da igual que te vayas', 'Jorge García'),
  ('s587', 'A mi pueblo', 'Jorge García'),
  ('s588', 'El más macho', 'Jorge García'),
  ('s589', 'A mi Colombia', 'Jorge García'),
  ('s590', 'Está vida', 'Jorge Celedon'),
  ('s591', 'Cuatro rosas', 'Jorge Celedon'),
  ('s592', 'Parranda en el cafetal', 'Jorge Celedon'),
  ('s593', 'Sin medir distancias', 'Diomedez Diaz'),
  ('s594', 'Sin saber que me espera', 'Diomedez Diaz'),
  ('s595', 'Mi muchacho', 'Diomedez Diaz'),
  ('s596', 'Mi niña bonita', 'Binomio de Oro'),
  ('s597', 'La gota fría', 'Carlos Vives'),
  ('s598', 'Los caminos de la vida', 'Carlos Vives'),
  ('s599', 'Señora', 'Carlos Vives'),
  ('s600', 'Ayer te llame', 'Artista no indicado · Merengues'),
  ('s601', 'Era mentira', 'Artista no indicado · Merengues'),
  ('s602', 'El Niagara en bicicleta', 'Artista no indicado · Merengues'),
  ('s603', 'La bilirrubina', 'Artista no indicado · Merengues'),
  ('s604', 'Bachata rosa', 'Artista no indicado · Merengues'),
  ('s605', 'Frío', 'Artista no indicado · Merengues'),
  ('s606', 'Junto a tu corazón', 'Artista no indicado · Merengues'),
  ('s607', 'Abusadora', 'Artista no indicado · Merengues'),
  ('s608', 'Pégame tu vicio', 'Artista no indicado · Merengues'),
  ('s609', 'La ventanita', 'Artista no indicado · Merengues'),
  ('s610', 'Suavemente', 'Artista no indicado · Merengues'),
  ('s611', 'Tu sonrisa', 'Artista no indicado · Merengues'),
  ('s612', 'Ojalá que llueva café', 'Artista no indicado · Merengues'),
  ('s613', 'Te compro tu novia', 'Artista no indicado · Merengues'),
  ('s614', 'Licor', 'Artista no indicado · Merengues'),
  ('s615', 'La dueña del swing', 'Artista no indicado · Merengues'),
  ('s616', 'Ya te olvide', 'Artista no indicado · Merengues'),
  ('s617', 'Ni tú ni yo', 'Artista no indicado · Merengues'),
  ('s618', 'Noches de fantasía', 'Artista no indicado · Merengues'),
  ('s619', 'Penas al viento', 'Artista no indicado · Merengues'),
  ('s620', 'Procura', 'Artista no indicado · Merengues'),
  ('s621', 'Separados', 'Artista no indicado · Merengues'),
  ('s622', 'Si algún día la ves', 'Artista no indicado · Merengues'),
  ('s623', 'Si me dejas no vale', 'Artista no indicado · Merengues'),
  ('s624', 'Dale Toño dale', 'Artista no indicado · Merengues'),
  ('s625', 'Eres ajena', 'Artista no indicado · Merengues'),
  ('s626', 'La gozadera', 'Artista no indicado · Merengues'),
  ('s627', 'El amor más grande del planeta', 'Artista no indicado · Merengues'),
  ('s628', 'Anoche hablamos del amor', 'Artista no indicado · Merengues'),
  ('s629', 'Predestinación', 'Artista no indicado · Música llanera'),
  ('s630', 'Egoísmo', 'Artista no indicado · Música llanera'),
  ('s631', 'Usted', 'Artista no indicado · Música llanera'),
  ('s632', 'Carrao carrao', 'Artista no indicado · Música llanera'),
  ('s633', 'Amor ideal', 'Artista no indicado · Música llanera'),
  ('s634', 'Ella', 'Artista no indicado · Música llanera'),
  ('s635', 'Como no voy a decirlo', 'Artista no indicado · Música llanera'),
  ('s636', 'A mi Colombia', 'Artista no indicado · Música llanera'),
  ('s637', 'Dos mujeres en mi vida', 'Artista no indicado · Música llanera'),
  ('s638', 'La muerte del Rusio Moro', 'Artista no indicado · Música llanera'),
  ('s639', 'Idilio', 'Artista no indicado · Salsa'),
  ('s640', 'Cali pachanguero', 'Artista no indicado · Salsa'),
  ('s641', 'Con la misma moneda', 'Artista no indicado · Salsa'),
  ('s642', 'Conteo regresivo', 'Artista no indicado · Salsa'),
  ('s643', 'Ojitos chinos', 'Artista no indicado · Salsa'),
  ('s644', 'En Barranquilla me quedo', 'Artista no indicado · Salsa'),
  ('s645', 'Como lo haces', 'Artista no indicado · Salsa'),
  ('s646', 'La cura', 'Artista no indicado · Salsa'),
  ('s647', 'Tu con el', 'Artista no indicado · Salsa'),
  ('s648', 'El preso', 'Artista no indicado · Salsa'),
  ('s649', 'La cita', 'Artista no indicado · Salsa'),
  ('s650', 'Si te dijeron', 'Artista no indicado · Salsa'),
  ('s651', 'La canoa rancha', 'Artista no indicado · Salsa'),
  ('s652', 'Oiga mire vea', 'Artista no indicado · Salsa'),
  ('s653', 'He tratado', 'Artista no indicado · Salsa'),
  ('s654', 'Homenaje al Grupo Niche', 'Artista no indicado · Salsa'),
  ('s655', 'Rebelion', 'Artista no indicado · Salsa'),
  ('s656', 'Conciencia', 'Artista no indicado · Salsa'),
  ('s657', 'Decisiones', 'Artista no indicado · Salsa'),
  ('s658', 'El cantante', 'Artista no indicado · Salsa'),
  ('s659', 'Hasta ayer', 'Artista no indicado · Salsa'),
  ('s660', 'La vida es un carnaval', 'Artista no indicado · Salsa'),
  ('s661', 'Pedro Navajas', 'Artista no indicado · Salsa'),
  ('s662', 'Amor y control', 'Artista no indicado · Salsa'),
  ('s663', 'Son de la loma', 'Artista no indicado · Salsa'),
  ('s664', 'Te conozco bien', 'Artista no indicado · Salsa'),
  ('s665', 'Guantanamera', 'Artista no indicado · Salsa'),
  ('s666', 'Tu cariñito', 'Artista no indicado · Salsa'),
  ('s667', 'Monton de estrellas', 'Artista no indicado · Salsa'),
  ('s668', 'La vamo a tumbar', 'Artista no indicado · Salsa'),
  ('s669', 'No me conoces', 'Artista no indicado · Salsa'),
  ('s670', 'Flor palida', 'Artista no indicado · Salsa'),
  ('s671', 'Nadie como ella', 'Artista no indicado · Salsa'),
  ('s672', 'Tu amor me hace bien', 'Artista no indicado · Salsa'),
  ('s673', 'Lloraras', 'Artista no indicado · Salsa'),
  ('s674', 'Que alguien me diga', 'Artista no indicado · Salsa'),
  ('s675', 'Señora ley', 'Artista no indicado · Salsa'),
  ('s676', 'Talento de television', 'Artista no indicado · Salsa'),
  ('s677', 'Te va a doler', 'Artista no indicado · Salsa'),
  ('s678', 'De mi enamorate', 'Artista no indicado · Salsa'),
  ('s679', 'Fabricando fantasias', 'Artista no indicado · Salsa'),
  ('s680', 'Vivir mi vida', 'Artista no indicado · Salsa'),
  ('s681', 'El gran varon', 'Artista no indicado · Salsa'),
  ('s682', 'Bailando bachata', 'Artista no indicado · Bachata'),
  ('s683', 'Corazon sin cara', 'Artista no indicado · Bachata'),
  ('s684', 'Darte un beso', 'Artista no indicado · Bachata'),
  ('s685', 'La carretera', 'Artista no indicado · Bachata'),
  ('s686', 'Quien eres tu', 'Artista no indicado · Bachata'),
  ('s687', 'Donde estan mis amigos', 'Artista no indicado · Bachata'),
  ('s688', 'Hoja en blanco', 'Artista no indicado · Bachata'),
  ('s689', 'Me sobran las palabras', 'Artista no indicado · Bachata'),
  ('s690', 'Mi bendicion', 'Artista no indicado · Bachata')
;

insert into public.songs (id, title, artist)
select id, title, artist from jg_songs_seed
on conflict (id) do update set title = excluded.title, artist = excluded.artist;
delete from public.songs s where not exists (select 1 from jg_songs_seed t where t.id = s.id);

do $$
begin
  if (select count(*) from public.songs) <> 690 then
    raise exception 'El catálogo debería tener 690 canciones y tiene %.', (select count(*) from public.songs);
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 3. Solicitudes: contrato, validación y protección contra abusos
-- ---------------------------------------------------------------------
-- Elimina primero todas las políticas previas de estas tablas (se recrean en
-- la sección 4); así ninguna política antigua bloquea los cambios de columnas.
do $$
declare p record;
begin
  for p in
    select policyname, tablename from pg_policies
     where schemaname = 'public' and tablename in ('requests', 'settings', 'songs', 'admins')
  loop
    execute format('drop policy %I on public.%I', p.policyname, p.tablename);
  end loop;
end $$;

-- songs como jsonb (sin cambios si ya lo es)
do $$
declare t text;
begin
  select data_type into t from information_schema.columns
   where table_schema = 'public' and table_name = 'requests' and column_name = 'songs';
  if t = 'ARRAY' then
    alter table public.requests alter column songs type jsonb using to_jsonb(songs);
  elsif t in ('json', 'text', 'character varying') then
    alter table public.requests alter column songs type jsonb using songs::jsonb;
  end if;
end $$;

-- status: elimina restricciones CHECK previas sobre status y fija los valores
do $$
declare c record;
begin
  for c in
    select con.conname
      from pg_constraint con
      join pg_attribute att on att.attrelid = con.conrelid and att.attnum = any (con.conkey)
     where con.conrelid = 'public.requests'::regclass
       and con.contype = 'c'
       and att.attname = 'status'
  loop
    execute format('alter table public.requests drop constraint %I', c.conname);
  end loop;
end $$;

alter table public.requests alter column status drop default;
do $$
begin
  if (select data_type from information_schema.columns
       where table_schema = 'public' and table_name = 'requests' and column_name = 'status') <> 'text' then
    alter table public.requests alter column status type text using status::text;
  end if;
end $$;
update public.requests set status = 'attended'
 where status is not null and lower(status) in ('attended', 'atendida', 'atendido', 'done', 'completed', 'served');
update public.requests set status = 'pending'
 where status is null or status not in ('pending', 'attended');
alter table public.requests alter column status set default 'pending';
alter table public.requests alter column status set not null;
alter table public.requests add constraint requests_status_check check (status in ('pending', 'attended'));
alter table public.requests alter column created_at set default now();

-- Huella anónima del origen (hash de la IP, nunca la IP) para limitar envíos masivos
alter table public.requests add column if not exists client_hash text;
create index if not exists requests_created_at_idx on public.requests (created_at);
create index if not exists requests_client_hash_idx on public.requests (client_hash, created_at);

create or replace function public.validate_request()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  -- Límites ajustables (generosos para clientes reales, que comparten wifi en el local)
  c_max_songs        constant int      := 30;           -- canciones por solicitud
  c_per_origin       constant int      := 8;            -- solicitudes por origen…
  c_per_origin_win   constant interval := '10 minutes'; -- …en esta ventana
  c_global           constant int      := 60;           -- solicitudes totales…
  c_global_win       constant interval := '10 minutes'; -- …en esta ventana
  c_max_pending      constant int      := 150;          -- solicitudes pendientes acumuladas
  c_duplicate_win    constant interval := '30 minutes'; -- mismo nombre y mismas canciones

  item jsonb;
  n int;
  v_ids text[];
  v_headers json;
  v_ip text;
begin
  -- Recepción cerrada: se rechaza siempre (además de la política RLS)
  if not coalesce((select s.accepting_requests from public.settings s where s.id = 1), false) then
    raise exception 'RECEPCION_CERRADA' using errcode = 'P0001';
  end if;

  -- Nombre
  new.customer_name := btrim(coalesce(new.customer_name, ''));
  if char_length(new.customer_name) not between 1 and 80 or new.customer_name ~ '[[:cntrl:]]' then
    raise exception 'NOMBRE_NO_VALIDO' using errcode = 'P0001';
  end if;

  -- Canciones: lista de objetos {id, title, artist} que existen en el catálogo
  if new.songs is null or jsonb_typeof(new.songs) <> 'array' then
    raise exception 'CANCIONES_NO_VALIDAS' using errcode = 'P0001';
  end if;
  n := jsonb_array_length(new.songs);
  if n < 1 or n > c_max_songs then
    raise exception 'CANCIONES_NO_VALIDAS' using errcode = 'P0001';
  end if;
  for item in select value from jsonb_array_elements(new.songs) loop
    if jsonb_typeof(item) <> 'object'
       or (select count(*) from jsonb_object_keys(item)) <> 3
       or not exists (select 1 from public.songs s
                       where s.id = item->>'id' and s.title = item->>'title' and s.artist = item->>'artist') then
      raise exception 'CANCION_NO_VALIDA' using errcode = 'P0001';
    end if;
  end loop;
  select array_agg(value->>'id' order by value->>'id') into v_ids from jsonb_array_elements(new.songs);
  if (select count(distinct x) from unnest(v_ids) x) <> n then
    raise exception 'CANCIONES_NO_VALIDAS' using errcode = 'P0001';
  end if;

  -- Serializa las inserciones para que los conteos sean exactos (volumen bajo)
  perform pg_advisory_xact_lock(hashtext('jg_requests_insert'));

  -- Origen: hash de la IP del cliente si la API la facilita
  begin
    v_headers := nullif(current_setting('request.headers', true), '')::json;
  exception when others then
    v_headers := null;
  end;
  v_ip := btrim(split_part(coalesce(v_headers->>'cf-connecting-ip', v_headers->>'x-real-ip', v_headers->>'x-forwarded-for', ''), ',', 1));
  new.client_hash := case when v_ip <> '' then md5('jg-requests:' || v_ip) end;

  if new.client_hash is not null and
     (select count(*) from public.requests r
       where r.client_hash = new.client_hash and r.created_at > now() - c_per_origin_win) >= c_per_origin then
    raise exception 'DEMASIADAS_SOLICITUDES' using errcode = 'P0001';
  end if;
  if (select count(*) from public.requests r where r.created_at > now() - c_global_win) >= c_global then
    raise exception 'DEMASIADAS_SOLICITUDES' using errcode = 'P0001';
  end if;
  if (select count(*) from public.requests r where r.status = 'pending') >= c_max_pending then
    raise exception 'DEMASIADAS_SOLICITUDES' using errcode = 'P0001';
  end if;

  -- Duplicado accidental: mismo nombre y mismas canciones en poco tiempo
  if exists (select 1 from public.requests r
              where r.created_at > now() - c_duplicate_win
                and lower(r.customer_name) = lower(new.customer_name)
                and (select array_agg(e->>'id' order by e->>'id') from jsonb_array_elements(r.songs) e) = v_ids) then
    raise exception 'SOLICITUD_DUPLICADA' using errcode = 'P0001';
  end if;

  -- Valores que el visitante no puede decidir
  new.status := 'pending';
  new.created_at := now();
  return new;
end;
$$;

drop trigger if exists validate_request on public.requests;
create trigger validate_request
  before insert on public.requests
  for each row execute function public.validate_request();

-- Solo se permite cambiar el estado; el resto de la solicitud es inmutable
create or replace function public.protect_request_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.id is distinct from old.id
     or new.created_at is distinct from old.created_at
     or new.customer_name is distinct from old.customer_name
     or new.songs is distinct from old.songs
     or new.client_hash is distinct from old.client_hash then
    raise exception 'SOLO_SE_PUEDE_CAMBIAR_EL_ESTADO' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

drop trigger if exists protect_request_update on public.requests;
create trigger protect_request_update
  before update on public.requests
  for each row execute function public.protect_request_update();

-- Fila única de configuración
insert into public.settings (id, accepting_requests)
select 1, false where not exists (select 1 from public.settings where id = 1);

-- ---------------------------------------------------------------------
-- 4. Permisos y políticas RLS
-- ---------------------------------------------------------------------
-- Revoca todo lo anterior. En PostgreSQL, REVOKE a nivel de tabla también
-- elimina los permisos concedidos columna por columna.
revoke all on public.requests, public.settings, public.songs, public.admins from public, anon, authenticated;
revoke all on function public.is_admin() from public, anon, authenticated;
revoke all on function public.validate_request() from public, anon, authenticated;
revoke all on function public.protect_request_update() from public, anon, authenticated;

-- Concede solo lo imprescindible
grant select on public.settings to anon, authenticated;                    -- consultar disponibilidad
grant update (accepting_requests) on public.settings to authenticated;     -- + RLS: solo administrador
grant insert (customer_name, songs) on public.requests to anon, authenticated; -- + RLS y validación
grant select on public.requests to authenticated;                          -- + RLS: solo administrador
grant update (status) on public.requests to authenticated;                 -- + RLS: solo administrador
grant execute on function public.is_admin() to anon, authenticated;
-- public.songs y public.admins: sin permisos para la API (solo los leen funciones internas)

do $$
declare seq text;
begin
  seq := pg_get_serial_sequence('public.requests', 'id');
  if seq is not null then
    execute format('revoke all on sequence %s from public, anon, authenticated', seq);
    execute format('grant usage on sequence %s to anon, authenticated', seq);
  end if;
end $$;

alter table public.requests enable row level security;
alter table public.settings enable row level security;
alter table public.songs enable row level security;
alter table public.admins enable row level security;
-- (Las políticas previas ya se eliminaron al inicio de la sección 3.)

-- settings: cualquiera consulta la disponibilidad; solo el administrador la cambia
create policy settings_select_public on public.settings
  for select to anon, authenticated using (true);
create policy settings_update_admin on public.settings
  for update to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

-- requests: insertar solo con la recepción abierta; consultar y actualizar solo el administrador
create policy requests_insert_when_open on public.requests
  for insert to anon, authenticated
  with check (exists (select 1 from public.settings s where s.id = 1 and s.accepting_requests));
create policy requests_select_admin on public.requests
  for select to authenticated using ((select public.is_admin()));
create policy requests_update_admin on public.requests
  for update to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));
-- Sin políticas DELETE ni políticas en songs/admins: la API no puede borrar ni leerlas.

-- ---------------------------------------------------------------------
-- 5. Realtime
-- ---------------------------------------------------------------------
do $$
begin
  if not exists (select 1 from pg_publication_tables
                  where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'requests') then
    alter publication supabase_realtime add table public.requests;
  end if;
  if not exists (select 1 from pg_publication_tables
                  where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'settings') then
    alter publication supabase_realtime add table public.settings;
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 6. Autoprueba como visitante (anon). Todo lo que hace se deshace al final.
--    Si alguna comprobación falla, se cancela la transacción completa.
-- ---------------------------------------------------------------------
do $$
declare
  ok_song   constant jsonb := '[{"id":"s1","title":"Allá en el rancho","artist":"Vicente Fernández"}]';
  bad_title constant jsonb := '[{"id":"s1","title":"Otra canción","artist":"Vicente Fernández"}]';
  bad_id    constant jsonb := '[{"id":"s9999","title":"Allá en el rancho","artist":"Vicente Fernández"}]';
  r_closed text; r_valid text; r_title text; r_id text; r_status text; r_read text; r_settings text;
begin
  begin
    -- a) Recepción cerrada: debe rechazarse
    update public.settings set accepting_requests = false where id = 1;
    set local role anon;
    begin
      insert into public.requests (customer_name, songs) values ('AUTOPRUEBA', ok_song);
      r_closed := 'ACEPTADA';
    exception when others then r_closed := sqlerrm;
    end;
    reset role;

    -- b) Recepción abierta: válida se acepta; título o id falsos se rechazan
    update public.settings set accepting_requests = true where id = 1;
    set local role anon;
    begin
      insert into public.requests (customer_name, songs) values ('AUTOPRUEBA', ok_song);
      r_valid := 'ACEPTADA';
    exception when others then r_valid := sqlerrm;
    end;
    begin
      insert into public.requests (customer_name, songs) values ('AUTOPRUEBA 2', bad_title);
      r_title := 'ACEPTADA';
    exception when others then r_title := sqlerrm;
    end;
    begin
      insert into public.requests (customer_name, songs) values ('AUTOPRUEBA 3', bad_id);
      r_id := 'ACEPTADA';
    exception when others then r_id := sqlerrm;
    end;
    begin
      insert into public.requests (customer_name, songs, status) values ('AUTOPRUEBA 4', ok_song, 'attended');
      r_status := 'ACEPTADA';
    exception when others then r_status := sqlerrm;
    end;
    -- c) El visitante no puede leer solicitudes ni cambiar la disponibilidad
    begin
      perform 1 from public.requests limit 1;
      r_read := 'PERMITIDO';
    exception when others then r_read := sqlerrm;
    end;
    begin
      update public.settings set accepting_requests = false where id = 1;
      r_settings := 'PERMITIDO';
    exception when others then r_settings := sqlerrm;
    end;
    reset role;

    raise exception 'JG_AUTOPRUEBA_DESHACER';
  exception when others then
    if sqlerrm <> 'JG_AUTOPRUEBA_DESHACER' then raise; end if;
  end;

  if r_closed = 'ACEPTADA' then raise exception 'AUTOPRUEBA FALLIDA: se aceptó una solicitud con la recepción cerrada.'; end if;
  if r_valid <> 'ACEPTADA' then raise exception 'AUTOPRUEBA FALLIDA: se rechazó una solicitud válida (%).', r_valid; end if;
  if r_title = 'ACEPTADA' then raise exception 'AUTOPRUEBA FALLIDA: se aceptó un título que no corresponde al identificador.'; end if;
  if r_id = 'ACEPTADA' then raise exception 'AUTOPRUEBA FALLIDA: se aceptó una canción inexistente.'; end if;
  if r_status = 'ACEPTADA' then raise exception 'AUTOPRUEBA FALLIDA: el visitante pudo fijar el estado.'; end if;
  if r_read = 'PERMITIDO' then raise exception 'AUTOPRUEBA FALLIDA: el visitante puede leer solicitudes.'; end if;
  if r_settings = 'PERMITIDO' then raise exception 'AUTOPRUEBA FALLIDA: el visitante puede cambiar la disponibilidad.'; end if;
end $$;

commit;

-- ---------------------------------------------------------------------
-- 7. Verificación (solo lectura). El editor muestra este resultado.
-- ---------------------------------------------------------------------
select 'política'::text as tipo, (tablename || ' · ' || policyname)::text as elemento, (cmd || ' → ' || array_to_string(roles, ', '))::text as detalle
  from pg_policies where schemaname = 'public' and tablename in ('requests', 'settings', 'songs', 'admins')
union all
select 'permiso tabla', t.table_name::text, (t.grantee || ': ' || string_agg(t.privilege_type, ', ' order by t.privilege_type))::text
  from information_schema.role_table_grants t
 where t.table_schema = 'public' and t.table_name in ('requests', 'settings', 'songs', 'admins')
   and t.grantee in ('anon', 'authenticated', 'PUBLIC')
 group by t.table_name, t.grantee
union all
-- Permisos concedidos solo a algunas columnas (no heredados de un permiso de tabla)
select 'permiso columna', (c.table_name || '.' || c.column_name)::text, (c.grantee || ': ' || string_agg(c.privilege_type, ', ' order by c.privilege_type))::text
  from information_schema.column_privileges c
 where c.table_schema = 'public' and c.table_name in ('requests', 'settings', 'songs', 'admins')
   and c.grantee in ('anon', 'authenticated', 'PUBLIC')
   and not exists (select 1 from information_schema.role_table_grants t
                    where t.table_schema = 'public' and t.table_name = c.table_name
                      and t.grantee = c.grantee and t.privilege_type = c.privilege_type)
 group by c.table_name, c.column_name, c.grantee
union all
select 'trigger', (event_object_table || ' · ' || trigger_name)::text, (action_timing || ' ' || event_manipulation)::text
  from information_schema.triggers where event_object_schema = 'public' and event_object_table = 'requests'
union all
select 'realtime', tablename::text, 'publicada' from pg_publication_tables
 where pubname = 'supabase_realtime' and schemaname = 'public' and tablename in ('requests', 'settings')
union all
select 'resumen', 'canciones en catálogo', count(*)::text from public.songs
union all
select 'resumen', 'administradores', count(*)::text from public.admins
union all
select 'resumen', 'recepción abierta', accepting_requests::text from public.settings where id = 1
order by 1, 2;
