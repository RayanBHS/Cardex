# ProGuard rules for CARDEX

# Isar : le paquet reel est dev.isar (les regles precedentes visaient
# com.isarrealm / io.isar, qui n'existent pas). Les classes sont appelees
# depuis le JNI, donc invisibles pour l'analyse statique de R8 : sans keep
# valide, elles sont supprimees et l'app crashe au premier acces base --
# uniquement en release, jamais en debug.
-keep class dev.isar.** { *; }
-dontwarn dev.isar.**
