# Hari Hara Fresh Chicken: Setup Guide

## 1. Create the Flutter project and add my files
```
flutter create hari_hara_chicken
```
Then copy `pubspec.yaml` and the whole `lib/` folder from this package over the new project (replace existing). Run `flutter pub get`.

## 2. Create the Firebase project (free Spark plan is enough to start)
1. Go to https://console.firebase.google.com and create a project.
2. **Authentication → Sign-in method → Phone → Enable.**
3. **Firestore Database → Create database** (production mode).
4. Install the tools and connect your app (creates `lib/firebase_options.dart`):
```
npm install -g firebase-tools
dart pub global activate flutterfire_cli
firebase login
flutterfire configure
```
5. Android phone login needs your **SHA-1 and SHA-256** added in Firebase → Project settings → your Android app. Get them with:
```
cd android && ./gradlew signingReport
```
6. Add 2-3 **test phone numbers** in Authentication → Phone while developing (avoids SMS limits).
7. Real SMS OTP to customers needs the **Blaze (pay-as-you-go) plan**. Phone auth costs a small amount per SMS after the free quota.

## 3. Permissions
**Android** `android/app/src/main/AndroidManifest.xml`, inside `<manifest>`:
```xml
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<queries>
  <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>
  <intent><action android:name="android.intent.action.DIAL"/><data android:scheme="tel"/></intent>
</queries>
```
Also set `minSdkVersion 23` in `android/app/build.gradle` (or `minSdk = 23`).

**iOS** `ios/Runner/Info.plist`:
```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>We need your location to deliver your order.</string>
<key>LSApplicationQueriesSchemes</key>
<array><string>tel</string><string>https</string></array>
```
iOS also needs Push Notifications + Background Modes enabled in Xcode and an APNs key uploaded to Firebase.

## 4. Firestore security rules (Firestore → Rules → paste → Publish)
```
rules_version = '2';
service cloud.firestore {
  match /databases/{db}/documents {
    function isStaff() {
      return request.auth != null &&
        get(/databases/$(db)/documents/users/$(request.auth.uid)).data.get('role', '') in ['admin','agent'];
    }
    match /items/{id}   { allow read: if true; allow write: if isStaff(); }
    match /coupons/{id} { allow read: if request.auth != null; allow write: if isStaff(); }
    match /offers/{id}  { allow read: if request.auth != null; allow write: if isStaff(); }
    match /users/{uid} {
      allow read: if request.auth != null && request.auth.uid == uid;
      allow create: if request.auth != null && request.auth.uid == uid
                    && !('role' in request.resource.data);
      allow update: if request.auth != null && request.auth.uid == uid
                    && !request.resource.data.diff(resource.data).affectedKeys().hasAny(['role']);
    }
    match /orders/{id} {
      allow create: if request.auth != null && request.resource.data.uid == request.auth.uid;
      allow read: if request.auth != null && (resource.data.uid == request.auth.uid || isStaff());
      allow update: if isStaff();
    }
  }
}
```

## 5. Add your shop data (Firestore console)
**items** (one document per item; the app shows built-in placeholder prices until you add these):
| field | example |
|---|---|
| name (string) | Normal Chicken |
| nameTe (string) | చికెన్ |
| price (number) | 230 |
| unit (string) | kg (or `dozen`) |
| emoji (string) | 🍗 |
| available (bool) | true |
| order (number) | 1 |

Change `price` any time and every customer sees it instantly. Set `available` to false for sold-out items.

**coupons**: document ID = the code, e.g. `FRESH10`: `percent` 10, `maxDiscount` 50, `minOrder` 300, `active` true.

**offers**: `title`, `body`, `code` (optional), `createdAt` (timestamp). These appear in the Offers tab.

## 6. Make yourself the admin / add delivery agents
Log in once on the app with your number, then in Firestore open `users/<your uid>` and add the field `role` = `admin`. Do the same with `role` = `agent` for delivery boys. A **Delivery** tab will appear for them with all orders, status updates, call/map buttons and a **Send to agent** button (shares customer name, phone, address and map link over WhatsApp, SMS, etc.).

## 7. Send daily offer notifications
Firebase Console → **Engage → Messaging → New campaign → Notifications** → write the title and message → target **Topic: `offers`** → send. Every customer who logged in receives it.

## Run
```
flutter run
```
