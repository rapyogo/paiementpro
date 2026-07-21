# PaiementPro — Documentation Complète

> Plateforme SaaS de gestion de paiements, facturation et automatisation des communications clients

---

## SOMMAIRE

1. [Architecture Fonctionnelle](#1-architecture-fonctionnelle)
2. [Sitemap Détaillé](#2-sitemap-détaillé)
3. [Parcours Utilisateur](#3-parcours-utilisateur)
4. [Design System](#4-design-system)
5. [Schéma de Base de Données](#5-schéma-de-base-de-données)
6. [Architecture Backend](#6-architecture-backend)
7. [API REST Documentée](#7-api-rest-documentée)
8. [Modèles d'Emails Automatiques](#8-modèles-demails-automatiques)
9. [Workflows d'Automatisation](#9-workflows-dautomatisation)
10. [Recommandations UX](#10-recommandations-ux)

---

## 1. Architecture Fonctionnelle

### Vue d'ensemble

```
┌──────────────────────────────────────────────────────────────┐
│                    COUCHE PRÉSENTATION                        │
│  Next.js 14 (App Router) · React 18 · TypeScript             │
│  Tailwind CSS · Radix UI · Dark/Light Mode · PWA             │
│  React Query (SSR/ISR/Streaming) · WebSocket (realtime)      │
├──────────────────────────────────────────────────────────────┤
│                    API GATEWAY (BFF)                          │
│  NextAuth.js · Rate Limiting · JWT Validation                │
│  RBAC · Security Headers · Audit Log                         │
├──────────┬──────────┬──────────┬──────────┬──────────────────┤
│  Billing │ Payments │ Projects │ Comm.    │ Notification     │
│  Service │ Service  │ Service  │ Service  │ Service          │
│  ─────── │ ───────  │ ───────  │ ───────  │ ────────         │
│  Quotes  │ Links    │ Stages   │ Email    │ Real-time        │
│  Invoices│ Txns     │ Docs     │ Templates│ Push             │
│  Credit  │ Refunds  │ Comments │ SMTP     │ WebSocket        │
│  Notes   │ Webhooks │ Workflow │ WhatsApp │ Email            │
├──────────┴──────────┴──────────┴──────────┴──────────────────┤
│                    EVENT BUS (RabbitMQ)                        │
├──────────┬──────────┬──────────┬─────────────────────────────┤
│ PostgreSQL│ Redis    │ S3/R2    │ Elasticsearch               │
│ (Primary) │ (Cache)  │ (Files)  │ (Search)                    │
└──────────┴──────────┴──────────┴─────────────────────────────┘
```

### Modules

| Module | Responsabilité | Technologie |
|--------|---------------|-------------|
| **Tableau de bord** | KPIs, métriques, activité récente, notifications | React Server Components + WebSocket |
| **Clients** | CRUD, historique complet (paiements, factures, emails, projets) | Server Actions + Optimistic UI |
| **Liens de paiement** | Génération, QR Code, partage, stats consultation, échéances | API + Canvas API (QR) |
| **Devis** | Création pro, PDF, signature, conversion facture | React PDF Renderer |
| **Factures** | Modèles, PDF, statuts, échéancier, paiement intégré | React PDF + iCalendar |
| **Projets** | Kanban, étapes customisables, progression, docs, commentaires | DnD Kit + Real-time |
| **Emails auto.** | Templates, variables dynamiques, tracking ouverture/clic, historique | SendGrid/Mailgun + Webhooks |
| **Paiements** | Multi-provider, idempotence, webhooks, settlement | Stripe + pawaPay (mobile money) |
| **Notifications** | Temps réel, préférences, canaux (in-app, email, WhatsApp, SMS) | WebSocket + Notification Service |
| **Paramètres** | Logo, couleurs, domaine, SMTP, TVA, devise, fuseau, langue, API | Server Actions |

### Architecture Extensible (Three-Tier + Event-Driven)

Le système utilise une architecture **3-tiers classique** couplée à un **Event Bus** pour les workflows asynchrones :

1. **Présentation** : Next.js 14 App Router, composition Server/Client components
2. **API & Métier** : Microservices découplés (Billing, Payments, Projects, Comm.)
3. **Données** : PostgreSQL (source of truth), Redis (cache/session), S3 (fichiers)

**Extension pour nouveaux prestataires de paiement :**

```typescript
// Interface contract — tout nouveau provider implémente cette interface
interface PaymentProvider {
  name: string;
  supportedCurrencies: string[];
  supportedCountries: string[];
  createPayment(amount: Money, metadata: PaymentMetadata): Promise<PaymentResponse>;
  verifyWebhook(payload: any, headers: Headers): Promise<WebhookEvent>;
  refund(transactionId: string, amount?: Money): Promise<RefundResponse>;
  getStatus(transactionId: string): Promise<TransactionStatus>;
}

// ProviderRegistry — injecte dynamiquement les providers
class PaymentProviderRegistry {
  private providers = new Map<string, PaymentProvider>();
  
  register(name: string, provider: PaymentProvider) {
    this.providers.set(name, provider);
  }
  
  get(name: string): PaymentProvider {
    const provider = this.providers.get(name);
    if (!provider) throw new Error(`Provider ${name} not registered`);
    return provider;
  }
}
```

---

## 2. Sitemap Détaillé

```
/
├── dashboard                    # Tableau de bord principal
├── clients/                     # Gestion des clients
│   ├── list                     # Liste + recherche + filtres
│   ├── [id]                     # Fiche client détaillée
│   └── new                      # Ajout d'un client
├── quotes/                      # Devis
│   ├── list                     # Liste des devis
│   ├── [id]                     # Aperçu / export PDF
│   └── new                      # Création d'un devis
├── invoices/                    # Factures
│   ├── list                     # Liste + filtres par statut
│   ├── [id]                     # Détail facture
│   └── new                      # Création facture
├── payment-links/               # Liens de paiement
│   ├── list                     # Liste + stats
│   ├── [id]                     # Aperçu + QR Code + partage
│   └── new                      # Création lien
├── payments/                    # Centre de paiements
│   ├── transactions             # Historique des transactions
│   ├── providers                # Configuration providers
│   └── settlement               # Rapprochement
├── projects/                    # Projets
│   ├── list                     # Kanban / liste
│   ├── [id]                     # Détail projet (étapes, progression)
│   └── new                      # Création projet
├── automation/                  # Automatisation emails
│   ├── templates                # Modèles d'emails
│   ├── workflows                # Workflows automation visuels
│   └── logs                     # Historique d'envoi
├── notifications/               # Centre de notifications
│   └── settings                 # Préférences de notification
├── settings/                    # Paramètres
│   ├── appearance               # Logo, couleurs, domaine
│   ├── billing                  # TVA, devise, numérotation
│   ├── email                    # Signature, SMTP, modèles
│   ├── payment                  # Clés API, providers
│   └── team                     # Utilisateurs, rôles, permissions
├── auth/                        # Authentification
│   ├── login
│   ├── register
│   ├── forgot-password
│   └── reset-password
└── public/                      # Pages publiques
    └── pay/[token]              # Page de paiement (lien public)
```

### Hiérarchie des rôles et permissions

| Rôle | Dashboard | Clients | Factures | Paiements | Projets | Emails | Paramètres | Users |
|------|-----------|---------|----------|-----------|---------|--------|------------|-------|
| **Super Admin** | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| **Admin** | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ |
| **Gestionnaire** | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ | ❌ |
| **Comptable** | ✅ | ✅ (lecture) | ✅ | ✅ (lecture) | ❌ | ❌ | ❌ | ❌ |
| **Chef de projet** | ✅ (limité) | ✅ | ❌ | ❌ | ✅ | ✅ (projets) | ❌ | ❌ |
| **Assistant** | ✅ (vue) | ✅ | ✅ (création) | ❌ | ✅ (lecture) | ❌ | ❌ | ❌ |

---

## 3. Parcours Utilisateur

### Parcours 1 : Création et envoi d'une facture

```
1. Connexion → Dashboard ← Notifications : 3 impayés
2. Clique "Nouvelle facture"
3. Sélectionne client (ou crée client si nouveau)
4. Remplit les lignes de produits/services
5. TVA calculée auto · remise optionnelle
6. Aperçu PDF → valide le design
7. Clique "Envoyer la facture"
   ├── Email envoyé au client avec lien de paiement
   ├── Notification : "Facture envoyée"
   └── Statut : "Envoyée"
8. Le client reçoit l'email → clique → voit la facture
   ├── Notification : "Facture consultée"
9. Client paie via Stripe / Mobile Money
   ├── Notification : "Paiement reçu" (temps réel)
   ├── Email auto : "Merci pour votre paiement" + reçu PDF
   ├── Statut facture → "Payée"
   └── Si projet lié → étape projet avance
```

### Parcours 2 : Gestion d'un projet + communication client

```
1. Admin crée projet "Site Web — Client X"
2. Email auto envoyé : "Votre projet a démarré 🚀"
3. Admin avance l'étape → "En cours"
4. Email auto : "Les travaux ont commencé !"
5. Admin atteint 50% de progression
6. Email auto : "Votre projet est à 50%"
7. Admin marque "Première livraison"
8. Email auto : "Première version disponible !"
9. Client demande révisions → commentaires
10. Email auto : "Révisions demandées"
11. Admin corrige → "Finalisation"
12. Email auto : "Livraison finale prête"
13. Client valide → projet "Livré"
14. Email auto : "Projet terminé — Merci pour votre confiance !"
```

### Parcours 3 : Relance automatique des impayés

```
J+0 : Facture envoyée → email "Facture disponible"
J+3 : Client n'a pas payé → email "Rappel amical"
J+7 : Toujours impayé → email "Paiement en attente"
J+14 : Impayé → email "Dernier avertissement" + lien paiement
J+21 : Impayé → notification admin + suspension services (optionnel)
```

### Parcours 4 : Lien de paiement

```
1. Admin clique "Nouveau lien de paiement"
2. Remplit : montant, description, échéance
3. Génère le lien → copie / QR Code / partage
4. Partage sur WhatsApp au client
5. Client clique → page de paiement sécurisée
6. Client paie (Stripe / Mobile Money)
7. Redirection vers URL de remerciement
8. Notification admin + email confirmation
```

---

## 4. Design System

### Palette de couleurs

| Token | Usage | Hex |
|-------|-------|-----|
| `--color-bg-deep` | Fond principal | `#08090a` |
| `--color-bg-panel` | Sidebar / panneaux | `#0f1011` |
| `--color-bg-surface` | Éléments surélevés | `#191a1b` |
| `--color-bg-elevated` | Cartes / dropdowns | `#1e1f21` |
| `--color-purple` | Brand / CTAs | `#5e6ad2` |
| `--color-purple-hover` | Hover brand | `#828fff` |
| `--color-text-primary` | Texte principal | `#f7f8f8` |
| `--color-text-secondary` | Texte secondaire | `#d0d6e0` |
| `--color-text-tertiary` | Texte discret | `#8a8f98` |
| `--color-text-muted` | Texte très discret | `#62666d` |
| `--color-success` | Succès | `#10b981` |
| `--color-warning` | Attention | `#f59e0b` |
| `--color-danger` | Erreur | `#ef4444` |
| `--color-info` | Information | `#3b82f6` |

### Typographie

- **Police** : Inter Variable avec `font-feature-settings: 'cv01','ss03'`
- **Graisses** : 400 (lecture), 500 (UI/emphase), 600 (titres forts)
- **Tailles clés** : 32px (XL), 24px (H1), 20px (H2), 16px (body), 14px (small), 13px (caption), 11px (label)

### Bordures et ombres

- `--border-subtle` : `rgba(255,255,255,0.05)` — diviseurs fins
- `--border-default` : `rgba(255,255,255,0.08)` — bordures standard
- `--border-strong` : `rgba(255,255,255,0.12)` — bordures accentuées
- `--shadow-card` : `rgba(0,0,0,0.2) 0px 0px 0px 1px` — ombre cartes

### Rayons

- `--radius-sm` : `4px` — badges, petits contrôles
- `--radius-md` : `6px` — boutons, inputs
- `--radius-lg` : `8px` — cartes, conteneurs
- `--radius-xl` : `12px` — panneaux principaux

---

## 5. Schéma de Base de Données

### Relationnel (PostgreSQL)

```sql
-- =============================================
-- MODULE CLIENTS
-- =============================================

CREATE TABLE clients (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name            VARCHAR(255) NOT NULL,
    company         VARCHAR(255),
    email           VARCHAR(255) NOT NULL UNIQUE,
    phone           VARCHAR(50),
    address         TEXT,
    city            VARCHAR(100),
    country         VARCHAR(100),
    notes           TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW(),
    created_by      UUID REFERENCES users(id)
);

CREATE TABLE client_tags (
    client_id       UUID REFERENCES clients(id) ON DELETE CASCADE,
    tag             VARCHAR(50),
    PRIMARY KEY (client_id, tag)
);

CREATE INDEX idx_clients_email ON clients(email);
CREATE INDEX idx_clients_created ON clients(created_at DESC);

-- =============================================
-- MODULE FACTURATION (DEVIS + FACTURES)
-- =============================================

CREATE TABLE invoices (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    number          VARCHAR(50) NOT NULL UNIQUE,         -- FAC-2026-001
    type            VARCHAR(10) NOT NULL CHECK (type IN ('quote', 'invoice')),
    client_id       UUID NOT NULL REFERENCES clients(id),
    project_id      UUID REFERENCES projects(id),
    status          VARCHAR(30) NOT NULL DEFAULT 'draft'
                    CHECK (status IN ('draft','sent','viewed','paid','partial','overdue','cancelled')),
    currency        VARCHAR(3) NOT NULL DEFAULT 'USD',
    subtotal        BIGINT NOT NULL,                     -- en cents
    tax_rate        DECIMAL(5,2) DEFAULT 0,
    tax_amount      BIGINT DEFAULT 0,
    discount        BIGINT DEFAULT 0,
    total           BIGINT NOT NULL,                     -- en cents
    issued_date     DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date        DATE,
    paid_at         TIMESTAMPTZ,
    notes           TEXT,
    terms           TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE invoice_line_items (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    invoice_id      UUID NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
    description     TEXT NOT NULL,
    quantity        DECIMAL(10,2) NOT NULL DEFAULT 1,
    unit_price      BIGINT NOT NULL,                     -- en cents
    total           BIGINT NOT NULL,                     -- en cents
    sort_order      INT DEFAULT 0
);

CREATE INDEX idx_invoices_client ON invoices(client_id);
CREATE INDEX idx_invoices_status ON invoices(status);
CREATE INDEX idx_invoices_date ON invoices(issued_date DESC);
CREATE INDEX idx_invoices_number ON invoices(number);

-- =============================================
-- MODULE PAIEMENTS
-- =============================================

CREATE TABLE payment_links (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    token           VARCHAR(64) NOT NULL UNIQUE,          -- hash unique pour URL
    client_id       UUID REFERENCES clients(id),
    invoice_id      UUID REFERENCES invoices(id),
    name            VARCHAR(255) NOT NULL,
    description     TEXT,
    amount          BIGINT,                              -- NULL = montant libre
    currency        VARCHAR(3) NOT NULL DEFAULT 'USD',
    expires_at      TIMESTAMPTZ,
    max_payments    INT DEFAULT 1,
    type            VARCHAR(20) DEFAULT 'one_time'
                    CHECK (type IN ('one_time','recurring','partial')),
    redirect_url    TEXT,
    internal_ref    VARCHAR(100),
    is_active       BOOLEAN DEFAULT TRUE,
    view_count      INT DEFAULT 0,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    created_by      UUID REFERENCES users(id)
);

CREATE INDEX idx_payment_links_token ON payment_links(token);
CREATE INDEX idx_payment_links_active ON payment_links(is_active) WHERE is_active = TRUE;

CREATE TABLE transactions (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_link_id UUID REFERENCES payment_links(id),
    invoice_id      UUID REFERENCES invoices(id),
    client_id       UUID REFERENCES clients(id),
    provider        VARCHAR(50) NOT NULL,                 -- 'stripe', 'pawapay', etc.
    provider_txn_id VARCHAR(255),                         -- ID côté provider
    amount          BIGINT NOT NULL,
    currency        VARCHAR(3) NOT NULL,
    status          VARCHAR(30) NOT NULL
                    CHECK (status IN ('pending','completed','failed','refunded','partial_refund')),
    fee             BIGINT DEFAULT 0,
    net_amount      BIGINT,
    metadata        JSONB,
    error_message   TEXT,
    refunded_at     TIMESTAMPTZ,
    completed_at    TIMESTAMPTZ,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_transactions_client ON transactions(client_id);
CREATE INDEX idx_transactions_status ON transactions(status);
CREATE INDEX idx_transactions_created ON transactions(created_at DESC);

-- =============================================
-- MODULE PROJETS
-- =============================================

CREATE TABLE projects (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name            VARCHAR(255) NOT NULL,
    client_id       UUID NOT NULL REFERENCES clients(id),
    responsible_id  UUID REFERENCES users(id),
    status          VARCHAR(30) NOT NULL DEFAULT 'new'
                    CHECK (status IN ('new','analysis','planning','in_progress','first_delivery',
                                      'revision','validation','finalization','delivered','closed')),
    progress        INT DEFAULT 0 CHECK (progress >= 0 AND progress <= 100),
    start_date      DATE,
    delivery_date   DATE,
    description     TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE project_stages (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    project_id      UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    name            VARCHAR(100) NOT NULL,
    sort_order      INT NOT NULL,
    is_completed    BOOLEAN DEFAULT FALSE,
    completed_at    TIMESTAMPTZ
);

CREATE TABLE project_comments (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    project_id      UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    author_id       UUID REFERENCES users(id),
    content         TEXT NOT NULL,
    attachment_url  TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE project_documents (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    project_id      UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    name            VARCHAR(255) NOT NULL,
    file_url        TEXT NOT NULL,
    file_size       BIGINT,
    mime_type       VARCHAR(100),
    uploaded_by     UUID REFERENCES users(id),
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_projects_client ON projects(client_id);
CREATE INDEX idx_projects_status ON projects(status);

-- =============================================
-- MODULE AUTOMATISATION EMAILS
-- =============================================

CREATE TABLE email_templates (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name            VARCHAR(255) NOT NULL,                -- "Bienvenue", "Projet créé", etc.
    trigger_event   VARCHAR(100),                         -- project.created, payment.received, etc.
    subject         VARCHAR(255) NOT NULL,
    body_html       TEXT NOT NULL,
    body_text       TEXT,
    variables       JSONB,                                -- liste des variables disponibles
    is_active       BOOLEAN DEFAULT TRUE,
    category        VARCHAR(50),                          -- 'project', 'billing', 'payment', 'reminder'
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE email_logs (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    template_id     UUID REFERENCES email_templates(id),
    client_id       UUID REFERENCES clients(id),
    project_id      UUID REFERENCES projects(id),
    invoice_id      UUID REFERENCES invoices(id),
    to_email        VARCHAR(255) NOT NULL,
    subject         VARCHAR(255) NOT NULL,
    status          VARCHAR(30) NOT NULL
                    CHECK (status IN ('sent','delivered','opened','clicked','bounced','failed')),
    opened_at       TIMESTAMPTZ,
    clicked_at      TIMESTAMPTZ,
    provider_msg_id VARCHAR(255),
    error_message   TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_email_logs_client ON email_logs(client_id);
CREATE INDEX idx_email_logs_status ON email_logs(status);
CREATE INDEX idx_email_logs_created ON email_logs(created_at DESC);

-- =============================================
-- MODULE NOTIFICATIONS
-- =============================================

CREATE TABLE notifications (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL REFERENCES users(id),
    type            VARCHAR(50) NOT NULL,                 -- payment.received, invoice.viewed, etc.
    title           VARCHAR(255) NOT NULL,
    body            TEXT,
    data            JSONB,                                -- données contextuelles
    is_read         BOOLEAN DEFAULT FALSE,
    channel         VARCHAR(20) DEFAULT 'in_app',         -- in_app, email, whatsapp, sms
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_notifications_user ON notifications(user_id, is_read);

-- =============================================
-- MODULE SYSTÈME
-- =============================================

CREATE TABLE users (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email           VARCHAR(255) NOT NULL UNIQUE,
    password_hash   VARCHAR(255) NOT NULL,
    name            VARCHAR(255) NOT NULL,
    role            VARCHAR(30) NOT NULL DEFAULT 'admin'
                    CHECK (role IN ('super_admin','admin','manager','accountant','project_manager','assistant')),
    avatar_url      TEXT,
    is_active       BOOLEAN DEFAULT TRUE,
    last_login_at   TIMESTAMPTZ,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE settings (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_name    VARCHAR(255),
    logo_url        TEXT,
    brand_color     VARCHAR(7) DEFAULT '#5e6ad2',
    custom_domain   VARCHAR(255),
    email_signature TEXT,
    tax_rate        DECIMAL(5,2) DEFAULT 0,
    numbering_prefix VARCHAR(20) DEFAULT 'FAC',
    currency        VARCHAR(3) DEFAULT 'USD',
    timezone        VARCHAR(50) DEFAULT 'Africa/Lubumbashi',
    language        VARCHAR(10) DEFAULT 'fr',
    smtp_host       VARCHAR(255),
    smtp_port       INT DEFAULT 587,
    smtp_user       VARCHAR(255),
    smtp_pass_enc   TEXT,
    payment_api_key_enc TEXT,
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE audit_logs (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID REFERENCES users(id),
    action          VARCHAR(100) NOT NULL,                -- 'invoice.created', 'payment.received'
    entity_type     VARCHAR(50),
    entity_id       UUID,
    changes         JSONB,                                -- avant/après
    ip_address      INET,
    user_agent      TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_audit_logs_action ON audit_logs(action);
CREATE INDEX idx_audit_logs_created ON audit_logs(created_at DESC);

-- =============================================
-- EXTENSION : PROVIDERS DE PAIEMENT
-- =============================================

CREATE TABLE payment_providers (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name            VARCHAR(100) NOT NULL UNIQUE,         -- 'stripe', 'pawapay', 'paypal'
    display_name    VARCHAR(255),
    is_active       BOOLEAN DEFAULT TRUE,
    config          JSONB,                                -- clés API chiffrées, endpoints
    supported_currencies TEXT[],                          -- ['USD', 'CDF', 'EUR']
    supported_countries TEXT[],
    fee_percentage   DECIMAL(5,2),
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- =============================================
-- WORKFLOW AUTOMATION
-- =============================================

CREATE TABLE workflows (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name            VARCHAR(255) NOT NULL,
    trigger_event   VARCHAR(100) NOT NULL,                -- déclencheur
    is_active       BOOLEAN DEFAULT TRUE,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE workflow_actions (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workflow_id     UUID NOT NULL REFERENCES workflows(id) ON DELETE CASCADE,
    action_type     VARCHAR(50) NOT NULL,                 -- 'send_email','update_project','create_task','notification'
    config          JSONB NOT NULL,                       -- paramètres de l'action
    sort_order      INT NOT NULL,
    conditions      JSONB                                -- conditions optionnelles
);
```

---

## 6. Architecture Backend

### Stack Technique

| Couche | Technologie | Justification |
|--------|-------------|---------------|
| **Framework** | Next.js 14 (App Router) | SSR, API routes, Server Components |
| **Langage** | TypeScript strict | Typage fort, maintenabilité |
| **ORM** | Prisma | Type-safe, migrations automatiques |
| **Base de données** | PostgreSQL 16 | Relationnel, JSONB, performant |
| **Cache** | Redis 7 | Sessions, rate limit, cache queries |
| **Queue** | RabbitMQ | Event-driven architecture |
| **Stockage fichiers** | S3 / Cloudflare R2 | PDFs, logos, pièces jointes |
| **Search** | Elasticsearch (optionnel) | Recherche full-text clients/factures |
| **Auth** | NextAuth.js | JWT, OAuth, 2FA, RBAC |
| **Email** | SendGrid / Mailgun | Templates, tracking, délivrabilité |
| **Paiements** | Stripe + pawaPay | Carte bancaire + Mobile Money Afrique |
| **PDF** | React-PDF / Puppeteer | Génération factures/devis |
| **Monitoring** | Sentry + OpenTelemetry | Erreurs, performances, traces |

### Structure des dossiers (projet Next.js)

```
src/
├── app/                          # App Router
│   ├── (auth)/                   # Pages d'auth
│   │   ├── login/
│   │   └── register/
│   ├── (dashboard)/              # Pages dashboard (layout protégé)
│   │   ├── dashboard/
│   │   ├── clients/
│   │   ├── invoices/
│   │   ├── quotes/
│   │   ├── payment-links/
│   │   ├── payments/
│   │   ├── projects/
│   │   ├── automation/
│   │   ├── notifications/
│   │   └── settings/
│   └── pay/[token]/              # Page publique de paiement
├── components/                   # Composants React
│   ├── ui/                       # Design System (Button, Card, Input...)
│   ├── layout/                   # Sidebar, Header, Shell
│   ├── dashboard/                # Widgets dashboard
│   ├── clients/                  # ClientCard, ClientForm
│   ├── invoices/                 # InvoiceForm, InvoicePDF
│   ├── payment-links/            # PaymentLinkPreview, QRCode
│   ├── projects/                 # ProjectTimeline, StageProgress
│   ├── automation/               # WorkflowEditor, EmailTemplate
│   └── notifications/            # NotificationList, Toast
├── lib/                          # Logique métier
│   ├── services/                 # Services (BillingService, PaymentService...)
│   │   ├── billing.service.ts
│   │   ├── payment.service.ts
│   │   ├── project.service.ts
│   │   ├── email.service.ts
│   │   └── notification.service.ts
│   ├── providers/                # Providers de paiement
│   │   ├── payment-provider.interface.ts
│   │   ├── stripe.provider.ts
│   │   └── pawapay.provider.ts
│   ├── email/                    # Templates emails
│   │   ├── renderer.ts
│   │   └── templates/            # Templates HTML
│   ├── queue/                    # RabbitMQ producer/consumer
│   ├── webhooks/                 # Gestion webhooks
│   ├── pdf/                      # Génération PDF
│   └── utils/                    # Utilitaires
├── hooks/                        # React hooks
├── types/                        # Types TypeScript globaux
└── middleware.ts                 # Next.js middleware (auth, rate limit)
```

---

## 7. API REST Documentée

### Endpoints principaux

#### Factures

| Méthode | Endpoint | Description |
|---------|----------|-------------|
| `GET` | `/api/invoices` | Liste des factures (filtres : status, client, date) |
| `POST` | `/api/invoices` | Créer une facture |
| `GET` | `/api/invoices/:id` | Détail d'une facture |
| `PATCH` | `/api/invoices/:id` | Modifier une facture |
| `DELETE` | `/api/invoices/:id` | Supprimer (brouillon seulement) |
| `POST` | `/api/invoices/:id/send` | Envoyer par email |
| `GET` | `/api/invoices/:id/pdf` | Télécharger PDF |
| `POST` | `/api/invoices/:id/convert-from-quote` | Convertir devis → facture |

#### Liens de paiement

| Méthode | Endpoint | Description |
|---------|----------|-------------|
| `GET` | `/api/payment-links` | Liste des liens |
| `POST` | `/api/payment-links` | Créer un lien |
| `GET` | `/api/payment-links/:id` | Détail + stats |
| `POST` | `/api/payment-links/:id/deactivate` | Désactiver |
| `GET` | `/api/payment-links/:id/qrcode` | QR Code PNG |

#### Transactions

| Méthode | Endpoint | Description |
|---------|----------|-------------|
| `GET` | `/api/transactions` | Historique |
| `GET` | `/api/transactions/:id` | Détail transaction |
| `POST` | `/api/transactions/:id/refund` | Remboursement |

#### Projets

| Méthode | Endpoint | Description |
|---------|----------|-------------|
| `GET` | `/api/projects` | Liste projets |
| `POST` | `/api/projects` | Créer projet |
| `GET` | `/api/projects/:id` | Détail (étapes, progression, docs) |
| `PATCH` | `/api/projects/:id` | Modifier (changer étape, progression) |
| `POST` | `/api/projects/:id/comments` | Ajouter commentaire |
| `POST` | `/api/projects/:id/documents` | Upload document |

#### Clients

| Méthode | Endpoint | Description |
|---------|----------|-------------|
| `GET` | `/api/clients` | Liste clients (recherche) |
| `POST` | `/api/clients` | Créer client |
| `GET` | `/api/clients/:id` | Fiche complète (historiques) |
| `PATCH` | `/api/clients/:id` | Modifier |
| `DELETE` | `/api/clients/:id` | Supprimer |

#### Automatisation

| Méthode | Endpoint | Description |
|---------|----------|-------------|
| `GET` | `/api/email-templates` | Liste templates |
| `POST` | `/api/email-templates` | Créer template |
| `PATCH` | `/api/email-templates/:id` | Modifier template |
| `POST` | `/api/email-templates/:id/preview` | Aperçu avec variables |
| `GET` | `/api/workflows` | Liste workflows |
| `POST` | `/api/workflows` | Créer workflow |
| `PATCH` | `/api/workflows/:id` | Modifier workflow |
| `GET` | `/api/email-logs` | Historique envois |

#### Webhooks (externe)

| Méthode | Endpoint | Description |
|---------|----------|-------------|
| `POST` | `/api/webhooks/stripe` | Webhook Stripe |
| `POST` | `/api/webhooks/pawapay` | Webhook pawaPay |
| `POST` | `/api/webhooks/sendgrid` | Webhook email (ouvertures, clics) |

### Modèle de réponse

```typescript
// Succès
{
  "success": true,
  "data": { ... },
  "meta": {
    "page": 1,
    "limit": 20,
    "total": 48
  }
}

// Erreur
{
  "success": false,
  "error": {
    "code": "INVOICE_NOT_FOUND",
    "message": "La facture demandée n'existe pas ou a été supprimée.",
    "details": { "invoiceId": "abc-123" }
  }
}
```

---

## 8. Modèles d'Emails Automatiques

### 8.1 Bienvenue Nouveau Client

**Déclencheur :** `client.created`

**Sujet :** Bienvenue chez {{company_name}} ! 🎉

```html
<!DOCTYPE html>
<html>
<head><meta charset="utf-8"></head>
<body style="font-family: Inter, system-ui, sans-serif; background: #f7f8f8; padding: 32px;">
  <table width="100%" cellpadding="0" cellspacing="0">
    <tr>
      <td align="center">
        <table width="600" style="background:#ffffff; border-radius:12px; overflow:hidden; box-shadow: 0 1px 3px rgba(0,0,0,0.1);">
          <tr>
            <td style="padding: 48px 40px 32px; background: linear-gradient(135deg, #5e6ad2, #828fff);" align="center">
              <img src="{{logo_url}}" alt="{{company_name}}" width="60" style="border-radius:50%;">
              <h1 style="color:#ffffff; font-size:24px; margin-top:16px;">Bienvenue, {{client_nom}} !</h1>
              <p style="color:rgba(255,255,255,0.85); font-size:16px;">Nous sommes ravis de vous compter parmi nos clients.</p>
            </td>
          </tr>
          <tr>
            <td style="padding: 32px 40px;">
              <p style="font-size:16px; color:#1e1f21;">Bonjour <strong>{{client_nom}}</strong>,</p>
              <p style="font-size:16px; color:#62666d; line-height:1.6;">
                Votre compte a été créé avec succès. Vous pouvez dès maintenant suivre vos projets, 
                recevoir vos factures et effectuer vos paiements en ligne.
              </p>
              <table style="width:100%; margin:24px 0;">
                <tr>
                  <td style="padding:12px; background:#f7f8f8; border-radius:8px; text-align:center; width:33%;">
                    <div style="font-size:24px; margin-bottom:4px;">📋</div>
                    <div style="font-size:13px; color:#62666d;">Suivez vos projets</div>
                  </td>
                  <td style="padding:12px; background:#f7f8f8; border-radius:8px; text-align:center; width:33%;">
                    <div style="font-size:24px; margin-bottom:4px;">💳</div>
                    <div style="font-size:13px; color:#62666d;">Payez en ligne</div>
                  </td>
                  <td style="padding:12px; background:#f7f8f8; border-radius:8px; text-align:center; width:33%;">
                    <div style="font-size:24px; margin-bottom:4px;">📄</div>
                    <div style="font-size:13px; color:#62666d;">Recevez vos factures</div>
                  </td>
                </tr>
              </table>
              <p style="text-align:center; margin:24px 0;">
                <a href="{{dashboard_url}}" style="display:inline-block; background:#5e6ad2; color:#ffffff; text-decoration:none; padding:12px 24px; border-radius:6px; font-weight:500;">
                  Accéder à mon espace →
                </a>
              </p>
            </td>
          </tr>
          <tr>
            <td style="padding: 24px 40px; background:#f7f8f8; text-align:center;">
              <p style="font-size:13px; color:#8a8f98;">{{company_name}} · {{company_address}}</p>
              <p style="font-size:12px; color:#8a8f98;">
                <a href="{{unsubscribe_url}}" style="color:#8a8f98;">Se désabonner</a>
              </p>
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>
```

### 8.2 Paiement Reçu

**Déclencheur :** `payment.received`

**Sujet :** ✅ Paiement confirmé — {{montant}} — Merci !

```
Bonjour {{client_nom}},

Nous confirmons la réception de votre paiement de {{montant}} {{devise}}.

📄 Facture : {{facture_numero}}
💳 Mode de paiement : {{mode_paiement}}
📅 Date : {{date_paiement}}

Votre reçu est disponible en pièce jointe.

👉 {{lien_portail}}

Merci pour votre confiance !
L'équipe {{company_name}}
```

### 8.3 Projet Mis à Jour (progression)

**Déclencheur :** `project.progress.updated`

**Sujet :** 🚀 Votre projet "{{projet_nom}}" est à {{progression}}%

```
Bonjour {{client_nom}},

Bonne nouvelle ! Votre projet "{{projet_nom}}" avance bien.

📈 Progression : {{progression}}%
📌 Étape actuelle : {{etape}}
📅 Livraison prévue : {{date_livraison}}

Dernière mise à jour :
{{derniere_action}}

👉 {{lien_projet}}

Nous restons à votre disposition pour toute question.

L'équipe {{company_name}}
```

### 8.4 Facture Envoyée

**Déclencheur :** `invoice.sent`

**Sujet :** 📄 Votre facture {{facture_numero}} — {{montant}} {{devise}}

```
Bonjour {{client_nom}},

Votre facture est disponible.

📄 N° : {{facture_numero}}
💰 Montant : {{montant}} {{devise}}
📅 Échéance : {{date_echeance}}
📎 Pièce jointe : facture-{{facture_numero}}.pdf

👉 Payer en ligne : {{lien_paiement}}

Merci pour votre confiance.
L'équipe {{company_name}}
```

### 8.5 Relance Automatique (J+7)

**Déclencheur :** `invoice.overdue`

**Sujet :** ⏰ Rappel : Facture {{facture_numero}} en attente de paiement

```
Bonjour {{client_nom}},

Nous attirons votre attention sur la facture suivante, toujours en attente :

📄 N° : {{facture_numero}}
💰 Montant : {{montant}} {{devise}}
📅 Échéance dépassée depuis : {{jours_retard}} jours

👉 Lien de paiement : {{lien_paiement}}

N'hésitez pas à nous contacter si vous avez la moindre question.

Cordialement,
L'équipe {{company_name}}
```

### 8.6 Livraison Finale

**Déclencheur :** `project.delivered`

**Sujet :** 🎉 Votre projet "{{projet_nom}}" est terminé !

```
Bonjour {{client_nom}},

Votre projet "{{projet_nom}}" est officiellement terminé ! 🎉

📦 Livrable(s) :
{{liste_livrables}}

Nous espérons que le résultat est à la hauteur de vos attentes.
Nous restons disponibles pour toute maintenance ou projet futur.

👉 {{lien_projet}}

Merci infiniment pour votre confiance !
L'équipe {{company_name}}
```

### Modèles supplémentaires

| Template | Déclencheur | Sujet |
|----------|------------|-------|
| Projet créé | `project.created` | 🚀 Votre projet "{{name}}" est lancé ! |
| Début travaux | `project.in_progress` | Les travaux ont commencé sur "{{name}}" |
| 25% progression | `project.25` | Votre projet avance — 25% complété |
| 50% progression | `project.50` | À mi-chemin ! Votre projet est à 50% |
| 75% progression | `project.75` | Dernière ligne droite — 75% complété |
| Première version | `project.first_delivery` | Première version disponible ! |
| Révisions demandées | `project.revision` | Révisions demandées sur "{{name}}" |
| Projet proche échéance | `project.due_soon` | ⏰ Livraison prévue dans {{jours}} jours |
| Paiement en attente J+3 | `invoice.reminder.3` | Rappel : Paiement de votre facture |
| Dernier avis J+14 | `invoice.reminder.14` | Dernier avis avant suspension |
| Merci confiance | `project.closed` | Merci pour votre confiance ! |

---

## 9. Workflows d'Automatisation

### Workflow 1 : Cycle de vie complet d'un projet

```
┌──────────────────────────────┐
│ Déclencheur                  │
│ project.created              │
└──────────┬───────────────────┘
           ▼
┌──────────────────────────────┐
│ Action : Email               │
│ "Votre projet a été créé"    │
└──────────┬───────────────────┘
           ▼
┌──────────────────────────────┐
│ Attendre étape → "En cours"  │
└──────────┬───────────────────┘
           ▼
┌──────────────────────────────┐
│ Action : Email               │
│ "Les travaux ont commencé"   │
└──────────┬───────────────────┘
           ▼
┌──────────────────────────────┐
│ Condition : progression ≥25% │
├──────────┬───────────────────┤
│   OUI    │       NON         │
│   ▼     │       ▼           │
│ Email   │    Attendre        │
│ "25%"   │  progression       │
└──────────┴───────────────────┘
           ▼
   (répéter à 50%, 75%, 100%)
           ▼
┌──────────────────────────────┐
│ Condition : livraison finale │
├──────────┬───────────────────┤
│   OUI    │       NON         │
│   ▼     │    Continuer       │
│ Email   │      étapes        │
│ "Terminé"│                   │
└──────────┴───────────────────┘
```

### Workflow 2 : Gestion des paiements

```
⚡ Événement : payment.completed
├── ✅ Vérifier montant = montant facture ?
│   ├── OUI → Email : "Merci pour votre paiement"
│   │        → MàJ statut facture → "Payée"
│   │        → MàJ projet → prochaine étape
│   │        → Notification admin
│   └── NON → Email : "Paiement partiel reçu"
│            → MàJ statut → "Partiellement payée"
│            → Créer rappel pour le solde

⚡ Événement : invoice.sent
├── ⏰ Attendre 3 jours
├── Vérifier si payée ?
│   ├── OUI → Terminé
│   └── NON → Email : "Rappel amical (J+3)"
│            → ⏰ Attendre 4 jours
│            → Vérifier si payée ?
│                ├── OUI → Terminé
│                └── NON → Email : "Relance (J+7)"
│                        → ⏰ Attendre 7 jours
│                        → Email : "Dernier avis (J+14)"
│                        → Notification admin
```

### Workflow 3 : Nouveau client

```
⚡ Événement : client.created
├── Email : "Bienvenue nouveau client"
├── Créer projet par défaut (optionnel)
├── Ajouter tag selon pays/activité
└── Notification admin : "Nouveau client inscrit"
```

### Architecture technique du moteur de workflow

```
┌──────────┐     ┌──────────┐     ┌──────────────┐
│ Événement│────▶│  Event   │────▶│  Workflow    │
│ (source) │     │   Bus    │     │  Matcher     │
└──────────┘     │RabbitMQ  │     │ (routing)    │
                 └──────────┘     └──────┬───────┘
                                         ▼
                               ┌─────────────────────┐
                               │ Workflow Engine      │
                               │ lit actions dans DB  │
                               │ évalue conditions    │
                               │ exécute séquentiel   │
                               └──┬──────┬──────┬────┘
                                  │      │      │
                         ┌────────┘      │      └────────┐
                         ▼               ▼               ▼
                  ┌────────────┐ ┌────────────┐ ┌────────────┐
                  │ Email      │ │ MàJ statut │ │ Création   │
                  │ Service    │ │ Service    │ │ Tâche      │
                  └────────────┘ └────────────┘ └────────────┘
```

---

## 10. Recommandations UX

### Pour maximiser la conversion des paiements

1. **Page de paiement sans frictions**
   - Pas de création de compte obligatoire
   - Formulaire minimal : email + montant
   - Afficher les moyens de paiement disponibles (carte, Mobile Money)
   - Proposer le paiement en un clic pour les clients déjà connus

2. **Liens de paiement intelligents**
   - Partager sur WhatsApp avec message pré-écrit
   - QR Code à intégrer dans les emails signatures
   - Rappel automatique J-3 avant expiration

3. **Factures actionnables**
   - Bouton "Payer" directement dans l'email
   - Lien vers un portail client simple (sans mot de passe)
   - QR Code sur le PDF pour paiement mobile

4. **Urgence et confiance**
   - Afficher "Paiement sécurisé par Stripe/pawaPay"
   - Délai d'expiration visible sur les liens
   - Mentions de sécurité (SSL, chiffrement)

### Pour réduire les impayés

1. **Relance progressive automatique**
   - J+3 : Email amical "Avez-vous reçu la facture ?"
   - J+7 : Email "Paiement en attente"
   - J+14 : Email "Dernier avertissement"
   - J+21 : Notification admin + SMS (optionnel)
   - Chaque relance inclut le lien de paiement direct

2. **Échéancier flexible**
   - Permettre le paiement partiel (acompte 50%)
   - Proposer le paiement en plusieurs fois (via Stripe)
   - Envoyer un lien de paiement spécifique pour le solde

3. **Visibilité pour l'admin**
   - Dashboard avec compteur d'impayés en temps réel
   - Alertes pour les factures proches de l'échéance
   - Vue "Clients à risque" (paiements en retard récurrents)

### Pour une expérience client exceptionnelle

1. **Communication proactive**
   - Le client reçoit un email à chaque étape clé
   - Il sait exactement où en est son projet
   - Pas de zone d'ombre : "On travaille sur votre projet"
   - Ton chaleureux mais professionnel, pas de jargon

2. **Portail client simple**
   - Voir ses factures, son historique
   - Suivre l'avancement de ses projets
   - Télécharger ses documents
   - Pas besoin de mot de passe (lien magique par email)

3. **Personnalisation locale**
   - Support des monnaies locales (CDF, XOF, etc.)
   - Mobile Money en priorité pour l'Afrique
   - Adapter les délais de paiement aux habitudes locales
   - Messages en français/langue locale

4. **Design mobile-first**
   - 70% des consultations de factures se font sur mobile
   - Les liens de paiement doivent s'ouvrir instantanément
   - Boutons tactiles larges (min 44px)
   - Pages légères (< 100KB)

### Architecture de la page de paiement publique

```
┌──────────────────────────────┐
│  🔒 Paiement sécurisé        │
│                              │
│  💰 $500.00                  │
│  Accompte site web           │
│                              │
│  ┌────────────────────────┐  │
│  │ 📧 Votre email         │  │
│  └────────────────────────┘  │
│                              │
│  Moyens de paiement :        │
│  ┌────┐ ┌──────┐ ┌────────┐ │
│  │ 💳 │ │ 📱  │ │  🌍   │ │
│  │Carte│ │Orange│ │Airtel │ │
│  │     │ │Money │ │Money  │ │
│  └────┘ └──────┘ └────────┘ │
│                              │
│  ┌────────────────────────┐  │
│  │  Payer $500.00          │  │
│  └────────────────────────┘  │
│                              │
│  Paiement sécurisé par       │
│  Stripe & pawaPay            │
└──────────────────────────────┘
```

---

## Annexe : Extensibilité

### Ajouter un nouveau provider de paiement

```typescript
// 1. Créer votre provider
// src/lib/providers/paypal.provider.ts
import { PaymentProvider } from './payment-provider.interface';

export class PayPalProvider implements PaymentProvider {
  name = 'paypal';
  supportedCurrencies = ['USD', 'EUR'];
  supportedCountries = ['US', 'FR', 'DE'];

  async createPayment(amount, metadata) {
    // Implémenter l'appel API PayPal
  }

  async verifyWebhook(payload, headers) {
    // Vérifier la signature PayPal
  }

  async refund(transactionId, amount?) {
    // Appel API remboursement PayPal
  }

  async getStatus(transactionId) {
    // Vérifier statut PayPal
  }
}

// 2. Enregistrer dans le registry
// src/lib/providers/index.ts
import { PayPalProvider } from './paypal.provider';
registry.register('paypal', new PayPalProvider());

// 3. Configurer dans l'admin
// POST /api/settings/payment/providers → ajouter les clés API

// 4. Le webhook arrive automatiquement
// POST /api/webhooks/paypal → routé vers PayPalProvider.verifyWebhook
```

### Ajouter un nouveau template d'email

```sql
INSERT INTO email_templates (name, trigger_event, subject, body_html, category)
VALUES (
    'Projet en révision',
    'project.revision',
    '🔍 Révisions demandées sur "{{projet_nom}}"',
    '<html>...{{client_nom}}...{{projet_nom}}...{{lien_projet}}...</html>',
    'project'
);
```

---

*Document conçu par Michel Bengana — RAPYOGO © 2026*
*Architecture · Design System · Base de données · API · Automation*
