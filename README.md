<div align="center">

# SocialCode

**A production-grade, offline-first social media client built with Flutter**

 engineered for high-load media handling, zero-crash stability, and buttery-smooth UX.

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?style=flat-square&logo=dart&logoColor=white)](https://dart.dev/)
[![GetX](https://img.shields.io/badge/GetX-4.7-8B5CF6?style=flat-square)](https://pub.dev/packages/get)
[![Isar](https://img.shields.io/badge/Isar-3.1-2DD4BF?style=flat-square)](https://isar.dev/)
[![Dio](https://img.shields.io/badge/Dio-5.9-EF4444?style=flat-square)](https://pub.dev/packages/dio)
[![Laravel](https://img.shields.io/badge/Backend-Laravel-FF2D20?style=flat-square&logo=laravel&logoColor=white)](https://laravel.com/)

</div>

---

## Screenshots

<table>
  <tr>
    <td align="center"><b>Home Feed</b></td>
    <td align="center"><b>Reels</b></td>
    <td align="center"><b>Stories</b></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/home.jpg" width="220"/></td>
    <td><img src="docs/screenshots/reel.jpg" width="220"/></td>
    <td><img src="docs/screenshots/story.jpg" width="220"/></td>
  </tr>
  <tr>
    <td align="center"><b>Explorer</b></td>
    <td align="center"><b>Profile</b></td>
    <td align="center"><b>Comments</b></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/explorer.jpg" width="220"/></td>
    <td><img src="docs/screenshots/profile.jpg" width="220"/></td>
    <td><img src="docs/screenshots/comments.jpg" width="220"/></td>
  </tr>
</table>

---

## Architecture

```
+-------------------------------------------------------------+
|                     Flutter Client                          |
|                                                             |
|  +-----------+    +--------------+    +------------------+  |
|  |   Views   |--->|  Controllers |--->|     Services     |  |
|  | (GetView) |    |   (GetX)     |    |(FeedCache, Video)|  |
|  +-----------+    +------+-------+    +--------+---------+  |
|                          |                     |            |
|                 +--------v--------+   +--------v---------+  |
|                 |  Isar NoSQL DB  |   |  VideoService    |  |
|                 |  (Post, Reel,   |   |  (Ref-Counted    |  |
|                 |   User schemas) |   |   Controllers +  |  |
|                 |                 |   |   CacheManager)  |  |
|                 +-----------------+   +------------------+  |
|                          |                     |            |
|                 +--------v---------------------v---------+   |
|                 |            ApiService (Dio)            |   |
|                 |  +----------------------------------+ |   |
|                 |  |  InterceptorsWrapper             | |   |
|                 |  |  - Auto-attach Bearer token      | |   |
|                 |  |  - Environment-aware error log   | |   |
|                 |  |  - Timeout policies (30s)        | |   |
|                 |  +----------------------------------+ |   |
|                 +----------------+---------------------+   |
+----------------------------------+--------------------------+
                                   | HTTPS
                          +--------v--------+
                          |  Laravel API    |
                          |  (Sanctum Auth, |
                          |   MySQL,        |
                          |   Paginated     |
                          |   Endpoints)    |
                          +-----------------+
```

### Data Flow - Stale-While-Revalidate (SWR)

```
User opens feed
      |
      v
fetchPostsService(page: 1)     <-- Dart async* Stream generator
      |
      |--> yield 1: Isar cache  --> UI renders instantly (local data)
      |
      +--> yield 2: API response --> UI seamlessly swaps in fresh data
                |                    (flicker-free page replacement)
                +---> Isar.writeTxn()  --> Cache updated for next launch
```

> A `Stream<PaginatedResult<Post>>` allows the controller to complete `fetchPage` on the **first** emission (cache or API), then patch via `pagingController.value.copyWith(pages: ...)` on the second emission - preventing full-list rebuilds and eliminating flicker.

---

## Tech Stack

| Layer | Technology | Role |
|-------|-----------|------|
| **Framework** | Flutter 3.x / Dart 3.x | Cross-platform UI with `ScreenUtilInit` for responsive scaling |
| **State Management** | GetX 4.7 | `GetxController` lifecycle, `Obx` reactive UI, `Get.lazyPut` DI |
| **Networking** | Dio 5.9 | Interceptor-based auth, `_safeRequest` wrapper, `ApiException` mapping |
| **Local Persistence** | Isar 3.1 (NoSQL) | `@collection` schemas for `Post`, `Reel`, `User`; indexed unique IDs |
| **Secure Storage** | flutter_secure_storage | Token persistence via OS keychain |
| **Video Playback** | video_player | Managed through ref-counted `VideoService` + `CustomCacheManager` |
| **Image Caching** | cached_network_image + flutter_cache_manager | Separated `ImageCacheService` (200 objects, 7-day stale period) |
| **Pagination** | infinite_scroll_pagination 5.x | `PagingController<int, Post>` with SWR-aware `fetchPage` |
| **Logging** | logger + custom `AppLogger` | Environment-gated (`kDebugMode`), structured, Crashlytics-ready |
| **Backend** | Laravel (PHP), MySQL, Sanctum | Custom REST API with paginated endpoints |

---

## Engineering Highlights

### OOM Crash Prevention - The "Rule of 3"

On devices with <=3 GB RAM, media-heavy feeds caused `OutOfMemory` crashes. The solution: a three-layer defense system:

1. **Reference-Counted `VideoService`** - Centralized `GetxService` managing `VideoPlayerController` instances via reference counting. Controllers are disposed when count drops to zero.

2. **"Rule of 3" Enforcement** - On every scroll event, controllers outside the `[i-1, i, i+1]` window are forcibly disposed. At most 3 native video decoders alive at any time.

   ```dart
   void _enforceRuleOfThree(int currentIndex) {
     final keepRange = {currentIndex - 1, currentIndex, currentIndex + 1};
     final toRemove = _activeControllers.keys
         .where((i) => !keepRange.contains(i)).toList();
     for (final i in toRemove) {
       _activeControllers[i]?.disposeVideo();
       _activeControllers.remove(i);
     }
   }
   ```

3. **Nullable Controller Pattern** - After `disposeVideo()`, the internal `_controller` reference is set to `null`, preventing use-after-free crashes from async callbacks.

**Result:** Zero OOM crashes across 100+ scroll cycles on a Samsung A12 (3 GB RAM).

---

### Global Error Boundary

The entire app is wrapped in `runZonedGuarded` to intercept unhandled failures:

```dart
runZonedGuarded(() async {
  FlutterError.onError = (details) {
    AppLogger.error('Flutter UI Error', details.exception, details.stack);
  };
  ErrorWidget.builder = (details) => MyErrorWidget(details);
  runApp(const Main());
}, (error, stack) {
  AppLogger.error('Unhandled Async Error', error, stack);
});
```

| Error Source | Handler | Behavior |
|-------------|---------|----------|
| Widget `build()` throw | `FlutterError.onError` | Logs + renders `MyErrorWidget` |
| Unhandled async | `runZonedGuarded` | Logs via `AppLogger.error`, prevents isolate crash |
| Dio network error | `InterceptorsWrapper.onError` | Maps to `ApiException` with status code |
| Isar / cache error | `AppException` hierarchy | `NetworkException`, `ServerException`, `CacheException` |

---

## Features

### Authentication & Security
- Token-based auth via Laravel Sanctum
- Bearer token auto-injected via Dio `InterceptorsWrapper.onRequest`
- Tokens stored in OS keychain (`flutter_secure_storage`)
- API key validation on every request

### Feed & Content
- Paginated home feed with `infinite_scroll_pagination`
- Multi-media post carousels (images + video)
- Full-screen vertical Reels with swipe navigation
- Stories with auto-advance timer
- Explorer grid with long-press preview
- Comments, likes (optimistic updates with rollback), saves, follows

### Offline & Caching
- Isar collections for `Post`, `Reel`, `User` with unique indexes
- SWR pattern: local-first -> API refresh -> cache update
- Separated cache managers: video (50 objects, 3-day TTL) vs image (200 objects, 7-day TTL)
- Corrupted cache files auto-detected and purged

### Video Pipeline
- Pre-caching: 2-ahead download on every page fetch
- Cache-hit playback from local filesystem, network fallback
- Visibility-debounced play/pause (200ms debounce)
- Full lifecycle management: register -> play/pause -> dispose -> null

---

## Project Structure

```
lib/
+-- main.dart                     # runZonedGuarded bootstrap, DI setup
+-- app.dart                      # Root scaffold + bottom navigation
+-- core/
|   +-- errors/
|   |   +-- app_exceptions.dart   # AppException hierarchy
|   +-- models/
|   |   +-- post.dart             # Isar @collection with unique ID index
|   |   +-- reel.dart             # Isar @collection with embedded User
|   |   +-- user.dart             # Shared user model (Isar-embedded)
|   |   +-- story.dart            # Story model
|   |   +-- pagination_result.dart
|   +-- network/
|   |   +-- api_service.dart      # Dio wrapper, interceptors, _safeRequest
|   |   +-- api_exception.dart    # Network-layer exception
|   |   +-- api_result.dart       # Sealed ApiResult<T>
|   +-- services/
|   |   +-- feed_cache_service.dart   # Isar singleton
|   |   +-- video_service.dart        # Ref-counted VideoPlayerController pool
|   |   +-- image_cache_service.dart  # Dedicated CacheManager for images
|   |   +-- storage_service.dart      # GetStorage + FlutterSecureStorage
|   +-- theme/                    # Light/dark theme data
|   +-- translations/             # Localization
|   +-- utils/
|       +-- logger.dart           # AppLogger (env-gated, Crashlytics-ready)
|       +-- my_video_controller.dart  # Lifecycle-safe video wrapper
|       +-- helpers.dart
|       +-- custom_snackbar.dart
|       +-- constants/
+-- features/
|   +-- auth/                     # Sign in, sign up, OTP, password reset
|   +-- home/                     # Feed controller (SWR + Rule of 3)
|   +-- reels/                    # Reels controller, per-reel player
|   +-- explorer/                 # Grid view with hold-to-preview
|   +-- story/                    # Story viewer with auto-advance
|   +-- profile/                  # User profile, edit profile
|   +-- posts/                    # Like, save, add post services
|   +-- comments/                 # Comments controller, views
|   +-- follows/                  # Follow/unfollow services
|   +-- search/                   # Search with local history
|   +-- root/                     # AppController (tab switching, cleanup)
+-- routes/
|   +-- app_pages.dart            # GetX route definitions with bindings
|   +-- app_routes.dart           # Route constants
+-- shared/
    +-- error_widget.dart         # Environment-aware error display
    +-- user_avatar.dart
    +-- search_field.dart
    +-- posts_grid/
    +-- widgets/
```

---

## Getting Started

### Prerequisites

| Tool | Version |
|------|---------|
| Flutter SDK | >= 3.0.0 (stable channel) |
| Dart SDK | >= 3.0.0 < 4.0.0 |
| Android Studio / VS Code | Latest |
| Laravel Backend | Running instance (local or remote) |

### 1. Clone & Install

```bash
git clone https://github.com/your-username/socialcode.git
cd socialcode
flutter pub get
```

### 2. Generate Isar Schemas

```bash
dart run build_runner build --delete-conflicting-outputs
```

### 3. Configure Environment

```bash
cp .env.example .env
```

Edit `.env`:

```env
API_URL=https://your-api-url.com
API_KEY=your_api_key_here
```

### 4. Run

```bash
flutter run
```

---

## License

This project is for educational and portfolio purposes.

---

<p align="center">
  Built with focus on performance and scalability.
</p>