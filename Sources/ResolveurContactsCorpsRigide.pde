// Résolution des collisions entre corps rigides par IMPULSIONS (suite de la phase 2, avec rotation).
//
// Pour un contact de normale n entre a et b, au point p (bras de levier ra = p - xa, rb = p - xb) :
//   vitesse relative     v_rel = (va + wa x ra) - (vb + wb x rb),   v_n = v_rel . n
//   "masse" du contact   K = 1/ma + 1/mb + n . [ (Ia^-1 (ra x n)) x ra + (Ib^-1 (rb x n)) x rb ]
//   impulsion            j = (v_cible - v_n) / K,  avec v_cible = -e * v_n (coefficient de restitution e)
//   application          va += j n / ma,  wa += Ia^-1 (ra x j n)   (et l'opposé pour b)
//
// Plusieurs contacts sont résolus ensemble (une boîte à plat sur le sol en a 4) : on itère sur tous
// les contacts (Gauss-Seidel / "sequential impulses") en accumulant l'impulsion de chaque contact et
// en la gardant >= 0 (un contact pousse, il ne tire jamais). On ajoute la friction de Coulomb
// (|j_t| <= mu * j_n), puis on corrige l'interpénétration restante en déplaçant les corps
// (projection linéaire au prorata des masses inverses, comme ResolveurContacts de la phase 2).
class ResolveurContactsCorpsRigide {

  int iterations_velocite;
  int iterations_position_max;
  float coefficient_friction;

  // Sous cette vitesse de rapprochement, pas de rebond : le contact est "au repos" (évite le sautillement)
  final float SEUIL_REBOND = 60.0;          // unités/s (~1.2 m/s)
  // Vitesse de rapprochement à partir de laquelle un corps éveillé réveille un corps endormi
  final float SEUIL_REVEIL = 35.0;
  // On laisse une très légère interpénétration : le contact reste détecté au pas suivant (pile stable)
  final float MARGE_PENETRATION = 0.4;
  final float TAUX_CORRECTION = 0.8;

  int impulsions_appliquees = 0; // statistique affichée dans le HUD

  ResolveurContactsCorpsRigide(int iterations_velocite, int iterations_position_max, float coefficient_friction) {
    this.iterations_velocite = iterations_velocite;
    this.iterations_position_max = iterations_position_max;
    this.coefficient_friction = coefficient_friction;
  }

  void resoudre(ArrayList<ContactCorpsRigide> contacts) {
    impulsions_appliquees = 0;
    if (contacts.isEmpty()) return;

    reveiller_corps_percutes(contacts);

    // On ne garde que les contacts où au moins un corps peut bouger
    ArrayList<ContactCorpsRigide> actifs = new ArrayList<ContactCorpsRigide>();
    for (ContactCorpsRigide c : contacts) {
      if (inverse_masse(c.a) + inverse_masse(c.b) > 0) {
        preparer(c);
        actifs.add(c);
      }
    }

    for (int i = 0; i < iterations_velocite; i++) {
      for (ContactCorpsRigide c : actifs) {
        resoudre_velocite(c);
      }
    }

    ajuster_positions(actifs);
  }

  // ---------- Sommeil ----------

  // Un corps endormi percuté par un corps éveillé se réveille, et réveille à son tour tout ce qui le
  // touche (sinon une boîte posée sur lui resterait suspendue dans le vide s'il est éjecté).
  void reveiller_corps_percutes(ArrayList<ContactCorpsRigide> contacts) {
    ArrayList<CorpsRigide> reveilles = new ArrayList<CorpsRigide>();

    for (ContactCorpsRigide c : contacts) {
      if (c.b == null || c.a.endormi == c.b.endormi) continue;
      float v_n = c.velocite_relative().produit_scalaire(c.normale);
      if (v_n < -SEUIL_REVEIL) {
        CorpsRigide dormeur = c.a.endormi ? c.a : c.b;
        dormeur.reveiller();
        reveilles.add(dormeur);
      }
    }

    // Propagation le long des contacts (parcours en largeur)
    while (!reveilles.isEmpty()) {
      CorpsRigide r = reveilles.remove(reveilles.size() - 1);
      for (ContactCorpsRigide c : contacts) {
        if (c.b == null) continue;
        CorpsRigide autre = (c.a == r) ? c.b : (c.b == r) ? c.a : null;
        if (autre != null && autre.endormi) {
          autre.reveiller();
          reveilles.add(autre);
        }
      }
    }
  }

  // Un corps absent (décor), immobile ou endormi se comporte comme une masse infinie
  float inverse_masse(CorpsRigide c) {
    if (c == null || c.endormi) return 0.0;
    return c.get_inverse_masse();
  }

  // ---------- Vitesses ----------

