# Reglas de ofuscación (R8) para ClassControl.
# Los plugins de Flutter (http, share_plus, flutter_local_notifications,
# shared_preferences) traen sus propias reglas consumer; normalmente no
# hace falta nada extra. Estas líneas evitan avisos por clases internas.

-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.github.ponnamkarthik.** { *; }

-dontwarn org.slf4j.**
-dontwarn javax.naming.**

# La app no usa componentes diferidos de Play Store; el engine de
# Flutter los referencia pero nunca se cargan.
-dontwarn com.google.android.play.core.**
