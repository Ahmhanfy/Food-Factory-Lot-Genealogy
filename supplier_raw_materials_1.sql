-- Member 1 module: Supplier & Raw Materials.
-- Run with psql against the shared PostgreSQL database; no project_user role is required.
-- Dependencies in the shared schema: uom, supplier, ingredient, allergen, then lots and transformations.
-- This script owns only Member 1 tables; IDs and names must stay aligned with the team's master ERD.
-- Synthetic sample data is varied and contains more than 100 rows across these Member 1 tables.
--
-- PostgreSQL database dump
--


-- Dumped from database version 17.12 (Debian 17.12-1.pgdg13+1)
-- Dumped by pg_dump version 19.0

-- Started on 2026-12-17 18:04:37

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- TOC entry 224 (class 1259 OID 16424)
-- Name: allergen; Type: TABLE; Schema: public; Owner: project_user
--

CREATE TABLE public.allergen (
    allergen_id integer NOT NULL,
    allergen_name character varying(100) NOT NULL,
    description text
);



--
-- TOC entry 223 (class 1259 OID 16423)
-- Name: allergen_allergen_id_seq; Type: SEQUENCE; Schema: public; Owner: project_user
--

ALTER TABLE public.allergen ALTER COLUMN allergen_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.allergen_allergen_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 222 (class 1259 OID 16409)
-- Name: ingredient; Type: TABLE; Schema: public; Owner: project_user
--

CREATE TABLE public.ingredient (
    ingredient_id integer NOT NULL,
    ingredient_name character varying(100) NOT NULL,
    description text,
    base_uom_id integer
);



--
-- TOC entry 225 (class 1259 OID 16433)
-- Name: ingredient_allergen; Type: TABLE; Schema: public; Owner: project_user
--

CREATE TABLE public.ingredient_allergen (
    ingredient_id integer NOT NULL,
    allergen_id integer NOT NULL,
    source_type character varying(30),
    verified_at timestamp with time zone
);



--
-- TOC entry 221 (class 1259 OID 16408)
-- Name: ingredient_ingredient_id_seq; Type: SEQUENCE; Schema: public; Owner: project_user
--

ALTER TABLE public.ingredient ALTER COLUMN ingredient_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.ingredient_ingredient_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 227 (class 1259 OID 16449)
-- Name: ingredient_lot; Type: TABLE; Schema: public; Owner: project_user
--

CREATE TABLE public.ingredient_lot (
    ingredient_lot_id integer NOT NULL,
    ingredient_id integer NOT NULL,
    supplier_id integer,
    lot_code character varying(50) NOT NULL,
    received_at timestamp with time zone,
    manufacture_date date,
    expiry_date date,
    received_quantity numeric(14,3) NOT NULL,
    uom_id integer NOT NULL,
    status character varying(20),
    storage_location character varying(50),
    CONSTRAINT chk_ingredient_lot_positive_quantity CHECK ((received_quantity > (0)::numeric))
);



--
-- TOC entry 226 (class 1259 OID 16448)
-- Name: ingredient_lot_ingredient_lot_id_seq; Type: SEQUENCE; Schema: public; Owner: project_user
--

ALTER TABLE public.ingredient_lot ALTER COLUMN ingredient_lot_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.ingredient_lot_ingredient_lot_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 229 (class 1259 OID 16472)
-- Name: lot_transformation; Type: TABLE; Schema: public; Owner: project_user
--

CREATE TABLE public.lot_transformation (
    transformation_id integer NOT NULL,
    transformation_type character varying(20) NOT NULL,
    transformation_at timestamp with time zone,
    performed_by character varying(50),
    notes text,
    status character varying(20)
);



--
-- TOC entry 230 (class 1259 OID 16479)
-- Name: lot_transformation_input; Type: TABLE; Schema: public; Owner: project_user
--

CREATE TABLE public.lot_transformation_input (
    transformation_id integer NOT NULL,
    ingredient_lot_id integer NOT NULL,
    input_quantity numeric(14,3) NOT NULL,
    uom_id integer NOT NULL,
    CONSTRAINT chk_transformation_input_positive_quantity CHECK ((input_quantity > (0)::numeric))
);



--
-- TOC entry 231 (class 1259 OID 16499)
-- Name: lot_transformation_output; Type: TABLE; Schema: public; Owner: project_user
--

CREATE TABLE public.lot_transformation_output (
    transformation_id integer NOT NULL,
    ingredient_lot_id integer NOT NULL,
    output_quantity numeric(14,3) NOT NULL,
    uom_id integer NOT NULL,
    CONSTRAINT chk_transformation_output_positive_quantity CHECK ((output_quantity > (0)::numeric))
);



--
-- TOC entry 228 (class 1259 OID 16471)
-- Name: lot_transformation_transformation_id_seq; Type: SEQUENCE; Schema: public; Owner: project_user
--

ALTER TABLE public.lot_transformation ALTER COLUMN transformation_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.lot_transformation_transformation_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 220 (class 1259 OID 16401)
-- Name: supplier; Type: TABLE; Schema: public; Owner: project_user
--

CREATE TABLE public.supplier (
    supplier_id integer NOT NULL,
    supplier_name character varying(100) NOT NULL,
    contact_person character varying(100),
    phone character varying(20),
    email character varying(100),
    address text,
    country character varying(50),
    status character varying(20)
);



--
-- TOC entry 219 (class 1259 OID 16400)
-- Name: supplier_supplier_id_seq; Type: SEQUENCE; Schema: public; Owner: project_user
--

ALTER TABLE public.supplier ALTER COLUMN supplier_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.supplier_supplier_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 218 (class 1259 OID 16391)
-- Name: uom; Type: TABLE; Schema: public; Owner: project_user
--

