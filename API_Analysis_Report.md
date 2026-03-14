# Kashmiri Marsiya App - flutter Codebase & API Deep Dive Analysis

## 1. Complete App Structure

The app uses a Feature-centric architecture heavily relying on `Provider` for state management, with standard Flutter `StatefulWidgets` managing local UI state (`setState`).

### Directory Overview:
- `lib/`
  - `main.dart` - Entry point, registers the global `AuthProvider`.
  - `globals.dart` - Global variables/configurations.
  - `home_screen_fixed.dart` - Duplicate backup file.
  - `models/` - Data structures (`artist_item.dart`, `paid_promotion.dart`, `popup_message.dart`, `poster_item.dart`, `recent_search.dart`). Manual JSON parsing using factory methods (no `json_serializable` generators used).
  - `providers/` - Contains `auth_provider.dart` (handles global login/verification state).
  - `repositories/` - Contains `auth_repository.dart` (low-level raw HTTP connector for Auth).
  - `services/` - Wrapper classes for API calls (`app_search_service.dart`, `auth_service.dart`, `profile_service.dart`, `search_service.dart`, `view_tracking_service.dart`). Note: Many screens bypass this layer entirely.
  - `utilities/` - Helpers like `safe_scroll_controller.dart`.
  - `widgets/` - Reusable UI components (`beautiful_popup.dart`, `marsiya_item.dart`, `persistent_mini_player.dart`, `skeleton_loader.dart`, `sponsored_ad_banner.dart`, etc.).
  - `screens/` - Contains 38 individual UI screens. Examples include:
    - Root/Nav: `splash_screen.dart`, `main_navigation_screen.dart`.
    - Main Tabs: `home_screen.dart`, `marsiya_screen.dart`, `noha_screen.dart`.
    - Detailed Views: `view_profile_screen.dart`, `full_marsiya_audio_play.dart`, `full_noha_audio_play.dart`, `full_marsiya_screen.dart`.
    - Admin/Content: `artist_dashboard_screen.dart`, `upload_content_screen.dart`, `recorder_screen.dart`.
    - Profile/Auth: `profile_tab_screen.dart`, `otp_login_screen.dart`, `create_profile_screen.dart`.

---

## 2. API Integration Deep Dive

### HTTP Client Setup
- The app uses the standard `package:http/http.dart` package across the entire codebase.

### Domain URLs & Legacy Issues
- **Old Domain (`algodream.in`)**: Extensive code analysis (`grep`) shows **0 occurrences** of the `algodream.in` domain left in the active `.dart` files. The codebase has been completely migrated.
- **New Domain**: All endpoints properly use `https://marsiyaapp.site/api/`.
- *(Note: If PDF URLs or images from old `algodream.in` are still failing to load, the issue is that your database payloads are still returning the old string URLs, not the Flutter code requesting them).*

### How API Keys are Passed
The app does **not** use secure HTTP Authorization Headers. Instead, it natively appends the secret token directly inside the URL query string across the entire app. 
- Format: `?api_key=MOHAMMADASKERYMALIKFROMNOWLARI`

### List of Endpoints Discovered
| Endpoint | Caller File |
| :--- | :--- |
| `get_posters.php` | `home_screen.dart:251` |
| `get_popup_message.php` | `home_screen.dart:370`, `models/popup_message.dart:39` |
| `get_recommended_zakir.php` | `home_screen.dart:2887` |
| `get_recommended_noha_khan.php`| `home_screen.dart:2892` |
| `check_account_status.php` | `artist_dashboard_screen.dart:54`, `auth_repository.dart:136` |
| `get_profiles_by_category.php` | `all_zakirs_screen.dart:102`, `all_noha_khans_screen.dart:104`, `profile_service.dart:13` |
| `get_random_profiles.php` | `profile_service.dart:56` |
| `get_author_content.php` | `view_profile_screen.dart:95`, `auth_service.dart` |
| `get_author.php` | `full_marsiya_audio_play.dart:323`, `full_noha_audio_play.dart:272` |
| `get_marsiya.php` | `marsiya_audio_screen.dart:173` |
| `get_noha.php` | `noha_audio_screen.dart:174` |
| `get_marsiya_audio_byId.php` | `full_marsiya_audio_play.dart:258` |
| `get_noha_audio_byId.php` | `full_noha_audio_play.dart:198` |
| `get_full_marsiya_pdf.php` | `full_marsiya_screen.dart:25` |
| `get_short_marsiya_pdf.php` | `intikhaab_screen.dart:24` |
| `update_profile_view.php` | `view_tracking_service.dart` |
| `update_marsiya_view.php` | `view_tracking_service.dart` |
| `verify_otp_and_create_profile.php`| `auth_repository.dart` |
| `upload_content.php` | `auth_service.dart` (multipart) |

