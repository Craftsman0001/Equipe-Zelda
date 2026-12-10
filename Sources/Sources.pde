// =====================================================================================
// PHASE 3 : JEU DE TIR BALISTIQUE 3D AVEC CORPS RIGIDES
// On lance des boîtes en leur appliquant une force EN DEHORS de leur centre de masse :
// la boîte part en translation (parabole) ET tourne sur elle-même (torque = r x F).
// =====================================================================================

// Constantes héritées de la phase 2 (utilisées par Contact.pde)
final float SEUIL_REPOS = 40.0;
final float FRICTION_MUR = 4.0;
final float VITESSE_MAX = 400.0;

// Unités : 1 mètre = 50 unités de monde. L'axe Y pointe vers le BAS (convention Processing) :
// le sol est en y = 0, les objets en l'air ont un y négatif et la gravité est dans le sens +Y.
final float UNITES_PAR_METRE = 50.0;
final float GRAVITE = 9.81 * UNITES_PAR_METRE;
final float SOL_Y = 0.0;
final float HAUTEUR_DEPART = -120.0;

// Simulation à pas fixe (la stabilité de l'intégrateur ne dépend pas du FPS)
final float DT_PHYSIQUE = 1.0 / 120.0;
final float DUREE_POUSSEE = 0.04;       // La force est appliquée pendant 40 ms
final float INTERVALLE_FANTOME = 0.12;  // Une image fantôme de l'orientation toutes les 0.12 s
final int MAX_PROJECTILES = 6;

// Formes de boîtes : dimensions (x, y, z) et masse. Le tenseur d'inertie diffère pour chacune.
String[] nomsFormes = {"Boîte", "Planche", "Plaque"};
float[][] dimensionsFormes = {{80, 50, 50}, {170, 30, 40}, {110, 16, 110}};
float[] massesFormes = {5.0, 6.0, 4.0};

// Physique
RegistreDeForcesCorpsRigide registreForces = new RegistreDeForcesCorpsRigide();
GenerateurGraviteCorpsRigide generateurGravite = new GenerateurGraviteCorpsRigide(new Vecteur3D(0.0, GRAVITE, 0.0));
ArrayList<ProjectileBoite> projectiles = new ArrayList<ProjectileBoite>();
ProjectileBoite dernier = null;
float accumulateurTemps = 0.0;
float echelleTemps = 1.0;

// Gestion du temps
int dernierTempsMillis;
float dt;
float dtAffiche;

// Paramètres du tir (modifiés au clavier)
float azimut = 0.0;      // degrés, rotation autour de la verticale
float elevation = 40.0;  // degrés au-dessus de l'horizontale
float puissance = 650.0; // vitesse de départ du centre de masse (unités/s)
// Point d'application de la force en fraction des demi-dimensions de la boîte, dans [-1, 1]
Vecteur3D decalage = new Vecteur3D(-0.3, -0.3, 0.0);
int forme = 0;
boolean afficherGuide = true;

// Cible et score
float cibleX;
float cibleZ;
final float RAYON_CIBLE = 120.0;
int scoreTotal = 0;
int nombreTirs = 0;
String messageTir = "";

// Caméra orbitale
float camYaw = -0.5;
float camPitch = 0.35;
float camDist = 1900.0;
Vecteur3D camCible = new Vecteur3D(500.0, -100.0, 0.0);


boolean afficherVolumeEnglobant = true;
OcTree octree = new OcTree(new Vecteur3D(1200, -500, 200), 2000, 0, 2, 4);

// Phase restreinte
final float RESTITUTION = 0.4;
Plan sol = new Plan(new Vecteur3D(0.0, -1.0, 0.0), -SOL_Y);
DetecteurCollisions detecteur = new DetecteurCollisions();
CollisionData donneesCollision = new CollisionData(RESTITUTION);
int nombrePaires = 0;
boolean afficherContacts = true;

int[] couleursTirs;
PFont police;