CREATE TABLE public.uom (
    uom_id integer NOT NULL,
    code character varying(10) NOT NULL,
    description text,
    dimension character varying(20)
);



--
-- TOC entry 217 (class 1259 OID 16390)
-- Name: uom_uom_id_seq; Type: SEQUENCE; Schema: public; Owner: project_user
--

ALTER TABLE public.uom ALTER COLUMN uom_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.uom_uom_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 3504 (class 0 OID 16424)
-- Dependencies: 224
-- Data for Name: allergen; Type: TABLE DATA; Schema: public; Owner: project_user
--

COPY public.allergen (allergen_id, allergen_name, description) FROM stdin;
1	Wheat	Wheat allergen
2	Gluten	Gluten-containing substances
3	Milk	Milk and dairy allergen
4	Eggs	Egg allergen
5	Soy	Soy allergen
6	Peanuts	Peanut allergen
7	Nuts	Tree nut allergen
8	Sesame	Sesame allergen
9	Fish	Fish allergen
10	Crustaceans	Crustacean shellfish allergen
11	Molluscs	Mollusc allergen
12	Mustard	Mustard allergen
13	Celery	Celery allergen
14	Lupin	Lupin allergen
15	Sulphites	Sulphite-containing substances
\.


--
-- TOC entry 3502 (class 0 OID 16409)
-- Dependencies: 222
-- Data for Name: ingredient; Type: TABLE DATA; Schema: public; Owner: project_user
--

COPY public.ingredient (ingredient_id, ingredient_name, description, base_uom_id) FROM stdin;
1	Wheat Flour	Wheat flour	1
2	White Sugar	Refined white sugar	1
3	Dry Yeast	Dried baking yeast	2
4	Vegetable Oil	Vegetable cooking oil	6
5	Whole Milk	Whole milk	6
6	Salt	Food grade salt	1
7	Cocoa Powder	Unsweetened cocoa powder	1
8	Corn Starch	Corn starch	1
9	Vanilla Flavor	Vanilla flavoring	7
10	Eggs	Fresh whole eggs	9
11	Butter	Dairy butter	1
12	Baking Powder	Baking powder	2
13	Honey	Natural honey	1
14	Cinnamon	Ground cinnamon	2
15	Water	Food grade water	6
16	Nuts	Mixed nuts	1
17	Chocolate	Chocolate ingredient	1
\.


--
-- TOC entry 3505 (class 0 OID 16433)
-- Dependencies: 225
-- Data for Name: ingredient_allergen; Type: TABLE DATA; Schema: public; Owner: project_user
--

COPY public.ingredient_allergen (ingredient_id, allergen_id, source_type, verified_at) FROM stdin;
1	1	CONTAINS	2026-12-14 22:16:42.807262+00
1	2	CONTAINS	2026-12-14 22:16:42.807262+00
5	3	CONTAINS	2026-12-14 22:16:42.807262+00
10	4	CONTAINS	2026-12-14 22:16:42.807262+00
11	3	CONTAINS	2026-12-14 22:16:42.807262+00
16	7	CONTAINS	2026-12-14 22:16:42.807262+00
\.


--
-- TOC entry 3507 (class 0 OID 16449)
-- Dependencies: 227
-- Data for Name: ingredient_lot; Type: TABLE DATA; Schema: public; Owner: project_user
--

COPY public.ingredient_lot (ingredient_lot_id, ingredient_id, supplier_id, lot_code, received_at, manufacture_date, expiry_date, received_quantity, uom_id, status, storage_location) FROM stdin;
3	2	2	WS-2026-001	2026-12-02 08:00:00+00	2026-11-20	2027-11-20	300.000	1	AVAILABLE	Warehouse A
4	3	7	DY-2026-001	2026-12-03 06:30:00+00	2026-11-28	2027-05-28	50.000	2	AVAILABLE	Warehouse B
5	4	4	VO-2026-001	2026-12-03 09:00:00+00	2026-11-15	2027-11-15	200.000	6	AVAILABLE	Warehouse B
6	5	5	WM-2026-001	2026-12-04 06:00:00+00	2026-12-03	2026-12-18	150.000	6	AVAILABLE	Cold Storage
7	6	13	SA-2026-001	2026-12-04 08:00:00+00	2026-11-01	2028-11-01	100.000	1	AVAILABLE	Warehouse A
8	7	12	CP-2026-001	2026-12-05 07:00:00+00	2026-11-20	2027-11-20	80.000	1	AVAILABLE	Warehouse C
9	8	14	CS-2026-001	2026-12-05 09:00:00+00	2026-11-22	2027-11-22	120.000	1	AVAILABLE	Warehouse C
10	9	8	VF-2026-001	2026-12-06 07:00:00+00	2026-11-25	2027-05-25	20.000	7	AVAILABLE	Warehouse C
11	10	11	EG-2026-001	2026-12-07 05:30:00+00	2026-12-06	2026-12-21	500.000	9	AVAILABLE	Cold Storage
12	11	5	BT-2026-001	2026-12-07 06:30:00+00	2026-11-20	2027-05-20	100.000	1	AVAILABLE	Cold Storage
13	12	8	BP-2026-001	2026-12-08 07:00:00+00	2026-11-25	2027-11-25	25.000	2	AVAILABLE	Warehouse C
14	13	3	HN-2026-001	2026-12-08 08:30:00+00	2026-11-15	2027-11-15	60.000	1	AVAILABLE	Warehouse B
15	14	15	CN-2026-001	2026-12-09 07:00:00+00	2026-11-20	2027-11-20	15.000	2	AVAILABLE	Warehouse C
17	1	\N	WF-2026-001-B	2026-12-14 22:37:45.973024+00	2026-11-25	2027-05-25	200.000	1	AVAILABLE	Warehouse A
18	1	\N	WF-MERGED-2026-001	2026-12-14 22:50:52.181697+00	2026-11-25	2027-05-25	750.000	1	AVAILABLE	Warehouse A
1	1	1	WF-2026-001	2026-12-01 07:00:00+00	2026-11-25	2027-05-25	500.000	1	TRANSFORMED	Warehouse A
2	1	1	WF-2026-002	2026-12-02 07:30:00+00	2026-11-26	2027-05-26	450.000	1	TRANSFORMED	Warehouse A
16	1	\N	WF-2026-001-A	2026-12-14 22:37:45.973024+00	2026-11-25	2027-05-25	300.000	1	TRANSFORMED	Warehouse A
\.


