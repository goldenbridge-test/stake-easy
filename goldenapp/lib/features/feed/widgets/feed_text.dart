import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app_theme.dart';

/// Échelle typographique du fil (Open Sans) : corps 15, métadonnées 13,
/// graisses 500/600, chiffres tabulaires pour les compteurs.
abstract final class FeedText {
  static TextStyle name(BuildContext context, {double size = 15}) => GoogleFonts.ibmPlexSans(
    fontSize: size,
    fontWeight: FontWeight.w500,
    color: context.palette.text,
  );

  static TextStyle body(BuildContext context, {double size = 15}) =>
      GoogleFonts.ibmPlexSans(fontSize: size, height: 1.47, color: context.palette.text);

  static TextStyle meta(BuildContext context, {double size = 13}) =>
      GoogleFonts.ibmPlexSans(fontSize: size, color: context.palette.textMuted);

  static TextStyle count(BuildContext context) => GoogleFonts.ibmPlexSans(
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    color: context.palette.textMuted,
    fontFeatures: tabularFigures,
  );

  static TextStyle link(BuildContext context, {double size = 15}) => GoogleFonts.ibmPlexSans(
    fontSize: size,
    height: 1.47,
    fontWeight: FontWeight.w500,
    color: context.palette.link,
  );
}
