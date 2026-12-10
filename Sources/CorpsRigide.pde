// Corps rigide en forme de boîte (pavé droit), avec physique linéaire et rotationnelle
class CorpsRigide {
    public Vecteur3D position;
    public Vecteur3D velocite = new Vecteur3D();
    public Vecteur3D acceleration = new Vecteur3D();
    public Quaternion orientation = new Quaternion();
    public Vecteur3D velocite_angulaire = new Vecteur3D();
    public Vecteur3D dimensions; // Taille complète de la boîte (largeur, hauteur, profondeur)
    
    // Facteurs d'amortissement dans [0, 1] : 1 = aucun amortissement
    public float damping_lineaire;
    public float damping_angulaire;

    public Vecteur3D accumulateur_force = new Vecteur3D();
    public Vecteur3D accumulateur_torque = new Vecteur3D();

    private float masse;
    private float inverse_masse;
    private Matrix3 tenseur_inertie_local = new Matrix3();
    private Matrix3 inverse_tenseur_inertie_local = new Matrix3();
    private Matrix3 inverse_tenseur_inertie_monde = new Matrix3();
    private Matrix4 transformation = new Matrix4();
    private SphereEnglobante sphere_englobante;

    // Mise en sommeil : un corps immobile depuis un moment n'est plus intégré ni résolu.
    // Ça supprime les micro-tremblements des piles de boîtes et économise du calcul.
    // Il est réveillé par le résolveur dès qu'un corps éveillé le percute.
    public boolean endormi = false;
    private float temps_repos = 0.0;
    final float SEUIL_SOMMEIL_VITESSE = 12.0;    // unités/s (~0.25 m/s)
    final float SEUIL_SOMMEIL_ROTATION = 0.25;   // rad/s
    final float DELAI_SOMMEIL = 0.5;             // secondes d'immobilité avant de s'endormir

    CorpsRigide(Vecteur3D position_initiale, Vecteur3D dimensions, float masse,
                float damping_lineaire, float damping_angulaire) {
        this.position = position_initiale;
        this.dimensions = dimensions; // Doit être défini avant set_masse (tenseur d'inertie)
        this.sphere_englobante = new SphereEnglobante(position, 0.0);
        calc_rayon_sphere_englobante();
        this.damping_lineaire = damping_lineaire;
        this.damping_angulaire = damping_angulaire;

        set_masse(masse);
        calculer_donnees_derivees();
    }

    // Met à jour la masse et l'inverse du tenseur d'inertie local de la boîte
    void set_masse(float nouvelle_masse) {
        this.masse = nouvelle_masse;

        // Masse nulle ou négative : objet immobile (masse infinie)
        if (nouvelle_masse <= 0) {
            this.inverse_masse = 0.0;
            this.tenseur_inertie_local = new Matrix3(0, 0, 0,  0, 0, 0,  0, 0, 0);
            this.inverse_tenseur_inertie_local = new Matrix3(0, 0, 0,  0, 0, 0,  0, 0, 0);
            return;
        }
        this.inverse_masse = 1.0 / nouvelle_masse;

        // Tenseur d'inertie d'une boîte : I = m/12 * (a² + b²) sur chaque axe
        float w2 = dimensions.x * dimensions.x;
        float h2 = dimensions.y * dimensions.y;
        float d2 = dimensions.z * dimensions.z;
        float ixx = nouvelle_masse / 12.0 * (h2 + d2);
        float iyy = nouvelle_masse / 12.0 * (w2 + d2);
        float izz = nouvelle_masse / 12.0 * (w2 + h2);

        // Le tenseur est diagonal : son inverse est l'inverse de chaque terme
        this.tenseur_inertie_local = new Matrix3(
        ixx, 0, 0,
        0, iyy, 0,
        0, 0, izz
        );
        this.inverse_tenseur_inertie_local = new Matrix3(
        1.0 / ixx, 0, 0,
        0, 1.0 / iyy, 0,
        0, 0, 1.0 / izz
        );
    }

