// Force constante (direction fixe dans le monde) appliquée pendant une courte durée en un point
// fixé sur le corps (coordonnées locales). Le point suit le corps : si le corps tourne pendant la
// poussée, le bras de levier change, donc le torque aussi (r x F recalculé à chaque pas).
class GenerateurForcePoussee implements GenerateurDeForceCorpsRigide {

  Vecteur3D force;
  Vecteur3D point_local;
  float duree_totale;
  float temps_ecoule = 0.0;

  GenerateurForcePoussee(Vecteur3D force, Vecteur3D point_local, float duree_totale) {
    this.force = force;
    this.point_local = point_local;
    this.duree_totale = duree_totale;
  }

  boolean est_active() {
    return temps_ecoule < duree_totale;
  }

  void appliquer_force(CorpsRigide corps, float duree) {
    if (!est_active()) return;

    // Dernier pas partiel : on réduit la force pour que l'impulsion totale F * duree_totale soit exacte
    float duree_utile = min(duree, duree_totale - temps_ecoule);
    float fraction = duree_utile / duree;

    Vecteur3D point_monde = corps.point_local_vers_monde(point_local);
    corps.ajouter_force_au_point(force.mult(fraction), point_monde);

    temps_ecoule += duree_utile;
  }
}
