// Phase restreinte : tests géométriques exacts. Chaque contact trouvé est ajouté à CollisionData
// (voir ContactCorpsRigide pour la convention de la normale).
class DetecteurCollisions {
  // Tolérance (en unités monde) : absorbe les erreurs d'arrondi quand un coin est pile sur une face
  final float EPS = 0.01;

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
  // ne sont pas détectées. Ajouter un test arête-arête si ce cas devient gênant.
  void boite_et_boite(Boite a, Boite b, CollisionData donnees) {
    coins_dans_boite(a, b, donnees);
    coins_dans_boite(b, a, donnees);
  }

  // Ajoute un contact pour chaque coin de a situé dans b.
  // Un coin est dedans s'il chevauche b sur les 3 axes locaux de b ; la normale est alors l'axe
  // de plus petit chevauchement (la face de b la plus proche du coin), orientée de b vers a.
  // Un coin pile sur une face latérale (chevauchement ~0, cas des boîtes alignées empilées)
  // compte comme dedans, mais cette face ne peut pas servir de normale.
  private void coins_dans_boite(Boite a, Boite b, CollisionData donnees) {
    Vecteur3D d = b.corps.dimensions.mult(0.5);
    float[] demi = {d.x, d.y, d.z};

    for (Vecteur3D coin : a.corps.coins_monde()) {
      Vecteur3D l = b.corps.point_monde_vers_local(coin);
      float[] c = {l.x, l.y, l.z};

      boolean dedans = true;
      int axe = -1;
      float penetration = Float.MAX_VALUE;
      for (int i = 0; i < 3; i++) {
        float p = demi[i] - abs(c[i]); // chevauchement sur l'axe i (< 0 : coin hors de b)
        if (p < -EPS) { dedans = false; break; }
        if (p > EPS && p < penetration) { penetration = p; axe = i; }
      }
      if (!dedans || axe < 0) continue;

      Vecteur3D normale = b.corps.get_axe(axe).mult(c[axe] < 0 ? -1.0 : 1.0);
      donnees.ajouter(a.corps, b.corps, coin, normale, penetration);
    }
  }
}