void setup() {
  size(1200, 700, P3D);
  smooth(4);

  // On effectue les tests avant d'exécuter le jeu
  TestVecteur3D test_vecteur_3D = new TestVecteur3D();
  test_vecteur_3D.executerTests();
  println();
  TestPhase3 test_phase_3 = new TestPhase3();
  test_phase_3.executerTests();
  println();
  new TestPhase4().executerTests();

  police = createFont("SansSerif", 32, true);
  textFont(police);

  couleursTirs = new int[] {
    color(255, 170, 60), color(90, 200, 255), color(200, 120, 255),
    color(120, 230, 140), color(255, 110, 140), color(240, 230, 110)
  };

  nouvelleCible();
  dernierTempsMillis = millis();
}

// ---------------------------------------------------------------------------------
// Game loop
// ---------------------------------------------------------------------------------
void draw() {
  calculerDeltaTemps();
  mettreAJourPhysique(dt);
  mettreAJourCamera();

  background(14, 18, 32);
  perspective(PI / 3.0, float(width) / float(height), 20, 30000);
  camera(camCible.x + camDist * cos(camPitch) * sin(camYaw),
         camCible.y - camDist * sin(camPitch),
         camCible.z + camDist * cos(camPitch) * cos(camYaw),
         camCible.x, camCible.y, camCible.z,
         0, 1, 0);

  dessinerDecor();
  dessinerCible();

  for (ProjectileBoite p : projectiles) {
    p.dessiner_trace();
  }
  if (afficherGuide) {
    dessinerGuideTrajectoire();
  }

  lights();
  for (ProjectileBoite p : projectiles) {
    p.dessiner(210);
    if (afficherVolumeEnglobant) {
      p.dessiner_volume_englobant();
    }
  }

  octree.dessiner();

  // Aperçu de la boîte prête à être lancée (translucide) avec le point d'application et la force
  ProjectileBoite apercu = creerProjectile(color(255, 255, 255));
  apercu.dessiner(90);
  noLights();
  apercu.dessiner_marqueurs();
  apercu.dessiner_fleche_force(puissance * 0.3);

  if (afficherContacts) {
    dessinerContacts();
  }

  for (ProjectileBoite p : projectiles) {
    p.dessiner_marqueurs();
    if (p.poussee.est_active()) {
      p.dessiner_fleche_force(puissance * 0.3);
    }
  }

  dessinerHUD(apercu);
}

void calculerDeltaTemps() {
  int mtn = millis();
  dt = (mtn - dernierTempsMillis) / 1000.0;
  dernierTempsMillis = mtn;
  dt = constrain(dt, 0, 0.05);
  dtAffiche = lerp(dtAffiche, dt, 0.1);
}

// ---------------------------------------------------------------------------------
// Physique : pas fixe + accumulateur
// ---------------------------------------------------------------------------------
void mettreAJourPhysique(float dtFrame) {
  accumulateurTemps += dtFrame * echelleTemps;

  int pas = 0;
  while (accumulateurTemps >= DT_PHYSIQUE && pas < 60) {
    pasDeSimulation(DT_PHYSIQUE);
    accumulateurTemps -= DT_PHYSIQUE;
    pas++;
  }
  if (pas >= 60) {
    accumulateurTemps = 0.0;
  }
}

void pasDeSimulation(float dtLocal) {
  // 1) Les générateurs (gravité, poussée) remplissent les accumulateurs de force et de torque
  registreForces.appliquer_forces(dtLocal);

  // 2) Intégration de chaque corps en vol
  for (int i = projectiles.size() - 1; i >= 0; i--) {
    ProjectileBoite p = projectiles.get(i);
    if (!p.en_vol) continue;

    p.corps.integrer_euler(dtLocal);
    p.enregistrer(dtLocal);

    if (p.verifier_atterrissage(SOL_Y)) {
      registreForces.retirer_corps(p.corps);
      evaluerTir(p);
    }
  }

  detecterCollisions();
}

