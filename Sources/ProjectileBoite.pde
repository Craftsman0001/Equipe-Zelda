// Boîte lancée dans le jeu : un CorpsRigide + tout ce qui sert à bien voir son mouvement
// (trace du centre de masse, images fantômes de l'orientation, repère local, vecteur de rotation).
class ProjectileBoite {
  CorpsRigide corps;
  GenerateurForcePoussee poussee;
  Vecteur3D point_local; // Point d'application de la force, dans le repère de la boîte
  color couleur;

  boolean en_vol = true;
  int points = 0;
  float temps_vol = 0.0;

  ArrayList<Vecteur3D> trace = new ArrayList<Vecteur3D>();
  ArrayList<Matrix4> fantomes = new ArrayList<Matrix4>();
  int compteur_pas = 0;
  float temps_dernier_fantome = 0.0;

  ProjectileBoite(Vecteur3D dimensions, float masse, Vecteur3D position, Vecteur3D force,
                  Vecteur3D point_local, color couleur) {
    this.corps = new CorpsRigide(new Vecteur3D(position), new Vecteur3D(dimensions), masse, 0.995, 0.99);
    this.point_local = point_local;
    this.poussee = new GenerateurForcePoussee(force, point_local, DUREE_POUSSEE);
    this.couleur = couleur;
    trace.add(new Vecteur3D(position));
  }

  // Appelé après chaque pas d'intégration : mémorise la trace et les images fantômes
  void enregistrer(float dt) {
    temps_vol += dt;
    compteur_pas++;

    if (compteur_pas % 3 == 0 && trace.size() < 3000) {
      trace.add(new Vecteur3D(corps.position));
    }

    if (temps_vol - temps_dernier_fantome >= INTERVALLE_FANTOME) {
      temps_dernier_fantome = temps_vol;
      fantomes.add(new Matrix4(corps.get_transformation()));
      if (fantomes.size() > 60) {
        fantomes.remove(0);
      }
    }
  }

  // Les 8 coins de la boîte en coordonnées monde (via la matrice de transformation)
  ArrayList<Vecteur3D> coins_monde() {
    ArrayList<Vecteur3D> coins = new ArrayList<Vecteur3D>();
    float hx = corps.dimensions.x / 2.0;
    float hy = corps.dimensions.y / 2.0;
    float hz = corps.dimensions.z / 2.0;
    for (int sx = -1; sx <= 1; sx += 2) {
      for (int sy = -1; sy <= 1; sy += 2) {
        for (int sz = -1; sz <= 1; sz += 2) {
          coins.add(corps.point_local_vers_monde(new Vecteur3D(sx * hx, sy * hy, sz * hz)));
        }
      }
    }
    return coins;
  }

  // Arrêt simple quand le coin le plus bas touche le sol (ce n'est PAS une gestion de collisions :
  // pas de rebond ni de réaction, la boîte est simplement figée là où elle touche).
  boolean verifier_atterrissage(float sol_y) {
    float y_max = -1000000.0;
    for (Vecteur3D coin : coins_monde()) {
      if (coin.y > y_max) y_max = coin.y;
    }
    if (y_max < sol_y) return false;

    corps.position.y -= (y_max - sol_y);
    corps.velocite = new Vecteur3D();
    corps.velocite_angulaire = new Vecteur3D();
    corps.calculer_donnees_derivees();
    en_vol = false;
    return true;
  }

  // ---------- Affichage ----------

  void dessiner(int alpha) {
    // Images fantômes : orientations passées (effet chronophotographie)
    if (fantomes.size() > 0) {
      noFill();
      stroke(red(couleur), green(couleur), blue(couleur), 90);
      strokeWeight(1);
      for (Matrix4 m : fantomes) {
        pushMatrix();
        m.appliquer_processing();
        box(corps.dimensions.x, corps.dimensions.y, corps.dimensions.z);
        popMatrix();
      }
    }

    // Boîte courante : la matrice de transformation du corps rigide place et oriente le dessin
    pushMatrix();
    corps.get_transformation().appliquer_processing();
    dessiner_faces(alpha);
    popMatrix();
  }

  void dessiner_trace() {
    if (trace.size() < 2) return;
    noFill();
    stroke(red(couleur), green(couleur), blue(couleur), 220);
    strokeWeight(2);
    beginShape();
    for (Vecteur3D p : trace) {
      vertex(p.x, p.y, p.z);
    }
    endShape();
  }

  void dessiner_volume_englobant() {
    SphereEnglobante s = corps.get_sphere_englobante();
    pushMatrix();
    translate(s.centre.x, s.centre.y, s.centre.z);
    noFill();
    stroke(255, 255, 255, 80);
    strokeWeight(1);
    sphereDetail(12);         
    sphere(s.rayon);
    popMatrix();
  }

