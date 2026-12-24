# Lumbung App

Android app for [lumbung-api](https://github.com/lumbungfs/lumbung-api), made with Flutter. It does what [lumbung-web](https://github.com/lumbungfs/lumbung-web) does: open, search, upload, download, rename and delete the files on your own server.

How to set up the server: https://lumbungfs.rynds.my.id

## Install

Download the APK from [Releases](https://github.com/lumbungfs/lumbung-app/releases/latest) and open it on the phone. Most phones need `arm64-v8a`, older ones `armeabi-v7a`. Android 8 or newer.

## Run

```sh
flutter pub get
flutter run                  # on a connected phone
flutter test
flutter build apk --release --split-per-abi   # signed with the key in android/key.properties, see build.gradle.kts
```

In the app, enter the address of your **server** (the API, not the website) and its password:

| You type | The app uses |
|---|---|
| `api.example.com` | `https://api.example.com` |
| `192.168.1.5` | `http://192.168.1.5:3003` |

At home the app may use plain HTTP. Outside, always use an address with HTTPS, or anyone on the way can read your password.

## How it works

| File | |
|---|---|
| `lib/api.dart` | every call to the server |
| `lib/session.dart` | login and settings |
| `lib/file_list.dart` | a list that loads page by page |
| `lib/transfers.dart` | uploads and downloads, also while the app is in the background |
| `lib/cache.dart` | pictures and opened files kept on the phone, 500 MB at most |
| `lib/actions.dart` | what can be done with a file |
| `android/.../MainActivity.kt` | draws PDF pages and reads the name and size of a picked file |
| `lib/screens`, `lib/widgets` | the interface |

There is no database in the app. Searching and sorting happen on the server; the app only keeps the first page of each list, so it shows at once the next time.

The password is never stored. The app asks for it at every start and after a minute in the background, unless "Stay logged in for 7 days" is on.

`lib/icons.dart` lists the icons in `assets/fonts/Phosphor*.ttf`. Those fonts hold only the icons the app uses.

## License

MIT. The fonts have their own licenses, in `assets/fonts`.