// Phase élargie : l'octree ne garde que les paires dont les sphères englobantes se chevauchent.
// Phase restreinte : chaque paire passe le test boîte-boîte, et chaque boîte le test boîte-plan contre le sol.
void detecterCollisions() {
  octree.vider();
  for (ProjectileBoite p : projectiles) {
    octree.inserer(p.corps);
  }
  ArrayList<ContactPotentiel> paires = octree.obtenir_collisions_potentielles();
  nombrePaires = paires.size();

  donneesCollision.vider();
  for (ContactPotentiel paire : paires) {
    detecteur.boite_et_boite(new Boite(paire.a), new Boite(paire.b), donneesCollision);
  }
  for (ProjectileBoite p : projectiles) {
    detecteur.boite_et_plan(new Boite(p.corps), sol, donneesCollision);
  }
}

void dessinerContacts() {
  for (ContactCorpsRigide c : donneesCollision.contacts) {
    Vecteur3D bout = c.point.add(c.normale.mult(30.0 + c.penetration * 2.0));
    stroke(255, 160, 40);
    strokeWeight(2);
    line(c.point.x, c.point.y, c.point.z, bout.x, bout.y, bout.z);
    pushMatrix();
    translate(c.point.x, c.point.y, c.point.z);
    noStroke();
    fill(255, 50, 50);
    sphereDetail(6);
    sphere(5);
    popMatrix();
  }
}

// ---------------------------------------------------------------------------------
// Tir
// ---------------------------------------------------------------------------------
Vecteur3D directionTir() {
  float el = radians(elevation);
  float az = radians(azimut);
  return new Vecteur3D(cos(el) * cos(az), -sin(el), cos(el) * sin(az));
}

ProjectileBoite creerProjectile(int couleur) {
  Vecteur3D dimensions = new Vecteur3D(dimensionsFormes[forme][0], dimensionsFormes[forme][1], dimensionsFormes[forme][2]);
  float masse = massesFormes[forme];

  // Impulsion voulue J = m * v0, répartie sur DUREE_POUSSEE : F = J / duree
  Vecteur3D force = directionTir().mult(masse * puissance / DUREE_POUSSEE);

  // Point d'application dans le repère de la boîte (fraction des demi-dimensions)
  Vecteur3D pointLocal = new Vecteur3D(decalage.x * dimensions.x / 2.0,
                                       decalage.y * dimensions.y / 2.0,
                                       decalage.z * dimensions.z / 2.0);

  return new ProjectileBoite(dimensions, masse, new Vecteur3D(0.0, HAUTEUR_DEPART, 0.0), force, pointLocal, couleur);
}

void lancer() {
  ProjectileBoite p = creerProjectile(couleursTirs[nombreTirs % couleursTirs.length]);
  registreForces.ajouter(p.corps, generateurGravite);
  registreForces.ajouter(p.corps, p.poussee);

  projectiles.add(p);
  dernier = p;
  nombreTirs++;

  if (projectiles.size() > MAX_PROJECTILES) {
    ProjectileBoite ancien = projectiles.remove(0);
    registreForces.retirer_corps(ancien.corps);
  }
}

void evaluerTir(ProjectileBoite p) {
  float dx = p.corps.position.x - cibleX;
  float dz = p.corps.position.z - cibleZ;
  float distance = sqrt(dx * dx + dz * dz);

  if (distance < RAYON_CIBLE / 3.0) {
    p.points = 100;
  } else if (distance < RAYON_CIBLE * 2.0 / 3.0) {
    p.points = 50;
  } else if (distance < RAYON_CIBLE) {
    p.points = 25;
  } else {
    p.points = 0;
  }

  scoreTotal += p.points;
  messageTir = "Atterrissage à " + nf(distance / UNITES_PAR_METRE, 0, 1) + " m du centre de la cible : +" + p.points + " pts";

  if (p.points > 0) {
    nouvelleCible();
  }
}

void nouvelleCible() {
  cibleX = random(700, 1700);
  cibleZ = random(-300, 300);
}

void reinitialiser() {
  projectiles.clear();
  registreForces.vider();
  dernier = null;
  scoreTotal = 0;
  nombreTirs = 0;
  messageTir = "";
  nouvelleCible();
}

