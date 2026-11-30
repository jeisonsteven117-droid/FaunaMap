# FaunaMap

Aplicación móvil de ciencia ciudadana con arquitectura **Offline-First** desarrollada en **Flutter** y **SQLite** para el monitoreo participativo y la conservación de la biodiversidad urbana y periurbana en **Bucaramanga y Santander**.

> **Proyecto Final de Aula** — Aplicaciones Móviles (Grupo E192 · Semestre 2026B)  
> **Institución:** Unidades Tecnológicas de Santander (UTS) — Tecnología en Desarrollo de Sistemas Informáticos  
> **Docente:** William Ernesto Ardila Gómez

## Pilares del Proyecto

- **Operación en campo sin conexión (Offline-First):** Base de datos relacional local en SQLite (`sqflite`, versión 6 con migraciones incrementales) y cola explícita `sync_status`.
- **Conservación con privacidad GPS:** Ocultamiento o generalización automática de coordenadas (`PrivacyHelper`) según el estado de conservación de la especie, el rol del usuario (*Ciudadano* vs. *Experto*) y si el registro corresponde a un nido o madriguera.
- **Identificación con rigor biológico e IA híbrida:** Catálogo local offline con 18 taxones representativos de Santander (soportando rangos superiores: orden, familia y género) complementado con preanálisis visual opcional mediante **Google Gemini API**.
- **Validación científica, alertas y exportación:** Panel de revisión con justificación obligatoria, hilos de comentarios, reportes de alerta ambiental orientados a la **CDMB** y exportación en **CSV (Darwin Core / SiB Colombia)** y **JSON**.

## Estructura del Proyecto

```text
lib/
├── core/
│   ├── constants/        # Paleta Material 3 (AppColors) y textos base
│   └── utils/            # Reglas de privacidad GPS (PrivacyHelper)
├── data/
│   ├── local/            # DatabaseHelper (SQLite v6), ExportService y 7 DAOs
│   └── remote/           # IaService (asistente offline + Google Gemini API)
├── features/             # Feed, Mapa, Captura, Validación, Alertas y Perfil
├── models/               # 7 modelos Dart con serialización toMap/fromMap
├── shared/widgets/       # Sheets reutilizables y badges de estado
└── main.dart             # HomeShell con navegación dinámica por rol
```

## Requisitos y Ejecución

- Flutter SDK `>= 3.41.0` / Dart `^3.11.0`
- Dispositivo Android físico o emulador (requerido para `sqflite`, `geolocator` e `image_picker`)

```bash
flutter pub get
flutter run
```

Para generar el APK de prueba:

```bash
flutter build apk --release
```
