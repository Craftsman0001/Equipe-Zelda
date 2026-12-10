class CollisionData {
  ArrayList<ContactCorpsRigide> contacts = new ArrayList<ContactCorpsRigide>();
  float restitution;

  CollisionData(float restitution) {
    this.restitution = restitution;
  }

  void ajouter(CorpsRigide a, CorpsRigide b, Vecteur3D point, Vecteur3D normale, float penetration) {
    // Copie de la normale : plusieurs contacts partagent sinon le même vecteur (ex. normale du sol)
    contacts.add(new ContactCorpsRigide(a, b, point, new Vecteur3D(normale), penetration, restitution));
  }

  void vider() {
    contacts.clear();
  }
}