--
-- TOC entry 3509 (class 0 OID 16472)
-- Dependencies: 229
-- Data for Name: lot_transformation; Type: TABLE DATA; Schema: public; Owner: project_user
--

COPY public.lot_transformation (transformation_id, transformation_type, transformation_at, performed_by, notes, status) FROM stdin;
1	SPLIT	2026-12-14 22:43:31.304449+00	Factory Operator 1	Split flour lot WF-2026-001 into two child lots of 300 KG and 200 KG.	COMPLETED
2	MERGE	2026-12-14 22:52:48.463895+00	Factory Operator 1	Merged flour lots WF-2026-002 and WF-2026-001-A into WF-MERGED-2026-001. Total quantity: 750 KG.	COMPLETED
\.


--
-- TOC entry 3510 (class 0 OID 16479)
-- Dependencies: 230
-- Data for Name: lot_transformation_input; Type: TABLE DATA; Schema: public; Owner: project_user
--

COPY public.lot_transformation_input (transformation_id, ingredient_lot_id, input_quantity, uom_id) FROM stdin;
1	1	500.000	1
2	2	450.000	1
2	16	300.000	1
\.


--
-- TOC entry 3511 (class 0 OID 16499)
-- Dependencies: 231
-- Data for Name: lot_transformation_output; Type: TABLE DATA; Schema: public; Owner: project_user
--

COPY public.lot_transformation_output (transformation_id, ingredient_lot_id, output_quantity, uom_id) FROM stdin;
1	16	300.000	1
1	17	200.000	1
2	18	750.000	1
\.


--
-- TOC entry 3500 (class 0 OID 16401)
-- Dependencies: 220
-- Data for Name: supplier; Type: TABLE DATA; Schema: public; Owner: project_user
--

COPY public.supplier (supplier_id, supplier_name, contact_person, phone, email, address, country, status) FROM stdin;
1	Nile Valley Flour Mills	Mariam Fathy	010-2345-6701	qa@nilevalleyflour.example	Borg El Arab Industrial Zone, Alexandria	Egypt	ACTIVE
2	Delta Sweeteners	Karim Nassar	010-2345-6702	orders@deltasweeteners.example	Talkha, Dakahlia	Egypt	ACTIVE
3	Green Fields Apiaries	Salma Adel	010-2345-6703	quality@greenfields.example	Beni Suef	Egypt	ACTIVE
4	Pure Harvest Oils	Hany Mostafa	010-2345-6704	sales@pureharvest.example	10th of Ramadan City	Egypt	ACTIVE
5	Fresh Dairy Ingredients	Nour Hassan	010-2345-6705	qa@freshdairy.example	New Cairo	Egypt	ACTIVE
6	Golden Grain Trading	Youssef Amin	010-2345-6706	info@goldengrain.example	Tanta, Gharbia	Egypt	ACTIVE
7	Prime Yeast Egypt	Dina Samir	010-2345-6707	orders@primeyeast.example	Obour City	Egypt	ACTIVE
8	Food Additives Egypt	Tarek Mahmoud	010-2345-6708	lab@foodadditives.example	6th of October City	Egypt	ACTIVE
9	Natural Flavors Co.	Heba Galal	010-2345-6709	quality@naturalflavors.example	Giza	Egypt	ACTIVE
10	Nutri Pack Materials	Amr Lotfy	010-2345-6710	service@nutripack.example	Badr City	Egypt	ACTIVE
11	Fresh Egg Farms	Mona Riad	010-2345-6711	qa@fresheggfarms.example	Ismailia	Egypt	ACTIVE
12	Cocoa & Chocolate Trading	Fady Rizk	010-2345-6712	orders@cocoatrading.example	Alexandria	Egypt	ACTIVE
13	Salt & Minerals Co.	Rana Ibrahim	010-2345-6713	quality@saltminerals.example	Port Said	Egypt	ACTIVE
14	Starch Solutions	Bassem Ezz	010-2345-6714	qa@starchsolutions.example	Sadat City, Menoufia	Egypt	ACTIVE
15	Herbs & Spice Suppliers	Farah Kamal	010-2345-6715	orders@herbspice.example	Fayoum	Egypt	ACTIVE
\.


--
-- TOC entry 3498 (class 0 OID 16391)
-- Dependencies: 218
-- Data for Name: uom; Type: TABLE DATA; Schema: public; Owner: project_user
--

COPY public.uom (uom_id, code, description, dimension) FROM stdin;
1	KG	Kilogram	MASS
2	G	Gram	MASS
3	MG	Milligram	MASS
4	TON	Metric Tonne	MASS
5	LB	Pound	MASS
6	L	Liter	VOLUME
7	ML	Milliliter	VOLUME
8	GAL	Gallon	VOLUME
9	EA	Each	COUNT
10	PCS	Pieces	COUNT
11	BAG	Bag	PACKAGING
12	CARTON	Carton	PACKAGING
13	BOX	Box	PACKAGING
14	DRUM	Drum	PACKAGING
15	PALLET	Pallet	PACKAGING
\.


