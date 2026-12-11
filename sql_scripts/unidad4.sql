-- Conexion A
begin;

update talleres.talleres talleres
set cupo_maximo = 35
where id=1;

commit;
select * from talleres.talleres where id=1;

begin;
update talleres.talleres talleres
set cupo_maximo = 30
where id=1;
rollback;

drop table talleres.Taller_bd;
create table talleres.Taller_bd(
No_Lista INTEGER generated always as identity primary key
 constraint chk_Lista check(No_Lista<=3),
nombre VARCHAR(60) not null,
cupo INTEGER generated always as identity
 constraint chk_cupo check(cupo<=3)
);

insert into talleres.Taller_bd(nombre)
values
('Carlos Ponce'),
('Juanolo Perez');

select * from talleres.Taller_bd;

begin;
select * from talleres.Taller_bd;
insert into talleres.Taller_bd(nombre)
VALUES('Mario Bros');
commit;

select * from talleres.taller_bd;

delete from talleres.Taller_bd where no_lista=3;

------------------------------------------------
select * from talleres.talleres where id=1;
begin;
update talleres.talleres
set cupo_maximo=35 where id=1;
select * from talleres.talleres where id=1;
commit;

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;

update talleres.talleres
set cupo_maximo=35 where id=1;
select * from talleres.talleres where id=1;

COMMIT;

-----------------------------------------------

BEGIN;

SELECT cupo_maximo
FROM talleres.talleres
WHERE id = 1
FOR UPDATE;

update talleres.talleres
set cupo_maximo=25
where id=1;

commit;

-- Conexion B
begin;

update laboratorio.producto
set stock=stock-2
where id_producto=1;

select stock
from laboratorio.producto
where id_producto=1;

rollback;
------------------------------------
begin;
select * from talleres.Taller_bd;
	insert into talleres.Taller_bd(nombre)
	VALUES('Luigi Bros');
commit;
---------------------
begin;
update talleres.talleres
set cupo_maximo=45 where id=1;
select * from talleres.talleres where id=1;
commit;

--------------------------
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;

update talleres.talleres
set cupo_maximo=45 where id=1;
select * from talleres.talleres where id=1;

COMMIT;
----------------------------------
BEGIN;

SELECT cupo_maximo
FROM talleres.talleres
WHERE id = 1
FOR UPDATE;

update talleres.talleres
set cupo_maximo=45
where id=1;

commit;