// ---------------------------------------------------------------------------------
// Entrées
// ---------------------------------------------------------------------------------
void keyPressed() {
  if (key == CODED) {
    if (keyCode == LEFT)  azimut -= 2.0;
    if (keyCode == RIGHT) azimut += 2.0;
    if (keyCode == UP)    elevation += 2.0;
    if (keyCode == DOWN)  elevation -= 2.0;
    azimut = constrain(azimut, -60.0, 60.0);
    elevation = constrain(elevation, 5.0, 80.0);
    return;
  }

  char k = Character.toLowerCase(key);

  if (k == ' ') lancer();
  if (k == '+' || k == '=') puissance = constrain(puissance + 25.0, 300.0, 1000.0);
  if (k == '-' || k == '_') puissance = constrain(puissance - 25.0, 300.0, 1000.0);

  // Point d'application de la force : J/L = axe x local, I/K = axe y local, U/O = axe z local
  if (k == 'j') decalage.x = constrain(decalage.x - 0.1, -1.0, 1.0);
  if (k == 'l') decalage.x = constrain(decalage.x + 0.1, -1.0, 1.0);
  if (k == 'i') decalage.y = constrain(decalage.y - 0.1, -1.0, 1.0);
  if (k == 'k') decalage.y = constrain(decalage.y + 0.1, -1.0, 1.0);
  if (k == 'u') decalage.z = constrain(decalage.z - 0.1, -1.0, 1.0);
  if (k == 'o') decalage.z = constrain(decalage.z + 0.1, -1.0, 1.0);
  if (k == '0') decalage = new Vecteur3D(0.0, 0.0, 0.0); // Force au centre de masse : aucune rotation

  if (k == 'n') forme = (forme + 1) % nomsFormes.length;
  if (k == 't') echelleTemps = (echelleTemps == 1.0) ? 0.2 : 1.0;
  if (k == 'g') afficherGuide = !afficherGuide;
  if (k == 'r') reinitialiser();
  if (k == 'v') afficherVolumeEnglobant = !afficherVolumeEnglobant;
  if (k == 'c') afficherContacts = !afficherContacts;
}

void mouseDragged() {
  camYaw += (mouseX - pmouseX) * 0.006;
  camPitch = constrain(camPitch + (mouseY - pmouseY) * 0.006, 0.05, 1.45);
}

void mouseWheel(MouseEvent event) {
  camDist = constrain(camDist * (1.0 + event.getCount() * 0.06), 500.0, 5000.0);
}

// ---------------------------------------------------------------------------------
// Caméra : suit la boîte en vol, sinon cadre le lanceur et la cible
// ---------------------------------------------------------------------------------
void mettreAJourCamera() {
  Vecteur3D but;
  if (dernier != null && dernier.en_vol) {
    but = dernier.corps.position;
  } else {
    but = new Vecteur3D(max(300.0, cibleX * 0.55), -80.0, cibleZ * 0.5);
  }
  camCible.x = lerp(camCible.x, but.x, 0.06);
  camCible.y = lerp(camCible.y, but.y, 0.06);
  camCible.z = lerp(camCible.z, but.z, 0.06);
}

// ---------------------------------------------------------------------------------
// Dessin de la scène
// ---------------------------------------------------------------------------------
void dessinerDecor() {
  noLights();

  // Sol
  noStroke();
  fill(26, 34, 54);
  beginShape(QUADS);
  vertex(-600, 2, -1000);
  vertex(3000, 2, -1000);
  vertex(3000, 2, 1000);
  vertex(-600, 2, 1000);
  endShape();

  // Grille (un trait plus clair tous les 10 m)
  strokeWeight(1);
  for (int x = -500; x <= 3000; x += 100) {
    if (x % 500 == 0) stroke(100, 120, 170); else stroke(50, 64, 98);
    line(x, 0, -1000, x, 0, 1000);
  }
  stroke(50, 64, 98);
  for (int z = -1000; z <= 1000; z += 100) {
    line(-600, 0, z, 3000, 0, z);
  }

  // Distances écrites à plat sur le sol
  fill(170, 190, 230);
  textAlign(CENTER, CENTER);
  textSize(60);
  for (int x = 0; x <= 3000; x += 500) {
    pushMatrix();
    translate(x, -1, 80);
    rotateX(HALF_PI);
    text(int(x / UNITES_PAR_METRE) + " m", 0, 0);
    popMatrix();
  }

  // Support de lancement
  stroke(110, 120, 150);
  strokeWeight(6);
  line(0, 0, 0, 0, HAUTEUR_DEPART + 25, 0);
}

