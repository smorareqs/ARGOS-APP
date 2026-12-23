# Generar la app para Play Store

Lo que toca hacer en la computadora. La clave de firma y sus contraseñas **nunca** van al
repositorio: `android/key.properties` y los `.jks` están en `.gitignore`.

## 1. Lo que ya está configurado

* `applicationId`: `com.themis.argos.argos_app`. No se puede cambiar después de la primera subida.
* `targetSdk` 36 (Android 16), que Play exige desde el 31 de agosto de 2026. Lo trae Flutter 3.35.7.
* En release la app usa el backend de producción (`AppConfig.productionApiUrl`).
* `flutter build appbundle` falla si falta la clave de subida, porque Play rechaza un `.aab`
  firmado con la de debug. `flutter run --release` sí funciona sin ella.

## 2. Clave de subida (una sola vez)

```powershell
mkdir C:\Users\Chris\argos-firma
& "C:\Users\Chris\dev\jdk\bin\keytool.exe" -genkeypair -v -keystore C:\Users\Chris\argos-firma\argos-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias argos
```

Luego crea `android/key.properties` (las barras de la ruta van así: `/`):

```properties
storePassword=TU_CONTRASEÑA
keyPassword=TU_CONTRASEÑA
keyAlias=argos
storeFile=C:/Users/Chris/argos-firma/argos-upload.jks
```

Guarda una copia del `.jks` y de la contraseña fuera de la computadora. Si se pierde, el dueño de
la cuenta puede pedir a Google que cambie la clave de subida.

## 3. Generar el .aab

```powershell
git pull
flutter pub get
flutter build appbundle --release
```

Queda en `build\app\outputs\bundle\release\app-release.aab`.

## 4. Versiones nuevas

Antes de cada subida aumenta el número después del `+` en `version:` de `pubspec.yaml`
(`1.0.0+1` → `1.0.1+2`). Play no acepta un número ya usado.

## 5. Seguridad de los datos: lector del DPI

En el formulario "Seguridad de los datos" hay que contar también lo que recoge ML Kit, que lee el DPI
dentro del teléfono: información del dispositivo y de la app, identificadores del dispositivo, y datos
de rendimiento, uso y errores, para diagnóstico. Van cifrados y no se comparten con terceros. La lista
de Google no incluye la foto ni el texto leído:
[ML Kit: divulgación de datos](https://developers.google.com/ml-kit/android-data-disclosure).

Aparte, ARGOS sí guarda en su servidor el nombre, el número y las fotos del documento del huésped, y
eso también se declara.
