// Primitives géométriques de la phase restreinte : la forme utilisée pour les tests de collision.
// Une primitive est attachée à un corps rigide, ou à aucun (null) pour un élément fixe du décor comme le sol.
class Primitive {
  CorpsRigide corps;

  Primitive(CorpsRigide corps) {
    this.corps = corps;
  }
}

// Boîte orientée : position et orientation viennent directement du corps rigide
// (dimensions et coins : voir CorpsRigide.dimensions et CorpsRigide.coins_monde())
class Boite extends Primitive {
  Boite(CorpsRigide corps) {
    super(corps);
  }
}

// Plan infini fixe : ensemble des points p tels que p . normale = decalage.
// La normale (unitaire) pointe vers le vide ; l'autre côté est solide.
class Plan extends Primitive {
  Vecteur3D normale;
  float decalage;

  Plan(Vecteur3D normale, float decalage) {
    super(null);
    this.normale = normale;
    this.decalage = decalage;
  }

  // Distance signée d'un point au plan : > 0 du côté vide, < 0 enfoncé dans le plan
  float distance(Vecteur3D p) {
    return p.produit_scalaire(normale) - decalage;
  }
}
