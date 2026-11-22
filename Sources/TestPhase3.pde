class TestPhase3 {
  void executerTests() {
    println("--- TESTS UNITAIRES MATHS PHASE 3 (QUATERNION, MATRIX3, MATRIX4) ---");

    // Tests Quaternion
    tester_quaternion_normalisation();
    tester_quaternion_multiplication();
    tester_quaternion_mise_a_jour_orientation();

    // Tests Matrix3
    tester_matrix3_operations_base();
    tester_matrix3_transposee_et_determinant();
    tester_matrix3_inversion();
    tester_matrix3_depuis_quaternion();

    // Tests Matrix4
    tester_matrix4_operations_base();
    tester_matrix4_position_vs_direction();
    tester_matrix4_inversion();
    tester_matrix4_depuis_orientation_et_position();

    // Tests CorpsRigide
    tester_corps_rigide();
    tester_tenseur_inertie_monde();
    tester_generateurs_corps_rigide();
    tester_vol_libre();

    println("\n--- FIN DES TESTS ---");
  }

  void tester_corps_rigide() {
    println("\n>> CorpsRigide : Forces et integration");

    // Cas standard : force au centre de masse -> translation sans rotation
    CorpsRigide c = new CorpsRigide(new Vecteur3D(0, 0, 0), new Vecteur3D(2, 1, 1), 2.0, 1.0, 1.0);
    c.ajouter_force(new Vecteur3D(10, 0, 0));
    c.integrer_euler(0.1);
    valider_test("Force au centre : translation", abs(c.velocite.x - 0.5) < 0.001 && c.position.x > 0);
    valider_test("Force au centre : aucune rotation", c.velocite_angulaire.norme() == 0);

    // Cas standard : force décentrée -> rotation autour de Z (r = +X, F = +Y donc torque = +Z)
    CorpsRigide c2 = new CorpsRigide(new Vecteur3D(0, 0, 0), new Vecteur3D(2, 1, 1), 2.0, 1.0, 1.0);
    c2.ajouter_force_au_point(new Vecteur3D(0, 10, 0), new Vecteur3D(1, 0, 0));
    c2.integrer_euler(0.1);
    valider_test("Force decentree : rotation autour de +Z", c2.velocite_angulaire.z > 0 && abs(c2.velocite_angulaire.x) < 0.001);

    // Edge case : quaternion toujours normalisé après de nombreux pas
    for (int i = 0; i < 5000; i++) {
      c2.integrer_euler(0.016);
    }
    valider_test("Quaternion normalise apres 5000 pas", abs(c2.orientation.norme() - 1.0) < 0.001);

    // Edge case : masse nulle -> objet immobile
    CorpsRigide fixe = new CorpsRigide(new Vecteur3D(0, 0, 0), new Vecteur3D(1, 1, 1), 0.0, 1.0, 1.0);
    fixe.ajouter_force_au_point(new Vecteur3D(0, 10, 0), new Vecteur3D(1, 0, 0));
    fixe.integrer_euler(0.1);
    valider_test("Masse nulle : immobile", fixe.position.norme() == 0 && fixe.velocite_angulaire.norme() == 0);
  }


  void tester_tenseur_inertie_monde() {
    println("\n>> CorpsRigide : Tenseur d'inertie en coordonnees monde");

    // Boite 2 x 1 x 1, masse 1 : Ixx = 1/6, Iyy = 5/12, donc I^-1 local = diag(6, 2.4, 2.4)
    CorpsRigide c = new CorpsRigide(new Vecteur3D(0, 0, 0), new Vecteur3D(2, 1, 1), 1.0, 1.0, 1.0);
    Matrix3 inv0 = c.get_inverse_tenseur_inertie_monde();
    valider_test("Orientation identite : I^-1 monde = I^-1 local", abs(inv0.m[0] - 6.0) < 0.001 && abs(inv0.m[4] - 2.4) < 0.001 && abs(inv0.m[1]) < 0.001);

    // Rotation de 90 degres autour de Z : les axes X et Y s'echangent
    c.orientation = new Quaternion(new Vecteur3D(0, 0, 1), HALF_PI);
    c.calculer_donnees_derivees();
    Matrix3 inv90 = c.get_inverse_tenseur_inertie_monde();
    valider_test("Rotation 90 deg : Ixx et Iyy echanges", abs(inv90.m[0] - 2.4) < 0.001 && abs(inv90.m[4] - 6.0) < 0.001);

    // Rotation de 45 degres autour de Z : terme croise (a - b) * cos * sin = 3.6 * 0.5 = +1.8
    // (le signe depend de la convention de rotation : ce test detecte une matrice transposee)
    c.orientation = new Quaternion(new Vecteur3D(0, 0, 1), QUARTER_PI);
    c.calculer_donnees_derivees();
    Matrix3 inv45 = c.get_inverse_tenseur_inertie_monde();
    valider_test("Rotation 45 deg : terme croise de I^-1 = +1.8", abs(inv45.m[1] - 1.8) < 0.001 && abs(inv45.m[3] - 1.8) < 0.001);

    // Le tenseur monde est symetrique et I * I^-1 = identite
    Matrix3 prod = c.get_tenseur_inertie_monde().mult(inv45);
    valider_test("I monde * I^-1 monde = identite", abs(prod.m[0] - 1.0) < 0.001 && abs(prod.m[4] - 1.0) < 0.001 && abs(prod.m[1]) < 0.001);
  }

  void tester_generateurs_corps_rigide() {
    println("\n>> Generateurs de force pour corps rigides et registre");

    // Gravite : F = m * g au centre de masse, donc aucun torque
    CorpsRigide c = new CorpsRigide(new Vecteur3D(0, 0, 0), new Vecteur3D(1, 1, 1), 4.0, 1.0, 1.0);
    GenerateurGraviteCorpsRigide gravite = new GenerateurGraviteCorpsRigide(new Vecteur3D(0, 10, 0));
    gravite.appliquer_force(c, 0.01);
    valider_test("Gravite : force = m * g", abs(c.accumulateur_force.y - 40.0) < 0.001);
    valider_test("Gravite : aucun torque", c.accumulateur_torque.norme() == 0);

    // Gravite sur un objet de masse infinie : ignoree
    CorpsRigide fixe = new CorpsRigide(new Vecteur3D(0, 0, 0), new Vecteur3D(1, 1, 1), 0.0, 1.0, 1.0);
    gravite.appliquer_force(fixe, 0.01);
    valider_test("Gravite : masse infinie ignoree", fixe.accumulateur_force.norme() == 0);

    // Poussee : l'impulsion totale F * duree_totale est exacte meme si la duree ne tombe pas sur un nombre entier de pas
    CorpsRigide b = new CorpsRigide(new Vecteur3D(0, 0, 0), new Vecteur3D(2, 1, 1), 2.0, 1.0, 1.0);
    GenerateurForcePoussee poussee = new GenerateurForcePoussee(new Vecteur3D(100, 0, 0), new Vecteur3D(0, 0.5, 0), 0.05);
    float dt = 0.02;
    for (int i = 0; i < 6; i++) {
      poussee.appliquer_force(b, dt);
      b.integrer_euler(dt);
    }
    // Impulsion = 100 * 0.05 = 5 -> delta v = 5 / 2 = 2.5
    valider_test("Poussee : impulsion exacte (dernier pas partiel)", abs(b.velocite.x - 2.5) < 0.001);
    valider_test("Poussee : inactive apres sa duree", !poussee.est_active());
    valider_test("Poussee decentree : rotation creee", b.velocite_angulaire.norme() > 0.001);

    // Le point d'application suit la rotation du corps
    CorpsRigide r = new CorpsRigide(new Vecteur3D(5, 0, 0), new Vecteur3D(2, 1, 1), 1.0, 1.0, 1.0);
    r.orientation = new Quaternion(new Vecteur3D(0, 0, 1), HALF_PI);
    r.calculer_donnees_derivees();
    Vecteur3D p = r.point_local_vers_monde(new Vecteur3D(1, 0, 0));
    valider_test("Point local (1,0,0) apres rotation 90 deg Z -> (5,1,0)", abs(p.x - 5.0) < 0.001 && abs(p.y - 1.0) < 0.001 && abs(p.z) < 0.001);

    // Registre : applique les generateurs enregistres et peut retirer un corps
    RegistreDeForcesCorpsRigide registre = new RegistreDeForcesCorpsRigide();
    CorpsRigide a1 = new CorpsRigide(new Vecteur3D(0, 0, 0), new Vecteur3D(1, 1, 1), 1.0, 1.0, 1.0);
    CorpsRigide a2 = new CorpsRigide(new Vecteur3D(0, 0, 0), new Vecteur3D(1, 1, 1), 1.0, 1.0, 1.0);
    registre.ajouter(a1, gravite);
    registre.ajouter(a2, gravite);
    registre.retirer_corps(a2);
    registre.appliquer_forces(0.01);
    valider_test("Registre : corps retire non affecte", abs(a1.accumulateur_force.y - 10.0) < 0.001 && a2.accumulateur_force.norme() == 0);
  }

  void tester_vol_libre() {
    println("\n>> Vol libre : parabole du centre de masse et rotation constante");

    float g = 490.5;
    float dt = 1.0 / 120.0;
    CorpsRigide c = new CorpsRigide(new Vecteur3D(0, -120, 0), new Vecteur3D(80, 50, 50), 5.0, 1.0, 1.0);
    GenerateurGraviteCorpsRigide gravite = new GenerateurGraviteCorpsRigide(new Vecteur3D(0, g, 0));
    GenerateurForcePoussee poussee = new GenerateurForcePoussee(new Vecteur3D(5 * 400 / 0.04, 0, 0), new Vecteur3D(-36, -15, 0), 0.04);

    for (int i = 0; i < 12; i++) { // 0.1 s : poussee (0.04 s) puis vol libre
      gravite.appliquer_force(c, dt);
      poussee.appliquer_force(c, dt);
      c.integrer_euler(dt);
    }
    float wApres = c.velocite_angulaire.norme();
    Vecteur3D L = c.get_moment_cinetique();

    for (int i = 0; i < 120; i++) { // 1 s de vol libre sans torque
      gravite.appliquer_force(c, dt);
      c.integrer_euler(dt);
    }

    valider_test("Vol libre : vitesse horizontale conservee", abs(c.velocite.x - 400) < 1.0);
    valider_test("Vol libre : vitesse angulaire constante (aucun torque)", abs(c.velocite_angulaire.norme() - wApres) < 0.001);
    valider_test("Vol libre : quaternion normalise", abs(c.orientation.norme() - 1.0) < 0.001);
    valider_test("Vol libre : la boite a tourne (orientation modifiee)", abs(c.orientation.w) < 0.99);
    valider_test("Moment cinetique : I * w non nul apres une poussee decentree", L.norme() > 0.001);

    // Chute libre sans rotation : y(t) = y0 + 1/2 g t^2
    CorpsRigide chute = new CorpsRigide(new Vecteur3D(0, -300, 0), new Vecteur3D(1, 1, 1), 1.0, 1.0, 1.0);
    for (int i = 0; i < 120; i++) {
      gravite.appliquer_force(chute, dt);
      chute.integrer_euler(dt);
    }
    float attendu = -300 + 0.5 * g * 1.0;
    valider_test("Chute libre : y(1 s) = y0 + g/2 (a 2 % pres)", abs(chute.position.y - attendu) < 0.02 * abs(0.5 * g));
  }

  void tester_quaternion_normalisation() {
    println("\n>> Quaternion : Normalisation");

    // Cas standard : Quaternion avec composantes positives
    Quaternion q = new Quaternion(0, 0, 3, 4);
    q.normaliser();
    valider_test("Normalisation simple", abs(q.w - 0.0) < 0.001 && abs(q.x - 0.0) < 0.001 && abs(q.y - 0.6) < 0.001 && abs(q.z - 0.8) < 0.001);

    // Edge case : Valeurs négatives
    Quaternion q_neg = new Quaternion(-2, 0, 0, 0);
    q_neg.normaliser();
    valider_test("Normalisation avec valeurs negatives", q_neg.w == -1 && q_neg.x == 0 && q_neg.y == 0 && q_neg.z == 0);

    // Edge case : Très petites valeurs
    Quaternion q_petit = new Quaternion(0, 0.0005, 0, 0);
    q_petit.normaliser();
    valider_test("Normalisation avec valeurs minuscules", abs(q_petit.x - 1.0) < 0.001);

    // Edge case : Quaternion nul
    Quaternion q_nul = new Quaternion(0, 0, 0, 0);
    q_nul.normaliser();
    valider_test("Normalisation du quaternion nul", q_nul.w == 1 && q_nul.x == 0 && q_nul.y == 0 && q_nul.z == 0);
  }

  void tester_quaternion_multiplication() {
    println("\n>> Quaternion : Multiplication");

    // Cas standard : Multiplication par un scalaire
    Quaternion q_base = new Quaternion(1, -2, 3, -4);
    Quaternion q_scal = q_base.mult(2.0);
    valider_test("Multiplication par un scalaire positif", q_scal.w == 2 && q_scal.x == -4 && q_scal.y == 6 && q_scal.z == -8);

    // Edge case : Multiplication par zéro
    Quaternion q_zero = q_base.mult(0.0);
    valider_test("Multiplication par zero", q_zero.w == 0 && q_zero.x == 0 && q_zero.y == 0 && q_zero.z == 0);

    // Cas standard : Produit de Hamilton
    Quaternion qi = new Quaternion(0, 1, 0, 0);
    Quaternion qj = new Quaternion(0, 0, 1, 0);
    Quaternion qk = qi.mult(qj);
    valider_test("Produit de Hamilton", qk.w == 0 && qk.x == 0 && qk.y == 0 && qk.z == 1);

    // Edge case : Non-commutativité du produit de Hamilton
    Quaternion q_inv = qj.mult(qi);
    valider_test("Non-commutativite de Hamilton", q_inv.w == 0 && q_inv.x == 0 && q_inv.y == 0 && q_inv.z == -1);

    // Edge case : Multiplication par le quaternion identité
    Quaternion q1 = new Quaternion(0.5, 0.5, 0.5, 0.5);
    Quaternion res_id = q1.mult(new Quaternion(1, 0, 0, 0));
    valider_test("Multiplication par identite", res_id.w == 0.5 && res_id.x == 0.5 && res_id.y == 0.5 && res_id.z == 0.5);
  }

  void tester_quaternion_mise_a_jour_orientation() {
    println("\n>> Quaternion : Mise a jour de l orientation");

    // Cas standard : Rotation autour de l'axe Y pendant dt = 0.1s
    Quaternion q = new Quaternion(1, 0, 0, 0);
    Vecteur3D omega = new Vecteur3D(0, 2.0, 0);
    q.mettre_a_jour_orientation(omega, 0.1);
    float norme = sqrt(q.w*q.w + q.x*q.x + q.y*q.y + q.z*q.z);
    valider_test("Mise a jour orientation et maintien de la norme a 1", q.y > 0 && abs(norme - 1.0) < 0.001);

    // Edge case : Vitesse angulaire nulle
    Quaternion q_fixe = new Quaternion(1, 0, 0, 0);
    q_fixe.mettre_a_jour_orientation(new Vecteur3D(0, 0, 0), 0.1);
    valider_test("Mise a jour avec vitesse angulaire nulle", q_fixe.w == 1 && q_fixe.x == 0 && q_fixe.y == 0 && q_fixe.z == 0);

    // Edge case : Temps écoulé nul
    Quaternion q_dt_zero = new Quaternion(1, 0, 0, 0);
    q_dt_zero.mettre_a_jour_orientation(new Vecteur3D(5, 5, 5), 0.0);
    valider_test("Mise a jour avec dt = 0", q_dt_zero.w == 1 && q_dt_zero.x == 0 && q_dt_zero.y == 0 && q_dt_zero.z == 0);
  }

  void tester_matrix3_operations_base() {
    println("\n>> Matrix3 : Operations de base");

    // Cas standard : Addition de deux matrices identité
    Matrix3 m1 = new Matrix3();
    Matrix3 m_add = m1.add(new Matrix3());
    valider_test("Addition de deux Matrix3", m_add.m[0] == 2 && m_add.m[4] == 2 && m_add.m[8] == 2 && m_add.m[1] == 0);

    // Edge case : Multiplication par scalaire négatif et zéro
    Matrix3 m_neg = m1.mult(-3.0);
    Matrix3 m_zero = m1.mult(0.0);
    valider_test("Multiplication Matrix3 par un scalaire negatif", m_neg.m[0] == -3 && m_neg.m[4] == -3 && m_neg.m[1] == 0);
    valider_test("Multiplication Matrix3 par zero", m_zero.m[0] == 0 && m_zero.m[4] == 0 && m_zero.m[8] == 0);

    // Cas standard : Multiplication d'un vecteur par une matrice diagonale
    Matrix3 m_diag = new Matrix3(2, 0, 0,  0, 3, 0,  0, 0, 4);
    Vecteur3D v_res = m_diag.mult(new Vecteur3D(1, 2, 3));
    valider_test("Multiplication Matrix3 par Vecteur3D", v_res.x == 2 && v_res.y == 6 && v_res.z == 12);

    // Edge case : Multiplication Matrix3 par le vecteur nul
    Vecteur3D v_nul = m_diag.mult(new Vecteur3D(0, 0, 0));
    valider_test("Multiplication Matrix3 par Vecteur nul", v_nul.x == 0 && v_nul.y == 0 && v_nul.z == 0);

    // Edge case : Multiplication d'une Matrix3 par la matrice identité
    Matrix3 m_prod = m_diag.mult(new Matrix3());
    valider_test("Produit Matrix3 par Identite", m_prod.m[0] == 2 && m_prod.m[4] == 3 && m_prod.m[8] == 4);
  }

  void tester_matrix3_transposee_et_determinant() {
    println("\n>> Matrix3 : Transposee et Determinant");

    // Cas standard : Transposée
    Matrix3 m = new Matrix3(1, 2, 3,  4, 5, 6,  7, 8, 9);
    Matrix3 mt = m.transposer();
    valider_test("Transposee Matrix3", mt.m[1] == 4 && mt.m[3] == 2 && mt.m[2] == 7 && mt.m[6] == 3);

    // Edge case : Double transposée
    Matrix3 mtt = mt.transposer();
    valider_test("Double transposee", mtt.m[1] == 2 && mtt.m[3] == 4 && mtt.m[2] == 3);

    // Cas standard : Déterminant d'une matrice diagonale
    Matrix3 m_diag = new Matrix3(2, 0, 0,  0, 3, 0,  0, 0, 4);
    valider_test("Determinant Matrix3", m_diag.determinant() == 24.0);

    // Edge case : Déterminant d'une matrice avec deux lignes identiques
    Matrix3 m_lignes_egales = new Matrix3(1, 2, 3,  1, 2, 3,  4, 5, 6);
    valider_test("Determinant nul", m_lignes_egales.determinant() == 0.0);
  }

  void tester_matrix3_inversion() {
    println("\n>> Matrix3 : Inversion");

    // Cas standard : Inverse d'une matrice diagonale
    Matrix3 m = new Matrix3(2, 0, 0,  0, 4, 0,  0, 0, 5);
    Matrix3 inv = m.inverser();
    valider_test("Inversion Matrix3", abs(inv.m[0] - 0.5) < 0.001 && abs(inv.m[4] - 0.25) < 0.001 && abs(inv.m[8] - 0.2) < 0.001);

    // Edge case : Matrice nulle
    Matrix3 m_zero = new Matrix3(0, 0, 0,  0, 0, 0,  0, 0, 0);
    Matrix3 inv_secours = m_zero.inverser();
    valider_test("Inversion Matrix3 nulle", inv_secours.m[0] == 1 && inv_secours.m[4] == 1 && inv_secours.m[8] == 1);

    // Edge case : Déterminant minuscule sous le seuil
    Matrix3 m_presque_zero = new Matrix3(0.001, 0, 0,  0, 0.001, 0,  0, 0, 0.0001); // det = 10^-10
    Matrix3 inv_presque_zero = m_presque_zero.inverser();
    valider_test("Inversion Matrix3 sous le seuil epsilon (securite identite)", inv_presque_zero.m[0] == 1 && inv_presque_zero.m[4] == 1);
  }

  void tester_matrix3_depuis_quaternion() {
    println("\n>> Matrix3 : Conversion depuis Quaternion");

    // Cas standard : Quaternion de rotation de 180 degrés autour de Z
    Matrix3 m = new Matrix3();
    m.depuis_quaternion(new Quaternion(0, 0, 0, 1));
    valider_test("Matrix3 depuis Quaternion", abs(m.m[0] - (-1)) < 0.001 && abs(m.m[4] - (-1)) < 0.001 && abs(m.m[8] - 1) < 0.001);

    // Edge case : Quaternion identité
    m.depuis_quaternion(new Quaternion(1, 0, 0, 0));
    valider_test("Matrix3 depuis Quaternion identite", m.m[0] == 1 && m.m[4] == 1 && m.m[8] == 1 && m.m[1] == 0);

    // Convention : +90 degres autour de Z doit envoyer X sur +Y (et Y sur -X)
    m.depuis_quaternion(new Quaternion(new Vecteur3D(0, 0, 1), HALF_PI));
    Vecteur3D x_tourne = m.mult(new Vecteur3D(1, 0, 0));
    Vecteur3D y_tourne = m.mult(new Vecteur3D(0, 1, 0));
    valider_test("Matrix3 : +90 deg autour de Z envoie X sur +Y", abs(x_tourne.x) < 0.001 && abs(x_tourne.y - 1.0) < 0.001 && abs(x_tourne.z) < 0.001);
    valider_test("Matrix3 : +90 deg autour de Z envoie Y sur -X", abs(y_tourne.x + 1.0) < 0.001 && abs(y_tourne.y) < 0.001);

    // La matrice doit etre orthogonale : R * R^T = identite, det = 1
    m.depuis_quaternion(new Quaternion(new Vecteur3D(1, 2, 3), 1.1));
    Matrix3 rrt = m.mult(m.transposer());
    valider_test("Matrix3 depuis Quaternion : R * R^T = I et det = 1", abs(rrt.m[0] - 1) < 0.001 && abs(rrt.m[4] - 1) < 0.001 && abs(rrt.m[1]) < 0.001 && abs(m.determinant() - 1.0) < 0.001);

    // Coherence avec le quaternion : tourner par la matrice = q * v * q^-1
    Quaternion q = new Quaternion(new Vecteur3D(1, 2, 3), 1.1);
    Quaternion v_quat = new Quaternion(0, 1, 0, 0);
    Quaternion tourne = q.mult(v_quat).mult(q.conjugue());
    Vecteur3D par_matrice = m.mult(new Vecteur3D(1, 0, 0));
    valider_test("Matrix3 coherente avec q * v * q^-1", abs(tourne.x - par_matrice.x) < 0.001 && abs(tourne.y - par_matrice.y) < 0.001 && abs(tourne.z - par_matrice.z) < 0.001);
  }

  void tester_matrix4_operations_base() {
    println("\n>> Matrix4 : Operations de base et Produit");

    // Cas standard : Produit de deux matrices de translation pure
    Matrix4 t1 = new Matrix4(1, 0, 0, 10,   0, 1, 0, 20,   0, 0, 1, 30);
    Matrix4 t2 = new Matrix4(1, 0, 0, 5,    0, 1, 0, -5,   0, 0, 1, 10);
    Matrix4 t_comb = t1.mult(t2);
    valider_test("Produit Matrix4", t_comb.m[3] == 15 && t_comb.m[7] == 15 && t_comb.m[11] == 40);

    // Edge case : Produit par la matrice identité
    Matrix4 t_id = t1.mult(new Matrix4());
    valider_test("Produit Matrix4 * Identite", t_id.m[3] == 10 && t_id.m[7] == 20 && t_id.m[11] == 30);

    // Cas standard : Copie indépendante
    Matrix4 copie = new Matrix4(t1);
    t1.m[3] = 999;
    valider_test("Constructeur de copie Matrix4", copie.m[3] == 10);
  }

  void tester_matrix4_position_vs_direction() {
    println("\n>> Matrix4 : Transformation Position vs Direction");

    // Matrice avec translation et sans rotation
    Matrix4 mat = new Matrix4(1, 0, 0, 10,   0, 1, 0, -20,   0, 0, 1, 30);
    Vecteur3D v = new Vecteur3D(1, 2, 3);

    // Cas standard : transformation d'une position
    Vecteur3D pos_trans = mat.transformer_position(v);
    valider_test("Transformation d'une position", pos_trans.x == 11 && pos_trans.y == -18 && pos_trans.z == 33);

    // Cas standard : transformation d'une direction
    Vecteur3D dir_trans = mat.transformer_direction(v);
    valider_test("Transformation d'une direction", dir_trans.x == 1 && dir_trans.y == 2 && dir_trans.z == 3);

    // Edge case : Vecteur nul transformé en position vs direction
    Vecteur3D pos_origine = mat.transformer_position(new Vecteur3D(0, 0, 0));
    Vecteur3D dir_nulle = mat.transformer_direction(new Vecteur3D(0, 0, 0));
    valider_test("Vecteur nul transformé en position", pos_origine.x == 10 && pos_origine.y == -20 && pos_origine.z == 30);
    valider_test("Vecteur nul transformé en direction", dir_nulle.x == 0 && dir_nulle.y == 0 && dir_nulle.z == 0);
  }

  void tester_matrix4_inversion() {
    println("\n>> Matrix4 : Inversion");

    // Cas standard : Matrice avec échelle x2 et translation
    Matrix4 m = new Matrix4(2, 0, 0, 4,   0, 2, 0, -6,   0, 0, 2, 8);
    Matrix4 inv = m.inverser();
    valider_test("Inversion Matrix4", abs(inv.m[0] - 0.5) < 0.001 && abs(inv.m[3] - (-2.0)) < 0.001 && abs(inv.m[7] - 3.0) < 0.001 && abs(inv.m[11] - (-4.0)) < 0.001);

    // Cas standard : Vérification que M * M^-1 = Identité
    Matrix4 prod_id = m.mult(inv);
    valider_test("Vérification M * M^-1 = Identité", abs(prod_id.m[0] - 1.0) < 0.001 && abs(prod_id.m[3] - 0.0) < 0.001 && abs(prod_id.m[7] - 0.0) < 0.001 && abs(prod_id.m[11] - 0.0) < 0.001);

    // Edge case : Matrice 3x4 singulière
    Matrix4 m_sing = new Matrix4(0, 0, 0, 10,   0, 0, 0, 20,   0, 0, 0, 30);
    Matrix4 inv_secours = m_sing.inverser();
    valider_test("Inversion Matrix4 singuliere", inv_secours.m[0] == 1 && inv_secours.m[5] == 1 && inv_secours.m[10] == 1 && inv_secours.m[3] == 0);
  }

  void tester_matrix4_depuis_orientation_et_position() {
    println("\n>> Matrix4 : Construction depuis Orientation et Position");

    // Cas standard : Quaternion identité et position avec valeurs négatives
    Matrix4 m = new Matrix4();
    Quaternion q = new Quaternion(1, 0, 0, 0);
    Vecteur3D pos = new Vecteur3D(-5, 12, 42);
    m.depuis_orientation_et_position(q, pos);

    valider_test("Construction depuis Orientation et Position", m.m[0] == 1 && m.m[5] == 1 && m.m[10] == 1 && m.m[3] == -5 && m.m[7] == 12 && m.m[11] == 42);

    // Convention : +90 degres autour de Z puis translation (10, 0, 0) : X local -> (10, 1, 0)
    m.depuis_orientation_et_position(new Quaternion(new Vecteur3D(0, 0, 1), HALF_PI), new Vecteur3D(10, 0, 0));
    Vecteur3D p = m.transformer_position(new Vecteur3D(1, 0, 0));
    valider_test("Matrix4 : rotation +90 deg Z puis translation", abs(p.x - 10.0) < 0.001 && abs(p.y - 1.0) < 0.001 && abs(p.z) < 0.001);

    // La matrice inverse doit ramener le point au repere local
    Vecteur3D retour = m.inverser().transformer_position(p);
    valider_test("Matrix4 : M^-1 ramene au repere local", abs(retour.x - 1.0) < 0.001 && abs(retour.y) < 0.001 && abs(retour.z) < 0.001);
  }

  void valider_test(String nom_test, boolean condition) {
    if (condition) {
      println(nom_test + " : [OK]");
    } else {
      println(nom_test + " : [RATE]");
    }
  }
}