  void preparer(ContactCorpsRigide c) {
    Vecteur3D n = c.normale;

    // Base orthonormée (n, t1, t2) : t1 = n x (axe le moins aligné avec n)
    Vecteur3D aide = abs(n.x) < 0.57 ? new Vecteur3D(1, 0, 0) : new Vecteur3D(0, 1, 0);
    c.tangente1 = n.produit_vectoriel(aide);
    c.tangente1.normaliser();
    c.tangente2 = n.produit_vectoriel(c.tangente1);

    c.masse_normale = 1.0 / masse_effective_inverse(c, n);
    c.masse_tangente1 = 1.0 / masse_effective_inverse(c, c.tangente1);
    c.masse_tangente2 = 1.0 / masse_effective_inverse(c, c.tangente2);

    // Restitution seulement pour un vrai choc ; un contact lent (au repos) n'est pas rebondissant
    float v_n = c.velocite_relative().produit_scalaire(n);
    c.vitesse_cible = (v_n < -SEUIL_REBOND) ? -c.restitution * v_n : 0.0;

    c.impulsion_normale = 0.0;
    c.impulsion_tangente1 = 0.0;
    c.impulsion_tangente2 = 0.0;
  }

  // K(d) = 1/ma + 1/mb + d . [ (Ia^-1 (ra x d)) x ra + (Ib^-1 (rb x d)) x rb ]
  float masse_effective_inverse(ContactCorpsRigide c, Vecteur3D d) {
    float k = inverse_masse(c.a) + inverse_masse(c.b);
    k += terme_angulaire(c.a, c.point, d);
    k += terme_angulaire(c.b, c.point, d);
    return k;
  }

  float terme_angulaire(CorpsRigide corps, Vecteur3D point, Vecteur3D d) {
    if (inverse_masse(corps) == 0) return 0.0;
    Vecteur3D r = point.sub(corps.position);
    Vecteur3D w_par_impulsion = corps.get_inverse_tenseur_inertie_monde().mult(r.produit_vectoriel(d));
    return w_par_impulsion.produit_vectoriel(r).produit_scalaire(d);
  }

  void resoudre_velocite(ContactCorpsRigide c) {
    // 1) Impulsion normale (accumulée et gardée >= 0)
    float v_n = c.velocite_relative().produit_scalaire(c.normale);
    float j = (c.vitesse_cible - v_n) * c.masse_normale;
    float ancienne = c.impulsion_normale;
    c.impulsion_normale = max(ancienne + j, 0.0);
    appliquer(c, c.normale.mult(c.impulsion_normale - ancienne));

    // 2) Friction de Coulomb : on annule le glissement, sans dépasser mu * j_n (cône de friction)
    float limite = coefficient_friction * c.impulsion_normale;
    Vecteur3D v_rel = c.velocite_relative();

    float jt1 = -v_rel.produit_scalaire(c.tangente1) * c.masse_tangente1;
    float ancienne_t1 = c.impulsion_tangente1;
    c.impulsion_tangente1 = constrain(ancienne_t1 + jt1, -limite, limite);
    appliquer(c, c.tangente1.mult(c.impulsion_tangente1 - ancienne_t1));

    float jt2 = -v_rel.produit_scalaire(c.tangente2) * c.masse_tangente2;
    float ancienne_t2 = c.impulsion_tangente2;
    c.impulsion_tangente2 = constrain(ancienne_t2 + jt2, -limite, limite);
    appliquer(c, c.tangente2.mult(c.impulsion_tangente2 - ancienne_t2));
  }

  // L'impulsion pousse a dans le sens de la normale et b dans le sens opposé (3e loi de Newton)
  void appliquer(ContactCorpsRigide c, Vecteur3D impulsion) {
    if (impulsion.norme_carree() == 0) return;
    c.a.appliquer_impulsion(impulsion, c.point);
    if (c.b != null) c.b.appliquer_impulsion(impulsion.mult(-1.0), c.point);
    impulsions_appliquees++;
  }

  // ---------- Positions ----------

  // Corrige d'abord l'interpénétration la plus profonde, puis met à jour la pénétration
  // des autres contacts touchés par ce déplacement (même principe qu'à la phase 2).
  void ajuster_positions(ArrayList<ContactCorpsRigide> contacts) {
    int iterations = min(iterations_position_max, contacts.size() * 2);

    for (int i = 0; i < iterations; i++) {
      ContactCorpsRigide choisi = null;
      float pire = MARGE_PENETRATION;
      for (ContactCorpsRigide c : contacts) {
        if (c.penetration > pire) {
          pire = c.penetration;
          choisi = c;
        }
      }
      if (choisi == null) break;

      float ima = inverse_masse(choisi.a);
      float imb = inverse_masse(choisi.b);
      float correction = (choisi.penetration - MARGE_PENETRATION) * TAUX_CORRECTION;
      Vecteur3D deplacement_a = choisi.normale.mult(correction * ima / (ima + imb));
      Vecteur3D deplacement_b = choisi.normale.mult(-correction * imb / (ima + imb));

      if (ima > 0) choisi.a.deplacer(deplacement_a);
      if (imb > 0) choisi.b.deplacer(deplacement_b);

      for (ContactCorpsRigide c : contacts) {
        if (ima > 0) {
          if (c.a == choisi.a) c.penetration -= deplacement_a.produit_scalaire(c.normale);
          if (c.b == choisi.a) c.penetration += deplacement_a.produit_scalaire(c.normale);
        }
        if (imb > 0) {
          if (c.a == choisi.b) c.penetration -= deplacement_b.produit_scalaire(c.normale);
          if (c.b == choisi.b) c.penetration += deplacement_b.produit_scalaire(c.normale);
        }
      }
    }
  }
}
