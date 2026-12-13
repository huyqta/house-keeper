import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show StreamProviderFamily;
import 'package:housekeeper/app/providers.dart';
import 'package:housekeeper/features/ai_settings/data/ai_settings.dart';
import 'package:housekeeper/features/capture/data/capture_repository.dart';
import 'package:housekeeper/features/capture/data/gemini_client.dart';
import 'package:housekeeper/features/capture/data/image_prep.dart';
import 'package:housekeeper/features/capture/data/photo_files.dart';
import 'package:housekeeper/features/capture/domain/extraction.dart';
import 'package:housekeeper/features/capture/domain/review.dart';
import 'package:image_picker/image_picker.dart';

// ------------------------------------------------------------- AI settings

final secretStoreProvider = Provider<SecretStore>(
  (ref) => const OsSecretStore(),
);

final aiSettingsRepositoryProvider = Provider<AiSettingsRepository>(
  (ref) => AiSettingsRepository(ref.watch(secretStoreProvider)),
);

final geminiClientProvider = Provider<GeminiClient>((ref) => GeminiClient());

/// The user's Gemini key and model (BYOK).
final aiSettingsProvider =
    AsyncNotifierProvider<AiSettingsNotifier, AiSettings>(
      AiSettingsNotifier.new,
    );

class AiSettingsNotifier extends AsyncNotifier<AiSettings> {
  @override
  Future<AiSettings> build() => ref.read(aiSettingsRepositoryProvider).load();

  /// Checks [apiKey] against Google (lists its models), picks a model and
  /// stores both. Throws [GeminiException] for a bad key or no connection.
  Future<List<String>> saveKey(String apiKey) async {
    final key = apiKey.trim();
    final models = await ref.read(geminiClientProvider).listModels(key);
    final model = pickDefaultModel(models);
    if (model == null) {
      throw const GeminiException(GeminiErrorCode.invalidKey, 'no models');
    }
    await ref
        .read(aiSettingsRepositoryProvider)
        .save(apiKey: key, model: model);
    state = AsyncData(AiSettings(apiKey: key, model: model));
    // Photos taken without a key can be read now.
    unawaited(ref.read(analysisRunnerProvider).run());
    return models;
  }

  Future<void> setModel(String model) async {
    await ref.read(aiSettingsRepositoryProvider).setModel(model);
    state = AsyncData(AiSettings(apiKey: state.value?.apiKey, model: model));
  }

  Future<void> clear() async {
    await ref.read(aiSettingsRepositoryProvider).clear();
    state = const AsyncData(AiSettings());
  }
}

/// Models the saved key can use (for the model picker).
final availableModelsProvider = FutureProvider<List<String>>((ref) async {
  final key = (await ref.watch(aiSettingsProvider.future)).apiKey;
  if (key == null) return const [];
  return await ref.read(geminiClientProvider).listModels(key);
});

// ----------------------------------------------------------------- capture

final photoFilesProvider = Provider<PhotoFiles>((ref) => PhotoFiles.device());

/// Image preparation; tests swap in the synchronous [prepareImage].
final imagePrepProvider = Provider<Future<PreparedImage> Function(Uint8List)>(
  (ref) => prepareImageInBackground,
);

final captureRepositoryProvider = Provider<CaptureRepository>((ref) {
  final h = ref.watch(currentHouseholdProvider).requireValue;
  return CaptureRepository(
    ref.watch(databaseProvider),
    householdId: h.id,
    memberId: ref.watch(currentMemberIdProvider),
    files: ref.watch(photoFilesProvider),
    clock: ref.watch(clockProvider),
  );
});

/// Gets photos from the camera or the gallery as raw bytes.
abstract interface class PhotoPicker {
  /// Empty when the user cancels.
  Future<List<Uint8List>> camera();
  Future<List<Uint8List>> gallery();
}

class SystemPhotoPicker implements PhotoPicker {
  const new();

  static final _picker = ImagePicker();

  @override
  Future<List<Uint8List>> camera() async {
    final f = await _picker.pickImage(
      source: ImageSource.camera,
      requestFullMetadata: false,
    );
    return f == null ? const [] : [await f.readAsBytes()];
  }

  @override
  Future<List<Uint8List>> gallery() async {
    final files = await _picker.pickMultiImage(
      limit: 10,
      requestFullMetadata: false,
    );
    return [for (final f in files) await f.readAsBytes()];
  }
}

final photoPickerProvider = Provider<PhotoPicker>(
  (ref) => const SystemPhotoPicker(),
);

/// Prepares and stores photos, then starts reading them in the background.
/// Returns one result per photo.
final captureActionProvider =
    Provider<Future<List<CaptureResult>> Function(List<Uint8List>, KindHint)>(
      (ref) => (photos, hint) async {
        final prep = ref.read(imagePrepProvider);
        final repo = ref.read(captureRepositoryProvider);
        final results = <CaptureResult>[];
        for (final p in photos) {
          results.add(await repo.addPhoto(await prep(p), hint));
        }
        unawaited(ref.read(analysisRunnerProvider).run());
        return results;
      },
    );

// ---------------------------------------------------------------- analysis

/// Reads queued photos one at a time with the user's key. Safe to call
/// often: concurrent calls share one run.
class AnalysisRunner {
  new(this._ref);

  final Ref _ref;
  Future<void>? _running;

  /// Never throws: failures are recorded per entry.
  Future<void> run() => _running ??= _run()
      .catchError((Object e, StackTrace s) {
        FlutterError.reportError(
          FlutterErrorDetails(exception: e, stack: s, library: 'capture'),
        );
      })
      .whenComplete(() => _running = null);

  Future<void> _run() async {
    final settings = await _ref.read(aiSettingsProvider.future);
    if (!settings.isReady) return; // stays queued until a key is added
    final repo = _ref.read(captureRepositoryProvider);
    final client = _ref.read(geminiClientProvider);
    final today = _ref.read(clockProvider)();
    // New photos may arrive while we work: loop until the queue is empty.
    while (true) {
      final ids = await repo.queuedEntryIds();
      if (ids.isEmpty) return;
      for (final id in ids) {
        final input = await repo.analysisInput(id);
        if (input == null) {
          await repo.markFailed(id, GeminiErrorCode.badOutput);
          continue;
        }
        try {
          final result = await client.extract(
            apiKey: settings.apiKey!,
            model: settings.model!,
            image: input.image,
            categoryNames: input.categoryNames,
            today: today,
            hint: input.hint,
          );
          await repo.saveAnalysis(id, result);
        } on GeminiException catch (e) {
          await repo.markFailed(id, e.code);
          // The same problem would hit every other photo: stop here and
          // keep them queued.
          if (e.code == GeminiErrorCode.invalidKey ||
              e.code == GeminiErrorCode.quota ||
              e.code == GeminiErrorCode.network) {
            return;
          }
        }
      }
    }
  }
}

final analysisRunnerProvider = Provider<AnalysisRunner>(AnalysisRunner.new);

// ------------------------------------------------------------------ review

final StreamProviderFamily<ReviewItem?, String> reviewItemProvider =
    StreamProvider.family<ReviewItem?, String>(
      (ref, id) => ref.watch(captureRepositoryProvider).watchReview(id),
    );

final pendingCaptureIdsProvider = StreamProvider<List<String>>(
  (ref) => ref.watch(captureRepositoryProvider).watchPendingIds(),
);

final membersProvider = StreamProvider<List<MemberOption>>(
  (ref) => ref.watch(captureRepositoryProvider).watchMembers(),
);