-- Supplemental sample rows: additional allergen links and 13 REPACK events bring
-- each Member 1 main table to at least 15 rows for the final test dataset.
COPY public.ingredient_allergen (ingredient_id, allergen_id, source_type, verified_at) FROM stdin;
2	15	MAY_CONTAIN	2026-12-14 22:16:42+00
7	3	MAY_CONTAIN	2026-12-14 22:16:42+00
7	5	MAY_CONTAIN	2026-12-14 22:16:42+00
8	2	MAY_CONTAIN	2026-12-14 22:16:42+00
9	15	MAY_CONTAIN	2026-12-14 22:16:42+00
13	15	MAY_CONTAIN	2026-12-14 22:16:42+00
14	2	MAY_CONTAIN	2026-12-14 22:16:42+00
17	3	CONTAINS	2026-12-14 22:16:42+00
17	5	CONTAINS	2026-12-14 22:16:42+00
\.

COPY public.ingredient_lot (ingredient_lot_id, ingredient_id, supplier_id, lot_code, received_at, manufacture_date, expiry_date, received_quantity, uom_id, status, storage_location) FROM stdin;
19	1	\N	WF-26-031-A	2026-12-10 08:10:00+00	2026-06-18	2027-06-18	185.000	1	TRANSFORMED	Warehouse A-02
20	2	\N	SG-26-044-A	2026-12-10 08:35:00+00	2026-10-02	2027-10-02	240.000	1	TRANSFORMED	Warehouse A-05
21	3	\N	YS-26-018-A	2026-12-10 09:00:00+00	2026-09-15	2027-03-15	12.000	2	TRANSFORMED	Cool Store B-01
22	4	\N	VO-26-027-A	2026-12-10 09:25:00+00	2026-10-20	2027-10-20	96.000	6	TRANSFORMED	Tank Bay C-03
23	5	\N	ML-26-052-A	2026-12-10 09:50:00+00	2026-12-08	2026-12-22	110.000	6	TRANSFORMED	Chiller 1, Shelf 2
24	6	\N	SL-26-016-A	2026-12-10 10:15:00+00	2026-08-01	2028-08-01	75.000	1	TRANSFORMED	Warehouse A-07
25	7	\N	CC-26-023-A	2026-12-10 10:40:00+00	2026-11-02	2027-11-02	42.000	1	TRANSFORMED	Warehouse C-02
26	8	\N	CS-26-035-A	2026-12-10 11:05:00+00	2026-10-11	2027-10-11	68.000	1	TRANSFORMED	Warehouse C-05
27	9	\N	VF-26-012-A	2026-12-10 11:30:00+00	2026-10-05	2027-04-05	18.000	7	TRANSFORMED	Cool Store C-01
28	10	\N	EG-26-061-A	2026-12-10 11:55:00+00	2026-12-09	2026-12-23	360.000	9	TRANSFORMED	Chiller 2, Rack 1
29	11	\N	BT-26-019-A	2026-12-10 12:20:00+00	2026-11-20	2027-05-20	54.000	1	TRANSFORMED	Chiller 1, Shelf 4
30	16	\N	HN-26-014-A	2026-12-10 12:45:00+00	2026-09-29	2027-09-29	31.000	1	TRANSFORMED	Warehouse B-03
31	17	\N	CH-26-028-A	2026-12-10 13:10:00+00	2026-10-13	2027-04-13	125.000	1	TRANSFORMED	Cool Store C-04
32	1	\N	WF-26-031-P	2026-12-10 08:10:30:00+00	2026-06-18	2027-06-18	183.500	1	AVAILABLE	Warehouse A-02
33	2	\N	SG-26-044-P	2026-12-10 08:35:30:00+00	2026-10-02	2027-10-02	238.000	1	AVAILABLE	Warehouse A-05
34	3	\N	YS-26-018-P	2026-12-10 09:00:30:00+00	2026-09-15	2027-03-15	11.800	2	AVAILABLE	Cool Store B-01
35	4	\N	VO-26-027-P	2026-12-10 09:25:30:00+00	2026-10-20	2027-10-20	95.500	6	AVAILABLE	Tank Bay C-03
36	5	\N	ML-26-052-P	2026-12-10 09:50:30:00+00	2026-12-08	2026-12-22	109.000	6	AVAILABLE	Chiller 1, Shelf 2
37	6	\N	SL-26-016-P	2026-12-10 10:15:30:00+00	2026-08-01	2028-08-01	74.500	1	AVAILABLE	Warehouse A-07
38	7	\N	CC-26-023-P	2026-12-10 10:40:30:00+00	2026-11-02	2027-11-02	41.700	1	AVAILABLE	Warehouse C-02
39	8	\N	CS-26-035-P	2026-12-10 11:05:30:00+00	2026-10-11	2027-10-11	67.000	1	AVAILABLE	Warehouse C-05
40	9	\N	VF-26-012-P	2026-12-10 11:30:30:00+00	2026-10-05	2027-04-05	17.800	7	AVAILABLE	Cool Store C-01
41	10	\N	EG-26-061-P	2026-12-10 11:55:30:00+00	2026-12-09	2026-12-23	358.000	9	AVAILABLE	Chiller 2, Rack 1
42	11	\N	BT-26-019-P	2026-12-10 12:20:30:00+00	2026-11-20	2027-05-20	53.600	1	AVAILABLE	Chiller 1, Shelf 4
43	16	\N	HN-26-014-P	2026-12-10 12:45:30:00+00	2026-09-29	2027-09-29	30.800	1	AVAILABLE	Warehouse B-03
44	17	\N	CH-26-028-P	2026-12-10 13:10:30:00+00	2026-10-13	2027-04-13	123.500	1	AVAILABLE	Cool Store C-04
\.

