import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../data/models/medication_form_models.dart';
import '../../blocs/medication_form/medication_form_cubit.dart';
import '../../blocs/medication_form/medication_form_state.dart';
import '../../blocs/medications/medications_bloc.dart';
import 'widgets/dosage_section.dart';
import 'widgets/duration_section.dart';
import 'widgets/frequency_builder.dart';
import 'widgets/med_form_shared.dart';
import 'widgets/medication_name_field.dart';

/// [patientId] / [patientName] are set when a doctor prescribes for a patient.
/// When null, the patient is adding their own medication.
class AddMedicationPage extends StatelessWidget {
  final String? patientId;
  final String? patientName;

  const AddMedicationPage({super.key, this.patientId, this.patientName});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MedicationFormCubit(),
      child: _AddMedicationView(patientId: patientId, patientName: patientName),
    );
  }
}

class _AddMedicationView extends StatelessWidget {
  final String? patientId;
  final String? patientName;
  const _AddMedicationView({this.patientId, this.patientName});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDoctor = patientId != null;
    final title = isDoctor ? l10n.t('medFormTitleDoctor') : l10n.t('medFormTitle');

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title),
            if (isDoctor && patientName != null)
              Text(
                patientName!,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
              ),
          ],
        ),
      ),
      body: BlocListener<MedicationFormCubit, MedicationFormState>(
        listenWhen: (prev, curr) => curr.isSuccess && !prev.isSuccess,
        listener: (context, _) {
          // Reload the medications list then pop back
          context.read<MedicationsBloc>().add(LoadMedications());
          Navigator.of(context).pop();
        },
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MedicationNameField(),
              const SizedBox(height: 16),

              // Route
              BlocSelector<MedicationFormCubit, MedicationFormState,
                  ({MedicationRoute? route, String? errKey})>(
                selector: (s) => (route: s.route, errKey: s.fieldErrors['route']),
                builder: (ctx, slice) {
                  return DropdownButtonFormField<MedicationRoute>(
                    value: slice.route,
                    decoration: InputDecoration(
                      labelText: l10n.t('routeLabel'),
                      errorText: slice.errKey != null ? l10n.t(slice.errKey!) : null,
                    ),
                    items: MedicationRoute.values.map((r) => DropdownMenuItem(
                      value: r,
                      child: Text(_routeLabel(r, l10n)),
                    )).toList(),
                    onChanged: (r) { if (r != null) ctx.read<MedicationFormCubit>().setRoute(r); },
                  );
                },
              ),
              const SizedBox(height: 16),

              MedSectionCard(titleKey: 'dosageSection',    child: const DosageSection()),
              const SizedBox(height: 16),
              MedSectionCard(titleKey: 'frequencySection', child: const FrequencyBuilder()),
              const SizedBox(height: 16),
              MedSectionCard(titleKey: 'durationSection',  child: const DurationSection()),
              const SizedBox(height: 16),

              // Unit price (optional) — stored on medications.price, used to
              // compute pharmacy order totals.
              TextField(
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: l10n.t('unitPriceOptional'),
                  prefixText: '\$ ',
                  hintText: '0.00',
                ),
                onChanged: (v) => context.read<MedicationFormCubit>().setPrice(v),
              ),
              const SizedBox(height: 32),

              BlocSelector<MedicationFormCubit, MedicationFormState, bool>(
                selector: (s) => s.isSubmitting,
                builder: (ctx, submitting) => FilledButton(
                  onPressed: submitting ? null : () => _submit(ctx, isDoctor),
                  child: submitting
                      ? const SizedBox(
                          width: 20, height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(l10n.t('saveMedication')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _submit(BuildContext context, bool isDoctor) {
    final cubit = context.read<MedicationFormCubit>();
    final payload = cubit.validateAndBuild();
    if (payload == null) return;

    if (isDoctor) {
      // Doctor prescribes for a patient — include patientId
      context.read<MedicationsBloc>().add(AddMedication({...payload, 'patientId': patientId}));
    } else {
      context.read<MedicationsBloc>().add(AddMedication(payload));
    }
  }

  String _routeLabel(MedicationRoute r, AppLocalizations l10n) => switch (r) {
    MedicationRoute.tablet    => l10n.t('routeTablet'),
    MedicationRoute.capsule   => l10n.t('routeCapsule'),
    MedicationRoute.liquid    => l10n.t('routeLiquid'),
    MedicationRoute.injection => l10n.t('routeInjection'),
    MedicationRoute.patch     => l10n.t('routePatch'),
    MedicationRoute.drops     => l10n.t('routeDrops'),
  };
}
