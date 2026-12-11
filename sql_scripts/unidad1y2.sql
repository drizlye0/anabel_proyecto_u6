create schema talleres;

create table talleres.talleres(
id INTEGER generated always as identity primary key,
nombre VARCHAR(60) not null,
cupo_maximo INTEGER not null 
	constraint chk_cupo check(cupo_maximo>0)
);

alter table talleres.talleres
add constraint uq_talleres_nombre unique(nombre);

create table talleres.participantes(
id INTEGER generated always as identity primary key,
nombre VARCHAR(60) not null,
matricula VARCHAR(20) not null
);

create table talleres.inscripciones(
id INTEGER generated always as identity primary key,
taller_id INTEGER references talleres.talleres(id) not null,
participante_id INTEGER references talleres.participantes(id) not null,
fecha_inscripcion VARCHAR(30) not null,
estado VARCHAR(20) not null default 'activo'
);

create table talleres.historial(
id INTEGER generated always as identity primary key,
inscripciones_id INTEGER references talleres.inscripciones(id) not null,
operacion VARCHAR(30) not null,
fecha VARCHAR(20) not null default CURRENT_DATE,
estado_anterior VARCHAR(25) not null,
estado_nuevo VARCHAR(25) not null
);
drop table talleres.historial;

insert into talleres.talleres(nombre, cupo_maximo) VALUES
('Taller de base de datos', 30),
('Taller de desarrollo de software', 40),
('Taller de electronica', 25),
('Taller de ciberseguridad', 35),
('Taller de gastronomia', 45);
insert into talleres.talleres(nombre, cupo_maximo)
VALUES('Taller de Gastronomía', 30);
update talleres.talleres
set cupo_maximo=35 where id=6;
delete from talleres.talleres 
where id=6;
select * from talleres.talleres;

insert into talleres.participantes(nombre, matricula)
values
('Carlos Ponce', '24512410'),
('Daniel Rodriguez', '20391831'),
('Mariana Martinez', '31941284'),
('Alexander Rodriguez', '19483129'),
('Jose Guadalupe', '31941284');
select * from talleres.participantes;

insert into talleres.inscripciones(taller_id, participante_id, fecha_inscripcion, estado)
values
(1,1, '25/08/2026', 'activo'),
(2,2, '26/08/2026', 'activo'),
(3,3, '23/08/2026', 'finalizado'),
(4,4, '1/09/2026', 'activo'),
(5,5, '28/08/2026', 'finalizado');
#Activo y Cancelacion
select * from talleres.inscripciones;

insert into talleres.historial(inscripciones_id, operacion, estado_anterior, estado_nuevo)
values
(1,'cancelacion', 'activo', 'finalizado'),
(2,'activacion', 'finalizado', 'activo'),
(3,'cancelacion', 'activo', 'finalizado'),
(4,'cancelacion', 'activo', 'finalizado'),
(5,'activacion', 'finalizado', 'activo'),
(5,'cancelacion', 'activo', 'finalizado');
select * from talleres.historial;