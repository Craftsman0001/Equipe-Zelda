// =====================================================================================
// PHASE 4 : DÉMOLITION — DÉTECTION ET RÉSOLUTION DE COLLISIONS ENTRE CORPS RIGIDES
// On lance des boîtes (force appliquée hors du centre de masse -> translation + rotation)
// sur une tour de caisses. À chaque pas de simulation :
//   1) phase élargie : octree + sphères englobantes -> paires potentielles
//   2) phase restreinte : tests boîte-boîte et boîte-plan (sol) -> contacts
//   3) résolution : impulsions (restitution + friction), puis correction d'interpénétration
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
final int MAX_PROJECTILES = 8;

// Formes de boîtes : dimensions (x, y, z) et masse. Le tenseur d'inertie diffère pour chacune.
String[] nomsFormes = {"Boîte", "Planche", "Plaque"};
float[][] dimensionsFormes = {{80, 50, 50}, {170, 30, 40}, {110, 16, 110}};
float[] massesFormes = {5.0, 6.0, 4.0};

// Caisses de la tour
final float COTE_CAISSE = 50.0;
final float MASSE_CAISSE = 2.5;
final int POINTS_CAISSE = 50;
final int BONUS_TIR_RESTANT = 100;

// ---------------- Physique ----------------
RegistreDeForcesCorpsRigide registreForces = new RegistreDeForcesCorpsRigide();
GenerateurGraviteCorpsRigide generateurGravite = new GenerateurGraviteCorpsRigide(new Vecteur3D(0.0, GRAVITE, 0.0));
ArrayList<ProjectileBoite> projectiles = new ArrayList<ProjectileBoite>();
ArrayList<Caisse> caisses = new ArrayList<Caisse>();
ProjectileBoite dernier = null;
float accumulateurTemps = 0.0;
float echelleTemps = 1.0;

// Phase élargie : octree (racine assez grande pour contenir toute l'aire de jeu)
OcTree octree = new OcTree(new Vecteur3D(1100, -500, 0), 1700, 0, 2, 5);
int nombrePaires = 0;

// Phase restreinte + résolution
final float RESTITUTION = 0.35;
final float FRICTION = 0.55;
Plan sol = new Plan(new Vecteur3D(0.0, -1.0, 0.0), -SOL_Y);
DetecteurCollisions detecteur = new DetecteurCollisions();
CollisionData donneesCollision = new CollisionData(RESTITUTION);
ResolveurContactsCorpsRigide resolveur = new ResolveurContactsCorpsRigide(12, 200, FRICTION);
int nombreImpulsions = 0;

// Affichage
// [D] active/désactive TOUT le debug d'un coup (octree, sphères, contacts, repères, panneaux techniques).
// Les touches B, V, C, Z choisissent ensuite ce qui est montré quand le debug est actif.
boolean modeDebug = false;
boolean afficherVolumeEnglobant = false;
boolean afficherOctree = true;
boolean afficherContacts = true;
boolean afficherSommeil = false;
boolean afficherGuide = true;

// Gestion du temps
int dernierTempsMillis;
float dt;
float dtAffiche;

// Paramètres du tir (modifiés au clavier)
float azimut = 0.0;      // degrés, rotation autour de la verticale
float elevation = 30.0;  // degrés au-dessus de l'horizontale
float puissance = 650.0; // vitesse de départ du centre de masse (unités/s)
// Point d'application de la force en fraction des demi-dimensions de la boîte, dans [-1, 1]
Vecteur3D decalage = new Vecteur3D(-0.3, -0.3, 0.0);
int forme = 0;

// ---------------- Jeu ----------------
int niveau = 1;
int scoreTotal = 0;
int nombreTirs = 0;
int tirsRestants = 0;
float tourX;            // Position de la tour (centre de la base)
float tourZ;
String messageTir = "";
boolean niveauReussi = false;
boolean partieTerminee = false;
float minuterieNiveau = 0.0;     // Délai avant le niveau suivant
float tempsDepuisDernierTir = 0.0;
ArrayList<TexteFlottant> textesFlottants = new ArrayList<TexteFlottant>();

// Caméra orbitale
float camYaw = -0.5;
float camPitch = 0.35;
float camDist = 1900.0;
Vecteur3D camCible = new Vecteur3D(500.0, -100.0, 0.0);

