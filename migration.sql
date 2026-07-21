-- =============================================================
-- PaiementPro — Migration PostgreSQL complète
-- Version 1.0.0
-- Engine: PostgreSQL 16+
-- =============================================================

-- Enable UUID generation
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- =============================================================
-- 1. USERS & AUTH
-- =============================================================
CREATE TYPE user_role AS ENUM (
  'super_admin', 'admin', 'manager', 'accountant', 'project_manager', 'assistant'
);

CREATE TABLE users (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email           VARCHAR(255) NOT NULL UNIQUE,
    password_hash   VARCHAR(255) NOT NULL,
    name            VARCHAR(255) NOT NULL,
    role            user_role NOT NULL DEFAULT 'admin',
    avatar_url      TEXT,
    is_active       BOOLEAN DEFAULT TRUE,
    last_login_at   TIMESTAMPTZ,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE sessions (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token           VARCHAR(255) NOT NULL UNIQUE,
    ip_address      INET,
    user_agent      TEXT,
    expires_at      TIMESTAMPTZ NOT NULL,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_sessions_user ON sessions(user_id);
CREATE INDEX idx_sessions_token ON sessions(token);

-- =============================================================
-- 2. CLIENTS
-- =============================================================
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
    created_by      UUID REFERENCES users(id),
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE client_tags (
    client_id       UUID REFERENCES clients(id) ON DELETE CASCADE,
    tag             VARCHAR(50) NOT NULL,
    PRIMARY KEY (client_id, tag)
);

CREATE INDEX idx_clients_email ON clients(email);
CREATE INDEX idx_clients_name ON clients(name);
CREATE INDEX idx_clients_created ON clients(created_at DESC);

-- =============================================================
-- 3. PROJECTS
-- =============================================================
CREATE TYPE project_status AS ENUM (
  'new', 'analysis', 'planning', 'in_progress', 'first_delivery',
  'revision', 'validation', 'finalization', 'delivered', 'closed'
);

CREATE TABLE projects (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name            VARCHAR(255) NOT NULL,
    client_id       UUID NOT NULL REFERENCES clients(id),
    responsible_id  UUID REFERENCES users(id),
    status          project_status NOT NULL DEFAULT 'new',
    progress        INT NOT NULL DEFAULT 0 CHECK (progress >= 0 AND progress <= 100),
    start_date      DATE,
    delivery_date   DATE,
    description     TEXT,
    created_by      UUID REFERENCES users(id),
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE project_stages (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    project_id      UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    name            VARCHAR(100) NOT NULL,
    sort_order      INT NOT NULL DEFAULT 0,
    is_completed    BOOLEAN DEFAULT FALSE,
    completed_at    TIMESTAMPTZ,
    created_at      TIMESTAMPTZ DEFAULT NOW()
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
CREATE INDEX idx_projects_responsible ON projects(responsible_id);

-- =============================================================
-- 4. INVOICES & QUOTES
-- =============================================================
CREATE TYPE invoice_type AS ENUM ('quote', 'invoice');
CREATE TYPE invoice_status AS ENUM (
  'draft', 'sent', 'viewed', 'paid', 'partial', 'overdue', 'cancelled'
);

CREATE TABLE invoices (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    number          VARCHAR(50) NOT NULL UNIQUE,
    type            invoice_type NOT NULL DEFAULT 'invoice',
    client_id       UUID NOT NULL REFERENCES clients(id),
    project_id      UUID REFERENCES projects(id),
    status          invoice_status NOT NULL DEFAULT 'draft',
    currency        VARCHAR(3) NOT NULL DEFAULT 'USD',
    subtotal        BIGINT NOT NULL,           -- en cents (USD) ou plus petite unité
    tax_rate        DECIMAL(5,2) DEFAULT 0,
    tax_amount      BIGINT DEFAULT 0,
    discount        BIGINT DEFAULT 0,
    total           BIGINT NOT NULL,
    issued_date     DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date        DATE,
    paid_at         TIMESTAMPTZ,
    notes           TEXT,
    terms           TEXT,
    created_by      UUID REFERENCES users(id),
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE invoice_line_items (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    invoice_id      UUID NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
    description     TEXT NOT NULL,
    quantity        DECIMAL(10,2) NOT NULL DEFAULT 1,
    unit_price      BIGINT NOT NULL,
    total           BIGINT NOT NULL,
    sort_order      INT DEFAULT 0,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_invoices_client ON invoices(client_id);
CREATE INDEX idx_invoices_status ON invoices(status);
CREATE INDEX idx_invoices_number ON invoices(number);
CREATE INDEX idx_invoices_issued ON invoices(issued_date DESC);

-- =============================================================
-- 5. PAYMENT LINKS
-- =============================================================
CREATE TYPE payment_link_type AS ENUM ('one_time', 'recurring', 'partial');

CREATE TABLE payment_links (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    token           VARCHAR(64) NOT NULL UNIQUE,
    client_id       UUID REFERENCES clients(id),
    invoice_id      UUID REFERENCES invoices(id),
    name            VARCHAR(255) NOT NULL,
    description     TEXT,
    amount           BIGINT,              -- NULL = montant libre
    currency        VARCHAR(3) NOT NULL DEFAULT 'USD',
    expires_at      TIMESTAMPTZ,
    max_payments    INT DEFAULT 1,
    type            payment_link_type DEFAULT 'one_time',
    tax_rate        DECIMAL(5,2) DEFAULT 0,
    discount        BIGINT DEFAULT 0,
    redirect_url    TEXT,
    internal_ref    VARCHAR(100),
    is_active       BOOLEAN DEFAULT TRUE,
    view_count      INT DEFAULT 0,
    payment_count   INT DEFAULT 0,
    created_by      UUID REFERENCES users(id),
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_pl_token ON payment_links(token);
CREATE INDEX idx_pl_active ON payment_links(is_active) WHERE is_active = TRUE;
CREATE INDEX idx_pl_client ON payment_links(client_id);

-- =============================================================
-- 6. PAYMENT PROVIDERS (extensible)
-- =============================================================
CREATE TABLE payment_providers (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name                VARCHAR(100) NOT NULL UNIQUE,
    display_name        VARCHAR(255),
    is_active           BOOLEAN DEFAULT TRUE,
    config              JSONB,
    supported_currencies TEXT[],
    supported_countries TEXT[],
    fee_percentage      DECIMAL(5,3),
    sort_order          INT DEFAULT 0,
    created_at          TIMESTAMPTZ DEFAULT NOW(),
    updated_at          TIMESTAMPTZ DEFAULT NOW()
);

-- =============================================================
-- 7. TRANSACTIONS
-- =============================================================
CREATE TYPE txn_status AS ENUM (
  'pending', 'completed', 'failed', 'refunded', 'partial_refund'
);

CREATE TABLE transactions (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_link_id UUID REFERENCES payment_links(id),
    invoice_id      UUID REFERENCES invoices(id),
    client_id       UUID REFERENCES clients(id),
    provider_id     UUID REFERENCES payment_providers(id),
    provider_txn_id VARCHAR(255),
    amount          BIGINT NOT NULL,
    currency        VARCHAR(3) NOT NULL,
    status          txn_status NOT NULL DEFAULT 'pending',
    fee             BIGINT DEFAULT 0,
    net_amount      BIGINT,
    metadata        JSONB,
    error_message   TEXT,
    refunded_at     TIMESTAMPTZ,
    completed_at    TIMESTAMPTZ,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_txn_client ON transactions(client_id);
CREATE INDEX idx_txn_invoice ON transactions(invoice_id);
CREATE INDEX idx_txn_status ON transactions(status);
CREATE INDEX idx_txn_created ON transactions(created_at DESC);

-- =============================================================
-- 8. EMAIL TEMPLATES & LOGS
-- =============================================================
CREATE TABLE email_templates (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name            VARCHAR(255) NOT NULL,
    trigger_event   VARCHAR(100),
    subject         VARCHAR(255) NOT NULL,
    body_html       TEXT NOT NULL,
    body_text       TEXT,
    variables       JSONB,
    category        VARCHAR(50),     -- 'project','billing','payment','reminder','welcome'
    is_active       BOOLEAN DEFAULT TRUE,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE TYPE email_status AS ENUM (
  'pending', 'sent', 'delivered', 'opened', 'clicked', 'bounced', 'failed'
);

CREATE TABLE email_logs (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    template_id     UUID REFERENCES email_templates(id),
    client_id       UUID REFERENCES clients(id),
    project_id      UUID REFERENCES projects(id),
    invoice_id      UUID REFERENCES invoices(id),
    to_email        VARCHAR(255) NOT NULL,
    subject         VARCHAR(255) NOT NULL,
    status          email_status NOT NULL DEFAULT 'pending',
    opened_at       TIMESTAMPTZ,
    clicked_at      TIMESTAMPTZ,
    provider_msg_id VARCHAR(255),
    error_message   TEXT,
    metadata        JSONB,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_el_client ON email_logs(client_id);
CREATE INDEX idx_el_status ON email_logs(status);
CREATE INDEX idx_el_created ON email_logs(created_at DESC);

-- =============================================================
-- 9. WORKFLOW AUTOMATION
-- =============================================================
CREATE TABLE workflows (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name            VARCHAR(255) NOT NULL,
    trigger_event   VARCHAR(100) NOT NULL,
    is_active       BOOLEAN DEFAULT TRUE,
    description     TEXT,
    created_by      UUID REFERENCES users(id),
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE TYPE action_type AS ENUM (
  'send_email', 'update_project_status', 'update_invoice_status',
  'create_task', 'send_notification', 'webhook', 'delay'
);

CREATE TABLE workflow_actions (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workflow_id     UUID NOT NULL REFERENCES workflows(id) ON DELETE CASCADE,
    action_type     action_type NOT NULL,
    config          JSONB NOT NULL,
    sort_order      INT NOT NULL DEFAULT 0,
    conditions      JSONB,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_wf_trigger ON workflows(trigger_event);
CREATE INDEX idx_wfa_workflow ON workflow_actions(workflow_id);

-- =============================================================
-- 10. NOTIFICATIONS
-- =============================================================
CREATE TYPE notif_channel AS ENUM ('in_app', 'email', 'whatsapp', 'sms');

CREATE TABLE notifications (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    type            VARCHAR(50) NOT NULL,
    title           VARCHAR(255) NOT NULL,
    body            TEXT,
    data            JSONB,
    is_read         BOOLEAN DEFAULT FALSE,
    read_at         TIMESTAMPTZ,
    channel         notif_channel DEFAULT 'in_app',
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_notif_user ON notifications(user_id, is_read);
CREATE INDEX idx_notif_created ON notifications(created_at DESC);

-- =============================================================
-- 11. SETTINGS
-- =============================================================
CREATE TABLE settings (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_name      VARCHAR(255),
    logo_url          TEXT,
    brand_color       VARCHAR(7) DEFAULT '#5e6ad2',
    custom_domain     VARCHAR(255),
    email_signature   TEXT,
    tax_rate          DECIMAL(5,2) DEFAULT 0,
    numbering_prefix  VARCHAR(20) DEFAULT 'FAC',
    currency          VARCHAR(3) DEFAULT 'USD',
    timezone          VARCHAR(50) DEFAULT 'Africa/Lubumbashi',
    language          VARCHAR(10) DEFAULT 'fr',
    smtp_host         VARCHAR(255),
    smtp_port         INT DEFAULT 587,
    smtp_user         VARCHAR(255),
    smtp_pass_enc     TEXT,
    payment_api_key_enc TEXT,
    updated_by        UUID REFERENCES users(id),
    updated_at        TIMESTAMPTZ DEFAULT NOW()
);

-- =============================================================
-- 12. AUDIT LOG
-- =============================================================
CREATE TABLE audit_logs (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID REFERENCES users(id),
    action          VARCHAR(100) NOT NULL,
    entity_type     VARCHAR(50),
    entity_id       UUID,
    changes         JSONB,
    ip_address      INET,
    user_agent      TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_audit_action ON audit_logs(action);
CREATE INDEX idx_audit_entity ON audit_logs(entity_type, entity_id);
CREATE INDEX idx_audit_created ON audit_logs(created_at DESC);
CREATE INDEX idx_audit_user ON audit_logs(user_id);

-- =============================================================
-- 13. SEED DATA: Default providers & email templates
-- =============================================================

-- Payment Providers
INSERT INTO payment_providers (name, display_name, is_active, supported_currencies, supported_countries, fee_percentage, sort_order) VALUES
  ('stripe',     'Stripe (Cartes bancaires)',  TRUE,  ARRAY['USD','EUR','GBP'],         ARRAY['US','FR','DE','GB','BE'],      2.9,  1),
  ('pawapay',    'pawaPay (Mobile Money)',     TRUE,  ARRAY['USD','CDF','XOF','XAF'],   ARRAY['CD','CM','CI','SN','ML','BF'],  1.5,  2),
  ('paypal',     'PayPal',                     FALSE, ARRAY['USD','EUR'],               ARRAY['US','FR','DE','IT','ES'],       3.5,  3);

-- Email Templates (seed data)
INSERT INTO email_templates (name, trigger_event, subject, body_html, category, is_active) VALUES
  ('Bienvenue nouveau client',    'client.created',      'Bienvenue chez {{company_name}} ! 🎉',
   '<h1>Bienvenue {{client_nom}}</h1><p>Votre compte a été créé avec succès.</p>', 'welcome', TRUE),
  ('Projet créé',                 'project.created',     '🚀 Votre projet "{{projet_nom}}" est lancé !',
   '<h1>Votre projet est lancé</h1><p>Bonjour {{client_nom}}, le projet {{projet_nom}} a démarré.</p>', 'project', TRUE),
  ('Paiement reçu',               'payment.received',    '✅ Paiement confirmé — {{montant}} {{devise}}',
   '<h1>Paiement reçu</h1><p>Merci {{client_nom}} pour votre paiement de {{montant}}{{devise}}.</p>', 'payment', TRUE),
  ('Facture envoyée',             'invoice.sent',        '📄 Votre facture {{facture_numero}} — {{montant}} {{devise}}',
   '<h1>Facture disponible</h1><p>Votre facture {{facture_numero}} est prête.</p>', 'billing', TRUE),
  ('Rappel paiement J+3',         'invoice.reminder.3',  'Rappel : Facture {{facture_numero}}',
   '<h1>Rappel</h1><p>Votre facture {{facture_numero}} de {{montant}} {{devise}} est en attente.</p>', 'reminder', TRUE),
  ('Relance impayé J+7',          'invoice.reminder.7',  '⏰ Paiement en attente — Facture {{facture_numero}}',
   '<h1>Paiement en attente</h1><p>Nous n''avons pas encore reçu votre paiement.</p>', 'reminder', TRUE),
  ('Dernier avis J+14',           'invoice.reminder.14', '⚠️ Dernier avis avant suspension',
   '<h1>Dernier avis</h1><p>Votre facture arrive à échéance depuis 14 jours.</p>', 'reminder', TRUE),
  ('Projet à 25%',               'project.25',          'Votre projet "{{projet_nom}}" est à 25%',
   '<p>Bonjour {{client_nom}}, votre projet avance bien.</p>', 'project', TRUE),
  ('Projet à 50%',               'project.50',          'À mi-chemin ! Projet à 50%',
   '<p>Parfait ! Votre projet est exactement à la moitié.</p>', 'project', TRUE),
  ('Projet à 75%',               'project.75',          'Dernière ligne droite — 75%',
   '<p>Plus que 25% ! Votre projet est presque terminé.</p>', 'project', TRUE),
  ('Première livraison',          'project.first_delivery','🎁 Première version disponible',
   '<p>La première version de {{projet_nom}} est prête à être consultée.</p>', 'project', TRUE),
  ('Livraison finale',            'project.delivered',   '🎉 Projet terminé : "{{projet_nom}}"',
   '<p>Félicitations ! Votre projet est officiellement terminé.</p>', 'project', TRUE),
  ('Projet terminé — Merci',     'project.closed',      'Merci pour votre confiance ! 🙏',
   '<p>Merci {{client_nom}} d''avoir choisi {{company_name}}.</p>', 'project', TRUE);

-- Seed workflow: Nouveau projet → Email + MàJ projet
INSERT INTO workflows (name, trigger_event, is_active) VALUES
  ('Notification nouveau projet', 'project.created', TRUE);

INSERT INTO workflow_actions (workflow_id, action_type, config, sort_order) VALUES
  ((SELECT id FROM workflows WHERE name = 'Notification nouveau projet'),
   'send_email',
   '{"template": "Projet créé", "to": "client"}',
   1),
  ((SELECT id FROM workflows WHERE name = 'Notification nouveau projet'),
   'send_notification',
   '{"title": "Nouveau projet créé", "to": "admin"}',
   2);

-- Seed workflow: Paiement reçu → Email + MàJ facture
INSERT INTO workflows (name, trigger_event, is_active) VALUES
  ('Confirmation paiement', 'payment.received', TRUE);

INSERT INTO workflow_actions (workflow_id, action_type, config, sort_order) VALUES
  ((SELECT id FROM workflows WHERE name = 'Confirmation paiement'),
   'send_email',
   '{"template": "Paiement reçu", "to": "client"}',
   1),
  ((SELECT id FROM workflows WHERE name = 'Confirmation paiement'),
   'update_invoice_status',
   '{"status": "paid"}',
   2),
  ((SELECT id FROM workflows WHERE name = 'Confirmation paiement'),
   'send_notification',
   '{"title": "Paiement reçu", "to": "admin"}',
   3);

-- =============================================================
-- 14. FUNCTIONS & TRIGGERS
-- =============================================================

-- Auto-update progress based on stages completion
CREATE OR REPLACE FUNCTION update_project_progress()
RETURNS TRIGGER AS $$
DECLARE
  total_stages INT;
  completed_stages INT;
  new_progress INT;
BEGIN
  SELECT COUNT(*), COUNT(*) FILTER (WHERE is_completed)
  INTO total_stages, completed_stages
  FROM project_stages
  WHERE project_id = COALESCE(NEW.project_id, OLD.project_id);

  IF total_stages > 0 THEN
    new_progress := (completed_stages * 100) / total_stages;
    UPDATE projects
    SET progress = new_progress,
        updated_at = NOW()
    WHERE id = COALESCE(NEW.project_id, OLD.project_id);
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_project_stage_progress
AFTER INSERT OR UPDATE OF is_completed ON project_stages
FOR EACH ROW EXECUTE FUNCTION update_project_progress();

-- Auto-set payment_link view_count increment
CREATE OR REPLACE FUNCTION increment_payment_link_view()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE payment_links SET view_count = view_count + 1 WHERE id = NEW.payment_link_id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Update updated_at automatically
CREATE OR REPLACE FUNCTION update_timestamp()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_users_updated
BEFORE UPDATE ON users FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TRIGGER trg_clients_updated
BEFORE UPDATE ON clients FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TRIGGER trg_projects_updated
BEFORE UPDATE ON projects FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TRIGGER trg_invoices_updated
BEFORE UPDATE ON invoices FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TRIGGER trg_payment_links_updated
BEFORE UPDATE ON payment_links FOR EACH ROW EXECUTE FUNCTION update_timestamp();

CREATE TRIGGER trg_transactions_updated
BEFORE UPDATE ON transactions FOR EACH ROW EXECUTE FUNCTION update_timestamp();

-- =============================================================
-- 15. ROW-LEVEL SECURITY (RLS) — Multi-tenant ready
-- =============================================================

ALTER TABLE clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;

-- Super Admin: tout voir
CREATE POLICY super_admin_all ON clients
  FOR ALL TO PUBLIC
  USING (current_setting('app.current_user_role') = 'super_admin');

-- Manager: ses propres clients
CREATE POLICY manager_self ON clients
  FOR ALL TO PUBLIC
  USING (
    current_setting('app.current_user_role') IN ('manager', 'admin', 'super_admin')
    OR created_by = current_setting('app.current_user_id')::UUID
  );

-- Assistant: lecture seule
CREATE POLICY assistant_read ON clients
  FOR SELECT TO PUBLIC
  USING (current_setting('app.current_user_role') = 'assistant');

-- =============================================================
-- 16. COMMENTS
-- =============================================================

COMMENT ON TABLE clients IS 'Fiche client : coordonnées, historique, tags';
COMMENT ON TABLE invoices IS 'Factures et devis : statuts, montants, TVA, échéances';
COMMENT ON TABLE transactions IS 'Transactions de paiement : provider, statut, montant net';
COMMENT ON TABLE payment_links IS 'Liens de paiement sécurisés avec token unique';
COMMENT ON TABLE payment_providers IS 'Providers de paiement extensibles (Stripe, pawaPay, etc.)';
COMMENT ON TABLE workflows IS 'Workflows d''automatisation déclenchés par événements';
COMMENT ON TABLE email_templates IS 'Modèles d''emails avec variables dynamiques';
COMMENT ON TABLE audit_logs IS 'Journal d''audit : toutes les actions importantes';

-- =============================================================
-- DONE. To run:  psql -U postgres -d paiementpro -f paiementpro-migration.sql
-- =============================================================
