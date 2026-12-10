// Un point de contact entre deux corps, produit par la phase restreinte.
//   point       : point de contact, en coordonnées monde
//   normale     : unitaire, orientée de b vers a (pousser a le long de la normale les sépare)
//   penetration : profondeur d'enfoncement le long de la normale (> 0)
//   b == null   : a touche un élément fixe du décor (ex. le sol)
class ContactCorpsRigide {
  CorpsRigide a;
  CorpsRigide b;
  Vecteur3D point;
  Vecteur3D normale;
  float penetration;
  float restitution;

  // ---- Données du résolveur (calculées par ResolveurContactsCorpsRigide.preparer) ----
  // Deux tangentes orthonormées à la normale : directions de la friction
  Vecteur3D tangente1;
  Vecteur3D tangente2;
  // "Masse effective" inverse du contact dans chaque direction : 1 / K
  float masse_normale;
  float masse_tangente1;
  float masse_tangente2;
  // Vitesse de séparation visée après le choc : -e * v_rapprochement (0 si contact au repos)
  float vitesse_cible;
  // Impulsions accumulées sur toutes les itérations (pour le clamp : un contact ne fait que pousser)
  float impulsion_normale = 0.0;
  float impulsion_tangente1 = 0.0;
  float impulsion_tangente2 = 0.0;

  ContactCorpsRigide(CorpsRigide a, CorpsRigide b, Vecteur3D point, Vecteur3D normale,
                     float penetration, float restitution) {
    this.a = a;
    this.b = b;
    this.point = point;
    this.normale = normale;
    this.penetration = penetration;
    this.restitution = restitution;
  }

  // Vitesse relative du point de contact : v_a(p) - v_b(p).
  // Projetée sur la normale : < 0 = les corps se rapprochent, > 0 = ils se séparent.
  Vecteur3D velocite_relative() {
    Vecteur3D v = a.velocite_au_point(point);
    if (b != null) v = v.sub(b.velocite_au_point(point));
    return v;
  }
}