    // Ajoute une force appliquée au centre de masse (aucun torque)
    void ajouter_force(Vecteur3D force) {
        accumulateur_force = accumulateur_force.add(force);
    }

    // Ajoute une force appliquée à un point (coordonnées monde) : génère un torque
    void ajouter_force_au_point(Vecteur3D force, Vecteur3D point_monde) {
        accumulateur_force = accumulateur_force.add(force);

        // torque = r x F, avec r le bras de levier depuis le centre de masse
        Vecteur3D bras_de_levier = point_monde.sub(position);
        accumulateur_torque = accumulateur_torque.add(bras_de_levier.produit_vectoriel(force));
    }

    // Vide les accumulateurs à la fin de chaque pas d'intégration
    void vider_accumulateurs() {
        accumulateur_force = new Vecteur3D();
        accumulateur_torque = new Vecteur3D();
    }

    // Intégration d'Euler (semi-implicite) des mouvements linéaire et rotationnel
    void integrer_euler(float dt) {
        // Éviter qu'un objet de masse infinie (ou endormi) ne subisse des calculs inutiles
        if (inverse_masse <= 0 || endormi) {
            vider_accumulateurs();
            return;
        }

        // a = F / m  et  alpha = I^-1 (monde) * torque
        acceleration = accumulateur_force.mult(inverse_masse);
        Vecteur3D acceleration_angulaire = inverse_tenseur_inertie_monde.mult(accumulateur_torque);

        // v1 = v0 + a * dt  et  w1 = w0 + alpha * dt
        velocite = velocite.add(acceleration.mult(dt));
        velocite_angulaire = velocite_angulaire.add(acceleration_angulaire.mult(dt));

        // Amortissement indépendant du pas de temps : v *= d^dt
        velocite = velocite.mult(pow(damping_lineaire, dt));
        velocite_angulaire = velocite_angulaire.mult(pow(damping_angulaire, dt));

        // p1 = p0 + v1 * dt  et  q1 = q0 + dt/2 * w1 * q0 (normalisé)
        position = position.add(velocite.mult(dt));
        orientation.mettre_a_jour_orientation(velocite_angulaire, dt);

        calculer_donnees_derivees();
        vider_accumulateurs();
    }

    // Recalcule la matrice de transformation et le tenseur d'inertie inverse en coordonnées monde
    void calculer_donnees_derivees() {
        transformation.depuis_orientation_et_position(orientation, position);

        // I^-1 (monde) = R * I^-1 (local) * R^T
        Matrix3 rotation = new Matrix3();
        rotation.depuis_quaternion(orientation);
        inverse_tenseur_inertie_monde = rotation.mult(inverse_tenseur_inertie_local).mult(rotation.transposer());

        sphere_englobante.centre = position;
    }

    // Convertit un point exprimé dans le repère du corps en coordonnées monde
    Vecteur3D point_local_vers_monde(Vecteur3D point_local) {
        return transformation.transformer_position(point_local);
    }

    // Inverse de point_local_vers_monde : la rotation est orthonormée, donc R^-1 = R^T
    Vecteur3D point_monde_vers_local(Vecteur3D point_monde) {
        Vecteur3D d = point_monde.sub(position);
        return new Vecteur3D(d.produit_scalaire(get_axe(0)), d.produit_scalaire(get_axe(1)), d.produit_scalaire(get_axe(2)));
    }

    // Axe local i (0 = x, 1 = y, 2 = z) en coordonnées monde : colonne i de la matrice de transformation
    Vecteur3D get_axe(int i) {
        return new Vecteur3D(transformation.m[i], transformation.m[4 + i], transformation.m[8 + i]);
    }

