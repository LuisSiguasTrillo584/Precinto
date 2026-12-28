# Precinto

Boletas de servicio para medidores de luz: el técnico la hace una sola vez, el cliente firma y recibe un resumen claro, y la oficina exporta el Excel del día.

![Resumen que recibe el cliente](docs/capturas/app_real_hoja_cliente.png)

## Por qué lo hice

Trabajé en campo dando mantenimiento a medidores de luz. En cada casa tenía que quitarme tres guantes de seguridad para llenar la boleta a mano. Después, en la oficina, alguien volvía a escribir lo mismo en Excel.

Hice Precinto para no cargar con tantas boletas, escribirlas en menos tiempo y aumentar la producción: con menos papeleo, se puede dar mantenimiento a más clientes.

La boleta se hace una sola vez. El técnico marca lo que hizo, el cliente ve qué cambió en su medidor y firma, y la oficina recibe todo listo.

## Dos trabajos, dos modos

### En campo

| Mis órdenes | Lo que se hizo | Materiales | Firma del cliente |
|---|---|---|---|
| ![Órdenes del día](docs/capturas/campo_1_ordenes_celular.png) | ![Trabajo realizado](docs/capturas/campo_4_trabajo_celular.png) | ![Materiales](docs/capturas/campo_5_materiales_celular.png) | ![Firma](docs/capturas/campo_6_firma_celular.png) |

- La boleta va en cinco pasos con botones grandes. Si no se pudo trabajar, son tres.
- El distrito y los trabajos de siempre se fijan con un candado.
- Cada actividad agrega sus materiales; se cambian, se quitan o se crean nuevos.
- Si la app se cierra a la mitad, la boleta sigue donde quedó.
- En **Mi trabajo** se edita o elimina lo que aún no se entregó. Después, el técnico avisa a la oficina.

### En oficina

![Lote del día](docs/capturas/app_real_oficina_1_lote.png)

- **Digitar**: las boletas en papel, escaneadas, con el dato que se escribe iluminado en la imagen.
- Cada boleta queda como **Mantenimiento ORM** (se cambió el medidor), **Deficiencias** (no se cambió) o **no efectiva**, con su motivo.
- Lo que se encuentra, como corriente en la tapa, queda **por reportar** y el cliente recibe el aviso en su hoja.
- **Datos de oficina**: personal técnico, materiales, baremos y precios (se cargan desde Excel, con su factor K).
- **Producción**: cuánto suma el lote, por técnico, y si lo cobrado cuadra con los materiales usados.
- **Lote del día**: lo digitado y lo que entregó campo, con lo que falta revisar. Exporta a Excel.
- Si la oficina corrige una boleta firmada, la firma deja de mostrarse: el cliente no firmó ese cambio.

![Digitar una boleta en papel](docs/capturas/app_real_digitar.png)

![Producción del lote](docs/capturas/7_produccion.png)

El Excel sale con las hojas de mano de obra, materiales, boletas, producción y resumen. Los montos solo se ven en oficina.

## Pruébalo con el día de ejemplo

**Opciones → Ver con datos de ejemplo** abre una jornada inventada, en una carpeta aparte de los datos reales:

| Caso | Qué muestra |
|---|---|
| Av. Los Pinos 312 | Orden pendiente: hacerla completa, con firma |
| Av. Universitaria 2010 | Orden pendiente trifásica |
| Av. Tupac Amaru 1540 | Cambio trifásico ya entregado |
| Psje. El Sol 14 | No efectiva: la reja estaba soldada |
| Calle Siete 402 | El medidor no es el de la orden: queda por revisar |
| 3 boletas escaneadas | Para digitar en oficina |

## Datos

Funciona sin internet y no envía nada. Todo queda en la computadora, sin cifrar: conviene usarla en un equipo con contraseña. Los datos, códigos y precios incluidos son inventados.

## Desarrollo

Flutter para Windows.

```
flutter pub get
flutter run -d windows
flutter test
flutter test integration_test/jornada_campo_test.dart -d windows
flutter test integration_test/digitacion_completa_test.dart -d windows
```

Al compilar se descarga PDFium, que dibuja los PDF.

© 2026 Luis Enrique Siguas Trillo. Todos los derechos reservados.
