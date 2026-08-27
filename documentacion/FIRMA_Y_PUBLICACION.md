# Firma de release y publicación de ClassControl

La APK ya compila en modo release con R8 (ofuscación + reducción).
Por ahora se firma con la llave de *debug*; para publicar en Play
Store sigue estos pasos **una sola vez**.

## 1. Crear tu llave de firma

```powershell
cd C:\Proyectos\Flutter\android
& "C:\Proyectos\Flutter\flutter\bin\cache\artifacts\java\openjdk-64\bin\keytool.exe" `
  -genkey -v -keystore classcontrol-release.jks `
  -keyalg RSA -keysize 2048 -validity 10000 -alias classcontrol
```

Guarda la contraseña que elijas: si la pierdes, no podrás actualizar
la app nunca más.

## 2. Crear `android/key.properties`

```properties
storePassword=TU_CONTRASEÑA
keyPassword=TU_CONTRASEÑA
keyAlias=classcontrol
storeFile=../classcontrol-release.jks
```

El archivo `build.gradle` ya está preparado: si `key.properties`
existe, usa esa llave; si no, usa la de debug.

> Importante: añade `key.properties` y `*.jks` al `.gitignore`.

## 3. Generar los artefactos

```powershell
# Para instalar directo en celulares (APK):
flutter build apk --release

# Para publicar en Google Play (AAB, obligatorio):
flutter build appbundle --release
```

Salidas:
- `build\app\outputs\flutter-apk\app-release.apk`
- `build\app\outputs\bundle\release\app-release.aab`

## 4. Publicar

- **Google Play:** sube el `.aab` desde Play Console.
- **Distribución directa:** comparte la `.apk` (activando "orígenes
  desconocidos" en el celular).

## Notas técnicas ya configuradas

| Configuración | Dónde |
|---|---|
| R8 + shrinkResources | `android/app/build.gradle` |
| Reglas ProGuard (Play Core) | `android/app/proguard-rules.pro` |
| Desugaring (notificaciones) | `android/app/build.gradle` |
| Icono adaptativo | `pubspec.yaml` → flutter_launcher_icons |
| Splash nativo Android 12+ | `pubspec.yaml` → flutter_native_splash |
| Gradle 8.14 / AGP 8.11.1 / Kotlin 2.2.20 | `gradle-wrapper.properties` y `settings.gradle` |

Pendiente futuro: subir Gradle a ≥9.1 cuando Flutter lo exija
(actualmente solo es advertencia).
