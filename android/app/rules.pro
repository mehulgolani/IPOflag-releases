# Only Google's sign-in library is cut down; the app's own code stays as written
-dontoptimize
-dontobfuscate
-keep class app.ipoflag.** { *; }
