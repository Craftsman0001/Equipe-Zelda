class OcTree {
  private Vecteur3D centre;
  private float demi_taille;
  private int profondeur;
  private int capacite_max; // par subdivision
  private int profondeur_max;

  private ArrayList<CorpsRigide> corps = new ArrayList<CorpsRigide>();
  private OcTree[] enfants = null;

  OcTree(Vecteur3D centre, float demi_taille, int profondeur, int capacite_max, int profondeur_max) {
    this.centre = centre;
    this.demi_taille = demi_taille;
    this.profondeur = profondeur;
    this.capacite_max = capacite_max;
    this.profondeur_max = profondeur_max;
  }

  boolean est_feuille() {
    return enfants == null;
  }

  void vider() {
    corps.clear();
    enfants = null;
  }

  // true si la subdivision contient entierement la sphere
  // false sinon
  private boolean contient(SphereEnglobante s) {
    return abs(s.centre.x - centre.x) + s.rayon <= demi_taille
      && abs(s.centre.y - centre.y) + s.rayon <= demi_taille
      && abs(s.centre.z - centre.z) + s.rayon <= demi_taille;
  }

  // indice de la subdivision enfant qui contient la sphere (parmis les 8 possibles)
  // -1 si aucune subdivion ne contient la sphere
  private int indice_enfant(SphereEnglobante s) {
    for (int i = 0; i < 8; i++) {
      if (enfants[i].contient(s)) return i;
    }
    return -1;
  }

  private void subdiviser() {
    enfants = new OcTree[8];
    float h = demi_taille / 2.0;
    int i = 0;
    for (int sx = -1; sx <= 1; sx += 2) {
      for (int sy = -1; sy <= 1; sy += 2) {
        for (int sz = -1; sz <= 1; sz += 2) {
          Vecteur3D c = new Vecteur3D(centre.x + sx * h, centre.y + sy * h, centre.z + sz * h);
          enfants[i] = new OcTree(c, h, profondeur + 1, capacite_max, profondeur_max);
          i++;
        }
      }
    }

    ArrayList<CorpsRigide> restants = new ArrayList<CorpsRigide>();
    for (CorpsRigide c : corps) {
      int idx = indice_enfant(c.get_sphere_englobante());
      if (idx >= 0) enfants[idx].inserer(c);
      else restants.add(c);
    }
    corps = restants;
  }

  void inserer(CorpsRigide c) {
    if (!est_feuille()) {
      int idx = indice_enfant(c.get_sphere_englobante());
      if (idx >= 0) {
        enfants[idx].inserer(c);
        return;
      }
    }

    corps.add(c);

    if (est_feuille() && corps.size() > capacite_max && profondeur < profondeur_max) {
      subdiviser();
    }
  }

  ArrayList<ContactPotentiel> obtenir_collisions_potentielles() {
    ArrayList<ContactPotentiel> resultat = new ArrayList<ContactPotentiel>();
    collecter(resultat, new ArrayList<CorpsRigide>());
    return resultat;
  }

  private void collecter(ArrayList<ContactPotentiel> resultat, ArrayList<CorpsRigide> ancetres) {
    // noeud actuel
    for (int i = 0; i < corps.size(); i++) {
      for (int j = i + 1; j < corps.size(); j++) {
        tester_paire(corps.get(i), corps.get(j), resultat);
      }
    }

    // noeud actuel et noeuds ancetres
    for (CorpsRigide c : corps) {
      for (CorpsRigide a : ancetres) {
        tester_paire(c, a, resultat);
      }
    }

    if (!est_feuille()) {
      ancetres.addAll(corps);
      for (OcTree enfant : enfants) {
        enfant.collecter(resultat, ancetres);
      }
      for (int k = 0; k < corps.size(); k++) {
        ancetres.remove(ancetres.size() - 1);
      }
    }
  }

  private void tester_paire(CorpsRigide a, CorpsRigide b, ArrayList<ContactPotentiel> resultat) {
    if (a.get_inverse_masse() == 0 && b.get_inverse_masse() == 0) return;
    if (a.get_sphere_englobante().chevauchement(b.get_sphere_englobante())) {
      resultat.add(new ContactPotentiel(a, b));
    }
  }

  void dessiner() {
    if (est_feuille() && corps.isEmpty()) return;

    noFill();
    stroke(80 + profondeur * 40, 200 - profondeur * 30, 255, 150);
    strokeWeight(1);
    pushMatrix();
    translate(centre.x, centre.y, centre.z);
    box(demi_taille * 2);
    popMatrix();

    if (!est_feuille()) {
      for (OcTree enfant : enfants) enfant.dessiner();
    }
  }
}
