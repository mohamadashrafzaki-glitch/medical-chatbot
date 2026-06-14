import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';
import 'package:get_it/get_it.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/network/api_client.dart';
import '../../../blocs/medication_form/medication_form_cubit.dart';
import '../../../blocs/medication_form/medication_form_state.dart';

class MedicationNameField extends StatefulWidget {
  const MedicationNameField({super.key});

  @override
  State<MedicationNameField> createState() => _MedicationNameFieldState();
}

class _MedicationNameFieldState extends State<MedicationNameField> {
  final _controller = TextEditingController();

  Future<List<String>> _fetchSuggestions(String query) async {
    if (query.trim().length < 2) return [];
    try {
      final res = await GetIt.I<ApiClient>().get(
        '/medications/search',
        queryParams: {'q': query, 'limit': 10},
      );
      return List<String>.from(res.data['results'] ?? []);
    } catch (_) {
      return [];
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocSelector<MedicationFormCubit, MedicationFormState, String?>(
      selector: (s) => s.fieldErrors['name'],
      builder: (context, errKey) {
        final error = errKey != null ? l10n.t(errKey) : null;
        return TypeAheadField<String>(
          controller: _controller,
          debounceDuration: const Duration(milliseconds: 350),
          suggestionsCallback: _fetchSuggestions,
          itemBuilder: (_, suggestion) => ListTile(
            dense: true,
            leading: const Icon(Icons.medication_outlined, size: 18),
            title: Text(suggestion),
          ),
          onSelected: (value) {
            _controller.text = value;
            context.read<MedicationFormCubit>().setMedicationName(value);
          },
          builder: (ctx, controller, focusNode) => TextField(
            controller: controller,
            focusNode: focusNode,
            textCapitalization: TextCapitalization.words,
            onChanged: ctx.read<MedicationFormCubit>().setMedicationName,
            decoration: InputDecoration(
              labelText: l10n.t('medicationName'),
              hintText: l10n.t('medNameHint'),
              errorText: error,
              prefixIcon: const Icon(Icons.search),
            ),
          ),
          emptyBuilder: (_) => Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              l10n.t('medNameNoMatch'),
              style: const TextStyle(color: Colors.grey),
            ),
          ),
        );
      },
    );
  }
}
