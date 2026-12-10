-- #250 Lume Merge: catalog tables, seed and read-only RLS.
-- Epic #247. Idempotent. One transaction. Rollback: 01_merge_catalog.rollback.sql.
-- DO NOT apply without owner go-ahead. Dry-run with BEGIN + RAISE EXCEPTION.
--
-- Starting hypotheses, not validated balance. Detail images are references only
-- (detail_image_ref stays NULL until hosting is settled).

BEGIN;

-- Items: 2 generators x 2 chains x 8 levels = 32 rows.
CREATE TABLE IF NOT EXISTS public.merge_items (
  id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  generator         text     NOT NULL CHECK (generator IN ('easel', 'globe')),
  chain             text     NOT NULL,
  level             smallint NOT NULL CHECK (level BETWEEN 1 AND 8),
  name              text     NOT NULL,
  creator_or_period text     NOT NULL,
  curiosity         text     NOT NULL,
  detail_image_ref  text,
  trail_id          bigint REFERENCES public.modulos (id) ON DELETE SET NULL,
  submodule_id      bigint REFERENCES public.submodulos (id) ON DELETE SET NULL,
  UNIQUE (chain, level)
);

CREATE INDEX IF NOT EXISTS merge_items_trail_id_idx ON public.merge_items (trail_id);
CREATE INDEX IF NOT EXISTS merge_items_submodule_id_idx ON public.merge_items (submodule_id);

-- Orders: required_items is an array of {"chain": text, "level": int}.
CREATE TABLE IF NOT EXISTS public.merge_orders (
  id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  slug              text     NOT NULL UNIQUE,
  character         text     NOT NULL,
  order_text        text     NOT NULL,
  required_items    jsonb    NOT NULL
    CHECK (jsonb_typeof(required_items) = 'array' AND jsonb_array_length(required_items) >= 1),
  coin_reward       integer  NOT NULL CHECK (coin_reward >= 0),
  min_museum_stage  smallint NOT NULL DEFAULT 1 CHECK (min_museum_stage BETWEEN 1 AND 5)
);

-- Museum: 5 stages. unlocks is an array of plain keys (for example 'generator:globe').
CREATE TABLE IF NOT EXISTS public.merge_museum_stages (
  stage      smallint PRIMARY KEY CHECK (stage BETWEEN 1 AND 5),
  name       text    NOT NULL,
  coin_cost  integer NOT NULL CHECK (coin_cost >= 0),
  unlocks    jsonb   NOT NULL DEFAULT '[]'::jsonb
    CHECK (jsonb_typeof(unlocks) = 'array')
);

-- Read-only for signed-in users; writes only through service_role / migrations.
ALTER TABLE public.merge_items         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.merge_orders        ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.merge_museum_stages ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Signed-in users read merge_items" ON public.merge_items;
CREATE POLICY "Signed-in users read merge_items"
  ON public.merge_items FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "Signed-in users read merge_orders" ON public.merge_orders;
CREATE POLICY "Signed-in users read merge_orders"
  ON public.merge_orders FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "Signed-in users read merge_museum_stages" ON public.merge_museum_stages;
CREATE POLICY "Signed-in users read merge_museum_stages"
  ON public.merge_museum_stages FOR SELECT TO authenticated USING (true);

REVOKE ALL ON public.merge_items, public.merge_orders, public.merge_museum_stages FROM anon, authenticated;
GRANT SELECT ON public.merge_items, public.merge_orders, public.merge_museum_stages TO authenticated;

