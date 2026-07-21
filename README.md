# PaiementPro

> Plateforme SaaS de gestion de paiements, facturation et automatisation des communications clients.
> Conçue pour les entrepreneurs et PME en Afrique.

## 📦 Contenu du repo

```
├── architecture.html        # Diagramme d'architecture système (SVG)
├── prototype.html           # Maquette UI haute-fidélité complète
├── DOCUMENTATION.md         # Documentation complète (40+ pages)
├── migration.sql            # Migration PostgreSQL complète (17 tables)
└── email-templates/
    ├── bienvenue.html        # Bienvenue nouveau client
    ├── paiement-recu.html    # Confirmation de paiement
    ├── facture-envoyee.html  # Facture disponible + lien paiement
    ├── projet-progression.html # Mise à jour d'avancement projet
    ├── projet-termine.html   # Projet livré / terminé
    └── relance-impaye.html   # Relance automatique d'impayé
```

## 🚀 Modules

| Module | Description |
|--------|-------------|
| **Tableau de bord** | KPIs, métriques, activité récente, notifications temps réel |
| **Clients** | Fiche complète + historique (paiements, factures, emails, projets) |
| **Liens de paiement** | Génération, QR Code, partage WhatsApp, stats |
| **Devis** | Création pro, PDF, signature, conversion facture |
| **Factures** | Modèles modernes, PDF, statuts, échéancier, paiement intégré |
| **Projets** | Étapes personnalisables, progression, docs, commentaires |
| **Emails auto.** | Templates, variables dynamiques, tracking, workflow visuel |
| **Paiements** | Multi-provider (Stripe, pawaPay), idempotence, webhooks |
| **Notifications** | Temps réel, multi-canal (in-app, email, WhatsApp, SMS) |
| **Paramètres** | Logo, couleurs, domaine, SMTP, TVA, devise, API |

## 🎨 Design System

Inspiré de **Stripe** (purple fintech), **Linear** (dark mode precision) et **Notion** (warm minimalisme).

- **Police :** Inter Variable (`cv01`, `ss03`)
- **Palette :** Fond `#08090a`, brand `#5e6ad2`, accent `#828fff`
- **Mode :** Dark-first, responsive mobile/desktop
- **Composants :** Radix UI, animations discrètes

## 🗄️ Base de données (PostgreSQL 16+)

17 tables avec :
- RLS (Row-Level Security) multi-rôles
- Triggers auto-progression projets
- Audit log complet
- Workflow engine (event-driven)

## 🔧 Architecture

**3-tiers + Event-Driven :**
- **Frontend :** Next.js 14 (App Router), React, TypeScript
- **Backend :** Microservices (Billing, Payments, Projects, Communication)
- **Event Bus :** RabbitMQ / Redis Streams
- **Stockage :** PostgreSQL, Redis, S3/R2, Elasticsearch

### Extensibilité providers

```typescript
interface PaymentProvider {
  name: string;
  createPayment(amount, metadata): Promise<PaymentResponse>;
  verifyWebhook(payload, headers): Promise<WebhookEvent>;
  refund(transactionId, amount?): Promise<RefundResponse>;
}

// Un nouveau provider = une classe = 1 fichier
registry.register('paypal', new PayPalProvider());
```

## 📄 Licence

MIT — voir [LICENSE](LICENSE).

---

*Designé par Michel Bengana — RAPYOGO © 2026*