COPY public.lot_transformation (transformation_id, transformation_type, transformation_at, performed_by, notes, status) FROM stdin;
3	REPACK	2026-12-10 08:10:00+00	Operator 3	Repacked WF-26-031-A into WF-26-031-P; recorded handling loss 1.500 in the same UOM.	COMPLETED
4	REPACK	2026-12-10 08:35:00+00	Operator 4	Repacked SG-26-044-A into SG-26-044-P; recorded handling loss 2.000 in the same UOM.	COMPLETED
5	REPACK	2026-12-10 09:00:00+00	Operator 5	Repacked YS-26-018-A into YS-26-018-P; recorded handling loss 0.200 in the same UOM.	COMPLETED
6	REPACK	2026-12-10 09:25:00+00	Operator 6	Repacked VO-26-027-A into VO-26-027-P; recorded handling loss 0.500 in the same UOM.	COMPLETED
7	REPACK	2026-12-10 09:50:00+00	Operator 1	Repacked ML-26-052-A into ML-26-052-P; recorded handling loss 1.000 in the same UOM.	COMPLETED
8	REPACK	2026-12-10 10:15:00+00	Operator 2	Repacked SL-26-016-A into SL-26-016-P; recorded handling loss 0.500 in the same UOM.	COMPLETED
9	REPACK	2026-12-10 10:40:00+00	Operator 3	Repacked CC-26-023-A into CC-26-023-P; recorded handling loss 0.300 in the same UOM.	COMPLETED
10	REPACK	2026-12-10 11:05:00+00	Operator 4	Repacked CS-26-035-A into CS-26-035-P; recorded handling loss 1.000 in the same UOM.	COMPLETED
11	REPACK	2026-12-10 11:30:00+00	Operator 5	Repacked VF-26-012-A into VF-26-012-P; recorded handling loss 0.200 in the same UOM.	COMPLETED
12	REPACK	2026-12-10 11:55:00+00	Operator 6	Repacked EG-26-061-A into EG-26-061-P; recorded handling loss 2.000 in the same UOM.	COMPLETED
13	REPACK	2026-12-10 12:20:00+00	Operator 1	Repacked BT-26-019-A into BT-26-019-P; recorded handling loss 0.400 in the same UOM.	COMPLETED
14	REPACK	2026-12-10 12:45:00+00	Operator 2	Repacked HN-26-014-A into HN-26-014-P; recorded handling loss 0.200 in the same UOM.	COMPLETED
15	REPACK	2026-12-10 13:10:00+00	Operator 3	Repacked CH-26-028-A into CH-26-028-P; recorded handling loss 1.500 in the same UOM.	COMPLETED
\.

COPY public.lot_transformation_input (transformation_id, ingredient_lot_id, input_quantity, uom_id) FROM stdin;
3	19	185.000	1
4	20	240.000	1
5	21	12.000	2
6	22	96.000	6
7	23	110.000	6
8	24	75.000	1
9	25	42.000	1
10	26	68.000	1
11	27	18.000	7
12	28	360.000	9
13	29	54.000	1
14	30	31.000	1
15	31	125.000	1
\.

COPY public.lot_transformation_output (transformation_id, ingredient_lot_id, output_quantity, uom_id) FROM stdin;
3	32	183.500	1
4	33	238.000	1
5	34	11.800	2
6	35	95.500	6
7	36	109.000	6
8	37	74.500	1
9	38	41.700	1
10	39	67.000	1
11	40	17.800	7
12	41	358.000	9
13	42	53.600	1
14	43	30.800	1
15	44	123.500	1
\.

--
-- TOC entry 3517 (class 0 OID 0)
-- Dependencies: 223
-- Name: allergen_allergen_id_seq; Type: SEQUENCE SET; Schema: public; Owner: project_user
--

SELECT pg_catalog.setval('public.allergen_allergen_id_seq', 15, true);


--
-- TOC entry 3518 (class 0 OID 0)
-- Dependencies: 221
-- Name: ingredient_ingredient_id_seq; Type: SEQUENCE SET; Schema: public; Owner: project_user
--

SELECT pg_catalog.setval('public.ingredient_ingredient_id_seq', 17, true);


--
-- TOC entry 3519 (class 0 OID 0)
-- Dependencies: 226
-- Name: ingredient_lot_ingredient_lot_id_seq; Type: SEQUENCE SET; Schema: public; Owner: project_user
--

SELECT pg_catalog.setval('public.ingredient_lot_ingredient_lot_id_seq', 44, true);


--
-- TOC entry 3520 (class 0 OID 0)
-- Dependencies: 228
-- Name: lot_transformation_transformation_id_seq; Type: SEQUENCE SET; Schema: public; Owner: project_user
--

SELECT pg_catalog.setval('public.lot_transformation_transformation_id_seq', 15, true);


--
-- TOC entry 3521 (class 0 OID 0)
-- Dependencies: 219
-- Name: supplier_supplier_id_seq; Type: SEQUENCE SET; Schema: public; Owner: project_user
--

SELECT pg_catalog.setval('public.supplier_supplier_id_seq', 15, true);


--
-- TOC entry 3522 (class 0 OID 0)
-- Dependencies: 217
-- Name: uom_uom_id_seq; Type: SEQUENCE SET; Schema: public; Owner: project_user
--

SELECT pg_catalog.setval('public.uom_uom_id_seq', 15, true);


--
-- TOC entry 3325 (class 2606 OID 16430)
-- Name: allergen pk_allergen; Type: CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.allergen
    ADD CONSTRAINT pk_allergen PRIMARY KEY (allergen_id);


--
-- TOC entry 3321 (class 2606 OID 16415)
-- Name: ingredient pk_ingredient; Type: CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.ingredient
    ADD CONSTRAINT pk_ingredient PRIMARY KEY (ingredient_id);


