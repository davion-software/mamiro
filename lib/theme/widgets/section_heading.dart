import 'package:flutter/material.dart';
import 'package:mamiro/theme/mamiro_colors.dart';

final class SectionHeading extends StatelessWidget {
  const SectionHeading(
    this.title, {
    this.padding = const EdgeInsetsDirectional.fromSTEB(4, 17, 0, 9),
    super.key,
  });

  final EdgeInsetsGeometry padding;

  final String title;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: padding,
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: context.colors.primary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
