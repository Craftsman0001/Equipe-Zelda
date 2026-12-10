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

  ContactCorpsRigide(CorpsRigide a, CorpsRigide b, Vecteur3D point, Vecteur3D normale,
                     float penetration, float restitution) {
    this.a = a;
    this.b = b;
    this.point = point;
    this.normale = normale;
    this.penetration = penetration;
    this.restitution = restitution;
  }
}
