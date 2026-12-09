-- sql/20_modelo.sql: modelo de F2, creado como SYSDBA dentro de IAPDB.
-- Los objetos pertenecen a BRISA_OWNER y cada tipo de segmento va a su tablespace.
WHENEVER SQLERROR EXIT FAILURE
SET SERVEROUTPUT ON FEEDBACK OFF
ALTER SESSION SET CONTAINER = IAPDB;
ALTER SESSION SET CURRENT_SCHEMA = BRISA_OWNER;

CREATE TABLE productos (
  producto_id   NUMBER(10) CONSTRAINT pk_productos PRIMARY KEY USING INDEX TABLESPACE brisa_idx,
  nombre        VARCHAR2(200 CHAR) NOT NULL,
  descripcion   VARCHAR2(1000 CHAR) NOT NULL,
  categoria     VARCHAR2(60 CHAR) NOT NULL,
  color         VARCHAR2(40 CHAR) NOT NULL,
  precio        NUMBER(10,2) NOT NULL,
  texto_busqueda VARCHAR2(1250 CHAR) NOT NULL,
  CONSTRAINT ck_productos_precio CHECK (precio > 0)
) TABLESPACE brisa_datos;

CREATE TABLE tallas_stock (
  producto_id NUMBER(10) NOT NULL,
  talla       VARCHAR2(10 CHAR) NOT NULL,
  stock       NUMBER(5) NOT NULL,
  CONSTRAINT pk_tallas_stock PRIMARY KEY (producto_id, talla) USING INDEX TABLESPACE brisa_idx,
  CONSTRAINT fk_stock_producto FOREIGN KEY (producto_id) REFERENCES productos(producto_id),
  CONSTRAINT ck_stock_nonnegative CHECK (stock >= 0)
) TABLESPACE brisa_datos;

CREATE TABLE sinonimos (
  termino       VARCHAR2(80 CHAR) CONSTRAINT pk_sinonimos PRIMARY KEY USING INDEX TABLESPACE brisa_idx,
  equivalencias VARCHAR2(500 CHAR) NOT NULL
) TABLESPACE brisa_datos;

CREATE TABLE clientes (
  cliente_id NUMBER(10) CONSTRAINT pk_clientes PRIMARY KEY USING INDEX TABLESPACE brisa_idx,
  nombre     VARCHAR2(100 CHAR) NOT NULL,
  email      VARCHAR2(160 CHAR) NOT NULL
) TABLESPACE brisa_datos;

CREATE TABLE historial_busquedas (
  busqueda_id       NUMBER(18) CONSTRAINT pk_historial PRIMARY KEY USING INDEX TABLESPACE brisa_idx,
  cliente_id        NUMBER(10) NOT NULL,
  fecha_busqueda    DATE NOT NULL,
  texto_busqueda    VARCHAR2(500 CHAR) NOT NULL,
  talla             VARCHAR2(10 CHAR),
  resultados        NUMBER(3) NOT NULL,
  sin_resultados    CHAR(1) NOT NULL,
  CONSTRAINT fk_historial_cliente FOREIGN KEY (cliente_id) REFERENCES clientes(cliente_id),
  CONSTRAINT ck_historial_resultados CHECK (resultados BETWEEN 0 AND 10),
  CONSTRAINT ck_historial_sin_resultados CHECK (sin_resultados IN ('S','N'))
) TABLESPACE brisa_datos;

CREATE TABLE productos_vec (
  producto_id NUMBER(10) CONSTRAINT pk_productos_vec PRIMARY KEY USING INDEX TABLESPACE brisa_idx,
  embedding   VECTOR(384, FLOAT32),
  CONSTRAINT fk_vec_producto FOREIGN KEY (producto_id) REFERENCES productos(producto_id)
) TABLESPACE brisa_ia;

CREATE TABLE preguntas_prueba (
  pregunta_id NUMBER(10) CONSTRAINT pk_preguntas PRIMARY KEY USING INDEX TABLESPACE brisa_idx,
  consulta    VARCHAR2(500 CHAR) NOT NULL,
  tipo        VARCHAR2(20 CHAR) NOT NULL,
  talla       VARCHAR2(10 CHAR),
  esperados   VARCHAR2(1000 CHAR) NOT NULL,
  CONSTRAINT ck_pregunta_tipo CHECK (tipo IN ('normal','errata','sinonimo','limite','trampa'))
) TABLESPACE brisa_datos;

CREATE TABLE preguntas_relevantes (
  pregunta_id NUMBER(10) NOT NULL,
  producto_id NUMBER(10) NOT NULL,
  relevancia  NUMBER(2) NOT NULL,
  CONSTRAINT pk_relevantes PRIMARY KEY (pregunta_id, producto_id) USING INDEX TABLESPACE brisa_idx,
  CONSTRAINT fk_rel_pregunta FOREIGN KEY (pregunta_id) REFERENCES preguntas_prueba(pregunta_id),
  CONSTRAINT fk_rel_producto FOREIGN KEY (producto_id) REFERENCES productos(producto_id),
  CONSTRAINT ck_relevancia CHECK (relevancia BETWEEN 1 AND 10)
) TABLESPACE brisa_datos;

CREATE INDEX ix_stock_talla ON tallas_stock(talla, stock, producto_id) TABLESPACE brisa_idx;
CREATE INDEX ix_stock_producto ON tallas_stock(producto_id, stock) TABLESPACE brisa_idx;
CREATE INDEX ix_historial_fecha ON historial_busquedas(fecha_busqueda) TABLESPACE brisa_idx;
CREATE INDEX ix_historial_sin_resultados ON historial_busquedas(sin_resultados, fecha_busqueda) TABLESPACE brisa_idx;
CREATE INDEX ix_preguntas_tipo ON preguntas_prueba(tipo) TABLESPACE brisa_idx;

PROMPT Modelo F2 creado en BRISA_OWNER
EXIT