int[] couleursTirs;
PFont police;

void setup() {
  size(1200, 700, P3D);
  smooth(4);

  // On effectue les tests avant d'exécuter le jeu
  new TestVecteur3D().executerTests();
  println();
  new TestPhase3().executerTests();
  println();
  new TestPhase4().executerTests();

  police = createFont("SansSerif", 32, true);
  textFont(police);

  couleursTirs = new int[] {
    color(255, 170, 60), color(90, 200, 255), color(200, 120, 255),
    color(120, 230, 140), color(255, 110, 140), color(240, 230, 110)
  };

  demarrerNiveau(1);
  dernierTempsMillis = millis();
}

// ---------------------------------------------------------------------------------
// Game loop
// ---------------------------------------------------------------------------------
void draw() {
  calculerDeltaTemps();
  mettreAJourPhysique(dt);
  mettreAJourJeu(dt);
  mettreAJourCamera();

  background(14, 18, 32);
  perspective(PI / 3.0, float(width) / float(height), 20, 30000);
  camera(camCible.x + camDist * cos(camPitch) * sin(camYaw),
         camCible.y - camDist * sin(camPitch),
         camCible.z + camDist * cos(camPitch) * cos(camYaw),
         camCible.x, camCible.y, camCible.z,
         0, 1, 0);

  dessinerDecor();
  dessinerZoneTour();

  for (ProjectileBoite p : projectiles) {
    p.dessiner_trace();
  }
  if (afficherGuide && peutTirer()) {
    dessinerGuideTrajectoire();
  }

  lights();
  for (Caisse c : caisses) {
    c.dessiner(modeDebug && afficherSommeil);
  }
  for (ProjectileBoite p : projectiles) {
    p.dessiner(210);
  }

  noLights();
  if (modeDebug && afficherVolumeEnglobant) {
    for (Caisse c : caisses) c.dessiner_volume_englobant();
    for (ProjectileBoite p : projectiles) p.dessiner_volume_englobant();
  }

  // Structure de partition de l'espace, visible en temps réel
  if (modeDebug && afficherOctree) {
    octree.dessiner();
  }

  // Aperçu de la boîte prête à être lancée (translucide) avec le point d'application et la force
  ProjectileBoite apercu = creerProjectile(color(255, 255, 255));
  if (peutTirer()) {
    lights();
    apercu.dessiner(90);
    noLights();
    if (modeDebug) apercu.dessiner_marqueurs(); // repère local, point d'application, centre de masse
    apercu.dessiner_fleche_force(puissance * 0.3);
  }

  if (modeDebug && afficherContacts) {
    dessinerContacts();
  }

  for (ProjectileBoite p : projectiles) {
    if (modeDebug && p.en_vol) {
      p.dessiner_marqueurs();
    }
  }

  // Position écran des textes flottants (calculée tant que la caméra 3D est active)
  for (TexteFlottant t : textesFlottants) {
    t.projeter();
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

ArrayList<CorpsRigide> tousLesCorps() {
  ArrayList<CorpsRigide> liste = new ArrayList<CorpsRigide>();
  for (ProjectileBoite p : projectiles) liste.add(p.corps);
  for (Caisse c : caisses) liste.add(c.corps);
  return liste;
}

void pasDeSimulation(float dtLocal) {
  ArrayList<CorpsRigide> corps = tousLesCorps();

  // 1) Les générateurs (gravité, poussée) remplissent les accumulateurs de force et de torque
  registreForces.appliquer_forces(dtLocal);

  // 2) Intégration de chaque corps éveillé
  for (CorpsRigide c : corps) {
    c.integrer_euler(dtLocal);
  }
  for (ProjectileBoite p : projectiles) {
    if (p.en_vol) p.enregistrer(dtLocal);
  }

  // 3) Détection (phase élargie puis restreinte)
  detecterCollisions(corps);
  marquerImpacts();

  // 4) Résolution par impulsions + correction des interpénétrations
  resolveur.resoudre(donneesCollision.contacts);
  nombreImpulsions = resolveur.impulsions_appliquees;

  // 5) Les corps immobiles depuis un moment s'endorment
  for (CorpsRigide c : corps) {
    c.mettre_a_jour_sommeil(dtLocal);
  }
}

// Phase élargie : l'octree ne garde que les paires dont les sphères englobantes se chevauchent.
// Phase restreinte : chaque paire passe le test boîte-boîte, et chaque boîte le test boîte-plan contre le sol.
void detecterCollisions(ArrayList<CorpsRigide> corps) {
  octree.vider();
  for (CorpsRigide c : corps) {
    octree.inserer(c);
  }
  ArrayList<ContactPotentiel> paires = octree.obtenir_collisions_potentielles();
  nombrePaires = paires.size();

  donneesCollision.vider();
  for (ContactPotentiel paire : paires) {
    detecteur.boite_et_boite(new Boite(paire.a), new Boite(paire.b), donneesCollision);
  }
  for (CorpsRigide c : corps) {
    // Un corps endormi posé au sol n'a pas besoin du test (il ne bougera pas)
    if (!c.endormi) {
      detecteur.boite_et_plan(new Boite(c), sol, donneesCollision);
    }
  }
}

// Un projectile "en vol" passe à l'état "impact" à son premier contact (fin de la trace)
void marquerImpacts() {
  for (ProjectileBoite p : projectiles) {
    if (!p.en_vol) continue;
    for (ContactCorpsRigide c : donneesCollision.contacts) {
      if (c.a == p.corps || c.b == p.corps) {
        p.en_vol = false;
        break;
      }
    }
  }
}

void dessinerContacts() {
  hint(DISABLE_DEPTH_TEST);
  for (ContactCorpsRigide c : donneesCollision.contacts) {
    if (c.a.endormi && (c.b == null || c.b.endormi)) continue; // contacts au repos : pas d'intérêt
    Vecteur3D bout = c.point.add(c.normale.mult(25.0 + c.penetration * 2.0));
    stroke(255, 160, 40);
    strokeWeight(2);
    line(c.point.x, c.point.y, c.point.z, bout.x, bout.y, bout.z);
    pushMatrix();
    translate(c.point.x, c.point.y, c.point.z);
    noStroke();
    fill(255, 50, 50);
    sphereDetail(6);
    sphere(4);
    popMatrix();
  }
  hint(ENABLE_DEPTH_TEST);
}

// ---------------------------------------------------------------------------------
// Niveaux : une tour (pyramide de caisses) de plus en plus grande et lointaine
// ---------------------------------------------------------------------------------
void demarrerNiveau(int n) {
  niveau = n;
  projectiles.clear();
  caisses.clear();
  registreForces.vider();
  dernier = null;
  niveauReussi = false;
  partieTerminee = false;
  tempsDepuisDernierTir = 0.0;

  tourX = 800 + 120 * min(n, 6) + random(-60, 60);
  tourZ = random(-180, 180);

  int base = min(2 + n, 5);          // nombre de caisses sur la rangée du bas
  int profondeur = (n >= 4) ? 2 : 1; // à partir du niveau 4 la tour a deux rangées d'épaisseur
  float pas = COTE_CAISSE + 2.0;  // petit jeu entre deux caisses voisines

  for (int rangee = 0; rangee < base; rangee++) {
    int nb = base - rangee;
    float y = SOL_Y - COTE_CAISSE / 2.0 - rangee * COTE_CAISSE - 0.2;
    for (int k = 0; k < nb; k++) {
      float z = tourZ + (k - (nb - 1) / 2.0) * pas;
      for (int p = 0; p < profondeur; p++) {
        float x = tourX + (p - (profondeur - 1) / 2.0) * pas;
        int teinte = ((rangee + k + p) % 2 == 0) ? color(196, 140, 78) : color(176, 120, 62);
        Caisse c = new Caisse(new Vecteur3D(x, y, z), COTE_CAISSE, MASSE_CAISSE, teinte);
        caisses.add(c);
        registreForces.ajouter(c.corps, generateurGravite);
      }
    }
  }

  tirsRestants = 2 + caisses.size() / 3;
  messageTir = "Niveau " + n + " : renversez les " + caisses.size() + " caisses en " + tirsRestants + " tirs !";
}

void mettreAJourJeu(float dtFrame) {
  float dtJeu = dtFrame * echelleTemps;
  tempsDepuisDernierTir += dtJeu;

  for (int i = textesFlottants.size() - 1; i >= 0; i--) {
    if (textesFlottants.get(i).vieillir(dtFrame)) textesFlottants.remove(i);
  }

  if (partieTerminee) return;

  // Caisses renversées : points
  int restantes = 0;
  for (Caisse c : caisses) {
    if (c.verifier_chute()) {
      scoreTotal += POINTS_CAISSE;
      textesFlottants.add(new TexteFlottant("+" + POINTS_CAISSE, c.corps.position, color(255, 210, 90)));
    }
    if (!c.tombee) restantes++;
  }

  if (niveauReussi) {
    minuterieNiveau -= dtFrame;
    if (minuterieNiveau <= 0) demarrerNiveau(niveau + 1);
    return;
  }

  if (restantes == 0) {
    int bonus = tirsRestants * BONUS_TIR_RESTANT;
    scoreTotal += bonus;
    niveauReussi = true;
    minuterieNiveau = 3.0;
    messageTir = "Tour détruite ! Bonus tirs restants : +" + bonus + " pts";
    return;
  }

  // Plus de tirs : on attend que tout se soit arrêté (ou 6 s) avant de conclure
  if (tirsRestants == 0 && (sceneImmobile() || tempsDepuisDernierTir > 6.0)) {
    partieTerminee = true;
    messageTir = "Plus de tirs : il reste " + restantes + " caisse(s) debout.";
  }
}

boolean sceneImmobile() {
  for (CorpsRigide c : tousLesCorps()) {
    if (!c.endormi) return false;
  }
  return true;
}

boolean peutTirer() {
  return tirsRestants > 0 && !niveauReussi && !partieTerminee;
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
  if (!peutTirer()) return;

  ProjectileBoite p = creerProjectile(couleursTirs[nombreTirs % couleursTirs.length]);
  registreForces.ajouter(p.corps, generateurGravite);
  registreForces.ajouter(p.corps, p.poussee);

  projectiles.add(p);
  dernier = p;
  nombreTirs++;
  tirsRestants--;
  tempsDepuisDernierTir = 0.0;

  // On garde un nombre limité de projectiles dans la scène (les plus anciens disparaissent)
  if (projectiles.size() > MAX_PROJECTILES) {
    ProjectileBoite ancien = projectiles.remove(0);
    registreForces.retirer_corps(ancien.corps);
  }
}

void reinitialiser() {
  scoreTotal = 0;
  nombreTirs = 0;
  textesFlottants.clear();
  demarrerNiveau(1);
}

// ---------------------------------------------------------------------------------
// Entrées
// ---------------------------------------------------------------------------------
void keyPressed() {
  if (key == CODED) {
    if (keyCode == LEFT)  azimut -= 1.0;
    if (keyCode == RIGHT) azimut += 1.0;
    if (keyCode == UP)    elevation += 1.0;
    if (keyCode == DOWN)  elevation -= 1.0;
    azimut = constrain(azimut, -60.0, 60.0);
    elevation = constrain(elevation, 2.0, 80.0);
    return;
  }

  char k = Character.toLowerCase(key);

  if (k == ' ') lancer();
  if (k == '+' || k == '=') puissance = constrain(puissance + 25.0, 300.0, 1100.0);
  if (k == '-' || k == '_') puissance = constrain(puissance - 25.0, 300.0, 1100.0);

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
  if (k == 'b') afficherOctree = !afficherOctree;
  if (k == 'c') afficherContacts = !afficherContacts;
  if (k == 'z') afficherSommeil = !afficherSommeil;
  if (k == 'd') modeDebug = !modeDebug;
}

void mouseDragged() {
  camYaw += (mouseX - pmouseX) * 0.006;
  camPitch = constrain(camPitch + (mouseY - pmouseY) * 0.006, 0.05, 1.45);
}

void mouseWheel(MouseEvent event) {
  camDist = constrain(camDist * (1.0 + event.getCount() * 0.06), 500.0, 5000.0);
}

// ---------------------------------------------------------------------------------
// Caméra : suit la boîte en vol, sinon cadre le lanceur et la tour
// ---------------------------------------------------------------------------------
void mettreAJourCamera() {
  Vecteur3D but;
  if (dernier != null && dernier.en_vol) {
    but = dernier.corps.position;
  } else {
    but = new Vecteur3D(tourX * 0.6, -100.0, tourZ * 0.5);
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
    translate(x, -1, 400);
    rotateX(HALF_PI);
    text(int(x / UNITES_PAR_METRE) + " m", 0, 0);
    popMatrix();
  }

  // Support de lancement
  stroke(110, 120, 150);
  strokeWeight(6);
  line(0, 0, 0, 0, HAUTEUR_DEPART + 25, 0);
}

// Socle sous la tour
void dessinerZoneTour() {
  noLights();
  stroke(255, 255, 255, 90);
  strokeWeight(1);
  pushMatrix();
  translate(tourX, -1, tourZ);
  rotateX(HALF_PI);
  fill(210, 70, 70, 90);
  ellipse(0, 0, 420, 420);
  fill(235, 205, 80, 90);
  ellipse(0, 0, 260, 260);
  popMatrix();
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
  rect(10, 10, 360, 200, 8);

  CorpsRigide c = apercu.corps;

  fill(255, 170, 60);
  textSize(18);
  text("DÉMOLITION - CORPS RIGIDES", 22, 20);

  fill(230, 235, 250);
  textSize(14);
  text("Forme [N] : " + nomsFormes[forme] + "   (m = " + nf(c.get_masse(), 0, 1) + " kg)", 22, 50);
  text("Azimut [flèches G/D] : " + nf(azimut, 0, 0) + " deg", 22, 70);
  text("Élévation [flèches H/B] : " + nf(elevation, 0, 0) + " deg", 22, 90);
  text("Vitesse de départ [+/-] : " + nf(puissance / UNITES_PAR_METRE, 0, 1) + " m/s", 22, 110);
  text("Point d'application [J/L I/K U/O] [0] :", 22, 135);
  text("  (" + nf(decalage.x, 0, 1) + ", " + nf(decalage.y, 0, 1) + ", " + nf(decalage.z, 0, 1) + ") x demi-dimensions", 22, 155);
  text("Ralenti [T] : " + (echelleTemps == 1.0 ? "non" : "oui (x0.2)") + "   LANCER : [ESPACE]", 22, 182);

  // --- Mode jeu : petit rappel des touches. Mode debug : panneau technique des collisions ---
  if (!modeDebug) {
    fill(8, 12, 26, 200);
    rect(10, 220, 360, 30, 8);
    fill(200, 210, 235);
    textSize(13);
    text("Debug [D] : non    Guide [G] : " + (afficherGuide ? "oui" : "non") + "    Recommencer [R]", 22, 227);
  } else {
    int eveilles = 0;
    ArrayList<CorpsRigide> corps = tousLesCorps();
    for (CorpsRigide k : corps) if (!k.endormi) eveilles++;

    fill(8, 12, 26, 200);
    rect(10, 220, 360, 166, 8);
    fill(120, 230, 140);
    textSize(15);
    text("COLLISIONS (debug [D] : oui)", 22, 230);
    textSize(14);
    text("Phase élargie (octree) : " + nombrePaires + " paire(s) potentielle(s)", 22, 252);
    text("Phase restreinte : " + donneesCollision.contacts.size() + " contact(s)", 22, 272);
    text("Résolution : " + nombreImpulsions + " impulsion(s) au dernier pas", 22, 292);
    text("Corps éveillés : " + eveilles + " / " + corps.size(), 22, 312);
    fill(200, 210, 235);
    textSize(12);
    text("Octree [B] " + (afficherOctree ? "oui" : "non") + "  Sphères [V] " + (afficherVolumeEnglobant ? "oui" : "non")
         + "  Contacts [C] " + (afficherContacts ? "oui" : "non"), 22, 336);
    text("Sommeil [Z] " + (afficherSommeil ? "oui" : "non") + "  Guide [G] " + (afficherGuide ? "oui" : "non")
         + "  Recommencer [R]", 22, 352);
    text("FPS : " + nf(frameRate, 0, 0), 22, 368);
  }

  // --- Score ---
  fill(8, 12, 26, 200);
  rect(width / 2 - 210, 10, 420, 62, 8);
  textAlign(CENTER, TOP);
  fill(255, 170, 60);
  textSize(20);
  text("Niveau " + niveau + "    Score : " + scoreTotal + "    Tirs restants : " + tirsRestants, width / 2, 16);
  fill(200, 210, 235);
  textSize(13);
  text(messageTir, width / 2, 46);

  // --- Télémétrie du dernier tir (debug seulement) ---
  if (modeDebug && dernier != null) {
    CorpsRigide k = dernier.corps;
    float w = k.velocite_angulaire.norme();

    fill(8, 12, 26, 200);
    rect(width - 390, 10, 380, 150, 8);
    textAlign(LEFT, TOP);
    fill(70, 230, 255);
    textSize(18);
    text("TÉLÉMÉTRIE DU DERNIER TIR", width - 378, 20);

    fill(230, 235, 250);
    textSize(14);
    String etat = dernier.en_vol ? "en vol" : (k.endormi ? "au repos (endormi)" : "après impact");
    text("État : " + etat + "    t = " + nf(dernier.temps_vol, 0, 2) + " s", width - 378, 50);
    text("Vitesse |v| : " + nf(k.velocite.norme() / UNITES_PAR_METRE, 0, 2) + " m/s", width - 378, 70);
    text("Vitesse angulaire |w| : " + nf(w, 0, 2) + " rad/s", width - 378, 90);
    text("Énergie cinétique : " + nf((k.get_energie_translation() + k.get_energie_rotation()) / (UNITES_PAR_METRE * UNITES_PAR_METRE), 0, 1) + " J", width - 378, 110);
    fill(180, 190, 215);
    textSize(12);
    text("Rouge : point de contact   Orange : normale du contact", width - 378, 136);
  }

  // --- Textes flottants (+50) ---
  textAlign(CENTER, CENTER);
  for (TexteFlottant t : textesFlottants) {
    t.dessiner();
  }

  // --- Fin de niveau / fin de partie ---
  if (niveauReussi || partieTerminee) {
    fill(8, 12, 26, 215);
    rect(width / 2 - 260, height / 2 - 70, 520, 140, 12);
    textAlign(CENTER, CENTER);
    textSize(30);
    if (niveauReussi) {
      fill(120, 230, 140);
      text("NIVEAU " + niveau + " RÉUSSI !", width / 2, height / 2 - 25);
      fill(230, 235, 250);
      textSize(16);
      text("Niveau suivant dans " + ceil(minuterieNiveau) + " s...", width / 2, height / 2 + 25);
    } else {
      fill(255, 110, 110);
      text("PARTIE TERMINÉE", width / 2, height / 2 - 25);
      fill(230, 235, 250);
      textSize(16);
      text("Score final : " + scoreTotal + "  (niveau " + niveau + ")    [R] pour rejouer", width / 2, height / 2 + 25);
    }
  }

  // --- Légende en bas ---
  textAlign(LEFT, BOTTOM);
  fill(150, 160, 185);
  textSize(12);
  if (modeDebug) {
    text("Souris : glisser = orbite, molette = zoom   |   Repère local : x rouge, y vert, z bleu   |   Axe cyan : rotation instantanée (w)", 14, height - 10);
  } else {
    text("Souris : glisser = orbite, molette = zoom", 14, height - 10);
  }

  hint(ENABLE_DEPTH_TEST);
}

// ---------------------------------------------------------------------------------
// Texte "+50" qui monte au-dessus d'une caisse renversée
// ---------------------------------------------------------------------------------
class TexteFlottant {
  String texte;
  Vecteur3D position;
  int couleur;
  float age = 0.0;
  final float DUREE = 1.4;
  float ecranX, ecranY;

  TexteFlottant(String texte, Vecteur3D position, int couleur) {
    this.texte = texte;
    this.position = new Vecteur3D(position);
    this.couleur = couleur;
  }

  // Retourne true quand le texte doit disparaître
  boolean vieillir(float dt) {
    age += dt;
    return age > DUREE;
  }

  void projeter() {
    float y = position.y - 40 - age * 60;
    ecranX = screenX(position.x, y, position.z);
    ecranY = screenY(position.x, y, position.z);
  }

  void dessiner() {
    float alpha = 255 * (1.0 - age / DUREE);
    fill(red(couleur), green(couleur), blue(couleur), alpha);
    textSize(22);
    text(texte, ecranX, ecranY);
  }
}