class SphereEnglobante {

    public Vecteur3D centre;
    public float rayon;

    SphereEnglobante(Vecteur3D centre, float rayon) {
        this.centre = centre;
        this.rayon = rayon;
    }

    boolean chevauchement(SphereEnglobante s) {
        float somme_rayons = rayon + s.rayon;
        return centre.sub(s.centre).norme_carree() < somme_rayons * somme_rayons;
    }
}