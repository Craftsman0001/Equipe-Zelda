class TestPhase4 {
  DetecteurCollisions detecteur = new DetecteurCollisions();
  Plan sol = new Plan(new Vecteur3D(0, -1, 0), 0); // Sol y = 0, Y vers le bas

  void executerTests() {
    println("--- TESTS UNITAIRES PHASE 4 (PHASE RESTREINTE) ---");

    // Repère : monde -> local doit inverser local -> monde, même avec rotation
    CorpsRigide r = boite(new Vecteur3D(10, -40, 5), 80, 50, 50);
    r.orientation = new Quaternion(new Vecteur3D(1, 1, 0), 0.7);
    r.calculer_donnees_derivees();
    Vecteur3D l = r.point_monde_vers_local(r.point_local_vers_monde(new Vecteur3D(3, -7, 11)));
    valider_test("CorpsRigide : monde -> local inverse local -> monde", abs(l.x - 3) < 0.01 && abs(l.y + 7) < 0.01 && abs(l.z - 11) < 0.01);

    // Boîte-plan : boîte de demi-hauteur 25 centrée en y = -20 -> 4 coins enfoncés de 5
    CollisionData d = new CollisionData(0.4);
    detecteur.boite_et_plan(new Boite(boite(new Vecteur3D(0, -20, 0), 80, 50, 50)), sol, d);
    valider_test("Boîte-plan : 4 coins sous le sol", d.contacts.size() == 4);
    valider_test("Boîte-plan : pénétration 5, normale vers le haut", abs(d.contacts.get(0).penetration - 5) < 0.01 && d.contacts.get(0).normale.y == -1);

    d.vider();
    detecteur.boite_et_plan(new Boite(boite(new Vecteur3D(0, -100, 0), 80, 50, 50)), sol, d);
    valider_test("Boîte-plan : boîte en l'air -> aucun contact", d.contacts.isEmpty());

    // Boîte-boîte : cubes de 50, b décalé de 45 en x -> recouvrement de 5 (un coin de chaque dans l'autre)
    d.vider();
    CorpsRigide a = boite(new Vecteur3D(0, 0, 0), 50, 50, 50);
    CorpsRigide b = boite(new Vecteur3D(45, 10, 10), 50, 50, 50);
    detecteur.boite_et_boite(new Boite(a), new Boite(b), d);
    valider_test("Boîte-boîte : 2 contacts", d.contacts.size() == 2);
    ContactCorpsRigide c = d.contacts.get(0);
    valider_test("Boîte-boîte : pénétration 5", abs(c.penetration - 5) < 0.01);
    valider_test("Boîte-boîte : normale de b vers a", c.a == a && abs(c.normale.x + 1) < 0.01);

    d.vider();
    detecteur.boite_et_boite(new Boite(a), new Boite(boite(new Vecteur3D(60, 10, 10), 50, 50, 50)), d);
    valider_test("Boîte-boîte : boîtes séparées -> aucun contact", d.contacts.isEmpty());

    // Boîte-boîte alignées : b posée pile sur a (Y vers le bas), enfoncée de 1.
    // Les coins sont exactement sur les faces latérales : 4 coins de chaque côté doivent compter.
    d.vider();
    CorpsRigide dessus = boite(new Vecteur3D(0, -49, 0), 50, 50, 50);
    detecteur.boite_et_boite(new Boite(a), new Boite(dessus), d);
    valider_test("Boîte-boîte empilées alignées : 8 contacts", d.contacts.size() == 8);
    valider_test("Boîte-boîte empilées alignées : pénétration 1, normale verticale",
                 abs(d.contacts.get(0).penetration - 1) < 0.01 && abs(abs(d.contacts.get(0).normale.y) - 1) < 0.01);

    // La normale du sol doit être copiée, pas partagée
    d.vider();
    detecteur.boite_et_plan(new Boite(boite(new Vecteur3D(0, -20, 0), 80, 50, 50)), sol, d);
    valider_test("Boîte-plan : normale copiée (pas celle du plan)", d.contacts.get(0).normale != sol.normale);

    println("\n--- FIN DES TESTS ---");
  }

  CorpsRigide boite(Vecteur3D position, float x, float y, float z) {
    return new CorpsRigide(position, new Vecteur3D(x, y, z), 1.0, 1.0, 1.0);
  }

  void valider_test(String nom_test, boolean condition) {
    println(nom_test + (condition ? " : [OK]" : " : [RATE]"));
  }
}