--
-- TOC entry 3329 (class 2606 OID 16437)
-- Name: ingredient_allergen pk_ingredient_allergen; Type: CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.ingredient_allergen
    ADD CONSTRAINT pk_ingredient_allergen PRIMARY KEY (ingredient_id, allergen_id);


--
-- TOC entry 3331 (class 2606 OID 16453)
-- Name: ingredient_lot pk_ingredient_lot; Type: CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.ingredient_lot
    ADD CONSTRAINT pk_ingredient_lot PRIMARY KEY (ingredient_lot_id);


--
-- TOC entry 3335 (class 2606 OID 16478)
-- Name: lot_transformation pk_lot_transformation; Type: CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.lot_transformation
    ADD CONSTRAINT pk_lot_transformation PRIMARY KEY (transformation_id);


--
-- TOC entry 3337 (class 2606 OID 16483)
-- Name: lot_transformation_input pk_lot_transformation_input; Type: CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.lot_transformation_input
    ADD CONSTRAINT pk_lot_transformation_input PRIMARY KEY (transformation_id, ingredient_lot_id);


--
-- TOC entry 3339 (class 2606 OID 16503)
-- Name: lot_transformation_output pk_lot_transformation_output; Type: CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.lot_transformation_output
    ADD CONSTRAINT pk_lot_transformation_output PRIMARY KEY (transformation_id, ingredient_lot_id);


--
-- TOC entry 3319 (class 2606 OID 16407)
-- Name: supplier pk_supplier; Type: CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.supplier
    ADD CONSTRAINT pk_supplier PRIMARY KEY (supplier_id);


--
-- TOC entry 3315 (class 2606 OID 16397)
-- Name: uom pk_uom; Type: CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.uom
    ADD CONSTRAINT pk_uom PRIMARY KEY (uom_id);


--
-- TOC entry 3327 (class 2606 OID 16432)
-- Name: allergen uq_allergen_name; Type: CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.allergen
    ADD CONSTRAINT uq_allergen_name UNIQUE (allergen_name);


--
-- TOC entry 3333 (class 2606 OID 16455)
-- Name: ingredient_lot uq_ingredient_lot_supplier_code; Type: CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.ingredient_lot
    ADD CONSTRAINT uq_ingredient_lot_supplier_code UNIQUE (supplier_id, lot_code);


--
-- TOC entry 3323 (class 2606 OID 16417)
-- Name: ingredient uq_ingredient_name; Type: CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.ingredient
    ADD CONSTRAINT uq_ingredient_name UNIQUE (ingredient_name);


--
-- TOC entry 3317 (class 2606 OID 16399)
-- Name: uom uq_uom_code; Type: CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.uom
    ADD CONSTRAINT uq_uom_code UNIQUE (code);


--
-- TOC entry 3341 (class 2606 OID 16443)
-- Name: ingredient_allergen fk_ingredient_allergen_allergen; Type: FK CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.ingredient_allergen
    ADD CONSTRAINT fk_ingredient_allergen_allergen FOREIGN KEY (allergen_id) REFERENCES public.allergen(allergen_id) ON DELETE RESTRICT;


--
-- TOC entry 3342 (class 2606 OID 16438)
-- Name: ingredient_allergen fk_ingredient_allergen_ingredient; Type: FK CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.ingredient_allergen
    ADD CONSTRAINT fk_ingredient_allergen_ingredient FOREIGN KEY (ingredient_id) REFERENCES public.ingredient(ingredient_id) ON DELETE RESTRICT;


--
-- TOC entry 3343 (class 2606 OID 16456)
-- Name: ingredient_lot fk_ingredient_lot_ingredient; Type: FK CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.ingredient_lot
    ADD CONSTRAINT fk_ingredient_lot_ingredient FOREIGN KEY (ingredient_id) REFERENCES public.ingredient(ingredient_id) ON DELETE RESTRICT;


--
-- TOC entry 3344 (class 2606 OID 16461)
-- Name: ingredient_lot fk_ingredient_lot_supplier; Type: FK CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.ingredient_lot
    ADD CONSTRAINT fk_ingredient_lot_supplier FOREIGN KEY (supplier_id) REFERENCES public.supplier(supplier_id) ON DELETE RESTRICT;


--
-- TOC entry 3345 (class 2606 OID 16466)
-- Name: ingredient_lot fk_ingredient_lot_uom; Type: FK CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.ingredient_lot
    ADD CONSTRAINT fk_ingredient_lot_uom FOREIGN KEY (uom_id) REFERENCES public.uom(uom_id) ON DELETE RESTRICT;


--
-- TOC entry 3340 (class 2606 OID 16418)
-- Name: ingredient fk_ingredient_uom; Type: FK CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.ingredient
    ADD CONSTRAINT fk_ingredient_uom FOREIGN KEY (base_uom_id) REFERENCES public.uom(uom_id) ON DELETE RESTRICT;


--
-- TOC entry 3346 (class 2606 OID 16489)
-- Name: lot_transformation_input fk_transformation_input_lot; Type: FK CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.lot_transformation_input
    ADD CONSTRAINT fk_transformation_input_lot FOREIGN KEY (ingredient_lot_id) REFERENCES public.ingredient_lot(ingredient_lot_id) ON DELETE RESTRICT;


--
-- TOC entry 3347 (class 2606 OID 16484)
-- Name: lot_transformation_input fk_transformation_input_transformation; Type: FK CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.lot_transformation_input
    ADD CONSTRAINT fk_transformation_input_transformation FOREIGN KEY (transformation_id) REFERENCES public.lot_transformation(transformation_id) ON DELETE RESTRICT;


--
-- TOC entry 3348 (class 2606 OID 16494)
-- Name: lot_transformation_input fk_transformation_input_uom; Type: FK CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.lot_transformation_input
    ADD CONSTRAINT fk_transformation_input_uom FOREIGN KEY (uom_id) REFERENCES public.uom(uom_id) ON DELETE RESTRICT;


