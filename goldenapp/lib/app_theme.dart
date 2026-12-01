import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Couleurs de marque GoldenBridge. Les écrans ne les utilisent pas pour le
/// fond, le texte ou les filets : ils passent par [AppPalette] (`context.palette`),
/// qui donne la bonne valeur en thème sombre comme en clair.
class AppColors {
  static const Color primaryBlue = Color(0xFF1E3A8A); // Bleu profond
  static const Color secondaryBlue = Color(0xFF3B82F6); // Bleu vif
  static const Color white = Color(0xFFFFFFFF);
  static const Color gold = Color(0xFFFACC15); // Accent principal

  // Couleurs fonctionnelles du thème clair.
  static const Color violet = Color(0xFF7C3AED);
  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFF59E0B);

  // Variantes « encre » pour du texte sur fond clair (contraste AA ≥ 4,5:1).
  static const Color accentInk = Color(0xFF2563EB);
}

/// Rôles de couleur de l'interface, résolus selon le thème.
/// Contrastes vérifiés (WCAG AA) avec replica-design/contrast.py.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.bg,
    required this.canvas,
    required this.card,
    required this.surface,
    required this.surface2,
    required this.fill,
    required this.hairline,
    required this.text,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.accentText,
    required this.link,
    required this.up,
    required this.down,
    required this.onTrend,
    required this.warning,
    required this.violet,
  });

  /// Fond de l'app (listes, réglages, fil).
  final Color bg;

  /// Fond des écrans en blocs (Tableau, Staking) : gris clair en thème clair,
  /// le fond lui-même en sombre.
  final Color canvas;

  /// Bloc posé sur [canvas] ; aussi feuilles et dialogues.
  final Color card;

  /// Blocs posés sur le fond (cartes, feuilles, dialogues).
  final Color surface;

  /// Un cran au-dessus : boutons gris, squelettes.
  final Color surface2;

  /// Remplissage neutre visible sur [bg] comme sur [card] : champs, puce
  /// active, étiquettes (F5 en clair, surface 2 en sombre).
  final Color fill;

  /// Filets de séparation, à faible contraste.
  final Color hairline;
  final Color text;

  /// Métadonnées, libellés secondaires (≥ 4,5:1 sur fond, surface et surface2).
  final Color textMuted;

  /// Or : action principale, onglet actif, état sélectionné.
  final Color accent;
  final Color onAccent;

  /// Or lisible en texte (« Afficher plus », « Rejoindre la discussion ») :
  /// l'or lui-même en sombre, un or brun en clair (≥ 4,5:1 sur blanc).
  final Color accentText;

  /// Liens, $cashtags, #hashtags (sur fond et surface uniquement).
  final Color link;

  /// Hausse et baisse.
  final Color up;
  final Color down;

  /// Texte posé sur une pastille pleine [up] / [down] (≥ 4,5:1 sur les deux).
  final Color onTrend;
  final Color warning;
  final Color violet;

  static const dark = AppPalette(
    bg: Color(0xFF0F1115), // gris presque noir, à peine teinté
    canvas: Color(0xFF0F1115),
    card: Color(0xFF1A1D23),
    surface: Color(0xFF1A1D23),
    surface2: Color(0xFF22262E),
    fill: Color(0xFF22262E),
    hairline: Color(0x14FFFFFF), // blanc à 8 %
    text: Color(0xFFEAECEF),
    textMuted: Color(0xFF8B93A1),
    accent: AppColors.gold,
    onAccent: AppColors.primaryBlue,
    accentText: AppColors.gold,
    // secondaryBlue éclairci : ≥ 4,5:1 sur fond et surface.
    link: Color(0xFF4D8FF8),
    up: Color(0xFF2EBD85),
    down: Color(0xFFF86972),
    onTrend: Color(0xFF0F1115),
    warning: AppColors.warning,
    violet: Color(0xFFA78BFA),
  );

  /// Thème clair relevé sur l'app d'échange de référence (vidéo d'écran) :
  /// blanc pur, gris F5 pour les champs et le fond des écrans en blocs,
  /// gris EAECEF pour les boutons secondaires, filets et squelettes.
  /// Vert et rouge assombris d'un cran pour tenir 4,5:1 sur blanc et sous
  /// un texte blanc.
  static const light = AppPalette(
    bg: AppColors.white,
    canvas: Color(0xFFF5F5F5),
    card: AppColors.white,
    surface: Color(0xFFF5F5F5),
    surface2: Color(0xFFEAECEF),
    fill: Color(0xFFF5F5F5),
    hairline: Color(0xFFEAECEF),
    text: Color(0xFF1E2329),
    textMuted: Color(0xFF5E6673),
    accent: AppColors.gold,
    onAccent: AppColors.primaryBlue,
    accentText: Color(0xFF8A6100),
    link: AppColors.accentInk,
    up: Color(0xFF0A7F55),
    down: Color(0xFFCF304A),
    onTrend: AppColors.white,
    warning: Color(0xFFB45309),
    violet: AppColors.violet,
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      bg: l(bg, other.bg),
      canvas: l(canvas, other.canvas),
      card: l(card, other.card),
      surface: l(surface, other.surface),
      surface2: l(surface2, other.surface2),
      fill: l(fill, other.fill),
      hairline: l(hairline, other.hairline),
      text: l(text, other.text),
      textMuted: l(textMuted, other.textMuted),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      accentText: l(accentText, other.accentText),
      link: l(link, other.link),
      up: l(up, other.up),
      down: l(down, other.down),
      onTrend: l(onTrend, other.onTrend),
      warning: l(warning, other.warning),
      violet: l(violet, other.violet),
    );
  }
}

