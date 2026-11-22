// Registre qui sait quel générateur affecte quel corps rigide
class RegistreDeForcesCorpsRigide {

  class EnregistrementForce {
    CorpsRigide corps;
    GenerateurDeForceCorpsRigide generateur;

    EnregistrementForce(CorpsRigide corps, GenerateurDeForceCorpsRigide generateur) {
      this.corps = corps;
      this.generateur = generateur;
    }
  }

  ArrayList<EnregistrementForce> registre = new ArrayList<EnregistrementForce>();

  void ajouter(CorpsRigide corps, GenerateurDeForceCorpsRigide generateur) {
    registre.add(new EnregistrementForce(corps, generateur));
  }

  // Retire tous les générateurs associés à un corps (ex : il a atterri)
  void retirer_corps(CorpsRigide corps) {
    for (int i = registre.size() - 1; i >= 0; i--) {
      if (registre.get(i).corps == corps) {
        registre.remove(i);
      }
    }
  }

  void vider() {
    registre.clear();
  }

  void appliquer_forces(float duree) {
    for (EnregistrementForce enregistrement : registre) {
      enregistrement.generateur.appliquer_force(enregistrement.corps, duree);
    }
  }
}