  // Éléments toujours visibles (dessinés sans test de profondeur) : centre de masse, repère local,
  // point d'application de la force, axe et vitesse de rotation.
  void dessiner_marqueurs() {
    hint(DISABLE_DEPTH_TEST);

    Vecteur3D c = corps.position;
    float hx = corps.dimensions.x / 2.0;
    float hy = corps.dimensions.y / 2.0;
    float hz = corps.dimensions.z / 2.0;

    // Repère local de la boîte : x rouge, y vert, z bleu
    strokeWeight(3);
    Vecteur3D ex = corps.point_local_vers_monde(new Vecteur3D(hx * 1.6, 0, 0));
    Vecteur3D ey = corps.point_local_vers_monde(new Vecteur3D(0, hy * 1.6, 0));
    Vecteur3D ez = corps.point_local_vers_monde(new Vecteur3D(0, 0, hz * 1.6));
    stroke(255, 80, 80);
    line(c.x, c.y, c.z, ex.x, ex.y, ex.z);
    stroke(80, 230, 120);
    line(c.x, c.y, c.z, ey.x, ey.y, ey.z);
    stroke(90, 150, 255);
    line(c.x, c.y, c.z, ez.x, ez.y, ez.z);

    // Bras de levier : du centre de masse au point d'application
    Vecteur3D pa = corps.point_local_vers_monde(point_local);
    strokeWeight(1);
    stroke(255, 90, 210, 200);
    line(c.x, c.y, c.z, pa.x, pa.y, pa.z);

    noStroke();
    fill(255, 90, 210);
    dessiner_sphere(pa, 5);

    // Vecteur vitesse angulaire (axe de rotation instantané) : cyan
    float w = corps.velocite_angulaire.norme();
    if (en_vol && w > 0.05) {
      Vecteur3D dir = new Vecteur3D(corps.velocite_angulaire);
      dir.normaliser();
      float longueur = constrain(w * 8.0, 30.0, 220.0);
      Vecteur3D bout = c.add(dir.mult(longueur));
      Vecteur3D bout_inverse = c.add(dir.mult(-longueur));
      stroke(70, 230, 255);
      strokeWeight(4);
      line(bout_inverse.x, bout_inverse.y, bout_inverse.z, bout.x, bout.y, bout.z);
      noStroke();
      fill(70, 230, 255);
      dessiner_sphere(bout, 6);
    }

    // Centre de masse : grosse sphère jaune
    noStroke();
    fill(255, 225, 40);
    dessiner_sphere(c, 8);

    hint(ENABLE_DEPTH_TEST);
  }

  // Flèche de la force appliquée (point d'application -> direction de la force)
  void dessiner_fleche_force(float longueur) {
    Vecteur3D pa = corps.point_local_vers_monde(point_local);
    Vecteur3D dir = new Vecteur3D(poussee.force);
    dir.normaliser();
    Vecteur3D bout = pa.add(dir.mult(longueur));

    hint(DISABLE_DEPTH_TEST);
    stroke(255, 150, 40);
    strokeWeight(5);
    line(pa.x, pa.y, pa.z, bout.x, bout.y, bout.z);
    noStroke();
    fill(255, 150, 40);
    dessiner_sphere(bout, 6);
    hint(ENABLE_DEPTH_TEST);
  }

  void dessiner_sphere(Vecteur3D p, float rayon) {
    pushMatrix();
    translate(p.x, p.y, p.z);
    sphere(rayon);
    popMatrix();
  }

  // Six faces colorées pour que l'orientation de la boîte se lise d'un coup d'oeil
  void dessiner_faces(int alpha) {
    float hx = corps.dimensions.x / 2.0;
    float hy = corps.dimensions.y / 2.0;
    float hz = corps.dimensions.z / 2.0;

    stroke(255, 255, 255, 110);
    strokeWeight(1);

    // +X / -X : rouge
    fill(235, 90, 90, alpha);
    face(1, 0, 0,   hx, -hy, -hz,   hx, hy, -hz,   hx, hy, hz,   hx, -hy, hz);
    fill(140, 45, 45, alpha);
    face(-1, 0, 0,  -hx, -hy, -hz,  -hx, hy, -hz,  -hx, hy, hz,  -hx, -hy, hz);

    // +Y / -Y : vert
    fill(90, 205, 120, alpha);
    face(0, 1, 0,   -hx, hy, -hz,   hx, hy, -hz,   hx, hy, hz,   -hx, hy, hz);
    fill(45, 120, 70, alpha);
    face(0, -1, 0,  -hx, -hy, -hz,  hx, -hy, -hz,  hx, -hy, hz,  -hx, -hy, hz);

    // +Z / -Z : bleu
    fill(100, 150, 245, alpha);
    face(0, 0, 1,   -hx, -hy, hz,   hx, -hy, hz,   hx, hy, hz,   -hx, hy, hz);
    fill(50, 85, 155, alpha);
    face(0, 0, -1,  -hx, -hy, -hz,  hx, -hy, -hz,  hx, hy, -hz,  -hx, hy, -hz);
  }

  void face(float nx, float ny, float nz,
            float x1, float y1, float z1, float x2, float y2, float z2,
            float x3, float y3, float z3, float x4, float y4, float z4) {
    beginShape(QUADS);
    normal(nx, ny, nz);
    vertex(x1, y1, z1);
    vertex(x2, y2, z2);
    vertex(x3, y3, z3);
    vertex(x4, y4, z4);
    endShape();
  }
}