extension PaletteOf on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}

/// Chiffres à chasse fixe (prix, compteurs, montants).
const tabularFigures = [FontFeature.tabularFigures()];

class AppTheme {
  static ThemeData get darkTheme => _build(AppPalette.dark, Brightness.dark);
  static ThemeData get lightTheme => _build(AppPalette.light, Brightness.light);

  // IBM Plex Sans pour toute l'interface (famille la plus proche de la police
  // des apps d'échange). Hiérarchie par la taille et la couleur, graisses
  // 400 (texte) et 500 (titres, chiffres) ; 600 au plus pour les boutons.
  static ThemeData _build(AppPalette p, Brightness brightness) {
    TextStyle sans(double size, FontWeight weight, Color color, {double? height}) =>
        GoogleFonts.ibmPlexSans(fontSize: size, fontWeight: weight, color: color, height: height);
    TextStyle display(double size, FontWeight weight) => GoogleFonts.ibmPlexSans(
      fontSize: size,
      fontWeight: weight,
      color: p.text,
      letterSpacing: -0.5,
      fontFeatures: tabularFigures,
    );

    final textTheme = TextTheme(
      displayLarge: display(34, FontWeight.w500),
      displayMedium: display(28, FontWeight.w500),
      headlineSmall: display(20, FontWeight.w500),
      titleLarge: sans(17, FontWeight.w500, p.text),
      titleMedium: sans(15, FontWeight.w500, p.text),
      titleSmall: sans(15, FontWeight.w400, p.text),
      bodyLarge: sans(15, FontWeight.w400, p.text, height: 1.45),
      bodyMedium: sans(14, FontWeight.w400, p.text, height: 1.4),
      bodySmall: sans(13, FontWeight.w400, p.textMuted, height: 1.35),
      labelLarge: sans(15, FontWeight.w500, p.text),
      labelMedium: sans(13, FontWeight.w500, p.textMuted),
      labelSmall: sans(11, FontWeight.w500, p.textMuted).copyWith(letterSpacing: 0.6),
    );

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: p.accent,
      onPrimary: p.onAccent,
      secondary: p.link,
      onSecondary: AppColors.white,
      tertiary: p.up,
      onTertiary: p.bg,
      error: p.down,
      onError: p.bg,
      surface: p.bg,
      onSurface: p.text,
      onSurfaceVariant: p.textMuted,
      surfaceContainerLowest: p.bg,
      surfaceContainerLow: p.surface,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.surface2,
      surfaceContainerHighest: p.surface2,
      outline: p.hairline,
      outlineVariant: p.hairline,
      primaryContainer: p.accent.withValues(alpha: 0.16),
      onPrimaryContainer: p.text,
      inverseSurface: p.text,
      onInverseSurface: p.bg,
      surfaceTint: Colors.transparent,
      shadow: Colors.black,
    );

