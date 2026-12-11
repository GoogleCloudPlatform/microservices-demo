# SmartOps

## 1. L'application

SmartOps est un projet DevOps basé sur **Online Boutique**, la boutique en ligne de démonstration de Google ([microservices-demo](https://github.com/GoogleCloudPlatform/microservices-demo), licence Apache 2.0). On peut parcourir les produits, remplir un panier et passer une commande (paiement et e-mail simulés). Les services communiquent entre eux en gRPC (contrats dans `protos/`).

| Service | Langage | Port | Rôle |
|---|---|---|---|
| frontend | Go | 8080 | Le site web |
| productcatalogservice | Go | 3550 | Liste des produits |
| currencyservice | Node.js | 7000 | Conversion des devises |
| cartservice | C# | 7070 | Panier |
| redis-cart | Redis | 6379 | Stockage du panier |
| recommendationservice | Python | 8080 | Suggestions |
| shippingservice | Go | 50051 | Livraison |
| paymentservice | Node.js | 50051 | Paiement |
| emailservice | Python | 8080 | E-mail de confirmation |
| checkoutservice | Go | 5050 | Commande |
| adservice | Java | 9555 | Publicités |

Un `loadgenerator` (Python) peut simuler des visiteurs.

Environnement utilisé : Windows, PowerShell, Docker Desktop. Toutes les commandes se lancent à la racine du projet.

## 2. Docker et CI

Chaque service a son `Dockerfile`. `docker-compose.yaml` lance toute la boutique.

```powershell
$env:COMPOSE_PARALLEL_LIMIT = 2
docker compose up -d --build
docker compose ps
```

Boutique : http://localhost:8080

```powershell
# Suivre les logs (Ctrl+C pour quitter)
docker compose logs -f frontend checkoutservice

# Couper un service, rafraîchir la boutique, puis le relancer
docker compose stop productcatalogservice
docker compose start productcatalogservice

# Mémoire utilisée
docker stats --no-stream

# Générateur de trafic
docker compose --profile load up -d loadgenerator

# Tout arrêter
docker compose --profile load down
```

Le pipeline (`.github/workflows/ci.yml`) valide le Compose, cherche des secrets, lance les tests, construit et scanne les images, les publie sur GHCR (sur push) et fait un test de fumée.

Les mesures de départ sont dans `docs/baseline/` (script : `scripts/measure.ps1`, qui les remplace à chaque exécution).

## 3. Kubernetes

Objectif : faire tourner la boutique sur un cluster local **kind** avec 1 control-plane et 2 workers (`kind-config.yaml`).

Chaque service a un `Deployment` (maintient les pods en vie) et un `Service` (donne une adresse stable dans le cluster).

### Installer les outils

```powershell
winget install -e --id Kubernetes.kubectl
winget install -e --id Kubernetes.kind
```

Rouvrir le terminal, puis vérifier :

```powershell
docker version
kubectl version --client
kind version
```

Si `kind` n'est pas reconnu :

```powershell
$kind = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet" -Recurse -Filter "kind*.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
if ($kind) {
    $dir = $kind.DirectoryName
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    [Environment]::SetEnvironmentVariable("Path", "$userPath;$dir", "User")
    $env:Path += ";$dir"
    kind version
} else {
    "kind.exe introuvable"
}
```

### Créer le cluster et déployer

```powershell
kind create cluster --name smartops --config kind-config.yaml
kubectl get nodes

docker compose build
$services = "frontend","productcatalogservice","currencyservice","cartservice","recommendationservice","shippingservice","paymentservice","emailservice","checkoutservice","adservice"
foreach ($s in $services) { kind load docker-image "smartops/${s}:dev" --name smartops }

kubectl apply -k k8s/overlays/local
kubectl get pods -o wide
kubectl get services
```

Ouvrir la boutique sur http://localhost:8080 (faire d'abord `docker compose down` si le port est pris) :

```powershell
kubectl port-forward service/frontend 8080:80
```

### Expérimenter

```powershell
# Supprimer un pod : Kubernetes en recrée un
kubectl delete pod NOM_DU_POD      # remplacer par un vrai nom
kubectl get pods -o wide

# Changer le nombre de répliques
kubectl scale deployment frontend --replicas=5
kubectl scale deployment frontend --replicas=2

# Logs et diagnostic
kubectl logs deployment/checkoutservice
kubectl describe pod NOM_DU_POD

# Redémarrer progressivement
kubectl rollout restart deployment/frontend
kubectl rollout status deployment/frontend
```

Supprimer le cluster : `kind delete cluster --name smartops`

## 4. Kustomize

Objectif : réutiliser les mêmes manifestes pour plusieurs environnements sans les copier.

```
k8s/
├── base/                       les 11 manifestes communs
│   └── kustomization.yaml
└── overlays/
    ├── local/                  images construites sur le PC
    │   ├── kustomization.yaml
    │   ├── replicas-patch.yaml
    │   └── resources-patch.yaml
    └── ci/                     images publiées sur GHCR
        └── kustomization.yaml
```

- **Patches** (`local`) : `frontend` à 2 répliques, produits et devises à 1, moins de ressources réservées pour le `frontend`, variable `ENV_PLATFORM`.
- **Images** (`ci`) : remplace les images locales par celles de GHCR.
- **CI** : le job `kustomize` met le SHA du commit comme tag et génère les manifestes. Il ne déploie pas encore.

```powershell
# Afficher le résultat sans déployer
kubectl kustomize k8s/overlays/local
kubectl kustomize k8s/overlays/ci
```

## 5. Prochaines étapes

1. **CD** : créer un cluster kind dans le pipeline, déployer, tester la boutique. Les images GHCR sont privées par défaut : prévoir l'accès.
2. **Terraform** : décrire l'infrastructure (`terraform/`).
3. **Monitoring** (observabilité) : suivre l’état des pods, le CPU, la mémoire et les erreurs avec Prometheus et Grafana, puis comparer les mesures avant/après.
4. **Assistant IA**.
5. **Rapport**.
