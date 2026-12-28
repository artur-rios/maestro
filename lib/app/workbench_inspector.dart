import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/workbench_inspector_model.dart';
import 'package:material_ui/material_ui.dart';

final class WorkbenchInspectorScope extends InheritedWidget {
  const WorkbenchInspectorScope({
    required this.onInspectorChanged,
    required super.child,
    super.key,
  });

  final ValueChanged<WorkbenchInspectorSnapshot> onInspectorChanged;

  static ValueChanged<WorkbenchInspectorSnapshot>? maybeOf(
    BuildContext context,
  ) => context
      .dependOnInheritedWidgetOfExactType<WorkbenchInspectorScope>()
      ?.onInspectorChanged;

  @override
  bool updateShouldNotify(WorkbenchInspectorScope oldWidget) =>
      oldWidget.onInspectorChanged != onInspectorChanged;
}

final class WorkbenchInspector extends StatelessWidget {
  const WorkbenchInspector({required this.snapshot, super.key});

  final WorkbenchInspectorSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: const EdgeInsets.all(BifrostSpace.s16),
        children: <Widget>[
          Text(snapshot.title, style: theme.textTheme.titleMedium),
          if (snapshot.emptyMessage case final message?) ...<Widget>[
            const SizedBox(height: BifrostSpace.s8),
            Text(message, style: theme.textTheme.bodySmall),
          ],
          for (final section in snapshot.sections) ...<Widget>[
            const SizedBox(height: BifrostSpace.s16),
            Text(
              section.label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: BifrostSpace.s4),
            for (final field in section.fields) _InspectorField(field: field),
          ],
        ],
      ),
    );
  }
}

final class _InspectorField extends StatelessWidget {
  const _InspectorField({required this.field});

  final WorkbenchInspectorField field;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = switch (field.status) {
      WorkbenchInspectorStatus.neutral => null,
      WorkbenchInspectorStatus.success => BifrostTone.success,
      WorkbenchInspectorStatus.warning => BifrostTone.warning,
      WorkbenchInspectorStatus.error => BifrostTone.error,
    };
    final value = Text(field.value, textAlign: TextAlign.end);
    return Semantics(
      container: true,
      label: '${field.label}: ${field.value}',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: BifrostSpace.s4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  field.label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: BifrostSpace.s12),
              Expanded(
                child: DefaultTextStyle.merge(
                  style: tone == null
                      ? theme.textTheme.bodySmall
                      : theme.textTheme.labelMedium,
                  child: Align(
                    alignment: Alignment.topRight,
                    child: tone == null
                        ? value
                        : MaestroFeedback(tone: tone, child: value),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