---

## 3. Specific Issues Identified

### A. The 403 Forbidden Error Cause
A `403 Forbidden` response indicates the `marsiyaapp.site` server is explicitly blocking the Flutter application from making standard HTTP GET requests.

**Why?**
Because the server is returning an immediate 403 before PHP executes, it's virtually confirmed to be **Hostinger's ModSecurity / Web Application Firewall (WAF)**. 
- WAFs often immediately block Flutter `http` packages because they flag the default internal Dart `User-Agent` as a malicious bot or API scraper.
- Check endpoints failing with 403: `get_popup_message.php`, `get_recommended_zakir.php`, `get_recommended_noha_khan.php`.

**The Solution:**
To bypass this firewall, two actions need to be performed.
1. Add strict custom Headers inside Flutter so Hostinger treats the request as a real browser:
```dart
final response = await http.get(url, headers: {
   'User-Agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15',
   'Accept': 'application/json, text/plain, */*'
});
```
2. Disable "ModSecurity" or adjust the WAF rules in Hostinger for the `/api/` directory.

### B. Why PDFs Aren't Loading
In `full_marsiya_screen.dart` and `intikhaab_screen.dart`, the app utilizes the `flutter_pdfview` package (`import 'package:flutter_pdfview/flutter_pdfview.dart';`).

**The Problem:** `flutter_pdfview` requires downloading a physical file to the local device storage (`path_provider`) before it can render it. However:
1. The app handles 51 database instances pointing to the old `algodream.in` domain. Because that domain is dead, the HTTP stream instantly crashes before the file can write to disk, displaying the `"Failed to load PDF"` error trap found on line `965` of `full_marsiya_screen.dart`.
2. To fix this, your Database SQL completely needs to be updated with a simple replace command:
`UPDATE content_table SET pdf_url = REPLACE(pdf_url, 'algodream.in/admin', 'marsiyaapp.site');`

### C. Zakir Profiles & Assets 
In `view_profile_screen.dart` (Line 95), `get_author_content.php` successfully maps user data to the `ArtistItem` model.
However, `CachedNetworkImage` handles all remote images. If profile URLs return `403 Forbidden` or point to a dead database domain layout, the `errorWidget` triggers and quietly shows a grey dummy `IconlyLight.profile` icon.

---

## 4. API Calling Pattern Analysis

The codebase is inconsistent. It lacks a centralized API Manager.
Most API calls are made directly inside heavily bloated `StatefulWidget` states (`_fetchAuthorContent()`, `_fetchPosters()`). State handles look like this:
```dart
setState(() => _isLoading = true);
try {
   final response = await http.get('...API...');
   if (response.statusCode == 200) {
      // Decode and setState variables
   }
} catch (e) {
  // Error handling
} finally {
   setState(() => _isLoading = false);
}
```
**No Global API Caching:** The app heavily relies on immediate server pinging via `RefreshIndicators` for its updates with no offline SQLite persistency.

## 5. Media Handlers
- **Images**: `cached_network_image` 3.2.3 handles aggressive rendering and caching.
- **Audio**: `just_audio` handles all `.mp3` background processing inside `PersistentMiniPlayer` and full audio screens.
- **PDF**: `flutter_pdfview` handles file reading relying exclusively on local file-write downloading.

---
**Summary for Developer Setup**: 
Your Flutter app codebase is clean from old domains. You **must** go into your DB (phpMyAdmin) and run SQL REPLACE queries to fix all `algodream.in` entries, and then Whitelist Flutter App User-Agents on your Hostinger Cloudflare dashboard to permanently fix the 403s!