    // Les 8 coins de la boîte en coordonnées monde
    ArrayList<Vecteur3D> coins_monde() {
        ArrayList<Vecteur3D> coins = new ArrayList<Vecteur3D>();
        float hx = dimensions.x / 2.0;
        float hy = dimensions.y / 2.0;
        float hz = dimensions.z / 2.0;
        for (int sx = -1; sx <= 1; sx += 2) {
            for (int sy = -1; sy <= 1; sy += 2) {
                for (int sz = -1; sz <= 1; sz += 2) {
                    coins.add(point_local_vers_monde(new Vecteur3D(sx * hx, sy * hy, sz * hz)));
                }
            }
        }
        return coins;
    }

    // ---------- Réponse aux collisions ----------

    // Vitesse d'un point du corps (coordonnées monde) : v_p = v + w x r
    Vecteur3D velocite_au_point(Vecteur3D point_monde) {
        Vecteur3D r = point_monde.sub(position);
        return velocite.add(velocite_angulaire.produit_vectoriel(r));
    }

    // Impulsion J appliquée en un point : changement instantané de vitesse
    //   dv = J / m          dw = I^-1 (monde) * (r x J)
    void appliquer_impulsion(Vecteur3D impulsion, Vecteur3D point_monde) {
        if (inverse_masse <= 0 || endormi) return;
        Vecteur3D r = point_monde.sub(position);
        velocite = velocite.add(impulsion.mult(inverse_masse));
        velocite_angulaire = velocite_angulaire.add(inverse_tenseur_inertie_monde.mult(r.produit_vectoriel(impulsion)));
    }

    // Déplacement direct (correction d'interpénétration), sans toucher aux vitesses
    void deplacer(Vecteur3D deplacement) {
        position = position.add(deplacement);
        calculer_donnees_derivees();
    }

    // Appelé à la fin de chaque pas : endort le corps s'il est resté immobile assez longtemps
    void mettre_a_jour_sommeil(float dt) {
        if (endormi || inverse_masse <= 0) return;

        boolean immobile = velocite.norme_carree() < SEUIL_SOMMEIL_VITESSE * SEUIL_SOMMEIL_VITESSE
                        && velocite_angulaire.norme_carree() < SEUIL_SOMMEIL_ROTATION * SEUIL_SOMMEIL_ROTATION;
        temps_repos = immobile ? temps_repos + dt : 0.0;

        if (temps_repos >= DELAI_SOMMEIL) {
            endormir();
        }
    }

    void endormir() {
        endormi = true;
        velocite = new Vecteur3D();
        velocite_angulaire = new Vecteur3D();
    }

    void reveiller() {
        endormi = false;
        temps_repos = 0.0;
    }

    // Tenseur d'inertie en coordonnées monde : I = R * I_local * R^T
    Matrix3 get_tenseur_inertie_monde() {
        Matrix3 rotation = new Matrix3();
        rotation.depuis_quaternion(orientation);
        return rotation.mult(tenseur_inertie_local).mult(rotation.transposer());
    }

    // Moment cinétique L = I * w (coordonnées monde)
    Vecteur3D get_moment_cinetique() {
        return get_tenseur_inertie_monde().mult(velocite_angulaire);
    }

    // Énergie cinétique de rotation : 1/2 * w . (I * w)
    float get_energie_rotation() {
        return 0.5 * velocite_angulaire.produit_scalaire(get_moment_cinetique());
    }

    // Énergie cinétique de translation : 1/2 * m * v^2
    float get_energie_translation() {
        return 0.5 * masse * velocite.norme_carree();
    }

    float get_masse() {
        return this.masse;
    }

    float get_inverse_masse() {
        return this.inverse_masse;
    }

    Matrix4 get_transformation() {
        return this.transformation;
    }

    Matrix3 get_tenseur_inertie_local() {
        return this.tenseur_inertie_local;
    }

    Matrix3 get_inverse_tenseur_inertie_monde() {
        return this.inverse_tenseur_inertie_monde;
    }

    SphereEnglobante get_sphere_englobante() {
        return this.sphere_englobante;
    }

    void calc_rayon_sphere_englobante() {
        sphere_englobante.rayon = 0.5 * sqrt(dimensions.norme_carree());
    }
}
