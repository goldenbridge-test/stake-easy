import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import '../../core/models/course.dart';
import '../../core/providers/providers.dart';
import '../../shared/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';

enum _PriceFilter {
  all('Tous'),
  free('Gratuits'),
  paid('Payants');

  const _PriceFilter(this.label);
  final String label;

  bool matches(Course c) => switch (this) {
    _PriceFilter.all => true,
    _PriceFilter.free => c.isFree,
    _PriceFilter.paid => !c.isFree,
  };
}

/// Centre d'apprentissage : liste des cours (`GET /courses/`).
class LearnPage extends ConsumerWidget {
  const LearnPage({super.key, this.onOpenCourse});

  final ValueChanged<Course>? onOpenCourse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> refresh() => refreshQuietly(ref, coursesProvider.future);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Centre d\'apprentissage',
          style: GoogleFonts.ibmPlexSans(fontSize: 20, fontWeight: FontWeight.w500),
        ),
      ),
      body: AsyncValueView<List<Course>>(
        value: ref.watch(coursesProvider),
        onRetry: () => ref.invalidate(coursesProvider),
        onRefresh: refresh,
        loadingMessage: 'Chargement des cours…',
        isEmpty: (courses) => courses.isEmpty,
        emptyIcon: Icons.school_outlined,
        emptyMessage: 'Aucun cours n\'est disponible pour le moment.',
        builder:
            (context, courses) => RefreshIndicator(
              onRefresh: refresh,
              child: _CourseCatalog(courses: courses, onOpenCourse: onOpenCourse),
            ),
      ),
    );
  }
}

class _CourseCatalog extends StatefulWidget {
  const _CourseCatalog({required this.courses, this.onOpenCourse});

  final List<Course> courses;
  final ValueChanged<Course>? onOpenCourse;

  @override
  State<_CourseCatalog> createState() => _CourseCatalogState();
}

class _CourseCatalogState extends State<_CourseCatalog> {
  final _search = TextEditingController();
  _PriceFilter _filter = _PriceFilter.all;
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Course> get _filtered {
    final q = _query.trim().toLowerCase();
    return widget.courses.where((c) {
      final matchesQuery =
          q.isEmpty || c.title.toLowerCase().contains(q) || c.description.toLowerCase().contains(q);
      return _filter.matches(c) && matchesQuery;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final courses = _filtered;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Carte d'introduction + filtres
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Développez vos connaissances Web3',
                style: GoogleFonts.ibmPlexSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                  color: context.palette.text,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Des cours sélectionnés pour investir et trader en connaissance de cause.',
                style: GoogleFonts.ibmPlexSans(fontSize: 14, color: context.palette.textMuted),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'Rechercher un cours',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Prix',
                style: GoogleFonts.ibmPlexSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: context.palette.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              ChoicePills<_PriceFilter>(
                options: _PriceFilter.values,
                selected: _filter,
                labelOf: (f) => f.label,
                onSelected: (f) => setState(() => _filter = f),
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
        if (courses.isEmpty)
          EmptyView(
            icon: Icons.filter_alt_off_outlined,
            message: 'Aucun cours ne correspond à vos filtres.',
            actionLabel: 'Réinitialiser les filtres',
            onAction:
                () => setState(() {
                  _filter = _PriceFilter.all;
                  _query = '';
                  _search.clear();
                }),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns =
                  constraints.maxWidth > 1200
                      ? 3
                      : constraints.maxWidth > 800
                      ? 2
                      : 1;
              const spacing = 24.0;
              final width = (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final c in courses)
                    SizedBox(
                      width: width,
                      child: _CourseCard(course: c, onOpen: widget.onOpenCourse),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course, this.onOpen});

  final Course course;
  final ValueChanged<Course>? onOpen;

  /// Détail par défaut tant qu'aucune page de cours n'est branchée.
  void _showDetails(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder:
          (context) => Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  course.title,
                  style: GoogleFonts.ibmPlexSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: context.palette.text,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  course.description,
                  style: GoogleFonts.ibmPlexSans(color: context.palette.text, height: 1.5),
                ),
                const SizedBox(height: 16),
                Text(
                  course.isFree ? 'Gratuit' : formatAmount(course.price, '€'),
                  style: GoogleFonts.ibmPlexSans(
                    fontWeight: FontWeight.w500,
                    color: context.palette.text,
                  ),
                ),
              ],
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = course;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // En-tête illustré (le modèle Course n'a pas d'image)
          Container(
            height: 120,
            color: context.palette.text,
            child: Stack(
              children: [
                Positioned(
                  right: -10,
                  bottom: -16,
                  child: Icon(
                    Icons.school_rounded,
                    size: 110,
                    color: AppColors.white.withValues(alpha: 0.12),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: c.isFree ? context.palette.bg : context.palette.accent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        c.isFree ? 'Gratuit' : formatAmount(c.price, '€'),
                        style: GoogleFonts.ibmPlexSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: c.isFree ? context.palette.up : context.palette.onAccent,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.menu_book_rounded, size: 18, color: context.palette.textMuted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Cours · publié le ${formatDate(c.createdAt)}',
                        style: GoogleFonts.ibmPlexSans(fontSize: 12, color: context.palette.textMuted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  c.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.ibmPlexSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: context.palette.text,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  c.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.ibmPlexSans(
                    fontSize: 13,
                    color: context.palette.textMuted,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  // CourseSerializer ne renvoie que l'identifiant du formateur.
                  'Par le formateur n°${c.instructor}',
                  style: GoogleFonts.ibmPlexSans(fontSize: 12, color: context.palette.textMuted),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => onOpen != null ? onOpen!(c) : _showDetails(context),
                    icon: const Icon(Icons.launch_rounded, size: 16),
                    label: Text(c.isFree ? 'Commencer le cours' : 'Voir le cours'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
