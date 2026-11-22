// Gravité appliquée à un corps rigide : F = m * g, au centre de masse (donc aucun torque).
class GenerateurGraviteCorpsRigide implements GenerateurDeForceCorpsRigide {

  Vecteur3D gravite;

  GenerateurGraviteCorpsRigide(Vecteur3D gravite) {
    this.gravite = gravite;
  }

  void appliquer_force(CorpsRigide corps, float duree) {
    if (corps.get_inverse_masse() == 0) return;
    corps.ajouter_force(gravite.mult(corps.get_masse()));
  }
}
