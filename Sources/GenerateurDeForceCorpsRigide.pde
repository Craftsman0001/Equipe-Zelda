// Générateur de force pour les corps rigides (équivalent de GenerateurDeForce pour les particules).
// Il peut appliquer une force au centre de masse ou en un point précis (ce qui génère aussi un torque).
interface GenerateurDeForceCorpsRigide {

  void appliquer_force(CorpsRigide corps, float duree);
}
