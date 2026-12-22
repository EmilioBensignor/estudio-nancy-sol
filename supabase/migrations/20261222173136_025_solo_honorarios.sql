-- Obra que solo lleva honorarios del estudio: montos netos, sin rubro, proveedor ni porcentaje.
alter table obras
  add column if not exists solo_honorarios boolean not null default false;