-- Items (32). Re-applying keeps any tuned content: ON CONFLICT DO NOTHING.
INSERT INTO public.merge_items (generator, chain, level, name, creator_or_period, curiosity)
VALUES
  ('easel', 'renaissance', 1, 'Carvão de desenho', 'Renascimento (séculos XV e XVI)', 'Antes de pintar, muitos mestres do Renascimento planejavam a composição com esboços em carvão.'),
  ('easel', 'renaissance', 2, 'Esboço', 'Leonardo da Vinci (c. 1452–1519)', 'Leonardo encheu cadernos com esboços e estudos de anatomia, máquinas e natureza.'),
  ('easel', 'renaissance', 3, 'Azul ultramarino', 'Renascimento (séculos XV e XVI)', 'O azul ultramarino era feito de lápis-lazúli, uma pedra trazida de longe, e era um dos pigmentos mais caros da época.'),
  ('easel', 'renaissance', 4, 'Pincel', 'Renascimento (séculos XV e XVI)', 'Os pincéis eram feitos de pelos de animais presos a um cabo de madeira.'),
  ('easel', 'renaissance', 5, 'Tinta a óleo', 'Jan van Eyck (séc. XV)', 'Jan van Eyck é associado à popularização da pintura a óleo, que secava devagar e permitia retocar a obra.'),
  ('easel', 'renaissance', 6, 'Perspectiva linear', 'Filippo Brunelleschi (início do séc. XV)', 'Brunelleschi é creditado com a demonstração da perspectiva linear, que criou a ilusão de profundidade nas pinturas.'),
  ('easel', 'renaissance', 7, 'Teto da Capela Sistina', 'Michelangelo (1508–1512)', 'Michelangelo pintou o teto da Capela Sistina, no Vaticano, entre 1508 e 1512.'),
  ('easel', 'renaissance', 8, 'Mona Lisa', 'Leonardo da Vinci (c. 1503–1519)', 'A Mona Lisa está exposta no Museu do Louvre, em Paris.'),
  ('easel', 'impressionism', 1, 'Tubo de tinta', 'John Goffe Rand (1841)', 'O tubo de tinta flexível foi patenteado em 1841 e facilitou levar a tinta para pintar fora do ateliê.'),
  ('easel', 'impressionism', 2, 'Pintura ao ar livre', 'Impressionismo (século XIX)', 'Os impressionistas saíam do ateliê para pintar a luz natural no próprio lugar.'),
  ('easel', 'impressionism', 3, 'Pincelada solta', 'Impressionismo (século XIX)', 'Pinceladas curtas e visíveis ajudavam a capturar a luz e o movimento.'),
  ('easel', 'impressionism', 4, 'Cores lado a lado', 'Impressionismo (século XIX)', 'Muitos impressionistas punham cores puras lado a lado, e o olho as mistura à distância.'),
  ('easel', 'impressionism', 5, 'Impressão, nascer do sol', 'Claude Monet (1872)', 'O nome do movimento vem de uma crítica a esta obra, publicada em 1874.'),
  ('easel', 'impressionism', 6, 'O Almoço dos Barqueiros', 'Pierre-Auguste Renoir (1880–1881)', 'Renoir retratou amigos almoçando à beira do rio Sena, numa cena cheia de luz.'),
  ('easel', 'impressionism', 7, 'Bailarinas', 'Edgar Degas (séc. XIX)', 'Degas pintou e esculpiu bailarinas muitas vezes, em ensaios e nos bastidores.'),
  ('easel', 'impressionism', 8, 'Nenúfares', 'Claude Monet (c. 1914–1926)', 'Monet pintou cerca de 250 telas da série Nenúfares, inspiradas no jardim da sua casa em Giverny.'),
  ('globe', 'europe', 1, 'Stonehenge', 'Inglaterra (c. 3000–2000 a.C.)', 'Stonehenge foi erguido em etapas ao longo de muitos séculos.'),
  ('globe', 'europe', 2, 'Parthenon', 'Atenas, Grécia (séc. V a.C.)', 'O Parthenon foi construído no século V a.C. e era dedicado à deusa Atena.'),
  ('globe', 'europe', 3, 'Coliseu', 'Roma, Itália (inaugurado em 80 d.C.)', 'O Coliseu recebia espetáculos para dezenas de milhares de pessoas.'),
  ('globe', 'europe', 4, 'Hagia Sophia', 'Constantinopla (537 d.C.)', 'A Hagia Sophia foi concluída em 537, no reinado do imperador Justiniano.'),
  ('globe', 'europe', 5, 'Catedral de Notre-Dame', 'Paris, França (iniciada em 1163)', 'A construção de Notre-Dame começou em 1163 e levou gerações.'),
  ('globe', 'europe', 6, 'Palácio de Versalhes', 'França (séc. XVII)', 'A corte de Luís XIV se instalou em Versalhes em 1682.'),
  ('globe', 'europe', 7, 'Torre Eiffel', 'Paris, França (1889)', 'A Torre Eiffel foi construída para a Exposição Universal de 1889.'),
  ('globe', 'europe', 8, 'Queda do Muro de Berlim', 'Alemanha (9 de novembro de 1989)', 'A queda do Muro de Berlim marcou o fim da divisão da cidade e foi um passo para a reunificação alemã.'),
  ('globe', 'americas', 1, 'Caral', 'Peru (c. 2600 a.C.)', 'Caral é uma das cidades mais antigas das Américas.'),
  ('globe', 'americas', 2, 'Pirâmide do Sol', 'Teotihuacan, México (c. 100–200 d.C.)', 'A Pirâmide do Sol, em Teotihuacan, é uma das maiores pirâmides das Américas.'),
  ('globe', 'americas', 3, 'Machu Picchu', 'Império Inca, Peru (c. 1450)', 'Machu Picchu foi construída por volta de 1450, nas montanhas dos Andes.'),
  ('globe', 'americas', 4, 'Tenochtitlán', 'Império Asteca, México (fundada em 1325)', 'Tenochtitlán, a capital asteca, foi construída sobre uma ilha num lago.'),
  ('globe', 'americas', 5, 'Chegada de Cabral', 'Brasil (22 de abril de 1500)', 'A frota de Pedro Álvares Cabral chegou ao litoral da atual Bahia em 22 de abril de 1500.'),
  ('globe', 'americas', 6, 'Jamestown', 'Estados Unidos (1607)', 'Jamestown, na Virgínia, foi a primeira colônia inglesa permanente na América do Norte.'),
  ('globe', 'americas', 7, 'Declaração de Independência', 'Estados Unidos (4 de julho de 1776)', 'Em 4 de julho de 1776, as Treze Colônias declararam a independência da Grã-Bretanha.'),
  ('globe', 'americas', 8, 'Estátua da Liberdade', 'Nova York, Estados Unidos (inaugurada em 1886)', 'A Estátua da Liberdade foi um presente da França aos Estados Unidos.')