    // Rayons relevés sur la référence (vidéo 464 px pour 375 dp, ×1,237) :
    // 4 petits boutons gris et puces, 6 boutons pleins, recherche et
    // pastilles de variation, 8 champs, 12 blocs, feuilles et dialogues.
    final radius12 = BorderRadius.circular(12);
    final radius6 = BorderRadius.circular(6);
    final radius8 = BorderRadius.circular(8);
    final noBorder = OutlineInputBorder(borderRadius: radius8, borderSide: BorderSide.none);
    final dark = brightness == Brightness.dark;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      extensions: [p],
      scaffoldBackgroundColor: p.bg,
      canvasColor: p.bg,
      textTheme: textTheme,
      fontFamily: GoogleFonts.ibmPlexSans().fontFamily,
      // Pas d'onde : la ligne ou le bouton s'assombrit pendant l'appui, comme
      // sur la référence (iOS).
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: p.text.withValues(alpha: 0.06),
      // Glissement latéral iOS (≈ 400 ms, retour par balayage du bord) partout,
      // comme la référence ; simple fondu en mouvement réduit.
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final platform in TargetPlatform.values) platform: const _SlideOrFadeTransitions(),
        },
      ),
      hoverColor: p.text.withValues(alpha: 0.03),
      // Focus clavier : halo or, ≥ 3:1 sur le fond.
      focusColor: p.accent.withValues(alpha: 0.28),
      iconTheme: IconThemeData(color: p.text, size: 22),
      dividerTheme: DividerThemeData(color: p.hairline, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: p.bg,
        foregroundColor: p.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        // Titre centré 18/600 dans une barre de 48 (44 sur la référence, 48
        // pour les cibles tactiles).
        centerTitle: true,
        toolbarHeight: 48,
        titleTextStyle: sans(18, FontWeight.w600, p.text),
        iconTheme: IconThemeData(color: p.text, size: 22),
        systemOverlayStyle:
            brightness == Brightness.dark
                ? SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent)
                : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      ),
      cardTheme: CardThemeData(
        color: p.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: radius12),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.textMuted,
        textColor: p.text,
        titleTextStyle: textTheme.titleSmall,
        subtitleTextStyle: textTheme.bodySmall,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        minTileHeight: 56,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.fill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: noBorder,
        enabledBorder: noBorder,
        disabledBorder: noBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: radius8,
          borderSide: BorderSide(color: p.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius8,
          borderSide: BorderSide(color: p.down),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: radius8,
          borderSide: BorderSide(color: p.down, width: 1.5),
        ),
        hintStyle: sans(15, FontWeight.w400, p.textMuted),
        labelStyle: sans(14, FontWeight.w500, p.textMuted),
        // L'or sur blanc ne tient pas 4,5:1 : libellé flottant à l'encre en clair.
        floatingLabelStyle: sans(14, FontWeight.w500, dark ? p.accent : p.text),
        prefixIconColor: p.textMuted,
        suffixIconColor: p.textMuted,
        errorStyle: sans(12.5, FontWeight.w500, p.down),
      ),
      // Bouton principal : or plein, 48 de haut, rayon 6, texte 16/500.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: p.onAccent,
          disabledBackgroundColor: p.surface2,
          disabledForegroundColor: p.textMuted,
          minimumSize: const Size(double.infinity, 48),
          textStyle: sans(16, FontWeight.w500, p.onAccent),
          shape: RoundedRectangleBorder(borderRadius: radius6),
          elevation: 0,
          shadowColor: Colors.transparent,
        ),
      ),
      // Bouton gris (« Go », « View », « Add Funds ») : plein surface 2,
      // 28 de haut, rayon 4, texte 13/500 ; la zone tactile reste à 48.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.surface2,
          foregroundColor: p.text,
          disabledBackgroundColor: p.surface2.withValues(alpha: 0.5),
          disabledForegroundColor: p.textMuted,
          minimumSize: const Size(56, 28),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          tapTargetSize: MaterialTapTargetSize.padded,
          visualDensity: VisualDensity.standard,
          textStyle: sans(13, FontWeight.w500, p.text),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          side: BorderSide(color: p.hairline),
          minimumSize: const Size(0, 44),
          textStyle: sans(14, FontWeight.w500, p.text),
          shape: RoundedRectangleBorder(borderRadius: radius6),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.link,
          textStyle: sans(14, FontWeight.w600, p.link),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: p.text)),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        shape: const CircleBorder(),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.accent,
        linearTrackColor: p.surface2,
        circularTrackColor: Colors.transparent,
        refreshBackgroundColor: p.surface,
      ),
      // Feuille : blanche (bloc en sombre), rayon 12 en haut, voile léger
      // (noir 18 % en clair sur la référence), poignée 36 × 4.
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.card,
        modalBackgroundColor: p.card,
        modalBarrierColor: Colors.black.withValues(alpha: dark ? 0.5 : 0.18),
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: p.textMuted.withValues(alpha: 0.5),
        dragHandleSize: const Size(36, 4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
        ),
      ),
      // Pop-up : bloc rayon 12, titre 18/600 centré, voile noir 54 % (défaut
      // de showDialog, 56 % relevé sur la référence).
      dialogTheme: DialogThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: radius12),
        titleTextStyle: sans(18, FontWeight.w600, p.text),
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: p.textMuted),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.card,
        surfaceTintColor: Colors.transparent,
        textStyle: textTheme.bodyMedium,
        shape: RoundedRectangleBorder(borderRadius: radius12),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.surface2,
        contentTextStyle: sans(14, FontWeight.w500, p.text),
        actionTextColor: p.accent,
        shape: RoundedRectangleBorder(borderRadius: radius12),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(8)),
        textStyle: sans(12, FontWeight.w500, p.text),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: p.text,
        unselectedLabelColor: p.textMuted,
        indicatorColor: p.accent,
        dividerColor: p.hairline,
        labelStyle: sans(16, FontWeight.w600, p.text),
        unselectedLabelStyle: sans(16, FontWeight.w400, p.textMuted),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: p.textMuted,
          selectedBackgroundColor: p.surface2,
          selectedForegroundColor: p.text,
          side: BorderSide(color: p.hairline),
          textStyle: sans(13.5, FontWeight.w600, p.text),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.onAccent : p.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.accent : p.surface2,
        ),
        trackOutlineColor: WidgetStatePropertyAll(p.hairline),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.accent : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(p.onAccent),
        side: BorderSide(color: p.textMuted, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.accent,
        selectionColor: p.accent.withValues(alpha: 0.3),
        selectionHandleColor: p.accent,
      ),
    );
  }
}

/// Transition de page : glissement iOS, ou fondu si l'utilisateur a demandé
/// moins d'animations.
class _SlideOrFadeTransitions extends PageTransitionsBuilder {
  const _SlideOrFadeTransitions();

  static const _slide = CupertinoPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return FadeTransition(opacity: animation, child: child);
    }
    return _slide.buildTransitions(route, context, animation, secondaryAnimation, child);
  }
}