void dessinerCible() {
  noLights();
  stroke(255, 255, 255, 120);
  strokeWeight(1);

  float[] rayons = {RAYON_CIBLE, RAYON_CIBLE * 2.0 / 3.0, RAYON_CIBLE / 3.0};
  int[] rouge = {210, 235, 80};
  int[] vert = {70, 205, 215};
  int[] bleu = {70, 80, 120};

  for (int i = 0; i < 3; i++) {
    pushMatrix();
    translate(cibleX, -1 - i * 1.5, cibleZ);
    rotateX(HALF_PI);
    fill(rouge[i], vert[i], bleu[i], 170);
    ellipse(0, 0, rayons[i] * 2.0, rayons[i] * 2.0);
    popMatrix();
  }
}

// Trajectoire théorique du centre de masse (parabole, sans frottement) pour aider à viser
void dessinerGuideTrajectoire() {
  Vecteur3D v0 = directionTir().mult(puissance);
  float y0 = HAUTEUR_DEPART;

  float discriminant = v0.y * v0.y - 2.0 * GRAVITE * y0;
  float tVol = (-v0.y + sqrt(discriminant)) / GRAVITE;

  noFill();
  stroke(255, 255, 255, 70);
  strokeWeight(1);
  beginShape();
  for (int i = 0; i <= 40; i++) {
    float t = tVol * i / 40.0;
    vertex(v0.x * t, y0 + v0.y * t + 0.5 * GRAVITE * t * t, v0.z * t);
  }
  endShape();
}