--
-- TOC entry 3349 (class 2606 OID 16509)
-- Name: lot_transformation_output fk_transformation_output_lot; Type: FK CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.lot_transformation_output
    ADD CONSTRAINT fk_transformation_output_lot FOREIGN KEY (ingredient_lot_id) REFERENCES public.ingredient_lot(ingredient_lot_id) ON DELETE RESTRICT;


--
-- TOC entry 3350 (class 2606 OID 16504)
-- Name: lot_transformation_output fk_transformation_output_transformation; Type: FK CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.lot_transformation_output
    ADD CONSTRAINT fk_transformation_output_transformation FOREIGN KEY (transformation_id) REFERENCES public.lot_transformation(transformation_id) ON DELETE RESTRICT;


--
-- TOC entry 3351 (class 2606 OID 16514)
-- Name: lot_transformation_output fk_transformation_output_uom; Type: FK CONSTRAINT; Schema: public; Owner: project_user
--

ALTER TABLE ONLY public.lot_transformation_output
    ADD CONSTRAINT fk_transformation_output_uom FOREIGN KEY (uom_id) REFERENCES public.uom(uom_id) ON DELETE RESTRICT;



-- Controlled values and date integrity.
ALTER TABLE public.supplier ALTER COLUMN status SET NOT NULL;
ALTER TABLE public.supplier ADD CONSTRAINT chk_supplier_status CHECK (status IN ('ACTIVE','INACTIVE'));
ALTER TABLE public.ingredient_lot ALTER COLUMN status SET NOT NULL;
ALTER TABLE public.ingredient_lot
    ADD CONSTRAINT chk_ingredient_lot_status CHECK (status IN ('AVAILABLE','QUARANTINED','TRANSFORMED','CONSUMED','EXPIRED')),
    ADD CONSTRAINT chk_ingredient_lot_dates CHECK (expiry_date IS NULL OR manufacture_date IS NULL OR expiry_date >= manufacture_date);
ALTER TABLE public.ingredient_allergen ALTER COLUMN source_type SET NOT NULL;
ALTER TABLE public.ingredient_allergen ADD CONSTRAINT chk_ingredient_allergen_source CHECK (source_type IN ('CONTAINS','MAY_CONTAIN','DERIVED_FROM'));
ALTER TABLE public.lot_transformation ALTER COLUMN status SET NOT NULL;
ALTER TABLE public.lot_transformation
    ADD CONSTRAINT chk_transformation_type CHECK (transformation_type IN ('SPLIT','MERGE','REPACK')),
    ADD CONSTRAINT chk_transformation_status CHECK (status IN ('PLANNED','IN_PROGRESS','COMPLETED','CANCELLED'));

-- A lot's recorded UOM must use the same dimension as its ingredient's base UOM.
CREATE FUNCTION public.check_ingredient_lot_uom() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE base_dimension text; lot_dimension text;
BEGIN
    SELECT bu.dimension, lu.dimension INTO base_dimension, lot_dimension
    FROM public.ingredient i
    JOIN public.uom bu ON bu.uom_id = i.base_uom_id
    JOIN public.uom lu ON lu.uom_id = NEW.uom_id
    WHERE i.ingredient_id = NEW.ingredient_id;
    IF base_dimension IS NULL OR lot_dimension IS NULL OR base_dimension <> lot_dimension THEN
        RAISE EXCEPTION 'Lot UOM dimension must match ingredient base UOM dimension';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_ingredient_lot_uom
BEFORE INSERT OR UPDATE OF ingredient_id, uom_id ON public.ingredient_lot
FOR EACH ROW EXECUTE FUNCTION public.check_ingredient_lot_uom();

-- Completed transformations must be internally consistent. For simple auditable
-- balance checks, all rows in one transformation use the same UOM; convert before entry.
CREATE FUNCTION public.validate_lot_transformation(p_transformation_id integer) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
    v_status text;
    v_input_count integer;
    v_output_count integer;
    v_input_qty numeric(14,3);
    v_output_qty numeric(14,3);
    v_ingredient_count integer;
    v_uom_count integer;
    v_cycle boolean;
