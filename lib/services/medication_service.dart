import '../models/medication_model.dart';

/// Abstract service contract for medication regimen and dose tracking.
///
/// Providers depend on this interface so the app can run offline with
/// `MockMedicationService` today and swap to a live FastAPI implementation
/// later without changing providers or screens.
abstract class MedicationService {
  /// Fetches the user's active medication regimens.
  Future<List<Medication>> getMedications();

  /// Fetches today's scheduled dose instances, ordered chronologically.
  Future<List<MedicationDose>> getTodayDoses();

  /// Fetches recent scheduled dose instances across available days, ordered
  /// newest-first by [MedicationDose.scheduledAt].
  Future<List<MedicationDose>> getRecentDoses();

  /// Flips [MedicationDose.isTaken] for [doseId] and sets or clears `takenAt`.
  Future<MedicationDose> toggleDoseTaken(int doseId);

  /// Adds a new medication regimen and generates today's untaken dose entries
  /// from [times].
  Future<Medication> addMedication({
    required String name,
    required String dosage,
    required String form,
    required String frequency,
    required List<String> times,
    bool remindersEnabled = true,
    String? notes,
  });

  /// Deletes a medication regimen by [id] along with its associated doses.
  Future<void> deleteMedication(int id);

  /// Computes or fetches today's and 7-day weekly adherence counts.
  Future<MedicationSummary> getSummary();
}
