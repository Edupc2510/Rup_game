// Final iteration 2 — texts of the final script (docs/Guion_textos_y_dialogos.docx, 03/12/2026).
// X(oldEnglish, newEnglish, spanish): replaces the quoted English text everywhere in scenes/ and
// scripts/ and updates locale/strings.csv (the old row goes, the new one is added).
// In the script: lines ending with a comma follow each other ("|"); lines without a comma are
// alternatives for the same event ("||"). Run once:  node texts_apply_v2.js <project root>
const fs = require("fs"), path = require("path");
const ROOT = process.argv[2];
const files = [];
(function walk(d) { for (const f of fs.readdirSync(d)) { const p = path.join(d, f); const st = fs.statSync(p); if (st.isDirectory()) walk(p); else if (/\.(tscn|gd)$/.test(f)) files.push(p); } })(path.join(ROOT, "scenes"));
(function walk(d) { for (const f of fs.readdirSync(d)) { const p = path.join(d, f); const st = fs.statSync(p); if (st.isDirectory()) walk(p); else if (/\.gd$/.test(f)) files.push(p); } })(path.join(ROOT, "scripts"));
const cache = {}; const read = (p) => (cache[p] ??= fs.readFileSync(p, "utf8"));
const csvPath = path.join(ROOT, "locale/strings.csv");
// CSV parse (quoted fields, "" escapes)
function parseCsv(t) { const rows = []; let i = 0, f = "", r = [], q = false; while (i < t.length) { const c = t[i]; if (q) { if (c === '"') { if (t[i + 1] === '"') { f += '"'; i++; } else q = false; } else f += c; } else { if (c === '"') q = true; else if (c === ",") { r.push(f); f = ""; } else if (c === "\n") { r.push(f); rows.push(r); r = []; f = ""; } else if (c !== "\r") f += c; } i++; } if (f !== "" || r.length) { r.push(f); rows.push(r); } return rows; }
const rows = parseCsv(fs.readFileSync(csvPath, "utf8"));
const header = rows.shift();
const map = new Map(rows.map((r) => [r[0], r[2]]));
const esc = (s) => s.replace(/\\/g, "\\\\").replace(/"/g, '\\"');
const log = [];
function X(oldEn, newEn, es) {
  let hits = 0;
  if (oldEn !== null) {
    const a = `"${esc(oldEn)}"`, b = `"${esc(newEn)}"`;
    for (const p of files) { const s = read(p); if (s.includes(a)) { cache[p] = s.split(a).join(b); hits++; } }
    if (!hits) log.push("NOT FOUND: " + oldEn.slice(0, 70));
    if (oldEn !== newEn) map.delete(oldEn);
  }
  if (newEn !== "") map.set(newEn, es);
}
const T = (en, es) => map.set(en, es);

// --- Hub ---
X("Honestly, I'd rather stay in the cave, you know?|I remember the rails used to take us where we needed to go...", "Honestly, I would have liked to stay in the cave, you know?", "Sinceramente, me hubiera gustado quedarme en la cueva, ¿sabes?");
// --- Installation 2 ---
X("A depot with no steady power. Its only lamp breathes: it turns on and off by itself.", "Looks like the power isn't stable here. You'll have to be quick, little one.", "Parece que la energía no es estable aquí. Tendrás que ser rápido, pequeñín.");
X("The barred door rises. The light won't hold: back to the body.", "The gate is up, let's keep going.", "Se levantó la reja, sigamos.");
X("The smoke blows when the lamp turns on. Cross in the dark.", "Looks like the smoke and the light are connected...", "Parece que el humo y la luz están conectados...");
X("Three lamps pass the current from one to the next, left to right.", "Is it just me, or do those three lamps seem connected?", "¿Soy yo o esas tres lámparas parecen conectarse?");
X("The door rises. The vents by the exit follow the last lamp.", "One step closer. Next room.", "Un paso más cerca. Siguiente habitación.");
X("The middle of the room has caved in. Two lamps, two different breaths.", "Looks like something big fell through here... Good thing it wasn't on us.", "Parece que algo grande cayó por aquí… Qué bueno que no fue sobre nosotros.");
X("The door rises. Those vents work backwards: they blow in the dark.", "What are you waiting for? You know where to go.", "¿Qué esperas? Ya sabes por dónde ir.");
X("These vents blow in the dark. Cross while the lamp is lit.", "Now they're the other way around... wow...", "Ahora están al revés... wow…");
X("In the middle of the depot, something shines on a pedestal.", "You're exceeding my expectations.", "Superas mis expectativas.");
X("The second fragment seeks the first. Together, they become a star again.", "The fragment seems to be looking for the door. Let's go.", "El fragmento parece buscar la puerta, vamos.");
// --- Boss ---
X("The core's antechamber. The floor has caved in at the back; below, something glows red.", "I don't want to know what's down there. I'll pass.", "No quiero saber qué hay ahí abajo, paso.");
X("Something huge breathes beneath the broken floor. Its eyes hang from the ceiling: don't let them see you.", "I don't think those eyes should see you...", "No creo que esos ojos deban verte...");
X("Something smothers the light from below. Make the most of it when it comes back.", "Looks like someone keeps turning off your light. Make your move while it's gone.", "Parece que alguien te está apagando la luz. Aprovecha cuando no esté.");
X("The barred door rises. Something below is moving.", "Done! Let's go. I feel like that thing down there is starting to move.", "¡Listo! Vamos. Siento que eso de abajo comienza a moverse.");
X("Its red windows light up in turns. Behind the wall, footsteps.", "Looks like it takes turns watching you through those windows.", "Parece que se turna para observarte por esas ventanas.");
X("The pump room. Its windows light up in turns; its footsteps, behind the wall.", "I can hear its footsteps behind...", "Escucho sus pasos detrás…");
X("One lever. One more to go.", "That's one. One more to go.", "Vamos una. Falta la otra.");
X("An extraction gallery. At the far end, a bottomless pit.", "Another bottomless pit... No thanks.", "Otro pozo sin fondo... No, gracias.");
X("The ground shakes. From the pit, something immense peers out... Hide behind the machines!", "IT'S HIM! HIDE BEHIND THE MACHINES!", "¡ES ÉL! ¡ESCÓNDETE TRAS LAS MÁQUINAS!");
X("The smoke stops. Back to the body, and run!", "The smoke stopped. Back to the body, and run!", "El humo se detuvo. ¡Vuelve al cuerpo y corre!");
X("The smoke curtain won't open by itself: the shadow can stop it.", "By now it's obvious you have to shut it off somehow.", "A este punto es obvio que tienes que desactivarla de algún modo.");
X("The heart of the machine. This is where it keeps everything it has torn away.", "What's that sound? Is it really the others?", "¿Qué suena aquí? ¿De verdad son los demás?");
X("A star-shaped lock. It needs the whole star.", "It's in your hands. You know what to do.", "Lo tienes en tus manos, sabes qué hacer.");
X("E   Place the star", "", "");
X("The star blazes in the core. Everything shakes.", "I've never seen it shine like this.", "Nunca la había visto brillar así.");
X("The star overloads the core. Something huge wakes in the dark... Run for the portal!", "THE TIME HAS COME! RUN, LITTLE ONE!", "¡LLEGÓ EL MOMENTO! ¡TOCA HUIR, PEQUEÑÍN!");
X("There it is. The way out.", "The way out. You made it...", "La salida. Lo lograste…");
X("You pass through the light.", "Thank you... Rup", "Gracias… Rup");
T("One more step.", "Un paso más.");
// --- Ending ---
X("The star found its light, and the machine was left without a shadow.", "You defeated the machine...", "Derrotaste a la máquina...");
X("Through the portal comes a brightness no one down here remembered.", "You saved everyone who was left down here...", "Salvaste a todos los que quedaban aquí...");
X("A cloth body and its shadow cross it together.", "And you freed those of us who couldn't escape...", "Y liberaste a los que no pudimos escapar...");
// --- General messages ---
X("A second silhouette wakes in the light.", "Shadow, I choose you.||Looks like your shadow wants to go another way.||I like your shadow better.", "Sombra, yo te elijo.||Al parecer tu sombra quiere ir por otro camino.||Tu sombra me cae mejor.");
X("The shadow stays on the wall.", "Your shadow stays still... How obedient.||Are you going to leave it there?||I guess you have a reason to leave your shadow there.", "Tu sombra se queda quieta... Qué obediente.||¿Vas a dejarla ahí?||Supongo que tienes una razón para dejar la sombra ahí.");
X("The cloth goes still. The wall begins to breathe.", "Back into the dark.||I think this works better...||Little shadow, we're back.", "Volvemos a la oscuridad.||Creo que esto sirve más...||Sombrita, volvimos.");
X("The shadow folds back into the cloth.", "Your shadow is part of you too.||Great, you caught your own shadow.||Just like at the start...||The best of both worlds.", "La sombra es parte también de ti.||Genial, capturaste tu propia sombra.||Como en un inicio...||Lo mejor de dos mundos.");
X("The light goes out. The shadow returns to the body.", "Uh... your shadow ran out of light.||No light... back to you.", "Eh… Tu sombra se quedó sin luz.||Sin luz… De vuelta a ti.");
X("There's no light here to hold the shadow.", "No light, no shadow, little one.", "Sin luz no hay sombra, pequeñín.");
X("Your shadow falls outside the light. Stand between the lantern and the wall.", "You do know the shadow only appears when you're between the lantern and the wall, right?||Step into the beam of light to get a shadow.", "¿Sí sabes que la sombra se crea si estás entre el farol y la pared? ¿Cierto?||Ponte dentro del haz de luz para tener sombra.");
X("You need a lit wall to release the shadow.", "Hmm... I don't see a lit wall to cast your shadow on...||You need a lit wall, little one.", "Uhm... No veo una pared iluminada para lanzar tu sombra…||Te falta una pared iluminada, pequeñín.");
X("Another shadow already fills that spot on the wall. Find a free gap in the light.", "Another shadow beat you to that spot...||Find a place where your shadow fits.", "Otra sombra te ganó el lugar…||Busca un lugar donde quepa tu sombra.");
X("Another shadow crushes yours against the edge. Back to the body.", "You just crushed your shadow. That shouldn't be legal.||Breaking news: YOU CRUSHED YOUR SHADOW.", "Acabas de aplastar a tu sombra. Eso no debería ser legal.||Noticia de último momento: APLASTASTE A TU SOMBRA.||El que se va a barranco… no, perdón, eso no va aquí.");
X("Something sharp cuts the silhouette. The shadow returns to the body.", "Try not to play with scissors.||You didn't have to fall there...||Measure your jump better. I don't want that to happen again.", "Trata de no jugar con tijeras.||No tenías que caer ahí...||Calcula mejor tu salto, no quiero que eso pase otra vez.");
X("The shadow retreats with you.", "Leaving your shadow outside? Take responsibility. Your shadow comes back to you.||You left your shadow alone. It came back to you; feel bad about what you did.", "¿Y dejar a tu sombra fuera? Hazte responsable. Tu sombra vuelve a ti.||Dejaste a tu sombra sola. Volvió a ti, siéntete mal por lo que hiciste.");
X("Too much light: the shadow dissolves before it can form.", "Too much light. Honestly, I don't know when I'm supposed to say this...", "Demasiada luz. Sinceramente, no sé cuándo se supone que diga esto…");
X("The pipes break up the silhouette on that wall. Find another surface.", "You can't release the shadow here. Look somewhere else, little one.", "No puedes soltar la sombra aquí, busca otro lado, pequeñín.");
X("The lantern lights up.", "You lit the lantern. Now what?", "Encendiste la linterna. ¿Ahora qué?");
X("The lantern goes out.", "You put out the lantern... You'd better have a good plan.", "Apagaste la linterna… Más te vale tener un buen plan.");
X("The wick catches. The dust turns golden.", "You lit the lantern. Can it turn?", "Encendiste la linterna. ¿Se puede girar?");
X("The lantern turns toward another wall.", "Side to side...||We turned it a bit.", "De lado a lado...||Giramos un poco.");
X("The iron answers the hand on the wall.", "You pulled the lever. CONGRATULATIONS!", "Activaste la palanca. ¡FELICITACIONES!");
X("The stone creaks behind the railing.", "I don't know how that works, but you lowered the stone.", "No sé cómo funciona eso, pero bajaste la piedra.");
X("You hold your breath.", "DON'T BREATHE.", "SIN RESPIRAR.");
X("The smoke burns the cloth. Try again.", "Your cloth isn't smoke-proof. Try again.", "Tu tela no es a prueba de humo. Vuelve a intentarlo.");
X("The smoke burns the cloth. Watch the vent: when its light is green, you can pass.", "Green means go. Wait for it.", "Verde significa pasar. Espera a que llegue.");
X("The red light pins you down. Its eyes have seen you.", "I don't think that's a good sign...", "No creo que eso sea una buena señal…");
X("The machine tears you off the ground... You wake again by the entrance.", "The machine didn't even leave your shadow...||The machine even licked its fingers.||The machine enjoyed how slow you were...", "La máquina no ha dejado ni tu sombra…||La máquina hasta se chupó los dedos.||La máquina disfrutó tu lentitud...");
X("The room settles back into place.", "Do you feel a kind of déjà vu?||Just like we started. Don't ruin it.", "¿Acaso sientes como un déjà vu?||Tal como empezamos, no lo arruines.");
// --- Pause menu, credits (new UI) ---
T("Paused", "Pausa"); T("Resume", "Continuar"); T("Main menu", "Menú principal");
T("Your progress is saved at the start of each area. Return to the main menu?", "Tu progreso se guarda al empezar cada zona. ¿Volver al menú principal?");
T("GAME DESIGNER", "DISEÑO DE JUEGO"); T("ART DIRECTION", "DIRECCIÓN DE ARTE"); T("NARRATIVE DESIGN", "DISEÑO NARRATIVO");
T("SOUND DESIGN", "DISEÑO DE SONIDO"); T("ASSETS & 3D MODELS", "RECURSOS Y MODELOS 3D"); T("THIRD-PARTY ASSETS", "RECURSOS DE TERCEROS");
T("Press E to talk", "Pulsa E para hablar");

for (const [p, s] of Object.entries(cache)) fs.writeFileSync(p, s);
const q = (s) => '"' + s.replace(/"/g, '""') + '"';
const out = [header.join(",")];
for (const [en, es] of map) out.push([q(en), q(en), q(es)].join(","));
fs.writeFileSync(csvPath, out.join("\n") + "\n");
console.log(log.join("\n")); console.log("rows", map.size, "files changed", Object.keys(cache).filter((p) => cache[p] !== undefined).length);
