# Carga de historia de Wellhub

Desde la raíz del proyecto, ejecutar como administrador en PostgreSQL 17. Crear una base vacía para la versión analítica del OLTP. El script crea las 16 tablas del Parcial 1, sus índices y la seguridad. Si ya existen las tablas, la transacción falla sin reemplazarlas. La semilla original del Parcial 1 es una carga alternativa.

~~~bash
createdb -U postgres wellhub
psql -X -U postgres -d wellhub -f 01-oltp/generador/01_carga_inicial.sql
psql -X -U postgres -d wellhub -v ON_ERROR_STOP=1 -f 01-oltp/sql/01_revision_3fn.sql -f 01-oltp/sql/03_calidad.sql
psql -X -U postgres -d wellhub -f 01-oltp/sql/04_roles_oltp.sql
~~~

Asignar al login etl_pentaho su contraseña local con la orden interactiva de psql `\password etl_pentaho`. Completar la primera carga de Pentaho antes de aplicar el cambio de diciembre.

~~~bash
psql -X -U postgres -d wellhub -f 01-oltp/sql/05_cambios_para_historico.sql
~~~

El generador distribuye los usuarios en cohortes de 150 por empresa, con 125 empleados y 25 familiares por cohorte. Seis empresas tienen una segunda identificación con guion. Los planes, los usuarios y suscripciones tienen identificadores derivados del tipo y número de registro. Los días reciben una cuota de visitas ponderada por crecimiento, mes y día de semana. La hora de cada visita se interpreta en la zona de la sede. Las cuotas y claves son deterministas.

El cambio de plan de 2 000 usuarios divide su suscripción en dos vigencias. Cada sede admite dos planes con tres tarifas consecutivas. Cada suscripción recibe un cobro por mes de vigencia. Para diciembre se crean nuevas clases, reservas, visitas y cobros. Se pausan las suscripciones de empresas o usuarios suspendidos. Un segundo intento de aplicar diciembre se rechaza dentro de la transacción.

En una copia de prueba, ejecutar desde la raíz los archivos `01-oltp/dev/validar_inicial.sql` y luego `01-oltp/dev/validar_historico.sql` con psql. La segunda prueba aplica el histórico y compara los precios y conteos.
