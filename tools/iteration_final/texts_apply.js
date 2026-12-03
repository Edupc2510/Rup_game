// HISTORY ONLY — already applied in the final iteration. Do not run it again: locale/strings.csv is
// now the source of truth for translations (it also holds rows this script does not know).
// Applies the final-iteration text pass: English becomes the source text in scenes and scripts,
// the user's Spanish script (docs/Guion_textos_y_dialogos.docx, edited by the user) becomes the
// Spanish translation. Writes locale/strings.csv (keys,en,es).
// Usage: node apply.js <project root>
const fs = require("fs");
const path = require("path");
const ROOT = process.argv[2];
const rows = new Map(); // en -> es
const log = [];
const files = {};
function read(f) { if (!files[f]) files[f] = fs.readFileSync(path.join(ROOT, f), "utf8"); return files[f]; }
function row(en, es) { if (en === "") return; if (rows.has(en) && rows.get(en) !== es) log.push("CONFLICT " + en); rows.set(en, es); }
const q = (s) => s.replace(/\\/g, "\\\\").replace(/"/g, '\\"');
// Scene property values: every `= "old"` becomes `= "en"`.
function R(file, old, en, es) {
  let s = read(file); const a = `= "${q(old)}"`; const b = `= "${q(en)}"`;
  const n = s.split(a).length - 1;
  if (n === 0) { if (!s.includes(b) || en === "") log.push(`MISSING scene ${file}: ${old.slice(0, 60)}`); row(en, es); return; }
  files[file] = s.split(a).join(b); row(en, es);
}
// Script string literals: every "old" becomes "en".
function S(file, old, en, es) {
  let s = read(file); const a = `"${q(old)}"`; const b = `"${q(en)}"`;
  const n = s.split(a).length - 1;
  if (n === 0) { if (!s.includes(b) || en === "") log.push(`MISSING script ${file}: ${old.slice(0, 60)}`); row(en, es); return; }
  files[file] = s.split(a).join(b); row(en, es);
}
// Adds `prop = "en"` to the node whose header contains `header`.
function ADD(file, header, prop, en, es) {
  let s = read(file); const lines = s.split("\n"); let done = 0;
  for (let i = 0; i < lines.length; i++) {
    if (lines[i].startsWith("[node ") && lines[i].includes(header)) {
      let j = i + 1; let has = false;
      while (j < lines.length && lines[j] !== "" && !lines[j].startsWith("[")) { if (lines[j].startsWith(prop + " = ")) { lines[j] = `${prop} = "${q(en)}"`; has = true; } j++; }
      if (!has) lines.splice(j, 0, `${prop} = "${q(en)}"`);
      done++;
    }
  }
  if (!done) log.push(`MISSING node ${file}: ${header}`);
  files[file] = lines.join("\n"); row(en, es);
}
const T = (en, es) => row(en, es); // CSV only (menu, code with tr()).

const S1 = "scenes/sequences/s1_shadow_tutorial.tscn", S2 = "scenes/sequences/s2_body_tutorial.tscn",
  CAVE = "scenes/sequences/s2c_discovery_cave.tscn", HUB = "scenes/sequences/s3_underground_hub.tscn",
  I1 = "scenes/sequences/s4_installation_1.tscn", I2 = "scenes/sequences/s5_installation_2.tscn",
  BOSS = "scenes/sequences/s6_extraction_core.tscn", END = "scenes/sequences/ending.tscn";
const RUN = "scripts/runner2d/shadow_runner_2d.gd", MAIN = "scripts/main.gd", HUBG = "scripts/hub/hub_world.gd";

// ---- 1. Shadow tutorial (2D) ----------------------------------------------------------------
S(RUN, "El cuerpo no responde. Pero su sombra, sí.", "You woke up... Do you remember anything?", "Despertaste... ¿Recuerdas algo?");
R(S1, "Más adelante, la fábrica respira. Algo se mueve en la oscuridad.", "Hmm...|Sounds like you're not the only one awake down here.", "Uhm…|Suena a que no eres el único despierto aquí.");
S("scripts/runner2d/runner_lever_2d.gd", "Algo pesado se mueve más adelante.", "Looks like you did something. Keep it up.", "Parece que hiciste algo. Sigue así.");
R(S1, "Un rugido metálico a tu espalda. Algo enorme ha visto la sombra. ¡CORRE!", "Yep, you're not the only one awake. RUN!|EVERYONE IS COUNTING ON YOU!", "En efecto, no eres el único despierto. ¡CORRE!|¡TODOS DEPENDEN DE TI!");
S(RUN, "¡Corre!", "RUN!", "¡CORRE!");
R(S1, "El suelo se abre bajo la sombra. Todo cae... muy hondo.", "Looks like this is where your adventure begins...|Welcome back...|RUP", "Parece que este será el inicio de tu aventura…|Bienvenido de vuelta…|RUP");
S(RUN, "El suelo cede. Todo cae.", "", "");
S("scripts/runner2d/runner_hazard_2d.gd", "Los pinchos desgarran la sombra.", "Isn't it obvious that spikes kill you?||Let that be the last time you fall for this.||J – U – M – P", "¿No es obvio que los pinchos te matan?||Que sea la última vez que caes en esto.||SAL – TA");
S(RUN, "La sombra cae al vacío y se deshace.", "Nope, not that way.||Try to make it to the other side next time.||Tired of jumping?", "No, por ahí no era.||Trata de llegar al otro lado la próxima.||¿Te cansaste de saltar?");
S(RUN, "Sin luz, la sombra se deshace.", "No light, no shadow... Start over.||Try to go faster, the light is going out.||Tell me it wasn't you who turned off the light.", "Sin luz no hay sombra… Vuelve a empezar.||Trata de ir más rápido, la luz se apaga.||Dime que no fuiste tú el que apagó la luz.");
S(RUN, "La oscuridad alcanza la sombra y la devora.", "Next time let's run faster, okay?||And there goes our savior.", "Para la próxima corramos más rápido, ¿sí?||Y ahí va nuestro salvador.");
S(RUN, "La máquina te alcanza.", "Great. It caught you. Remember you can hide.||Say goodbye to your soul.", "Genial. Te alcanzó. Recuerda que puedes esconderte.||Dile adiós a tu alma.");
S(RUN, "La sombra se recompone.", "You woke up... blah blah blah. Now do it right.||Haven't we lived through this before?||Wow... déjà vu.", "Despertaste… bla bla bla. Ahora sí hazlo bien.||¿No habíamos vivido esto antes?||Wow… un déjà vu.");
S(RUN, "E   Tirar de la palanca", "E   Pull the lever", "E   Tirar de la palanca");
R(S1, "A / D para mover la sombra por la luz", "A / D to move the shadow through the light", "A / D para mover la sombra por la luz");
R(S1, "ESPACIO para saltar sobre las sombras de los objetos", "SPACE to jump onto the shadows of objects", "ESPACIO para saltar sobre las sombras de los objetos");
R(S1, "E junto a una palanca para accionarla", "E next to a lever to pull it", "E junto a una palanca para accionarla");
R(S1, "Los pinchos desgarran la sombra: sáltalos", "Spikes tear the shadow apart: jump over them", "Los pinchos desgarran la sombra: sáltalos");

// ---- 2. Body tutorial ------------------------------------------------------------------------
R(S2, "Caíste muy hondo. Al tocar el suelo, la sombra volvió a coserse al cuerpo.", "Do you remember more now? Get up and keep going.", "¿Ahora sí recuerdas más? Levántate y sigue.");
for (const h of ["HumoA", "HumoB", "HumoC", "HumoD", "HumoE", "HumoF"])
  ADD(S2, `name="${h}" type="Node3D" parent="Rooms/01_LaCaida/Humos"`, "death_message", "The smoke burns your cloth. Now you know.||You can't walk over the smoke.||Wait for them to stop, or find a way to shut them off.", "El humo quema tu tela. Ahora ya lo sabes.||No puedes pasar por encima del humo.||Espera a que se apaguen o busca apagarlos.");
R(S2, "Un laberinto de roca. Los conductos cierran el paso.", "A labyrinth...|How original.", "Un laberinto...|Qué innovador.");
R(S2, "El humo quema la tela. Algo tiene que apagarlo.", "Find a way to shut them off. There must be something around here.", "Busca cómo apagarlos, algo debe haber por ahí.");
R(S2, "Este conducto no para nunca. Algo pesado podría taparlo.", "Maybe that crate is there for a reason...", "Tal vez esa caja esté para algo…");
R(S2, "Ojos de metal cuelgan del techo. Algo mira a través de ellos: cruza cuando no te vean.", "I don't like those cameras one bit. Stay away from them.", "Esas cámaras no me gustan para nada, evítalas.");
R(S2, "Más allá del almacén, un túnel de roca baja hacia la oscuridad.", "Looks like we're getting close...", "Parece que nos acercamos...");
R(S2, "W A S D para caminar", "W A S D to walk", "W A S D para caminar");
R(S2, "El humo quema la tela. Pasa por donde no sopla.", "Smoke burns cloth. Cross where it isn't blowing.", "El humo quema la tela. Pasa por donde no sopla.");
R(S2, "Estos conductos soplan por turnos. Verde: pasa. Ámbar: va a soplar.", "These vents blow in turns. Green: go. Amber: about to blow.", "Estos conductos soplan por turnos. Verde: pasa. Ámbar: va a soplar.");
R(S2, "Camina contra una caja para empujarla", "Walk into a crate to push it", "Camina contra una caja para empujarla");
R(S2, "Una caja sobre la placa apaga un humo mientras siga encima", "A crate on the plate shuts off a vent for as long as it stays there", "Una caja sobre la placa apaga un humo mientras siga encima");
R(S2, "Una caja encima tapa un conducto de humo", "A crate on top plugs a smoke vent", "Una caja encima tapa un conducto de humo");
R(S2, "E para esconderte en un armario", "E to hide in a locker", "E para esconderte en un armario");
R(S2, "Esos ojos son suyos. Si su luz te alcanza, te atrapa: cruza cuando miren a otro lado.", "Those eyes belong to it. If their light reaches you, you're caught: cross when they look away.", "Esos ojos son suyos. Si su luz te alcanza, te atrapa: cruza cuando miren a otro lado.");

// ---- 3. Star cave ------------------------------------------------------------------------------
R(CAVE, "Un túnel de roca. Más adelante, una luz vieja sobre la piedra.", "Something's shining up ahead. Let's go!", "Algo brilla más adelante. ¡Vamos!");
R(CAVE, "La palanca cruje. Un humo se apaga y otro despierta.", "You shut off one smoke, but turned on the other.|Fix it.", "Desactivaste un humo, pero activaste el otro.|Arréglalo.");
for (const h of ["HumoE", "HumoF"])
  ADD(CAVE, `name="${h}" type="Node3D" parent="Rooms/01_AntesDeLaPuerta/Puzzle"`, "death_message", "You already know smoke burns you. Try again.", "Ya sabes que el humo te quema. Vuelve a intentarlo.");
R(CAVE, "Esa sombra eres tú. Q la suelta sobre la roca iluminada; Q otra vez vuelve al cuerpo.", "That shadow is you. Q releases it onto the lit rock; Q again returns to the body.", "Esa sombra eres tú. Q la suelta sobre la roca iluminada; Q otra vez vuelve al cuerpo.");
R(CAVE, "La Puerta de la Estrella. A la estrella le faltan dos rayos.", "We made it...", "Llegamos...");
R(CAVE, "Aire frío. Fuera, la niebla cubre un mundo entero.", "Honestly, I'd rather stay in the cave, you know?", "Sinceramente, me gustaría quedarme en la cueva, ¿sabes?");
S("scripts/cave/star_gate_sequence.gd", "Los dos fragmentos arden en tu tela. La estrella de la puerta te reconoce.", "The star on the door has been waiting for you.", "La estrella de la puerta te ha estado esperando.");
S("scripts/cave/star_gate_sequence.gd", "¡Corre! ¡Cruza la puerta!", "Run! Get through the door, now!", "¡Corre! ¡Cruza la puerta ya!");

R(CAVE, "Aquí no hay luz que sostenga la sombra.", "No light, no shadow, genius.", "No hay sombra sin luz, inteligente.");
// ---- 4. Underground world (hub) ------------------------------------------------------------------
R(HUB, "Fuera de la cueva, la niebla cubre un mundo entero. Restos de una vía se pierden en ella.", "Honestly, I'd rather stay in the cave, you know?|I remember the rails used to take us where we needed to go...", "Sinceramente, me gustaría quedarme en la cueva, ¿sabes?|Recuerdo que los rieles solían llevarnos a nuestro destino…");
R(HUB, "Un mundo entero bajo la tierra. A lo lejos, una torre respira. En algún lugar esperan los fragmentos de la estrella.", "A whole world underground... Let's get what you need and head back to the door.", "Todo un mundo bajo tierra… Consigamos lo que necesitas y regresemos a la puerta.");
R(HUB, "Sales de la instalación. El fragmento late contra la tela.", "You did it! Just one more to go.", "¡Lo lograste! Ahora te falta solo uno.");
R(HUB, "Sales de la instalación. Algo en la torre ha notado tu luz.", "Nice! Now we just have to go back, but watch out for...|That thing.", "¡Bien! Ahora solo falta regresar, pero ten cuidado con…|Esa cosa.");
S(HUBG, "Los dos fragmentos se buscan en tu tela... y se funden. La estrella vuelve a estar entera.", "You're the only one who can complete it. Can you feel it in your cloth?", "Tú eres el único capaz de completarla. ¿Lo sientes en tu tela?");
R(HUB, "E   Descender a la primera instalación", "", "");
R(HUB, "E   Descender a la segunda instalación", "", "");
S("scripts/library/sombra_sequence_door.gd", "Una cerradura en forma de estrella. Falta algo que encaje en ella.", "Looks like it's still missing something...", "Me parece que le sigue faltando algo...");
S("scripts/library/sombra_sequence_door.gd", "Ya no queda nada ahí dentro.", "You've already been in there, remember?", "Ya entraste ahí, ¿recuerdas?");
S("scripts/library/sombra_sequence_door.gd", "E   Entrar", "E   Enter", "E   Entrar");
S(HUBG, "Aquí abajo nada sostiene la silueta. La sombra se queda pegada al cuerpo.", "There's nowhere to cast your shadow here. Keep going.", "Aquí no hay dónde proyectar tu sombra, sigue así.");
S(HUBG, "La máquina te arrastra hacia la oscuridad... Despiertas otra vez en el camino.", "The machine devoured what little was left of you, but you get another chance.", "La máquina consumió lo poco que quedaba en ti, pero tienes otra oportunidad.");
S(HUBG, "La oscuridad del fondo te devuelve al camino.", "Let's not do that again.", "No volvamos a hacer eso.");
S(HUBG, "E   Salir del escondite", "E   Leave the hiding spot", "E   Salir del escondite");
R(HUB, "E para esconderte. La máquina patrulla estos caminos.", "E to hide. The machine patrols these paths.", "E para esconderte. La máquina patrulla estos caminos.");

// ---- 5. Installation 1 -------------------------------------------------------------------------
R(I1, "La primera sala de la instalación. Una reja corta el paso hacia el fondo.", "Looks like we have to raise that gate... But how?", "Parece ser que debemos levantar esa reja… ¿Pero cómo?");
R(I1, "Algo rechina tras la reja. La reja sube.", "The gate goes up. Let's keep going.", "La reja sube. Sigamos adelante.");
R(I1, "Una sola linterna, en una isla de roca. El suelo se hunde a su alrededor.", "I don't think we can move that lantern, but if we turn it...", "No creo que podamos mover esa linterna, pero si la rotamos...");
R(I1, "La palanca colgada cede. Falta otra.", "The lever gave way. One more to go.", "La palanca cedió. Falta otra.");
R(I1, "La palanca de la torre cede.", "Lever pulled. The door is open now.", "Palanca activada. La puerta está abierta ahora.");
for (const h of ["HumoC", "HumoD", "HumoE"])
  ADD(I1, `name="${h}" type="Node3D" parent="Rooms/02_DosPalancas/Puzzle"`, "death_message", "Again? Remember, you can't handle steam.", "¿Otra vez? Recuerda que no eres resistente al vapor.");
R(I1, "Un abismo parte la sala. Al otro lado, la salida.", "Hmm... I don't think you can reach the other side without a bridge.", "Uhm… no creo que puedas llegar al otro lado sin un puente.");
R(I1, "Al otro lado, algo cede: un puente baja sobre el abismo.", "Just what we wanted. A bridge.", "Justo lo que queríamos. Un puente.");
R(I1, "El aire vibra aquí. Algo todavía recuerda la luz.", "Even the air is full of hope here. Grab it and let's go.", "Incluso el aire se llena de esperanza aquí. Agárralo y vámonos.");
R(I1, "E junto a la linterna para encenderla", "E next to the lantern to light it", "E junto a la linterna para encenderla");
R(I1, "Q para soltar la sombra sobre la pared iluminada. Q otra vez vuelve al cuerpo.", "Q to release the shadow onto the lit wall. Q again returns to the body.", "Q para soltar la sombra sobre la pared iluminada. Q otra vez vuelve al cuerpo.");
S(MAIN, "Un fragmento de la estrella. Late como un corazón pequeño.", "It's as if the fragment were calling your name...", "Pareciera que el fragmento grita tu nombre…");
S(MAIN, "El segundo fragmento busca al primero. Juntos, vuelven a ser una estrella.", "The second fragment seeks the first. Together, they become a star again.", "El segundo fragmento busca al primero. Juntos, vuelven a ser una estrella.");
S(MAIN, "FRAGMENTO %d DE 2", "FRAGMENT %d OF 2", "FRAGMENTO %d DE 2");

// ---- 6. Installation 2 -------------------------------------------------------------------------
R(I2, "Un depósito sin corriente fija. La única lámpara respira: se enciende y se apaga sola.", "A depot with no steady power. Its only lamp breathes: it turns on and off by itself.", "Un depósito sin corriente fija. La única lámpara respira: se enciende y se apaga sola.");
R(I2, "La puerta enrejada sube. La luz no aguanta: vuelve al cuerpo.", "The barred door rises. The light won't hold: back to the body.", "La puerta enrejada sube. La luz no aguanta: vuelve al cuerpo.");
// Rooms 1 and 2: the vents blow while the lamp is lit. Room 3 (WHILE_DARK) gets its own text below.
{
  let s = read(I2); const old = `death_message = "El humo sopla cuando la lámpara se enciende. Cruza a oscuras."`;
  const marker = s.indexOf(`[node name="03_ElApagon"`);
  const head = s.slice(0, marker).split(old).join(`death_message = "The smoke blows when the lamp turns on. Cross in the dark."`);
  const tail = s.slice(marker).split(old).join(`death_message = "These vents blow in the dark. Cross while the lamp is lit."`);
  files[I2] = head + tail;
  row("The smoke blows when the lamp turns on. Cross in the dark.", "El humo sopla cuando la lámpara se enciende. Cruza a oscuras.");
  row("These vents blow in the dark. Cross while the lamp is lit.", "Estos conductos soplan a oscuras. Cruza mientras la lámpara esté encendida.");
}
R(I2, "Q suelta la sombra sobre la pared iluminada", "Q releases the shadow onto the lit wall", "Q suelta la sombra sobre la pared iluminada");
R(I2, "La luz respira. Si se apaga, la sombra vuelve al cuerpo: suéltala justo al encenderse y date prisa.", "The light breathes. If it goes out, the shadow returns to the body: release it right as it lights up, and hurry.", "La luz respira. Si se apaga, la sombra vuelve al cuerpo: suéltala justo al encenderse y date prisa.");
R(I2, "Los conductos van con la lámpara: mientras brilla, soplan. Cruza a oscuras.", "The vents follow the lamp: while it shines, they blow. Cross in the dark.", "Los conductos van con la lámpara: mientras brilla, soplan. Cruza a oscuras.");
R(I2, "Tres lámparas se pasan la corriente de una a otra, de izquierda a derecha.", "Three lamps pass the current from one to the next, left to right.", "Tres lámparas se pasan la corriente de una a otra, de izquierda a derecha.");
R(I2, "La puerta sube. Los conductos de la salida van con la última lámpara.", "The door rises. The vents by the exit follow the last lamp.", "La puerta sube. Los conductos de la salida van con la última lámpara.");
R(I2, "Las lámparas se relevan. Cuando dos brillan a la vez, la sombra puede pasar de una luz a la otra.", "The lamps take turns. When two shine at once, the shadow can cross from one light to the other.", "Las lámparas se relevan. Cuando dos brillan a la vez, la sombra puede pasar de una luz a la otra.");
R(I2, "Esta lámpara está torcida: empújala hasta el tope y su luz tocará la de sus vecinas.", "This lamp is crooked: push it up to the stop and its light will touch its neighbours'.", "Esta lámpara está torcida: empújala hasta el tope y su luz tocará la de sus vecinas.");
R(I2, "El centro de la sala se hundió. Dos lámparas, dos alientos distintos.", "The middle of the room has caved in. Two lamps, two different breaths.", "El centro de la sala se hundió. Dos lámparas, dos alientos distintos.");
R(I2, "La puerta sube. Esos conductos van al revés: soplan a oscuras.", "The door rises. Those vents work backwards: they blow in the dark.", "La puerta sube. Esos conductos van al revés: soplan a oscuras.");
R(I2, "Mientras alguien pise la placa, la lámpara de la izquierda no se apaga.", "While someone stands on the plate, the left lamp stays lit.", "Mientras alguien pise la placa, la lámpara de la izquierda no se apaga.");
R(I2, "Estos conductos van al revés: soplan cuando la lámpara del fondo se apaga.", "These vents work backwards: they blow when the back lamp goes out.", "Estos conductos van al revés: soplan cuando la lámpara del fondo se apaga.");
R(I2, "En el centro del depósito, algo brilla sobre un pedestal.", "In the middle of the depot, something shines on a pedestal.", "En el centro del depósito, algo brilla sobre un pedestal.");

// ---- 7. Boss ------------------------------------------------------------------------------------
R(BOSS, "La antesala del núcleo. El suelo se ha hundido al fondo; abajo, algo brilla en rojo.", "The core's antechamber. The floor has caved in at the back; below, something glows red.", "La antesala del núcleo. El suelo se ha hundido al fondo; abajo, algo brilla en rojo.");
R(BOSS, "La puerta enrejada sube. Algo, abajo, se mueve.", "The barred door rises. Something below is moving.", "La puerta enrejada sube. Algo, abajo, se mueve.");
R(BOSS, "Antes de pasar a la sombra, deja el cuerpo donde no llegue la luz roja.", "Before switching to the shadow, leave the body where the red light can't reach it.", "Antes de pasar a la sombra, deja el cuerpo donde no llegue la luz roja.");
R(BOSS, "Sus ventanas rojas se encienden por turnos. Detrás de la pared, pasos.", "Its red windows light up in turns. Behind the wall, footsteps.", "Sus ventanas rojas se encienden por turnos. Detrás de la pared, pasos.");
R(BOSS, "Una palanca. Falta la otra.", "One lever. One more to go.", "Una palanca. Falta la otra.");
R(BOSS, "Sus ventanas se encienden por turnos. Antes de soltar la sombra, mira dónde caerá la siguiente luz.", "Its windows light up in turns. Before releasing the shadow, check where the next light will fall.", "Sus ventanas se encienden por turnos. Antes de soltar la sombra, mira dónde caerá la siguiente luz.");
R(BOSS, "Esa lámpara solo arde mientras alguien pisa la placa.", "That lamp only burns while someone stands on the plate.", "Esa lámpara solo arde mientras alguien pisa la placa.");
R(BOSS, "Una galería de extracción. Al fondo, un pozo sin fondo.", "An extraction gallery. At the far end, a bottomless pit.", "Una galería de extracción. Al fondo, un pozo sin fondo.");
R(BOSS, "La cortina de humo no se abre sola: la sombra puede pararla.", "The smoke curtain won't open by itself: the shadow can stop it.", "La cortina de humo no se abre sola: la sombra puede pararla.");
R(BOSS, "El humo se detiene. ¡Vuelve al cuerpo y corre!", "The smoke stops. Back to the body, and run!", "El humo se detiene. ¡Vuelve al cuerpo y corre!");
R(BOSS, "Si algo te busca con la mirada, ponte detrás de una máquina o métete en una taquilla (E).", "If something searches for you with its gaze, get behind a machine or into a locker (E).", "Si algo te busca con la mirada, ponte detrás de una máquina o métete en una taquilla (E).");
R(BOSS, "Ahí está. La salida.", "There it is. The way out.", "Ahí está. La salida.");
R(BOSS, "Aquí solo hay una salida: la luz.", "There's only one way out here: the light.", "Aquí solo hay una salida: la luz.");
R(BOSS, "Algo enorme respira bajo el suelo roto. Sus ojos cuelgan del techo: que no te vean.", "Something huge breathes beneath the broken floor. Its eyes hang from the ceiling: don't let them see you.", "Algo enorme respira bajo el suelo roto. Sus ojos cuelgan del techo: que no te vean.");
R(BOSS, "Algo ahoga la luz desde abajo. Aprovecha cuando vuelve.", "Something smothers the light from below. Make the most of it when it comes back.", "Algo ahoga la luz desde abajo. Aprovecha cuando vuelve.");
R(BOSS, "La sala de bombas. Sus ventanas se encienden por turnos; sus pasos, detrás de la pared.", "The pump room. Its windows light up in turns; its footsteps, behind the wall.", "La sala de bombas. Sus ventanas se encienden por turnos; sus pasos, detrás de la pared.");
R(BOSS, "El suelo tiembla. Desde el pozo, algo inmenso se asoma... ¡Escóndete tras las máquinas!", "The ground shakes. From the pit, something immense peers out... Hide behind the machines!", "El suelo tiembla. Desde el pozo, algo inmenso se asoma... ¡Escóndete tras las máquinas!");
R(BOSS, "La estrella arde en el núcleo. Todo tiembla.", "The star blazes in the core. Everything shakes.", "La estrella arde en el núcleo. Todo tiembla.");
const BD = "scripts/boss/boss_director.gd";
S(BD, "La máquina ahoga la luz. Aprovecha los momentos en que vuelve.", "The machine smothers the light. Make the most of the moments it comes back.", "La máquina ahoga la luz. Aprovecha los momentos en que vuelve.");
S(BD, "La sala de bombas. La máquina camina entre las tuberías.", "The pump room. The machine walks among the pipes.", "La sala de bombas. La máquina camina entre las tuberías.");
S(BD, "La pared revienta. La máquina entra en la galería. ¡CORRE!", "The wall bursts. The machine breaks into the gallery. RUN!", "La pared revienta. La máquina entra en la galería. ¡CORRE!");
S(BD, "El corazón de la máquina. Aquí guarda todo lo que ha arrancado.", "The heart of the machine. This is where it keeps everything it has torn away.", "El corazón de la máquina. Aquí guarda todo lo que ha arrancado.");
S(BD, "La estrella arde. La luz entra en cada engranaje y la máquina se queda sin sombra.", "The star blazes. The light gets into every gear and the machine is left without a shadow.", "La estrella arde. La luz entra en cada engranaje y la máquina se queda sin sombra.");
S(BD, "Donde estaba la máquina, se abre un portal de luz.", "Where the machine stood, a portal of light opens.", "Donde estaba la máquina, se abre un portal de luz.");
S("scripts/boss/final_chase.gd", "La estrella sobrecarga el núcleo. Algo enorme despierta en la oscuridad... ¡Corre hacia el portal!", "The star overloads the core. Something huge wakes in the dark... Run for the portal!", "La estrella sobrecarga el núcleo. Algo enorme despierta en la oscuridad... ¡Corre hacia el portal!");
S("scripts/fx/escape_portal.gd", "Atraviesas la luz.", "You pass through the light.", "Atraviesas la luz.");
S("scripts/library/sombra_star_socket.gd", "E   Colocar la estrella", "E   Place the star", "E   Colocar la estrella");
S("scripts/library/sombra_star_socket.gd", "Una cerradura con forma de estrella. Hace falta la estrella entera.", "A star-shaped lock. It needs the whole star.", "Una cerradura con forma de estrella. Hace falta la estrella entera.");

// ---- 8. Ending ----------------------------------------------------------------------------------
R(END, "La estrella encontró su luz y la máquina se quedó sin sombra.", "The star found its light, and the machine was left without a shadow.", "La estrella encontró su luz y la máquina se quedó sin sombra.");
R(END, "Por el portal entra una claridad que nadie aquí abajo recordaba.", "Through the portal comes a brightness no one down here remembered.", "Por el portal entra una claridad que nadie aquí abajo recordaba.");
R(END, "Un cuerpo de tela y su sombra la cruzan juntos.", "A cloth body and its shadow cross it together.", "Un cuerpo de tela y su sombra la cruzan juntos.");
R(END, "GRACIAS POR JUGAR · PULSA ESPACIO", "THANK YOU FOR PLAYING · PRESS SPACE", "GRACIAS POR JUGAR · PULSA ESPACIO");

// ---- 9. General messages --------------------------------------------------------------------------
S(MAIN, "Una segunda silueta despierta en la luz.", "A second silhouette wakes in the light.", "Una segunda silueta despierta en la luz.");
S(MAIN, "La sombra se queda en la pared.", "The shadow stays on the wall.", "La sombra se queda en la pared.");
S(MAIN, "La tela se queda quieta. La pared empieza a respirar.", "The cloth goes still. The wall begins to breathe.", "La tela se queda quieta. La pared empieza a respirar.");
S(MAIN, "La sombra se pliega de vuelta en la tela.", "The shadow folds back into the cloth.", "La sombra se pliega de vuelta en la tela.");
S(MAIN, "La luz se apaga. La sombra regresa al cuerpo.", "The light goes out. The shadow returns to the body.", "La luz se apaga. La sombra regresa al cuerpo.");
S(MAIN, "Aquí no hay luz que sostenga la sombra.", "There's no light here to hold the shadow.", "Aquí no hay luz que sostenga la sombra.");
S(MAIN, "Tu sombra cae fuera de la luz. Ponte entre el farol y la pared.", "Your shadow falls outside the light. Stand between the lantern and the wall.", "Tu sombra cae fuera de la luz. Ponte entre el farol y la pared.");
S(MAIN, "Hace falta una pared iluminada para soltar la sombra.", "You need a lit wall to release the shadow.", "Hace falta una pared iluminada para soltar la sombra.");
S(MAIN, "Otra sombra ocupa ese lugar de la pared. Busca un hueco libre en la luz.", "Another shadow already fills that spot on the wall. Find a free gap in the light.", "Otra sombra ocupa ese lugar de la pared. Busca un hueco libre en la luz.");
S(MAIN, "Otra sombra aplasta la tuya contra el borde. Vuelve al cuerpo.", "Another shadow crushes yours against the edge. Back to the body.", "Otra sombra aplasta la tuya contra el borde. Vuelve al cuerpo.");
S(MAIN, "Algo afilado corta la silueta. La sombra vuelve al cuerpo.", "Something sharp cuts the silhouette. The shadow returns to the body.", "Algo afilado corta la silueta. La sombra vuelve al cuerpo.");
S(MAIN, "La sombra se repliega contigo.", "The shadow retreats with you.", "La sombra se repliega contigo.");
S("scripts/library/sombra_room.gd", "Demasiada luz: la sombra se disuelve antes de formarse.", "Too much light: the shadow dissolves before it can form.", "Demasiada luz: la sombra se disuelve antes de formarse.");
S("scripts/library/sombra_room.gd", "Las tuberías rompen la silueta en esa pared. Busca otra superficie.", "The pipes break up the silhouette on that wall. Find another surface.", "Las tuberías rompen la silueta en esa pared. Busca otra superficie.");
S("scripts/library/sombra_room.gd", "Más allá de la maquinaria, una línea fina de luz.", "Beyond the machinery, a thin line of light.", "Más allá de la maquinaria, una línea fina de luz.");
S(MAIN, "La linterna se enciende.", "The lantern lights up.", "La linterna se enciende.");
S(MAIN, "La linterna se apaga.", "The lantern goes out.", "La linterna se apaga.");
S(MAIN, "La mecha prende. El polvo se vuelve dorado.", "The wick catches. The dust turns golden.", "La mecha prende. El polvo se vuelve dorado.");
S(MAIN, "La linterna gira hacia otra pared.", "The lantern turns toward another wall.", "La linterna gira hacia otra pared.");
S("scripts/library/sombra_lever.gd", "El hierro responde a la mano de la pared.", "The iron answers the hand on the wall.", "El hierro responde a la mano de la pared.");
S("scripts/library/sombra_lift_column.gd", "La piedra cruje tras la barandilla.", "The stone creaks behind the railing.", "La piedra cruje tras la barandilla.");
S(MAIN, "Contienes el aliento.", "You hold your breath.", "Contienes el aliento.");
S(MAIN, "E   Tirar de la palanca", "E   Pull the lever", "E   Tirar de la palanca");
S(MAIN, "E   Encender / apagar", "E   Light / put out", "E   Encender / apagar");
S(MAIN, "E   Girar linterna", "E   Turn the lantern", "E   Girar linterna");
S("scripts/library/sombra_hide_spot.gd", "E   Esconderse", "E   Hide", "E   Esconderse");
S(MAIN, "E   Salir del escondite", "E   Leave the hiding spot", "E   Salir del escondite");
S("scripts/library/sombra_hazard.gd", "El humo quema la tela. Vuelves a intentarlo.", "The smoke burns the cloth. Try again.", "El humo quema la tela. Vuelves a intentarlo.");
R("scenes/library/Hazards/smoke_vent.tscn", "El humo quema la tela. Observa el conducto: cuando la luz está verde, se puede pasar.", "The smoke burns the cloth. Watch the vent: when its light is green, you can pass.", "El humo quema la tela. Observa el conducto: cuando la luz está verde, se puede pasar.");
S(MAIN, "La luz roja se clava en ti. Sus ojos te han visto.", "The red light pins you down. Its eyes have seen you.", "La luz roja se clava en ti. Sus ojos te han visto.");
S(MAIN, "La máquina te arranca del suelo... Despiertas de nuevo junto a la entrada.", "The machine tears you off the ground... You wake again by the entrance.", "La máquina te arranca del suelo... Despiertas de nuevo junto a la entrada.");
S(MAIN, "La sala vuelve a su sitio.", "The room settles back into place.", "La sala vuelve a su sitio.");
S("scripts/library/sombra_hint_trigger.gd", "Presiona E para activar", "Press E to activate", "Presiona E para activar");
S("scripts/runner2d/hint_trigger_2d.gd", "Presiona E para activar", "Press E to activate", "Presiona E para activar");
// The old demo (scenes/main.tscn) keeps working, in English too.
S(MAIN, "Un tercio de algo que una vez brilló.", "A third of something that once shone.", "Un tercio de algo que una vez brilló.");
S(MAIN, "FIN DE LA DEMO", "END OF THE DEMO", "FIN DE LA DEMO");
S(MAIN, "PULSA ESPACIO PARA JUGAR DE NUEVO", "PRESS SPACE TO PLAY AGAIN", "PULSA ESPACIO PARA JUGAR DE NUEVO");
S(MAIN, "PULSA ESPACIO PARA EMPEZAR", "PRESS SPACE TO START", "PULSA ESPACIO PARA EMPEZAR");

const L = "scenes/library/";
R(L + "Hazards/smoke_pipe.tscn", "El chorro de humo te alcanza. Espera a que el conducto se apague.", "The jet of smoke catches you. Wait for the pipe to go quiet.", "El chorro de humo te alcanza. Espera a que el conducto se apague.");
R(L + "Hazards/steam_vent.tscn", "El vapor quema la tela. Espera a que se apague antes de cruzar.", "The steam burns the cloth. Wait for it to stop before crossing.", "El vapor quema la tela. Espera a que se apague antes de cruzar.");
R(L + "Hazards/wall_crusher.tscn", "La prensa aplasta la silueta. Cruza cuando suba.", "The press crushes the silhouette. Cross when it rises.", "La prensa aplasta la silueta. Cruza cuando suba.");
R(L + "Hazards/wall_saw.tscn", "La sierra corta la silueta.", "The saw cuts the silhouette.", "La sierra corta la silueta.");
R(L + "Hazards/wall_spikes.tscn", "Los pinchos desgarran la sombra.", "The spikes tear the shadow apart.", "Los pinchos desgarran la sombra.");
R(L + "Hiding/boiler_hideout.tscn", "E   Meterse en la caldera", "E   Climb into the boiler", "E   Meterse en la caldera");
R(L + "Levers/pillar_lever.tscn", "El hierro responde a la mano de la sombra.", "The iron answers the shadow's hand.", "El hierro responde a la mano de la sombra.");
R(L + "World/core_gate.tscn", "E   Usar la estrella", "E   Use the star", "E   Usar la estrella");
R(L + "World/core_gate.tscn", "Una cerradura con forma de estrella. Hacen falta los dos fragmentos.", "A star-shaped lock. It needs both fragments.", "Una cerradura con forma de estrella. Hacen falta los dos fragmentos.");
// ---- Menu, options, credits (new) -----------------------------------------------------------------
T("Play", "Jugar"); T("Continue", "Continuar"); T("Options", "Opciones"); T("Quit", "Salir");
T("Resolution", "Resolución"); T("Language", "Idioma"); T("Back", "Volver"); T("Fullscreen", "Pantalla completa");
T("No saved game yet", "Aún no hay partida guardada");
T("Start a new game? Your saved progress will be replaced when the new game begins.", "¿Empezar una partida nueva? Tu progreso guardado se reemplazará cuando empiece la nueva partida.");
T("Yes", "Sí"); T("No", "No");
T("Credits", "Créditos");
T("Press SPACE to skip", "Pulsa ESPACIO para saltar");
T("Move the mouse to look around", "Mueve el ratón para mirar alrededor");
T("Saved game", "Partida guardada");

// ---- Write ---------------------------------------------------------------------------------------
for (const [f, s] of Object.entries(files)) fs.writeFileSync(path.join(ROOT, f), s);
const csvq = (s) => '"' + s.replace(/"/g, '""') + '"';
const out = ["keys,en,es"];
for (const [en, es] of rows) out.push([csvq(en), csvq(en), csvq(es)].join(","));
fs.mkdirSync(path.join(ROOT, "locale"), { recursive: true });
fs.writeFileSync(path.join(ROOT, "locale/strings.csv"), out.join("\n") + "\n");
console.log(log.join("\n"));
console.log("rows:", rows.size, "files:", Object.keys(files).length);
