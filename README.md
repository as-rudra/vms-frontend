# VMS Frontend (`vms-frontend`)

Responsive, desktop-first Flutter Web admin application for the **Vehicle Management System (VMS)**, integrated with the standalone Spring Boot REST API (`vms-backend`).

> **Architecture Note:** This repository contains **only** the Flutter Web frontend. The Java Spring Boot backend (`vms-backend`) is maintained as a separate project.

## Project Structure

```text
lib/
├── main.dart                     # App entry point, repository wiring, and async state coordinator
├── api/
│   ├── api_client.dart           # Reusable HTTP JSON client, timeout handling, and ApiErrorResponse parsing
│   ├── api_exception.dart        # Typed ApiException & FieldValidationError matching backend error contract
│   └── vehicle_api_service.dart  # Exact /api/v1/vehicles REST API client (list, get, create, update, delete)
├── config/
│   └── api_config.dart           # Environment-configurable API base URL (development & production)
├── data/
│   └── vehicle_repository.dart   # Repository abstraction decoupling UI widgets from raw HTTP code
├── models/
│   ├── paged_response.dart       # Generic PagedResponse<T> matching backend pagination contract
│   ├── vehicle.dart              # Vehicle domain model matching VehicleResponse + status/type helpers
│   └── vehicle_request.dart      # CreateVehicleRequest / UpdateVehicleRequest payload (6 backend fields)
├── navigation/
│   └── app_route.dart            # Top-level navigation destinations
├── screens/
│   ├── login_screen.dart         # Admin portal login screen
│   ├── vehicle_list_screen.dart  # Fleet dashboard, KPI cards, filters, pagination, and live data table
│   └── vehicle_form_screen.dart  # Register / Edit vehicle screen with inline server validation errors
├── theme/
│   └── app_theme.dart            # Centralized Material 3 theme & design tokens
└── widgets/
    ├── app_shell.dart            # Responsive desktop sidebar + mobile drawer shell
    ├── status_badge.dart         # Reusable vehicle status pill badge
    └── summary_stat_card.dart    # Reusable colored fleet metric summary card
```

## Backend API Contract (`/api/v1/vehicles`)

This frontend matches `vms-backend` (`VehicleController`) directly:

- `GET /api/v1/vehicles?page={page}&size={size}&sort={sort}` — Paginated list (`PagedResponse<VehicleResponse>`)
- `GET /api/v1/vehicles/{id}` — Fetch vehicle by ID
- `GET /api/v1/vehicles/by-number/{vehicleNumber}` — Fetch vehicle by normalized vehicle number
- `POST /api/v1/vehicles` — Create vehicle (`CreateVehicleRequest` -> `201 Created`)
- `PUT /api/v1/vehicles/{id}` — Update vehicle (`UpdateVehicleRequest` -> `200 OK`)
- `DELETE /api/v1/vehicles/{id}` — Delete vehicle (`204 No Content`)

Vehicle payload fields: `vehicleNumber`, `company`, `type`, `brand`, `model`, `status`.

## Configuring the API Base URL

`ApiConfig.fromEnvironment()` reads compile-time `--dart-define` flags:

### Development (default: `http://localhost:8080`)
```bash
flutter run -d chrome
```

With a custom local backend port:
```bash
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8081
```

### Production Build
Explicit API domain:
```bash
flutter build web --dart-define=APP_ENV=prod --dart-define=API_BASE_URL=https://api.example.com
```

Same-origin reverse proxy (defaults to the browser's current origin when `APP_ENV=prod` and `API_BASE_URL` is omitted):
```bash
flutter build web --dart-define=APP_ENV=prod
```

## Verification Commands

```bash
flutter pub get
flutter analyze
flutter test
flutter build web
```
