-- Conta da plataforma. Nula nas contas de convidado.
ALTER TABLE accounts ADD COLUMN masel_user_id text UNIQUE;