ON CONFLICT (chain, level) DO NOTHING;

-- Museum stages (5).
INSERT INTO public.merge_museum_stages (stage, name, coin_cost, unlocks)
VALUES
  (1, 'Salão de Entrada', 0, '["generator:easel"]'::jsonb),
  (2, 'Galeria do Mundo', 100, '["generator:globe"]'::jsonb),
  (3, 'Ala da Pintura', 250, '["wing:painting"]'::jsonb),
  (4, 'Ala da História', 500, '["wing:history"]'::jsonb),
  (5, 'Grande Salão', 900, '["hall:grand"]'::jsonb)
ON CONFLICT (stage) DO NOTHING;

-- Orders (20).
INSERT INTO public.merge_orders (slug, character, order_text, required_items, coin_reward, min_museum_stage)
VALUES
  ('order-01', 'Luminho', 'Vamos abrir o museu! Traga-me um esboço para começar.', '[{"chain": "renaissance", "level": 2}]'::jsonb, 10, 1),
  ('order-02', 'Dona Clara', 'Preciso de um pigmento azul para restaurar um quadro antigo.', '[{"chain": "renaissance", "level": 3}]'::jsonb, 15, 1),
  ('order-03', 'Seu Bento', 'O pintor da vila perdeu o pincel. Pode me arranjar um?', '[{"chain": "renaissance", "level": 4}]'::jsonb, 20, 1),
  ('order-04', 'Luminho', 'Que tal pintar ao ar livre hoje? Traga a pintura ao ar livre!', '[{"chain": "impressionism", "level": 2}]'::jsonb, 15, 1),
  ('order-05', 'Professora Lia', 'Meus alunos querem ver duas pinceladas soltas, lado a lado.', '[{"chain": "impressionism", "level": 3}, {"chain": "impressionism", "level": 3}]'::jsonb, 25, 1),
  ('order-06', 'Dona Clara', 'Para a oficina, preciso de um esboço e de um pigmento azul.', '[{"chain": "renaissance", "level": 2}, {"chain": "renaissance", "level": 3}]'::jsonb, 30, 1),
  ('order-07', 'Luminho', 'Quero mostrar as ruínas gregas. Você tem um Parthenon?', '[{"chain": "europe", "level": 2}]'::jsonb, 30, 2),
  ('order-08', 'Dr. Teo', 'Estou estudando as primeiras cidades das Américas. Traga Caral.', '[{"chain": "americas", "level": 1}]'::jsonb, 25, 2),
  ('order-09', 'Professora Lia', 'Vou dar aula sobre Roma. Preciso de dois Coliseus.', '[{"chain": "europe", "level": 3}, {"chain": "europe", "level": 3}]'::jsonb, 50, 2),
  ('order-10', 'Seu Bento', 'Quero ver a tinta a óleo que os mestres usavam.', '[{"chain": "renaissance", "level": 5}]'::jsonb, 40, 2),
  ('order-11', 'Luminho', 'Uma viagem no tempo: cores lado a lado e um Parthenon.', '[{"chain": "impressionism", "level": 4}, {"chain": "europe", "level": 2}]'::jsonb, 55, 2),
  ('order-12', 'Dona Clara', 'A galeria precisa de uma demonstração de perspectiva linear.', '[{"chain": "renaissance", "level": 6}]'::jsonb, 70, 3),
  ('order-13', 'Dr. Teo', 'Traga Tenochtitlán para a minha exposição sobre os astecas.', '[{"chain": "americas", "level": 4}]'::jsonb, 70, 3),
  ('order-14', 'Professora Lia', 'Quero comparar a luz de Monet com uma catedral gótica.', '[{"chain": "impressionism", "level": 5}, {"chain": "europe", "level": 4}]'::jsonb, 90, 3),
  ('order-15', 'Seu Bento', 'Uma catedral e uma cidade inca para a ala nova.', '[{"chain": "europe", "level": 5}, {"chain": "americas", "level": 3}]'::jsonb, 90, 3),
  ('order-16', 'Luminho', 'O teto da Capela Sistina merece um lugar de honra!', '[{"chain": "renaissance", "level": 7}]'::jsonb, 110, 4),
  ('order-17', 'Dr. Teo', 'Para a ala da história: a independência dos Estados Unidos e Versalhes.', '[{"chain": "americas", "level": 7}, {"chain": "europe", "level": 6}]'::jsonb, 130, 4),
  ('order-18', 'Dona Clara', 'Duas obras de Renoir para a sala dos impressionistas.', '[{"chain": "impressionism", "level": 6}, {"chain": "impressionism", "level": 6}]'::jsonb, 140, 4),
  ('order-19', 'Professora Lia', 'A obra mais famosa do museu: a Mona Lisa!', '[{"chain": "renaissance", "level": 8}]'::jsonb, 200, 5),
  ('order-20', 'Luminho', 'O grande final: Nenúfares e a Torre Eiffel no salão principal.', '[{"chain": "impressionism", "level": 8}, {"chain": "europe", "level": 7}]'::jsonb, 250, 5)
ON CONFLICT (slug) DO NOTHING;

COMMIT;

-- Verify:
-- SELECT count(*) FROM public.merge_items;         -- 32
-- SELECT count(*) FROM public.merge_orders;        -- 20
-- SELECT count(*) FROM public.merge_museum_stages; -- 5
-- SELECT chain, count(*) FROM public.merge_items GROUP BY chain; -- 8 each
-- Every order item exists in the catalog (expect 0 rows):
-- SELECT o.slug FROM public.merge_orders o, jsonb_array_elements(o.required_items) r
-- WHERE NOT EXISTS (
--   SELECT 1 FROM public.merge_items i
--   WHERE i.chain = r->>'chain' AND i.level = (r->>'level')::int
-- );
-- Not writable from the app (expect false for authenticated):
-- SELECT has_table_privilege('authenticated', 'public.merge_items', 'INSERT');