// ---------------------------------------------------------------------------------
// Interface (HUD) : dessinée en 2D par-dessus la scène
// ---------------------------------------------------------------------------------
void dessinerHUD(ProjectileBoite apercu) {
  hint(DISABLE_DEPTH_TEST);
  camera();
  perspective();
  noLights();
  textFont(police);
  textAlign(LEFT, TOP);

  // --- Panneau des paramètres de tir ---
  noStroke();
  fill(8, 12, 26, 200);
  rect(10, 10, 360, 252, 8);

  CorpsRigide c = apercu.corps;
  Matrix3 inertie = c.get_tenseur_inertie_local();
  float echelleI = UNITES_PAR_METRE * UNITES_PAR_METRE;

  fill(255, 170, 60);
  textSize(18);
  text("TIR BALISTIQUE - CORPS RIGIDES", 22, 20);

  fill(230, 235, 250);
  textSize(14);
  text("Forme [N] : " + nomsFormes[forme] + "   (m = " + nf(c.get_masse(), 0, 1) + " kg)", 22, 50);
  text("Azimut [flèches G/D] : " + nf(azimut, 0, 0) + " deg", 22, 70);
  text("Élévation [flèches H/B] : " + nf(elevation, 0, 0) + " deg", 22, 90);
  text("Vitesse de départ [+/-] : " + nf(puissance / UNITES_PAR_METRE, 0, 1) + " m/s", 22, 110);
  text("Point d'application [J/L  I/K  U/O] :", 22, 135);
  text("  (" + nf(decalage.x, 0, 1) + ", " + nf(decalage.y, 0, 1) + ", " + nf(decalage.z, 0, 1) + ") x demi-dimensions", 22, 155);
  text("  [0] = au centre de masse (aucune rotation)", 22, 175);
  text("Inertie (kg.m2) Ixx " + nf(inertie.m[0] / echelleI, 0, 2) + "  Iyy " + nf(inertie.m[4] / echelleI, 0, 2)
       + "  Izz " + nf(inertie.m[8] / echelleI, 0, 2), 22, 200);
  text("Ralenti [T] : " + (echelleTemps == 1.0 ? "non" : "oui (x0.2)") + "    Guide [G] : " + (afficherGuide ? "oui" : "non"), 22, 220);
  text("Réinitialiser [R]    LANCER : [ESPACE]", 22, 240);

  // --- Collisions : phase élargie vs phase restreinte ---
  fill(8, 12, 26, 200);
  rect(10, 272, 360, 70, 8);
  fill(120, 230, 140);
  textSize(14);
  text("Phase élargie (octree) : " + nombrePaires + " paire(s)", 22, 282);
  text("Phase restreinte : " + donneesCollision.contacts.size() + " contact(s)", 22, 302);
  fill(230, 235, 250);
  text("Sphères [V] : " + (afficherVolumeEnglobant ? "oui" : "non") + "    Contacts [C] : " + (afficherContacts ? "oui" : "non"), 22, 322);

  // --- Score ---
  fill(8, 12, 26, 200);
  rect(width / 2 - 170, 10, 340, 56, 8);
  textAlign(CENTER, TOP);
  fill(255, 170, 60);
  textSize(20);
  text("Score : " + scoreTotal + "     Tirs : " + nombreTirs, width / 2, 16);
  fill(200, 210, 235);
  textSize(13);
  text(messageTir, width / 2, 42);

  // --- Télémétrie du dernier tir ---
  if (dernier != null) {
    CorpsRigide k = dernier.corps;
    float w = k.velocite_angulaire.norme();
    Vecteur3D L = k.get_moment_cinetique();

    fill(8, 12, 26, 200);
    rect(width - 390, 10, 380, 212, 8);
    textAlign(LEFT, TOP);
    fill(70, 230, 255);
    textSize(18);
    text("TÉLÉMÉTRIE DU DERNIER TIR", width - 378, 20);

    fill(230, 235, 250);
    textSize(14);
    text("État : " + (dernier.en_vol ? "en vol" : "atterri") + "    t = " + nf(dernier.temps_vol, 0, 2) + " s", width - 378, 50);
    text("Centre de masse (m) : " + nf(k.position.x / UNITES_PAR_METRE, 0, 1) + ", "
         + nf(-k.position.y / UNITES_PAR_METRE, 0, 1) + ", " + nf(k.position.z / UNITES_PAR_METRE, 0, 1), width - 378, 70);
    text("Vitesse |v| : " + nf(k.velocite.norme() / UNITES_PAR_METRE, 0, 2) + " m/s", width - 378, 90);
    text("Vitesse angulaire |w| : " + nf(w, 0, 2) + " rad/s  (" + nf(w / TWO_PI, 0, 2) + " tr/s)", width - 378, 110);
    text("Moment cinétique |L| : " + nf(L.norme() / (UNITES_PAR_METRE * UNITES_PAR_METRE), 0, 2) + " kg.m2/s", width - 378, 130);
    text("Énergie de translation : " + nf(k.get_energie_translation() / (UNITES_PAR_METRE * UNITES_PAR_METRE), 0, 1) + " J", width - 378, 150);
    text("Énergie de rotation : " + nf(k.get_energie_rotation() / (UNITES_PAR_METRE * UNITES_PAR_METRE), 0, 1) + " J", width - 378, 170);

    fill(180, 190, 215);
    textSize(12);
    text("Jaune : centre de masse   Rose : point d'application", width - 378, 192);
  }

  // --- Légende en bas ---
  textAlign(LEFT, BOTTOM);
  fill(150, 160, 185);
  textSize(12);
  text("Souris : glisser = orbite, molette = zoom   |   Repère local : x rouge, y vert, z bleu   |   Axe cyan : rotation instantanee (w)", 14, height - 10);

  hint(ENABLE_DEPTH_TEST);
}
