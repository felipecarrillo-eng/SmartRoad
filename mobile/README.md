# SmartRoad S.O.S móvil

Aplicación Flutter para conductores y administradores. El conductor analiza el rostro con la cámara del teléfono y sincroniza los eventos con la API; el administrador consulta la flota, el historial y atiende alertas.

## Ejecutar y compilar

Desde esta carpeta, configura la URL base pública de la API. Debe ser el origen HTTPS de Railway, sin añadir `/api`:

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=https://<dominio-publico-de-la-api>
flutter build apk --release --dart-define=API_BASE_URL=https://<dominio-publico-de-la-api>
```

La URL también puede definirse desde la configuración de lanzamiento de Flutter. Si no se especifica, la app usa el valor local de desarrollo configurado en `lib/services/api.dart`.

## Funciones

- Inicio de sesión para administrador y conductor; las pantallas y el acceso al historial dependen del rol.
- El conductor procesa la cámara frontal en el dispositivo usando ML Kit, registra cambios de riesgo y activa sonido/vibración mientras la app está abierta.
- El administrador ve vehículos y alertas activas, con actualización periódica y acción para confirmar alertas.
- Los eventos del conductor y el SOS se asocian con el vehículo asignado cuando existe. La ubicación corresponde al último dato disponible del vehículo.

El monitoreo por cámara y las alarmas requieren que la app permanezca abierta. La operación en segundo plano y las notificaciones push no están incluidas.