BEGIN
    SELECT status INTO v_status FROM public.lot_transformation WHERE transformation_id = p_transformation_id;
    IF NOT FOUND OR v_status <> 'COMPLETED' THEN RETURN; END IF;
    SELECT count(*), COALESCE(sum(ti.input_quantity),0), count(DISTINCT il.ingredient_id), count(DISTINCT ti.uom_id)
      INTO v_input_count, v_input_qty, v_ingredient_count, v_uom_count
      FROM public.lot_transformation_input ti
      JOIN public.ingredient_lot il ON il.ingredient_lot_id = ti.ingredient_lot_id
     WHERE ti.transformation_id = p_transformation_id;
    SELECT count(*), COALESCE(sum(to1.output_quantity),0), count(DISTINCT il.ingredient_id), count(DISTINCT to1.uom_id)
      INTO v_output_count, v_output_qty, v_ingredient_count, v_uom_count
      FROM public.lot_transformation_output to1
      JOIN public.ingredient_lot il ON il.ingredient_lot_id = to1.ingredient_lot_id
     WHERE to1.transformation_id = p_transformation_id;
    IF v_input_count = 0 OR v_output_count = 0 THEN
        RAISE EXCEPTION 'Completed transformation % requires input and output lots', p_transformation_id;
    END IF;
    IF v_input_count > 0 AND v_output_count > 0 THEN
        IF (SELECT count(DISTINCT il.ingredient_id) FROM (
                SELECT ingredient_lot_id FROM public.lot_transformation_input WHERE transformation_id = p_transformation_id
                UNION ALL
                SELECT ingredient_lot_id FROM public.lot_transformation_output WHERE transformation_id = p_transformation_id
             ) x JOIN public.ingredient_lot il USING (ingredient_lot_id)) <> 1 THEN
            RAISE EXCEPTION 'Transformation % must use one compatible ingredient', p_transformation_id;
        END IF;
        IF (SELECT count(DISTINCT uom_id) FROM (
                SELECT uom_id FROM public.lot_transformation_input WHERE transformation_id = p_transformation_id
                UNION ALL
                SELECT uom_id FROM public.lot_transformation_output WHERE transformation_id = p_transformation_id
             ) x) <> 1 THEN
            RAISE EXCEPTION 'Transformation % must use one consistent UOM; convert quantities before entry', p_transformation_id;
        END IF;
        IF v_output_qty > v_input_qty THEN
            RAISE EXCEPTION 'Transformation % outputs exceed inputs', p_transformation_id;
        END IF;
    END IF;
    WITH RECURSIVE downstream(lot_id) AS (
        SELECT o.ingredient_lot_id
          FROM public.lot_transformation_input i
          JOIN public.lot_transformation_output o USING (transformation_id)
         WHERE i.transformation_id = p_transformation_id
        UNION
        SELECT o.ingredient_lot_id
          FROM downstream d
          JOIN public.lot_transformation_input i ON i.ingredient_lot_id = d.lot_id
          JOIN public.lot_transformation_output o USING (transformation_id)
    )
    SELECT EXISTS (
        SELECT 1 FROM downstream d
        JOIN public.lot_transformation_input i ON i.transformation_id = p_transformation_id AND i.ingredient_lot_id = d.lot_id
    ) INTO v_cycle;
    IF v_cycle THEN RAISE EXCEPTION 'Transformation % creates circular lot lineage', p_transformation_id; END IF;
END;
$$;
CREATE FUNCTION public.validate_lot_transformation_trigger() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE tid integer;
BEGIN
    IF TG_TABLE_NAME = 'lot_transformation' THEN
        tid := COALESCE(NEW.transformation_id, OLD.transformation_id);
    ELSE
        tid := COALESCE(NEW.transformation_id, OLD.transformation_id);
    END IF;
    PERFORM public.validate_lot_transformation(tid);
    RETURN NULL;
END;
$$;
CREATE CONSTRAINT TRIGGER trg_validate_transformation_header
AFTER INSERT OR UPDATE OR DELETE ON public.lot_transformation
DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.validate_lot_transformation_trigger();
CREATE CONSTRAINT TRIGGER trg_validate_transformation_input
AFTER INSERT OR UPDATE OR DELETE ON public.lot_transformation_input
DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.validate_lot_transformation_trigger();
CREATE CONSTRAINT TRIGGER trg_validate_transformation_output
AFTER INSERT OR UPDATE OR DELETE ON public.lot_transformation_output
DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.validate_lot_transformation_trigger();

-- Validate existing completed sample transformations at import time as well.
DO $$ DECLARE r record; BEGIN
    FOR r IN SELECT transformation_id FROM public.lot_transformation WHERE status = 'COMPLETED' LOOP
        PERFORM public.validate_lot_transformation(r.transformation_id);
    END LOOP;
END $$;


-- Member 1 query examples for the handoff. Replace the demo lot_id with a parameter.
-- Q1: Trace upstream source lots and downstream lots across split/merge/repack events.
WITH RECURSIVE
upstream(lot_id) AS (
    SELECT 1::integer
    UNION
    SELECT i.ingredient_lot_id
      FROM upstream u
      JOIN public.lot_transformation_output o ON o.ingredient_lot_id = u.lot_id
      JOIN public.lot_transformation_input i USING (transformation_id)
),
downstream(lot_id) AS (
    SELECT 1::integer
    UNION
    SELECT o.ingredient_lot_id
      FROM downstream d
      JOIN public.lot_transformation_input i ON i.ingredient_lot_id = d.lot_id
      JOIN public.lot_transformation_output o USING (transformation_id)
)
SELECT DISTINCT il.ingredient_lot_id, il.lot_code, trace.direction
FROM (
    SELECT lot_id, 'START'::text AS direction FROM upstream WHERE lot_id = 1
    UNION ALL SELECT lot_id, 'UPSTREAM' FROM upstream WHERE lot_id <> 1
    UNION ALL SELECT lot_id, 'DOWNSTREAM' FROM downstream WHERE lot_id <> 1
) trace
JOIN public.ingredient_lot il ON il.ingredient_lot_id = trace.lot_id
ORDER BY trace.direction, il.ingredient_lot_id;

-- Q2: Lots approaching expiry; set the interval to the team's chosen horizon.
SELECT il.ingredient_lot_id, i.ingredient_name, s.supplier_name, il.lot_code,
       il.expiry_date, il.received_quantity, u.code AS uom
FROM public.ingredient_lot il
JOIN public.ingredient i USING (ingredient_id)
LEFT JOIN public.supplier s USING (supplier_id)
JOIN public.uom u ON u.uom_id = il.uom_id
WHERE il.status = 'AVAILABLE'
  AND il.expiry_date BETWEEN CURRENT_DATE AND CURRENT_DATE + INTERVAL '30 days'
ORDER BY il.expiry_date, i.ingredient_name;

-- Q3: Allergens recorded against each ingredient.
SELECT i.ingredient_id, i.ingredient_name, a.allergen_name, ia.source_type, ia.verified_at
FROM public.ingredient_allergen ia
JOIN public.ingredient i USING (ingredient_id)
JOIN public.allergen a USING (allergen_id)
ORDER BY i.ingredient_name, a.allergen_name;

-- Completed on 2026-12-17 18:04:37

--
-- PostgreSQL database dump complete
--


