// Caisse de la tour à démolir : un CorpsRigide soumis à la gravité et aux collisions.
// Elle démarre endormie (la pile est parfaitement stable tant que personne n'y touche)
// et compte comme "tombée" dès qu'elle a été déplacée ou basculée.
class Caisse {
  CorpsRigide corps;
  Vecteur3D position_initiale;
  boolean tombee = false;
  color couleur;

  final float DEPLACEMENT_CHUTE = 30.0; // unités monde
  final float INCLINAISON_CHUTE = 0.85; // cos de l'angle entre l'axe y local et la verticale

  Caisse(Vecteur3D position, float cote, float masse, color couleur) {
    this.corps = new CorpsRigide(new Vecteur3D(position), new Vecteur3D(cote, cote, cote), masse, 0.995, 0.98);
    this.position_initiale = new Vecteur3D(position);
    this.couleur = couleur;
    corps.endormir();
  }

  // Retourne true une seule fois : au moment où la caisse vient de tomber
  boolean verifier_chute() {
    if (tombee) return false;
    float deplacement = corps.position.sub(position_initiale).norme();
    float verticalite = abs(corps.get_axe(1).y);
    if (deplacement > DEPLACEMENT_CHUTE || verticalite < INCLINAISON_CHUTE) {
      tombee = true;
      return true;
    }
    return false;
  }

  void dessiner(boolean montrer_sommeil) {
    float c = corps.dimensions.x;
    pushMatrix();
    corps.get_transformation().appliquer_processing();

    float r = red(couleur), g = green(couleur), b = blue(couleur);
    if (tombee) { r *= 0.6; g *= 0.6; b *= 0.6; }
    fill(r, g, b);
    if (montrer_sommeil && corps.endormi) {
      stroke(90, 160, 255);
      strokeWeight(2);
    } else {
      stroke(60, 35, 15);
      strokeWeight(1.5);
    }
    box(c);

    // Croisillon sur deux faces : aspect "caisse en bois" et rotation bien visible
    stroke(70, 40, 18);
    strokeWeight(3);
    float h = c / 2.0 + 0.6;
    line(-h + 4, -h + 4, h, h - 4, h - 4, h);
    line(-h + 4, h - 4, h, h - 4, -h + 4, h);
    line(-h + 4, -h + 4, -h, h - 4, h - 4, -h);
    line(-h + 4, h - 4, -h, h - 4, -h + 4, -h);
    popMatrix();
  }

  void dessiner_volume_englobant() {
    SphereEnglobante s = corps.get_sphere_englobante();
    pushMatrix();
    translate(s.centre.x, s.centre.y, s.centre.z);
    noFill();
    stroke(255, 255, 255, 60);
    strokeWeight(1);
    sphereDetail(10);
    sphere(s.rayon);
    popMatrix();
  }
}
