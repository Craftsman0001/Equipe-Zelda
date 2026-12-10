// Phase restreinte : tests géométriques exacts. Chaque contact trouvé est ajouté à CollisionData
// (voir ContactCorpsRigide pour la convention de la normale).
class DetecteurCollisions {
  // Tolérance (en unités monde) : absorbe les erreurs d'arrondi quand un coin est pile sur une face
  final float EPS = 0.01;

  // Boîte-plan : chaque sommet de la boîte est projeté sur la normale du plan.
  // Distance signée d = p . n - decalage < 0  =>  le sommet est sous le plan : contact, pénétration -d.
  void boite_et_plan(Boite boite, Plan plan, CollisionData donnees) {
    for (Vecteur3D coin : boite.corps.coins_monde()) {
      float d = plan.distance(coin);
      if (d < 0) {
        donnees.ajouter(boite.corps, null, coin, plan.normale, -d);
      }
    }
  }

  // Méthode des coins : on cherche les coins de chaque boîte enfoncés dans l'autre.
  // Limite connue : deux arêtes qui se croisent (boîtes en "X") sans qu'aucun coin ne rentre
  // ne sont pas détectées (il faudrait un test arête-arête).
  void boite_et_boite(Boite a, Boite b, CollisionData donnees) {
    coins_dans_boite(a, b, donnees);
    coins_dans_boite(b, a, donnees);
  }

  // Ajoute un contact pour chaque coin de a situé dans b.
  //
  // Normale : on applique le test de l'axe séparateur (SAT) sur les 3 axes locaux de b.
  // Sur chaque axe L, recouvrement = (r_a + r_b) - |(c_a - c_b) . L|, où r_a et r_b sont les
  // demi-projections des boîtes sur L. L'axe de PLUS PETIT recouvrement est celui par lequel les
  // boîtes se sont rejointes : c'est la normale du contact, orientée de b vers a.
  // (Choisir l'axe coin par coin donnait une normale horizontale avec une énorme "pénétration"
  //  quand un coin effleurait à peine le dessus d'une boîte non alignée.)
  private void coins_dans_boite(Boite a, Boite b, CollisionData donnees) {
    Vecteur3D d = b.corps.dimensions.mult(0.5);
    float[] demi = {d.x, d.y, d.z};

    // 1) Axe de b de plus petit recouvrement (normale commune à tous les coins de a dans b)
    Vecteur3D entre_centres = a.corps.position.sub(b.corps.position);
    int axe = 0;
    float signe = 1.0;
    float plus_petit = Float.MAX_VALUE;
    for (int i = 0; i < 3; i++) {
      Vecteur3D L = b.corps.get_axe(i);
      float distance = entre_centres.produit_scalaire(L);
      float recouvrement = demi_projection(a.corps, L) + demi[i] - abs(distance);
      if (recouvrement < plus_petit) {
        plus_petit = recouvrement;
        axe = i;
        signe = (distance < 0) ? -1.0 : 1.0;
      }
    }
    if (plus_petit < -EPS) return; // axe séparateur trouvé : aucun contact possible
    Vecteur3D normale = b.corps.get_axe(axe).mult(signe);

    // 2) Coins de a à l'intérieur de b (tolérance EPS pour les coins pile sur une face)
    for (Vecteur3D coin : a.corps.coins_monde()) {
      Vecteur3D l = b.corps.point_monde_vers_local(coin);
      float[] c = {l.x, l.y, l.z};

      boolean dedans = true;
      for (int i = 0; i < 3; i++) {
        if (demi[i] - abs(c[i]) < -EPS) { dedans = false; break; }
      }
      if (!dedans) continue;

      // Profondeur du coin sous la face de b tournée vers a
      float penetration = max(demi[axe] - signe * c[axe], 0.0);
      donnees.ajouter(a.corps, b.corps, coin, normale, penetration);
    }
  }

  // Demi-longueur de la projection d'une boîte orientée sur un axe unitaire L
  private float demi_projection(CorpsRigide corps, Vecteur3D L) {
    return corps.dimensions.x / 2.0 * abs(corps.get_axe(0).produit_scalaire(L))
         + corps.dimensions.y / 2.0 * abs(corps.get_axe(1).produit_scalaire(L))
         + corps.dimensions.z / 2.0 * abs(corps.get_axe(2).produit_scalaire(L));
  }
}
